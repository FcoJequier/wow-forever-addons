local addonName, ns = ...

local Compat = {}
ns.Compat = Compat

local NORMAL_BAG_MAX = NUM_BAG_SLOTS or 4

local QUALITY_COLOR_FALLBACK = {
	[0] = { 0.62, 0.62, 0.62 },
	[1] = { 1.00, 1.00, 1.00 },
	[2] = { 0.12, 1.00, 0.00 },
	[3] = { 0.00, 0.44, 0.87 },
	[4] = { 0.64, 0.21, 0.93 },
	[5] = { 1.00, 0.50, 0.00 },
}

--- Indica si el jugador está en combate protegido.
function Compat.InCombat()
	return InCombatLockdown and InCombatLockdown() or false
end

--- Extrae un itemID numérico desde un número, string numérico o itemLink.
function Compat.GetItemIDFromInput(input)
	if type(input) == "number" then
		local id = math.floor(input)
		return id > 0 and id or nil
	end
	if type(input) ~= "string" then
		return nil
	end

	local trimmed = input:match("^%s*(.-)%s*$")
	if not trimmed or trimmed == "" then
		return nil
	end

	local direct = tonumber(trimmed)
	if direct and direct > 0 then
		return math.floor(direct)
	end

	local fromLink = trimmed:match("item:(%d+)")
	if fromLink then
		local id = tonumber(fromLink)
		if id and id > 0 then
			return math.floor(id)
		end
	end

	if C_Item and C_Item.GetItemInfoInstant then
		local ok, itemID = pcall(C_Item.GetItemInfoInstant, trimmed)
		if ok and type(itemID) == "number" and itemID > 0 then
			return itemID
		end
	elseif GetItemInfoInstant then
		local ok, itemID = pcall(GetItemInfoInstant, trimmed)
		if ok and type(itemID) == "number" and itemID > 0 then
			return itemID
		end
	end

	return nil
end

--- Retorna (name, icon, link, maxStack, quality) para un itemID.
function Compat.GetItemDisplayInfo(itemID)
	if not itemID then
		return "Item desconocido", 134400, nil, 1, 1
	end

	local name, icon, link, maxStack, quality

	if C_Item then
		if C_Item.GetItemNameByID then
			local ok, res = pcall(C_Item.GetItemNameByID, itemID)
			if ok and res then
				name = res
			end
		end
		if C_Item.GetItemIconByID then
			local ok, res = pcall(C_Item.GetItemIconByID, itemID)
			if ok and res then
				icon = res
			end
		end
		if C_Item.GetItemInfo then
			local ok, infoName, infoLink, infoQuality, _, _, _, _, infoMaxStack, _, infoIcon = pcall(C_Item.GetItemInfo, itemID)
			if ok then
				name = name or infoName
				link = link or infoLink
				quality = quality or infoQuality
				maxStack = maxStack or infoMaxStack
				icon = icon or infoIcon
			end
		end
	end

	if (not name or not icon or not link or not maxStack) and GetItemInfo then
		local ok, infoName, infoLink, infoQuality, _, _, _, _, infoMaxStack, _, infoIcon = pcall(GetItemInfo, itemID)
		if ok then
			name = name or infoName
			link = link or infoLink
			quality = quality or infoQuality
			maxStack = maxStack or infoMaxStack
			icon = icon or infoIcon
		end
	end

	return name or ("Item #" .. tostring(itemID)), icon or 134400, link, maxStack or 1, quality or 1
end

--- Cantidad disponible únicamente en bolsas del personaje.
function Compat.GetBagItemCount(itemID)
	if not itemID then
		return 0
	end
	if C_Item and C_Item.GetItemCount then
		local ok, count = pcall(C_Item.GetItemCount, itemID, false, false, false)
		if ok and type(count) == "number" then
			return count
		end
		local okSimple, countSimple = pcall(C_Item.GetItemCount, itemID, false)
		if okSimple and type(countSimple) == "number" then
			return countSimple
		end
	elseif GetItemCount then
		local ok, count = pcall(GetItemCount, itemID, false)
		if ok and type(count) == "number" then
			return count
		end
	end
	return 0
end

--- Cantidad estimada en banco (incluyendo bolsas de banco) usando el contador total menos bolsas.
function Compat.GetBankItemCount(itemID)
	if not itemID then
		return 0
	end
	local bagCount = Compat.GetBagItemCount(itemID)
	local totalCount = bagCount

	if C_Item and C_Item.GetItemCount then
		local ok, count = pcall(C_Item.GetItemCount, itemID, true, false, false)
		if ok and type(count) == "number" then
			totalCount = count
		else
			local okSimple, countSimple = pcall(C_Item.GetItemCount, itemID, true)
			if okSimple and type(countSimple) == "number" then
				totalCount = countSimple
			end
		end
	elseif GetItemCount then
		local ok, count = pcall(GetItemCount, itemID, true)
		if ok and type(count) == "number" then
			totalCount = count
		end
	end

	return math.max(0, totalCount - bagCount)
end

--- Retorna (lowestPct, avgPct) de durabilidad entre slots equipados 1..18.
function Compat.GetLowestDurabilityPercent()
	if not GetInventoryItemDurability then
		return 100, 100
	end

	local lowest = 100
	local sumPct = 0
	local count = 0

	for slot = 1, 18 do
		local ok, cur, max = pcall(GetInventoryItemDurability, slot)
		if ok and type(cur) == "number" and type(max) == "number" and max > 0 then
			local pct = math.floor((cur / max) * 100 + 0.5)
			if pct < lowest then
				lowest = pct
			end
			sumPct = sumPct + pct
			count = count + 1
		end
	end

	if count == 0 then
		return 100, 100
	end
	return lowest, math.floor((sumPct / count) + 0.5)
end

--- Retorna (normalFreeSlots, totalFreeSlots) recorriendo bolsas 0..NUM_BAG_SLOTS.
function Compat.GetFreeBagSlots()
	local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not getFree then
		return 0, 0
	end

	local normalFree = 0
	local totalFree = 0

	for bag = 0, NORMAL_BAG_MAX do
		local ok, free, bagType = pcall(getFree, bag)
		if ok and type(free) == "number" and free > 0 then
			totalFree = totalFree + free
			if bag == 0 or bagType == 0 or bagType == nil then
				normalFree = normalFree + free
			end
		end
	end

	return normalFree, totalFree
end

--- Indica si el cursor sostiene actualmente algún ítem.
function Compat.CursorHasItem()
	if not CursorHasItem then
		return false
	end
	local ok, hasItem = pcall(CursorHasItem)
	return ok and (hasItem and true or false) or false
end

--- Retorna el itemID si el cursor sostiene actualmente un ítem.
function Compat.GetCursorItemID()
	if not GetCursorInfo then
		return nil
	end
	local ok, infoType, itemID = pcall(GetCursorInfo)
	if ok and infoType == "item" and type(itemID) == "number" and itemID > 0 then
		return itemID
	end
	return nil
end

--- Cantidad de ítems ofrecidos por el vendedor abierto.
function Compat.GetNumMerchantItems()
	if C_MerchantFrame and C_MerchantFrame.GetNumItems then
		local ok, n = pcall(C_MerchantFrame.GetNumItems)
		if ok and type(n) == "number" then
			return n
		end
	end
	if GetMerchantNumItems then
		local ok, n = pcall(GetMerchantNumItems)
		if ok and type(n) == "number" then
			return n
		end
	end
	return 0
end

--- Normaliza la información de un slot de vendedor: { index, itemID, name, price, stackCount, maxStack, isUsable, numAvailable }.
function Compat.GetMerchantItemInfoByIndex(index)
	if not index then
		return nil
	end

	local name, price, stackCount, numAvailable, isUsable

	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, index)
		if ok and type(info) == "table" then
			name = info.name
			price = info.price
			stackCount = info.stackCount
			numAvailable = info.numAvailable
			isUsable = info.isUsable
		end
	end

	if name == nil and GetMerchantItemInfo then
		local ok, mName, _, mPrice, mQuantity, mNumAvailable, mIsUsable = pcall(GetMerchantItemInfo, index)
		if ok then
			name = mName
			price = mPrice
			stackCount = mQuantity
			numAvailable = mNumAvailable
			isUsable = mIsUsable
		end
	end

	local itemID = nil
	if GetMerchantItemID then
		local ok, id = pcall(GetMerchantItemID, index)
		if ok and type(id) == "number" and id > 0 then
			itemID = id
		end
	end
	if not itemID and GetMerchantItemLink then
		local ok, link = pcall(GetMerchantItemLink, index)
		if ok and link then
			itemID = Compat.GetItemIDFromInput(link)
		end
	end

	if not itemID then
		return nil
	end

	local maxStack = 1
	if GetMerchantItemMaxStack then
		local ok, mMax = pcall(GetMerchantItemMaxStack, index)
		if ok and type(mMax) == "number" and mMax > 0 then
			maxStack = mMax
		end
	end
	if maxStack <= 1 then
		local _, _, _, itemMaxStack = Compat.GetItemDisplayInfo(itemID)
		if itemMaxStack and itemMaxStack > maxStack then
			maxStack = itemMaxStack
		end
	end

	return {
		index = index,
		itemID = itemID,
		name = name or Compat.GetItemDisplayInfo(itemID),
		price = tonumber(price) or 0,
		stackCount = math.max(1, tonumber(stackCount) or 1),
		maxStack = math.max(1, maxStack),
		isUsable = (isUsable ~= false),
		numAvailable = tonumber(numAvailable) or -1,
	}
end

--- Compra en el vendedor abierto (bloqueado en combate).
function Compat.BuyMerchantItem(index, quantity)
	if Compat.InCombat() then
		return false, "InCombatLockdown"
	end
	if not BuyMerchantItem then
		return false, "BuyMerchantItem unavailable"
	end
	local qty = math.max(1, math.floor(tonumber(quantity) or 1))
	local ok, err = pcall(BuyMerchantItem, index, qty)
	if not ok then
		return false, err
	end
	return true, nil
end

--- Lista de bagIDs pertenecientes al banco y sus bolsas.
function Compat.GetBankBagIDs()
	local ids = {}
	local bankContainer = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
	table.insert(ids, bankContainer)

	local numBankBags = NUM_BANKBAGSLOTS or 7
	for i = 1, numBankBags do
		table.insert(ids, NORMAL_BAG_MAX + i)
	end
	return ids
end

--- Número de slots de un contenedor.
function Compat.GetContainerNumSlots(bag)
	local fn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	if not fn then
		return 0
	end
	local ok, slots = pcall(fn, bag)
	if ok and type(slots) == "number" then
		return slots
	end
	return 0
end

--- Información normalizada de un slot de contenedor: { itemID, stackCount, isLocked, quality, hasNoValue }.
function Compat.GetContainerItemInfo(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
		if ok and type(info) == "table" and info.itemID then
			return {
				itemID = info.itemID,
				stackCount = math.max(1, tonumber(info.stackCount) or 1),
				isLocked = info.isLocked and true or false,
				quality = info.quality,
				hasNoValue = info.hasNoValue and true or false,
			}
		end
		return nil
	end

	if GetContainerItemInfo then
		local ok, _, itemCount, locked, quality, _, _, itemLink, _, noValue, itemID = pcall(GetContainerItemInfo, bag, slot)
		if ok then
			local resolvedID = itemID or (itemLink and Compat.GetItemIDFromInput(itemLink))
			if resolvedID then
				return {
					itemID = resolvedID,
					stackCount = math.max(1, tonumber(itemCount) or 1),
					isLocked = locked and true or false,
					quality = quality,
					hasNoValue = noValue and true or false,
				}
			end
		end
	end
	return nil
end

function Compat.UseContainerItem(bag, slot)
	if Compat.InCombat() then
		return false
	end
	local fn = (C_Container and C_Container.UseContainerItem) or UseContainerItem
	if not fn then
		return false
	end
	local ok = pcall(fn, bag, slot)
	return ok
end

function Compat.SplitContainerItem(bag, slot, amount)
	if Compat.InCombat() then
		return false
	end
	local fn = (C_Container and C_Container.SplitContainerItem) or SplitContainerItem
	if not fn then
		return false
	end
	local ok = pcall(fn, bag, slot, amount)
	return ok
end

function Compat.PickupContainerItem(bag, slot)
	if Compat.InCombat() then
		return false
	end
	local fn = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
	if not fn then
		return false
	end
	local ok = pcall(fn, bag, slot)
	return ok
end

local function CanUseSpecialtyBag(itemID, bagType)
	if not itemID or not bagType or bagType == 0 then
		return true
	end
	local getFamily = (C_Item and C_Item.GetItemFamily) or GetItemFamily
	if not getFamily then
		return false
	end
	local ok, family = pcall(getFamily, itemID)
	if not ok or type(family) ~= "number" or family <= 0 then
		return false
	end
	if bit and bit.band then
		return bit.band(family, bagType) ~= 0
	end
	return family == bagType
end

--- Encuentra un slot vacío en las bolsas del jugador (0..NUM_BAG_SLOTS), revisando bolsas normales primero y omitiendo slots reservados.
function Compat.FindEmptyBagSlot(reservedSlots, itemID)
	local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	local specialtyBags = {}

	for bag = 0, NORMAL_BAG_MAX do
		local isNormal = (bag == 0)
		local bagType = nil
		if not isNormal and getFree then
			local ok, _, detectedType = pcall(getFree, bag)
			if ok then
				bagType = detectedType
				if bagType == 0 or bagType == nil then
					isNormal = true
				end
			end
		end
		if isNormal then
			local numSlots = Compat.GetContainerNumSlots(bag)
			for slot = 1, numSlots do
				local key = bag .. ":" .. slot
				if not (reservedSlots and reservedSlots[key]) and not Compat.GetContainerItemInfo(bag, slot) then
					return bag, slot
				end
			end
		else
			table.insert(specialtyBags, { bag = bag, bagType = bagType })
		end
	end

	for _, entry in ipairs(specialtyBags) do
		if CanUseSpecialtyBag(itemID, entry.bagType) then
			local numSlots = Compat.GetContainerNumSlots(entry.bag)
			for slot = 1, numSlots do
				local key = entry.bag .. ":" .. slot
				if not (reservedSlots and reservedSlots[key]) and not Compat.GetContainerItemInfo(entry.bag, slot) then
					return entry.bag, slot
				end
			end
		end
	end

	return nil, nil
end

--- Encuentra un slot vacío en una bolsa normal (compatibilidad con versiones previas).
function Compat.FindEmptyNormalBagSlot(reservedSlots)
	return Compat.FindEmptyBagSlot(reservedSlots)
end

local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"

--- Formatea una cantidad de cobre con iconos nativos de moneda de Blizzard.
function Compat.FormatMoney(copper)
	local total = math.max(0, math.floor((tonumber(copper) or 0) + 0.5))
	local gold = math.floor(total / 10000)
	local silver = math.floor((total % 10000) / 100)
	local cop = total % 100
	local parts = {}
	if gold > 0 then
		parts[#parts + 1] = gold .. GOLD_ICON
	end
	if silver > 0 then
		parts[#parts + 1] = silver .. SILVER_ICON
	end
	if cop > 0 or #parts == 0 then
		parts[#parts + 1] = cop .. COPPER_ICON
	end
	return table.concat(parts, " ")
end

--- Retorna el estado de los buffs temporales de armas (venenos, piedras de afilar, aceites).
function Compat.GetWeaponEnchantStatus()
	local empty = {
		hasMainHand = false,
		mainHandMinutes = 0,
		hasOffHand = false,
		offHandMinutes = 0,
		anyActive = false,
	}
	if not GetWeaponEnchantInfo then
		return empty
	end
	local ok, hasMH, mhExp, _, _, hasOH, ohExp = pcall(GetWeaponEnchantInfo)
	if not ok then
		return empty
	end
	local mhActive = hasMH and true or false
	local mhMinutes = (mhActive and type(mhExp) == "number" and mhExp > 0) and math.ceil(mhExp / 60000) or 0
	local ohActive = hasOH and true or false
	local ohMinutes = (ohActive and type(ohExp) == "number" and ohExp > 0) and math.ceil(ohExp / 60000) or 0
	return {
		hasMainHand = mhActive,
		mainHandMinutes = mhMinutes,
		hasOffHand = ohActive,
		offHandMinutes = ohMinutes,
		anyActive = mhActive or ohActive,
	}
end

--- Indica si el jugador está dentro de una instancia de grupo (mazmorra o raid).
function Compat.IsInGroupInstance()
	if not IsInInstance then
		return false, "none"
	end
	local ok, inInstance, instanceType = pcall(IsInInstance)
	if not ok then
		return false, "none"
	end
	local isGroup = (inInstance == true) and (instanceType == "party" or instanceType == "raid")
	return isGroup, instanceType or "none"
end

--- Retorna (r, g, b) para una calidad de ítem con fallback seguro.
function Compat.GetQualityColor(quality)
	local q = tonumber(quality)
	if q == nil then
		q = 1
	end
	if ITEM_QUALITY_COLORS and type(ITEM_QUALITY_COLORS[q]) == "table" then
		local c = ITEM_QUALITY_COLORS[q]
		if c.r and c.g and c.b then
			return c.r, c.g, c.b
		end
	end
	if C_Item and C_Item.GetItemQualityColor then
		local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q)
		if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
			return r, g, b
		end
	elseif GetItemQualityColor then
		local ok, r, g, b = pcall(GetItemQualityColor, q)
		if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
			return r, g, b
		end
	end
	local fb = QUALITY_COLOR_FALLBACK[q] or QUALITY_COLOR_FALLBACK[1]
	return fb[1], fb[2], fb[3]
end

--- Repara todo el equipo equipado si el vendedor puede reparar y hay oro suficiente.
function Compat.RepairAllItems()
	if Compat.InCombat() then
		return false, 0
	end
	if not (CanMerchantRepair and GetRepairAllCost and RepairAllItems) then
		return false, 0
	end
	local okCan, canRepair = pcall(CanMerchantRepair)
	if not okCan or not canRepair then
		return false, 0
	end
	local okCost, cost, needRepair = pcall(GetRepairAllCost)
	if not okCost or not needRepair then
		return false, 0
	end
	local repairCost = tonumber(cost) or 0
	if repairCost <= 0 then
		return false, 0
	end
	local money = 0
	if GetMoney then
		local okMoney, m = pcall(GetMoney)
		if okMoney and type(m) == "number" then
			money = m
		end
	end
	if money < repairCost then
		return false, 0
	end
	local okRepair = pcall(RepairAllItems)
	if not okRepair then
		return false, 0
	end
	return true, repairCost
end

local function GetItemQualityAndSellPrice(itemID)
	if not itemID then
		return nil, 0
	end
	local quality, sellPrice
	if C_Item and C_Item.GetItemInfo then
		local ok, _, _, q, _, _, _, _, _, _, _, price = pcall(C_Item.GetItemInfo, itemID)
		if ok then
			quality = q
			sellPrice = price
		end
	end
	if (quality == nil or sellPrice == nil) and GetItemInfo then
		local ok, _, _, q, _, _, _, _, _, _, _, price = pcall(GetItemInfo, itemID)
		if ok then
			if quality == nil then
				quality = q
			end
			if sellPrice == nil then
				sellPrice = price
			end
		end
	end
	return quality, tonumber(sellPrice) or 0
end

--- Vende todos los ítems de calidad pobre (gris) vendibles en las bolsas normales.
function Compat.SellJunkItems()
	if Compat.InCombat() then
		return 0, 0
	end
	if not (MerchantFrame and MerchantFrame.IsShown) then
		return 0, 0
	end
	local okMerchant, isMerchantShown = pcall(MerchantFrame.IsShown, MerchantFrame)
	if not okMerchant or not isMerchantShown then
		return 0, 0
	end
	if Compat.CursorHasItem() then
		return 0, 0
	end
	local soldCount = 0
	local totalCopper = 0

	for bag = 0, NORMAL_BAG_MAX do
		local numSlots = Compat.GetContainerNumSlots(bag)
		for slot = 1, numSlots do
			local info = Compat.GetContainerItemInfo(bag, slot)
			if info and info.itemID and not info.isLocked and not info.hasNoValue then
				local itemQuality, sellPrice = GetItemQualityAndSellPrice(info.itemID)
				local quality = (info.quality ~= nil) and info.quality or itemQuality
				if quality == 0 and sellPrice > 0 then
					if Compat.UseContainerItem(bag, slot) then
						local count = math.max(1, tonumber(info.stackCount) or 1)
						soldCount = soldCount + count
						totalCopper = totalCopper + (sellPrice * count)
					end
				end
			end
		end
	end

	return soldCount, totalCopper
end
