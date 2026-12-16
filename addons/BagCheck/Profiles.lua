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

local function EnsureMailCounts()
	if not ns.charDB then
		return {}
	end
	if type(ns.charDB.mailCounts) ~= "table" then
		ns.charDB.mailCounts = {}
	end
	return ns.charDB.mailCounts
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
	if not ns.charDB then
		return false, ns.L.ERR_DB_NOT_INIT
	end
	local clean = Trim(name)
	if clean == "" then
		return false, ns.L.ERR_PROFILE_INVALID_NAME
	end
	local profiles = EnsureCharProfiles()
	if not profiles[clean] then
		return false, ns.Locale.Format("ERR_PROFILE_NOT_FOUND", clean)
	end
	ns.charDB.activeProfile = clean
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.CreateProfile(name)
	if not ns.charDB then
		return false, ns.L.ERR_DB_NOT_INIT
	end
	local clean = Trim(name)
	if clean == "" then
		return false, ns.L.ERR_PROFILE_ENTER_VALID_NAME
	end
	local profiles = EnsureCharProfiles()
	if profiles[clean] then
		ns.charDB.activeProfile = clean
		ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
		return true, nil
	end
	profiles[clean] = { items = {} }
	ns.charDB.activeProfile = clean
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.DeleteProfile(name)
	if not ns.charDB then
		return false, ns.L.ERR_DB_NOT_INIT
	end
	local profiles = EnsureCharProfiles()
	local target = Trim(name)
	if target == "" then
		target = Profiles.GetActiveProfileName()
	end
	if not profiles[target] then
		return false, ns.L.ERR_PROFILE_DOES_NOT_EXIST
	end

	local count = 0
	for _ in pairs(profiles) do
		count = count + 1
	end
	if count <= 1 then
		return false, ns.L.ERR_PROFILE_MIN_ONE
	end

	profiles[target] = nil
	if ns.charDB.activeProfile == target then
		local names = Profiles.ListProfileNames()
		ns.charDB.activeProfile = names[1]
	end
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.CycleProfile(step)
	if not ns.charDB then
		return false, ns.L.ERR_DB_NOT_INIT
	end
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
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return ns.charDB.activeProfile
end

function Profiles.SetItem(itemID, qty)
	local id = tonumber(itemID)
	id = id and math.floor(id)
	local targetQty = math.floor(tonumber(qty) or 0)
	if not id or id <= 0 then
		return false, ns.L.ERR_INVALID_ITEM_ID
	end
	if targetQty <= 0 then
		return Profiles.RemoveItem(id)
	end
	local profile = Profiles.GetActiveProfile()
	profile.items[id] = math.min(9999, targetQty)
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.RemoveItem(itemID)
	local id = tonumber(itemID)
	id = id and math.floor(id)
	if not id or id <= 0 then
		return false, ns.L.ERR_INVALID_ITEM_ID
	end
	local profile = Profiles.GetActiveProfile()
	profile.items[id] = nil
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true, nil
end

function Profiles.AdjustItem(itemID, delta)
	local id = tonumber(itemID)
	id = id and math.floor(id)
	if not id or id <= 0 then
		return false
	end
	local profile = Profiles.GetActiveProfile()
	if profile.items[id] == nil then
		return false
	end
	local current = tonumber(profile.items[id]) or 0
	local nextVal = current + (tonumber(delta) or 0)
	if nextVal < 1 then
		nextVal = 1
	elseif nextVal > 9999 then
		nextVal = 9999
	end
	profile.items[id] = nextVal
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return true
end

function Profiles.SaveActiveToTemplate(name)
	local clean = Trim(name)
	if clean == "" then
		clean = Profiles.GetActiveProfileName()
	end
	if not ns.db then
		return false, ns.L.ERR_DB_NOT_INIT
	end
	ns.db.sharedTemplates = ns.db.sharedTemplates or {}
	local active = Profiles.GetActiveProfile()
	ns.db.sharedTemplates[clean] = CopyTableShallow(active.items)
	return true, nil
end

function Profiles.ImportTemplate(name, targetProfileName)
	if not ns.charDB then
		return false, ns.L.ERR_DB_NOT_INIT
	end
	if not (ns.db and ns.db.sharedTemplates) then
		return false, ns.L.ERR_NO_SHARED_TEMPLATES
	end
	local tpl = ns.db.sharedTemplates[name]
	if type(tpl) ~= "table" then
		return false, ns.L.ERR_TEMPLATE_NOT_FOUND
	end
	local destName = Trim(targetProfileName)
	if destName == "" then
		destName = Profiles.GetActiveProfileName()
	end
	local profiles = EnsureCharProfiles()
	profiles[destName] = { items = CopyTableShallow(tpl) }
	ns.charDB.activeProfile = destName
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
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

	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return addedCount, classFile, playerLevel
end

--- Retorna la cantidad pendiente en el buzón para un itemID.
function Profiles.GetMailCount(itemID)
	local id = tonumber(itemID)
	id = id and math.floor(id)
	if not id or id <= 0 then
		return 0
	end
	local counts = EnsureMailCounts()
	return math.max(0, math.floor(tonumber(counts[id]) or 0))
end

--- Registra unidades compradas en subasta como pendientes de recoger en el buzón.
function Profiles.RecordPurchasedMail(itemID, qty)
	local id = tonumber(itemID)
	id = id and math.floor(id)
	local addQty = math.floor(tonumber(qty) or 0)
	if not id or id <= 0 or addQty <= 0 then
		return 0
	end
	if not ns.charDB then
		return 0
	end
	local counts = EnsureMailCounts()
	counts[id] = math.max(0, math.floor(tonumber(counts[id]) or 0)) + addQty
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return counts[id]
end

--- Reemplaza los conteos de correo con un mapa sanitizado leído del buzón abierto.
function Profiles.SyncMailbox(countsByItemID)
	local clean = {}
	if type(countsByItemID) == "table" then
		for rawID, rawTotal in pairs(countsByItemID) do
			local id = tonumber(rawID)
			id = id and math.floor(id)
			local total = math.floor(tonumber(rawTotal) or 0)
			if id and id > 0 and total > 0 then
				clean[id] = (clean[id] or 0) + total
			end
		end
	end
	if ns.charDB then
		ns.charDB.mailCounts = clean
	end
	ns:TriggerCallback("BAGCHECK_DATA_CHANGED")
	return clean
end

--- Evalúa todos los ítems del perfil activo junto con durabilidad y espacios libres.
function Profiles.EvaluateChecklist()
	local profile = Profiles.GetActiveProfile()
	local items = {}
	local readyCount = 0
	local totalCount = 0
	local missingTotal = 0
	local ahMissingTotal = 0
	local mailPendingTotal = 0

	for rawID, rawTarget in pairs(profile.items) do
		local itemID = tonumber(rawID)
		local target = tonumber(rawTarget) or 0
		if itemID and target > 0 then
			local name, icon, link, _, quality = ns.Compat.GetItemDisplayInfo(itemID)
			local bagCount = ns.Compat.GetBagItemCount(itemID)
			local bankCount = ns.Compat.GetBankItemCount(itemID)
			local mailCount = Profiles.GetMailCount(itemID)
			local missing = math.max(0, target - bagCount)
			local ahMissing = math.max(0, target - bagCount - mailCount)
			local inMail = (missing > 0 and ahMissing == 0 and mailCount > 0)
			local status = "ok"
			if bagCount >= target then
				status = "ok"
				readyCount = readyCount + 1
			elseif inMail then
				status = "mail"
			elseif bagCount > 0 or mailCount > 0 then
				status = "low"
			else
				status = "missing"
			end
			if missing > 0 then
				missingTotal = missingTotal + missing
			end
			ahMissingTotal = ahMissingTotal + ahMissing
			mailPendingTotal = mailPendingTotal + (missing - ahMissing)
			totalCount = totalCount + 1

			table.insert(items, {
				itemID = itemID,
				name = name,
				icon = icon,
				link = link,
				quality = quality or 1,
				bagCount = bagCount,
				bankCount = bankCount,
				mailCount = mailCount,
				target = target,
				missing = missing,
				ahMissing = ahMissing,
				inMail = inMail,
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
		ahMissingTotal = ahMissingTotal,
		mailPendingTotal = mailPendingTotal,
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
