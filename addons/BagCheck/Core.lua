local addonName, ns = ...

ns.VERSION = "0.5.2"

local DB_DEFAULTS = {
	schemaVersion = 4,
	sharedTemplates = {},
	ahPrices = {},
	vendorPrices = {},
	itemCache = {},
	minDurability = 80,
	minFreeSlots = 6,
	autoRepair = false,
	autoSellJunk = false,
	readyCheckAlert = true,
	instanceEnterAlert = true,
	autoOpenOnAlert = false,
	autoOpenAtAH = true,
	checkWeaponEnchant = false,
	ahMaxOverpricePct = 25,
	ahBlockOverpriced = true,
	language = "auto",
	tutorialSeen = false,
	debug = false,
}

local CHAR_DB_DEFAULTS = {
	schemaVersion = 1,
	activeProfile = "Mazmorra",
	profilesInitialized = false,
	profiles = {},
	mailCounts = {},
	window = {
		point = "CENTER",
		x = 0,
		y = 0,
		shown = false,
	},
	minimap = {
		angle = 220,
		hide = false,
	},
}

local callbacks = {}

local function ApplyDefaults(target, defaults)
	if type(target) ~= "table" then
		target = {}
	end
	for key, defaultValue in pairs(defaults) do
		if type(defaultValue) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			ApplyDefaults(target[key], defaultValue)
		elseif target[key] == nil then
			target[key] = defaultValue
		end
	end
	return target
end

local function FormatMessage(...)
	local count = select("#", ...)
	if count == 0 then
		return ""
	end
	local parts = {}
	for i = 1, count do
		parts[i] = tostring(select(i, ...))
	end
	return table.concat(parts, " ")
end

local function OutputChat(prefix, ...)
	local msg = prefix .. FormatMessage(...)
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	elseif print then
		print(msg)
	end
end

--- Registra un callback para un evento interno del addon.
function ns:RegisterCallback(event, fn)
	if type(event) ~= "string" or type(fn) ~= "function" then
		return
	end
	local list = callbacks[event]
	if not list then
		list = {}
		callbacks[event] = list
	end
	for i = 1, #list do
		if list[i] == fn then
			return
		end
	end
	table.insert(list, fn)
end

--- Dispara todos los callbacks registrados para el evento indicado.
function ns:TriggerCallback(event, ...)
	local list = callbacks[event]
	if not list or #list == 0 then
		return
	end
	local snapshot = {}
	for i = 1, #list do
		snapshot[i] = list[i]
	end
	for i = 1, #snapshot do
		local ok, err = pcall(snapshot[i], ...)
		if not ok then
			if geterrorhandler then
				geterrorhandler()(err)
			else
				ns:Print("Error en callback (" .. tostring(event) .. "): " .. tostring(err))
			end
		end
	end
end

function ns:Print(...)
	OutputChat("|cff33ccff[BagCheck]|r ", ...)
end

function ns:Debug(...)
	if not (ns.db and ns.db.debug) then
		return
	end
	OutputChat("|cff99ccff[BagCheck Debug]|r ", ...)
end

local function PrintSlashHelp()
	ns:Print(ns.L.SLASH_HELP_HEADER)
	ns:Print(ns.L.SLASH_HELP_TOGGLE)
	ns:Print(ns.L.SLASH_HELP_SHOW_HIDE)
	ns:Print(ns.L.SLASH_HELP_PROFILE)
	ns:Print(ns.L.SLASH_HELP_ADD)
	ns:Print(ns.L.SLASH_HELP_TEMPLATE)
	ns:Print(ns.L.SLASH_HELP_PRESET)
	ns:Print(ns.L.SLASH_HELP_OPTIONS)
	ns:Print(ns.L.SLASH_HELP_AH)
	ns:Print(ns.L.SLASH_HELP_INDEXAH)
	ns:Print(ns.L.SLASH_HELP_TUTORIAL)
	ns:Print(ns.L.SLASH_HELP_LANG)
	ns:Print(ns.L.SLASH_HELP_MINIMAP)
	ns:Print(ns.L.SLASH_HELP_RESETPOS)
	ns:Print(ns.L.SLASH_HELP_DEBUG)
end

local function ParseAddCommand(rest)
	if not rest or rest == "" then
		return nil, nil
	end
	local trimmed = rest:match("^%s*(.-)%s*$")
	if not trimmed or trimmed == "" then
		return nil, nil
	end

	-- Si termina en un número separado por espacio (y no es parte de un link), lo tomamos como cantidad.
	local itemPart, qtyPart = trimmed:match("^(.-)%s+(%d+)$")
	if itemPart and itemPart ~= "" then
		return itemPart, tonumber(qtyPart)
	end

	return trimmed, 1
end

local function HandleSlashCommand(msg)
	local raw = type(msg) == "string" and msg or ""
	local trimmed = raw:match("^%s*(.-)%s*$") or ""
	local cmd, rest = trimmed:match("^(%S+)%s*(.-)$")
	cmd = cmd and cmd:lower() or ""

	if cmd == "" or cmd == "toggle" then
		if ns.UI and ns.UI.Toggle then
			ns.UI.Toggle()
		end
		return
	end

	if cmd == "show" then
		if ns.UI and ns.UI.Show then
			ns.UI.Show()
		end
		return
	end

	if cmd == "hide" then
		if ns.UI and ns.UI.Hide then
			ns.UI.Hide()
		end
		return
	end

	if cmd == "profile" then
		if not rest or rest == "" then
			local active = ns.Profiles and ns.Profiles.GetActiveProfileName and ns.Profiles.GetActiveProfileName() or "?"
			ns:Print(ns.Locale.Format("SLASH_ACTIVE_PROFILE", tostring(active)))
			return
		end
		if ns.Profiles then
			local ok, err = ns.Profiles.SelectProfile(rest)
			if not ok then
				ok, err = ns.Profiles.CreateProfile(rest)
			end
			if ok then
				ns:Print(ns.Locale.Format("SLASH_ACTIVE_PROFILE", rest))
			else
				ns:Print(err or ns.L.SLASH_PROFILE_ERROR)
			end
		end
		return
	end

	if cmd == "add" then
		local itemInput, qty = ParseAddCommand(rest)
		local itemID = ns.Compat and ns.Compat.GetItemIDFromInput(itemInput)
		if not itemID then
			ns:Print(ns.L.SLASH_ADD_USAGE)
			return
		end
		if ns.Profiles then
			local targetQty = math.floor(tonumber(qty) or 1)
			local ok, err = ns.Profiles.SetItem(itemID, targetQty)
			if ok then
				local name = ns.Compat.GetItemDisplayInfo(itemID)
				if targetQty <= 0 then
					ns:Print(ns.Locale.Format("SLASH_ITEM_REMOVED", tostring(name)))
				else
					local displayQty = math.min(9999, targetQty)
					ns:Print(ns.Locale.Format("SLASH_ITEM_ADDED", tostring(name), displayQty))
				end
			else
				ns:Print(err or ns.L.SLASH_ITEM_ADD_ERROR)
			end
		end
		return
	end

	if cmd == "template" then
		local sub, tplName = (rest or ""):match("^(%S+)%s*(.-)$")
		sub = sub and sub:lower() or ""
		if sub == "save" and ns.Profiles then
			local nameToSave = (tplName and tplName ~= "") and tplName or ns.Profiles.GetActiveProfileName()
			local ok, err = ns.Profiles.SaveActiveToTemplate(nameToSave)
			if ok then
				ns:Print(ns.Locale.Format("SLASH_TPL_SAVED", tostring(nameToSave)))
			else
				ns:Print(err or ns.L.SLASH_TPL_SAVE_ERROR)
			end
		elseif sub == "load" and ns.Profiles then
			if not tplName or tplName == "" then
				ns:Print(ns.L.SLASH_TPL_LOAD_USAGE)
				return
			end
			local ok, err = ns.Profiles.ImportTemplate(tplName, tplName)
			if ok then
				ns:Print(ns.Locale.Format("SLASH_TPL_LOADED", tostring(tplName)))
			else
				ns:Print(err or ns.L.SLASH_TPL_LOAD_ERROR)
			end
		elseif sub == "list" and ns.Profiles then
			local list = ns.Profiles.ListTemplates()
			if #list == 0 then
				ns:Print(ns.L.SLASH_TPL_EMPTY)
			else
				ns:Print(ns.Locale.Format("SLASH_TPL_LIST", table.concat(list, ", ")))
			end
		else
			ns:Print(ns.L.SLASH_TPL_USAGE)
		end
		return
	end

	if cmd == "preset" then
		if ns.Compat and ns.Compat.InCombat() then
			ns:Print(ns.L.COMBAT_PRESETS)
			return
		end
		if ns.Profiles and ns.Profiles.ApplyClassPreset then
			local trimmedRest = rest and rest:match("^%s*(.-)%s*$") or ""
			local roleArg = (trimmedRest ~= "") and trimmedRest:upper() or nil
			if roleArg and ns.ItemCatalog and ns.ItemCatalog.GetClassRoles then
				local classFile = nil
				if UnitClass then
					local okClass, _, cf = pcall(UnitClass, "player")
					if okClass then
						classFile = cf
					end
				end
				local roles = ns.ItemCatalog.GetClassRoles(classFile)
				local valid = false
				local validKeys = {}
				for i = 1, #roles do
					table.insert(validKeys, roles[i].key)
					if roles[i].key == roleArg then
						valid = true
					end
				end
				if not valid then
					ns:Print(ns.Locale.Format("SLASH_PRESET_INVALID_ROLE", roleArg, tostring(classFile or "?"), table.concat(validKeys, ", ")))
					return
				end
			end
			local added, classFile, lvl = ns.Profiles.ApplyClassPreset(roleArg, false)
			if added and added > 0 then
				ns:Print(ns.Locale.Format("SLASH_PRESET_APPLIED", tostring(classFile or "?"), tonumber(lvl) or 60, roleArg and (", " .. roleArg) or "", added))
			else
				ns:Print(ns.L.SLASH_PRESET_ALREADY)
			end
		end
		return
	end

	if cmd == "options" or cmd == "config" then
		if ns.Options and ns.Options.Open then
			ns.Options.Open()
		else
			ns:Print(ns.L.SLASH_OPTIONS_UNAVAILABLE)
		end
		return
	end

	if cmd == "tutorial" or cmd == "guia" or cmd == "guide" then
		if ns.Tutorial and ns.Tutorial.Start then
			ns.Tutorial.Start(1)
		else
			ns:Print(ns.L.SLASH_TUTORIAL_UNAVAILABLE)
		end
		return
	end

	if cmd == "lang" or cmd == "idioma" then
		if not (ns.Locale and ns.Locale.SetLanguage) then
			return
		end
		local trimmedRest = rest and rest:match("^%s*(.-)%s*$") or ""
		if trimmedRest == "" then
			ns:Print(ns.Locale.Format("LANG_CHANGED", ns.Locale.GetActiveLocale()))
			ns:Print(ns.L.LANG_USAGE)
			return
		end
		local ok, activeLoc = ns.Locale.SetLanguage(trimmedRest)
		if ok then
			ns:Print(ns.Locale.Format("LANG_CHANGED", tostring(activeLoc or trimmedRest)))
		else
			ns:Print(ns.L.LANG_USAGE)
		end
		return
	end

	if cmd == "ah" then
		local backend = ns.Auction and ns.Auction.GetBackend and ns.Auction.GetBackend() or "none"
		local openStr = (ns.Auction and ns.Auction.isOpen) and ns.L.SLASH_AH_OPEN or ns.L.SLASH_AH_CLOSED
		local cached = ns.ItemCatalog and ns.ItemCatalog.GetCacheCount and ns.ItemCatalog.GetCacheCount() or 0
		ns:Print(ns.Locale.Format("SLASH_AH_STATUS", tostring(backend), openStr, cached))
		return
	end

	if cmd == "indexah" or cmd == "learnah" then
		if ns.ItemCatalog and ns.ItemCatalog.IndexAuctionHouse then
			ns.ItemCatalog.IndexAuctionHouse()
		else
			ns:Print(ns.L.SLASH_INDEXAH_UNAVAILABLE)
		end
		return
	end

	if cmd == "minimap" then
		if ns.charDB and ns.charDB.minimap then
			ns.charDB.minimap.hide = not ns.charDB.minimap.hide
			if ns.MinimapButton and ns.MinimapButton.UpdateVisibility then
				ns.MinimapButton.UpdateVisibility()
			end
			ns:Print(ns.charDB.minimap.hide and ns.L.SLASH_MINIMAP_HIDDEN or ns.L.SLASH_MINIMAP_VISIBLE)
		end
		return
	end

	if cmd == "resetpos" then
		if ns.UI and ns.UI.ResetPosition then
			ns.UI.ResetPosition()
			ns:Print(ns.L.SLASH_RESETPOS_DONE)
		end
		return
	end

	if cmd == "debug" then
		if ns.db then
			ns.db.debug = not ns.db.debug
			ns:Print(ns.Locale.Format("SLASH_DEBUG_STATE", ns.db.debug and ns.L.ON or ns.L.OFF))
		end
		return
	end

	PrintSlashHelp()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == addonName then
		BagCheckDB = ApplyDefaults(BagCheckDB, DB_DEFAULTS)
		BagCheckCharDB = ApplyDefaults(BagCheckCharDB, CHAR_DB_DEFAULTS)

		ns.db = BagCheckDB
		ns.charDB = BagCheckCharDB

		if (tonumber(ns.db.schemaVersion) or 0) < 4 then
			if ns.db.checkWeaponEnchant == nil then
				ns.db.checkWeaponEnchant = false
			end
			ns.db.schemaVersion = 4
		end

		if not ns.charDB.profilesInitialized and not next(ns.charDB.profiles) then
			ns.charDB.profiles = {
				Mazmorra = { items = {} },
				Raid = { items = {} },
				Farmeo = { items = {} },
			}
		end
		ns.charDB.profilesInitialized = true

		-- Garantiza al menos un perfil válido.
		if not next(ns.charDB.profiles) then
			ns.charDB.profiles.Mazmorra = { items = {} }
		end
		if not ns.charDB.profiles[ns.charDB.activeProfile] then
			ns.charDB.activeProfile = next(ns.charDB.profiles)
		end

		SLASH_BAGCHECK1 = "/bagcheck"
		SLASH_BAGCHECK2 = "/bc"
		SLASH_BAGCHECK3 = "/prep"
		SLASH_BAGCHECK4 = "/prepcheck"
		SlashCmdList.BAGCHECK = HandleSlashCommand

		self:UnregisterEvent("ADDON_LOADED")
		ns:Debug("ADDON_LOADED inicializado (v" .. ns.VERSION .. ")")
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		ns:TriggerCallback("BAGCHECK_READY")
		ns:Debug("PLAYER_LOGIN listo")
	end
end)
