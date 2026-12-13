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

local function CreateCheckbox(parent, anchor, offsetY, labelText, getter, setter)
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
	label:SetText(labelText)
	label:SetJustifyH("LEFT")

	cb:SetScript("OnClick", function(self)
		local checked = self:GetChecked() and true or false
		setter(checked)
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
	end)

	table.insert(refreshCallbacks, function()
		cb:SetChecked(getter() and true or false)
	end)

	return cb
end

local function CreateStepper(parent, anchor, offsetY, labelText, minVal, maxVal, step, key, defaultVal, suffix)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(440, 24)
	row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", row, "LEFT", 4, 0)
	label:SetWidth(270)
	label:SetJustifyH("LEFT")
	label:SetText(labelText)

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
		ns:TriggerCallback("PREPCHECK_STATE_UPDATED")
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
	panel.name = "PrepCheck"

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
	title:SetText("PrepCheck")

	local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	subtitle:SetText("PrepCheck v" .. tostring(ns.VERSION or "0.3.0") .. " — Automatización, alertas y subasta")

	local generalHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	generalHeader:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -14)
	generalHeader:SetText("General y automatización")

	local lastControl = CreateCheckbox(
		panel,
		generalHeader,
		-8,
		"Auto-reparar equipo al abrir vendedor",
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
		"Auto-vender basura gris al abrir vendedor",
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
		"Alertar en Ready Check si falta preparación",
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
		"Alertar al entrar a mazmorra o raid",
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
		"Abrir ventana automáticamente en alertas",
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
		"Verificar buff temporal de arma",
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
		"Bloquear compras con sobreprecio en AH (Shift+clic fuerza)",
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
		"Mostrar botón en el minimapa",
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
	limitsHeader:SetText("Umbrales y límites")

	lastControl = CreateStepper(
		panel,
		limitsHeader,
		-8,
		"Durabilidad mínima (%)",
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
		"Espacios libres mínimos en bolsas",
		1,
		30,
		1,
		"minFreeSlots",
		6,
		""
	)

	CreateStepper(
		panel,
		lastControl,
		-4,
		"Tope sobreprecio AH (%)",
		5,
		200,
		5,
		"ahMaxOverpricePct",
		25,
		"%"
	)

	panel:SetScript("OnShow", RefreshWidgets)

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "PrepCheck")
		if ok and category then
			pcall(Settings.RegisterAddOnCategory, category)
			categoryID = (category.GetID and category:GetID()) or category.ID
		end
	elseif InterfaceOptions_AddCategory then
		pcall(InterfaceOptions_AddCategory, panel)
	end
end

--- Abre el panel de configuración nativo de PrepCheck.
function Options.Open()
	if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
		ns:Print("No puedes abrir las opciones durante el combate.")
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

ns:RegisterCallback("PREPCHECK_READY", function()
	BuildPanel()
end)
