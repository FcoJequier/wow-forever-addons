local addonName, ns = ...

local Compat = {}
ns.Compat = Compat

local function GetOwnedItemCount(itemID)
	if not itemID then
		return 0
	end
	if C_Item and C_Item.GetItemCount then
		local ok, count = pcall(C_Item.GetItemCount, itemID, true, false, true)
		if ok and type(count) == "number" then
			return count
		end
		local okSimple, countSimple = pcall(C_Item.GetItemCount, itemID, true)
		if okSimple and type(countSimple) == "number" then
			return countSimple
		end
	elseif GetItemCount then
		local okLegacy, countLegacy = pcall(GetItemCount, itemID, true)
		if okLegacy and type(countLegacy) == "number" then
			return countLegacy
		end
	end
	return 0
end

local function GetItemDisplayInfo(itemID)
	local name, icon
	if C_Item then
		if C_Item.GetItemNameByID then
			local okName, resName = pcall(C_Item.GetItemNameByID, itemID)
			if okName and resName then
				name = resName
			end
		end
		if C_Item.GetItemIconByID then
			local okIcon, resIcon = pcall(C_Item.GetItemIconByID, itemID)
			if okIcon and resIcon then
				icon = resIcon
			end
		end
		if (not name or not icon) and C_Item.GetItemInfo then
			local okInfo, infoName, _, _, _, _, _, _, _, _, infoIcon = pcall(C_Item.GetItemInfo, itemID)
			if okInfo then
				name = name or infoName
				icon = icon or infoIcon
			end
		end
	end
	if (not name or not icon) and GetItemInfo then
		local okInfo, infoName, _, _, _, _, _, _, _, _, infoIcon = pcall(GetItemInfo, itemID)
		if okInfo then
			name = name or infoName
			icon = icon or infoIcon
		end
	end
	return name or ("Item #" .. tostring(itemID)), icon or 134400
end

--- Verifica si ProfessionsFrame está abierto con la profesión de Encantamiento.
function Compat.IsEnchantingOpen()
	if not (ProfessionsFrame and ProfessionsFrame:IsShown()) then
		return false
	end
	if not (C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo) then
		return false
	end
	local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
	if not ok or type(info) ~= "table" then
		return false
	end
	return info.professionID == ns.ENCHANTING_PROFESSION_ID
end

--- Retorna el formulario SchematicForm de la página de fabricación si existe.
function Compat.GetSchematicForm()
	if ProfessionsFrame and ProfessionsFrame.CraftingPage then
		return ProfessionsFrame.CraftingPage.SchematicForm
	end
	return nil
end

--- Retorna la información de receta seleccionada si es una receta de encantamiento válida.
function Compat.GetSelectedRecipeInfo()
	local form = Compat.GetSchematicForm()
	if not (form and form.GetRecipeInfo) then
		return nil
	end
	local ok, info = pcall(form.GetRecipeInfo, form)
	if not ok or type(info) ~= "table" then
		return nil
	end
	if info.recipeID and info.isEnchantingRecipe then
		return info
	end
	return nil
end

--- Construye una tabla normalizada de ítem objetivo a partir de un ItemLocation válido.
function Compat.BuildTargetFromLocation(itemLocation)
	if not (itemLocation and itemLocation.IsValid and itemLocation:IsValid()) then
		return nil
	end
	if not C_Item then
		return nil
	end

	local okGuid, guid = pcall(C_Item.GetItemGUID, itemLocation)
	if not okGuid or not guid then
		return nil
	end

	local okID, itemID = pcall(C_Item.GetItemID, itemLocation)
	local okName, name = pcall(C_Item.GetItemName, itemLocation)
	local okIcon, icon = pcall(C_Item.GetItemIcon, itemLocation)
	local okLink, link = pcall(C_Item.GetItemLink, itemLocation)

	local isEquipped = false
	if itemLocation.IsEquipmentSlot then
		local okEquip, equipVal = pcall(itemLocation.IsEquipmentSlot, itemLocation)
		if okEquip and equipVal then
			isEquipped = true
		end
	end

	local equipSlot = nil
	if isEquipped and itemLocation.GetEquipmentSlot then
		local okSlot, slotVal = pcall(itemLocation.GetEquipmentSlot, itemLocation)
		if okSlot then
			equipSlot = slotVal
		end
	end

	local bagID, slotIndex = nil, nil
	if itemLocation.GetBagAndSlot then
		local okBag, b, s = pcall(itemLocation.GetBagAndSlot, itemLocation)
		if okBag then
			bagID = b
			slotIndex = s
		end
	end

	return {
		guid = guid,
		itemID = okID and itemID or nil,
		name = okName and name or nil,
		icon = okIcon and icon or nil,
		link = okLink and link or nil,
		isEquipped = isEquipped,
		equipSlot = equipSlot,
		bagID = bagID,
		slotIndex = slotIndex,
		itemLocation = itemLocation,
	}
end

--- Busca un ítem por GUID recorriendo slots equipados (1..19) y bolsas (0..NUM_BAG_SLOTS).
function Compat.ResolveTargetByGUID(guid)
	if not guid or guid == "" then
		return nil
	end
	if not (ItemLocation and C_Item and C_Item.GetItemGUID) then
		return nil
	end

	for slot = 1, 19 do
		local loc = ItemLocation:CreateFromEquipmentSlot(slot)
		if loc and loc:IsValid() then
			local okGuid, itemGUID = pcall(C_Item.GetItemGUID, loc)
			if okGuid and itemGUID == guid then
				return Compat.BuildTargetFromLocation(loc)
			end
		end
	end

	local getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	if getNumSlots then
		local maxBag = NUM_BAG_SLOTS or 4
		for bag = 0, maxBag do
			local numSlots = getNumSlots(bag) or 0
			for slot = 1, numSlots do
				local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
				if loc and loc:IsValid() then
					local okGuid, itemGUID = pcall(C_Item.GetItemGUID, loc)
					if okGuid and itemGUID == guid then
						return Compat.BuildTargetFromLocation(loc)
					end
				end
			end
		end
	end

	return nil
end

--- Lee la asignación nativa del slot de encantamiento en ProfessionsFrame.
--- En WoW: Forever `GetEnchantAllocation()` devuelve un ItemMixin (`.bagID` es nil).
function Compat.GetNativeEnchantTarget()
	local form = Compat.GetSchematicForm()
	if not (form and form.transaction and form.transaction.GetEnchantAllocation) then
		return nil
	end
	local ok, alloc = pcall(form.transaction.GetEnchantAllocation, form.transaction)
	if not ok or type(alloc) ~= "table" then
		return nil
	end

	local loc = nil
	if alloc.GetItemLocation then
		local okLoc, resLoc = pcall(alloc.GetItemLocation, alloc)
		if okLoc then
			loc = resLoc
		end
	elseif alloc.IsValid then
		loc = alloc
	end

	if loc and loc.IsValid and loc:IsValid() then
		return Compat.BuildTargetFromLocation(loc)
	end

	if alloc.GetItemGUID then
		local okGuid, guid = pcall(alloc.GetItemGUID, alloc)
		if okGuid and guid then
			return Compat.ResolveTargetByGUID(guid)
		end
	end

	return nil
end

--- Sincroniza un ItemLocation hacia la transacción nativa de ProfessionsFrame.
function Compat.SetNativeEnchantTarget(itemLocation)
	if not (itemLocation and itemLocation.IsValid and itemLocation:IsValid()) then
		return false
	end
	local form = Compat.GetSchematicForm()
	if not (form and form.transaction and form.transaction.SetEnchantAllocation) then
		return false
	end

	local updated = false
	if Item and Item.CreateFromItemLocation then
		local okItem, itemMixin = pcall(Item.CreateFromItemLocation, Item, itemLocation)
		if okItem and itemMixin then
			local okSet = pcall(form.transaction.SetEnchantAllocation, form.transaction, itemMixin)
			if okSet then
				updated = true
			end
		end
	end

	if not updated then
		local okDirect = pcall(form.transaction.SetEnchantAllocation, form.transaction, itemLocation)
		if okDirect then
			updated = true
		end
	end

	if updated then
		if form.enchantSlot and form.enchantSlot.Update then
			pcall(form.enchantSlot.Update, form.enchantSlot)
		end
		if form.UpdateDetailsStats then
			pcall(form.UpdateDetailsStats, form)
		end
	end

	return updated
end

--- Obtiene y normaliza los ítems elegibles para encantar una receta dada.
function Compat.GetEligibleTargets(recipeID)
	if not recipeID or not (C_TradeSkillUI and C_TradeSkillUI.GetEnchantItems) then
		return {}
	end

	local ok, rawItems = pcall(C_TradeSkillUI.GetEnchantItems, recipeID)
	if not ok or type(rawItems) ~= "table" then
		return {}
	end

	local results = {}
	local seen = {}

	for _, entry in ipairs(rawItems) do
		local target = nil
		if type(entry) == "string" then
			target = Compat.ResolveTargetByGUID(entry)
		elseif type(entry) == "table" then
			if entry.IsValid and entry:IsValid() then
				target = Compat.BuildTargetFromLocation(entry)
			end
			if not target and entry.location and entry.location.IsValid and entry.location:IsValid() then
				target = Compat.BuildTargetFromLocation(entry.location)
			end
			if not target and entry.GetItemLocation then
				local okLoc, loc = pcall(entry.GetItemLocation, entry)
				if okLoc and loc and loc.IsValid and loc:IsValid() then
					target = Compat.BuildTargetFromLocation(loc)
				end
			end
			if not target and (entry.guid or entry.itemGUID) then
				target = Compat.ResolveTargetByGUID(entry.guid or entry.itemGUID)
			end
		end

		if target and target.guid and not seen[target.guid] then
			seen[target.guid] = true
			table.insert(results, target)
		end
	end

	table.sort(results, function(a, b)
		if a.isEquipped ~= b.isEquipped then
			return a.isEquipped
		end
		if a.isEquipped and (a.equipSlot or 99) ~= (b.equipSlot or 99) then
			return (a.equipSlot or 99) < (b.equipSlot or 99)
		end
		local nameA = a.name or ""
		local nameB = b.name or ""
		if nameA ~= nameB then
			return nameA < nameB
		end
		local bagA, bagB = a.bagID or 99, b.bagID or 99
		if bagA ~= bagB then
			return bagA < bagB
		end
		local slotA, slotB = a.slotIndex or 99, b.slotIndex or 99
		if slotA ~= slotB then
			return slotA < slotB
		end
		return (a.guid or "") < (b.guid or "")
	end)

	return results
end

--- Calcula materiales disponibles, cantidad máxima fabricable y estado de herramientas.
function Compat.GetReagentStatus(recipeID)
	local emptyResult = {
		maxCraftable = 0,
		craftable = false,
		reagents = {},
		missingTool = false,
	}

	if not recipeID or not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then
		return emptyResult
	end

	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
	if not ok or type(schematic) ~= "table" then
		return emptyResult
	end

	local basicType = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	local reagents = {}
	local minCraftable = nil

	if type(schematic.reagentSlotSchematics) == "table" then
		for _, slot in ipairs(schematic.reagentSlotSchematics) do
			local firstReagent = slot and slot.reagents and slot.reagents[1]
			local isBasic = (basicType ~= nil and slot.reagentType == basicType) or (slot and slot.reagentType == nil)
			local isRequired = slot and (slot.required ~= false)
			if isBasic and isRequired and firstReagent and firstReagent.itemID then
				local itemID = firstReagent.itemID
				local required = tonumber(slot.quantityRequired) or 1
				if required < 1 then
					required = 1
				end
				local owned = GetOwnedItemCount(itemID)
				local itemName, itemIcon = GetItemDisplayInfo(itemID)
				local possible = math.floor(owned / required)
				if minCraftable == nil or possible < minCraftable then
					minCraftable = possible
				end
				table.insert(reagents, {
					itemID = itemID,
					name = itemName,
					icon = itemIcon,
					required = required,
					owned = owned,
				})
			end
		end
	end

	local maxCraftable = minCraftable or 0
	if #reagents == 0 and C_TradeSkillUI.GetRecipeInfo then
		local okInfo, recipeInfo = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
		if okInfo and type(recipeInfo) == "table" and type(recipeInfo.numAvailable) == "number" then
			maxCraftable = recipeInfo.numAvailable
		end
	end

	local missingTool = false
	if C_TradeSkillUI.GetRecipeRequirements then
		local okReq, reqs = pcall(C_TradeSkillUI.GetRecipeRequirements, recipeID)
		if okReq and type(reqs) == "table" then
			for _, req in ipairs(reqs) do
				if req and req.met == false then
					missingTool = true
					break
				end
			end
		end
	end

	return {
		maxCraftable = maxCraftable,
		craftable = (not missingTool) and (maxCraftable >= 1),
		reagents = reagents,
		missingTool = missingTool,
	}
end

--- Ejecuta el encantamiento sobre un ItemLocation válido fuera de combate.
function Compat.CraftEnchant(recipeID, itemLocation, numCasts)
	if InCombatLockdown and InCombatLockdown() then
		return false, "InCombatLockdown"
	end
	if not recipeID then
		return false, "Missing recipeID"
	end
	if not (itemLocation and itemLocation.IsValid and itemLocation:IsValid()) then
		return false, "Invalid itemLocation"
	end
	if not (C_TradeSkillUI and C_TradeSkillUI.CraftEnchant) then
		return false, "CraftEnchant unavailable"
	end

	local count = math.max(1, math.floor(tonumber(numCasts) or 1))
	local ok, result = pcall(C_TradeSkillUI.CraftEnchant, recipeID, count, {}, itemLocation)
	if not ok then
		return false, result
	end
	if result == false then
		return false, "CraftEnchant returned false"
	end
	return true, nil
end

local function GetPopupText(popup)
	if not popup then
		return nil
	end
	if popup.text and type(popup.text.GetText) == "function" then
		return popup.text:GetText()
	end
	if type(popup.GetName) == "function" then
		local name = popup:GetName()
		if name and _G and _G[name .. "Text"] and type(_G[name .. "Text"].GetText) == "function" then
			return _G[name .. "Text"]:GetText()
		end
	end
	return nil
end

local function IsEnchantReplaceDialog(which, popup)
	if type(which) == "string" and which:upper():find("ENCHANT") ~= nil then
		return true
	end
	local text = GetPopupText(popup)
	if type(text) == "string" and text ~= "" then
		local lower = text:lower()
		if lower:find("replace") and lower:find("\"") then
			return true
		end
	end
	return false
end

--- Busca y devuelve el popup de confirmación de reemplazo visible y su identificador `which`.
function Compat.FindReplacePopup()
	if StaticPopup_ForEachShownDialog then
		local foundPopup, foundWhich
		pcall(StaticPopup_ForEachShownDialog, function(popup)
			if not foundPopup and popup and popup.IsShown and popup:IsShown() then
				if IsEnchantReplaceDialog(popup.which, popup) then
					foundPopup = popup
					foundWhich = popup.which
				end
			end
		end)
		if foundPopup then
			return foundPopup, foundWhich
		end
	end

	local maxDialogs = STATICPOPUP_NUMDIALOGS or 4
	for i = 1, maxDialogs do
		local popup = _G and _G["StaticPopup" .. i]
		if popup and popup.IsShown and popup:IsShown() then
			if IsEnchantReplaceDialog(popup.which, popup) then
				return popup, popup.which
			end
		end
	end

	if StaticPopup_Visible then
		local candidates = { "REPLACE_ENCHANT", "REPLACE_TRADESKILL_ENCHANT", "CONFIRM_REPLACE_ENCHANT", "TRADE_REPLACE_ENCHANT" }
		for _, which in ipairs(candidates) do
			local popup = StaticPopup_Visible(which)
			if popup then
				return popup, which
			end
		end
	end

	return nil, nil
end

--- Verifica si el diálogo de confirmación de reemplazo de encantamiento está visible.
function Compat.IsReplacePopupVisible()
	local popup = Compat.FindReplacePopup()
	return popup ~= nil
end

--- Oculta el diálogo de confirmación de reemplazo visible (si existe).
function Compat.HideReplacePopup()
	local _, which = Compat.FindReplacePopup()
	if StaticPopup_Hide then
		StaticPopup_Hide(which or "REPLACE_ENCHANT")
	end
end

--- Confirma el reemplazo del encantamiento actual y opcionalmente oculta el popup.
function Compat.ConfirmReplaceEnchant(hidePopup)
	local popup, which = Compat.FindReplacePopup()
	local replaceFn = (C_Item and C_Item.ReplaceEnchant) or ReplaceEnchant
	if replaceFn then
		local ok = pcall(replaceFn)
		if ok then
			if hidePopup ~= false and StaticPopup_Hide then
				StaticPopup_Hide(which or "REPLACE_ENCHANT")
			end
			return true
		end
	end

	if popup and which and StaticPopupDialogs and StaticPopupDialogs[which] then
		local dialog = StaticPopupDialogs[which]
		if type(dialog.OnAccept) == "function" then
			local callOk, preventHide = pcall(dialog.OnAccept, popup, popup.data, popup.data2)
			if callOk then
				if hidePopup ~= false and not preventHide and StaticPopup_Hide then
					StaticPopup_Hide(which)
				end
				return true
			end
		end
	end

	return false
end

--- Hace clic en el botón 1 (Yes/Accept) del popup de reemplazo de encantamiento visible.
function Compat.ClickReplacePopupButton()
	local popup = Compat.FindReplacePopup()
	if popup then
		local btn = (popup.GetButton1 and popup:GetButton1())
			or popup.button1
			or (popup.GetName and _G and _G[tostring(popup:GetName()) .. "Button1"])
		if btn and type(btn.Click) == "function" then
			local shown = (not btn.IsShown) or btn:IsShown()
			if shown then
				local ok = pcall(btn.Click, btn)
				if ok then
					return true
				end
			end
		end
	end
	return Compat.ConfirmReplaceEnchant(true)
end

--- Devuelve un objetivo predeterminado inteligente (primero equipado; si no, único en bolsas).
function Compat.GetDefaultTarget(recipeID)
	local targets = Compat.GetEligibleTargets(recipeID)
	if not targets or #targets == 0 then
		return nil
	end
	for i = 1, #targets do
		if targets[i].isEquipped then
			return targets[i]
		end
	end
	if #targets == 1 then
		return targets[1]
	end
	return nil
end

--- Devuelve el nivel de habilidad actual y máximo de la profesión abierta.
function Compat.GetCurrentSkillLevel()
	if C_TradeSkillUI and type(C_TradeSkillUI.GetBaseProfessionInfo) == "function" then
		local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
		if ok and type(info) == "table" then
			return tonumber(info.skillLevel) or 0, tonumber(info.maxSkillLevel) or 0
		end
	end
	return 0, 0
end
