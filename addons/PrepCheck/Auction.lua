local addonName, ns = ...

local Auction = {}
ns.Auction = Auction

Auction.isOpen = false
Auction.results = {}

local isScanning = false
local scanQueue = {}
local scanIndex = 0
local scanTotal = 0
local currentScanItemID = nil
local currentScanNeeded = 0
local scanTimeoutToken = 0
local legacyRetryCount = 0
local pendingPurchase = nil

local function SafeRegisterEvent(frame, eventName)
	pcall(frame.RegisterEvent, frame, eventName)
end

local function FireUpdated()
	ns:TriggerCallback("PREPCHECK_AH_UPDATED")
end

--- Detecta el backend de Casa de Subastas disponible en el cliente.
function Auction.GetBackend()
	if C_AuctionHouse and C_AuctionHouse.SendSearchQuery then
		return "modern"
	end
	if QueryAuctionItems then
		return "legacy"
	end
	return "none"
end

function Auction.IsScanning()
	return isScanning
end

function Auction.GetScanProgress()
	return scanIndex, scanTotal
end

function Auction.GetResult(itemID)
	return itemID and Auction.results[itemID] or nil
end

function Auction.GetPendingPurchase()
	return pendingPurchase
end

local function GetCurrentNeededForItem(itemID)
	if not (ns.Profiles and ns.Profiles.EvaluateChecklist) then
		return 0
	end
	local summary = ns.Profiles.EvaluateChecklist()
	for _, entry in ipairs(summary.items) do
		if entry.itemID == itemID then
			return entry.missing or 0
		end
	end
	return 0
end

local function RecordOffers(itemID, offers, isCommodity)
	if not itemID then
		return
	end

	table.sort(offers, function(a, b)
		if a.unitPrice ~= b.unitPrice then
			return a.unitPrice < b.unitPrice
		end
		return (a.quantity or 1) < (b.quantity or 1)
	end)

	local needed = math.max(1, currentScanNeeded or GetCurrentNeededForItem(itemID))
	local bestUnitPrice = offers[1] and offers[1].unitPrice or nil
	local availableQty = 0
	local remaining = needed
	local estimatedTotal = 0

	for _, offer in ipairs(offers) do
		local qty = math.max(1, offer.quantity or 1)
		availableQty = availableQty + qty
		if remaining > 0 then
			if isCommodity then
				local take = math.min(remaining, qty)
				estimatedTotal = estimatedTotal + (take * offer.unitPrice)
				remaining = remaining - take
			else
				estimatedTotal = estimatedTotal + offer.totalPrice
				remaining = remaining - qty
			end
		end
	end

	local name = ns.Compat and ns.Compat.GetItemDisplayInfo(itemID) or ("Item #" .. tostring(itemID))
	if ns.ItemCatalog and ns.ItemCatalog.LearnItem and name and not name:find("^Item #") then
		ns.ItemCatalog.LearnItem(itemID, name, "AH")
	end
	local pctVsHistory = nil
	local prevAvg = nil

	if bestUnitPrice and ns.db then
		ns.db.ahPrices = ns.db.ahPrices or {}
		local hist = ns.db.ahPrices[itemID]
		if type(hist) == "table" and type(hist.avgMin) == "number" and hist.avgMin > 0 then
			prevAvg = hist.avgMin
			pctVsHistory = math.floor(((bestUnitPrice - prevAvg) / prevAvg) * 100 + 0.5)
			local samples = math.min(20, (tonumber(hist.samples) or 1) + 1)
			local newAvg = math.floor(((prevAvg * (samples - 1)) + bestUnitPrice) / samples + 0.5)
			hist.avgMin = math.max(1, newAvg)
			hist.samples = samples
			hist.lastSeen = time and time() or 0
		else
			ns.db.ahPrices[itemID] = {
				avgMin = bestUnitPrice,
				samples = 1,
				lastSeen = time and time() or 0,
			}
		end
	end

	local vendorUnitPrice = (ns.db and ns.db.vendorPrices and ns.db.vendorPrices[itemID]) or nil
	local overVendor = (bestUnitPrice ~= nil and vendorUnitPrice ~= nil and bestUnitPrice > vendorUnitPrice)
	local maxOverprice = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25
	local overpriced = (pctVsHistory ~= nil and pctVsHistory > maxOverprice)

	Auction.results[itemID] = {
		itemID = itemID,
		name = name,
		isCommodity = isCommodity and true or false,
		bestUnitPrice = bestUnitPrice,
		availableQty = availableQty,
		estimatedTotal = estimatedTotal,
		offers = offers,
		pctVsHistory = pctVsHistory,
		prevAvg = prevAvg,
		vendorUnitPrice = vendorUnitPrice,
		overVendor = overVendor,
		overpriced = overpriced,
		scannedAt = GetTime and GetTime() or 0,
	}

	FireUpdated()
end

local ScanNext -- forward declaration

local function FinishCurrentAndAdvance()
	currentScanItemID = nil
	scanTimeoutToken = scanTimeoutToken + 1

	if not isScanning then
		return
	end

	if scanIndex >= scanTotal then
		isScanning = false
		FireUpdated()
		ns:Print(string.format("Escaneo de AH completado (%d ítem(s)).", scanTotal))
		return
	end

	if C_Timer and C_Timer.After then
		C_Timer.After(0.3, function()
			if isScanning then
				ScanNext()
			end
		end)
	else
		ScanNext()
	end
end

local function StartItemTimeout(expectedItemID)
	scanTimeoutToken = scanTimeoutToken + 1
	local myToken = scanTimeoutToken
	if C_Timer and C_Timer.After then
		C_Timer.After(4.0, function()
			if isScanning and scanTimeoutToken == myToken and currentScanItemID == expectedItemID then
				ns:Debug("Timeout escaneando AH para itemID " .. tostring(expectedItemID))
				RecordOffers(expectedItemID, {}, false)
				FinishCurrentAndAdvance()
			end
		end)
	end
end

ScanNext = function()
	if not isScanning or not Auction.isOpen or (ns.Compat and ns.Compat.InCombat()) then
		isScanning = false
		currentScanItemID = nil
		FireUpdated()
		return
	end

	scanIndex = scanIndex + 1
	local entry = scanQueue[scanIndex]
	if not entry then
		isScanning = false
		currentScanItemID = nil
		FireUpdated()
		return
	end

	currentScanItemID = entry.itemID
	currentScanNeeded = entry.missing
	legacyRetryCount = 0
	FireUpdated()

	local backend = Auction.GetBackend()
	if backend == "modern" then
		local itemKey
		if C_AuctionHouse.MakeItemKey then
			local okKey, key = pcall(C_AuctionHouse.MakeItemKey, entry.itemID)
			if okKey and type(key) == "table" then
				itemKey = key
			end
		end
		itemKey = itemKey or { itemID = entry.itemID }

		local sorts = {}
		if Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price then
			sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
		end

		local okSend, errSend = pcall(C_AuctionHouse.SendSearchQuery, itemKey, sorts, false)
		if not okSend then
			ns:Debug("Error SendSearchQuery: " .. tostring(errSend))
			RecordOffers(entry.itemID, {}, false)
			FinishCurrentAndAdvance()
			return
		end
		StartItemTimeout(entry.itemID)
	elseif backend == "legacy" then
		local itemName = ns.Compat and ns.Compat.GetItemDisplayInfo(entry.itemID)
		if not itemName or itemName:find("^Item #") then
			RecordOffers(entry.itemID, {}, false)
			FinishCurrentAndAdvance()
			return
		end

		local function TryLegacyQuery()
			if not isScanning or not Auction.isOpen or currentScanItemID ~= entry.itemID then
				return
			end
			if CanSendAuctionQuery and not CanSendAuctionQuery() then
				legacyRetryCount = legacyRetryCount + 1
				if legacyRetryCount <= 6 and C_Timer and C_Timer.After then
					C_Timer.After(0.4, TryLegacyQuery)
				else
					RecordOffers(entry.itemID, {}, false)
					FinishCurrentAndAdvance()
				end
				return
			end

			local okQuery = pcall(QueryAuctionItems, itemName, nil, nil, 0, nil, nil, false, true, nil)
			if not okQuery then
				RecordOffers(entry.itemID, {}, false)
				FinishCurrentAndAdvance()
				return
			end
			StartItemTimeout(entry.itemID)
		end

		TryLegacyQuery()
	else
		isScanning = false
		currentScanItemID = nil
		FireUpdated()
	end
end

--- Inicia el escaneo secuencial de todos los ítems faltantes del perfil activo.
function Auction.ScanMissing()
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print("No puedes buscar en la AH durante el combate.")
		return false
	end
	if not Auction.isOpen then
		ns:Print("Abre la Casa de Subastas primero.")
		return false
	end
	local backend = Auction.GetBackend()
	if backend == "none" then
		ns:Print("API de Casa de Subastas no disponible en este cliente.")
		return false
	end
	if isScanning then
		return false
	end

	local summary = ns.Profiles and ns.Profiles.EvaluateChecklist()
	local queue = {}
	if summary and summary.items then
		for _, entry in ipairs(summary.items) do
			if entry.missing > 0 then
				table.insert(queue, { itemID = entry.itemID, missing = entry.missing })
			end
		end
	end

	if #queue == 0 then
		ns:Print("No tienes ítems faltantes para buscar en la AH.")
		return false
	end

	Auction.results = {}
	scanQueue = queue
	scanIndex = 0
	scanTotal = #queue
	isScanning = true
	FireUpdated()
	ScanNext()
	return true
end

function Auction.CancelScan()
	if not isScanning then
		return
	end
	isScanning = false
	currentScanItemID = nil
	scanTimeoutToken = scanTimeoutToken + 1
	FireUpdated()
	ns:Print("Escaneo de AH cancelado.")
end

local function HandleModernCommodityResults(itemID)
	if not (C_AuctionHouse and C_AuctionHouse.GetNumCommoditySearchResults) then
		return
	end
	local okNum, num = pcall(C_AuctionHouse.GetNumCommoditySearchResults, itemID)
	if not okNum or type(num) ~= "number" then
		return
	end
	local offers = {}
	for i = 1, math.min(num, 25) do
		local okRes, info = pcall(C_AuctionHouse.GetCommoditySearchResultInfo, itemID, i)
		if okRes and type(info) == "table" and info.unitPrice and info.unitPrice > 0 then
			local qty = math.max(1, tonumber(info.quantity) or 1)
			table.insert(offers, {
				unitPrice = info.unitPrice,
				totalPrice = info.unitPrice * qty,
				quantity = qty,
			})
		end
	end
	RecordOffers(itemID, offers, true)
	if isScanning and currentScanItemID == itemID then
		FinishCurrentAndAdvance()
	end
end

local function HandleModernItemResults(itemKey)
	local itemID = type(itemKey) == "table" and itemKey.itemID or currentScanItemID
	if not itemID or not (C_AuctionHouse and C_AuctionHouse.GetNumItemSearchResults) then
		return
	end
	local okNum, num = pcall(C_AuctionHouse.GetNumItemSearchResults, itemKey)
	if not okNum or type(num) ~= "number" then
		return
	end
	local offers = {}
	for i = 1, math.min(num, 25) do
		local okRes, info = pcall(C_AuctionHouse.GetItemSearchResultInfo, itemKey, i)
		if okRes and type(info) == "table" and info.buyoutAmount and info.buyoutAmount > 0 then
			local qty = math.max(1, tonumber(info.quantity) or 1)
			table.insert(offers, {
				auctionID = info.auctionID,
				unitPrice = math.floor((info.buyoutAmount / qty) + 0.5),
				totalPrice = info.buyoutAmount,
				quantity = qty,
			})
		end
	end
	RecordOffers(itemID, offers, false)
	if isScanning and currentScanItemID == itemID then
		FinishCurrentAndAdvance()
	end
end

local function CollectLegacyListOffers(targetItemID)
	local offers = {}
	if not (GetNumAuctionItems and GetAuctionItemInfo and GetAuctionItemLink) then
		return offers
	end
	local numBatch = GetNumAuctionItems("list") or 0
	for i = 1, numBatch do
		local link = GetAuctionItemLink("list", i)
		local id = link and ns.Compat and ns.Compat.GetItemIDFromInput(link)
		if id == targetItemID then
			local _, _, count, _, _, _, _, _, _, buyoutPrice = GetAuctionItemInfo("list", i)
			if buyoutPrice and buyoutPrice > 0 then
				local qty = math.max(1, tonumber(count) or 1)
				table.insert(offers, {
					listIndex = i,
					unitPrice = math.floor((buyoutPrice / qty) + 0.5),
					totalPrice = buyoutPrice,
					quantity = qty,
				})
			end
		end
	end
	return offers
end

--- Inicia la compra (o cotización en AH moderna) de un ítem faltante.
function Auction.RequestBuy(itemID, forceOverpriced)
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print("No puedes comprar en la AH durante el combate.")
		return false
	end
	if not Auction.isOpen then
		ns:Print("Abre la Casa de Subastas primero.")
		return false
	end

	local result = Auction.results[itemID]
	if not result or not result.offers or #result.offers == 0 then
		ns:Print("No hay ofertas disponibles para comprar este ítem.")
		return false
	end

	if (ns.db and ns.db.ahBlockOverpriced) and result.overpriced and not forceOverpriced and not (IsShiftKeyDown and IsShiftKeyDown()) then
		local maxPct = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25
		ns:Print(string.format("Compra bloqueada por sobreprecio (+%d%% > +%d%%). Usa Shift+clic en '$' para forzar.", result.pctVsHistory or 0, maxPct))
		return false
	end

	local needed = GetCurrentNeededForItem(itemID)
	if needed <= 0 then
		ns:Print("Ya tienes todas las unidades necesarias en tus bolsas.")
		return false
	end

	local qtyToBuy = math.min(needed, result.availableQty or needed)
	local money = GetMoney and GetMoney() or 0
	local backend = Auction.GetBackend()

	if backend == "modern" then
		if result.isCommodity then
			if money < (result.bestUnitPrice or 0) then
				ns:Print("Oro insuficiente para comprar en la AH.")
				return false
			end
			pendingPurchase = {
				itemID = itemID,
				name = result.name,
				qty = qtyToBuy,
				state = "quoting",
				unitPrice = result.bestUnitPrice,
				totalPrice = result.estimatedTotal,
			}
			FireUpdated()

			local okStart, errStart = pcall(C_AuctionHouse.StartCommoditiesPurchase, itemID, qtyToBuy)
			if not okStart then
				pendingPurchase = nil
				FireUpdated()
				ns:Print("Error al iniciar compra en AH: " .. tostring(errStart))
				return false
			end
			return true
		else
			local offer = result.offers[1]
			if not offer or not offer.auctionID then
				ns:Print("Oferta no disponible. Re-escanea el ítem.")
				return false
			end
			if money < offer.totalPrice then
				ns:Print("Oro insuficiente (" .. ns.Compat.FormatMoney(offer.totalPrice) .. ").")
				return false
			end
			local okBid, errBid = pcall(C_AuctionHouse.PlaceBid, offer.auctionID, offer.totalPrice)
			if okBid then
				ns:Print(string.format("Comprado en AH: %s x%d (%s).", tostring(result.name), offer.quantity, ns.Compat.FormatMoney(offer.totalPrice)))
				return true
			else
				ns:Print("No se pudo completar la compra: " .. tostring(errBid))
				return false
			end
		end
	elseif backend == "legacy" then
		local liveOffers = CollectLegacyListOffers(itemID)
		if #liveOffers == 0 then
			if CanSendAuctionQuery and CanSendAuctionQuery() then
				pcall(QueryAuctionItems, result.name, nil, nil, 0, nil, nil, false, true, nil)
				ns:Print("Cargando listado de " .. tostring(result.name) .. "... haz clic nuevamente para comprar.")
			else
				ns:Print("La AH está ocupada; espera un segundo e intenta de nuevo.")
			end
			return false
		end

		table.sort(liveOffers, function(a, b)
			if a.unitPrice ~= b.unitPrice then
				return a.unitPrice < b.unitPrice
			end
			return a.quantity < b.quantity
		end)

		local chosen = liveOffers[1]
		for _, off in ipairs(liveOffers) do
			if off.quantity <= needed and off.unitPrice <= (chosen.unitPrice * 1.05) then
				chosen = off
				break
			end
		end

		if money < chosen.totalPrice then
			ns:Print("Oro insuficiente (" .. ns.Compat.FormatMoney(chosen.totalPrice) .. ").")
			return false
		end

		local okBuy, errBuy = pcall(PlaceAuctionBid, "list", chosen.listIndex, chosen.totalPrice)
		if okBuy then
			ns:Print(string.format("Comprado en AH: %s x%d (%s).", tostring(result.name), chosen.quantity, ns.Compat.FormatMoney(chosen.totalPrice)))
			return true
		else
			ns:Print("Error al comprar en AH: " .. tostring(errBuy))
			return false
		end
	end

	return false
end

--- Confirma la compra cotizada de commodities en AH moderna (bajo clic del usuario).
function Auction.ConfirmPendingPurchase()
	if not pendingPurchase or pendingPurchase.state ~= "ready" then
		return false
	end
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print("No puedes confirmar compras en combate.")
		return false
	end
	if not Auction.isOpen then
		pendingPurchase = nil
		FireUpdated()
		return false
	end

	local money = GetMoney and GetMoney() or 0
	if money < (pendingPurchase.totalPrice or 0) then
		ns:Print("Oro insuficiente (" .. ns.Compat.FormatMoney(pendingPurchase.totalPrice) .. ").")
		Auction.CancelPendingPurchase()
		return false
	end

	local ok, err = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, pendingPurchase.itemID, pendingPurchase.qty)
	if not ok then
		ns:Print("No se pudo confirmar la compra: " .. tostring(err))
		Auction.CancelPendingPurchase()
		return false
	end
	return true
end

function Auction.CancelPendingPurchase()
	if C_AuctionHouse and C_AuctionHouse.CancelCommoditiesPurchase then
		pcall(C_AuctionHouse.CancelCommoditiesPurchase)
	end
	pendingPurchase = nil
	FireUpdated()
end

local eventFrame = CreateFrame("Frame")
SafeRegisterEvent(eventFrame, "AUCTION_HOUSE_SHOW")
SafeRegisterEvent(eventFrame, "AUCTION_HOUSE_CLOSED")
SafeRegisterEvent(eventFrame, "COMMODITY_SEARCH_RESULTS_UPDATED")
SafeRegisterEvent(eventFrame, "ITEM_SEARCH_RESULTS_UPDATED")
SafeRegisterEvent(eventFrame, "COMMODITY_PRICE_UPDATED")
SafeRegisterEvent(eventFrame, "COMMODITY_PRICE_UNAVAILABLE")
SafeRegisterEvent(eventFrame, "COMMODITY_PURCHASE_SUCCEEDED")
SafeRegisterEvent(eventFrame, "COMMODITY_PURCHASE_FAILED")
SafeRegisterEvent(eventFrame, "AUCTION_ITEM_LIST_UPDATE")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
	if event == "AUCTION_HOUSE_SHOW" then
		Auction.isOpen = true
		FireUpdated()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		Auction.isOpen = false
		isScanning = false
		currentScanItemID = nil
		pendingPurchase = nil
		scanTimeoutToken = scanTimeoutToken + 1
		FireUpdated()
	elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
		if arg1 then
			HandleModernCommodityResults(arg1)
		end
	elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
		if arg1 then
			HandleModernItemResults(arg1)
		end
	elseif event == "COMMODITY_PRICE_UPDATED" then
		if pendingPurchase and pendingPurchase.state == "quoting" then
			pendingPurchase.state = "ready"
			pendingPurchase.unitPrice = tonumber(arg1) or pendingPurchase.unitPrice
			pendingPurchase.totalPrice = tonumber(arg2) or pendingPurchase.totalPrice
			FireUpdated()
		end
	elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
		if pendingPurchase then
			ns:Print("El precio en AH ya no está disponible. Re-escanea.")
			pendingPurchase = nil
			FireUpdated()
		end
	elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
		if pendingPurchase then
			ns:Print(string.format("Comprado en AH: %s x%d (%s).", tostring(pendingPurchase.name), pendingPurchase.qty, ns.Compat.FormatMoney(pendingPurchase.totalPrice)))
			pendingPurchase = nil
			FireUpdated()
		end
	elseif event == "COMMODITY_PURCHASE_FAILED" then
		if pendingPurchase then
			ns:Print("La compra en AH falló o la oferta expiró.")
			pendingPurchase = nil
			FireUpdated()
		end
	elseif event == "AUCTION_ITEM_LIST_UPDATE" then
		if isScanning and currentScanItemID and Auction.GetBackend() == "legacy" then
			local offers = CollectLegacyListOffers(currentScanItemID)
			RecordOffers(currentScanItemID, offers, false)
			FinishCurrentAndAdvance()
		end
	end
end)
