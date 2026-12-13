local addonName, ns = ...

local Compat = ns.Compat
local Engine = {}
ns.Engine = Engine

local REASON_IN_COMBAT = "En combate"
local REASON_NO_TARGET = "Ítem objetivo no encontrado"
local REASON_NO_TOOL = "Falta vara de encantamiento"
local REASON_NO_REAGENTS = "Faltan materiales"
local REASON_CRAFT_FAILED = "No se pudo iniciar el encantamiento"

local bindingOwner = CreateFrame("Frame")
bindingOwner:Hide()

local internal = {
	state = "IDLE",
	recipeID = nil,
	recipeName = nil,
	target = nil,
	completed = 0,
	total = 1,
	maxCraftable = 0,
	reagents = {},
	missingTool = false,
	pauseReason = nil,
	bindingActive = false,
	pendingClearBindings = false,
	lastMessage = nil,
	lastSelectedRecipeID = nil,
	replaceConfirmed = false,
	hadReplacePrompt = false,
	queueRunning = false,
	autoChainUnsupported = false,
}

local function IsInCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function PlayActionSound()
	if ns.db and ns.db.playSound and PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
		pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
end

local function EmitStateChanged()
	ns:TriggerCallback("STATE_CHANGED", Engine.GetState())
end

local function GetOrCreateRecipePrefs(recipeID)
	if not (recipeID and ns.charDb) then
		return nil
	end
	if type(ns.charDb.recipes) ~= "table" then
		ns.charDb.recipes = {}
	end
	if type(ns.charDb.recipes[recipeID]) ~= "table" then
		ns.charDb.recipes[recipeID] = {}
	end
	return ns.charDb.recipes[recipeID]
end

local function RefreshReagentInfo(recipeID)
	if not recipeID then
		internal.maxCraftable = 0
		internal.reagents = {}
		internal.missingTool = false
		return nil
	end
	local status = Compat.GetReagentStatus(recipeID)
	internal.maxCraftable = status.maxCraftable or 0
	internal.reagents = status.reagents or {}
	internal.missingTool = status.missingTool and true or false
	return status
end

local function IsAutoRecoverablePause(reason)
	return reason == REASON_NO_TOOL
		or reason == REASON_NO_REAGENTS
		or reason == REASON_NO_TARGET
end

local function IsTargetSkillReached()
	local targetSkill = (ns.db and tonumber(ns.db.targetSkill)) or 0
	if targetSkill <= 0 then
		return false, 0, 0
	end
	local skillLevel = Compat.GetCurrentSkillLevel()
	return (skillLevel >= targetSkill), skillLevel, targetSkill
end

local function RecalculateState(preserveManualPause)
	if internal.state == "CASTING" or internal.state == "AWAITING_REPLACE" then
		if not internal.recipeID or not internal.target then
			internal.state = "IDLE"
			internal.pauseReason = nil
		end
		return
	end

	if not internal.recipeID or not internal.target then
		internal.state = "IDLE"
		internal.pauseReason = nil
		return
	end

	local reached = IsTargetSkillReached()
	if reached then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		return
	end

	if internal.completed >= internal.total then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		return
	end

	if preserveManualPause and internal.state == "PAUSED" then
		if internal.pauseReason == REASON_IN_COMBAT and IsInCombat() then
			return
		end
		if not IsAutoRecoverablePause(internal.pauseReason) then
			return
		end
	end

	if internal.missingTool then
		internal.state = "PAUSED"
		internal.pauseReason = REASON_NO_TOOL
	elseif internal.maxCraftable < 1 then
		internal.state = "PAUSED"
		internal.pauseReason = REASON_NO_REAGENTS
	elseif internal.total >= 1 then
		internal.state = "READY"
		internal.pauseReason = nil
	else
		internal.state = "IDLE"
		internal.pauseReason = nil
	end
end

--- Devuelve una copia limpia del estado actual del motor.
function Engine.GetState()
	local reagentsCopy = {}
	for i = 1, #internal.reagents do
		local r = internal.reagents[i]
		reagentsCopy[i] = {
			itemID = r.itemID,
			name = r.name,
			icon = r.icon,
			required = r.required,
			owned = r.owned,
		}
	end

	local skillLevel, maxSkillLevel = Compat.GetCurrentSkillLevel()
	local targetSkill = (ns.db and tonumber(ns.db.targetSkill)) or 0

	return {
		state = internal.state,
		recipeID = internal.recipeID,
		recipeName = internal.recipeName,
		target = internal.target,
		completed = internal.completed,
		total = internal.total,
		maxCraftable = internal.maxCraftable,
		reagents = reagentsCopy,
		missingTool = internal.missingTool,
		pauseReason = internal.pauseReason,
		bindingActive = internal.bindingActive,
		pendingClearBindings = internal.pendingClearBindings,
		lastMessage = internal.lastMessage,
		lastSelectedRecipeID = internal.lastSelectedRecipeID,
		queueRunning = internal.queueRunning,
		skillLevel = skillLevel,
		maxSkillLevel = maxSkillLevel,
		targetSkill = targetSkill,
		inCombat = IsInCombat(),
	}
end

local function ApplyBinding()
	if IsInCombat() then
		if internal.bindingActive then
			internal.pendingClearBindings = true
		end
		return
	end

	if internal.pendingClearBindings then
		ClearOverrideBindings(bindingOwner)
		internal.pendingClearBindings = false
		internal.bindingActive = false
	end

	local key = ns.db and ns.db.bindingKey
	local canBind = ns.db
		and ns.db.bindingEnabled
		and type(key) == "string"
		and key ~= ""
		and (
			internal.state == "READY"
			or internal.state == "AWAITING_REPLACE"
			or internal.state == "CASTING"
		)
		and Compat.IsEnchantingOpen()

	ClearOverrideBindings(bindingOwner)
	if canBind then
		local ok = pcall(SetOverrideBindingClick, bindingOwner, true, key, "EnchantQueueActionButton", "LeftButton")
		internal.bindingActive = ok and true or false
		if not ok then
			ns:Debug("No se pudo asignar el binding:", key)
		end
	else
		internal.bindingActive = false
	end
end

local function CommitStateChange()
	ApplyBinding()
	EmitStateChanged()
end

--- Actualiza el override binding fuera de combate según el estado actual y notifica a la UI.
function Engine.RefreshBinding()
	CommitStateChange()
end

--- Selecciona o actualiza la receta activa del motor.
function Engine.SetRecipe(recipeID, recipeName)
	if not recipeID then
		local changed = (internal.recipeID ~= nil) or (internal.state ~= "IDLE")
		internal.recipeID = nil
		internal.recipeName = nil
		internal.target = nil
		internal.completed = 0
		internal.total = 1
		internal.maxCraftable = 0
		internal.reagents = {}
		internal.missingTool = false
		internal.pauseReason = nil
		internal.state = "IDLE"
		internal.replaceConfirmed = false
		internal.queueRunning = false
		if changed then
			CommitStateChange()
		else
			ApplyBinding()
		end
		return
	end

	local recipeChanged = (recipeID ~= internal.recipeID) or (recipeID ~= internal.lastSelectedRecipeID)
	if recipeChanged then
		internal.lastSelectedRecipeID = recipeID
		internal.recipeID = recipeID
		internal.recipeName = recipeName
		internal.completed = 0
		internal.pauseReason = nil
		internal.lastMessage = nil
		internal.target = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		if internal.state ~= "IDLE" then
			internal.state = "IDLE"
		end

		local prefs = ns.charDb and ns.charDb.recipes and ns.charDb.recipes[recipeID]
		local hasSavedCount = (type(prefs) == "table" and tonumber(prefs.count) ~= nil)
		if type(prefs) == "table" then
			internal.total = math.max(1, math.floor(tonumber(prefs.count) or 1))
			if prefs.targetGUID then
				internal.target = Compat.ResolveTargetByGUID(prefs.targetGUID)
			end
		else
			internal.total = 1
		end

		RefreshReagentInfo(recipeID)
		if not hasSavedCount and internal.maxCraftable and internal.maxCraftable >= 1 then
			internal.total = internal.maxCraftable
		end
		if not internal.target then
			internal.target = Compat.GetNativeEnchantTarget() or Compat.GetDefaultTarget(recipeID)
		end
		RecalculateState(false)
	else
		if recipeName then
			internal.recipeName = recipeName
		end
		RefreshReagentInfo(recipeID)
		if internal.target and internal.target.guid then
			internal.target = Compat.ResolveTargetByGUID(internal.target.guid)
		end
		if not internal.target then
			internal.target = Compat.GetNativeEnchantTarget()
		end
		RecalculateState(true)
	end

	CommitStateChange()
end

--- Establece el ítem objetivo actual y lo persiste para la receta activa.
function Engine.SetTarget(targetTable, skipNativeSync)
	local oldGUID = internal.target and internal.target.guid or nil
	local newGUID = targetTable and targetTable.guid or nil

	if internal.state == "CASTING" and oldGUID ~= newGUID then
		return
	end

	internal.target = targetTable

	if oldGUID ~= newGUID then
		internal.completed = 0
		internal.pauseReason = nil
		internal.lastMessage = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		if internal.state == "DONE" or internal.state == "PAUSED" or internal.state == "AWAITING_REPLACE" then
			internal.state = "IDLE"
		end
	end

	local prefs = GetOrCreateRecipePrefs(internal.recipeID)
	if prefs then
		prefs.targetGUID = newGUID
	end

	if targetTable and targetTable.itemLocation and not skipNativeSync then
		Compat.SetNativeEnchantTarget(targetTable.itemLocation)
	end

	if internal.recipeID then
		RefreshReagentInfo(internal.recipeID)
	end
	RecalculateState(false)
	CommitStateChange()
end

--- Ajusta el número total de encantamientos a realizar en la cola.
function Engine.SetTargetCount(n)
	local count = math.max(1, math.floor(tonumber(n) or 1))
	internal.total = count

	if internal.completed > internal.total then
		internal.completed = internal.total
	end

	local prefs = GetOrCreateRecipePrefs(internal.recipeID)
	if prefs then
		prefs.count = count
	end

	if internal.state == "DONE" and internal.completed < internal.total then
		internal.state = "IDLE"
	end

	RecalculateState(true)
	CommitStateChange()
end

--- Ajusta la cantidad objetivo al máximo fabricable actual (mínimo 1).
function Engine.SetMaxCount()
	if internal.recipeID then
		RefreshReagentInfo(internal.recipeID)
	end
	local count = math.max(1, internal.maxCraftable or 0)
	Engine.SetTargetCount(count)
end

--- Inicia o reanuda la cola si se cumplen los requisitos.
function Engine.StartQueue()
	if IsInCombat() then
		Engine.PauseQueue(REASON_IN_COMBAT)
		return
	end

	if not internal.recipeID or not internal.target then
		internal.state = "IDLE"
		internal.pauseReason = nil
		CommitStateChange()
		return
	end

	RefreshReagentInfo(internal.recipeID)
	if internal.missingTool then
		Engine.PauseQueue(REASON_NO_TOOL)
		return
	end
	if internal.maxCraftable < 1 then
		Engine.PauseQueue(REASON_NO_REAGENTS)
		return
	end

	if internal.state == "DONE" or internal.completed >= internal.total then
		internal.completed = 0
	end

	internal.pauseReason = nil
	internal.lastMessage = nil
	internal.state = Compat.IsReplacePopupVisible() and "AWAITING_REPLACE" or "READY"

	PlayActionSound()
	CommitStateChange()
end

--- Reinicia el progreso de la cola manteniendo receta, objetivo y cantidad.
function Engine.ResetQueue()
	internal.completed = 0
	internal.pauseReason = nil
	internal.lastMessage = nil
	internal.replaceConfirmed = false
	internal.queueRunning = false
	if internal.state ~= "IDLE" then
		internal.state = "IDLE"
	end

	if internal.recipeID then
		RefreshReagentInfo(internal.recipeID)
		if internal.target and internal.target.guid then
			internal.target = Compat.ResolveTargetByGUID(internal.target.guid)
		end
	end

	RecalculateState(false)
	PlayActionSound()
	CommitStateChange()
end

--- Pausa la cola indicando el motivo.
function Engine.PauseQueue(reason)
	internal.state = "PAUSED"
	internal.pauseReason = reason
	internal.lastMessage = reason
	internal.queueRunning = false
	PlayActionSound()
	CommitStateChange()
end

local function IsPlayerActivelyCasting()
	if UnitCastingInfo and UnitCastingInfo("player") ~= nil then
		return true
	end
	if UnitChannelInfo and UnitChannelInfo("player") ~= nil then
		return true
	end
	return false
end

--- Configura el nivel objetivo de habilidad (0 = desactivado).
function Engine.SetTargetSkill(n)
	local val = math.max(0, math.floor(tonumber(n) or 0))
	if ns.db then
		ns.db.targetSkill = val
	end
	CommitStateChange()
end

local function StartCastingWatchdog()
	if not (C_Timer and C_Timer.After) then
		return
	end
	C_Timer.After(0.6, function()
		if internal.state == "CASTING" and not IsPlayerActivelyCasting() and not Compat.IsReplacePopupVisible() then
			internal.state = "IDLE"
			RecalculateState(false)
			CommitStateChange()
		end
	end)
end

local function HandleReplaceEnchantPrompt()
	if not (internal.recipeID and internal.target) or internal.state == "DONE" or internal.state == "PAUSED" then
		return
	end
	internal.hadReplacePrompt = true
	if ((ns.db and ns.db.autoConfirmReplace ~= false) or internal.replaceConfirmed) and not IsInCombat() and internal.completed < internal.total then
		local confirmed = Compat.ClickReplacePopupButton()
		if confirmed and not Compat.IsReplacePopupVisible() then
			internal.replaceConfirmed = true
			internal.hadReplacePrompt = false
			internal.state = IsPlayerActivelyCasting() and "CASTING" or "READY"
			internal.pauseReason = nil
			if internal.state == "CASTING" then
				StartCastingWatchdog()
			end
			CommitStateChange()
			return
		end
	end
	internal.state = "AWAITING_REPLACE"
	CommitStateChange()
end

local function ScheduleNextAutoCraft()
	if not (C_Timer and C_Timer.After) then
		return
	end
	if not internal.queueRunning or internal.autoChainUnsupported then
		return
	end
	local reached = IsTargetSkillReached()
	if reached then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		return
	end

	if internal.completed >= internal.total then
		return
	end

	C_Timer.After(0.25, function()
		if not internal.queueRunning or internal.autoChainUnsupported then
			return
		end
		if IsInCombat() then
			Engine.PauseQueue(REASON_IN_COMBAT)
			return
		end
		if not internal.recipeID or not Compat.IsEnchantingOpen() then
			internal.queueRunning = false
			CommitStateChange()
			return
		end
		if IsPlayerActivelyCasting() then
			return
		end
		local reached, curSkill, tgtSkill = IsTargetSkillReached()
		if reached then
			internal.state = "DONE"
			internal.pauseReason = nil
			internal.replaceConfirmed = false
			internal.queueRunning = false
			ns:Print("Objetivo de habilidad alcanzado (" .. tostring(curSkill) .. "/" .. tostring(tgtSkill) .. ").")
			PlayActionSound()
			CommitStateChange()
			return
		end
		local reached = IsTargetSkillReached()
	if reached then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		return
	end

	if internal.completed >= internal.total then
			internal.state = "DONE"
			internal.pauseReason = nil
			internal.replaceConfirmed = false
			internal.queueRunning = false
			CommitStateChange()
			return
		end

		local targetGUID = internal.target and internal.target.guid
		local resolvedTarget = targetGUID and Compat.ResolveTargetByGUID(targetGUID) or nil
		if not resolvedTarget then
			Engine.PauseQueue(REASON_NO_TARGET)
			return
		end
		internal.target = resolvedTarget

		local status = RefreshReagentInfo(internal.recipeID)
		if status and status.missingTool then
			Engine.PauseQueue(REASON_NO_TOOL)
			return
		end
		if not status or status.maxCraftable < 1 then
			Engine.PauseQueue(REASON_NO_REAGENTS)
			return
		end

		local prevCompleted = internal.completed
		local ok = Compat.CraftEnchant(internal.recipeID, resolvedTarget.itemLocation, 1)
		if not ok then
			internal.autoChainUnsupported = true
			internal.queueRunning = false
			internal.state = "IDLE"
			RecalculateState(false)
			CommitStateChange()
			return
		end

		if Compat.IsReplacePopupVisible() then
			Compat.ClickReplacePopupButton()
		end
		C_Timer.After(0.05, function()
			if Compat.IsReplacePopupVisible() then
				Compat.ClickReplacePopupButton()
			end
		end)

		if IsPlayerActivelyCasting() then
			internal.state = "CASTING"
			StartCastingWatchdog()
			CommitStateChange()
			return
		end

		C_Timer.After(0.45, function()
			if internal.completed > prevCompleted or IsPlayerActivelyCasting() then
				return
			end
			if Compat.IsReplacePopupVisible() then
				Compat.HideReplacePopup()
			end
			internal.autoChainUnsupported = true
			internal.queueRunning = false
			internal.state = "IDLE"
			RecalculateState(false)
			CommitStateChange()
		end)
	end)
end

--- Ejecuta el siguiente paso de la cola (invocado por clic o binding).
function Engine.ExecuteStep()
	if IsInCombat() then
		Engine.PauseQueue(REASON_IN_COMBAT)
		return
	end

	if internal.state == "DONE" then
		Engine.ResetQueue()
		return
	end

	if Compat.IsReplacePopupVisible() or internal.state == "AWAITING_REPLACE" then
		local confirmed = Compat.ClickReplacePopupButton()
		if confirmed then
			internal.replaceConfirmed = true
			internal.hadReplacePrompt = false
			internal.queueRunning = true
			internal.state = "CASTING"
			internal.pauseReason = nil
			StartCastingWatchdog()
			CommitStateChange()
		else
			Engine.PauseQueue(REASON_CRAFT_FAILED)
		end
		return
	end

	if internal.state == "CASTING" then
		if IsPlayerActivelyCasting() then
			return
		end
		-- Si no hay cast ni popup activo, recuperamos el estado antes de continuar.
		internal.state = "IDLE"
		RecalculateState(false)
	end

	if not internal.recipeID or not Compat.IsEnchantingOpen() then
		CommitStateChange()
		return
	end

	local targetGUID = internal.target and internal.target.guid
	local resolvedTarget = targetGUID and Compat.ResolveTargetByGUID(targetGUID) or nil
	if not resolvedTarget then
		Engine.PauseQueue(REASON_NO_TARGET)
		return
	end
	internal.target = resolvedTarget

	local status = RefreshReagentInfo(internal.recipeID)
	if status and status.missingTool then
		Engine.PauseQueue(REASON_NO_TOOL)
		return
	end
	if not status or status.maxCraftable < 1 then
		Engine.PauseQueue(REASON_NO_REAGENTS)
		return
	end

	local reached = IsTargetSkillReached()
	if reached then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		return
	end

	if internal.completed >= internal.total then
		internal.state = "DONE"
		internal.pauseReason = nil
		internal.replaceConfirmed = false
		internal.queueRunning = false
		CommitStateChange()
		return
	end

	internal.pauseReason = nil
	internal.lastMessage = nil
	internal.queueRunning = true

	local ok, err = Compat.CraftEnchant(internal.recipeID, resolvedTarget.itemLocation, 1)
	if not ok then
		ns:Debug("CraftEnchant falló:", err)
		Engine.PauseQueue(REASON_CRAFT_FAILED)
		return
	end

	-- Confirmación inmediata en el mismo evento de hardware (equivale a Craft + StaticPopup1Button1:Click).
	if Compat.IsReplacePopupVisible() then
		if (ns.db and ns.db.autoConfirmReplace ~= false) or internal.replaceConfirmed then
			local confirmed = Compat.ClickReplacePopupButton()
			if confirmed then
				internal.replaceConfirmed = true
				internal.hadReplacePrompt = false
			end
		end
	end

	if Compat.IsReplacePopupVisible() or internal.state == "AWAITING_REPLACE" then
		HandleReplaceEnchantPrompt()
		return
	elseif IsPlayerActivelyCasting() then
		internal.state = "CASTING"
		StartCastingWatchdog()
	else
		-- Dejar en READY hasta que UNIT_SPELLCAST_START o REPLACE_ENCHANT confirmen.
		internal.state = "READY"
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function()
				if Compat.IsReplacePopupVisible() and internal.state ~= "AWAITING_REPLACE" and internal.state ~= "DONE" and internal.state ~= "PAUSED" then
					HandleReplaceEnchantPrompt()
				end
			end)
		end
	end

	CommitStateChange()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("UNIT_SPELLCAST_START")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_STOP")
eventFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_FAILED")
eventFrame:RegisterEvent("REPLACE_ENCHANT")
pcall(eventFrame.RegisterEvent, eventFrame, "REPLACE_TRADESKILL_ENCHANT")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
	if event == "UNIT_SPELLCAST_START" then
		if arg1 == "player" and internal.recipeID and internal.target then
			if internal.state == "AWAITING_REPLACE" or internal.hadReplacePrompt then
				internal.replaceConfirmed = true
				internal.hadReplacePrompt = false
			end
			if internal.state == "READY" or internal.state == "AWAITING_REPLACE" then
				internal.state = "CASTING"
				StartCastingWatchdog()
				CommitStateChange()
			end
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if arg1 == "player" and (internal.state == "CASTING" or (internal.recipeID and arg3 == internal.recipeID)) then
			internal.completed = internal.completed + 1
			if internal.recipeID then
				RefreshReagentInfo(internal.recipeID)
			end
			local shouldAutoChain = false
			local reached, curSkill, tgtSkill = IsTargetSkillReached()
			if reached then
				internal.state = "DONE"
				internal.pauseReason = nil
				internal.replaceConfirmed = false
				internal.queueRunning = false
				ns:Print("Objetivo de habilidad alcanzado (" .. tostring(curSkill) .. "/" .. tostring(tgtSkill) .. ").")
				PlayActionSound()
			elseif internal.completed >= internal.total then
				internal.state = "DONE"
				internal.pauseReason = nil
				internal.replaceConfirmed = false
				internal.queueRunning = false
				PlayActionSound()
			else
				internal.state = "IDLE"
				RecalculateState(false)
				shouldAutoChain = (internal.queueRunning and internal.state == "READY" and not internal.autoChainUnsupported)
			end
			CommitStateChange()
			if shouldAutoChain then
				ScheduleNextAutoCraft()
			end
		end
	elseif event == "UNIT_SPELLCAST_STOP" then
		if arg1 == "player" and internal.state == "CASTING" and C_Timer and C_Timer.After then
			C_Timer.After(0, function()
				if internal.state == "CASTING" and not IsPlayerActivelyCasting() and not Compat.IsReplacePopupVisible() then
					internal.state = "IDLE"
					RecalculateState(false)
					CommitStateChange()
				end
			end)
		end
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
		if arg1 == "player" and internal.state == "CASTING" then
			if Compat.IsReplacePopupVisible() then
				HandleReplaceEnchantPrompt()
				return
			else
				if internal.recipeID then
					RefreshReagentInfo(internal.recipeID)
				end
				internal.state = "IDLE"
				RecalculateState(false)
			end
			CommitStateChange()
		end
	elseif event == "REPLACE_ENCHANT" or event == "REPLACE_TRADESKILL_ENCHANT" then
		HandleReplaceEnchantPrompt()
	elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
		if internal.recipeID then
			RefreshReagentInfo(internal.recipeID)
			local targetMissing = false
			if internal.target and internal.target.guid then
				local resolved = Compat.ResolveTargetByGUID(internal.target.guid)
				if resolved then
					internal.target = resolved
				else
					targetMissing = true
				end
			end

			if internal.state ~= "CASTING" and internal.state ~= "AWAITING_REPLACE" and internal.state ~= "DONE" then
				if targetMissing and internal.state ~= "IDLE" then
					internal.state = "PAUSED"
					internal.pauseReason = REASON_NO_TARGET
				else
					RecalculateState(true)
				end
			end
			CommitStateChange()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		if internal.bindingActive then
			internal.pendingClearBindings = true
		end
		if internal.state == "READY" or internal.state == "AWAITING_REPLACE" or internal.state == "CASTING" then
			Engine.PauseQueue(REASON_IN_COMBAT)
		else
			EmitStateChanged()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if internal.pendingClearBindings then
			ClearOverrideBindings(bindingOwner)
			internal.pendingClearBindings = false
			internal.bindingActive = false
		end
		CommitStateChange()
	elseif event == "TRADE_SKILL_SHOW" then
		CommitStateChange()
	elseif event == "TRADE_SKILL_CLOSE" then
		CommitStateChange()
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function()
				CommitStateChange()
			end)
		end
	end
end)

if hooksecurefunc then
	if StaticPopup_Show then
		hooksecurefunc("StaticPopup_Show", function(which)
			if type(which) == "string" and which:upper():find("ENCHANT") ~= nil then
				ns:Debug("StaticPopup_Show:", which)
				HandleReplaceEnchantPrompt()
			end
		end)
	end
	if StaticPopup_Hide then
		hooksecurefunc("StaticPopup_Hide", function(which)
			if type(which) == "string" and which:upper():find("ENCHANT") ~= nil and C_Timer and C_Timer.After then
				C_Timer.After(0, function()
					if internal.state == "AWAITING_REPLACE" and not Compat.IsReplacePopupVisible() and not IsPlayerActivelyCasting() then
						internal.hadReplacePrompt = false
						internal.state = "IDLE"
						RecalculateState(false)
						CommitStateChange()
					end
				end)
			end
		end)
	end
end

ns:RegisterCallback("ADDON_INITIALIZED", function()
	ApplyBinding()
end)
