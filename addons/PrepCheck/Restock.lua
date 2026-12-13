local addonName, ns = ...

local Restock = {}
ns.Restock = Restock

Restock.isMerchantOpen = false
Restock.isBankOpen = false

local pendingNotify = false
local lastAlertTime = nil

local function CacheMerchantPrices()
	if not (ns.db and ns.Compat) then
		return
	end
	ns.db.vendorPrices = ns.db.vendorPrices or {}
	local numItems = ns.Compat.GetNumMerchantItems()
	for index = 1, numItems do
		local info = ns.Compat.GetMerchantItemInfoByIndex(index)
		if info and info.itemID then
			if ns.ItemCatalog and ns.ItemCatalog.LearnItem then
				ns.ItemCatalog.LearnItem(info.itemID, info.name, "Vendedor")
			end
			if info.price and info.price > 0 then
				local unitPrice = math.floor((info.price / math.max(1, info.stackCount or 1)) + 0.5)
				if unitPrice > 0 then
					ns.db.vendorPrices[info.itemID] = unitPrice
				end
			end
		end
	end
end

local function MaybeTriggerPrepAlert(reason)
	if ns.Compat and ns.Compat.InCombat() then
		return false
	end
	local now = GetTime and GetTime() or 0
	if lastAlertTime and (now - lastAlertTime) < 15 then
		return false
	end
	if not (ns.Profiles and ns.Profiles.EvaluateChecklist) then
		return false
	end

	local summary = ns.Profiles.EvaluateChecklist()
	if not summary then
		return false
	end

	local weaponEnchantOk = summary.weaponEnchantOk
	if weaponEnchantOk == nil then
		if ns.db and ns.db.checkWeaponEnchant and ns.Compat and ns.Compat.GetWeaponEnchantStatus then
			local we = ns.Compat.GetWeaponEnchantStatus()
			weaponEnchantOk = we and we.anyActive or false
		else
			weaponEnchantOk = true
		end
	end

	if summary.allReady and weaponEnchantOk then
		return false
	end

	local issues = {}
	if (summary.missingTotal or 0) > 0 then
		table.insert(issues, string.format("faltan %d ítem(s)", summary.missingTotal))
	end
	if summary.durabilityOk == false then
		table.insert(issues, string.format("durabilidad %d%%", summary.durabilityPct or 0))
	end
	if summary.freeSlotsOk == false then
		table.insert(issues, string.format("espacios libres %d", summary.freeSlots or 0))
	end
	if not weaponEnchantOk then
		table.insert(issues, "sin buff de arma")
	end

	if #issues == 0 then
		return false
	end

	lastAlertTime = now
	ns:Print(string.format("Alerta (%s - %s): %s.", tostring(reason or "PrepCheck"), tostring(summary.profileName or "Perfil"), table.concat(issues, ", ")))
	if ns.db and ns.db.autoOpenOnAlert and ns.UI and ns.UI.Show then
		ns.UI.Show()
	end
	return true
end

local function NotifyStateUpdated()
	if pendingNotify then
		return
	end
	pendingNotify = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0.15, function()
			pendingNotify = false
			ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
		end)
	else
		pendingNotify = false
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	end
end

local function BuildMissingMap()
	local summary = ns.Profiles and ns.Profiles.EvaluateChecklist()
	local missingMap = {}
	if not summary then
		return missingMap
	end
	for _, entry in ipairs(summary.items) do
		if entry.missing > 0 then
			missingMap[entry.itemID] = {
				itemID = entry.itemID,
				name = entry.name,
				missing = entry.missing,
			}
		end
	end
	return missingMap
end

--- Calcula qué ítems faltantes del perfil activo vende el NPC actual.
function Restock.GetMerchantRestockPreview()
	local empty = { entries = {}, totalItems = 0, totalCost = 0 }
	if not Restock.isMerchantOpen then
		return empty
	end

	local missingMap = BuildMissingMap()
	if not next(missingMap) then
		return empty
	end

	local numItems = ns.Compat.GetNumMerchantItems()
	local entries = {}
	local seenIDs = {}
	local totalItems = 0
	local totalCost = 0

	for index = 1, numItems do
		local info = ns.Compat.GetMerchantItemInfoByIndex(index)
		if info and missingMap[info.itemID] and not seenIDs[info.itemID] and info.isUsable then
			local needed = missingMap[info.itemID].missing
			local stackCount = math.max(1, info.stackCount or 1)
			local stacksNeeded = math.ceil(needed / stackCount)

			if info.numAvailable and info.numAvailable >= 0 then
				stacksNeeded = math.min(stacksNeeded, info.numAvailable)
			end

			if stacksNeeded > 0 then
				seenIDs[info.itemID] = true
				local unitsBought = stacksNeeded * stackCount
				local cost = stacksNeeded * (info.price or 0)
				totalItems = totalItems + unitsBought
				totalCost = totalCost + cost
				table.insert(entries, {
					index = index,
					itemID = info.itemID,
					name = missingMap[info.itemID].name or info.name,
					stacksNeeded = stacksNeeded,
					stackCount = stackCount,
					maxStack = math.max(1, info.maxStack or stackCount),
					unitsBought = unitsBought,
					cost = cost,
				})
			end
		end
	end

	return {
		entries = entries,
		totalItems = totalItems,
		totalCost = totalCost,
	}
end

--- Compra los ítems faltantes disponibles en el vendedor actual (solo bajo clic del usuario).
function Restock.BuyMissingFromMerchant()
	if ns.Compat.InCombat() then
		ns:Print("No puedes comprar mientras estás en combate.")
		return false
	end
	if not Restock.isMerchantOpen then
		ns:Print("Abre un vendedor primero.")
		return false
	end

	local preview = Restock.GetMerchantRestockPreview()
	if #preview.entries == 0 then
		ns:Print("Este vendedor no tiene ítems faltantes de tu lista.")
		return false
	end

	local money = GetMoney and GetMoney() or 0
	if money < preview.totalCost then
		ns:Print("Oro insuficiente. Necesitas " .. ns.Compat.FormatMoney(preview.totalCost) .. ".")
		return false
	end

	local boughtLines = {}
	for _, entry in ipairs(preview.entries) do
		local remainingStacks = entry.stacksNeeded
		local perPurchaseMax = math.max(1, math.floor(entry.maxStack / entry.stackCount))
		local okAll = true

		while remainingStacks > 0 do
			local chunk = math.min(remainingStacks, perPurchaseMax)
			local ok, err = ns.Compat.BuyMerchantItem(entry.index, chunk)
			if not ok then
				ns:Debug("Error al comprar " .. tostring(entry.name) .. ": " .. tostring(err))
				okAll = false
				break
			end
			remainingStacks = remainingStacks - chunk
		end

		if okAll then
			table.insert(boughtLines, string.format("%s x%d", tostring(entry.name), entry.unitsBought))
		end
	end

	if #boughtLines > 0 then
		ns:Print("Comprado: " .. table.concat(boughtLines, ", ") .. " (" .. ns.Compat.FormatMoney(preview.totalCost) .. ").")
		NotifyStateUpdated()
		return true
	end

	return false
end

--- Calcula qué ítems faltantes del perfil activo están disponibles en el banco abierto.
function Restock.GetBankRestockPreview()
	local empty = { entries = {}, totalItems = 0 }
	if not Restock.isBankOpen then
		return empty
	end

	local missingMap = BuildMissingMap()
	if not next(missingMap) then
		return empty
	end

	local availableByItem = {}
	for _, bag in ipairs(ns.Compat.GetBankBagIDs()) do
		local numSlots = ns.Compat.GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local info = ns.Compat.GetContainerItemInfo(bag, slot)
			if info and info.itemID and missingMap[info.itemID] and not info.isLocked then
				availableByItem[info.itemID] = (availableByItem[info.itemID] or 0) + info.stackCount
			end
		end
	end

	local entries = {}
	local totalItems = 0
	for itemID, data in pairs(missingMap) do
		local inBank = availableByItem[itemID] or 0
		if inBank > 0 then
			local toMove = math.min(data.missing, inBank)
			totalItems = totalItems + toMove
			table.insert(entries, {
				itemID = itemID,
				name = data.name,
				toMove = toMove,
			})
		end
	end

	table.sort(entries, function(a, b)
		return (a.name or "") < (b.name or "")
	end)

	return {
		entries = entries,
		totalItems = totalItems,
	}
end

--- Retira del banco abierto los ítems faltantes del perfil activo (solo bajo clic del usuario).
function Restock.WithdrawMissingFromBank()
	if ns.Compat.InCombat() then
		ns:Print("No puedes retirar del banco en combate.")
		return false
	end
	if not Restock.isBankOpen then
		ns:Print("Abre el banco primero.")
		return false
	end

	local missingMap = BuildMissingMap()
	if not next(missingMap) then
		ns:Print("No tienes ítems faltantes en tu lista.")
		return false
	end

	local remainingByID = {}
	local namesByID = {}
	for itemID, data in pairs(missingMap) do
		remainingByID[itemID] = data.missing
		namesByID[itemID] = data.name
	end

	local movedByID = {}
	local stoppedFull = false

	for _, bag in ipairs(ns.Compat.GetBankBagIDs()) do
		if stoppedFull then
			break
		end
		local numSlots = ns.Compat.GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local info = ns.Compat.GetContainerItemInfo(bag, slot)
			if info and info.itemID and remainingByID[info.itemID] and remainingByID[info.itemID] > 0 and not info.isLocked then
				local need = remainingByID[info.itemID]
				if info.stackCount <= need then
					local freeSlots = ns.Compat.GetFreeBagSlots()
					if freeSlots <= 0 then
						-- Aún podría apilarse si existe stack parcial, pero por seguridad comprobamos UseContainerItem.
						ns:Debug("Sin espacios libres garantizados al retirar stack completo.")
					end
					if ns.Compat.UseContainerItem(bag, slot) then
						remainingByID[info.itemID] = need - info.stackCount
						movedByID[info.itemID] = (movedByID[info.itemID] or 0) + info.stackCount
					end
				else
					local destBag, destSlot = ns.Compat.FindEmptyNormalBagSlot()
					if not destBag then
						stoppedFull = true
						break
					end
					if ns.Compat.SplitContainerItem(bag, slot, need) then
						ns.Compat.PickupContainerItem(destBag, destSlot)
						remainingByID[info.itemID] = 0
						movedByID[info.itemID] = (movedByID[info.itemID] or 0) + need
					end
				end
			end
		end
	end

	local movedLines = {}
	for itemID, count in pairs(movedByID) do
		if count > 0 then
			table.insert(movedLines, string.format("%s x%d", tostring(namesByID[itemID] or itemID), count))
		end
	end

	if #movedLines > 0 then
		ns:Print("Retirado del banco: " .. table.concat(movedLines, ", ") .. ".")
	elseif stoppedFull then
		ns:Print("Tus bolsas están llenas para retirar más ítems.")
	else
		ns:Print("No se encontraron ítems faltantes disponibles en el banco.")
	end

	if stoppedFull and #movedLines > 0 then
		ns:Print("Aviso: se detuvo porque no quedan espacios libres en bolsas normales.")
	end

	NotifyStateUpdated()
	return #movedLines > 0
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("MERCHANT_SHOW")
eventFrame:RegisterEvent("MERCHANT_CLOSED")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:RegisterEvent("BANKFRAME_CLOSED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(eventFrame.RegisterEvent, eventFrame, "READY_CHECK")
pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_ENTERING_WORLD")

eventFrame:SetScript("OnEvent", function(_, event)
	if event == "MERCHANT_SHOW" then
		Restock.isMerchantOpen = true
		CacheMerchantPrices()
		if not (ns.Compat and ns.Compat.InCombat()) then
			if ns.db and ns.db.autoSellJunk and ns.Compat and ns.Compat.SellJunkItems then
				local soldCount, totalCopper = ns.Compat.SellJunkItems()
				if soldCount and soldCount > 0 then
					ns:Print(string.format("Basura vendida (%d ítem(s)): %s.", soldCount, ns.Compat.FormatMoney(totalCopper)))
				end
			end
			if ns.db and ns.db.autoRepair and ns.Compat and ns.Compat.RepairAllItems then
				local repaired, costCopper = ns.Compat.RepairAllItems()
				if repaired then
					ns:Print("Equipo reparado por " .. ns.Compat.FormatMoney(costCopper) .. ".")
				end
			end
		end
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	elseif event == "MERCHANT_CLOSED" then
		Restock.isMerchantOpen = false
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	elseif event == "BANKFRAME_OPENED" then
		Restock.isBankOpen = true
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	elseif event == "BANKFRAME_CLOSED" then
		Restock.isBankOpen = false
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	elseif event == "READY_CHECK" then
		if ns.db and ns.db.readyCheckAlert then
			MaybeTriggerPrepAlert("Ready Check")
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		local inGroupInstance = ns.Compat and ns.Compat.IsInGroupInstance and ns.Compat.IsInGroupInstance()
		if inGroupInstance and ns.db and ns.db.instanceEnterAlert then
			if C_Timer and C_Timer.After then
				C_Timer.After(1.5, function()
					MaybeTriggerPrepAlert("Instancia")
				end)
			else
				MaybeTriggerPrepAlert("Instancia")
			end
		end
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	else
		NotifyStateUpdated()
	end
end)
