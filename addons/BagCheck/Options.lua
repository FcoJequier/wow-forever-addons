local addonName, ns = ...

local Options = {}
ns.Options = Options

local panel = nil
local categoryID = nil
local refreshCallbacks = {}

local function RefreshWidgets()
	for i = 1, #refreshCallbacks do
		local ok, err = pcall(refreshCallbacks[i])
		if not ok and ns.Debug then
			ns:Debug("Error refrescando opciones: " .. tostring(err))
		end
	end
end

local function CreateCheckbox(parent, anchor, offsetY, labelKey, getter, setter)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)
	cb:SetHitRectInsets(0, -380, 0, 0)

	if cb.Text then
		cb.Text:SetText("")
		cb.Text:Hide()
	end
	if cb.text then
		cb.text:SetText("")
		cb.text:Hide()
	end

	local label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", cb, "RIGHT", 6, 0)
	label:SetText(ns.L[labelKey])
	label:SetJustifyH("LEFT")

	cb:SetScript("OnClick", function(self)
		local checked = self:GetChecked() and true or false
		setter(checked)
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	end)

	table.insert(refreshCallbacks, function()
		label:SetText(ns.L[labelKey])
		cb:SetChecked(getter() and true or false)
	end)

	return cb
end

local function CreateLanguageSelector(parent, anchor, offsetY)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(440, 24)
	row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", row, "LEFT", 4, 0)
	label:SetWidth(180)
	label:SetJustifyH("LEFT")
	label:SetText(ns.L.LANG_LABEL)

	local prevBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	prevBtn:SetSize(24, 22)
	prevBtn:SetPoint("LEFT", label, "RIGHT", 12, 0)
	prevBtn:SetText("<")

	local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	valText:SetWidth(150)
	valText:SetPoint("LEFT", prevBtn, "RIGHT", 6, 0)
	valText:SetJustifyH("CENTER")

	local nextBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	nextBtn:SetSize(24, 22)
	nextBtn:SetPoint("LEFT", valText, "RIGHT", 6, 0)
	nextBtn:SetText(">")

	local function GetLanguageEntryLabel(entry)
		if not entry then
			return ""
		end
		if entry.labelKey then
			return ns.L[entry.labelKey]
		end
		return entry.label or entry.code or ""
	end

	local function UpdateDisplay()
		label:SetText(ns.L.LANG_LABEL)
		local langs = ns.Locale and ns.Locale.GetSupportedLanguages and ns.Locale.GetSupportedLanguages() or {}
		local current = ns.Locale and ns.Locale.GetLanguageSetting and ns.Locale.GetLanguageSetting() or "auto"
		local display = current
		for i = 1, #langs do
			if langs[i].code == current then
				display = GetLanguageEntryLabel(langs[i])
				break
			end
		end
		valText:SetText(display)
	end

	local function CycleLanguage(delta)
		if not (ns.Locale and ns.Locale.GetSupportedLanguages and ns.Locale.SetLanguage) then
			return
		end
		local langs = ns.Locale.GetSupportedLanguages()
		if #langs == 0 then
			return
		end
		local current = ns.Locale.GetLanguageSetting()
		local idx = 1
		for i = 1, #langs do
			if langs[i].code == current then
				idx = i
				break
			end
		end
		local nextIdx = ((idx - 1 + delta) % #langs) + 1
		local nextCode = langs[nextIdx].code
		ns.Locale.SetLanguage(nextCode)
	end

	prevBtn:SetScript("OnClick", function()
		CycleLanguage(-1)
	end)
	nextBtn:SetScript("OnClick", function()
		CycleLanguage(1)
	end)

	table.insert(refreshCallbacks, UpdateDisplay)
	return row
end

local function CreateStepper(parent, anchor, offsetY, labelKey, minVal, maxVal, step, key, defaultVal, suffix)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(440, 24)
	row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", row, "LEFT", 4, 0)
	label:SetWidth(270)
	label:SetJustifyH("LEFT")
	label:SetText(ns.L[labelKey])

	local minusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	minusBtn:SetSize(24, 22)
	minusBtn:SetPoint("LEFT", label, "RIGHT", 12, 0)
	minusBtn:SetText("-")

	local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	valText:SetWidth(54)
	valText:SetPoint("LEFT", minusBtn, "RIGHT", 4, 0)
	valText:SetJustifyH("CENTER")

	local plusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	plusBtn:SetSize(24, 22)
	plusBtn:SetPoint("LEFT", valText, "RIGHT", 4, 0)
	plusBtn:SetText("+")

	local function GetCurrent()
		local raw = ns.db and tonumber(ns.db[key]) or defaultVal
		return math.max(minVal, math.min(maxVal, math.floor(raw + 0.5)))
	end

	local function UpdateDisplay()
		label:SetText(ns.L[labelKey])
		local val = GetCurrent()
		valText:SetText(tostring(val) .. (suffix or ""))
		minusBtn:SetEnabled(val > minVal)
		plusBtn:SetEnabled(val < maxVal)
	end

	local function ApplyDelta(delta)
		if not ns.db then
			return
		end
		local nextVal = math.max(minVal, math.min(maxVal, GetCurrent() + delta))
		ns.db[key] = nextVal
		UpdateDisplay()
		ns:TriggerCallback("BAGCHECK_STATE_UPDATED")
	end

	minusBtn:SetScript("OnClick", function()
		ApplyDelta(-step)
	end)
	plusBtn:SetScript("OnClick", function()
		ApplyDelta(step)
	end)

	table.insert(refreshCallbacks, UpdateDisplay)
	return row
end

local function BuildPanel()
	if panel then
		return
	end

	panel = CreateFrame("Frame")
	panel.name = "BagCheck"

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
	title:SetText(ns.L.ADDON_NAME)

	local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	subtitle:SetText(ns.Locale.Format("OPT_SUBTITLE", tostring(ns.VERSION or "0.5.2")))

	local generalHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	generalHeader:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -14)
	generalHeader:SetText(ns.L.OPT_HEADER_GENERAL)

	local lastControl = CreateLanguageSelector(panel, generalHeader, -8)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-6,
		"OPT_AUTO_REPAIR",
		function()
			return ns.db and ns.db.autoRepair
		end,
		function(val)
			if ns.db then
				ns.db.autoRepair = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_AUTO_SELL_JUNK",
		function()
			return ns.db and ns.db.autoSellJunk
		end,
		function(val)
			if ns.db then
				ns.db.autoSellJunk = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_READY_CHECK_ALERT",
		function()
			return ns.db and ns.db.readyCheckAlert
		end,
		function(val)
			if ns.db then
				ns.db.readyCheckAlert = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_INSTANCE_ENTER_ALERT",
		function()
			return ns.db and ns.db.instanceEnterAlert
		end,
		function(val)
			if ns.db then
				ns.db.instanceEnterAlert = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_AUTO_OPEN_ON_ALERT",
		function()
			return ns.db and ns.db.autoOpenOnAlert
		end,
		function(val)
			if ns.db then
				ns.db.autoOpenOnAlert = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_AUTO_OPEN_AT_AH",
		function()
			return (not ns.db) or (ns.db.autoOpenAtAH ~= false)
		end,
		function(val)
			if ns.db then
				ns.db.autoOpenAtAH = val and true or false
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_CHECK_WEAPON_ENCHANT",
		function()
			return ns.db and ns.db.checkWeaponEnchant
		end,
		function(val)
			if ns.db then
				ns.db.checkWeaponEnchant = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_AH_BLOCK_OVERPRICED",
		function()
			return ns.db and ns.db.ahBlockOverpriced
		end,
		function(val)
			if ns.db then
				ns.db.ahBlockOverpriced = val
			end
		end
	)

	lastControl = CreateCheckbox(
		panel,
		lastControl,
		-2,
		"OPT_SHOW_MINIMAP",
		function()
			return not (ns.charDB and ns.charDB.minimap and ns.charDB.minimap.hide)
		end,
		function(val)
			if ns.charDB then
				ns.charDB.minimap = ns.charDB.minimap or {}
				ns.charDB.minimap.hide = not val
			end
			if ns.MinimapButton and ns.MinimapButton.UpdateVisibility then
				ns.MinimapButton.UpdateVisibility()
			end
		end
	)

	local limitsHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	limitsHeader:SetPoint("TOPLEFT", lastControl, "BOTTOMLEFT", 0, -14)
	limitsHeader:SetText(ns.L.OPT_HEADER_LIMITS)

	lastControl = CreateStepper(
		panel,
		limitsHeader,
		-8,
		"OPT_MIN_DURABILITY",
		10,
		100,
		5,
		"minDurability",
		80,
		"%"
	)

	lastControl = CreateStepper(
		panel,
		lastControl,
		-4,
		"OPT_MIN_FREE_SLOTS",
		1,
		30,
		1,
		"minFreeSlots",
		6,
		""
	)

	lastControl = CreateStepper(
		panel,
		lastControl,
		-4,
		"OPT_AH_MAX_OVERPRICE",
		5,
		200,
		5,
		"ahMaxOverpricePct",
		25,
		"%"
	)

	local helpHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	helpHeader:SetPoint("TOPLEFT", lastControl, "BOTTOMLEFT", 0, -16)
	helpHeader:SetText(ns.L.OPT_HEADER_HELP)

	local tutorialBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	tutorialBtn:SetSize(240, 24)
	tutorialBtn:SetPoint("TOPLEFT", helpHeader, "BOTTOMLEFT", 0, -8)
	tutorialBtn:SetText(ns.L.OPT_BTN_OPEN_TUTORIAL)
	tutorialBtn:SetScript("OnClick", function()
		if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
			ns:Print(ns.L.COMBAT_TUTORIAL)
			return
		end
		if HideUIPanel and SettingsPanel and SettingsPanel:IsShown() then
			HideUIPanel(SettingsPanel)
		end
		if ns.Tutorial and ns.Tutorial.Start then
			ns.Tutorial.Start(1)
		else
			ns:Print(ns.L.SLASH_TUTORIAL_UNAVAILABLE)
		end
	end)

	table.insert(refreshCallbacks, function()
		title:SetText(ns.L.ADDON_NAME)
		subtitle:SetText(ns.Locale.Format("OPT_SUBTITLE", tostring(ns.VERSION or "0.5.2")))
		generalHeader:SetText(ns.L.OPT_HEADER_GENERAL)
		limitsHeader:SetText(ns.L.OPT_HEADER_LIMITS)
		helpHeader:SetText(ns.L.OPT_HEADER_HELP)
		tutorialBtn:SetText(ns.L.OPT_BTN_OPEN_TUTORIAL)
	end)

	panel:SetScript("OnShow", RefreshWidgets)

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "BagCheck")
		if ok and category then
			local okReg = pcall(Settings.RegisterAddOnCategory, category)
			if okReg then
				categoryID = (category.GetID and category:GetID()) or category.ID
			end
		end
	elseif InterfaceOptions_AddCategory then
		pcall(InterfaceOptions_AddCategory, panel)
	end
end

--- Abre el panel de configuración nativo de BagCheck.
function Options.Open()
	if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
		ns:Print(ns.L.COMBAT_OPTIONS)
		return false
	end
	if not panel then
		BuildPanel()
	end
	RefreshWidgets()

	if Settings and Settings.OpenToCategory and categoryID then
		local ok = pcall(Settings.OpenToCategory, categoryID)
		if ok then
			return true
		end
	end
	if InterfaceOptionsFrame_OpenToCategory and panel then
		if InterfaceOptionsFrame and InterfaceOptionsFrame.IsShown and not InterfaceOptionsFrame:IsShown() then
			pcall(InterfaceOptionsFrame_OpenToCategory, panel)
		end
		pcall(InterfaceOptionsFrame_OpenToCategory, panel)
		return true
	end
	return false
end

ns:RegisterCallback("BAGCHECK_READY", function()
	BuildPanel()
end)

ns:RegisterCallback("BAGCHECK_LOCALE_CHANGED", function()
	RefreshWidgets()
end)
