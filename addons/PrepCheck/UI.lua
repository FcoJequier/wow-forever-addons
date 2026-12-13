local addonName, ns = ...

local UI = {}
ns.UI = UI

local FRAME_WIDTH = 420
local FRAME_HEIGHT = 475
local ROW_HEIGHT = 36
local ROW_SPACING = 3
local MAX_SUGGESTIONS = 7
local SUGGESTION_HEIGHT = 24

local mainFrame = nil
local templatePopover = nil
local templateBtnPool = {}
local presetPopover = nil
local presetBtnPool = {}
local autocompleteFrame = nil
local suggestionPool = {}
local rowPool = {}
local activeSummary = nil
local refreshQueued = false
local suppressAutocomplete = false

StaticPopupDialogs["PREPCHECK_NEW_PROFILE"] = {
	text = "Nombre del nuevo perfil de PrepCheck:",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 32,
	OnAccept = function(self)
		local editBox = self.editBox or self.EditBox
		local text = editBox and editBox:GetText() or ""
		if ns.Profiles then
			local ok, err = ns.Profiles.CreateProfile(text)
			if not ok and err then
				ns:Print(err)
			end
		end
	end,
	EditBoxOnEnterPressed = function(self)
		local parent = self:GetParent()
		local text = self:GetText() or ""
		if ns.Profiles then
			local ok, err = ns.Profiles.CreateProfile(text)
			if not ok and err then
				ns:Print(err)
			end
		end
		parent:Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

local function SetSolidColor(tex, r, g, b, a)
	if tex.SetColorTexture then
		tex:SetColorTexture(r, g, b, a or 1)
	else
		tex:SetTexture(r, g, b, a or 1)
	end
end

local function GetQualityColor(quality)
	local q = quality or 1
	if ns.Compat and ns.Compat.GetQualityColor then
		local r, g, b = ns.Compat.GetQualityColor(q)
		if r and g and b then
			return r, g, b
		end
	end
	if GetItemQualityColor then
		local r, g, b = GetItemQualityColor(q)
		if r and g and b then
			return r, g, b
		end
	end
	return 1, 1, 1
end

local function SaveWindowPosition()
	if not (mainFrame and ns.charDB and ns.charDB.window) then
		return
	end
	local point, _, _, x, y = mainFrame:GetPoint(1)
	ns.charDB.window.point = point or "CENTER"
	ns.charDB.window.x = math.floor((x or 0) + 0.5)
	ns.charDB.window.y = math.floor((y or 0) + 0.5)
end

local function RestoreWindowPosition()
	if not mainFrame then
		return
	end
	local win = ns.charDB and ns.charDB.window
	mainFrame:ClearAllPoints()
	if win and win.point then
		mainFrame:SetPoint(win.point, UIParent, win.point, win.x or 0, win.y or 0)
	else
		mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
end

local function HideAutocomplete()
	if autocompleteFrame then
		autocompleteFrame:Hide()
	end
end

local function AttachTooltip(widget, text, anchor)
	widget:SetScript("OnEnter", function(self)
		if GameTooltip then
			GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
			GameTooltip:AddLine(text, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	widget:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
end

local function CreateStatusBadge(parent, width, height)
	local badge = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	badge:SetSize(width, height)
	badge:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 8,
		edgeSize = 8,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	badge:SetBackdropColor(0.06, 0.07, 0.09, 0.85)
	badge:SetBackdropBorderColor(0.32, 0.34, 0.40, 0.85)

	local text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("CENTER", badge, "CENTER", 0, 0)
	text:SetJustifyH("CENTER")
	text:SetWordWrap(false)
	badge.text = text

	return badge
end

local function CreateRow(parent, index)
	local rowWidth = parent:GetWidth()
	if not rowWidth or rowWidth < 100 then
		rowWidth = FRAME_WIDTH - 48
	end

	local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	row:SetSize(rowWidth, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * (ROW_HEIGHT + ROW_SPACING)))
	row:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 8,
		edgeSize = 8,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	row:SetBackdropColor(0.07, 0.08, 0.11, 0.86)
	row:SetBackdropBorderColor(0.28, 0.30, 0.36, 0.8)

	-- Icono 26x26 con borde de 1px según calidad del ítem
	local iconBtn = CreateFrame("Button", nil, row)
	iconBtn:SetSize(26, 26)
	iconBtn:SetPoint("LEFT", row, "LEFT", 5, 0)

	local iconBorder = iconBtn:CreateTexture(nil, "BACKGROUND")
	iconBorder:SetAllPoints()
	SetSolidColor(iconBorder, 0.5, 0.5, 0.5, 1)
	iconBtn.border = iconBorder

	local iconTex = iconBtn:CreateTexture(nil, "ARTWORK")
	iconTex:SetPoint("TOPLEFT", iconBtn, "TOPLEFT", 1, -1)
	iconTex:SetPoint("BOTTOMRIGHT", iconBtn, "BOTTOMRIGHT", -1, 1)
	iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	iconBtn.texture = iconTex
	row.iconBtn = iconBtn

	iconBtn:SetScript("OnEnter", function(self)
		if row.itemID and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if GameTooltip.SetItemByID then
				GameTooltip:SetItemByID(row.itemID)
			elseif row.link then
				GameTooltip:SetHyperlink(row.link)
			end
			if ns.Auction and ns.Auction.isOpen then
				local res = ns.Auction.GetResult(row.itemID)
				if res then
					GameTooltip:AddLine(" ")
					if res.bestUnitPrice then
						GameTooltip:AddDoubleLine("Mejor precio AH:", ns.Compat.FormatMoney(res.bestUnitPrice) .. " /u", 0.7, 0.9, 1, 1, 1, 1)
						GameTooltip:AddDoubleLine("Total estimado:", ns.Compat.FormatMoney(res.estimatedTotal), 0.7, 0.9, 1, 1, 0.85, 0.2)
						if res.pctVsHistory then
							local sign = res.pctVsHistory > 0 and "+" or ""
							GameTooltip:AddDoubleLine("Vs. historial:", sign .. tostring(res.pctVsHistory) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
						end
						if res.overpriced then
							GameTooltip:AddLine("Aviso: supera el tope de sobreprecio.", 1, 0.35, 0.35)
							GameTooltip:AddLine("Shift+clic en $ para ignorar el tope.", 0.9, 0.8, 0.4)
						end
						if res.overVendor and res.vendorUnitPrice then
							GameTooltip:AddDoubleLine("Precio vendedor:", ns.Compat.FormatMoney(res.vendorUnitPrice) .. " /u (Más barato!)", 1, 0.5, 0.2, 1, 0.5, 0.2)
						end
					else
						GameTooltip:AddLine("Sin ofertas en AH", 0.7, 0.7, 0.7)
					end
				end
			end
			GameTooltip:Show()
		end
	end)
	iconBtn:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)

	-- Controles modo normal
	local removeBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	removeBtn:SetSize(20, 20)
	removeBtn:SetPoint("RIGHT", row, "RIGHT", -5, 0)
	removeBtn:SetText("x")
	removeBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes editar la lista en combate.")
			return
		end
		if row.itemID and ns.Profiles then
			ns.Profiles.RemoveItem(row.itemID)
		end
	end)
	row.removeBtn = removeBtn

	local plusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	plusBtn:SetSize(20, 20)
	plusBtn:SetPoint("RIGHT", removeBtn, "LEFT", -2, 0)
	plusBtn:SetText("+")
	plusBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes editar la lista en combate.")
			return
		end
		if row.itemID and ns.Profiles then
			local step = (IsShiftKeyDown and IsShiftKeyDown()) and 5 or 1
			ns.Profiles.AdjustItem(row.itemID, step)
		end
	end)
	row.plusBtn = plusBtn

	local minusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	minusBtn:SetSize(20, 20)
	minusBtn:SetPoint("RIGHT", plusBtn, "LEFT", -2, 0)
	minusBtn:SetText("-")
	minusBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes editar la lista en combate.")
			return
		end
		if row.itemID and ns.Profiles then
			local step = (IsShiftKeyDown and IsShiftKeyDown()) and -5 or -1
			ns.Profiles.AdjustItem(row.itemID, step)
		end
	end)
	row.minusBtn = minusBtn

	-- Controles modo AH
	local ahBuyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	ahBuyBtn:SetSize(24, 20)
	ahBuyBtn:SetPoint("RIGHT", row, "RIGHT", -5, 0)
	ahBuyBtn:SetText("$")
	ahBuyBtn:Hide()
	ahBuyBtn:SetScript("OnClick", function()
		if ns.Auction and row.itemID then
			ns.Auction.RequestBuy(row.itemID)
		end
	end)
	ahBuyBtn:SetScript("OnEnter", function(self)
		if not (GameTooltip and ns.Auction and row.itemID) then
			return
		end
		local res = ns.Auction.GetResult(row.itemID)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not res then
			GameTooltip:AddLine("Escanea la AH primero para ver ofertas.")
		elseif not res.bestUnitPrice then
			GameTooltip:AddLine("Sin stock disponible en la AH.")
		else
			GameTooltip:AddLine("Comprar en AH: " .. tostring(res.name))
			GameTooltip:AddDoubleLine("Mejor unidad:", ns.Compat.FormatMoney(res.bestUnitPrice), 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddDoubleLine("Total estimado:", ns.Compat.FormatMoney(res.estimatedTotal), 0.8, 0.8, 0.8, 1, 0.85, 0.2)
			if res.pctVsHistory then
				local sign = res.pctVsHistory > 0 and "+" or ""
				GameTooltip:AddDoubleLine("Vs. historial:", sign .. tostring(res.pctVsHistory) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
			else
				GameTooltip:AddLine("Primera lectura de precio guardada.", 0.6, 0.8, 1)
			end
			if res.overpriced then
				GameTooltip:AddLine("¡Sobreprecio! Supera el tope configurado.", 1, 0.3, 0.3)
				GameTooltip:AddLine("Shift+clic para ignorar el tope de sobreprecio.", 1, 0.82, 0.3)
			end
			if res.overVendor and res.vendorUnitPrice then
				GameTooltip:AddLine("Aviso: el vendedor NPC es más barato (" .. ns.Compat.FormatMoney(res.vendorUnitPrice) .. " /u).", 1, 0.5, 0.2)
			end
			GameTooltip:AddLine(" ")
			for idx = 1, math.min(3, #res.offers) do
				local off = res.offers[idx]
				GameTooltip:AddLine(string.format("Oferta %d: %dx @ %s/u", idx, off.quantity, ns.Compat.FormatMoney(off.unitPrice)), 0.85, 0.85, 0.85)
			end
		end
		GameTooltip:Show()
	end)
	ahBuyBtn:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	row.ahBuyBtn = ahBuyBtn

	local ahPriceText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ahPriceText:SetPoint("RIGHT", ahBuyBtn, "LEFT", -4, 0)
	ahPriceText:SetJustifyH("RIGHT")
	ahPriceText:Hide()
	row.ahPriceText = ahPriceText

	local countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	countText:SetPoint("RIGHT", minusBtn, "LEFT", -6, 0)
	countText:SetJustifyH("RIGHT")
	row.countText = countText

	-- Nombre arriba-izquierda + StatusBar debajo
	local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	nameText:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 7, -1)
	nameText:SetPoint("RIGHT", countText, "LEFT", -6, 0)
	nameText:SetJustifyH("LEFT")
	nameText:SetWordWrap(false)
	row.nameText = nameText

	local progressBar = CreateFrame("StatusBar", nil, row)
	progressBar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
	progressBar:SetHeight(6)
	progressBar:SetPoint("BOTTOMLEFT", iconBtn, "BOTTOMRIGHT", 7, 2)
	progressBar:SetPoint("RIGHT", countText, "LEFT", -8, 0)
	progressBar:SetMinMaxValues(0, 1)
	progressBar:SetValue(0)

	local barBg = progressBar:CreateTexture(nil, "BACKGROUND")
	barBg:SetAllPoints()
	SetSolidColor(barBg, 0.05, 0.05, 0.06, 0.9)
	row.progressBar = progressBar

	return row
end

local function GetInputQty()
	local qty = tonumber(mainFrame and mainFrame.qtyInput and mainFrame.qtyInput:GetText()) or 10
	qty = math.floor(qty)
	if qty < 1 then
		qty = 1
	end
	return qty
end

local function ClearItemInput()
	if not (mainFrame and mainFrame.itemInput) then
		return
	end
	suppressAutocomplete = true
	mainFrame.itemInput:SetText("")
	suppressAutocomplete = false
	if mainFrame.itemPlaceholder then
		mainFrame.itemPlaceholder:Show()
	end
	mainFrame.itemInput:ClearFocus()
	HideAutocomplete()
end

local function HandleCursorDropIntoInput()
	if not mainFrame or not mainFrame.itemInput then
		return false
	end
	local cursorItemID = ns.Compat.GetCursorItemID()
	if cursorItemID then
		suppressAutocomplete = true
		mainFrame.itemInput:SetText(tostring(cursorItemID))
		suppressAutocomplete = false
		if ClearCursor then
			ClearCursor()
		end
		local qty = GetInputQty()
		if ns.Profiles and not ns.Compat.InCombat() then
			ns.Profiles.SetItem(cursorItemID, qty)
			ClearItemInput()
		end
		return true
	end
	return false
end

local function SubmitAddItem()
	if not mainFrame then
		return
	end
	if ns.Compat.InCombat() then
		ns:Print("No puedes editar la lista en combate.")
		return
	end
	local rawItem = mainFrame.itemInput and mainFrame.itemInput:GetText() or ""
	local itemID = ns.Compat.GetItemIDFromInput(rawItem)
	if not itemID then
		ns:Print("Arrastra un ítem o ingresa un itemID / link válido.")
		return
	end
	local qty = math.max(1, math.floor(tonumber(mainFrame.qtyInput and mainFrame.qtyInput:GetText()) or 1))
	local ok, err = ns.Profiles.SetItem(itemID, qty)
	if ok then
		ClearItemInput()
		if mainFrame.qtyInput then
			mainFrame.qtyInput:ClearFocus()
		end
	elseif err then
		ns:Print(err)
	end
end

local function EnsureAutocompleteFrame()
	if autocompleteFrame or not (mainFrame and mainFrame.itemInput) then
		return autocompleteFrame
	end

	local af = CreateFrame("Frame", "PrepCheckAutocompleteFrame", mainFrame, "BackdropTemplate")
	af:SetFrameStrata("DIALOG")
	af:SetPoint("TOPLEFT", mainFrame.itemInput, "BOTTOMLEFT", -4, -2)
	af:SetWidth(math.max(268, (mainFrame.itemInput:GetWidth() or 210) + 44))
	af:SetHeight(SUGGESTION_HEIGHT + 10)
	af:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	af:SetBackdropColor(0.06, 0.07, 0.10, 0.97)
	af:SetBackdropBorderColor(0.45, 0.48, 0.55, 0.95)
	af:EnableMouse(true)
	af:Hide()

	for i = 1, MAX_SUGGESTIONS do
		local btn = CreateFrame("Button", nil, af)
		btn:SetHeight(SUGGESTION_HEIGHT)
		btn:SetPoint("TOPLEFT", af, "TOPLEFT", 5, -5 - ((i - 1) * SUGGESTION_HEIGHT))
		btn:SetPoint("TOPRIGHT", af, "TOPRIGHT", -5, -5 - ((i - 1) * SUGGESTION_HEIGHT))

		local hl = btn:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		SetSolidColor(hl, 0.25, 0.45, 0.75, 0.35)

		local icon = btn:CreateTexture(nil, "ARTWORK")
		icon:SetSize(18, 18)
		icon:SetPoint("LEFT", btn, "LEFT", 3, 0)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		btn.icon = icon

		local catText = btn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		catText:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
		catText:SetJustifyH("RIGHT")
		catText:SetWordWrap(false)
		btn.catText = catText

		local nameText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		nameText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
		nameText:SetPoint("RIGHT", catText, "LEFT", -6, 0)
		nameText:SetJustifyH("LEFT")
		nameText:SetWordWrap(false)
		btn.nameText = nameText

		btn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print("No puedes editar la lista en combate.")
				HideAutocomplete()
				return
			end
			if self.itemID and ns.Profiles then
				local qty = GetInputQty()
				local ok, err = ns.Profiles.SetItem(self.itemID, qty)
				if ok then
					ClearItemInput()
				elseif err then
					ns:Print(err)
				end
			end
		end)

		btn:Hide()
		suggestionPool[i] = btn
	end

	autocompleteFrame = af
	return af
end

local function UpdateAutocomplete(queryText)
	if ns.Compat.InCombat() then
		HideAutocomplete()
		return
	end
	if not (ns.ItemCatalog and ns.ItemCatalog.Search) then
		HideAutocomplete()
		return
	end

	local trimmed = (queryText or ""):match("^%s*(.-)%s*$") or ""
	if #trimmed < 2 then
		HideAutocomplete()
		return
	end

	local matches = ns.ItemCatalog.Search(trimmed, MAX_SUGGESTIONS)
	if not matches or #matches == 0 then
		HideAutocomplete()
		return
	end

	local af = EnsureAutocompleteFrame()
	if not af then
		return
	end

	af:SetWidth(math.max(268, (mainFrame.itemInput:GetWidth() or 210) + 44))

	local count = math.min(#matches, MAX_SUGGESTIONS)
	for i = 1, count do
		local entry = matches[i]
		local btn = suggestionPool[i]
		local itemID = entry.itemID or entry.id
		local displayName, displayIcon = ns.Compat.GetItemDisplayInfo(itemID)
		btn.itemID = itemID
		btn.icon:SetTexture(entry.icon or displayIcon or 134400)
		btn.nameText:SetText(entry.name or displayName or ("Item #" .. tostring(itemID)))
		btn.catText:SetText(entry.category and ("|cff888888" .. tostring(entry.category) .. "|r") or "")
		btn:Show()
	end

	for i = count + 1, MAX_SUGGESTIONS do
		suggestionPool[i].itemID = nil
		suggestionPool[i]:Hide()
	end

	af:SetHeight((count * SUGGESTION_HEIGHT) + 10)
	af:Show()
end

local function RefreshTemplatePopover()
	if not (templatePopover and ns.Profiles) then
		return
	end
	local list = ns.Profiles.ListTemplates()
	if #list == 0 then
		templatePopover.emptyText:Show()
	else
		templatePopover.emptyText:Hide()
	end

	for i = 1, #list do
		local tplName = list[i]
		local btn = templateBtnPool[i]
		if not btn then
			btn = CreateFrame("Button", nil, templatePopover, "UIPanelButtonTemplate")
			btn:SetSize(196, 22)
			btn:SetPoint("TOPLEFT", templatePopover, "TOPLEFT", 12, -38 - ((i - 1) * 24))
			templateBtnPool[i] = btn
		end
		btn.tplName = tplName
		btn:SetText("Cargar: " .. tplName)
		btn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print("No puedes cargar plantillas en combate.")
				return
			end
			local ok, err = ns.Profiles.ImportTemplate(self.tplName, self.tplName)
			if ok then
				ns:Print("Plantilla cargada: " .. tostring(self.tplName))
				templatePopover:Hide()
			elseif err then
				ns:Print(err)
			end
		end)
		btn:Show()
	end

	for i = #list + 1, #templateBtnPool do
		templateBtnPool[i]:Hide()
	end

	local height = math.max(96, 48 + (#list * 24))
	templatePopover:SetHeight(height)
end

local function ToggleTemplatePopover()
	if not mainFrame then
		return
	end
	if not templatePopover then
		local p = CreateFrame("Frame", "PrepCheckTemplatePopover", mainFrame, "BackdropTemplate")
		p:SetSize(220, 110)
		p:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 4, 0)
		p:SetFrameStrata("DIALOG")
		p:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			tileSize = 32,
			edgeSize = 18,
			insets = { left = 5, right = 5, top = 5, bottom = 5 },
		})
		p:SetBackdropColor(0.06, 0.07, 0.1, 0.96)
		p:Hide()

		local saveBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
		saveBtn:SetSize(196, 22)
		saveBtn:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -10)
		saveBtn:SetText("Guardar perfil como plantilla")
		saveBtn:SetScript("OnClick", function()
			if not ns.Profiles then
				return
			end
			local name = ns.Profiles.GetActiveProfileName()
			local ok, err = ns.Profiles.SaveActiveToTemplate(name)
			if ok then
				ns:Print("Plantilla guardada: " .. tostring(name))
				RefreshTemplatePopover()
			elseif err then
				ns:Print(err)
			end
		end)

		local empty = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		empty:SetPoint("TOP", saveBtn, "BOTTOM", 0, -14)
		empty:SetText("Sin plantillas guardadas.")
		p.emptyText = empty

		templatePopover = p
	end

	if templatePopover:IsShown() then
		templatePopover:Hide()
	else
		if presetPopover and presetPopover:IsShown() then
			presetPopover:Hide()
		end
		RefreshTemplatePopover()
		templatePopover:Show()
	end
end

local function RefreshPresetPopover()
	if not (presetPopover and ns.ItemCatalog and ns.ItemCatalog.GetClassRoles) then
		return
	end
	local className, classFile = "Clase", "WARRIOR"
	if UnitClass then
		local ok, cn, cf = pcall(UnitClass, "player")
		if ok then
			className = cn or className
			classFile = cf or classFile
		end
	end
	local playerLevel = 60
	if UnitLevel then
		local okLvl, lvl = pcall(UnitLevel, "player")
		if okLvl and type(lvl) == "number" and lvl > 0 then
			playerLevel = lvl
		end
	end

	presetPopover.headerText:SetText(string.format("Preset %s (Niv. %d)", tostring(className), playerLevel))
	local roles = ns.ItemCatalog.GetClassRoles(classFile)

	for i = 1, #roles do
		local role = roles[i]
		local btn = presetBtnPool[i]
		if not btn then
			btn = CreateFrame("Button", nil, presetPopover, "UIPanelButtonTemplate")
			btn:SetSize(204, 24)
			btn:SetPoint("TOPLEFT", presetPopover, "TOPLEFT", 12, -56 - ((i - 1) * 26))
			presetBtnPool[i] = btn
		end
		btn.roleKey = role.key
		btn.roleLabel = role.label
		btn:SetText(role.label)
		btn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print("No puedes aplicar presets en combate.")
				return
			end
			local replaceExisting = presetPopover.replaceCheck and presetPopover.replaceCheck:GetChecked() and true or false
			if ns.Profiles and ns.Profiles.ApplyClassPreset then
				local added, _, lvl = ns.Profiles.ApplyClassPreset(self.roleKey, replaceExisting)
				ns:Print(string.format("Preset %s (Niv. %d) aplicado: %d ítem(s).", tostring(self.roleLabel), tonumber(lvl) or playerLevel, tonumber(added) or 0))
			end
			presetPopover:Hide()
		end)
		btn:Show()
	end

	for i = #roles + 1, #presetBtnPool do
		presetBtnPool[i]:Hide()
	end

	presetPopover:SetHeight(math.max(100, 68 + (#roles * 26)))
end

local function TogglePresetPopover()
	if not mainFrame then
		return
	end
	if not presetPopover then
		local p = CreateFrame("Frame", "PrepCheckPresetPopover", mainFrame, "BackdropTemplate")
		p:SetSize(228, 130)
		p:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 4, 0)
		p:SetFrameStrata("DIALOG")
		p:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			tileSize = 32,
			edgeSize = 18,
			insets = { left = 5, right = 5, top = 5, bottom = 5 },
		})
		p:SetBackdropColor(0.06, 0.07, 0.1, 0.96)
		p:Hide()

		local headerText = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		headerText:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -12)
		headerText:SetPoint("RIGHT", p, "RIGHT", -12, 0)
		headerText:SetJustifyH("LEFT")
		p.headerText = headerText

		local replaceCheck = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
		replaceCheck:SetSize(20, 20)
		replaceCheck:SetPoint("TOPLEFT", headerText, "BOTTOMLEFT", -2, -6)
		replaceCheck:SetChecked(true)
		p.replaceCheck = replaceCheck

		local replaceLabel = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		replaceLabel:SetPoint("LEFT", replaceCheck, "RIGHT", 4, 0)
		replaceLabel:SetText("Reemplazar lista actual")

		presetPopover = p
	end

	if presetPopover:IsShown() then
		presetPopover:Hide()
	else
		if templatePopover and templatePopover:IsShown() then
			templatePopover:Hide()
		end
		RefreshPresetPopover()
		presetPopover:Show()
	end
end

local function AttachDropHandlers(frame)
	frame:SetScript("OnReceiveDrag", function()
		HandleCursorDropIntoInput()
	end)
	frame:HookScript("OnMouseUp", function(_, btn)
		if btn == "LeftButton" and ns.Compat.GetCursorItemID() then
			HandleCursorDropIntoInput()
		end
	end)
end

local function BuildMainFrame()
	if mainFrame then
		return
	end

	local f
	local usingBasicTemplate = false
	local ok, created = pcall(CreateFrame, "Frame", "PrepCheckFrame", UIParent, "BasicFrameTemplateWithInset")
	if ok and created then
		f = created
		usingBasicTemplate = true
	else
		f = CreateFrame("Frame", "PrepCheckFrame", UIParent, "BackdropTemplate")
		f:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			tileSize = 32,
			edgeSize = 24,
			insets = { left = 6, right = 6, top = 6, bottom = 6 },
		})
		f:SetBackdropColor(0.05, 0.06, 0.08, 0.94)
	end

	f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
	f:SetFrameStrata("MEDIUM")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		self:StartMoving()
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SaveWindowPosition()
	end)
	AttachDropHandlers(f)
	f:Hide()

	table.insert(UISpecialFrames, "PrepCheckFrame")

	f:SetScript("OnShow", function()
		if ns.charDB and ns.charDB.window then
			ns.charDB.window.shown = true
		end
		UI.Refresh()
	end)
	f:SetScript("OnHide", function()
		HideAutocomplete()
		if templatePopover then
			templatePopover:Hide()
		end
		if ns.charDB and ns.charDB.window then
			ns.charDB.window.shown = false
		end
	end)

	-- Título y botón de cierre según el template disponible
	if usingBasicTemplate then
		local titleText = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
		if titleText then
			titleText:SetText("PrepCheck |cff88ccffv" .. ns.VERSION .. "|r")
		end
	else
		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", f, "TOP", 0, -10)
		title:SetText("PrepCheck |cff88ccffv" .. ns.VERSION .. "|r")
	end

	if not f.CloseButton then
		local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
	end

	local contentLeft = usingBasicTemplate and 12 or 14
	local contentRight = usingBasicTemplate and -12 or -14
	local contentTop = usingBasicTemplate and -30 or -32
	local contentBottom = usingBasicTemplate and 12 or 14
	local contentWidth = FRAME_WIDTH - contentLeft + contentRight

	-- 1. Header Status Strip (3 badges compactos)
	local statusStrip = CreateFrame("Frame", nil, f)
	statusStrip:SetSize(contentWidth, 24)
	statusStrip:SetPoint("TOPLEFT", f, "TOPLEFT", contentLeft, contentTop)
	f.statusStrip = statusStrip

	local durBadge = CreateStatusBadge(statusStrip, 128, 22)
	durBadge:SetPoint("LEFT", statusStrip, "LEFT", 0, 0)
	f.durBadge = durBadge

	local bagBadge = CreateStatusBadge(statusStrip, 118, 22)
	bagBadge:SetPoint("LEFT", durBadge, "RIGHT", 6, 0)
	f.bagBadge = bagBadge

	local weaponBadge = CreateStatusBadge(statusStrip, 138, 22)
	weaponBadge:SetPoint("LEFT", bagBadge, "RIGHT", 6, 0)
	weaponBadge:Hide()
	f.weaponBadge = weaponBadge

	-- 2. Barra de perfil y acciones rápidas
	local profileBar = CreateFrame("Frame", nil, f)
	profileBar:SetSize(contentWidth, 24)
	profileBar:SetPoint("TOPLEFT", statusStrip, "BOTTOMLEFT", 0, -8)

	local prevBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	prevBtn:SetSize(22, 22)
	prevBtn:SetPoint("LEFT", profileBar, "LEFT", 0, 0)
	prevBtn:SetText("<")
	prevBtn:SetScript("OnClick", function()
		if ns.Profiles then
			ns.Profiles.CycleProfile(-1)
		end
	end)
	AttachTooltip(prevBtn, "Perfil anterior", "ANCHOR_TOP")

	local optBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	optBtn:SetSize(22, 22)
	optBtn:SetPoint("RIGHT", profileBar, "RIGHT", 0, 0)
	optBtn:SetText("O")
	optBtn:SetScript("OnClick", function()
		if ns.Options and ns.Options.Open then
			ns.Options.Open()
		end
	end)
	AttachTooltip(optBtn, "Opciones de PrepCheck", "ANCHOR_TOP")
	f.optBtn = optBtn

	local tplBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	tplBtn:SetSize(22, 22)
	tplBtn:SetPoint("RIGHT", optBtn, "LEFT", -2, 0)
	tplBtn:SetText("T")
	tplBtn:SetScript("OnClick", ToggleTemplatePopover)
	AttachTooltip(tplBtn, "Plantillas compartidas (entre alters)", "ANCHOR_TOP")
	f.tplBtn = tplBtn

	local presetBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	presetBtn:SetSize(22, 22)
	presetBtn:SetPoint("RIGHT", tplBtn, "LEFT", -2, 0)
	presetBtn:SetText("P")
	presetBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes aplicar presets en combate.")
			return
		end
		TogglePresetPopover()
	end)
	AttachTooltip(presetBtn, "Aplicar preset por rol y nivel", "ANCHOR_TOP")
	f.presetBtn = presetBtn

	local delProfileBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	delProfileBtn:SetSize(22, 22)
	delProfileBtn:SetPoint("RIGHT", presetBtn, "LEFT", -2, 0)
	delProfileBtn:SetText("-")
	delProfileBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes eliminar perfiles en combate.")
			return
		end
		if ns.Profiles then
			local okDel, err = ns.Profiles.DeleteProfile(ns.Profiles.GetActiveProfileName())
			if not okDel and err then
				ns:Print(err)
			end
		end
	end)
	AttachTooltip(delProfileBtn, "Eliminar perfil activo", "ANCHOR_TOP")
	f.delProfileBtn = delProfileBtn

	local newProfileBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	newProfileBtn:SetSize(22, 22)
	newProfileBtn:SetPoint("RIGHT", delProfileBtn, "LEFT", -2, 0)
	newProfileBtn:SetText("+")
	newProfileBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print("No puedes crear perfiles en combate.")
			return
		end
		if StaticPopup_Show then
			StaticPopup_Show("PREPCHECK_NEW_PROFILE")
		end
	end)
	AttachTooltip(newProfileBtn, "Crear nuevo perfil", "ANCHOR_TOP")
	f.newProfileBtn = newProfileBtn

	local nextBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	nextBtn:SetSize(22, 22)
	nextBtn:SetPoint("RIGHT", newProfileBtn, "LEFT", -6, 0)
	nextBtn:SetText(">")
	nextBtn:SetScript("OnClick", function()
		if ns.Profiles then
			ns.Profiles.CycleProfile(1)
		end
	end)
	AttachTooltip(nextBtn, "Siguiente perfil", "ANCHOR_TOP")

	local profileNameText = profileBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	profileNameText:SetPoint("LEFT", prevBtn, "RIGHT", 6, 0)
	profileNameText:SetPoint("RIGHT", nextBtn, "LEFT", -6, 0)
	profileNameText:SetJustifyH("CENTER")
	profileNameText:SetWordWrap(false)
	f.profileNameText = profileNameText

	-- 3. Barra de búsqueda + autocompletado en vivo
	local addBar = CreateFrame("Frame", nil, f)
	addBar:SetSize(contentWidth, 24)
	addBar:SetPoint("TOPLEFT", profileBar, "BOTTOMLEFT", 0, -8)

	local addBtn = CreateFrame("Button", nil, addBar, "UIPanelButtonTemplate")
	addBtn:SetSize(64, 22)
	addBtn:SetPoint("RIGHT", addBar, "RIGHT", 0, 0)
	addBtn:SetText("Agregar")
	addBtn:SetScript("OnClick", SubmitAddItem)
	f.addBtn = addBtn

	local qtyInput = CreateFrame("EditBox", nil, addBar, "InputBoxTemplate")
	qtyInput:SetSize(42, 20)
	qtyInput:SetPoint("RIGHT", addBtn, "LEFT", -6, 0)
	qtyInput:SetAutoFocus(false)
	qtyInput:SetNumeric(true)
	qtyInput:SetMaxLetters(4)
	qtyInput:SetText("10")
	qtyInput:SetScript("OnEnterPressed", SubmitAddItem)
	qtyInput:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	f.qtyInput = qtyInput

	local itemInput = CreateFrame("EditBox", nil, addBar, "InputBoxTemplate")
	itemInput:SetSize(210, 20)
	itemInput:SetPoint("LEFT", addBar, "LEFT", 4, 0)
	itemInput:SetPoint("RIGHT", qtyInput, "LEFT", -8, 0)
	itemInput:SetAutoFocus(false)
	itemInput:SetScript("OnEnterPressed", SubmitAddItem)
	itemInput:SetScript("OnEscapePressed", function(self)
		HideAutocomplete()
		self:ClearFocus()
	end)
	itemInput:SetScript("OnReceiveDrag", HandleCursorDropIntoInput)
	itemInput:SetScript("OnMouseUp", function(self, btn)
		if btn == "LeftButton" and HandleCursorDropIntoInput() then
			self:ClearFocus()
		end
	end)
	itemInput:SetScript("OnEditFocusLost", function()
		if C_Timer and C_Timer.After then
			C_Timer.After(0.15, function()
				if not (mainFrame and mainFrame.itemInput and mainFrame.itemInput:HasFocus()) then
					HideAutocomplete()
				end
			end)
		else
			HideAutocomplete()
		end
	end)
	f.itemInput = itemInput

	local itemPlaceholder = itemInput:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	itemPlaceholder:SetPoint("LEFT", itemInput, "LEFT", 4, 0)
	itemPlaceholder:SetText("Buscar ítem, ID o arrastrar...")
	f.itemPlaceholder = itemPlaceholder

	itemInput:SetScript("OnTextChanged", function(self, userInput)
		local text = self:GetText() or ""
		if text == "" then
			itemPlaceholder:Show()
		else
			itemPlaceholder:Hide()
		end
		if suppressAutocomplete or not userInput then
			return
		end
		UpdateAutocomplete(text)
	end)

	-- 4. Lista scrollable
	local scrollFrame = CreateFrame("ScrollFrame", "PrepCheckScrollFrame", f, "UIPanelScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", addBar, "BOTTOMLEFT", 0, -10)
	scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", contentRight - 22, contentBottom + 44)
	scrollFrame:EnableMouse(true)
	AttachDropHandlers(scrollFrame)

	local scrollChildWidth = contentWidth - 24
	local scrollChild = CreateFrame("Frame", nil, scrollFrame)
	scrollChild:SetSize(scrollChildWidth, 1)
	scrollChild:EnableMouse(true)
	AttachDropHandlers(scrollChild)
	scrollFrame:SetScrollChild(scrollChild)
	f.scrollChild = scrollChild

	local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	emptyText:SetPoint("CENTER", scrollFrame, "CENTER", 0, 0)
	emptyText:SetWidth(contentWidth - 48)
	emptyText:SetJustifyH("CENTER")
	emptyText:SetText("Lista vacía.\nBusca un ítem arriba, usa 'P' para un preset de clase\no arrastra un ítem desde tus bolsas.")
	f.emptyText = emptyText

	-- 5. Footer contextual
	local footer = CreateFrame("Frame", nil, f)
	footer:SetSize(contentWidth, 38)
	footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", contentLeft, contentBottom)

	local statusText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", footer, "LEFT", 0, 0)
	statusText:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
	statusText:SetJustifyH("CENTER")
	f.statusText = statusText

	local actionBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	actionBtn:SetSize(256, 26)
	actionBtn:SetPoint("CENTER", footer, "CENTER", 0, 0)
	actionBtn:Hide()

	local cancelActionBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	cancelActionBtn:SetSize(26, 26)
	cancelActionBtn:SetPoint("LEFT", actionBtn, "RIGHT", 4, 0)
	cancelActionBtn:SetText("X")
	cancelActionBtn:Hide()
	cancelActionBtn:SetScript("OnClick", function()
		if ns.Auction and ns.Auction.GetPendingPurchase and ns.Auction.GetPendingPurchase() then
			ns.Auction.CancelPendingPurchase()
		elseif ns.Auction and ns.Auction.IsScanning and ns.Auction.IsScanning() then
			ns.Auction.CancelScan()
		end
	end)
	f.cancelActionBtn = cancelActionBtn

	local indexAHBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	indexAHBtn:SetSize(116, 26)
	indexAHBtn:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
	indexAHBtn:SetText("Indexar AH")
	indexAHBtn:Hide()
	indexAHBtn:SetScript("OnClick", function()
		if not ns.ItemCatalog then
			return
		end
		if ns.ItemCatalog.IsIndexingAH and ns.ItemCatalog.IsIndexingAH() then
			ns.ItemCatalog.CancelAHIndex()
		elseif ns.ItemCatalog.IndexAuctionHouse then
			ns.ItemCatalog.IndexAuctionHouse()
		end
	end)
	indexAHBtn:SetScript("OnEnter", function(self)
		if not GameTooltip then
			return
		end
		local cached = ns.ItemCatalog and ns.ItemCatalog.GetCacheCount and ns.ItemCatalog.GetCacheCount() or 0
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Indexar ítems de WoW: Forever")
		GameTooltip:AddLine("Escanea Consumibles, Munición, Reactivos y Comercio en la AH para agregarlos al autocompletado.", 0.85, 0.85, 0.85, true)
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine("Ítems en caché:", tostring(cached), 0.7, 0.9, 1, 1, 1, 1)
		GameTooltip:Show()
	end)
	indexAHBtn:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	f.indexAHBtn = indexAHBtn

	actionBtn:SetScript("OnClick", function()
		if ns.Restock and ns.Restock.isMerchantOpen then
			ns.Restock.BuyMissingFromMerchant()
		elseif ns.Restock and ns.Restock.isBankOpen then
			ns.Restock.WithdrawMissingFromBank()
		elseif ns.Auction and ns.Auction.isOpen then
			local pending = ns.Auction.GetPendingPurchase and ns.Auction.GetPendingPurchase()
			if pending and pending.state == "ready" then
				ns.Auction.ConfirmPendingPurchase()
			elseif ns.Auction.IsScanning and ns.Auction.IsScanning() then
				ns.Auction.CancelScan()
			else
				ns.Auction.ScanMissing()
			end
		end
	end)
	actionBtn:SetScript("OnEnter", function(self)
		if not GameTooltip or not ns.Restock then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if ns.Restock.isMerchantOpen then
			local preview = ns.Restock.GetMerchantRestockPreview()
			GameTooltip:AddLine("Reabastecer desde vendedor")
			for _, e in ipairs(preview.entries) do
				GameTooltip:AddDoubleLine(
					string.format("%s x%d", tostring(e.name), e.unitsBought),
					ns.Compat.FormatMoney(e.cost),
					1, 1, 1, 1, 0.85, 0.2
				)
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Total:", ns.Compat.FormatMoney(preview.totalCost), 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:Show()
		elseif ns.Restock.isBankOpen then
			local preview = ns.Restock.GetBankRestockPreview()
			GameTooltip:AddLine("Retirar desde el banco")
			for _, e in ipairs(preview.entries) do
				GameTooltip:AddLine(string.format("%s x%d", tostring(e.name), e.toMove), 1, 1, 1)
			end
			GameTooltip:Show()
		end
	end)
	actionBtn:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	f.actionBtn = actionBtn

	mainFrame = f
	RestoreWindowPosition()

	if hooksecurefunc and ChatEdit_InsertLink then
		hooksecurefunc("ChatEdit_InsertLink", function(text)
			if mainFrame and mainFrame:IsShown() and mainFrame.itemInput and mainFrame.itemInput:HasFocus() then
				local id = ns.Compat.GetItemIDFromInput(text)
				if id then
					suppressAutocomplete = true
					mainFrame.itemInput:SetText(tostring(id))
					suppressAutocomplete = false
					HideAutocomplete()
				end
			end
		end)
	end
end

function UI.Refresh()
	if not (mainFrame and mainFrame:IsShown()) then
		return
	end
	if not ns.Profiles then
		return
	end

	local inCombat = ns.Compat.InCombat()
	local summary = ns.Profiles.EvaluateChecklist()
	activeSummary = summary

	if inCombat then
		HideAutocomplete()
	end

	-- 1. Badges de estado en cabecera
	local durColor = summary.durabilityOk and "|cff44ee44" or "|cffff5555"
	mainFrame.durBadge.text:SetText(string.format("Durabilidad: %s%d%%|r", durColor, summary.durabilityPct or 0))

	local bagColor = summary.freeSlotsOk and "|cff44ee44" or "|cffffaa33"
	mainFrame.bagBadge.text:SetText(string.format("Bolsas: %s%d libres|r", bagColor, summary.freeSlots or 0))

	if summary.checkWeaponEnchant then
		local hasEnchant = summary.weaponEnchantOk or summary.hasWeaponEnchant
		local mins = summary.weaponEnchantMinutes or 0
		if hasEnchant then
			mainFrame.weaponBadge.text:SetText(string.format("Arma: |cff44ee44Activo (%dm)|r", mins))
		else
			mainFrame.weaponBadge.text:SetText("Arma: |cffffaa33Sin buff|r")
		end
		mainFrame.durBadge:SetWidth(124)
		mainFrame.bagBadge:SetWidth(114)
		mainFrame.weaponBadge:SetWidth(146)
		mainFrame.weaponBadge:Show()
	else
		mainFrame.weaponBadge:Hide()
		mainFrame.durBadge:SetWidth(195)
		mainFrame.bagBadge:SetWidth(195)
	end

	-- 2. Perfil y botones de acción
	mainFrame.profileNameText:SetText("Perfil: |cffffffff" .. tostring(summary.profileName) .. "|r")
	mainFrame.newProfileBtn:SetEnabled(not inCombat)
	mainFrame.delProfileBtn:SetEnabled((not inCombat) and (#ns.Profiles.ListProfileNames() > 1))
	mainFrame.presetBtn:SetEnabled(not inCombat)
	mainFrame.addBtn:SetEnabled(not inCombat)

	-- 3. Filas del checklist
	local items = summary.items
	if #items == 0 then
		mainFrame.emptyText:Show()
	else
		mainFrame.emptyText:Hide()
	end

	for i = 1, #items do
		local data = items[i]
		local row = rowPool[i]
		if not row then
			row = CreateRow(mainFrame.scrollChild, i)
			rowPool[i] = row
		end
		row.itemID = data.itemID
		row.link = data.link
		row.iconBtn.texture:SetTexture(data.icon or 134400)

		local qr, qg, qb = GetQualityColor(data.quality or 1)
		SetSolidColor(row.iconBtn.border, qr, qg, qb, 1)

		row.nameText:SetText(data.name)

		local target = math.max(1, data.target or 1)
		local bagCount = data.bagCount or 0
		row.progressBar:SetMinMaxValues(0, target)
		row.progressBar:SetValue(math.min(bagCount, target))

		local colorPrefix = "|cff44ee44"
		if bagCount == 0 or data.status == "missing" then
			colorPrefix = "|cffff5555"
			row.progressBar:SetStatusBarColor(0.90, 0.25, 0.25)
		elseif data.status == "low" then
			colorPrefix = "|cffffcc33"
			row.progressBar:SetStatusBarColor(0.95, 0.72, 0.20)
		else
			row.progressBar:SetStatusBarColor(0.25, 0.85, 0.30)
		end

		local countStr = string.format("%s%d/%d|r", colorPrefix, bagCount, data.target)
		if data.missing > 0 and data.bankCount > 0 then
			countStr = countStr .. string.format(" |cff88ccff(B:%d)|r", data.bankCount)
		end
		row.countText:SetText(countStr)

		local isAHMode = ns.Auction and ns.Auction.isOpen and data.missing > 0
		if isAHMode then
			row.minusBtn:Hide()
			row.plusBtn:Hide()
			row.removeBtn:Hide()
			row.ahBuyBtn:Show()
			row.ahPriceText:Show()

			local res = ns.Auction.GetResult(data.itemID)
			if not res then
				row.ahPriceText:SetText("")
				row.ahBuyBtn:SetEnabled(false)
			elseif not res.bestUnitPrice then
				row.ahPriceText:SetText("|cff888888Sin stock|r")
				row.ahBuyBtn:SetEnabled(false)
			else
				local priceStr = ns.Compat.FormatMoney(res.bestUnitPrice)
				if res.overVendor then
					row.ahPriceText:SetText("|cffff8833" .. priceStr .. " (Vend!)|r")
				elseif res.overpriced then
					if res.pctVsHistory then
						row.ahPriceText:SetText(string.format("|cffff4444%s (+%d%% !)|r", priceStr, res.pctVsHistory))
					else
						row.ahPriceText:SetText("|cffff4444" .. priceStr .. " (!)|r")
					end
				elseif res.pctVsHistory and res.pctVsHistory <= -5 then
					row.ahPriceText:SetText(string.format("|cff44ee44%s (%d%%)|r", priceStr, res.pctVsHistory))
				elseif res.pctVsHistory and res.pctVsHistory >= 10 then
					row.ahPriceText:SetText(string.format("|cffff5555%s (+%d%%)|r", priceStr, res.pctVsHistory))
				else
					row.ahPriceText:SetText("|cffffffff" .. priceStr .. "|r")
				end
				row.ahBuyBtn:SetEnabled((not inCombat) and (#res.offers > 0))
			end

			row.countText:ClearAllPoints()
			row.countText:SetPoint("RIGHT", row.ahPriceText, "LEFT", -6, 0)
		else
			row.ahBuyBtn:Hide()
			row.ahPriceText:Hide()
			row.minusBtn:Show()
			row.plusBtn:Show()
			row.removeBtn:Show()
			row.minusBtn:SetEnabled(not inCombat)
			row.plusBtn:SetEnabled(not inCombat)
			row.removeBtn:SetEnabled(not inCombat)
			row.countText:ClearAllPoints()
			row.countText:SetPoint("RIGHT", row.minusBtn, "LEFT", -6, 0)
		end
		row:Show()
	end

	for i = #items + 1, #rowPool do
		rowPool[i]:Hide()
	end

	mainFrame.scrollChild:SetHeight(math.max(1, #items * (ROW_HEIGHT + ROW_SPACING)))

	-- 4. Footer contextual
	mainFrame.cancelActionBtn:Hide()
	mainFrame.indexAHBtn:Hide()
	mainFrame.actionBtn:SetWidth(256)
	mainFrame.actionBtn:ClearAllPoints()
	mainFrame.actionBtn:SetPoint("CENTER", mainFrame.statusText:GetParent(), "CENTER", 0, 0)

	if inCombat then
		mainFrame.actionBtn:Hide()
		mainFrame.statusText:SetText("|cffff6666En combate — modo solo lectura|r")
		mainFrame.statusText:Show()
		return
	end

	if ns.Restock and ns.Restock.isMerchantOpen then
		local preview = ns.Restock.GetMerchantRestockPreview()
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		mainFrame.actionBtn:SetText(string.format("Comprar faltantes (%d)", preview.totalItems))
		mainFrame.actionBtn:SetEnabled(preview.totalItems > 0)
	elseif ns.Restock and ns.Restock.isBankOpen then
		local preview = ns.Restock.GetBankRestockPreview()
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		mainFrame.actionBtn:SetText(string.format("Retirar faltantes (%d)", preview.totalItems))
		mainFrame.actionBtn:SetEnabled(preview.totalItems > 0)
	elseif ns.Auction and ns.Auction.isOpen then
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		local pending = ns.Auction.GetPendingPurchase and ns.Auction.GetPendingPurchase()
		if pending then
			mainFrame.actionBtn:ClearAllPoints()
			mainFrame.actionBtn:SetPoint("CENTER", mainFrame.statusText:GetParent(), "CENTER", -14, 0)
			mainFrame.cancelActionBtn:Show()
			if pending.state == "quoting" then
				mainFrame.actionBtn:SetText("Cotizando en AH...")
				mainFrame.actionBtn:SetEnabled(false)
			else
				mainFrame.actionBtn:SetText(string.format("Confirmar x%d (%s)", pending.qty, ns.Compat.FormatMoney(pending.totalPrice)))
				mainFrame.actionBtn:SetEnabled(true)
			end
		elseif ns.ItemCatalog and ns.ItemCatalog.IsIndexingAH and ns.ItemCatalog.IsIndexingAH() then
			local _, cached = ns.ItemCatalog.GetIndexStatus()
			mainFrame.actionBtn:SetWidth(232)
			mainFrame.actionBtn:ClearAllPoints()
			mainFrame.actionBtn:SetPoint("LEFT", mainFrame.statusText:GetParent(), "LEFT", 0, 0)
			mainFrame.actionBtn:SetText(string.format("Buscar faltantes en AH (%d)", summary.missingTotal))
			mainFrame.actionBtn:SetEnabled(false)
			mainFrame.indexAHBtn:SetWidth(120)
			mainFrame.indexAHBtn:SetText(string.format("Index: %d...", cached or 0))
			mainFrame.indexAHBtn:Show()
		elseif ns.Auction.IsScanning and ns.Auction.IsScanning() then
			local idx, total = ns.Auction.GetScanProgress()
			mainFrame.actionBtn:SetText(string.format("Escaneando AH (%d/%d) — Cancelar", idx, total))
			mainFrame.actionBtn:SetEnabled(true)
		else
			mainFrame.actionBtn:SetWidth(232)
			mainFrame.actionBtn:ClearAllPoints()
			mainFrame.actionBtn:SetPoint("LEFT", mainFrame.statusText:GetParent(), "LEFT", 0, 0)
			mainFrame.actionBtn:SetText(string.format("Buscar faltantes en AH (%d)", summary.missingTotal))
			mainFrame.actionBtn:SetEnabled(summary.missingTotal > 0)
			mainFrame.indexAHBtn:SetWidth(120)
			mainFrame.indexAHBtn:SetText("Indexar AH")
			mainFrame.indexAHBtn:Show()
		end
	else
		mainFrame.actionBtn:Hide()
		mainFrame.statusText:Show()
		if summary.totalCount == 0 then
			mainFrame.statusText:SetText("|cffaaaaaaAgrega ítems para comenzar tu checklist.|r")
		elseif summary.allReady then
			mainFrame.statusText:SetText("|cff44ee44Todo listo para salir.|r")
		elseif summary.missingTotal == 0 then
			mainFrame.statusText:SetText("|cffffaa33Ítems completos; revisa durabilidad, bolsas o arma.|r")
		else
			mainFrame.statusText:SetText(string.format("|cffffaa33Faltan %d unidades (%d/%d ítems listos)|r", summary.missingTotal, summary.readyCount, summary.totalCount))
		end
	end
end

local function QueueRefresh()
	if refreshQueued then
		return
	end
	refreshQueued = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0.05, function()
			refreshQueued = false
			UI.Refresh()
		end)
	else
		refreshQueued = false
		UI.Refresh()
	end
end

function UI.Show()
	BuildMainFrame()
	if mainFrame then
		mainFrame:Show()
	end
end

function UI.Hide()
	if mainFrame then
		mainFrame:Hide()
	end
end

function UI.Toggle()
	BuildMainFrame()
	if mainFrame:IsShown() then
		mainFrame:Hide()
	else
		mainFrame:Show()
	end
end

function UI.ResetPosition()
	if ns.charDB and ns.charDB.window then
		ns.charDB.window.point = "CENTER"
		ns.charDB.window.x = 0
		ns.charDB.window.y = 0
	end
	RestoreWindowPosition()
end

ns:RegisterCallback("PREPCHECK_READY", function()
	BuildMainFrame()
	if ns.charDB and ns.charDB.window and ns.charDB.window.shown then
		mainFrame:Show()
	end
end)

ns:RegisterCallback("PREPCHECK_DATA_CHANGED", QueueRefresh)
ns:RegisterCallback("PREPCHECK_STATE_UPDATED", QueueRefresh)
ns:RegisterCallback("PREPCHECK_AH_UPDATED", QueueRefresh)
