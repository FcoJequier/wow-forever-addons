local addonName, ns = ...

local UI = {}
ns.UI = UI

local FRAME_WIDTH = 484
local FRAME_HEIGHT = 502
local ROW_HEIGHT = 36
local ROW_SPACING = 3
local MAX_SUGGESTIONS = 7
local SUGGESTION_HEIGHT = 24

local mainFrame = nil
local buyPopup = nil
local suppressPopupCancel = false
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
local chatLinkHooked = false
local autoOpenedByAH = false

local function L(key)
	if ns.L then
		return ns.L[key]
	end
	return tostring(key)
end

local function LFormat(key, ...)
	if ns.Locale and ns.Locale.Format then
		return ns.Locale.Format(key, ...)
	end
	return L(key)
end

local function GetWindowTitleText()
	return "BagCheck |cff88ccffv" .. tostring(ns.VERSION or "0.5.2") .. "|r"
end

StaticPopupDialogs["BAGCHECK_NEW_PROFILE"] = {
	text = L("POPUP_NEW_PROFILE"),
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 32,
	OnAccept = function(self)
		if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PROFILES_CREATE"))
			return
		end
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
		if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PROFILES_CREATE"))
			self:GetParent():Hide()
			return
		end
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

local function AttachTooltip(widget, textKey, anchor, hintKey)
	widget:SetScript("OnEnter", function(self)
		if GameTooltip then
			GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
			GameTooltip:AddLine(L(textKey), 1, 1, 1, true)
			if hintKey then
				GameTooltip:AddLine(L(hintKey), 0.8, 0.8, 0.8, true)
			end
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

	-- 26x26 icon with 1px quality-colored border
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
			if row.mailCount and row.mailCount > 0 then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(L("TT_IN_MAIL_TITLE"), 0.35, 0.85, 1, true)
				GameTooltip:AddLine(LFormat("TT_IN_MAIL_BODY", tonumber(row.bagCount) or 0, tonumber(row.mailCount) or 0), 0.9, 0.9, 0.9, true)
			end
			if ns.Auction and ns.Auction.isOpen then
				local res = ns.Auction.GetResult(row.itemID)
				if res then
					GameTooltip:AddLine(" ")
					if res.bestUnitPrice then
						GameTooltip:AddDoubleLine(L("TT_AH_BEST_UNIT"), ns.Compat.FormatMoney(res.bestUnitPrice), 0.7, 0.9, 1, 1, 1, 1)
						GameTooltip:AddDoubleLine(L("TT_AH_EST_TOTAL"), ns.Compat.FormatMoney(res.estimatedTotal), 0.7, 0.9, 1, 1, 0.85, 0.2)
						if res.pctVsHistory then
							local sign = res.pctVsHistory > 0 and "+" or ""
							GameTooltip:AddDoubleLine(L("TT_AH_VS_HISTORY"), sign .. tostring(res.pctVsHistory) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
						end
						if res.overpriced then
							GameTooltip:AddLine(L("TT_AH_OVERPRICED"), 1, 0.35, 0.35, true)
							GameTooltip:AddLine(L("TT_AH_SHIFT_FORCE"), 0.9, 0.8, 0.4, true)
						end
						if res.overVendor and res.vendorUnitPrice then
							GameTooltip:AddDoubleLine(
								L("TT_AH_VENDOR_PRICE"),
								string.format("%s (%s)", ns.Compat.FormatMoney(res.vendorUnitPrice), L("TT_AH_VENDOR_CHEAPER_TAG")),
								1, 0.5, 0.2,
								1, 0.5, 0.2
							)
						end
					else
						GameTooltip:AddLine(L("TT_AH_NO_OFFERS"), 0.7, 0.7, 0.7)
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

	-- Row quantity & remove controls (always visible)
	local removeBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	removeBtn:SetSize(18, 20)
	removeBtn:SetPoint("RIGHT", row, "RIGHT", -5, 0)
	removeBtn:SetText("x")
	removeBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_EDIT_LIST"))
			return
		end
		if row.itemID and ns.Profiles then
			ns.Profiles.RemoveItem(row.itemID)
		end
	end)
	AttachTooltip(removeBtn, "TT_REMOVE_ITEM", "ANCHOR_RIGHT")
	row.removeBtn = removeBtn

	local plusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	plusBtn:SetSize(18, 20)
	plusBtn:SetPoint("RIGHT", removeBtn, "LEFT", -2, 0)
	plusBtn:SetText("+")
	plusBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_EDIT_LIST"))
			return
		end
		if row.itemID and ns.Profiles then
			local step = (IsShiftKeyDown and IsShiftKeyDown()) and 5 or 1
			ns.Profiles.AdjustItem(row.itemID, step)
		end
	end)
	AttachTooltip(plusBtn, "TT_PLUS_ITEM", "ANCHOR_RIGHT", "TT_SHIFT_HINT")
	row.plusBtn = plusBtn

	local minusBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	minusBtn:SetSize(18, 20)
	minusBtn:SetPoint("RIGHT", plusBtn, "LEFT", -2, 0)
	minusBtn:SetText("-")
	minusBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_EDIT_LIST"))
			return
		end
		if row.itemID and ns.Profiles then
			local step = (IsShiftKeyDown and IsShiftKeyDown()) and -5 or -1
			ns.Profiles.AdjustItem(row.itemID, step)
		end
	end)
	AttachTooltip(minusBtn, "TT_MINUS_ITEM", "ANCHOR_RIGHT", "TT_SHIFT_HINT")
	row.minusBtn = minusBtn

	-- Auction House mode row controls
	local ahBuyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	ahBuyBtn:SetSize(76, 20)
	ahBuyBtn:SetPoint("RIGHT", minusBtn, "LEFT", -4, 0)
	ahBuyBtn:SetText(L("BTN_BUY"))
	if ahBuyBtn:GetFontString() then
		ahBuyBtn:GetFontString():SetWordWrap(false)
	end
	ahBuyBtn:Hide()
	ahBuyBtn:SetScript("OnClick", function()
		if ns.Auction and ns.Auction.HandleRowBuyClick and row.itemID then
			ns.Auction.HandleRowBuyClick(row.itemID)
		elseif ns.Auction and ns.Auction.RequestBuy and row.itemID then
			ns.Auction.RequestBuy(row.itemID)
		end
	end)
	ahBuyBtn:SetScript("OnEnter", function(self)
		if not (GameTooltip and ns.Auction and row.itemID) then
			return
		end
		local res = ns.Auction.GetResult and ns.Auction.GetResult(row.itemID)
		local buyState = row.buyState
		local pendingInfo = row.pendingInfo
		if not buyState and ns.Auction.GetRowBuyState then
			buyState, pendingInfo = ns.Auction.GetRowBuyState(row.itemID)
		end

		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if buyState == "in_mail" then
			GameTooltip:AddLine(L("TT_IN_MAIL_TITLE"), 0.35, 0.85, 1, true)
			GameTooltip:AddLine(LFormat("TT_IN_MAIL_BODY", tonumber(row.bagCount) or 0, tonumber(row.mailCount) or 0), 0.9, 0.9, 0.9, true)
		elseif buyState == "not_scanned" or (not buyState and not res) then
			GameTooltip:AddLine(L("TT_AH_SCAN_FIRST"), 1, 1, 1, true)
		elseif buyState == "no_stock" or (not buyState and (not res or not res.bestUnitPrice)) then
			GameTooltip:AddLine(L("TT_AH_NO_OFFERS"), 1, 1, 1, true)
		else
			if res and res.bestUnitPrice then
				GameTooltip:AddLine(LFormat("TT_AH_BUY_TITLE", tostring(res.name)))
				GameTooltip:AddDoubleLine(L("TT_AH_BEST_UNIT"), ns.Compat.FormatMoney(res.bestUnitPrice), 0.8, 0.8, 0.8, 1, 1, 1)
				GameTooltip:AddDoubleLine(L("TT_AH_EST_TOTAL"), ns.Compat.FormatMoney(res.estimatedTotal), 0.8, 0.8, 0.8, 1, 0.85, 0.2)
				if res.pctVsHistory then
					local sign = res.pctVsHistory > 0 and "+" or ""
					GameTooltip:AddDoubleLine(L("TT_AH_VS_HISTORY"), sign .. tostring(res.pctVsHistory) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
				else
					GameTooltip:AddLine(L("TT_AH_FIRST_PRICE"), 0.6, 0.8, 1, true)
				end
				if buyState == "overpriced" or res.overpriced then
					GameTooltip:AddLine(L("TT_AH_OVERPRICED"), 1, 0.3, 0.3, true)
					GameTooltip:AddLine(L("TT_AH_SHIFT_FORCE"), 1, 0.82, 0.3, true)
				end
				if res.overVendor and res.vendorUnitPrice then
					GameTooltip:AddLine(LFormat("TT_AH_VENDOR_CHEAPER", ns.Compat.FormatMoney(res.vendorUnitPrice)), 1, 0.5, 0.2, true)
				end
			elseif buyState == "overpriced" then
				GameTooltip:AddLine(L("TT_AH_OVERPRICED"), 1, 0.3, 0.3, true)
				GameTooltip:AddLine(L("TT_AH_SHIFT_FORCE"), 1, 0.82, 0.3, true)
			end

			if buyState == "quoting" or buyState == "confirming" then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(L("BUY_POPUP_CHECKING"), 1, 0.85, 0.3, true)
			elseif buyState == "buy" or buyState == "overpriced" or buyState == "ready_1click" or buyState == "needs_confirm" then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(L("TT_BUY_CLICK_QUOTE"), 0.75, 0.9, 1, true)
			end

			if res and res.offers and #res.offers > 0 then
				GameTooltip:AddLine(" ")
				for idx = 1, math.min(3, #res.offers) do
					local off = res.offers[idx]
					GameTooltip:AddLine(LFormat("TT_AH_OFFER_LINE", idx, off.quantity, ns.Compat.FormatMoney(off.unitPrice)), 0.85, 0.85, 0.85)
				end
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
	ahPriceText:SetPoint("RIGHT", ahBuyBtn, "LEFT", -6, 0)
	ahPriceText:SetJustifyH("RIGHT")
	ahPriceText:SetWordWrap(false)
	ahPriceText:Hide()
	row.ahPriceText = ahPriceText

	local countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	countText:SetPoint("RIGHT", minusBtn, "LEFT", -6, 0)
	countText:SetJustifyH("RIGHT")
	countText:SetWordWrap(false)
	row.countText = countText

	-- Item name + progress StatusBar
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
		elseif ns.Compat.InCombat() then
			ns:Print(L("COMBAT_EDIT_LIST"))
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
		ns:Print(L("COMBAT_EDIT_LIST"))
		return
	end
	local rawItem = mainFrame.itemInput and mainFrame.itemInput:GetText() or ""
	local itemID = ns.Compat.GetItemIDFromInput(rawItem)
	if not itemID then
		ns:Print(L("UI_INVALID_ITEM_INPUT"))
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

	local af = CreateFrame("Frame", "BagCheckAutocompleteFrame", mainFrame, "BackdropTemplate")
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
				ns:Print(L("COMBAT_EDIT_LIST"))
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

local function UpdateAutocomplete(queryText, suppressTutorialEvent)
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

	if not suppressTutorialEvent then
		ns:TriggerCallback("BAGCHECK_TUTORIAL_EVENT", "SEARCH_TYPED")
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
		btn.nameText:SetText(entry.name or displayName or L("SUGGESTION_UNKNOWN"))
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
	if templatePopover.headerText then
		templatePopover.headerText:SetText(L("TPL_HEADER"))
	end
	if templatePopover.saveBtn then
		templatePopover.saveBtn:SetText(L("TPL_SAVE_BTN"))
	end
	if templatePopover.emptyText then
		templatePopover.emptyText:SetText(L("TPL_EMPTY"))
	end

	local list = ns.Profiles.ListTemplates()
	if #list == 0 then
		templatePopover.emptyText:Show()
	else
		templatePopover.emptyText:Hide()
	end

	for i = 1, #list do
		local tplName = list[i]
		local pair = templateBtnPool[i]
		if not pair then
			local loadBtn = CreateFrame("Button", nil, templatePopover, "UIPanelButtonTemplate")
			loadBtn:SetSize(180, 22)
			loadBtn:SetPoint("TOPLEFT", templatePopover, "TOPLEFT", 12, -64 - ((i - 1) * 24))
			local loadFS = loadBtn:GetFontString()
			if loadFS then
				loadFS:SetWordWrap(false)
			end

			local delBtn = CreateFrame("Button", nil, templatePopover, "UIPanelButtonTemplate")
			delBtn:SetSize(22, 22)
			delBtn:SetPoint("LEFT", loadBtn, "RIGHT", 2, 0)
			delBtn:SetText("x")
			AttachTooltip(delBtn, "TPL_DELETE_BTN", "ANCHOR_RIGHT")

			pair = { loadBtn = loadBtn, delBtn = delBtn }
			templateBtnPool[i] = pair
		end

		pair.loadBtn.tplName = tplName
		pair.loadBtn:SetText(LFormat("TPL_LOAD_BTN", tplName))
		pair.loadBtn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print(L("COMBAT_TEMPLATES"))
				return
			end
			local ok, err = ns.Profiles.ImportTemplate(self.tplName, self.tplName)
			if ok then
				ns:Print(LFormat("TPL_LOADED_MSG", tostring(self.tplName)))
				templatePopover:Hide()
			elseif err then
				ns:Print(err)
			end
		end)
		pair.loadBtn:Show()

		pair.delBtn.tplName = tplName
		pair.delBtn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print(L("COMBAT_TEMPLATES"))
				return
			end
			if ns.Profiles and ns.Profiles.DeleteTemplate then
				local ok, err = ns.Profiles.DeleteTemplate(self.tplName)
				if ok then
					ns:Print(LFormat("TPL_DELETED_MSG", tostring(self.tplName)))
					RefreshTemplatePopover()
				elseif err then
					ns:Print(err)
				end
			elseif ns.db and ns.db.sharedTemplates and ns.db.sharedTemplates[self.tplName] ~= nil then
				ns.db.sharedTemplates[self.tplName] = nil
				ns:Print(LFormat("TPL_DELETED_MSG", tostring(self.tplName)))
				RefreshTemplatePopover()
			end
		end)
		pair.delBtn:Show()
	end

	for i = #list + 1, #templateBtnPool do
		templateBtnPool[i].loadBtn:Hide()
		templateBtnPool[i].delBtn:Hide()
	end

	local height = math.max(106, 74 + (#list * 24))
	templatePopover:SetHeight(height)
end

local function ToggleTemplatePopover()
	if not mainFrame then
		return
	end
	if not templatePopover then
		local p = CreateFrame("Frame", "BagCheckTemplatePopover", mainFrame, "BackdropTemplate")
		p:SetSize(228, 110)
		p:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 4, 0)
		p:SetFrameStrata("DIALOG")
		p:SetClampedToScreen(true)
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

		p:SetScript("OnShow", function()
			if ns.Tutorial and ns.Tutorial.RefreshLayout then
				ns.Tutorial.RefreshLayout()
			end
		end)
		p:SetScript("OnHide", function()
			if ns.Tutorial and ns.Tutorial.RefreshLayout then
				ns.Tutorial.RefreshLayout()
			end
		end)

		local headerText = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		headerText:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -12)
		headerText:SetPoint("RIGHT", p, "RIGHT", -12, 0)
		headerText:SetJustifyH("LEFT")
		headerText:SetText(L("TPL_HEADER"))
		p.headerText = headerText

		local saveBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
		saveBtn:SetSize(204, 22)
		saveBtn:SetPoint("TOPLEFT", headerText, "BOTTOMLEFT", 0, -8)
		saveBtn:SetText(L("TPL_SAVE_BTN"))
		saveBtn:SetScript("OnClick", function()
			if ns.Compat.InCombat() then
				ns:Print(L("COMBAT_TEMPLATES"))
				return
			end
			if not ns.Profiles then
				return
			end
			local name = ns.Profiles.GetActiveProfileName()
			local ok, err = ns.Profiles.SaveActiveToTemplate(name)
			if ok then
				ns:Print(LFormat("TPL_SAVED_MSG", tostring(name)))
				RefreshTemplatePopover()
			elseif err then
				ns:Print(err)
			end
		end)
		p.saveBtn = saveBtn

		local empty = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		empty:SetPoint("TOP", saveBtn, "BOTTOM", 0, -14)
		empty:SetWidth(204)
		empty:SetJustifyH("CENTER")
		empty:SetText(L("TPL_EMPTY"))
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
		ns:TriggerCallback("BAGCHECK_TUTORIAL_EVENT", "OPEN_TEMPLATE")
	end
end

local function RefreshPresetPopover()
	if not (presetPopover and ns.ItemCatalog and ns.ItemCatalog.GetClassRoles) then
		return
	end
	local className, classFile = "", "WARRIOR"
	if UnitClass then
		local ok, cn, cf = pcall(UnitClass, "player")
		if ok then
			className = cn or classFile
			classFile = cf or classFile
		end
	end
	if className == "" then
		className = classFile
	end
	local playerLevel = 60
	if UnitLevel then
		local okLvl, lvl = pcall(UnitLevel, "player")
		if okLvl and type(lvl) == "number" and lvl > 0 then
			playerLevel = lvl
		end
	end

	presetPopover.headerText:SetText(LFormat("PRESET_HEADER", tostring(className), playerLevel))
	if presetPopover.replaceLabel then
		presetPopover.replaceLabel:SetText(L("PRESET_REPLACE_CHECK"))
	end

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
		local roleLabel = role.labelKey and L(role.labelKey) or role.label or tostring(role.key or "")
		btn.roleKey = role.key
		btn.roleLabel = roleLabel
		btn:SetText(roleLabel)
		btn:SetScript("OnClick", function(self)
			if ns.Compat.InCombat() then
				ns:Print(L("COMBAT_PRESETS"))
				return
			end
			local replaceExisting = presetPopover.replaceCheck and presetPopover.replaceCheck:GetChecked() and true or false
			if ns.Profiles and ns.Profiles.ApplyClassPreset then
				local added, _, lvl = ns.Profiles.ApplyClassPreset(self.roleKey, replaceExisting)
				local count = tonumber(added) or 0
				if count > 0 then
					ns:Print(LFormat("PRESET_APPLIED_MSG", tostring(self.roleLabel), tonumber(lvl) or playerLevel, count))
				else
					ns:Print(L("PRESET_NONE_MSG"))
				end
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
		local p = CreateFrame("Frame", "BagCheckPresetPopover", mainFrame, "BackdropTemplate")
		p:SetSize(228, 130)
		p:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 4, 0)
		p:SetFrameStrata("DIALOG")
		p:SetClampedToScreen(true)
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

		p:SetScript("OnShow", function()
			if ns.Tutorial and ns.Tutorial.RefreshLayout then
				ns.Tutorial.RefreshLayout()
			end
		end)
		p:SetScript("OnHide", function()
			if ns.Tutorial and ns.Tutorial.RefreshLayout then
				ns.Tutorial.RefreshLayout()
			end
		end)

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
		replaceLabel:SetPoint("RIGHT", p, "RIGHT", -12, 0)
		replaceLabel:SetJustifyH("LEFT")
		replaceLabel:SetWordWrap(false)
		replaceLabel:SetText(L("PRESET_REPLACE_CHECK"))
		p.replaceLabel = replaceLabel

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

local function CloseBuyPopup(cancelIfPending)
	if buyPopup and buyPopup:IsShown() then
		suppressPopupCancel = true
		buyPopup:Hide()
		suppressPopupCancel = false
	end
	if cancelIfPending and ns.Auction and ns.Auction.GetPendingPurchase and ns.Auction.CancelPendingPurchase then
		local pending = ns.Auction.GetPendingPurchase()
		if pending and pending.state ~= "confirming" then
			ns.Auction.CancelPendingPurchase()
		end
	end
end

local function EnsureBuyPopup()
	if buyPopup then
		return buyPopup
	end

	local p = CreateFrame("Frame", "BagCheckBuyConfirmPopup", UIParent, "BackdropTemplate")
	p:SetWidth(320)
	p:SetHeight(168)
	p:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	p:SetFrameStrata("DIALOG")
	p:SetFrameLevel(80)
	p:SetClampedToScreen(true)
	p:EnableMouse(true)
	if p.SetBackdrop then
		p:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		p:SetBackdropColor(0.05, 0.06, 0.09, 0.97)
		p:SetBackdropBorderColor(0.76, 0.60, 0.22, 0.95)
	end
	p:Hide()

	if UISpecialFrames then
		local exists = false
		for i = 1, #UISpecialFrames do
			if UISpecialFrames[i] == "BagCheckBuyConfirmPopup" then
				exists = true
				break
			end
		end
		if not exists then
			table.insert(UISpecialFrames, "BagCheckBuyConfirmPopup")
		end
	end

	p:SetScript("OnHide", function()
		if suppressPopupCancel then
			return
		end
		if ns.Auction and ns.Auction.GetPendingPurchase and ns.Auction.CancelPendingPurchase then
			local pending = ns.Auction.GetPendingPurchase()
			if pending and pending.state ~= "confirming" then
				ns.Auction.CancelPendingPurchase()
			end
		end
	end)

	-- Header
	local titleText = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	titleText:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -14)
	titleText:SetPoint("TOPRIGHT", p, "TOPRIGHT", -34, -14)
	titleText:SetJustifyH("LEFT")
	titleText:SetWordWrap(false)
	titleText:SetText(L("BUY_POPUP_TITLE"))
	p.titleText = titleText

	local closeBtn = CreateFrame("Button", nil, p, "UIPanelCloseButton")
	closeBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, -4)
	closeBtn:SetScript("OnClick", function()
		if ns.Auction and ns.Auction.CancelPendingPurchase then
			ns.Auction.CancelPendingPurchase()
		end
		CloseBuyPopup(false)
	end)
	p.closeBtn = closeBtn

	local divider = p:CreateTexture(nil, "ARTWORK")
	divider:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -34)
	divider:SetPoint("TOPRIGHT", p, "TOPRIGHT", -14, -34)
	divider:SetHeight(1)
	SetSolidColor(divider, 0.76, 0.60, 0.22, 0.35)

	-- Item section
	local iconBox = CreateFrame("Frame", nil, p)
	iconBox:SetSize(32, 32)
	iconBox:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -44)

	local iconBorder = iconBox:CreateTexture(nil, "BACKGROUND")
	iconBorder:SetAllPoints()
	SetSolidColor(iconBorder, 0.5, 0.5, 0.5, 1)
	p.iconBorder = iconBorder

	local iconTex = iconBox:CreateTexture(nil, "ARTWORK")
	iconTex:SetPoint("TOPLEFT", iconBox, "TOPLEFT", 1, -1)
	iconTex:SetPoint("BOTTOMRIGHT", iconBox, "BOTTOMRIGHT", -1, 1)
	iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	p.iconTex = iconTex
	p.iconBox = iconBox

	local itemNameText = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	itemNameText:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 10, 0)
	itemNameText:SetWidth(246)
	itemNameText:SetJustifyH("LEFT")
	itemNameText:SetWordWrap(true)
	p.itemNameText = itemNameText

	local qtyPriceText = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	qtyPriceText:SetPoint("TOPLEFT", itemNameText, "BOTTOMLEFT", 0, -4)
	qtyPriceText:SetWidth(246)
	qtyPriceText:SetJustifyH("LEFT")
	qtyPriceText:SetWordWrap(false)
	p.qtyPriceText = qtyPriceText

	-- Total strip
	local totalBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
	totalBox:SetSize(288, 28)
	totalBox:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -88)
	if totalBox.SetBackdrop then
		totalBox:SetBackdrop({
			bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 8,
			edgeSize = 10,
			insets = { left = 2, right = 2, top = 2, bottom = 2 },
		})
		totalBox:SetBackdropColor(0.10, 0.12, 0.17, 0.85)
		totalBox:SetBackdropBorderColor(0.36, 0.38, 0.46, 0.85)
	end
	p.totalBox = totalBox

	local totalLabel = totalBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	totalLabel:SetPoint("LEFT", totalBox, "LEFT", 10, 0)
	totalLabel:SetJustifyH("LEFT")
	totalLabel:SetWordWrap(false)
	totalLabel:SetText(L("BUY_POPUP_TOTAL"))
	p.totalLabel = totalLabel

	local totalValue = totalBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	totalValue:SetPoint("RIGHT", totalBox, "RIGHT", -10, 0)
	totalValue:SetPoint("LEFT", totalLabel, "RIGHT", 8, 0)
	totalValue:SetJustifyH("RIGHT")
	totalValue:SetWordWrap(false)
	p.totalValue = totalValue

	-- Dynamic status/warning text
	local statusText = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("TOPLEFT", totalBox, "BOTTOMLEFT", 2, -10)
	statusText:SetWidth(284)
	statusText:SetJustifyH("LEFT")
	statusText:SetWordWrap(true)
	if statusText.SetSpacing then
		statusText:SetSpacing(2)
	end
	statusText:Hide()
	p.statusText = statusText

	-- Bottom button row
	local confirmBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	confirmBtn:SetSize(136, 24)
	confirmBtn:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 14)
	confirmBtn:SetText(L("BUY_POPUP_BTN_CONFIRM"))
	if confirmBtn:GetFontString() then
		confirmBtn:GetFontString():SetWordWrap(false)
	end
	confirmBtn:SetScript("OnClick", function()
		if ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() then
			ns:Print(L("AH_COMBAT_CONFIRM"))
			return
		end
		if ns.Auction and ns.Auction.ConfirmPendingPurchase then
			ns.Auction.ConfirmPendingPurchase()
		end
	end)
	p.confirmBtn = confirmBtn

	local cancelBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	cancelBtn:SetSize(116, 24)
	cancelBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16, 14)
	cancelBtn:SetText(L("BUY_POPUP_BTN_CANCEL"))
	if cancelBtn:GetFontString() then
		cancelBtn:GetFontString():SetWordWrap(false)
	end
	cancelBtn:SetScript("OnClick", function()
		if ns.Auction and ns.Auction.CancelPendingPurchase then
			ns.Auction.CancelPendingPurchase()
		end
		CloseBuyPopup(false)
	end)
	p.cancelBtn = cancelBtn

	buyPopup = p
	return p
end

local function RefreshBuyPopup()
	local inCombat = ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat() or false
	local isMainShown = mainFrame and mainFrame:IsShown() and true or false
	local isAHOpen = ns.Auction and ns.Auction.isOpen and true or false
	local pending = (not inCombat and isMainShown and isAHOpen and ns.Auction.GetPendingPurchase)
		and ns.Auction.GetPendingPurchase()
		or nil
	if pending and pending.isPreQuote then
		pending = nil
	end

	if not pending then
		if buyPopup and buyPopup:IsShown() then
			suppressPopupCancel = true
			buyPopup:Hide()
			suppressPopupCancel = false
		end
		return
	end

	local p = EnsureBuyPopup()
	local state = pending.state or "quoting"

	p.titleText:SetText(L("BUY_POPUP_TITLE"))
	p.totalLabel:SetText(L("BUY_POPUP_TOTAL"))
	p.confirmBtn:SetText(L("BUY_POPUP_BTN_CONFIRM"))
	p.cancelBtn:SetText(L("BUY_POPUP_BTN_CANCEL"))

	local dispName, dispIcon, _, _, dispQuality = ns.Compat.GetItemDisplayInfo(pending.itemID)
	local itemName = pending.name or dispName or L("SUGGESTION_UNKNOWN")
	local itemIcon = pending.icon or dispIcon or 134400
	local itemQuality = pending.quality or dispQuality or 1
	local qr, qg, qb = GetQualityColor(itemQuality)

	SetSolidColor(p.iconBorder, qr, qg, qb, 1)
	p.iconTex:SetTexture(itemIcon)
	p.itemNameText:SetText(itemName)
	p.itemNameText:SetTextColor(qr, qg, qb)

	local qty = math.max(1, tonumber(pending.qty) or 1)
	local unitPrice = tonumber(pending.unitPrice) or tonumber(pending.scannedUnitPrice) or 0
	local totalPrice = tonumber(pending.totalPrice)
	if totalPrice == nil then
		totalPrice = unitPrice * qty
	end
	local scannedTotal = tonumber(pending.scannedTotal)
	if not scannedTotal or scannedTotal <= 0 then
		scannedTotal = (tonumber(pending.scannedUnitPrice) or unitPrice) * qty
	end

	p.qtyPriceText:SetText(LFormat("BUY_POPUP_QTY_PRICE", qty, ns.Compat.FormatMoney(unitPrice)))
	p.totalValue:SetText(ns.Compat.FormatMoney(totalPrice))

	local statusMsg = nil
	if state == "quoting" or state == "confirming" then
		statusMsg = "|cffaaaaaa" .. L("BUY_POPUP_CHECKING") .. "|r"
	else
		local maxOverprice = math.floor(tonumber(pending.maxOverprice or pending.maxOverpricePct) or (ns.db and tonumber(ns.db.ahMaxOverpricePct)) or 25)
		local res = pending.itemID and ns.Auction and ns.Auction.GetResult and ns.Auction.GetResult(pending.itemID)
		local hist = (ns.db and ns.db.ahPrices and pending.itemID) and ns.db.ahPrices[pending.itemID] or nil
		local prevAvg = tonumber(pending.prevAvg) or (res and tonumber(res.prevAvg)) or (type(hist) == "table" and tonumber(hist.avgMin)) or nil
		local pctOver = tonumber(pending.pctOver)
		if pctOver == nil then
			if prevAvg and prevAvg > 0 and unitPrice > 0 then
				pctOver = math.floor(((unitPrice - prevAvg) / prevAvg) * 100 + 0.5)
			elseif res and tonumber(res.pctVsHistory) then
				pctOver = tonumber(res.pctVsHistory)
			else
				pctOver = 0
			end
		else
			pctOver = math.floor(pctOver + 0.5)
		end

		local overpricedNow = pending.overpricedNow
		if overpricedNow == nil then
			overpricedNow = (not pending.forceOverpriced) and (
				(prevAvg and prevAvg > 0 and pctOver > maxOverprice)
				or (res and res.overpriced and true or false)
			) or false
		else
			overpricedNow = overpricedNow and true or false
		end

		local showPriceUp = pending.priceChanged and true or false
		if showPriceUp and pending.overpricedNow == nil and overpricedNow and scannedTotal == totalPrice then
			showPriceUp = false
		end

		local warningLines = {}
		if showPriceUp then
			table.insert(warningLines, "|cffffaa33" .. LFormat("BUY_POPUP_PRICE_UP", ns.Compat.FormatMoney(scannedTotal), ns.Compat.FormatMoney(totalPrice)) .. "|r")
		end
		if overpricedNow then
			table.insert(warningLines, "|cffff5555" .. LFormat("BUY_POPUP_OVERPRICED", pctOver, maxOverprice) .. "|r")
		end
		if #warningLines > 0 then
			statusMsg = table.concat(warningLines, "\n")
		end
	end

	if statusMsg then
		p.statusText:SetText(statusMsg)
		p.statusText:Show()
	else
		p.statusText:SetText("")
		p.statusText:Hide()
	end

	p.confirmBtn:SetEnabled((not inCombat) and (state == "ready" or state == "needs_confirm"))
	p.cancelBtn:SetEnabled(true)

	p:ClearAllPoints()
	if mainFrame and mainFrame:IsShown() then
		p:SetPoint("CENTER", mainFrame, "CENTER", 0, 0)
	else
		p:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
	p:SetWidth(320)
	if not p:IsShown() then
		p:Show()
	end

	local nameH = math.max(14, math.ceil((p.itemNameText:GetStringHeight() or 14) + 1))
	local qtyH = math.max(12, math.ceil((p.qtyPriceText:GetStringHeight() or 12) + 1))
	local itemBlockH = math.max(32, nameH + 4 + qtyH)

	p.totalBox:ClearAllPoints()
	p.totalBox:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -(44 + itemBlockH + 12))

	local totalHeight
	if statusMsg then
		local statusH = math.max(14, math.ceil((p.statusText:GetStringHeight() or 14) + 2))
		totalHeight = 44 + itemBlockH + 12 + 28 + 10 + statusH + 12 + 24 + 14
	else
		totalHeight = 44 + itemBlockH + 12 + 28 + 14 + 24 + 14
	end
	p:SetHeight(totalHeight)
end

local function BuildMainFrame()
	if mainFrame then
		return
	end

	local f
	local usingBasicTemplate = false
	local ok, created = pcall(CreateFrame, "Frame", "BagCheckFrame", UIParent, "BasicFrameTemplateWithInset")
	if ok and created then
		f = created
		usingBasicTemplate = true
	else
		f = CreateFrame("Frame", "BagCheckFrame", UIParent, "BackdropTemplate")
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
	f:SetFrameStrata("HIGH")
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
		if ns.Tutorial and ns.Tutorial.RefreshLayout then
			ns.Tutorial.RefreshLayout()
		end
	end)
	AttachDropHandlers(f)
	f:Hide()

	table.insert(UISpecialFrames, "BagCheckFrame")

	f:SetScript("OnShow", function()
		if ns.charDB and ns.charDB.window then
			ns.charDB.window.shown = true
		end
		UI.Refresh()
		if ns.Tutorial and ns.Tutorial.MaybeAutoStart then
			ns.Tutorial.MaybeAutoStart()
		end
	end)
	f:SetScript("OnHide", function()
		autoOpenedByAH = false
		CloseBuyPopup(true)
		HideAutocomplete()
		if templatePopover then
			templatePopover:Hide()
		end
		if presetPopover then
			presetPopover:Hide()
		end
		if ns.Tutorial and ns.Tutorial.Stop then
			ns.Tutorial.Stop(false)
		end
		if ns.charDB and ns.charDB.window then
			ns.charDB.window.shown = false
		end
	end)

	-- Title & close button based on available frame template
	if usingBasicTemplate then
		local titleText = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
		if titleText then
			titleText:SetText(GetWindowTitleText())
			f.titleText = titleText
		end
	else
		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", f, "TOP", 0, -10)
		title:SetText(GetWindowTitleText())
		f.titleText = title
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
	f.contentWidth = contentWidth

	-- Row 1: Header Status Strip (Durability, Free Bags, optional Weapon Buff)
	local statusStrip = CreateFrame("Frame", nil, f)
	statusStrip:SetSize(contentWidth, 24)
	statusStrip:SetPoint("TOPLEFT", f, "TOPLEFT", contentLeft, contentTop)
	f.statusStrip = statusStrip

	local gap = 6
	local usableInit = contentWidth - (gap * 2)
	local initDurW = math.floor(usableInit * 0.32)
	local initBagW = math.floor(usableInit * 0.29)
	local initWeaponW = usableInit - initDurW - initBagW

	local durBadge = CreateStatusBadge(statusStrip, initDurW, 22)
	durBadge:SetPoint("LEFT", statusStrip, "LEFT", 0, 0)
	f.durBadge = durBadge

	local bagBadge = CreateStatusBadge(statusStrip, initBagW, 22)
	bagBadge:SetPoint("LEFT", durBadge, "RIGHT", gap, 0)
	f.bagBadge = bagBadge

	local weaponBadge = CreateStatusBadge(statusStrip, initWeaponW, 22)
	weaponBadge:SetPoint("LEFT", bagBadge, "RIGHT", gap, 0)
	weaponBadge:Hide()
	f.weaponBadge = weaponBadge

	-- Row 2a: Profile bar ([ < ] Profile: <name> [ > ] [ + ] [ - ])
	local profileBar = CreateFrame("Frame", nil, f)
	profileBar:SetSize(contentWidth, 24)
	profileBar:SetPoint("TOPLEFT", statusStrip, "BOTTOMLEFT", 0, -8)
	f.profileBar = profileBar

	local prevBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	prevBtn:SetSize(22, 22)
	prevBtn:SetPoint("LEFT", profileBar, "LEFT", 0, 0)
	prevBtn:SetText("<")
	prevBtn:SetScript("OnClick", function()
		if ns.Profiles then
			ns.Profiles.CycleProfile(-1)
		end
	end)
	AttachTooltip(prevBtn, "TT_PREV_PROFILE", "ANCHOR_TOP")
	f.prevBtn = prevBtn

	local delProfileBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	delProfileBtn:SetSize(22, 22)
	delProfileBtn:SetPoint("RIGHT", profileBar, "RIGHT", 0, 0)
	delProfileBtn:SetText("-")
	delProfileBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PROFILES_DELETE"))
			return
		end
		if ns.Profiles then
			local okDel, err = ns.Profiles.DeleteProfile(ns.Profiles.GetActiveProfileName())
			if not okDel and err then
				ns:Print(err)
			end
		end
	end)
	AttachTooltip(delProfileBtn, "TT_DEL_PROFILE", "ANCHOR_TOP")
	f.delProfileBtn = delProfileBtn

	local newProfileBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	newProfileBtn:SetSize(22, 22)
	newProfileBtn:SetPoint("RIGHT", delProfileBtn, "LEFT", -4, 0)
	newProfileBtn:SetText("+")
	newProfileBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PROFILES_CREATE"))
			return
		end
		if StaticPopup_Show then
			StaticPopup_Show("BAGCHECK_NEW_PROFILE")
		end
	end)
	AttachTooltip(newProfileBtn, "TT_NEW_PROFILE", "ANCHOR_TOP")
	f.newProfileBtn = newProfileBtn

	local nextBtn = CreateFrame("Button", nil, profileBar, "UIPanelButtonTemplate")
	nextBtn:SetSize(22, 22)
	nextBtn:SetPoint("RIGHT", newProfileBtn, "LEFT", -8, 0)
	nextBtn:SetText(">")
	nextBtn:SetScript("OnClick", function()
		if ns.Profiles then
			ns.Profiles.CycleProfile(1)
		end
	end)
	AttachTooltip(nextBtn, "TT_NEXT_PROFILE", "ANCHOR_TOP")
	f.nextBtn = nextBtn

	local profileNameText = profileBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	profileNameText:SetPoint("LEFT", prevBtn, "RIGHT", 8, 0)
	profileNameText:SetPoint("RIGHT", nextBtn, "LEFT", -8, 0)
	profileNameText:SetJustifyH("CENTER")
	profileNameText:SetWordWrap(false)
	f.profileNameText = profileNameText

	-- Row 2b: Labeled action toolbar (Presets | Templates | Options | ? Guide)
	local actionToolbar = CreateFrame("Frame", nil, f)
	actionToolbar:SetSize(contentWidth, 24)
	actionToolbar:SetPoint("TOPLEFT", profileBar, "BOTTOMLEFT", 0, -6)
	f.actionToolbar = actionToolbar

	local toolbarGap = 6
	local toolbarUsable = contentWidth - (toolbarGap * 3)
	local btnW1 = math.floor(toolbarUsable / 4)
	local btnW2 = btnW1
	local btnW3 = btnW1
	local btnW4 = toolbarUsable - btnW1 - btnW2 - btnW3

	local presetBtn = CreateFrame("Button", nil, actionToolbar, "UIPanelButtonTemplate")
	presetBtn:SetSize(btnW1, 24)
	presetBtn:SetPoint("LEFT", actionToolbar, "LEFT", 0, 0)
	presetBtn:SetText(L("BTN_PRESETS"))
	if presetBtn:GetFontString() then
		presetBtn:GetFontString():SetWordWrap(false)
	end
	presetBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PRESETS"))
			return
		end
		ns:TriggerCallback("BAGCHECK_TUTORIAL_EVENT", "OPEN_PRESET")
		TogglePresetPopover()
	end)
	AttachTooltip(presetBtn, "TT_PRESETS", "ANCHOR_TOP")
	f.presetBtn = presetBtn

	local tplBtn = CreateFrame("Button", nil, actionToolbar, "UIPanelButtonTemplate")
	tplBtn:SetSize(btnW2, 24)
	tplBtn:SetPoint("LEFT", presetBtn, "RIGHT", toolbarGap, 0)
	tplBtn:SetText(L("BTN_TEMPLATES"))
	if tplBtn:GetFontString() then
		tplBtn:GetFontString():SetWordWrap(false)
	end
	tplBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_TEMPLATES"))
			return
		end
		ToggleTemplatePopover()
	end)
	AttachTooltip(tplBtn, "TT_TEMPLATES", "ANCHOR_TOP")
	f.tplBtn = tplBtn

	local optBtn = CreateFrame("Button", nil, actionToolbar, "UIPanelButtonTemplate")
	optBtn:SetSize(btnW3, 24)
	optBtn:SetPoint("LEFT", tplBtn, "RIGHT", toolbarGap, 0)
	optBtn:SetText(L("BTN_OPTIONS"))
	if optBtn:GetFontString() then
		optBtn:GetFontString():SetWordWrap(false)
	end
	optBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_OPTIONS"))
			return
		end
		ns:TriggerCallback("BAGCHECK_TUTORIAL_EVENT", "OPEN_OPTIONS")
		if ns.Options and ns.Options.Open then
			ns.Options.Open()
		end
	end)
	AttachTooltip(optBtn, "TT_OPTIONS", "ANCHOR_TOP")
	f.optBtn = optBtn

	local helpBtn = CreateFrame("Button", nil, actionToolbar, "UIPanelButtonTemplate")
	helpBtn:SetSize(btnW4, 24)
	helpBtn:SetPoint("LEFT", optBtn, "RIGHT", toolbarGap, 0)
	helpBtn:SetText("? " .. L("BTN_GUIDE"))
	if helpBtn:GetFontString() then
		helpBtn:GetFontString():SetWordWrap(false)
	end
	helpBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_TUTORIAL"))
			return
		end
		if ns.Tutorial and ns.Tutorial.Toggle then
			ns.Tutorial.Toggle()
		end
	end)
	AttachTooltip(helpBtn, "TT_GUIDE", "ANCHOR_TOP")
	f.helpBtn = helpBtn

	-- Row 3: Search bar + live autocomplete
	local addBar = CreateFrame("Frame", nil, f)
	addBar:SetSize(contentWidth, 24)
	addBar:SetPoint("TOPLEFT", actionToolbar, "BOTTOMLEFT", 0, -8)
	f.addBar = addBar

	local qtyInput = CreateFrame("EditBox", nil, addBar, "InputBoxTemplate")
	qtyInput:SetSize(44, 20)
	qtyInput:SetPoint("RIGHT", addBar, "RIGHT", -2, 0)
	qtyInput:SetAutoFocus(false)
	qtyInput:SetNumeric(true)
	qtyInput:SetMaxLetters(4)
	qtyInput:SetText("10")
	qtyInput:SetScript("OnEnterPressed", SubmitAddItem)
	qtyInput:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	AttachTooltip(qtyInput, "TT_QTY_INPUT", "ANCHOR_TOP")
	f.qtyInput = qtyInput

	local qtyLabel = addBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	qtyLabel:SetPoint("RIGHT", qtyInput, "LEFT", -4, 0)
	qtyLabel:SetText("x")
	f.qtyLabel = qtyLabel

	local itemInput = CreateFrame("EditBox", nil, addBar, "InputBoxTemplate")
	itemInput:SetSize(210, 20)
	itemInput:SetPoint("LEFT", addBar, "LEFT", 4, 0)
	itemInput:SetPoint("RIGHT", qtyLabel, "LEFT", -6, 0)
	itemInput:SetAutoFocus(false)
	itemInput:SetScript("OnEnterPressed", function()
		local rawItem = itemInput:GetText() or ""
		if autocompleteFrame and autocompleteFrame:IsShown() and not ns.Compat.GetItemIDFromInput(rawItem) then
			if ns.Compat.InCombat() then
				ns:Print(L("COMBAT_EDIT_LIST"))
				HideAutocomplete()
				return
			end
			for i = 1, #suggestionPool do
				local btn = suggestionPool[i]
				if btn and btn:IsShown() and btn.itemID then
					local qty = math.max(1, math.floor(tonumber(mainFrame.qtyInput and mainFrame.qtyInput:GetText()) or 1))
					if ns.Profiles then
						local ok, err = ns.Profiles.SetItem(btn.itemID, qty)
						if ok then
							ClearItemInput()
						elseif err then
							ns:Print(err)
						end
					end
					return
				end
			end
		end
		SubmitAddItem()
	end)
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
			C_Timer.After(0.25, function()
				if autocompleteFrame and autocompleteFrame:IsMouseOver() then
					return
				end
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
	itemPlaceholder:SetPoint("RIGHT", itemInput, "RIGHT", -4, 0)
	itemPlaceholder:SetJustifyH("LEFT")
	itemPlaceholder:SetWordWrap(false)
	itemPlaceholder:SetText(L("SEARCH_PLACEHOLDER"))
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

	-- Row 4: Scrollable checklist + Actionable Empty State
	local scrollFrame = CreateFrame("ScrollFrame", "BagCheckScrollFrame", f, "UIPanelScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", addBar, "BOTTOMLEFT", 0, -10)
	scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", contentRight - 22, contentBottom + 44)
	scrollFrame:EnableMouse(true)
	AttachDropHandlers(scrollFrame)
	f.scrollFrame = scrollFrame

	local scrollChildWidth = contentWidth - 24
	local scrollChild = CreateFrame("Frame", nil, scrollFrame)
	scrollChild:SetSize(scrollChildWidth, 1)
	scrollChild:EnableMouse(true)
	AttachDropHandlers(scrollChild)
	scrollFrame:SetScrollChild(scrollChild)
	f.scrollChild = scrollChild

	local emptyStateFrame = CreateFrame("Frame", nil, scrollFrame)
	emptyStateFrame:SetSize(math.min(324, contentWidth - 40), 152)
	emptyStateFrame:SetPoint("CENTER", scrollFrame, "CENTER", 0, 0)
	emptyStateFrame:EnableMouse(true)
	AttachDropHandlers(emptyStateFrame)
	emptyStateFrame:Hide()
	f.emptyStateFrame = emptyStateFrame

	local emptyTitle = emptyStateFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	emptyTitle:SetPoint("TOP", emptyStateFrame, "TOP", 0, -10)
	emptyTitle:SetWidth(300)
	emptyTitle:SetJustifyH("CENTER")
	emptyTitle:SetText(L("EMPTY_TITLE"))
	f.emptyTitle = emptyTitle

	local emptySubtitle = emptyStateFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	emptySubtitle:SetPoint("TOP", emptyTitle, "BOTTOM", 0, -8)
	emptySubtitle:SetWidth(300)
	emptySubtitle:SetJustifyH("CENTER")
	emptySubtitle:SetWordWrap(true)
	if emptySubtitle.SetSpacing then
		emptySubtitle:SetSpacing(2)
	end
	emptySubtitle:SetText(L("EMPTY_SUBTITLE"))
	f.emptySubtitle = emptySubtitle

	local emptyPresetBtn = CreateFrame("Button", nil, emptyStateFrame, "UIPanelButtonTemplate")
	emptyPresetBtn:SetSize(220, 24)
	emptyPresetBtn:SetPoint("TOP", emptySubtitle, "BOTTOM", 0, -14)
	emptyPresetBtn:SetText(L("EMPTY_CTA_PRESET"))
	if emptyPresetBtn:GetFontString() then
		emptyPresetBtn:GetFontString():SetWordWrap(false)
	end
	emptyPresetBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_PRESETS"))
			return
		end
		ns:TriggerCallback("BAGCHECK_TUTORIAL_EVENT", "OPEN_PRESET")
		TogglePresetPopover()
	end)
	f.emptyPresetBtn = emptyPresetBtn

	local emptyGuideBtn = CreateFrame("Button", nil, emptyStateFrame, "UIPanelButtonTemplate")
	emptyGuideBtn:SetSize(220, 24)
	emptyGuideBtn:SetPoint("TOP", emptyPresetBtn, "BOTTOM", 0, -8)
	emptyGuideBtn:SetText(L("EMPTY_CTA_GUIDE"))
	if emptyGuideBtn:GetFontString() then
		emptyGuideBtn:GetFontString():SetWordWrap(false)
	end
	emptyGuideBtn:SetScript("OnClick", function()
		if ns.Compat.InCombat() then
			ns:Print(L("COMBAT_TUTORIAL"))
			return
		end
		if ns.Tutorial and ns.Tutorial.Start then
			ns.Tutorial.Start(1)
		end
	end)
	f.emptyGuideBtn = emptyGuideBtn

	-- Row 5: Contextual Footer (Merchant / Bank / AH / Status)
	local footer = CreateFrame("Frame", nil, f)
	footer:SetSize(contentWidth, 38)
	footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", contentLeft, contentBottom)
	f.footer = footer

	local statusText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", footer, "LEFT", 0, 0)
	statusText:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
	statusText:SetJustifyH("CENTER")
	f.statusText = statusText

	local actionBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	actionBtn:SetSize(math.max(268, contentWidth - 150), 26)
	actionBtn:SetPoint("CENTER", footer, "CENTER", 0, 0)
	if actionBtn:GetFontString() then
		actionBtn:GetFontString():SetWordWrap(false)
	end
	actionBtn:Hide()

	local cancelActionBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	cancelActionBtn:SetSize(26, 26)
	cancelActionBtn:SetPoint("LEFT", actionBtn, "RIGHT", 4, 0)
	cancelActionBtn:SetText("X")
	cancelActionBtn:Hide()
	cancelActionBtn:SetScript("OnClick", function()
		if ns.Auction and ns.Auction.IsScanning and ns.Auction.IsScanning() then
			ns.Auction.CancelScan()
		end
	end)
	f.cancelActionBtn = cancelActionBtn

	local indexAHBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
	indexAHBtn:SetSize(140, 26)
	indexAHBtn:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
	indexAHBtn:SetText(L("BTN_LEARN_AH"))
	if indexAHBtn:GetFontString() then
		indexAHBtn:GetFontString():SetWordWrap(false)
	end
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
		GameTooltip:AddLine(L("TT_LEARN_AH_TITLE"))
		GameTooltip:AddLine(L("TT_LEARN_AH_BODY"), 0.85, 0.85, 0.85, true)
		GameTooltip:AddLine(L("TT_LEARN_AH_NOTE"), 0.75, 0.85, 0.95, true)
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine(L("TT_LEARN_AH_CACHED"), tostring(cached), 0.7, 0.9, 1, 1, 1, 1)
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
			if ns.Auction.IsScanning and ns.Auction.IsScanning() then
				ns.Auction.CancelScan()
			elseif ns.Auction.ScanMissing then
				ns.Auction.ScanMissing()
			end
		end
	end)
	actionBtn:SetScript("OnEnter", function(self)
		if not GameTooltip then
			return
		end
		if ns.Restock and ns.Restock.isMerchantOpen then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local preview = ns.Restock.GetMerchantRestockPreview()
			GameTooltip:AddLine(L("TT_MERCHANT_TITLE"))
			for _, e in ipairs(preview.entries) do
				GameTooltip:AddDoubleLine(
					string.format("%s x%d", tostring(e.name), e.unitsBought),
					ns.Compat.FormatMoney(e.cost),
					1, 1, 1, 1, 0.85, 0.2
				)
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine(L("TT_MERCHANT_TOTAL"), ns.Compat.FormatMoney(preview.totalCost), 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:Show()
		elseif ns.Restock and ns.Restock.isBankOpen then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local preview = ns.Restock.GetBankRestockPreview()
			GameTooltip:AddLine(L("TT_BANK_TITLE"))
			for _, e in ipairs(preview.entries) do
				GameTooltip:AddLine(string.format("%s x%d", tostring(e.name), e.toMove), 1, 1, 1)
			end
			GameTooltip:Show()
		elseif ns.Auction and ns.Auction.isOpen then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(L("TT_CHECK_AH_TITLE"))
			GameTooltip:AddLine(L("TT_CHECK_AH_BODY"), 0.85, 0.85, 0.85, true)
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

	if not chatLinkHooked and hooksecurefunc and ChatEdit_InsertLink then
		chatLinkHooked = true
		hooksecurefunc("ChatEdit_InsertLink", function(text)
			if mainFrame and mainFrame:IsShown() and mainFrame.itemInput and mainFrame.itemInput:HasFocus() then
				local id = ns.Compat.GetItemIDFromInput(text)
				if id then
					suppressAutocomplete = true
					mainFrame.itemInput:SetText(tostring(id))
					suppressAutocomplete = false
					if ns.Compat.InCombat() then
						ns:Print(L("COMBAT_EDIT_LIST"))
						HideAutocomplete()
					elseif ns.Profiles then
						local ok, err = ns.Profiles.SetItem(id, GetInputQty())
						if ok then
							ClearItemInput()
						else
							if err then
								ns:Print(err)
							end
							HideAutocomplete()
						end
					else
						HideAutocomplete()
					end
				end
			end
		end)
	end
end

function UI.Refresh()
	if not (mainFrame and mainFrame:IsShown()) then
		RefreshBuyPopup()
		return
	end
	if not ns.Profiles then
		RefreshBuyPopup()
		return
	end

	local inCombat = ns.Compat.InCombat()
	local summary = ns.Profiles.EvaluateChecklist()
	activeSummary = summary

	if inCombat then
		HideAutocomplete()
	end

	-- 1. Header status badges
	local durColor = summary.durabilityOk and "|cff44ee44" or "|cffff5555"
	mainFrame.durBadge.text:SetText(LFormat("BADGE_DURABILITY", durColor, summary.durabilityPct or 0))

	local bagColor = summary.freeSlotsOk and "|cff44ee44" or "|cffffaa33"
	mainFrame.bagBadge.text:SetText(LFormat("BADGE_BAGS", bagColor, summary.freeSlots or 0))

	local contentWidth = mainFrame.contentWidth or (mainFrame.statusStrip and mainFrame.statusStrip:GetWidth()) or (FRAME_WIDTH - 24)
	local gap = 6
	if summary.checkWeaponEnchant then
		local we = summary.weaponEnchant
		local hasEnchant = (we and we.anyActive) or summary.hasWeaponEnchant or (summary.checkWeaponEnchant and summary.weaponEnchantOk) or false
		local mins = summary.weaponEnchantMinutes
		if not mins and we then
			if we.hasMainHand and (we.mainHandMinutes or 0) > 0 then
				mins = we.mainHandMinutes
			elseif we.hasOffHand and (we.offHandMinutes or 0) > 0 then
				mins = we.offHandMinutes
			else
				mins = math.max(we.mainHandMinutes or 0, we.offHandMinutes or 0)
			end
		end
		mins = mins or 0

		if hasEnchant then
			mainFrame.weaponBadge.text:SetText(LFormat("BADGE_WEAPON_ACTIVE", mins))
		else
			mainFrame.weaponBadge.text:SetText(L("BADGE_WEAPON_NONE"))
		end

		local usable = contentWidth - (gap * 2)
		local durW = math.floor(usable * 0.32)
		local bagW = math.floor(usable * 0.29)
		local weaponW = usable - durW - bagW
		mainFrame.durBadge:SetWidth(durW)
		mainFrame.bagBadge:SetWidth(bagW)
		mainFrame.weaponBadge:SetWidth(weaponW)
		mainFrame.weaponBadge:Show()
	else
		mainFrame.weaponBadge:Hide()
		local usable = contentWidth - gap
		local durW = math.floor(usable / 2)
		local bagW = usable - durW
		mainFrame.durBadge:SetWidth(durW)
		mainFrame.bagBadge:SetWidth(bagW)
	end

	-- 2. Profile & toolbar action states
	mainFrame.profileNameText:SetText(L("PROFILE_LABEL") .. " |cffffffff" .. tostring(summary.profileName) .. "|r")
	mainFrame.newProfileBtn:SetEnabled(not inCombat)
	mainFrame.delProfileBtn:SetEnabled((not inCombat) and (#ns.Profiles.ListProfileNames() > 1))
	mainFrame.presetBtn:SetEnabled(not inCombat)
	mainFrame.tplBtn:SetEnabled(not inCombat)
	if mainFrame.qtyInput then
		mainFrame.qtyInput:SetEnabled(not inCombat)
	end

	-- 3. Checklist rows or Empty State
	local items = summary.items
	if #items == 0 then
		mainFrame.emptyStateFrame:Show()
		if mainFrame.emptyPresetBtn then
			mainFrame.emptyPresetBtn:SetEnabled(not inCombat)
		end
	else
		mainFrame.emptyStateFrame:Hide()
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
		row.mailCount = tonumber(data.mailCount) or 0
		row.bagCount = tonumber(data.bagCount) or 0
		row.inMail = data.inMail and true or false
		row.buyState = nil
		row.pendingInfo = nil
		row.iconBtn.texture:SetTexture(data.icon or 134400)

		local qr, qg, qb = GetQualityColor(data.quality or 1)
		SetSolidColor(row.iconBtn.border, qr, qg, qb, 1)

		row.nameText:SetText(data.name)

		local target = math.max(1, data.target or 1)
		local bagCount = row.bagCount
		local mailCount = row.mailCount
		row.progressBar:SetMinMaxValues(0, target)

		local colorPrefix = "|cff44ee44"
		if row.inMail then
			local covered = bagCount + mailCount
			row.progressBar:SetValue(covered > 0 and math.min(target, covered) or target)
			colorPrefix = "|cff55ddff"
			row.progressBar:SetStatusBarColor(0.25, 0.72, 0.95)
		elseif bagCount == 0 or data.status == "missing" then
			row.progressBar:SetValue(math.min(bagCount, target))
			colorPrefix = "|cffff5555"
			row.progressBar:SetStatusBarColor(0.90, 0.25, 0.25)
		elseif data.status == "low" then
			row.progressBar:SetValue(math.min(bagCount, target))
			colorPrefix = "|cffffcc33"
			row.progressBar:SetStatusBarColor(0.95, 0.72, 0.20)
		else
			row.progressBar:SetValue(math.min(bagCount, target))
			row.progressBar:SetStatusBarColor(0.25, 0.85, 0.30)
		end

		local countStr = string.format("%s%d/%d|r", colorPrefix, bagCount, data.target)
		if data.missing > 0 and data.bankCount > 0 then
			countStr = countStr .. string.format(" |cff88ccff(B:%d)|r", data.bankCount)
		end
		if mailCount > 0 then
			countStr = countStr .. " |cff55ddff" .. LFormat("MAIL_TAG", mailCount) .. "|r"
		end
		row.countText:SetText(countStr)

		-- Always keep -, +, x visible and enabled out of combat
		row.minusBtn:Show()
		row.plusBtn:Show()
		row.removeBtn:Show()
		row.minusBtn:SetEnabled(not inCombat)
		row.plusBtn:SetEnabled(not inCombat)
		row.removeBtn:SetEnabled(not inCombat)

		local isAHMode = ns.Auction and ns.Auction.isOpen and (data.missing > 0 or row.inMail)
		if isAHMode then
			row.ahBuyBtn:Show()
			row.ahPriceText:Show()

			local res = ns.Auction.GetResult and ns.Auction.GetResult(data.itemID)
			local buyState, pendingInfo
			if ns.Auction.GetRowBuyState then
				buyState, pendingInfo = ns.Auction.GetRowBuyState(data.itemID, data)
			else
				local pending = ns.Auction.GetPendingPurchase and ns.Auction.GetPendingPurchase()
				if row.inMail then
					buyState = "in_mail"
				elseif pending and pending.itemID == data.itemID then
					pendingInfo = pending
					if pending.state == "quoting" or pending.state == "confirming" then
						buyState = pending.state
					elseif pending.state == "needs_confirm" then
						buyState = "needs_confirm"
					elseif pending.state == "ready" then
						buyState = "ready_1click"
					end
				elseif not res then
					buyState = "not_scanned"
				elseif not res.bestUnitPrice or not res.offers or #res.offers == 0 then
					buyState = "no_stock"
				elseif res.overpriced then
					buyState = "overpriced"
				else
					buyState = "buy"
				end
			end

			row.buyState = buyState
			row.pendingInfo = pendingInfo

			if buyState == "in_mail" then
				row.ahBuyBtn:SetText(L("BTN_IN_MAIL"))
				row.ahBuyBtn:SetEnabled(false)
			elseif buyState == "not_scanned" or buyState == "no_stock" or buyState == "quoting" or buyState == "confirming" then
				row.ahBuyBtn:SetText(L("BTN_BUY"))
				row.ahBuyBtn:SetEnabled(false)
			elseif buyState == "buy" or buyState == "overpriced" or buyState == "ready_1click" or buyState == "needs_confirm" then
				row.ahBuyBtn:SetText(L("BTN_BUY"))
				row.ahBuyBtn:SetEnabled(not inCombat)
			else
				row.ahBuyBtn:SetText(L("BTN_BUY"))
				row.ahBuyBtn:SetEnabled(false)
			end

			if buyState == "in_mail" or not res then
				row.ahPriceText:SetText("")
			elseif not res.bestUnitPrice then
				row.ahPriceText:SetText("|cff888888" .. L("AH_NO_STOCK") .. "|r")
			else
				local priceStr = ns.Compat.FormatMoney(res.bestUnitPrice)
				if res.overVendor then
					row.ahPriceText:SetText("|cffff8833" .. priceStr .. " (" .. L("AH_OVER_VENDOR_SHORT") .. ")|r")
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
			end

			row.countText:ClearAllPoints()
			if (row.ahPriceText:GetText() or "") ~= "" then
				row.countText:SetPoint("RIGHT", row.ahPriceText, "LEFT", -6, 0)
			else
				row.countText:SetPoint("RIGHT", row.ahBuyBtn, "LEFT", -6, 0)
			end
		else
			row.ahBuyBtn:Hide()
			row.ahPriceText:Hide()
			row.ahPriceText:SetText("")
			row.countText:ClearAllPoints()
			row.countText:SetPoint("RIGHT", row.minusBtn, "LEFT", -6, 0)
		end
		row:Show()
	end

	for i = #items + 1, #rowPool do
		rowPool[i].itemID = nil
		rowPool[i].buyState = nil
		rowPool[i].pendingInfo = nil
		rowPool[i]:Hide()
	end

	mainFrame.scrollChild:SetHeight(math.max(1, #items * (ROW_HEIGHT + ROW_SPACING)))

	-- 4. Contextual footer
	mainFrame.cancelActionBtn:Hide()
	mainFrame.indexAHBtn:Hide()
	mainFrame.actionBtn:SetWidth(math.min(320, contentWidth - 40))
	mainFrame.actionBtn:ClearAllPoints()
	mainFrame.actionBtn:SetPoint("CENTER", mainFrame.footer, "CENTER", 0, 0)

	if inCombat then
		mainFrame.actionBtn:Hide()
		mainFrame.statusText:SetText("|cffff6666" .. L("COMBAT_READONLY") .. "|r")
		mainFrame.statusText:Show()
		RefreshBuyPopup()
		if ns.Tutorial and ns.Tutorial.RefreshLayout then
			ns.Tutorial.RefreshLayout()
		end
		return
	end

	if ns.Restock and ns.Restock.isMerchantOpen then
		local preview = ns.Restock.GetMerchantRestockPreview()
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		mainFrame.actionBtn:SetText(LFormat("BTN_MERCHANT_BUY", preview.totalItems))
		mainFrame.actionBtn:SetEnabled(preview.totalItems > 0)
	elseif ns.Restock and ns.Restock.isBankOpen then
		local preview = ns.Restock.GetBankRestockPreview()
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		mainFrame.actionBtn:SetText(LFormat("BTN_BANK_WITHDRAW", preview.totalItems))
		mainFrame.actionBtn:SetEnabled(preview.totalItems > 0)
	elseif ns.Auction and ns.Auction.isOpen then
		mainFrame.statusText:Hide()
		mainFrame.actionBtn:Show()
		local isIndexing = ns.ItemCatalog and ns.ItemCatalog.IsIndexingAH and ns.ItemCatalog.IsIndexingAH()
		local isScanning = ns.Auction.IsScanning and ns.Auction.IsScanning()
		local ahMissing = summary.ahMissingTotal
		if ahMissing == nil then
			ahMissing = summary.missingTotal or 0
		end
		local learnW = 140
		local scanW = math.max(220, contentWidth - learnW - 8)
		if isScanning then
			local idx, total = ns.Auction.GetScanProgress()
			mainFrame.actionBtn:SetText(LFormat("BTN_AH_SCANNING", idx, total))
			mainFrame.actionBtn:SetEnabled(true)
		elseif isIndexing then
			local _, cached = ns.ItemCatalog.GetIndexStatus()
			mainFrame.actionBtn:SetWidth(scanW)
			mainFrame.actionBtn:ClearAllPoints()
			mainFrame.actionBtn:SetPoint("LEFT", mainFrame.footer, "LEFT", 0, 0)
			mainFrame.actionBtn:SetText(LFormat("BTN_AH_SCAN_MISSING", ahMissing))
			mainFrame.actionBtn:SetEnabled(false)
			mainFrame.indexAHBtn:SetWidth(learnW)
			mainFrame.indexAHBtn:SetText(LFormat("BTN_LEARN_AH_PROGRESS", cached or 0))
			mainFrame.indexAHBtn:Show()
		else
			mainFrame.actionBtn:SetWidth(scanW)
			mainFrame.actionBtn:ClearAllPoints()
			mainFrame.actionBtn:SetPoint("LEFT", mainFrame.footer, "LEFT", 0, 0)
			mainFrame.actionBtn:SetText(LFormat("BTN_AH_SCAN_MISSING", ahMissing))
			mainFrame.actionBtn:SetEnabled(ahMissing > 0)
			mainFrame.indexAHBtn:SetWidth(learnW)
			mainFrame.indexAHBtn:SetText(L("BTN_LEARN_AH"))
			mainFrame.indexAHBtn:Show()
		end
	else
		mainFrame.actionBtn:Hide()
		mainFrame.statusText:Show()
		local ahMissingOrTotal = (summary.ahMissingTotal ~= nil) and summary.ahMissingTotal or (summary.missingTotal or 0)
		if summary.totalCount == 0 then
			mainFrame.statusText:SetText("|cffaaaaaa" .. L("FOOTER_EMPTY") .. "|r")
		elseif ahMissingOrTotal == 0 and (summary.mailPendingTotal or 0) > 0 then
			mainFrame.statusText:SetText("|cff55ddff" .. LFormat("FOOTER_IN_MAIL", summary.mailPendingTotal) .. "|r")
		elseif summary.allReady then
			mainFrame.statusText:SetText("|cff44ee44" .. L("FOOTER_ALL_READY") .. "|r")
		elseif summary.missingTotal == 0 then
			mainFrame.statusText:SetText("|cffffaa33" .. L("FOOTER_ITEMS_OK_CHECK_STATUS") .. "|r")
		else
			mainFrame.statusText:SetText("|cffffaa33" .. LFormat("FOOTER_MISSING", summary.missingTotal, summary.readyCount, summary.totalCount) .. "|r")
		end
	end

	RefreshBuyPopup()

	if ns.Tutorial and ns.Tutorial.RefreshLayout then
		ns.Tutorial.RefreshLayout()
	end
end

local function ApplyLocale()
	if StaticPopupDialogs and StaticPopupDialogs["BAGCHECK_NEW_PROFILE"] then
		StaticPopupDialogs["BAGCHECK_NEW_PROFILE"].text = L("POPUP_NEW_PROFILE")
	end

	if mainFrame then
		if mainFrame.titleText then
			mainFrame.titleText:SetText(GetWindowTitleText())
		end
		if mainFrame.presetBtn then
			mainFrame.presetBtn:SetText(L("BTN_PRESETS"))
		end
		if mainFrame.tplBtn then
			mainFrame.tplBtn:SetText(L("BTN_TEMPLATES"))
		end
		if mainFrame.optBtn then
			mainFrame.optBtn:SetText(L("BTN_OPTIONS"))
		end
		if mainFrame.helpBtn then
			mainFrame.helpBtn:SetText("? " .. L("BTN_GUIDE"))
		end
		if mainFrame.itemPlaceholder then
			mainFrame.itemPlaceholder:SetText(L("SEARCH_PLACEHOLDER"))
		end
		if mainFrame.emptyTitle then
			mainFrame.emptyTitle:SetText(L("EMPTY_TITLE"))
		end
		if mainFrame.emptySubtitle then
			mainFrame.emptySubtitle:SetText(L("EMPTY_SUBTITLE"))
		end
		if mainFrame.emptyPresetBtn then
			mainFrame.emptyPresetBtn:SetText(L("EMPTY_CTA_PRESET"))
		end
		if mainFrame.emptyGuideBtn then
			mainFrame.emptyGuideBtn:SetText(L("EMPTY_CTA_GUIDE"))
		end
		if mainFrame.indexAHBtn and not (ns.ItemCatalog and ns.ItemCatalog.IsIndexingAH and ns.ItemCatalog.IsIndexingAH()) then
			mainFrame.indexAHBtn:SetText(L("BTN_LEARN_AH"))
		end
		if autocompleteFrame and autocompleteFrame:IsShown() and mainFrame.itemInput then
			UpdateAutocomplete(mainFrame.itemInput:GetText(), true)
		end
	end

	if templatePopover then
		RefreshTemplatePopover()
	end

	if presetPopover then
		RefreshPresetPopover()
	end

	RefreshBuyPopup()
	UI.Refresh()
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

function UI.GetActivePopover()
	if presetPopover and presetPopover:IsShown() then
		return presetPopover
	end
	if templatePopover and templatePopover:IsShown() then
		return templatePopover
	end
	return nil
end

function UI.GetMainFrame(ensureCreated)
	if ensureCreated and not mainFrame then
		BuildMainFrame()
	end
	return mainFrame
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

ns:RegisterCallback("BAGCHECK_READY", function()
	BuildMainFrame()
	ApplyLocale()
	if ns.charDB and ns.charDB.window and ns.charDB.window.shown then
		mainFrame:Show()
	end
end)

ns:RegisterCallback("BAGCHECK_DATA_CHANGED", QueueRefresh)
ns:RegisterCallback("BAGCHECK_STATE_UPDATED", QueueRefresh)
ns:RegisterCallback("BAGCHECK_AH_UPDATED", QueueRefresh)
ns:RegisterCallback("BAGCHECK_LOCALE_CHANGED", function()
	ApplyLocale()
end)

ns:RegisterCallback("BAGCHECK_AH_OPENED", function()
	if ns.db and ns.db.autoOpenAtAH and not (ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat()) then
		if not (mainFrame and mainFrame:IsShown()) then
			UI.Show()
			if mainFrame and mainFrame:IsShown() then
				autoOpenedByAH = true
			end
		end
	end
end)

ns:RegisterCallback("BAGCHECK_AH_CLOSED", function()
	CloseBuyPopup(true)
	if autoOpenedByAH and mainFrame and mainFrame:IsShown() and not (ns.Compat and ns.Compat.InCombat and ns.Compat.InCombat()) then
		UI.Hide()
	end
	autoOpenedByAH = false
end)

local uiEventFrame = CreateFrame("Frame")
if uiEventFrame and uiEventFrame.RegisterEvent then
	pcall(uiEventFrame.RegisterEvent, uiEventFrame, "PLAYER_REGEN_DISABLED")
	uiEventFrame:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" then
			CloseBuyPopup(true)
		end
	end)
end
