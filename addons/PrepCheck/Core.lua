local addonName, ns = ...

ns.VERSION = "0.3.4"

local DB_DEFAULTS = {
	schemaVersion = 3,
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
	checkWeaponEnchant = true,
	ahMaxOverpricePct = 25,
	ahBlockOverpriced = true,
	debug = false,
}

local CHAR_DB_DEFAULTS = {
	schemaVersion = 1,
	activeProfile = "Mazmorra",
	profiles = {
		Mazmorra = { items = {} },
		Raid = { items = {} },
		Farmeo = { items = {} },
	},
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
	OutputChat("|cff33ccff[PrepCheck]|r ", ...)
end

function ns:Debug(...)
	if not (ns.db and ns.db.debug) then
		return
	end
	OutputChat("|cff99ccff[PrepCheck Debug]|r ", ...)
end

local function PrintSlashHelp()
	ns:Print("Comandos disponibles:")
	ns:Print("  /prep | /prep toggle - Muestra u oculta la ventana")
	ns:Print("  /prep show | hide - Abre o cierra la ventana")
	ns:Print("  /prep profile <nombre> - Selecciona o crea un perfil")
	ns:Print("  /prep add <itemID|link> [cantidad] - Agrega o actualiza un ítem")
	ns:Print("  /prep template save [nombre] | load <nombre> | list - Plantillas compartidas")
	ns:Print("  /prep preset [rol] - Aplica preset escalado por nivel y rol (MELEE/CASTER/HEALER/TANK)")
	ns:Print("  /prep options | /prep config - Abre el panel de Opciones")
	ns:Print("  /prep ah - Muestra el estado del backend de Subasta (AH)")
	ns:Print("  /prep indexah - Indexa ítems de WoW: Forever desde la AH al autocompletado")
	ns:Print("  /prep minimap - Muestra u oculta el botón del minimapa")
	ns:Print("  /prep resetpos - Centra la ventana en pantalla")
	ns:Print("  /prep debug - Activa o desactiva los mensajes de depuración")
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
			ns:Print("Perfil activo: " .. tostring(active))
			return
		end
		if ns.Profiles then
			local ok, err = ns.Profiles.SelectProfile(rest)
			if not ok then
				ok, err = ns.Profiles.CreateProfile(rest)
			end
			if ok then
				ns:Print("Perfil activo: " .. rest)
			else
				ns:Print(err or "No se pudo cambiar de perfil.")
			end
		end
		return
	end

	if cmd == "add" then
		local itemInput, qty = ParseAddCommand(rest)
		local itemID = ns.Compat and ns.Compat.GetItemIDFromInput(itemInput)
		if not itemID then
			ns:Print("Uso: /prep add <itemID|link> [cantidad]")
			return
		end
		if ns.Profiles then
			local ok, err = ns.Profiles.SetItem(itemID, qty or 1)
			if ok then
				local name = ns.Compat.GetItemDisplayInfo(itemID)
				ns:Print(string.format("Agregado: %s x%d", tostring(name), tonumber(qty) or 1))
			else
				ns:Print(err or "No se pudo agregar el ítem.")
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
				ns:Print("Plantilla guardada: " .. tostring(nameToSave))
			else
				ns:Print(err or "No se pudo guardar la plantilla.")
			end
		elseif sub == "load" and ns.Profiles then
			if not tplName or tplName == "" then
				ns:Print("Uso: /prep template load <nombre>")
				return
			end
			local ok, err = ns.Profiles.ImportTemplate(tplName, tplName)
			if ok then
				ns:Print("Plantilla cargada como perfil: " .. tostring(tplName))
			else
				ns:Print(err or "No se pudo cargar la plantilla.")
			end
		elseif sub == "list" and ns.Profiles then
			local list = ns.Profiles.ListTemplates()
			if #list == 0 then
				ns:Print("No hay plantillas compartidas guardadas.")
			else
				ns:Print("Plantillas compartidas: " .. table.concat(list, ", "))
			end
		else
			ns:Print("Uso: /prep template save [nombre] | load <nombre> | list")
		end
		return
	end

	if cmd == "preset" then
		if ns.Compat and ns.Compat.InCombat() then
			ns:Print("No puedes aplicar presets en combate.")
			return
		end
		if ns.Profiles and ns.Profiles.ApplyClassPreset then
			local roleArg = (rest and rest ~= "") and rest:upper() or nil
			local added, classFile, lvl = ns.Profiles.ApplyClassPreset(roleArg, false)
			if added and added > 0 then
				ns:Print(string.format("Preset de %s (Niv. %d%s) aplicado (%d ítem(s)).", tostring(classFile or "clase"), tonumber(lvl) or 60, roleArg and (", " .. roleArg) or "", added))
			else
				ns:Print("Tu perfil ya incluye el preset recomendado para tu nivel y rol.")
			end
		end
		return
	end

	if cmd == "options" or cmd == "config" then
		if ns.Options and ns.Options.Open then
			ns.Options.Open()
		else
			ns:Print("El panel de Opciones no está disponible.")
		end
		return
	end

	if cmd == "ah" then
		local backend = ns.Auction and ns.Auction.GetBackend and ns.Auction.GetBackend() or "none"
		local openStr = (ns.Auction and ns.Auction.isOpen) and "abierta" or "cerrada"
		local cached = ns.ItemCatalog and ns.ItemCatalog.GetCacheCount and ns.ItemCatalog.GetCacheCount() or 0
		ns:Print(string.format("Subasta (AH): backend=%s, ventana=%s, caché=%d ítems", tostring(backend), openStr, cached))
		return
	end

	if cmd == "indexah" then
		if ns.ItemCatalog and ns.ItemCatalog.IndexAuctionHouse then
			ns.ItemCatalog.IndexAuctionHouse()
		else
			ns:Print("El indexador de AH no está disponible.")
		end
		return
	end

	if cmd == "minimap" then
		if ns.charDB and ns.charDB.minimap then
			ns.charDB.minimap.hide = not ns.charDB.minimap.hide
			if ns.MinimapButton and ns.MinimapButton.UpdateVisibility then
				ns.MinimapButton.UpdateVisibility()
			end
			ns:Print(ns.charDB.minimap.hide and "Botón de minimapa oculto." or "Botón de minimapa visible.")
		end
		return
	end

	if cmd == "resetpos" then
		if ns.UI and ns.UI.ResetPosition then
			ns.UI.ResetPosition()
			ns:Print("Posición de ventana restablecida.")
		end
		return
	end

	if cmd == "debug" then
		if ns.db then
			ns.db.debug = not ns.db.debug
			ns:Print("Modo debug: " .. (ns.db.debug and "activado" or "desactivado"))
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
		PrepCheckDB = ApplyDefaults(PrepCheckDB, DB_DEFAULTS)
		PrepCheckCharDB = ApplyDefaults(PrepCheckCharDB, CHAR_DB_DEFAULTS)

		ns.db = PrepCheckDB
		ns.charDB = PrepCheckCharDB

		-- Garantiza al menos un perfil válido.
		if not next(ns.charDB.profiles) then
			ns.charDB.profiles.Mazmorra = { items = {} }
		end
		if not ns.charDB.profiles[ns.charDB.activeProfile] then
			ns.charDB.activeProfile = next(ns.charDB.profiles)
		end

		SLASH_PREPCHECK1 = "/prep"
		SLASH_PREPCHECK2 = "/prepcheck"
		SlashCmdList.PREPCHECK = HandleSlashCommand

		self:UnregisterEvent("ADDON_LOADED")
		ns:Debug("ADDON_LOADED inicializado (v" .. ns.VERSION .. ")")
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		ns:TriggerCallback("PREPCHECK_READY")
		ns:Debug("PLAYER_LOGIN listo")
	end
end)
