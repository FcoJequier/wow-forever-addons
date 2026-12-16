local addonName, ns = ...

local Restock = {}
ns.Restock = Restock

Restock.isMerchantOpen = false
Restock.isBankOpen = false
Restock.isMailOpen = false

local pendingNotify = false
local pendingMailScan = false
local lastAlertTime = nil
local merchantSessionToken = 0
local mailSessionToken = 0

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
		table.insert(issues, ns.Locale.Format("ALERT_MISSING_ITEMS", summary.missingTotal))
	end
	if summary.durabilityOk == false then
		table.insert(issues, ns.Locale.Format("ALERT_LOW_DURABILITY", summary.durabilityPct or 0))
	end
	if summary.freeSlotsOk == false then
		table.insert(issues, ns.Locale.Format("ALERT_LOW_BAG_SLOTS", summary.freeSlots or 0))
	end
	if not weaponEnchantOk then
		table.insert(issues, ns.L.ALERT_NO_WEAPON_BUFF)
	end

	if #issues == 0 then
		return false
	end

	lastAlertTime = now
	ns:Print(ns.Locale.Format("ALERT_SUMMARY", tostring(reason or ns.L.ADDON_NAME), tostring(summary.profileName or ""), table.concat(issues, ", ")))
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
			ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
		end)
	else
		pendingNotify = false
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	end
end

--- Escanea los adjuntos del buzón abierto y sincroniza los conteos pendientes.
function Restock.ScanMailbox()
	if not GetInboxNumItems then
		return
	end
	local okNum, numItems = pcall(GetInboxNumItems)
	if not okNum then
		return
	end

	local counts = {}
	local totalMessages = math.max(0, math.floor(tonumber(numItems) or 0))
	local maxAttachments = ATTACHMENTS_MAX_RECEIVE or 12

	for i = 1, totalMessages do
		for a = 1, maxAttachments do
			local okItem = false
			local itemIDOrNil = nil
			local count = nil
			if GetInboxItem then
				local ok, _, ret2, _, ret4 = pcall(GetInboxItem, i, a)
				if ok then
					okItem = true
					itemIDOrNil = ret2
					count = ret4
				end
			end

			local itemID = nil
			if okItem and type(itemIDOrNil) == "number" and itemIDOrNil > 0 then
				itemID = math.floor(itemIDOrNil)
			elseif GetInboxItemLink and ns.Compat and ns.Compat.GetItemIDFromInput then
				local okLink, link = pcall(GetInboxItemLink, i, a)
				if okLink and link then
					itemID = ns.Compat.GetItemIDFromInput(link)
				end
			end

			if itemID and itemID > 0 then
				local qty = 1
				if type(count) == "number" and count > 0 then
					qty = math.max(1, math.floor(count))
				end
				counts[itemID] = (counts[itemID] or 0) + qty
			end
		end
	end

	if ns.Profiles and ns.Profiles.SyncMailbox then
		ns.Profiles.SyncMailbox(counts)
	end
end

--- Programa un escaneo coalescido del buzón tras 0.15s (con fallback directo).
function Restock.ScheduleMailboxScan()
	if pendingMailScan then
		return
	end
	pendingMailScan = true
	local mySessionToken = mailSessionToken
	if C_Timer and C_Timer.After then
		local okTimer = pcall(C_Timer.After, 0.15, function()
			if mailSessionToken ~= mySessionToken then
				return
			end
			pendingMailScan = false
			Restock.ScanMailbox()
		end)
		if not okTimer then
			pendingMailScan = false
			Restock.ScanMailbox()
		end
	else
		pendingMailScan = false
		Restock.ScanMailbox()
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
					price = info.price or 0,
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
		ns:Print(ns.L.RESTOCK_COMBAT_BUY)
		return false
	end
	if not Restock.isMerchantOpen then
		ns:Print(ns.L.RESTOCK_OPEN_MERCHANT)
		return false
	end

	local preview = Restock.GetMerchantRestockPreview()
	if #preview.entries == 0 then
		ns:Print(ns.L.RESTOCK_MERCHANT_NO_ITEMS)
		return false
	end

	local money = 0
	if GetMoney then
		local okMoney, m = pcall(GetMoney)
		if okMoney and type(m) == "number" then
			money = m
		end
	end
	if money < preview.totalCost then
		ns:Print(ns.Locale.Format("RESTOCK_INSUFFICIENT_GOLD", ns.Compat.FormatMoney(preview.totalCost)))
		return false
	end

	local boughtLines = {}
	local totalUnitsBought = 0
	local actualCopperSpent = 0

	for _, entry in ipairs(preview.entries) do
		local remainingUnits = entry.unitsBought or 0
		local maxStack = math.max(1, entry.maxStack or entry.stackCount or 1)
		local unitCost = 0
		if entry.price and entry.stackCount and entry.stackCount > 0 then
			unitCost = entry.price / entry.stackCount
		elseif entry.unitsBought and entry.unitsBought > 0 then
			unitCost = (entry.cost or 0) / entry.unitsBought
		end
		local actualUnitsBought = 0
		local entryCopperSpent = 0

		while remainingUnits > 0 do
			local chunkUnits = math.min(remainingUnits, maxStack)
			local ok, err = ns.Compat.BuyMerchantItem(entry.index, chunkUnits)
			if not ok then
				ns:Debug("Error al comprar " .. tostring(entry.name) .. ": " .. tostring(err))
				break
			end
			actualUnitsBought = actualUnitsBought + chunkUnits
			entryCopperSpent = entryCopperSpent + (unitCost * chunkUnits)
			remainingUnits = remainingUnits - chunkUnits
		end

		if actualUnitsBought > 0 then
			totalUnitsBought = totalUnitsBought + actualUnitsBought
			actualCopperSpent = actualCopperSpent + math.floor(entryCopperSpent + 0.5)
			table.insert(boughtLines, string.format("%s x%d", tostring(entry.name), actualUnitsBought))
		end
	end

	if totalUnitsBought > 0 then
		ns:Print(ns.Locale.Format("RESTOCK_BOUGHT", table.concat(boughtLines, ", "), ns.Compat.FormatMoney(actualCopperSpent)))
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

--- Calcula el espacio libre disponible en stacks parciales existentes en bolsas del jugador para un itemID.
local function GetAvailablePartialBagSpace(itemID, usedPartialSpace)
	if not (itemID and ns.Compat) then
		return 0
	end
	local _, _, _, maxStack = ns.Compat.GetItemDisplayInfo(itemID)
	maxStack = tonumber(maxStack) or 1
	if maxStack <= 1 then
		return 0
	end

	local totalSpace = 0
	local maxBag = NUM_BAG_SLOTS or 4
	for bag = 0, maxBag do
		local numSlots = ns.Compat.GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local bagInfo = ns.Compat.GetContainerItemInfo(bag, slot)
			if bagInfo and bagInfo.itemID == itemID and not bagInfo.isLocked and bagInfo.stackCount < maxStack then
				totalSpace = totalSpace + (maxStack - bagInfo.stackCount)
			end
		end
	end

	local used = (usedPartialSpace and usedPartialSpace[itemID]) or 0
	return math.max(0, totalSpace - used)
end

--- Retira del banco abierto los ítems faltantes del perfil activo (solo bajo clic del usuario).
function Restock.WithdrawMissingFromBank()
	if ns.Compat.InCombat() then
		ns:Print(ns.L.RESTOCK_COMBAT_BANK)
		return false
	end
	if not Restock.isBankOpen then
		ns:Print(ns.L.RESTOCK_OPEN_BANK)
		return false
	end
	local hasCursorItem = false
	if ns.Compat.CursorHasItem then
		hasCursorItem = ns.Compat.CursorHasItem()
	elseif CursorHasItem then
		local okCursor, cursorVal = pcall(CursorHasItem)
		hasCursorItem = okCursor and (cursorVal and true or false) or false
	end
	if hasCursorItem then
		ns:Print(ns.L.RESTOCK_CURSOR_ITEM)
		return false
	end

	local missingMap = BuildMissingMap()
	if not next(missingMap) then
		ns:Print(ns.L.RESTOCK_NO_MISSING_ITEMS)
		return false
	end

	local remainingByID = {}
	local namesByID = {}
	for itemID, data in pairs(missingMap) do
		remainingByID[itemID] = data.missing
		namesByID[itemID] = data.name
	end

	local movedByID = {}
	local reservedSlots = {}
	local usedPartialSpace = {}
	local stoppedFull = false

	for _, bag in ipairs(ns.Compat.GetBankBagIDs()) do
		local numSlots = ns.Compat.GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local info = ns.Compat.GetContainerItemInfo(bag, slot)
			if info and info.itemID and remainingByID[info.itemID] and remainingByID[info.itemID] > 0 and not info.isLocked then
				local need = remainingByID[info.itemID]
				if info.stackCount <= need then
					local partialSpace = GetAvailablePartialBagSpace(info.itemID, usedPartialSpace)
					if partialSpace >= info.stackCount then
						if ns.Compat.UseContainerItem(bag, slot) then
							usedPartialSpace[info.itemID] = (usedPartialSpace[info.itemID] or 0) + info.stackCount
							remainingByID[info.itemID] = need - info.stackCount
							movedByID[info.itemID] = (movedByID[info.itemID] or 0) + info.stackCount
						end
					else
						local destBag, destSlot = ns.Compat.FindEmptyBagSlot(reservedSlots, info.itemID)
						if destBag then
							if ns.Compat.UseContainerItem(bag, slot) then
								if partialSpace > 0 then
									usedPartialSpace[info.itemID] = (usedPartialSpace[info.itemID] or 0) + partialSpace
								end
								reservedSlots[destBag .. ":" .. destSlot] = true
								remainingByID[info.itemID] = need - info.stackCount
								movedByID[info.itemID] = (movedByID[info.itemID] or 0) + info.stackCount
							end
						else
							stoppedFull = true
						end
					end
				else
					local destBag, destSlot = ns.Compat.FindEmptyBagSlot(reservedSlots, info.itemID)
					if not destBag then
						stoppedFull = true
					elseif ns.Compat.SplitContainerItem(bag, slot, need) then
						local picked = ns.Compat.PickupContainerItem(destBag, destSlot)
						if picked ~= false then
							reservedSlots[destBag .. ":" .. destSlot] = true
							remainingByID[info.itemID] = 0
							movedByID[info.itemID] = (movedByID[info.itemID] or 0) + need
						elseif ClearCursor then
							pcall(ClearCursor)
						end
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
		ns:Print(ns.Locale.Format("RESTOCK_BANK_WITHDRAWN", table.concat(movedLines, ", ")))
	elseif stoppedFull then
		ns:Print(ns.L.RESTOCK_BAGS_FULL)
	else
		ns:Print(ns.L.RESTOCK_BANK_NONE_FOUND)
	end

	if stoppedFull and #movedLines > 0 then
		ns:Print(ns.L.RESTOCK_BANK_PARTIAL_FULL)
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
pcall(eventFrame.RegisterEvent, eventFrame, "MAIL_SHOW")
pcall(eventFrame.RegisterEvent, eventFrame, "MAIL_INBOX_UPDATE")
pcall(eventFrame.RegisterEvent, eventFrame, "MAIL_CLOSED")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
	if event == "MERCHANT_SHOW" then
		Restock.isMerchantOpen = true
		merchantSessionToken = merchantSessionToken + 1
		local mySessionToken = merchantSessionToken
		CacheMerchantPrices()
		if not (ns.Compat and ns.Compat.InCombat()) then
			local soldCount = 0
			if ns.db and ns.db.autoSellJunk and ns.Compat and ns.Compat.SellJunkItems then
				local count, totalCopper = ns.Compat.SellJunkItems()
				soldCount = tonumber(count) or 0
				if soldCount > 0 then
					ns:Print(ns.Locale.Format("RESTOCK_JUNK_SOLD", soldCount, ns.Compat.FormatMoney(totalCopper)))
				end
			end
			if ns.db and ns.db.autoRepair and ns.Compat and ns.Compat.RepairAllItems then
				local function RunAutoRepair()
					if not Restock.isMerchantOpen or merchantSessionToken ~= mySessionToken or (ns.Compat and ns.Compat.InCombat()) then
						return
					end
					if not (ns.db and ns.db.autoRepair and ns.Compat and ns.Compat.RepairAllItems) then
						return
					end
					local repaired, costCopper = ns.Compat.RepairAllItems()
					if repaired then
						ns:Print(ns.Locale.Format("RESTOCK_REPAIRED", ns.Compat.FormatMoney(costCopper)))
						NotifyStateUpdated()
					end
				end

				if soldCount >= 1 and C_Timer and C_Timer.After then
					C_Timer.After(0.5, RunAutoRepair)
				else
					RunAutoRepair()
				end
			end
		end
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "MERCHANT_CLOSED" then
		Restock.isMerchantOpen = false
		merchantSessionToken = merchantSessionToken + 1
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "BANKFRAME_OPENED" then
		Restock.isBankOpen = true
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "BANKFRAME_CLOSED" then
		Restock.isBankOpen = false
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "MAIL_SHOW" then
		Restock.isMailOpen = true
		Restock.ScheduleMailboxScan()
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "MAIL_INBOX_UPDATE" then
		Restock.ScheduleMailboxScan()
	elseif event == "MAIL_CLOSED" then
		Restock.isMailOpen = false
		pendingMailScan = false
		mailSessionToken = mailSessionToken + 1
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	elseif event == "READY_CHECK" then
		if ns.db and ns.db.readyCheckAlert then
			MaybeTriggerPrepAlert(ns.L.ALERT_REASON_READY_CHECK)
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		local isInitialLogin, isReloadingUi = arg1, arg2
		if isReloadingUi then
			return
		end
		local inGroupInstance = ns.Compat and ns.Compat.IsInGroupInstance and ns.Compat.IsInGroupInstance()
		if inGroupInstance and ns.db and ns.db.instanceEnterAlert then
			if C_Timer and C_Timer.After then
				C_Timer.After(1.5, function()
					local stillInInstance = ns.Compat and ns.Compat.IsInGroupInstance and ns.Compat.IsInGroupInstance()
					if stillInInstance and ns.db and ns.db.instanceEnterAlert then
						MaybeTriggerPrepAlert(ns.L.ALERT_REASON_INSTANCE)
					end
				end)
			else
				MaybeTriggerPrepAlert(ns.L.ALERT_REASON_INSTANCE)
			end
		end
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	else
		NotifyStateUpdated()
	end
end)
