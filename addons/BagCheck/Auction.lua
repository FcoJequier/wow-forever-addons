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
local currentScanNeeded = nil
local scanTimeoutToken = 0
local legacyRetryCount = 0
local pendingPurchase = nil
local pendingPurchaseToken = 0

local function SafeRegisterEvent(frame, eventName)
	pcall(frame.RegisterEvent, frame, eventName)
end

local function FireUpdated()
	ns:TriggerCallback("BAGCHECK_AH_UPDATED")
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
	if not (summary and summary.items) then
		return 0
	end
	for _, entry in ipairs(summary.items) do
		if entry.itemID == itemID then
			if entry.ahMissing ~= nil then
				return entry.ahMissing
			end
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

	local needed = (isScanning and currentScanItemID == itemID and currentScanNeeded and currentScanNeeded > 0)
		and currentScanNeeded
		or math.max(1, GetCurrentNeededForItem(itemID))
	local bestUnitPrice = offers[1] and offers[1].unitPrice or nil
	if bestUnitPrice then
		bestUnitPrice = math.max(1, bestUnitPrice)
	end
	local availableQty = 0
	local remaining = needed
	local estimatedTotal = 0

	for _, offer in ipairs(offers) do
		local qty = math.max(1, offer.quantity or 1)
		local unitPrice = math.max(1, tonumber(offer.unitPrice) or 1)
		availableQty = availableQty + qty
		if remaining > 0 then
			if isCommodity then
				local take = math.min(remaining, qty)
				estimatedTotal = estimatedTotal + (take * unitPrice)
				remaining = remaining - take
			else
				local totalPrice = math.max(1, tonumber(offer.totalPrice) or (unitPrice * qty))
				estimatedTotal = estimatedTotal + totalPrice
				remaining = remaining - qty
			end
		end
	end

	local effectiveUnitPrice = nil
	if bestUnitPrice and availableQty > 0 then
		local pricedUnits = math.max(1, math.min(needed, availableQty))
		effectiveUnitPrice = math.max(1, math.floor((estimatedTotal / pricedUnits) + 0.5))
	end

	local name = ns.Compat and ns.Compat.GetItemDisplayInfo(itemID) or ("Item #" .. tostring(itemID))
	if ns.ItemCatalog and ns.ItemCatalog.LearnItem and name and not name:find("^Item #") then
		ns.ItemCatalog.LearnItem(itemID, name, "AH")
	end
	local pctVsHistory = nil
	local prevAvg = nil
	local maxOverprice = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25
	local overpriced = false

	if effectiveUnitPrice and ns.db then
		ns.db.ahPrices = ns.db.ahPrices or {}
		local hist = ns.db.ahPrices[itemID]
		local nowTs = 0
		if time then
			local okTime, t = pcall(time)
			if okTime and type(t) == "number" then
				nowTs = t
			end
		end
		if type(hist) == "table" and type(hist.avgMin) == "number" and hist.avgMin > 0 then
			prevAvg = hist.avgMin
			pctVsHistory = math.floor(((effectiveUnitPrice - prevAvg) / prevAvg) * 100 + 0.5)
			overpriced = (pctVsHistory > maxOverprice)
			if not overpriced and (nowTs - (tonumber(hist.lastSeen) or 0)) >= 60 then
				local samples = math.min(20, (tonumber(hist.samples) or 1) + 1)
				local newAvg = math.floor(((prevAvg * (samples - 1)) + effectiveUnitPrice) / samples + 0.5)
				hist.avgMin = math.max(1, newAvg)
				hist.samples = samples
				hist.lastSeen = nowTs
			end
		else
			ns.db.ahPrices[itemID] = {
				avgMin = math.max(1, effectiveUnitPrice),
				samples = 1,
				lastSeen = nowTs,
			}
		end
	end

	local vendorUnitPrice = (ns.db and ns.db.vendorPrices and ns.db.vendorPrices[itemID]) or nil
	local overVendor = (effectiveUnitPrice ~= nil and vendorUnitPrice ~= nil and effectiveUnitPrice > vendorUnitPrice)

	Auction.results[itemID] = {
		itemID = itemID,
		name = name,
		isCommodity = isCommodity and true or false,
		bestUnitPrice = bestUnitPrice,
		effectiveUnitPrice = effectiveUnitPrice,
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

local function ClearPendingPurchase(skipUpdate)
	local wasCommodity = pendingPurchase and pendingPurchase.isCommodity
	pendingPurchaseToken = pendingPurchaseToken + 1
	pendingPurchase = nil
	if wasCommodity and C_AuctionHouse and C_AuctionHouse.CancelCommoditiesPurchase then
		pcall(C_AuctionHouse.CancelCommoditiesPurchase)
	end
	if not skipUpdate then
		FireUpdated()
	end
end

local function CompletePendingPurchase()
	if not pendingPurchase then
		return false
	end
	local boughtID = pendingPurchase.itemID
	local boughtQty = pendingPurchase.qty or 1
	local boughtName = pendingPurchase.name
	local boughtTotal = pendingPurchase.totalPrice
	pendingPurchaseToken = pendingPurchaseToken + 1
	pendingPurchase = nil
	if ns.Profiles and ns.Profiles.RecordPurchasedMail and boughtID then
		ns.Profiles.RecordPurchasedMail(boughtID, boughtQty)
	end
	ns:Print(ns.Locale.Format("AH_BOUGHT", tostring(boughtName), boughtQty, ns.Compat.FormatMoney(boughtTotal)))
	FireUpdated()
	return true
end

local function OpenReadyConfirmPopup(backend, itemID, dispName, dispIcon, dispQuality, qty, unitPrice, totalPrice, result, isForced, extraField, extraValue)
	pendingPurchaseToken = pendingPurchaseToken + 1
	pendingPurchase = {
		backend = backend,
		isCommodity = false,
		itemID = itemID,
		name = dispName,
		icon = dispIcon,
		quality = dispQuality,
		qty = qty,
		scannedUnitPrice = unitPrice,
		scannedTotal = totalPrice,
		unitPrice = unitPrice,
		totalPrice = totalPrice,
		state = "ready",
		priceChanged = false,
		overpricedNow = false,
		pctOver = result.pctVsHistory,
		maxOverprice = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25,
		forceOverpriced = isForced and true or false,
	}
	pendingPurchase[extraField] = extraValue
	FireUpdated()
	return true
end

local function StartCommodityQuote(itemID, dispName, dispIcon, dispQuality, result, qty, neededTotal, isForced)
	if not (C_AuctionHouse and C_AuctionHouse.StartCommoditiesPurchase) then
		ns:Print(ns.L.AH_COMMODITY_API_UNAVAILABLE)
		return false
	end

	local scannedUnit = result.effectiveUnitPrice or result.bestUnitPrice
	local scannedTotal = result.estimatedTotal or neededTotal

	pendingPurchaseToken = pendingPurchaseToken + 1
	local myPurchaseToken = pendingPurchaseToken
	pendingPurchase = {
		backend = "modern",
		isCommodity = true,
		itemID = itemID,
		name = dispName,
		icon = dispIcon,
		quality = dispQuality,
		qty = qty,
		scannedUnitPrice = scannedUnit,
		scannedTotal = scannedTotal,
		unitPrice = scannedUnit,
		totalPrice = scannedTotal,
		state = "quoting",
		priceChanged = false,
		overpricedNow = false,
		pctOver = result.pctVsHistory,
		maxOverprice = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25,
		forceOverpriced = isForced and true or false,
	}
	FireUpdated()

	local okStart, errStart = pcall(C_AuctionHouse.StartCommoditiesPurchase, itemID, qty)
	if not okStart then
		pendingPurchaseToken = pendingPurchaseToken + 1
		pendingPurchase = nil
		FireUpdated()
		ns:Print(ns.Locale.Format("AH_BUY_START_ERROR", tostring(errStart)))
		return false
	end

	if pendingPurchase and pendingPurchase.state == "quoting" and pendingPurchaseToken == myPurchaseToken and C_Timer and C_Timer.After then
		C_Timer.After(6.0, function()
			if pendingPurchase and pendingPurchase.state == "quoting" and pendingPurchaseToken == myPurchaseToken then
				ClearPendingPurchase(false)
				ns:Print(ns.L.AH_QUOTE_TIMEOUT)
			end
		end)
	end
	return true
end

Auction.PreQuoteNextBuyable = function()
	return false
end

local function FinishCurrentAndAdvance()
	currentScanItemID = nil
	currentScanNeeded = nil
	scanTimeoutToken = scanTimeoutToken + 1

	if not isScanning then
		return
	end

	if scanIndex >= scanTotal then
		isScanning = false
		FireUpdated()
		ns:Print(ns.Locale.Format("AH_SCAN_COMPLETE", scanTotal))
		return
	end

	local expectedToken = scanTimeoutToken
	if C_Timer and C_Timer.After then
		local delay = (Auction.GetBackend() == "modern") and 0.08 or 0.30
		C_Timer.After(delay, function()
			if isScanning and scanTimeoutToken == expectedToken then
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
		currentScanNeeded = nil
		FireUpdated()
		return
	end

	scanIndex = scanIndex + 1
	local entry = scanQueue[scanIndex]
	if not entry then
		isScanning = false
		currentScanItemID = nil
		currentScanNeeded = nil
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

		scanTimeoutToken = scanTimeoutToken + 1
		local expectedToken = scanTimeoutToken

		local function TryLegacyQuery()
			if not isScanning or not Auction.isOpen or scanTimeoutToken ~= expectedToken or currentScanItemID ~= entry.itemID then
				return
			end
			if CanSendAuctionQuery and not CanSendAuctionQuery() then
				legacyRetryCount = legacyRetryCount + 1
				if legacyRetryCount <= 6 and C_Timer and C_Timer.After then
					C_Timer.After(0.4, function()
						if isScanning and scanTimeoutToken == expectedToken then
							TryLegacyQuery()
						end
					end)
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
		currentScanNeeded = nil
		FireUpdated()
	end
end

--- Inicia el escaneo secuencial de todos los ítems faltantes del perfil activo.
function Auction.ScanMissing()
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print(ns.L.AH_COMBAT_SCAN)
		return false
	end
	if not Auction.isOpen then
		ns:Print(ns.L.AH_OPEN_FIRST)
		return false
	end
	local backend = Auction.GetBackend()
	if backend == "none" then
		ns:Print(ns.L.AH_API_UNAVAILABLE)
		return false
	end
	if isScanning then
		return false
	end
	if ns.ItemCatalog and ns.ItemCatalog.IsIndexingAH and ns.ItemCatalog.IsIndexingAH() then
		ns:Print(ns.L.AH_WAIT_LEARN)
		return false
	end

	local summary = ns.Profiles and ns.Profiles.EvaluateChecklist()
	if summary and (summary.missingTotal or 0) > 0 and summary.ahMissingTotal ~= nil and summary.ahMissingTotal == 0 then
		ns:Print(ns.L.AH_ALL_IN_MAIL)
		return false
	end

	local queue = {}
	if summary and summary.items then
		for _, entry in ipairs(summary.items) do
			local need = (entry.ahMissing ~= nil) and entry.ahMissing or (entry.missing or 0)
			if need > 0 then
				table.insert(queue, { itemID = entry.itemID, missing = need })
			end
		end
	end

	if #queue == 0 then
		if summary and (summary.missingTotal or 0) > 0 and (summary.ahMissingTotal or 0) == 0 then
			ns:Print(ns.L.AH_ALL_IN_MAIL)
		else
			ns:Print(ns.L.AH_NO_MISSING_TO_SCAN)
		end
		return false
	end

	if pendingPurchase then
		ClearPendingPurchase(true)
	end

	Auction.results = {}
	scanQueue = queue
	scanIndex = 0
	scanTotal = #queue
	isScanning = true
	scanTimeoutToken = scanTimeoutToken + 1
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
	currentScanNeeded = nil
	legacyRetryCount = 0
	scanTimeoutToken = scanTimeoutToken + 1
	FireUpdated()
	ns:Print(ns.L.AH_SCAN_CANCELLED)
end

local function HandleModernCommodityResults(itemID)
	if not isScanning or not itemID or itemID ~= currentScanItemID then
		return
	end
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
			local unitPrice = math.max(1, math.floor(tonumber(info.unitPrice) + 0.5))
			table.insert(offers, {
				unitPrice = unitPrice,
				totalPrice = unitPrice * qty,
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
	if type(itemKey) ~= "table" or not itemKey.itemID then
		return
	end
	local itemID = itemKey.itemID
	if not isScanning or itemID ~= currentScanItemID then
		return
	end
	if not (C_AuctionHouse and C_AuctionHouse.GetNumItemSearchResults) then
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
				unitPrice = math.max(1, math.floor((info.buyoutAmount / qty) + 0.5)),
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
					unitPrice = math.max(1, math.floor((buyoutPrice / qty) + 0.5)),
					totalPrice = buyoutPrice,
					quantity = qty,
				})
			end
		end
	end
	return offers
end

--- Prepara el pop-up de confirmación de compra en AH (moderno o legacy) para un ítem faltante.
function Auction.RequestBuy(itemID, forceOverpriced)
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print(ns.L.AH_COMBAT_BUY)
		return false
	end
	if not Auction.isOpen then
		ns:Print(ns.L.AH_OPEN_FIRST)
		return false
	end

	local result = itemID and Auction.results[itemID]
	if not result or not result.offers or #result.offers == 0 then
		ns:Print(ns.L.AH_BUY_NO_OFFERS)
		return false
	end

	local shiftDown = false
	if IsShiftKeyDown then
		local okShift, s = pcall(IsShiftKeyDown)
		shiftDown = okShift and (s and true or false) or false
	end
	local isForced = (forceOverpriced and true) or shiftDown
	if (ns.db and ns.db.ahBlockOverpriced) and result.overpriced and not isForced then
		local maxPct = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25
		ns:Print(ns.Locale.Format("AH_BUY_OVERPRICE_BLOCKED", result.pctVsHistory or 0, maxPct))
		return false
	end

	local needed = GetCurrentNeededForItem(itemID)
	if needed <= 0 then
		local inMail = false
		if ns.Profiles and ns.Profiles.EvaluateChecklist then
			local summary = ns.Profiles.EvaluateChecklist()
			if summary and summary.items then
				for _, entry in ipairs(summary.items) do
					if entry.itemID == itemID then
						if entry.inMail or ((entry.missing or 0) > 0 and entry.ahMissing ~= nil and entry.ahMissing <= 0) then
							inMail = true
						end
						break
					end
				end
			end
		end
		ns:Print(inMail and ns.L.AH_ALL_IN_MAIL or ns.L.AH_BUY_ALREADY_ENOUGH)
		return false
	end

	local dispName, dispIcon, _, _, dispQuality
	if ns.Compat and ns.Compat.GetItemDisplayInfo then
		dispName, dispIcon, _, _, dispQuality = ns.Compat.GetItemDisplayInfo(itemID)
	end
	dispName = result.name or dispName or ("Item #" .. tostring(itemID))
	dispIcon = dispIcon or 134400
	dispQuality = dispQuality or 1

	if pendingPurchase then
		Auction.CancelPendingPurchase()
	end

	local qtyToBuy = math.min(needed, result.availableQty or needed)
	local money = 0
	if GetMoney then
		local okMoney, m = pcall(GetMoney)
		if okMoney and type(m) == "number" then
			money = m
		end
	end
	local backend = Auction.GetBackend()

	if backend == "modern" then
		if result.isCommodity then
			local neededTotal = 0
			local rem = qtyToBuy
			for _, off in ipairs(result.offers) do
				if rem <= 0 then
					break
				end
				local q = math.max(1, off.quantity or 1)
				local take = math.min(rem, q)
				neededTotal = neededTotal + (take * math.max(1, off.unitPrice or 1))
				rem = rem - take
			end
			if rem > 0 and #result.offers > 0 then
				local lastPrice = math.max(1, result.offers[#result.offers].unitPrice or result.bestUnitPrice or 1)
				neededTotal = neededTotal + (rem * lastPrice)
			end
			if neededTotal <= 0 then
				neededTotal = result.estimatedTotal or (qtyToBuy * (result.bestUnitPrice or 0))
			end
			if money < (neededTotal or result.bestUnitPrice or 0) then
				ns:Print(ns.Locale.Format("AH_BUY_INSUFFICIENT_GOLD_EST", ns.Compat.FormatMoney(neededTotal or result.bestUnitPrice or 0)))
				return false
			end
			return StartCommodityQuote(itemID, dispName, dispIcon, dispQuality, result, qtyToBuy, neededTotal, isForced)
		else
			local offer = result.offers[1]
			if not offer or not offer.auctionID then
				ns:Print(ns.L.AH_OFFER_UNAVAILABLE)
				return false
			end
			if money < offer.totalPrice then
				ns:Print(ns.Locale.Format("AH_INSUFFICIENT_GOLD", ns.Compat.FormatMoney(offer.totalPrice)))
				return false
			end
			return OpenReadyConfirmPopup(
				"modern",
				itemID,
				dispName,
				dispIcon,
				dispQuality,
				offer.quantity or 1,
				offer.unitPrice,
				offer.totalPrice,
				result,
				isForced,
				"auctionID",
				offer.auctionID
			)
		end
	elseif backend == "legacy" then
		local liveOffers = CollectLegacyListOffers(itemID)
		if #liveOffers == 0 then
			if CanSendAuctionQuery and CanSendAuctionQuery() then
				pcall(QueryAuctionItems, dispName, nil, nil, 0, nil, nil, false, true, nil)
				ns:Print(ns.Locale.Format("AH_LEGACY_LOADING", tostring(dispName)))
			else
				ns:Print(ns.L.AH_LEGACY_BUSY)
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
			ns:Print(ns.Locale.Format("AH_INSUFFICIENT_GOLD", ns.Compat.FormatMoney(chosen.totalPrice)))
			return false
		end

		return OpenReadyConfirmPopup(
			"legacy",
			itemID,
			dispName,
			dispIcon,
			dispQuality,
			chosen.quantity or 1,
			chosen.unitPrice,
			chosen.totalPrice,
			result,
			isForced,
			"listIndex",
			chosen.listIndex
		)
	end

	return false
end

--- Ejecuta la compra pendiente al hacer clic en Confirm Buy dentro del pop-up.
function Auction.ConfirmPendingPurchase()
	if not pendingPurchase or (pendingPurchase.state ~= "ready" and pendingPurchase.state ~= "needs_confirm") then
		return false
	end
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print(ns.L.AH_COMBAT_CONFIRM)
		return false
	end
	if not Auction.isOpen then
		pendingPurchaseToken = pendingPurchaseToken + 1
		pendingPurchase = nil
		FireUpdated()
		return false
	end

	local money = 0
	if GetMoney then
		local okMoney, m = pcall(GetMoney)
		if okMoney and type(m) == "number" then
			money = m
		end
	end
	if money < (pendingPurchase.totalPrice or 0) then
		ns:Print(ns.Locale.Format("AH_INSUFFICIENT_GOLD", ns.Compat.FormatMoney(pendingPurchase.totalPrice)))
		Auction.CancelPendingPurchase()
		return false
	end

	if pendingPurchase.isCommodity then
		if not (C_AuctionHouse and C_AuctionHouse.ConfirmCommoditiesPurchase) then
			Auction.CancelPendingPurchase()
			return false
		end
		pendingPurchase.state = "confirming"
		FireUpdated()

		local ok, err = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, pendingPurchase.itemID, pendingPurchase.qty)
		if not ok then
			ns:Print(ns.Locale.Format("AH_CONFIRM_ERROR", tostring(err)))
			Auction.CancelPendingPurchase()
			return false
		end
		return true
	elseif pendingPurchase.backend == "modern" and pendingPurchase.auctionID then
		if not (C_AuctionHouse and C_AuctionHouse.PlaceBid) then
			Auction.CancelPendingPurchase()
			return false
		end
		local okBid, errBid = pcall(C_AuctionHouse.PlaceBid, pendingPurchase.auctionID, pendingPurchase.totalPrice)
		if okBid then
			return CompletePendingPurchase()
		end
		ns:Print(ns.Locale.Format("AH_BUY_COMPLETE_ERROR", tostring(errBid)))
		Auction.CancelPendingPurchase()
		return false
	elseif pendingPurchase.backend == "legacy" and pendingPurchase.listIndex then
		if not PlaceAuctionBid then
			Auction.CancelPendingPurchase()
			return false
		end
		local okBuy, errBuy = pcall(PlaceAuctionBid, "list", pendingPurchase.listIndex, pendingPurchase.totalPrice)
		if okBuy then
			return CompletePendingPurchase()
		end
		ns:Print(ns.Locale.Format("AH_BUY_ERROR", tostring(errBuy)))
		Auction.CancelPendingPurchase()
		return false
	end

	Auction.CancelPendingPurchase()
	return false
end

function Auction.CancelPendingPurchase()
	ClearPendingPurchase(false)
end

--- Gestiona el clic sobre el botón de compra de una fila abriendo el pop-up de confirmación.
function Auction.HandleRowBuyClick(itemID)
	if not itemID then
		return false
	end
	return Auction.RequestBuy(itemID)
end

--- Devuelve el estado de compra para renderizar el botón de fila sin estados transitorios.
function Auction.GetRowBuyState(itemID, entry)
	if entry and entry.inMail then
		return "in_mail", nil
	end
	local res = itemID and Auction.results[itemID]
	if not res then
		return "not_scanned", nil
	end
	if not res.bestUnitPrice or #(res.offers or {}) == 0 then
		return "no_stock", nil
	end
	if res.overpriced then
		return "overpriced", nil
	end
	return "buy", nil
end

--- Mantiene compatibilidad devolviendo nil para dejar el pie de ventana limpio.
function Auction.GetNextBuyableSummary()
	return nil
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
		ns:TriggerCallback("BAGCHECK_AH_OPENED")
		FireUpdated()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		Auction.isOpen = false
		isScanning = false
		currentScanItemID = nil
		currentScanNeeded = nil
		scanIndex = 0
		scanTotal = 0
		scanQueue = {}
		legacyRetryCount = 0
		Auction.results = {}
		ClearPendingPurchase(true)
		scanTimeoutToken = scanTimeoutToken + 1
		ns:TriggerCallback("BAGCHECK_AH_CLOSED")
		FireUpdated()
	elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
		if isScanning and arg1 and arg1 == currentScanItemID then
			HandleModernCommodityResults(arg1)
		end
	elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
		if isScanning and type(arg1) == "table" and arg1.itemID == currentScanItemID then
			HandleModernItemResults(arg1)
		end
	elseif event == "COMMODITY_PRICE_UPDATED" then
		if pendingPurchase and pendingPurchase.isCommodity and pendingPurchase.state == "quoting" then
			local quotedUnit = tonumber(arg1)
			local quotedTotal = tonumber(arg2)
			local qty = pendingPurchase.qty
			local totalPrice = (quotedTotal and quotedTotal > 0) and math.max(1, math.floor(quotedTotal + 0.5))
				or (quotedUnit and quotedUnit > 0 and qty and qty > 0 and math.max(1, math.floor((quotedUnit * qty) + 0.5)) or pendingPurchase.totalPrice)
			local avgUnit = (totalPrice and qty and qty > 0) and math.max(1, math.floor((totalPrice / qty) + 0.5))
				or quotedUnit or pendingPurchase.unitPrice

			pendingPurchase.totalPrice = totalPrice
			pendingPurchase.unitPrice = avgUnit

			local itemID = pendingPurchase.itemID
			local result = itemID and Auction.results[itemID]
			local hist = (ns.db and ns.db.ahPrices and itemID) and ns.db.ahPrices[itemID] or nil
			local prevAvg = (result and result.prevAvg) or (type(hist) == "table" and tonumber(hist.avgMin)) or nil
			local maxOverprice = (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25

			local priceRose = (pendingPurchase.scannedTotal and pendingPurchase.scannedTotal > 0 and totalPrice and totalPrice > pendingPurchase.scannedTotal) and true or false
			local pct = nil
			if avgUnit and avgUnit > 0 and prevAvg and prevAvg > 0 then
				pct = math.floor(((avgUnit - prevAvg) / prevAvg) * 100 + 0.5)
			end
			local overCap = (ns.db and ns.db.ahBlockOverpriced)
				and not pendingPurchase.forceOverpriced
				and pct ~= nil
				and pct > maxOverprice
				and true or false

			pendingPurchase.priceChanged = priceRose and true or false
			pendingPurchase.overpricedNow = overCap and true or false
			pendingPurchase.pctOver = pct
			pendingPurchase.maxOverprice = maxOverprice
			pendingPurchase.state = (priceRose or overCap) and "needs_confirm" or "ready"
			FireUpdated()
		end
	elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
		if pendingPurchase and pendingPurchase.isCommodity then
			pendingPurchaseToken = pendingPurchaseToken + 1
			pendingPurchase = nil
			ns:Print(ns.L.AH_PRICE_UNAVAILABLE)
			FireUpdated()
		end
	elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
		if pendingPurchase and pendingPurchase.isCommodity then
			CompletePendingPurchase()
		end
	elseif event == "COMMODITY_PURCHASE_FAILED" then
		if pendingPurchase and pendingPurchase.isCommodity then
			pendingPurchaseToken = pendingPurchaseToken + 1
			pendingPurchase = nil
			ns:Print(ns.L.AH_PURCHASE_FAILED)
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
