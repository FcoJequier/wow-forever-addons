local addonName, ns = ...

ns.VERSION = "0.1.0"
ns.ENCHANTING_PROFESSION_ID = 333

local DB_DEFAULTS = {
	schemaVersion = 5,
	bindingEnabled = false,
	bindingKey = "SPACE",
	autoConfirmReplace = true,
	targetSkill = 0,
	playSound = true,
	anchorSide = "RIGHT",
	offsetX = 52,
	offsetY = 0,
	debug = false,
}

local CHAR_DB_DEFAULTS = {
	schemaVersion = 1,
	recipes = {},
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
	OutputChat("|cff33ff99[EnchantQueue]|r ", ...)
end

function ns:Debug(...)
	if not (ns.db and ns.db.debug) then
		return
	end
	OutputChat("|cff99ccff[EnchantQueue Debug]|r ", ...)
end

local function PrintSlashHelp()
	ns:Print("Comandos disponibles:")
	ns:Print("  /eq show | toggle - Muestra u oculta el panel")
	ns:Print("  /eq reset - Reinicia el progreso de la cola")
	ns:Print("  /eq bind <tecla> - Configura o muestra la tecla de atajo")
	ns:Print("  /eq macro - Crea o muestra la macro /click EnchantQueueActionButton")
	ns:Print("  /eq debug - Activa o desactiva los mensajes de depuración")
end

local function HandleMacroCommand()
	local macroBody = "/click EnchantQueueActionButton"
	local macroIcon = 136244 -- Icono de Enchanting (Trade_Engraving)
	if InCombatLockdown and InCombatLockdown() then
		ns:Print("En combate no se pueden crear macros. Usa: " .. macroBody)
		return
	end
	if GetMacroIndexByName and CreateMacro then
		local existing = GetMacroIndexByName("EnchantQueue")
		if existing and existing > 0 then
			if EditMacro then
				pcall(EditMacro, existing, "EnchantQueue", macroIcon, macroBody)
			end
			ns:Print("Macro 'EnchantQueue' lista (índice " .. tostring(existing) .. "). Arrástrala a tu barra: " .. macroBody)
			return
		end
		local ok, idx = pcall(CreateMacro, "EnchantQueue", macroIcon, macroBody, false)
		if ok and idx and idx > 0 then
			ns:Print("Macro 'EnchantQueue' creada. Ábrela con /macro y arrástrala a tu barra de acción.")
			return
		end
	end
	ns:Print("No se pudo crear automáticamente (espacio lleno). Crea una macro con: " .. macroBody)
end

function ns.CreateOrShowMacro()
	HandleMacroCommand()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == addonName then
		if type(EnchantQueueDB) == "table" then
			local ver = tonumber(EnchantQueueDB.schemaVersion) or 1
			if ver < 2 then
				if EnchantQueueDB.offsetX == 4 then
					EnchantQueueDB.offsetX = 52
				end
				EnchantQueueDB.schemaVersion = 2
			end
			if ver < 3 then
				if EnchantQueueDB.bindingKey == "MOUSEWHEELUP" then
					EnchantQueueDB.bindingKey = "SPACE"
				end
				EnchantQueueDB.schemaVersion = 3
			end
			if ver < 4 then
				if EnchantQueueDB.autoConfirmReplace == nil then
					EnchantQueueDB.autoConfirmReplace = true
				end
				EnchantQueueDB.autoChain = nil
				EnchantQueueDB.schemaVersion = 4
			end
			if ver < 5 then
				if EnchantQueueDB.targetSkill == nil then
					EnchantQueueDB.targetSkill = 0
				end
				EnchantQueueDB.schemaVersion = 5
			end
		end
		EnchantQueueDB = ApplyDefaults(EnchantQueueDB, DB_DEFAULTS)
		EnchantQueueCharDB = ApplyDefaults(EnchantQueueCharDB, CHAR_DB_DEFAULTS)
		ns.db = EnchantQueueDB
		ns.charDb = EnchantQueueCharDB
		self:UnregisterEvent("ADDON_LOADED")
		ns:Debug("Inicializado v" .. tostring(ns.VERSION))
		ns:TriggerCallback("ADDON_INITIALIZED")
	end
end)

-- Contrato requerido por Blizzard para registrar comandos slash en chat.
SLASH_ENCHANTQUEUE1 = "/eq"
SLASH_ENCHANTQUEUE2 = "/enchantqueue"
SlashCmdList["ENCHANTQUEUE"] = function(msg)
	local trimmed = (msg or ""):match("^%s*(.-)%s*$")
	local cmd, rest = trimmed:match("^(%S+)%s*(.-)$")
	cmd = cmd and cmd:lower() or ""

	if cmd == "show" or cmd == "toggle" then
		if ns.UI and ns.UI.TogglePanel then
			ns.UI.TogglePanel()
		end
	elseif cmd == "reset" then
		if ns.Engine and ns.Engine.ResetQueue then
			ns.Engine.ResetQueue()
		end
	elseif cmd == "debug" then
		if ns.db then
			ns.db.debug = not ns.db.debug
			ns:Print("Modo debug: " .. (ns.db.debug and "activado" or "desactivado"))
		end
	elseif cmd == "bind" then
		local key = rest and rest:match("^(%S+)")
		if key and key ~= "" then
			local upperKey = key:upper()
			if ns.db then
				ns.db.bindingKey = upperKey
			end
			ns:Print("Tecla de binding actualizada a: " .. upperKey)
			if ns.Engine and ns.Engine.RefreshBinding then
				ns.Engine.RefreshBinding()
			end
		else
			local currentKey = (ns.db and ns.db.bindingKey) or "SPACE"
			local status = (ns.db and ns.db.bindingEnabled) and "activado" or "desactivado"
			ns:Print("Binding actual: " .. tostring(currentKey) .. " (" .. status .. ")")
		end
	elseif cmd == "macro" then
		HandleMacroCommand()
	else
		PrintSlashHelp()
	end
end
