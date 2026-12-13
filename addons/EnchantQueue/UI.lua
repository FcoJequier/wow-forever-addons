local addonName, ns = ...

local UI = {}
ns.UI = UI

local BAR_HEIGHT = 40
local MAX_MENU_ROWS = 10
local MENU_ROW_HEIGHT = 28

local STATE_COLORS = {
    IDLE = { 0.35, 0.35, 0.35, 0.25 },
    READY = { 0.16, 0.68, 0.24, 0.30 },
    AWAITING_REPLACE = { 0.85, 0.58, 0.12, 0.35 },
    CASTING = { 0.18, 0.52, 0.90, 0.35 },
    PAUSED = { 0.85, 0.45, 0.12, 0.32 },
    DONE = { 0.16, 0.72, 0.82, 0.35 },
    COMBAT = { 0.80, 0.18, 0.18, 0.35 },
}

local isInitialized = false
local manualHidden = false
local professionsFrame = nil
local panel = nil
local targetMenu = nil
local menuTargets = {}
local menuScrollOffset = 0
local stateCallbackRegistered = false
local syncPending = false

local hookedSchematicForms = setmetatable({}, { __mode = "k" })
local hookedEnchantSlots = setmetatable({}, { __mode = "k" })
local hookedTransactions = setmetatable({}, { __mode = "k" })

local widgets = {
    progressBar = nil,
    targetButton = nil,
    targetIcon = nil,
    targetText = nil,
    decButton = nil,
    countEditBox = nil,
    incButton = nil,
    maxButton = nil,
    targetSkillEditBox = nil,
    actionButton = nil,
    macroButton = nil,
    resetButton = nil,
    menuRows = {},
    menuEmptyText = nil,
}

--------------------------------------------------------------------------------
-- Helpers locales
--------------------------------------------------------------------------------

local function IsBlizzardProfessionsLoaded()
    if C_AddOns and type(C_AddOns.IsAddOnLoaded) == "function" then
        return C_AddOns.IsAddOnLoaded("Blizzard_Professions")
    end
    if type(IsAddOnLoaded) == "function" then
        return IsAddOnLoaded("Blizzard_Professions")
    end
    return false
end

local function SetButtonEnabled(btn, enabled)
    if not btn then
        return
    end
    if enabled then
        if type(btn.Enable) == "function" then
            btn:Enable()
        end
        if type(btn.SetEnabled) == "function" then
            btn:SetEnabled(true)
        end
    else
        if type(btn.Disable) == "function" then
            btn:Disable()
        end
        if type(btn.SetEnabled) == "function" then
            btn:SetEnabled(false)
        end
    end
end

local function ApplyBackdropSafe(frame, backdropInfo, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
    if not frame or type(frame.SetBackdrop) ~= "function" then
        return
    end
    frame:SetBackdrop(backdropInfo)
    if type(frame.SetBackdropColor) == "function" and bgR then
        frame:SetBackdropColor(bgR, bgG, bgB, bgA or 1)
    end
    if type(frame.SetBackdropBorderColor) == "function" and borderR then
        frame:SetBackdropBorderColor(borderR, borderG, borderB, borderA or 1)
    end
end

local function FormatTargetLocation(target)
    if not target then
        return ""
    end
    if target.isEquipped then
        return "Equipado"
    end
    if target.bagID ~= nil then
        return "Bolsa " .. tostring(target.bagID)
    end
    return "Bolsa"
end

--------------------------------------------------------------------------------
-- Sincronización segura con ProfessionsFrame / SchematicForm
--------------------------------------------------------------------------------

local function ApplyAnchor()
    if not panel or not professionsFrame then
        return
    end
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", professionsFrame, "BOTTOMLEFT", 0, -2)
    panel:SetPoint("TOPRIGHT", professionsFrame, "BOTTOMRIGHT", 0, -2)
end

local function ShouldShowPanel()
    if manualHidden then
        return false
    end
    if not professionsFrame or not professionsFrame:IsShown() then
        return false
    end
    if not (ns.Compat and ns.Compat.IsEnchantingOpen and ns.Compat.IsEnchantingOpen()) then
        return false
    end
    local recipeInfo = ns.Compat.GetSelectedRecipeInfo and ns.Compat.GetSelectedRecipeInfo()
    return recipeInfo ~= nil and recipeInfo.recipeID ~= nil
end

local function SyncRecipeFromCompat(explicitRecipeInfo)
    if not (ns.Compat and ns.Engine and ns.Engine.SetRecipe) then
        return
    end

    if not ns.Compat.IsEnchantingOpen() then
        local currentState = ns.Engine.GetState and ns.Engine.GetState()
        if currentState and currentState.recipeID ~= nil then
            ns.Engine.SetRecipe(nil, nil)
        end
        return
    end

    local recipeInfo = explicitRecipeInfo
    if not (recipeInfo and recipeInfo.recipeID) then
        recipeInfo = ns.Compat.GetSelectedRecipeInfo()
    elseif recipeInfo.isEnchantingRecipe == false then
        recipeInfo = nil
    end

    local currentState = ns.Engine.GetState and ns.Engine.GetState()
    if recipeInfo and recipeInfo.recipeID then
        local recipeName = recipeInfo.name or (currentState and currentState.recipeName) or ("Receta #" .. tostring(recipeInfo.recipeID))
        if not currentState or currentState.recipeID ~= recipeInfo.recipeID or currentState.recipeName ~= recipeName then
            ns.Engine.SetRecipe(recipeInfo.recipeID, recipeName)
        end
    else
        if currentState and currentState.recipeID ~= nil then
            ns.Engine.SetRecipe(nil, nil)
        end
    end
end

local function SyncNativeTargetFromSchematic(allowClear)
    if not (ns.Compat and ns.Compat.GetNativeEnchantTarget and ns.Engine and ns.Engine.GetState and ns.Engine.SetTarget) then
        return
    end
    if not ns.Compat.IsEnchantingOpen() then
        return
    end

    local currentState = ns.Engine.GetState()
    if not currentState or not currentState.recipeID then
        return
    end

    local nativeTarget = ns.Compat.GetNativeEnchantTarget()
    local currentGUID = currentState.target and currentState.target.guid or nil
    local nativeGUID = nativeTarget and nativeTarget.guid or nil

    if nativeGUID then
        if nativeGUID ~= currentGUID then
            ns.Engine.SetTarget(nativeTarget, true)
        end
    elseif allowClear and currentGUID ~= nil then
        ns.Engine.SetTarget(nil, true)
    end
end

local function DeferredSyncNativeTarget(allowClear)
    if syncPending then
        return
    end
    syncPending = true
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0, function()
            syncPending = false
            SyncNativeTargetFromSchematic(allowClear)
        end)
    else
        syncPending = false
        SyncNativeTargetFromSchematic(allowClear)
    end
end

local function OnSchematicTargetMaybeChanged()
    DeferredSyncNativeTarget(true)
end

local function HookSchematicSubObjects(schematicForm)
    if type(schematicForm) ~= "table" then
        return
    end

    local enchantSlot = schematicForm.enchantSlot
    if type(enchantSlot) == "table" and not hookedEnchantSlots[enchantSlot] then
        hookedEnchantSlots[enchantSlot] = true
        if type(enchantSlot.SetItem) == "function" then
            hooksecurefunc(enchantSlot, "SetItem", OnSchematicTargetMaybeChanged)
        end
        if type(enchantSlot.Update) == "function" then
            hooksecurefunc(enchantSlot, "Update", OnSchematicTargetMaybeChanged)
        end
        if type(enchantSlot.Init) == "function" then
            hooksecurefunc(enchantSlot, "Init", OnSchematicTargetMaybeChanged)
        end
        if type(enchantSlot.HasScript) == "function" and enchantSlot:HasScript("OnClick") and type(enchantSlot.HookScript) == "function" then
            enchantSlot:HookScript("OnClick", OnSchematicTargetMaybeChanged)
        elseif type(enchantSlot.Button) == "table" and type(enchantSlot.Button.HasScript) == "function" and enchantSlot.Button:HasScript("OnClick") and type(enchantSlot.Button.HookScript) == "function" then
            enchantSlot.Button:HookScript("OnClick", OnSchematicTargetMaybeChanged)
        end
    end

    local transaction = schematicForm.transaction
    if type(transaction) == "table" and not hookedTransactions[transaction] then
        hookedTransactions[transaction] = true
        if type(transaction.SetEnchantAllocation) == "function" then
            hooksecurefunc(transaction, "SetEnchantAllocation", OnSchematicTargetMaybeChanged)
        end
        if type(transaction.ClearEnchantAllocations) == "function" then
            hooksecurefunc(transaction, "ClearEnchantAllocations", OnSchematicTargetMaybeChanged)
        end
        if type(transaction.ClearAllocations) == "function" then
            hooksecurefunc(transaction, "ClearAllocations", OnSchematicTargetMaybeChanged)
        end
        if type(transaction.SetAllocations) == "function" then
            hooksecurefunc(transaction, "SetAllocations", OnSchematicTargetMaybeChanged)
        end
    end
end

local function OnSchematicFormInit(form, recipeInfo)
    HookSchematicSubObjects(form)
    SyncRecipeFromCompat(recipeInfo)
    SyncNativeTargetFromSchematic(false)
    UI.Refresh()
end

local function OnRecipeSelected(arg1, arg2)
    local recipeInfo = (type(arg1) == "table" and arg1.recipeID) and arg1
        or (type(arg2) == "table" and arg2.recipeID) and arg2
        or nil

    if targetMenu and targetMenu:IsShown() then
        targetMenu:Hide()
    end

    SyncRecipeFromCompat(recipeInfo)
    if professionsFrame and professionsFrame.CraftingPage and professionsFrame.CraftingPage.SchematicForm then
        HookSchematicSubObjects(professionsFrame.CraftingPage.SchematicForm)
    end
    SyncNativeTargetFromSchematic(false)
    UI.Refresh()
end

local function OnProfessionsShow()
    manualHidden = false
    local schematicForm = (professionsFrame and professionsFrame.CraftingPage and professionsFrame.CraftingPage.SchematicForm)
        or (ns.Compat and ns.Compat.GetSchematicForm and ns.Compat.GetSchematicForm())
    if schematicForm then
        HookSchematicSubObjects(schematicForm)
    end
    SyncRecipeFromCompat(nil)
    SyncNativeTargetFromSchematic(false)
    UI.Refresh()
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            SyncRecipeFromCompat(nil)
            SyncNativeTargetFromSchematic(false)
            UI.Refresh()
        end)
    end
end

local function OnProfessionsHide()
    if targetMenu then
        targetMenu:Hide()
    end
    if panel then
        panel:Hide()
    end
    if ns.Engine and ns.Engine.RefreshBinding then
        ns.Engine.RefreshBinding()
    end
end

--------------------------------------------------------------------------------
-- Menú desplegable de objetivos (abre hacia arriba desde la barra inferior)
--------------------------------------------------------------------------------

local function RenderTargetMenuRows()
    if not targetMenu then
        return
    end

    local totalTargets = #menuTargets
    local maxOffset = math.max(0, totalTargets - MAX_MENU_ROWS)
    if menuScrollOffset < 0 then
        menuScrollOffset = 0
    elseif menuScrollOffset > maxOffset then
        menuScrollOffset = maxOffset
    end

    if totalTargets == 0 then
        if widgets.menuEmptyText then
            widgets.menuEmptyText:Show()
        end
        for i = 1, MAX_MENU_ROWS do
            widgets.menuRows[i]:Hide()
        end
        targetMenu:SetHeight(56)
        return
    end

    if widgets.menuEmptyText then
        widgets.menuEmptyText:Hide()
    end

    local currentState = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
    local currentGUID = currentState and currentState.target and currentState.target.guid or nil
    local visibleCount = math.min(totalTargets, MAX_MENU_ROWS)

    for i = 1, MAX_MENU_ROWS do
        local row = widgets.menuRows[i]
        local idx = menuScrollOffset + i
        local target = menuTargets[idx]
        if target then
            row.targetData = target
            row.icon:SetTexture(target.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.nameText:SetText(target.link or target.name or "Ítem")
            row.locText:SetText(FormatTargetLocation(target))
            if currentGUID and target.guid == currentGUID then
                row.selectedTex:Show()
            else
                row.selectedTex:Hide()
            end
            row:Show()
        else
            row.targetData = nil
            row:Hide()
        end
    end

    targetMenu:SetHeight(16 + (visibleCount * MENU_ROW_HEIGHT))
end

local function PopulateTargetMenu()
    if not targetMenu then
        return
    end

    menuTargets = {}
    menuScrollOffset = 0

    local stateData = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
    local recipeID = stateData and stateData.recipeID
    if recipeID and ns.Compat and ns.Compat.GetEligibleTargets then
        local list = ns.Compat.GetEligibleTargets(recipeID)
        if type(list) == "table" then
            menuTargets = list
        end
    end

    RenderTargetMenuRows()
end

local function CreateTargetMenu(parentBar)
    local menu = CreateFrame("Frame", nil, parentBar, "BackdropTemplate")
    menu:SetWidth(270)
    menu:SetHeight(100)
    menu:SetPoint("BOTTOMLEFT", widgets.targetButton, "TOPLEFT", 0, 4)
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel(parentBar:GetFrameLevel() + 20)
    menu:EnableMouse(true)
    if type(menu.EnableMouseWheel) == "function" then
        menu:EnableMouseWheel(true)
    end
    menu:SetClampedToScreen(true)
    menu:Hide()

    ApplyBackdropSafe(menu, {
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    }, 0.08, 0.08, 0.10, 0.98, 0.70, 0.70, 0.72, 1)

    menu:SetScript("OnMouseWheel", function(_, delta)
        if #menuTargets <= MAX_MENU_ROWS then
            return
        end
        menuScrollOffset = menuScrollOffset - (delta > 0 and 1 or -1)
        RenderTargetMenuRows()
    end)

    local emptyText = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText:SetPoint("CENTER", menu, "CENTER", 0, 0)
    emptyText:SetWidth(240)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetText("Sin ítems elegibles en bolsas o equipo")
    emptyText:SetTextColor(0.75, 0.75, 0.75)
    emptyText:Hide()
    widgets.menuEmptyText = emptyText

    for i = 1, MAX_MENU_ROWS do
        local row = CreateFrame("Button", nil, menu)
        row:SetSize(256, MENU_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 7, -8 - ((i - 1) * MENU_ROW_HEIGHT))
        row:RegisterForClicks("LeftButtonUp")

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row)
        hl:SetColorTexture(1, 0.82, 0, 0.18)

        local sel = row:CreateTexture(nil, "BACKGROUND")
        sel:SetAllPoints(row)
        sel:SetColorTexture(0.20, 0.75, 0.30, 0.22)
        sel:Hide()
        row.selectedTex = sel

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.icon = icon

        local locText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        locText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        locText:SetJustifyH("RIGHT")
        row.locText = locText

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        nameText:SetPoint("RIGHT", locText, "LEFT", -6, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        row.nameText = nameText

        row:SetScript("OnClick", function(self)
            if self.targetData and ns.Engine and ns.Engine.SetTarget then
                ns.Engine.SetTarget(self.targetData, false)
            end
            menu:Hide()
        end)

        row:SetScript("OnEnter", function(self)
            if self.targetData and self.targetData.link and GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.targetData.link)
                GameTooltip:Show()
            end
        end)

        row:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)

        row:Hide()
        widgets.menuRows[i] = row
    end

    return menu
end

--------------------------------------------------------------------------------
-- Construcción de la barra minimalista inferior
--------------------------------------------------------------------------------

local function CreatePanel()
    if panel then
        return panel
    end

    local parentFrame = professionsFrame or UIParent
    local frame = CreateFrame("Frame", "EnchantQueuePanel", parentFrame, "BackdropTemplate")
    frame:SetHeight(BAR_HEIGHT)
    frame:SetFrameStrata((professionsFrame and professionsFrame:GetFrameStrata()) or "HIGH")
    frame:SetFrameLevel(((professionsFrame and professionsFrame:GetFrameLevel()) or 1) + 5)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:Hide()

    ApplyBackdropSafe(frame, {
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    }, 0.08, 0.08, 0.10, 0.94, 0.55, 0.55, 0.58, 1)

    frame:SetScript("OnHide", function()
        if targetMenu then
            targetMenu:Hide()
        end
        if ns.Engine and ns.Engine.RefreshBinding then
            ns.Engine.RefreshBinding()
        end
    end)

    -- Barra de progreso sutil integrada de fondo a lo largo de la tira
    local progressBar = CreateFrame("StatusBar", nil, frame)
    progressBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
    progressBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    progressBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    progressBar:SetMinMaxValues(0, 1)
    progressBar:SetValue(0)
    progressBar:SetStatusBarColor(0.16, 0.68, 0.24, 0.28)
    widgets.progressBar = progressBar

    -- 1. Botón selector de ítem objetivo (izquierda)
    local targetBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    targetBtn:SetSize(165, 26)
    targetBtn:SetPoint("LEFT", frame, "LEFT", 8, 0)
    targetBtn:RegisterForClicks("LeftButtonUp")

    ApplyBackdropSafe(targetBtn, {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    }, 0.12, 0.12, 0.15, 0.90, 0.45, 0.45, 0.48, 1)

    local targetIcon = targetBtn:CreateTexture(nil, "ARTWORK")
    targetIcon:SetSize(20, 20)
    targetIcon:SetPoint("LEFT", targetBtn, "LEFT", 4, 0)
    targetIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")

    local targetArrow = targetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    targetArrow:SetPoint("RIGHT", targetBtn, "RIGHT", -5, 0)
    targetArrow:SetText("^")
    targetArrow:SetTextColor(0.85, 0.85, 0.85)

    local targetText = targetBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    targetText:SetPoint("LEFT", targetIcon, "RIGHT", 6, 0)
    targetText:SetPoint("RIGHT", targetArrow, "LEFT", -4, 0)
    targetText:SetJustifyH("LEFT")
    targetText:SetWordWrap(false)
    targetText:SetText("Elegir ítem...")

    targetBtn:SetScript("OnClick", function()
        if InCombatLockdown and InCombatLockdown() then
            return
        end
        if targetMenu:IsShown() then
            targetMenu:Hide()
        else
            PopulateTargetMenu()
            targetMenu:Show()
        end
    end)

    targetBtn:SetScript("OnEnter", function(self)
        local st = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        local target = st and st.target
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if target and target.link then
                GameTooltip:SetHyperlink(target.link)
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Ubicación: " .. FormatTargetLocation(target) .. " (clic para cambiar)", 0.7, 0.9, 1)
            else
                GameTooltip:SetText("Ítem objetivo", 1, 0.82, 0)
                GameTooltip:AddLine("Haz clic para elegir el ítem a encantar.", 1, 1, 1)
            end
            GameTooltip:Show()
        end
    end)
    targetBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    widgets.targetButton = targetBtn
    widgets.targetIcon = targetIcon
    widgets.targetText = targetText

    -- 2. Botones derechos (de derecha a izquierda para evitar solapamientos)
    local resetBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    resetBtn:SetSize(24, 24)
    resetBtn:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    resetBtn:SetText("R")
    resetBtn:SetScript("OnClick", function()
        if targetMenu and targetMenu:IsShown() then
            targetMenu:Hide()
        end
        if ns.Engine and ns.Engine.ResetQueue then
            ns.Engine.ResetQueue()
        end
    end)
    resetBtn:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Reiniciar cola", 1, 0.82, 0)
            GameTooltip:Show()
        end
    end)
    resetBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.resetButton = resetBtn

    local macroBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    macroBtn:SetSize(24, 24)
    macroBtn:SetPoint("RIGHT", resetBtn, "LEFT", -4, 0)
    macroBtn:SetText("M")
    macroBtn:SetScript("OnClick", function()
        if ns.CreateOrShowMacro then
            ns.CreateOrShowMacro()
        end
    end)
    macroBtn:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Crear macro", 1, 0.82, 0)
            GameTooltip:AddLine("Crea /click EnchantQueueActionButton para ponerla en tu barra de acción.", 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    macroBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.macroButton = macroBtn

    -- Botón principal (único nombre global permitido para /click EnchantQueueActionButton)
    local actionBtn = CreateFrame("Button", "EnchantQueueActionButton", frame, "UIPanelButtonTemplate")
    actionBtn:SetSize(145, 24)
    actionBtn:SetPoint("RIGHT", macroBtn, "LEFT", -6, 0)
    actionBtn:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    actionBtn:SetText("Encantar (0/0)")
    local lastActionClickAt = 0
    actionBtn:SetScript("OnClick", function()
        local now = GetTime and GetTime() or 0
        if (now - lastActionClickAt) < 0.08 then
            return
        end
        lastActionClickAt = now
        if targetMenu and targetMenu:IsShown() then
            targetMenu:Hide()
        end
        if ns.Engine and ns.Engine.ExecuteStep then
            ns.Engine.ExecuteStep()
        end
    end)
    actionBtn:SetScript("OnEnter", function(self)
        local st = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("EnchantQueue", 1, 0.82, 0)
            GameTooltip:AddLine("1 clic = Encantar + auto-confirmar reemplazo.", 1, 1, 1)
            if st and st.pauseReason then
                GameTooltip:AddLine("Estado: " .. tostring(st.pauseReason), 1, 0.5, 0.2)
            end
            GameTooltip:Show()
        end
    end)
    actionBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.actionButton = actionBtn

    -- 3. Controles de cantidad compactos entre selector y botón principal
    local maxBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    maxBtn:SetSize(38, 22)
    maxBtn:SetPoint("RIGHT", actionBtn, "LEFT", -8, 0)
    maxBtn:SetText("Máx")
    maxBtn:SetScript("OnClick", function()
        if ns.Engine and ns.Engine.SetMaxCount then
            ns.Engine.SetMaxCount()
        end
    end)
    widgets.maxButton = maxBtn

    local incBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    incBtn:SetSize(22, 22)
    incBtn:SetPoint("RIGHT", maxBtn, "LEFT", -4, 0)
    incBtn:SetText("+")
    incBtn:SetScript("OnClick", function()
        if not (ns.Engine and ns.Engine.GetState and ns.Engine.SetTargetCount) then
            return
        end
        local stateData = ns.Engine.GetState()
        local currentTotal = (stateData and tonumber(stateData.total)) or 0
        ns.Engine.SetTargetCount(currentTotal + 1)
    end)
    widgets.incButton = incBtn

    local countEditBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    countEditBox:SetSize(36, 22)
    countEditBox:SetPoint("RIGHT", incBtn, "LEFT", -6, 0)
    countEditBox:SetAutoFocus(false)
    countEditBox:SetNumeric(true)
    countEditBox:SetMaxLetters(4)
    countEditBox:SetJustifyH("CENTER")
    countEditBox:SetText("1")

    local function CommitEditBoxValue(self)
        local val = tonumber(self:GetText())
        if val and val >= 1 and ns.Engine and ns.Engine.SetTargetCount then
            ns.Engine.SetTargetCount(math.floor(val))
        end
        local updatedState = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        local updatedTotal = (updatedState and tonumber(updatedState.total)) or 1
        self:SetText(tostring(updatedTotal))
    end

    countEditBox:SetScript("OnEnterPressed", function(self)
        CommitEditBoxValue(self)
        self:ClearFocus()
    end)
    countEditBox:SetScript("OnEscapePressed", function(self)
        local stateData = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        local currentTotal = (stateData and tonumber(stateData.total)) or 1
        self:SetText(tostring(currentTotal))
        self:ClearFocus()
    end)
    countEditBox:SetScript("OnEditFocusLost", function(self)
        CommitEditBoxValue(self)
    end)
    widgets.countEditBox = countEditBox

    local decBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    decBtn:SetSize(22, 22)
    decBtn:SetPoint("RIGHT", countEditBox, "LEFT", -6, 0)
    decBtn:SetText("-")
    decBtn:SetScript("OnClick", function()
        if not (ns.Engine and ns.Engine.GetState and ns.Engine.SetTargetCount) then
            return
        end
        local stateData = ns.Engine.GetState()
        local currentTotal = (stateData and tonumber(stateData.total)) or 1
        ns.Engine.SetTargetCount(math.max(1, currentTotal - 1))
    end)
    widgets.decButton = decBtn

    -- 4. Meta de habilidad (parar al llegar a X skill; 0 o vacío = desactivado)
    local skillEditBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    skillEditBox:SetSize(36, 22)
    skillEditBox:SetPoint("RIGHT", decBtn, "LEFT", -10, 0)
    skillEditBox:SetAutoFocus(false)
    skillEditBox:SetNumeric(true)
    skillEditBox:SetMaxLetters(3)
    skillEditBox:SetJustifyH("CENTER")
    skillEditBox:SetText("")

    local skillLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    skillLabel:SetPoint("RIGHT", skillEditBox, "LEFT", -4, 0)
    skillLabel:SetText("Meta:")
    skillLabel:SetTextColor(0.85, 0.85, 0.85)

    local function CommitSkillValue(self)
        local raw = (self:GetText() or ""):gsub("%s+", "")
        local val = tonumber(raw) or 0
        if ns.Engine and ns.Engine.SetTargetSkill then
            ns.Engine.SetTargetSkill(math.max(0, math.floor(val)))
        end
        local updatedState = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        local saved = (updatedState and tonumber(updatedState.targetSkill)) or 0
        self:SetText(saved > 0 and tostring(saved) or "")
    end

    skillEditBox:SetScript("OnEnterPressed", function(self)
        CommitSkillValue(self)
        self:ClearFocus()
    end)
    skillEditBox:SetScript("OnEscapePressed", function(self)
        local stateData = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
        local saved = (stateData and tonumber(stateData.targetSkill)) or 0
        self:SetText(saved > 0 and tostring(saved) or "")
        self:ClearFocus()
    end)
    skillEditBox:SetScript("OnEditFocusLost", function(self)
        CommitSkillValue(self)
    end)
    skillEditBox:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Meta de habilidad", 1, 0.82, 0)
            GameTooltip:AddLine("Fija un nivel objetivo (ej. 225) para detener la cola automáticamente al alcanzarlo. Vacío o 0 = sin límite.", 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    skillEditBox:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.targetSkillEditBox = skillEditBox

    targetMenu = CreateTargetMenu(frame)
    panel = frame
    return frame
end

--------------------------------------------------------------------------------
-- Renderizado de estado
--------------------------------------------------------------------------------

local function RenderState(stateData)
    if not panel then
        return
    end

    local data = stateData or {}
    local state = data.state or "IDLE"
    local inCombat = data.inCombat and true or false
    local completed = tonumber(data.completed) or 0
    local total = tonumber(data.total) or 1
    local maxCraftable = tonumber(data.maxCraftable) or 0
    local target = data.target
    local missingTool = data.missingTool
    local pauseReason = data.pauseReason

    -- Color sutil de progreso según estado
    local colorKey = inCombat and "COMBAT" or state
    local c = STATE_COLORS[colorKey] or STATE_COLORS.IDLE
    local barMax = math.max(total, 1)
    local barVal = math.max(0, math.min(completed, barMax))
    widgets.progressBar:SetMinMaxValues(0, barMax)
    widgets.progressBar:SetValue(barVal)
    widgets.progressBar:SetStatusBarColor(c[1], c[2], c[3], c[4])

    -- Selector de objetivo
    if target then
        widgets.targetIcon:SetTexture(target.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        widgets.targetText:SetText(target.link or target.name or "Ítem")
        widgets.targetText:SetTextColor(1, 1, 1)
    else
        widgets.targetIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        widgets.targetText:SetText("Elegir ítem...")
        widgets.targetText:SetTextColor(1, 0.82, 0)
    end
    SetButtonEnabled(widgets.targetButton, not inCombat)

    -- Repeticiones
    local canEditCount = (not inCombat) and (state ~= "CASTING")
    SetButtonEnabled(widgets.decButton, canEditCount and (total > 1))
    SetButtonEnabled(widgets.incButton, canEditCount)
    SetButtonEnabled(widgets.maxButton, canEditCount and (maxCraftable >= 1))
    widgets.countEditBox:EnableMouse(canEditCount)
    if canEditCount then
        widgets.countEditBox:SetTextColor(1, 1, 1)
    else
        widgets.countEditBox:SetTextColor(0.55, 0.55, 0.55)
        widgets.countEditBox:ClearFocus()
    end
    if not widgets.countEditBox:HasFocus() then
        widgets.countEditBox:SetText(tostring(total))
    end

    -- Botón principal
    local actionText
    if inCombat then
        actionText = "En combate"
    elseif missingTool then
        actionText = "Falta vara"
    elseif state == "AWAITING_REPLACE" then
        actionText = "Confirmar (" .. completed .. "/" .. total .. ")"
    elseif state == "CASTING" then
        actionText = "Encantando..."
    elseif state == "DONE" then
        actionText = "Hecho (Reiniciar)"
    elseif type(pauseReason) == "string" and pauseReason ~= "" and maxCraftable < 1 then
        actionText = "Sin materiales"
    else
        actionText = "Encantar (" .. completed .. "/" .. total .. ")"
    end
    widgets.actionButton:SetText(actionText)

    local isDone = (state == "DONE")
    local actionEnabled
    if isDone then
        actionEnabled = true
    elseif inCombat or (not target) or (state == "CASTING") then
        actionEnabled = false
    elseif state == "AWAITING_REPLACE" then
        actionEnabled = true
    else
        actionEnabled = (maxCraftable >= 1) and (not missingTool)
    end
    SetButtonEnabled(widgets.actionButton, actionEnabled)
    SetButtonEnabled(widgets.macroButton, not inCombat)
    SetButtonEnabled(widgets.resetButton, true)

    if widgets.targetSkillEditBox then
        widgets.targetSkillEditBox:EnableMouse(not inCombat)
        if not widgets.targetSkillEditBox:HasFocus() then
            local tgtSkill = tonumber(data.targetSkill) or 0
            widgets.targetSkillEditBox:SetText(tgtSkill > 0 and tostring(tgtSkill) or "")
        end
    end
end

--------------------------------------------------------------------------------
-- Callbacks y API pública
--------------------------------------------------------------------------------

local function OnStateChanged()
    UI.Refresh()
end

local function EnsureStateCallbackRegistered()
    if stateCallbackRegistered then
        return
    end
    if type(ns.RegisterCallback) == "function" then
        ns:RegisterCallback("STATE_CHANGED", OnStateChanged)
        stateCallbackRegistered = true
    end
end

function UI.Refresh()
    EnsureStateCallbackRegistered()

    if not isInitialized then
        if IsBlizzardProfessionsLoaded() and _G.ProfessionsFrame then
            UI.Init()
        end
        return
    end

    if not panel then
        return
    end

    ApplyAnchor()

    if not ShouldShowPanel() then
        if targetMenu then
            targetMenu:Hide()
        end
        panel:Hide()
        return
    end

    panel:Show()
    local stateData = ns.Engine and ns.Engine.GetState and ns.Engine.GetState()
    RenderState(stateData)

    if targetMenu and targetMenu:IsShown() then
        PopulateTargetMenu()
    end
end

function UI.TogglePanel()
    manualHidden = not manualHidden
    if not isInitialized and IsBlizzardProfessionsLoaded() and _G.ProfessionsFrame then
        UI.Init()
    else
        UI.Refresh()
    end
    return not manualHidden
end

function UI.Init()
    EnsureStateCallbackRegistered()

    if isInitialized then
        UI.Refresh()
        return
    end

    local pf = _G.ProfessionsFrame
    if not pf then
        return
    end
    professionsFrame = pf

    CreatePanel()
    ApplyAnchor()

    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", OnRecipeSelected, UI)
        EventRegistry:RegisterCallback("ProfessionsFrame.Hide", OnProfessionsHide, UI)
    end

    if type(pf.HookScript) == "function" then
        pf:HookScript("OnShow", OnProfessionsShow)
        pf:HookScript("OnHide", OnProfessionsHide)
    end

    if pf.CraftingPage and type(pf.CraftingPage.HookScript) == "function" then
        pf.CraftingPage:HookScript("OnShow", OnProfessionsShow)
        pf.CraftingPage:HookScript("OnHide", function()
            UI.Refresh()
        end)
    end

    local schematicForm = (pf.CraftingPage and pf.CraftingPage.SchematicForm)
        or (ns.Compat and ns.Compat.GetSchematicForm and ns.Compat.GetSchematicForm())
    if type(schematicForm) == "table" and not hookedSchematicForms[schematicForm] then
        hookedSchematicForms[schematicForm] = true
        if type(schematicForm.Init) == "function" then
            hooksecurefunc(schematicForm, "Init", OnSchematicFormInit)
        end
        if type(schematicForm.UpdateDetailsStats) == "function" then
            hooksecurefunc(schematicForm, "UpdateDetailsStats", function()
                DeferredSyncNativeTarget(false)
            end)
        end
        if type(schematicForm.UpdateAllSlots) == "function" then
            hooksecurefunc(schematicForm, "UpdateAllSlots", function()
                DeferredSyncNativeTarget(false)
            end)
        end
        HookSchematicSubObjects(schematicForm)
    end

    isInitialized = true

    if pf:IsShown() then
        OnProfessionsShow()
    else
        UI.Refresh()
    end
end

EnsureStateCallbackRegistered()

if IsBlizzardProfessionsLoaded() and _G.ProfessionsFrame then
    UI.Init()
else
    local loaderFrame = CreateFrame("Frame")
    loaderFrame:RegisterEvent("ADDON_LOADED")
    loaderFrame:SetScript("OnEvent", function(self, event, loadedAddon)
        if event == "ADDON_LOADED" and loadedAddon == "Blizzard_Professions" then
            self:UnregisterEvent("ADDON_LOADED")
            UI.Init()
        end
    end)
end
