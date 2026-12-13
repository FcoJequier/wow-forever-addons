local addonName, ns = ...

local Profiles = {}
ns.Profiles = Profiles

local function EnsureCharProfiles()
	if not ns.charDB then
		return {}
	end
	if type(ns.charDB.profiles) ~= "table" then
		ns.charDB.profiles = {}
	end
	if not next(ns.charDB.profiles) then
		ns.charDB.profiles.Mazmorra = { items = {} }
	end
	if not ns.charDB.activeProfile or not ns.charDB.profiles[ns.charDB.activeProfile] then
		ns.charDB.activeProfile = next(ns.charDB.profiles)
	end
	return ns.charDB.profiles
end

local function Trim(str)
	if type(str) ~= "string" then
		return ""
	end
	return str:match("^%s*(.-)%s*$") or ""
end

local function CopyTableShallow(src)
	local copy = {}
	if type(src) == "table" then
		for k, v in pairs(src) do
			copy[k] = v
		end
	end
	return copy
end

function Profiles.GetActiveProfileName()
	EnsureCharProfiles()
	return ns.charDB and ns.charDB.activeProfile or "Mazmorra"
end

function Profiles.GetActiveProfile()
	local profiles = EnsureCharProfiles()
	local active = Profiles.GetActiveProfileName()
	local profile = profiles[active]
	if type(profile) ~= "table" then
		profile = { items = {} }
		profiles[active] = profile
	end
	if type(profile.items) ~= "table" then
		profile.items = {}
	end
	return profile
end

function Profiles.ListProfileNames()
	local profiles = EnsureCharProfiles()
	local names = {}
	for name in pairs(profiles) do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return a:lower() < b:lower()
	end)
	return names
end

function Profiles.SelectProfile(name)
	local clean = Trim(name)
	if clean == "" then
		return false, "Nombre de perfil inválido."
	end
	local profiles = EnsureCharProfiles()
	if not profiles[clean] then
		return false, "No existe el perfil '" .. clean .. "'."
	end
	ns.charDB.activeProfile = clean
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.CreateProfile(name)
	local clean = Trim(name)
	if clean == "" then
		return false, "Ingresa un nombre válido."
	end
	local profiles = EnsureCharProfiles()
	if profiles[clean] then
		ns.charDB.activeProfile = clean
		ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
		return true, nil
	end
	profiles[clean] = { items = {} }
	ns.charDB.activeProfile = clean
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.DeleteProfile(name)
	local profiles = EnsureCharProfiles()
	local target = Trim(name)
	if target == "" then
		target = Profiles.GetActiveProfileName()
	end
	if not profiles[target] then
		return false, "El perfil no existe."
	end

	local count = 0
	for _ in pairs(profiles) do
		count = count + 1
	end
	if count <= 1 then
		return false, "Debe existir al menos un perfil."
	end

	profiles[target] = nil
	if ns.charDB.activeProfile == target then
		local names = Profiles.ListProfileNames()
		ns.charDB.activeProfile = names[1]
	end
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.CycleProfile(step)
	local names = Profiles.ListProfileNames()
	if #names <= 1 then
		return Profiles.GetActiveProfileName()
	end
	local current = Profiles.GetActiveProfileName()
	local idx = 1
	for i = 1, #names do
		if names[i] == current then
			idx = i
			break
		end
	end
	local delta = (step and step < 0) and -1 or 1
	local nextIdx = ((idx - 1 + delta) % #names) + 1
	ns.charDB.activeProfile = names[nextIdx]
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return ns.charDB.activeProfile
end

function Profiles.SetItem(itemID, qty)
	local id = tonumber(itemID)
	local targetQty = math.floor(tonumber(qty) or 0)
	if not id or id <= 0 then
		return false, "ItemID inválido."
	end
	if targetQty <= 0 then
		return Profiles.RemoveItem(id)
	end
	local profile = Profiles.GetActiveProfile()
	profile.items[id] = math.min(9999, targetQty)
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.RemoveItem(itemID)
	local id = tonumber(itemID)
	if not id then
		return false, "ItemID inválido."
	end
	local profile = Profiles.GetActiveProfile()
	profile.items[id] = nil
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.AdjustItem(itemID, delta)
	local id = tonumber(itemID)
	if not id then
		return false
	end
	local profile = Profiles.GetActiveProfile()
	local current = tonumber(profile.items[id]) or 0
	local nextVal = current + (tonumber(delta) or 0)
	if nextVal < 1 then
		nextVal = 1
	elseif nextVal > 9999 then
		nextVal = 9999
	end
	profile.items[id] = nextVal
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true
end

function Profiles.SaveActiveToTemplate(name)
	local clean = Trim(name)
	if clean == "" then
		clean = Profiles.GetActiveProfileName()
	end
	if not ns.db then
		return false, "Base de datos no inicializada."
	end
	ns.db.sharedTemplates = ns.db.sharedTemplates or {}
	local active = Profiles.GetActiveProfile()
	ns.db.sharedTemplates[clean] = CopyTableShallow(active.items)
	return true, nil
end

function Profiles.ImportTemplate(name, targetProfileName)
	if not (ns.db and ns.db.sharedTemplates) then
		return false, "No hay plantillas compartidas."
	end
	local tpl = ns.db.sharedTemplates[name]
	if type(tpl) ~= "table" then
		return false, "Plantilla no encontrada."
	end
	local destName = Trim(targetProfileName)
	if destName == "" then
		destName = Profiles.GetActiveProfileName()
	end
	local profiles = EnsureCharProfiles()
	profiles[destName] = { items = CopyTableShallow(tpl) }
	ns.charDB.activeProfile = destName
	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.ListTemplates()
	local list = {}
	if ns.db and type(ns.db.sharedTemplates) == "table" then
		for name in pairs(ns.db.sharedTemplates) do
			table.insert(list, name)
		end
		table.sort(list, function(a, b)
			return a:lower() < b:lower()
		end)
	end
	return list
end

--- Aplica al perfil activo un preset escalado por nivel y rol para la clase del jugador.
function Profiles.ApplyClassPreset(roleKey, replaceExisting)
	local classFile = nil
	if UnitClass then
		local ok, _, cf = pcall(UnitClass, "player")
		if ok then
			classFile = cf
		end
	end

	local playerLevel = 60
	if UnitLevel then
		local okLvl, lvl = pcall(UnitLevel, "player")
		if okLvl and type(lvl) == "number" and lvl > 0 then
			playerLevel = lvl
		end
	end

	local preset = (ns.ItemCatalog and ns.ItemCatalog.GetClassPreset) and ns.ItemCatalog.GetClassPreset(classFile, playerLevel, roleKey) or {}
	local profile = Profiles.GetActiveProfile()
	local addedCount = 0

	if replaceExisting then
		profile.items = {}
	end

	if type(preset) == "table" then
		for i = 1, #preset do
			local entry = preset[i]
			local id = entry and tonumber(entry.itemID)
			local qty = entry and math.floor(tonumber(entry.qty) or 0)
			if id and id > 0 and qty > 0 then
				local current = tonumber(profile.items[id])
				if replaceExisting or current == nil or current < qty then
					profile.items[id] = math.min(9999, qty)
					addedCount = addedCount + 1
				end
			end
		end
	end

	ns:TriggerCallback("PREPCHECK_DATA_CHANGED")
	return addedCount, classFile, playerLevel
end

--- Evalúa todos los ítems del perfil activo junto con durabilidad y espacios libres.
function Profiles.EvaluateChecklist()
	local profile = Profiles.GetActiveProfile()
	local items = {}
	local readyCount = 0
	local totalCount = 0
	local missingTotal = 0

	for rawID, rawTarget in pairs(profile.items) do
		local itemID = tonumber(rawID)
		local target = tonumber(rawTarget) or 0
		if itemID and target > 0 then
			local name, icon, link, _, quality = ns.Compat.GetItemDisplayInfo(itemID)
			local bagCount = ns.Compat.GetBagItemCount(itemID)
			local bankCount = ns.Compat.GetBankItemCount(itemID)
			local missing = math.max(0, target - bagCount)
			local status = "ok"
			if missing > 0 then
				status = (bagCount > 0) and "low" or "missing"
				missingTotal = missingTotal + missing
			else
				readyCount = readyCount + 1
			end
			totalCount = totalCount + 1

			table.insert(items, {
				itemID = itemID,
				name = name,
				icon = icon,
				link = link,
				quality = quality or 1,
				bagCount = bagCount,
				bankCount = bankCount,
				target = target,
				missing = missing,
				status = status,
			})
		end
	end

	table.sort(items, function(a, b)
		if (a.missing > 0) ~= (b.missing > 0) then
			return a.missing > 0
		end
		local nameA = (a.name or ""):lower()
		local nameB = (b.name or ""):lower()
		if nameA ~= nameB then
			return nameA < nameB
		end
		return a.itemID < b.itemID
	end)

	local durabilityPct = ns.Compat.GetLowestDurabilityPercent()
	local freeSlots = ns.Compat.GetFreeBagSlots()
	local minDur = (ns.db and ns.db.minDurability) or 80
	local minSlots = (ns.db and ns.db.minFreeSlots) or 6
	local durabilityOk = durabilityPct >= minDur
	local freeSlotsOk = freeSlots >= minSlots
	local weaponEnchant = ns.Compat and ns.Compat.GetWeaponEnchantStatus and ns.Compat.GetWeaponEnchantStatus()
		or { hasMainHand = false, mainHandMinutes = 0, hasOffHand = false, offHandMinutes = 0, anyActive = false }
	local checkWeaponEnchant = (ns.db and ns.db.checkWeaponEnchant) and true or false
	local weaponEnchantOk = (not checkWeaponEnchant) or weaponEnchant.anyActive

	return {
		profileName = Profiles.GetActiveProfileName(),
		items = items,
		readyCount = readyCount,
		totalCount = totalCount,
		missingTotal = missingTotal,
		durabilityPct = durabilityPct,
		durabilityOk = durabilityOk,
		freeSlots = freeSlots,
		freeSlotsOk = freeSlotsOk,
		weaponEnchant = weaponEnchant,
		checkWeaponEnchant = checkWeaponEnchant,
		weaponEnchantOk = weaponEnchantOk,
		allReady = (missingTotal == 0) and durabilityOk and freeSlotsOk and weaponEnchantOk,
	}
end
