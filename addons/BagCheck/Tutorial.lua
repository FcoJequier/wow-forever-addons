local addonName, ns = ...

local Tutorial = {}
ns.Tutorial = Tutorial

local CARD_WIDTH = 296
local CARD_MIN_HEIGHT = 190
local CARD_MARGIN_X = 14
local CONTENT_WIDTH = CARD_WIDTH - (CARD_MARGIN_X * 2)
local TIP_INNER_PADDING_X = 10
local TIP_TEXT_WIDTH = CONTENT_WIDTH - (TIP_INNER_PADDING_X * 2)
local PULSE_INTERVAL = 0.03
local HALO_OUTSET = 6
local BORDER_THICKNESS = 3
local ARROW_SIZE = 24
local ARROW_GAP = 8
local ARROW_TEXTURE = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"

local cardFrame = nil
local haloFrame = nil
local highlightFrame = nil
local currentStep = 1
local triedSteps = {}
local pulseElapsed = 0
local pulseTime = 0
local autoStartQueued = false
local deferredRefreshQueued = false

local hookedMainFrames = setmetatable({}, { __mode = "k" })
local hookedPopovers = setmetatable({}, { __mode = "k" })

local function L(key)
	if ns.L then
		return ns.L[key]
	end
	if ns.Locale and ns.Locale.T then
		return ns.Locale.T(key)
	end
	return tostring(key)
end

local function FormatL(key, ...)
	if ns.Locale and ns.Locale.Format then
		return ns.Locale.Format(key, ...)
	end
	local pattern = L(key)
	local ok, formatted = pcall(string.format, pattern, ...)
	if ok and type(formatted) == "string" then
		return formatted
	end
	return pattern
end

local function IsInCombat()
	if ns.Compat and ns.Compat.InCombat then
		return ns.Compat.InCombat() and true or false
	end
	if InCombatLockdown then
		return InCombatLockdown() and true or false
	end
	return false
end

local function PrintMessage(msg)
	if ns.Print then
		ns:Print(msg)
		return
	end
	local title = (ns.L and ns.L["ADDON_NAME"]) or "BagCheck"
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[" .. tostring(title) .. "]|r " .. tostring(msg))
	elseif print then
		print("[" .. tostring(title) .. "] " .. tostring(msg))
	end
end

local function SetSolidColor(tex, r, g, b, a)
	if not tex then
		return
	end
	if tex.SetColorTexture then
		tex:SetColorTexture(r, g, b, a or 1)
	elseif tex.SetTexture then
		tex:SetTexture(r, g, b, a or 1)
	end
end

local function ResolveMainFrame(buildIfMissing)
	if ns.UI and ns.UI.GetMainFrame then
		return ns.UI.GetMainFrame(buildIfMissing and true or false)
	end
	if buildIfMissing and ns.UI and ns.UI.Show then
		ns.UI.Show()
	end
	if _G and _G["BagCheckFrame"] then
		return _G["BagCheckFrame"]
	end
	return nil
end

local STEPS = {
	{
		targetKey = "mainFrame",
		titleKey = "TUT_STEP1_TITLE",
		bodyKey = "TUT_STEP1_BODY",
		tipKey = "TUT_STEP1_TIP",
	},
	{
		targetKey = "presetBtn",
		actionKey = "OPEN_PRESET",
		titleKey = "TUT_STEP2_TITLE",
		bodyKey = "TUT_STEP2_BODY",
		tipKey = "TUT_STEP2_TIP",
	},
	{
		targetKey = "addBar",
		actionKey = "SEARCH_TYPED",
		titleKey = "TUT_STEP3_TITLE",
		bodyKey = "TUT_STEP3_BODY",
		tipKey = "TUT_STEP3_TIP",
	},
	{
		targetKey = "ahOrFooter",
		actionKey = "AH_UPDATED",
		titleKey = "TUT_STEP4_TITLE",
		bodyKey = "TUT_STEP4_BODY",
		tip = function()
			local cached = tonumber(ns.ItemCatalog and ns.ItemCatalog.GetCacheCount and ns.ItemCatalog.GetCacheCount()) or 0
			local isOpen = ns.Auction and ns.Auction.isOpen and true or false
			local tipKey = isOpen and "TUT_STEP4_TIP_OPEN" or "TUT_STEP4_TIP_CLOSED"
			return FormatL(tipKey, cached)
		end,
	},
	{
		targetKey = "scrollFrame",
		actionKey = "ITEM_ADDED",
		titleKey = "TUT_STEP5_TITLE",
		bodyKey = "TUT_STEP5_BODY",
		tipKey = "TUT_STEP5_TIP",
	},
	{
		targetKey = "actionToolbar",
		actionKey = "OPEN_OPTIONS",
		titleKey = "TUT_STEP6_TITLE",
		bodyKey = "TUT_STEP6_BODY",
		tipKey = "TUT_STEP6_TIP",
	},
}

local function ResolveStepTarget(mf, step)
	if not (mf and step) then
		return nil
	end
	local key = step.targetKey
	if key == "mainFrame" then
		return mf
	elseif key == "presetBtn" then
		return mf.presetBtn
	elseif key == "addBar" then
		return mf.addBar or mf.itemInput
	elseif key == "ahOrFooter" then
		if mf.footer then
			return mf.footer
		end
		local stParent = mf.statusText and mf.statusText.GetParent and mf.statusText:GetParent()
		if stParent and stParent ~= mf then
			return stParent
		end
		return mf.actionBtn
	elseif key == "scrollFrame" then
		if mf.scrollFrame then
			return mf.scrollFrame
		end
		local scParent = mf.scrollChild and mf.scrollChild.GetParent and mf.scrollChild:GetParent()
		if scParent and scParent ~= mf then
			return scParent
		end
		return _G and _G["BagCheckScrollFrame"] or nil
	elseif key == "actionToolbar" then
		if mf.actionToolbar and mf.actionToolbar.IsShown and mf.actionToolbar:IsShown() then
			return mf.actionToolbar
		end
		if mf.profileBar and mf.profileBar.IsShown and mf.profileBar:IsShown() then
			return mf.profileBar
		end
		return mf.actionToolbar or mf.profileBar or mf.optBtn
	end
	return nil
end

local function QueueDeferredRefresh()
	if deferredRefreshQueued or not (C_Timer and C_Timer.After) then
		return
	end
	deferredRefreshQueued = true
	C_Timer.After(0.05, function()
		deferredRefreshQueued = false
		if Tutorial.IsShown() then
			Tutorial.RefreshLayout()
		end
	end)
end

local function HookMainFrame(mf)
	if not mf or hookedMainFrames[mf] then
		return
	end
	hookedMainFrames[mf] = true
	if mf.HookScript then
		mf:HookScript("OnHide", function()
			if Tutorial.IsShown() then
				Tutorial.Stop(false)
			end
		end)
		mf:HookScript("OnDragStop", function()
			if Tutorial.IsShown() then
				Tutorial.RefreshLayout()
			end
		end)
	end
end

local function HookPopover(popover)
	if not popover or hookedPopovers[popover] then
		return
	end
	hookedPopovers[popover] = true
	if popover.HookScript then
		popover:HookScript("OnHide", function()
			if Tutorial.IsShown() then
				Tutorial.RefreshLayout()
				QueueDeferredRefresh()
			end
		end)
	end
end

local function CreateBorderRing(parent, layer, thickness, inset, r, g, b, a)
	local sideInset = inset + thickness
	local textures = {}
	local specs = {
		{ "TOPLEFT", inset, -inset, "TOPRIGHT", -inset, -inset, false, thickness },
		{ "BOTTOMLEFT", inset, inset, "BOTTOMRIGHT", -inset, inset, false, thickness },
		{ "TOPLEFT", inset, -sideInset, "BOTTOMLEFT", inset, sideInset, thickness, false },
		{ "TOPRIGHT", -inset, -sideInset, "BOTTOMRIGHT", -inset, sideInset, thickness, false },
	}
	for _, s in ipairs(specs) do
		local tex = parent:CreateTexture(nil, layer)
		tex:SetPoint(s[1], parent, s[1], s[2], s[3])
		tex:SetPoint(s[4], parent, s[4], s[5], s[6])
		if s[7] then
			tex:SetWidth(s[7])
		end
		if s[8] then
			tex:SetHeight(s[8])
		end
		SetSolidColor(tex, r, g, b, a)
		table.insert(textures, tex)
	end
	return textures
end

local function UpdateHighlightArrow(bounce)
	if not (highlightFrame and highlightFrame.arrowTex) then
		return
	end
	local arrow = highlightFrame.arrowTex
	if not highlightFrame.showArrow then
		arrow:Hide()
		return
	end

	local left = highlightFrame.GetLeft and highlightFrame:GetLeft()
	local flipRight = ((left or 0) < 40)

	arrow:ClearAllPoints()
	if flipRight then
		arrow:SetTexCoord(1, 0, 0, 1)
		arrow:SetPoint("LEFT", highlightFrame, "RIGHT", ARROW_GAP - bounce, 0)
	else
		arrow:SetTexCoord(0, 1, 0, 1)
		arrow:SetPoint("RIGHT", highlightFrame, "LEFT", -ARROW_GAP + bounce, 0)
	end
	arrow:Show()
end

local function ApplyHighlightPulse(t)
	if not highlightFrame then
		return
	end

	local wave = 0.5 + (0.5 * math.sin(t * 4.5))
	local haloAlpha = 0.30 + (0.45 * wave)
	local borderAlpha = 0.82 + (0.18 * wave)
	local fillAlpha = 0.14 + (0.14 * wave)
	local bounce = math.sin(t * 6) * 4

	if haloFrame then
		haloFrame:SetAlpha(haloAlpha)
	end

	if highlightFrame.borderTextures then
		for _, tex in ipairs(highlightFrame.borderTextures) do
			tex:SetAlpha(borderAlpha)
		end
	end

	if highlightFrame.fillTex then
		SetSolidColor(highlightFrame.fillTex, 1.0, 0.84, 0.18, fillAlpha)
	end

	UpdateHighlightArrow(bounce)
end

local function OnHighlightUpdate(self, elapsed)
	pulseElapsed = pulseElapsed + (elapsed or 0)
	if pulseElapsed < PULSE_INTERVAL then
		return
	end
	pulseTime = pulseTime + pulseElapsed
	pulseElapsed = 0

	ApplyHighlightPulse(pulseTime)
end

local function EnsureFrames()
	if not haloFrame then
		local halo = CreateFrame("Frame", nil, UIParent)
		halo:SetFrameStrata("DIALOG")
		halo:SetFrameLevel(48)
		halo:EnableMouse(false)

		local haloFill = halo:CreateTexture(nil, "BACKGROUND")
		haloFill:SetAllPoints(halo)
		SetSolidColor(haloFill, 1.0, 0.80, 0.14, 0.08)
		halo.fillTex = haloFill

		-- Concentric 2px outer glow bands across the 6px halo rim
		CreateBorderRing(halo, "BORDER", 2, 0, 1.0, 0.76, 0.10, 0.28)
		CreateBorderRing(halo, "BORDER", 2, 2, 1.0, 0.80, 0.12, 0.58)
		CreateBorderRing(halo, "BORDER", 2, 4, 1.0, 0.84, 0.16, 0.92)

		halo:SetAlpha(0.52)
		halo:Hide()
		haloFrame = halo
	end

	if not highlightFrame then
		local hf = CreateFrame("Frame", "BagCheckTutorialHighlight", UIParent)
		hf:SetFrameStrata("DIALOG")
		hf:SetFrameLevel(52)
		hf:EnableMouse(false)

		local fillTex = hf:CreateTexture(nil, "BACKGROUND")
		fillTex:SetAllPoints(hf)
		SetSolidColor(fillTex, 1.0, 0.84, 0.18, 0.21)
		hf.fillTex = fillTex

		hf.borderTextures = CreateBorderRing(hf, "ARTWORK", BORDER_THICKNESS, 0, 1.0, 0.85, 0.12, 1.0)

		local arrowTex = hf:CreateTexture(nil, "OVERLAY")
		arrowTex:SetSize(ARROW_SIZE, ARROW_SIZE)
		arrowTex:SetTexture(ARROW_TEXTURE)
		arrowTex:Hide()
		hf.arrowTex = arrowTex
		hf.showArrow = false

		hf:SetScript("OnShow", function(self)
			pulseElapsed = 0
			pulseTime = 0
			ApplyHighlightPulse(0)
			self:SetScript("OnUpdate", OnHighlightUpdate)
		end)
		hf:SetScript("OnHide", function(self)
			self:SetScript("OnUpdate", nil)
			if self.arrowTex then
				self.arrowTex:Hide()
			end
			if haloFrame then
				haloFrame:Hide()
			end
		end)
		hf:Hide()
		highlightFrame = hf
	end

	if not cardFrame then
		local cf = CreateFrame("Frame", "BagCheckTutorialCard", UIParent, "BackdropTemplate")
		cf:SetWidth(CARD_WIDTH)
		cf:SetHeight(CARD_MIN_HEIGHT)
		cf:SetFrameStrata("DIALOG")
		cf:SetFrameLevel(60)
		cf:SetClampedToScreen(true)
		cf:EnableMouse(true)
		if cf.SetBackdrop then
			cf:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true,
				tileSize = 16,
				edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			cf:SetBackdropColor(0.05, 0.06, 0.09, 0.96)
			cf:SetBackdropBorderColor(0.76, 0.60, 0.22, 0.95)
		end
		cf:Hide()

		-- Header row
		local headerTitle = cf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		headerTitle:SetPoint("TOPLEFT", cf, "TOPLEFT", CARD_MARGIN_X, -12)
		headerTitle:SetJustifyH("LEFT")
		headerTitle:SetWordWrap(false)
		headerTitle:SetText(L("TUT_HEADER"))
		cf.headerTitle = headerTitle

		local closeBtn = CreateFrame("Button", nil, cf, "UIPanelCloseButton")
		closeBtn:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -4, -4)
		closeBtn:SetScript("OnClick", function()
			Tutorial.Stop(true)
		end)
		cf.closeBtn = closeBtn

		local stepText = cf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		stepText:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -34, -13)
		stepText:SetPoint("LEFT", headerTitle, "RIGHT", 6, 0)
		stepText:SetJustifyH("RIGHT")
		stepText:SetWordWrap(false)
		cf.stepText = stepText

		-- Progress bar
		local progressBar = CreateFrame("StatusBar", nil, cf)
		progressBar:SetPoint("TOPLEFT", cf, "TOPLEFT", CARD_MARGIN_X, -34)
		progressBar:SetSize(CONTENT_WIDTH, 6)
		progressBar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
		progressBar:SetStatusBarColor(0.24, 0.78, 0.96, 1)
		progressBar:SetMinMaxValues(0, #STEPS)
		progressBar:SetValue(1)

		local barBg = progressBar:CreateTexture(nil, "BACKGROUND")
		barBg:SetAllPoints()
		SetSolidColor(barBg, 0.07, 0.08, 0.12, 0.95)
		cf.progressBar = progressBar

		-- Step title
		local titleText = cf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		titleText:SetPoint("TOPLEFT", progressBar, "BOTTOMLEFT", 0, -10)
		titleText:SetWidth(CONTENT_WIDTH)
		titleText:SetJustifyH("LEFT")
		titleText:SetWordWrap(true)
		cf.titleText = titleText

		-- Step body
		local bodyText = cf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bodyText:SetPoint("TOPLEFT", titleText, "BOTTOMLEFT", 0, -6)
		bodyText:SetWidth(CONTENT_WIDTH)
		bodyText:SetJustifyH("LEFT")
		bodyText:SetWordWrap(true)
		if bodyText.SetSpacing then
			bodyText:SetSpacing(2)
		end
		cf.bodyText = bodyText

		-- Contextual tip box
		local tipBox = CreateFrame("Frame", nil, cf, "BackdropTemplate")
		tipBox:SetPoint("TOPLEFT", bodyText, "BOTTOMLEFT", 0, -10)
		tipBox:SetWidth(CONTENT_WIDTH)
		tipBox:SetHeight(40)
		if tipBox.SetBackdrop then
			tipBox:SetBackdrop({
				bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true,
				tileSize = 8,
				edgeSize = 10,
				insets = { left = 2, right = 2, top = 2, bottom = 2 },
			})
			tipBox:SetBackdropColor(0.08, 0.12, 0.20, 0.88)
			tipBox:SetBackdropBorderColor(0.55, 0.48, 0.24, 0.85)
		end
		cf.tipBox = tipBox

		local tipText = tipBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		tipText:SetPoint("TOPLEFT", tipBox, "TOPLEFT", TIP_INNER_PADDING_X, -8)
		tipText:SetWidth(TIP_TEXT_WIDTH)
		tipText:SetJustifyH("LEFT")
		tipText:SetWordWrap(true)
		if tipText.SetSpacing then
			tipText:SetSpacing(2)
		end
		cf.tipText = tipText

		local triedBadge = tipBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		triedBadge:SetPoint("TOPLEFT", tipText, "BOTTOMLEFT", 0, -6)
		triedBadge:SetWidth(TIP_TEXT_WIDTH)
		triedBadge:SetJustifyH("LEFT")
		triedBadge:SetWordWrap(false)
		triedBadge:Hide()
		cf.triedBadge = triedBadge

		-- Bottom button row
		local prevBtn = CreateFrame("Button", nil, cf, "UIPanelButtonTemplate")
		prevBtn:SetSize(78, 22)
		prevBtn:SetPoint("BOTTOMLEFT", cf, "BOTTOMLEFT", CARD_MARGIN_X, 12)
		prevBtn:SetText(L("TUT_BTN_PREV"))
		prevBtn:SetScript("OnClick", function()
			if currentStep > 1 then
				currentStep = currentStep - 1
				Tutorial.RefreshLayout()
			end
		end)
		cf.prevBtn = prevBtn

		local nextBtn = CreateFrame("Button", nil, cf, "UIPanelButtonTemplate")
		nextBtn:SetSize(94, 22)
		nextBtn:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -CARD_MARGIN_X, 12)
		nextBtn:SetText(L("TUT_BTN_NEXT"))
		nextBtn:SetScript("OnClick", function()
			if currentStep < #STEPS then
				currentStep = currentStep + 1
				Tutorial.RefreshLayout()
			else
				Tutorial.Stop(true)
			end
		end)
		cf.nextBtn = nextBtn

		local skipBtn = CreateFrame("Button", nil, cf, "UIPanelButtonTemplate")
		skipBtn:SetSize(68, 22)
		skipBtn:SetPoint("LEFT", prevBtn, "RIGHT", 14, 0)
		skipBtn:SetText(L("TUT_BTN_SKIP"))
		skipBtn:SetScript("OnClick", function()
			Tutorial.Stop(true)
		end)
		cf.skipBtn = skipBtn

		cardFrame = cf
	end
end

--- Starts or jumps to the specified step of the interactive guide.
function Tutorial.Start(stepIndex)
	if IsInCombat() then
		PrintMessage(L("COMBAT_TUTORIAL"))
		return false
	end

	if ns.UI and ns.UI.Show then
		ns.UI.Show()
	end

	local mf = ResolveMainFrame(true)
	if not mf then
		return false
	end
	if not mf:IsShown() and mf.Show then
		mf:Show()
	end

	HookMainFrame(mf)

	local targetStep = tonumber(stepIndex)
	if targetStep then
		targetStep = math.floor(targetStep)
		if targetStep < 1 then
			targetStep = 1
		elseif targetStep > #STEPS then
			targetStep = #STEPS
		end
	else
		targetStep = 1
	end
	currentStep = targetStep

	if stepIndex == nil or stepIndex == 1 or targetStep == 1 then
		triedSteps = {}
	end

	EnsureFrames()
	cardFrame:Show()
	Tutorial.RefreshLayout()
	QueueDeferredRefresh()
	return true
end

--- Hides the interactive guide and optionally marks it as seen.
function Tutorial.Stop(markSeen)
	if cardFrame then
		cardFrame:Hide()
	end
	if highlightFrame then
		highlightFrame.showArrow = false
		highlightFrame:SetScript("OnUpdate", nil)
		highlightFrame:Hide()
	end
	if haloFrame then
		haloFrame:Hide()
	end
	if markSeen and ns.db then
		ns.db.tutorialSeen = true
	end
end

--- Toggles visibility of the interactive guide.
function Tutorial.Toggle()
	if Tutorial.IsShown() then
		Tutorial.Stop(false)
	else
		Tutorial.Start(1)
	end
end

--- Returns whether the tutorial card is currently shown.
function Tutorial.IsShown()
	return cardFrame and cardFrame:IsShown() and true or false
end

--- Automatically starts the guide the first time BagCheck is shown.
function Tutorial.MaybeAutoStart()
	if not (ns.db and not ns.db.tutorialSeen) then
		return
	end
	if IsInCombat() or Tutorial.IsShown() or autoStartQueued then
		return
	end

	local function TryAutoStart()
		autoStartQueued = false
		if not (ns.db and not ns.db.tutorialSeen) then
			return
		end
		if IsInCombat() or Tutorial.IsShown() then
			return
		end
		local mf = ResolveMainFrame(false)
		if mf and mf:IsShown() then
			Tutorial.Start(1)
		end
	end

	if C_Timer and C_Timer.After then
		autoStartQueued = true
		C_Timer.After(0.15, TryAutoStart)
	else
		TryAutoStart()
	end
end

--- Recomputes localized text, dynamic height, zero-overlap placement, and highlight target.
function Tutorial.RefreshLayout()
	if not Tutorial.IsShown() then
		return
	end
	if IsInCombat() then
		Tutorial.Stop(false)
		return
	end

	local mf = ResolveMainFrame(false)
	if not (mf and mf:IsShown()) then
		Tutorial.Stop(false)
		return
	end

	HookMainFrame(mf)
	EnsureFrames()

	local step = STEPS[currentStep]
	if not step then
		Tutorial.Stop(false)
		return
	end

	-- Refresh localized UI chrome and step text
	cardFrame.headerTitle:SetText(L("TUT_HEADER"))
	cardFrame.stepText:SetText(FormatL("TUT_STEP_COUNTER", currentStep, #STEPS))
	cardFrame.progressBar:SetMinMaxValues(0, #STEPS)
	cardFrame.progressBar:SetValue(currentStep)

	cardFrame.titleText:SetText(L(step.titleKey))
	cardFrame.bodyText:SetText(L(step.bodyKey))

	local tipContent = step.tip
	if type(tipContent) == "function" then
		tipContent = tipContent()
	elseif step.tipKey then
		tipContent = L(step.tipKey)
	end
	cardFrame.tipText:SetText(tipContent or "")

	local isTried = triedSteps[currentStep] and true or false
	if isTried then
		cardFrame.triedBadge:SetText(L("TUT_TRIED_BADGE"))
		cardFrame.triedBadge:Show()
	else
		cardFrame.triedBadge:SetText("")
		cardFrame.triedBadge:Hide()
	end

	cardFrame.prevBtn:SetText(L("TUT_BTN_PREV"))
	cardFrame.skipBtn:SetText(L("TUT_BTN_SKIP"))
	cardFrame.prevBtn:SetEnabled(currentStep > 1)
	if currentStep >= #STEPS then
		cardFrame.nextBtn:SetText(L("TUT_BTN_DONE"))
	else
		cardFrame.nextBtn:SetText(L("TUT_BTN_NEXT"))
	end

	-- Compute dynamic cardFrame height FIRST from FontString heights
	cardFrame:SetWidth(CARD_WIDTH)

	local titleH = math.max(14, math.ceil((cardFrame.titleText:GetStringHeight() or 14) + 2))
	local bodyH = math.max(24, math.ceil((cardFrame.bodyText:GetStringHeight() or 24) + 2))
	local tipH = math.max(14, math.ceil((cardFrame.tipText:GetStringHeight() or 14) + 2))
	local triedH = 0
	if isTried then
		triedH = 6 + math.max(14, math.ceil((cardFrame.triedBadge:GetStringHeight() or 14) + 2))
	end

	local tipBoxH = 8 + tipH + triedH + 10
	cardFrame.tipBox:SetHeight(tipBoxH)

	local totalH = 50 + titleH + 6 + bodyH + 10 + tipBoxH + 48
	local cardHeight = math.max(CARD_MIN_HEIGHT, totalH)
	cardFrame:SetHeight(cardHeight)

	-- Zero-overlap placement relative to open popovers and screen bounds
	local activePopover = ns.UI and ns.UI.GetActivePopover and ns.UI.GetActivePopover()
	cardFrame:ClearAllPoints()
	if activePopover and activePopover.IsShown and activePopover:IsShown() then
		HookPopover(activePopover)
		local popBottom = (activePopover.GetBottom and activePopover:GetBottom()) or 0
		if (popBottom - cardHeight - 16) >= 0 then
			cardFrame:SetPoint("TOPLEFT", activePopover, "BOTTOMLEFT", 0, -8)
		else
			cardFrame:SetPoint("TOPRIGHT", mf, "TOPLEFT", -12, 0)
		end
	else
		local mainRight = (mf.GetRight and mf:GetRight()) or 0
		local screenWidth = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1200
		if (mainRight + 316) > screenWidth then
			cardFrame:SetPoint("TOPRIGHT", mf, "TOPLEFT", -12, 0)
		else
			cardFrame:SetPoint("TOPLEFT", mf, "TOPRIGHT", 12, 0)
		end
	end

	-- Highlight step target
	local target = ResolveStepTarget(mf, step)
	if target and target.IsShown and target:IsShown() then
		highlightFrame.showArrow = (step.targetKey ~= "mainFrame")
		highlightFrame:ClearAllPoints()
		highlightFrame:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
		highlightFrame:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)

		haloFrame:ClearAllPoints()
		haloFrame:SetPoint("TOPLEFT", highlightFrame, "TOPLEFT", -HALO_OUTSET, HALO_OUTSET)
		haloFrame:SetPoint("BOTTOMRIGHT", highlightFrame, "BOTTOMRIGHT", HALO_OUTSET, -HALO_OUTSET)

		haloFrame:Show()
		highlightFrame:Show()
		ApplyHighlightPulse(pulseTime)
	else
		highlightFrame.showArrow = false
		highlightFrame:Hide()
		haloFrame:Hide()
	end
end

--- Records a user action and updates the active step badge when matching.
function Tutorial.OnAction(actionKey)
	if not Tutorial.IsShown() then
		return
	end
	if IsInCombat() then
		Tutorial.Stop(false)
		return
	end
	if type(actionKey) ~= "string" or actionKey == "" then
		return
	end
	local step = STEPS[currentStep]
	if step and step.actionKey == actionKey then
		triedSteps[currentStep] = true
		Tutorial.RefreshLayout()
		QueueDeferredRefresh()
	elseif actionKey == "OPEN_PRESET" or actionKey == "OPEN_TEMPLATE" then
		Tutorial.RefreshLayout()
		QueueDeferredRefresh()
	end
end

local eventFrame = CreateFrame("Frame")
if eventFrame and eventFrame.RegisterEvent then
	eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	eventFrame:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" then
			if Tutorial.IsShown() then
				Tutorial.Stop(false)
			end
		end
	end)
end

if ns.RegisterCallback then
	ns:RegisterCallback("BAGCHECK_TUTORIAL_EVENT", function(actionKey)
		Tutorial.OnAction(actionKey)
	end)

	ns:RegisterCallback("BAGCHECK_DATA_CHANGED", function()
		if Tutorial.IsShown() then
			Tutorial.OnAction("ITEM_ADDED")
			Tutorial.RefreshLayout()
			QueueDeferredRefresh()
		end
	end)

	ns:RegisterCallback("BAGCHECK_AH_UPDATED", function()
		if Tutorial.IsShown() then
			Tutorial.OnAction("AH_UPDATED")
			Tutorial.RefreshLayout()
			QueueDeferredRefresh()
		end
	end)

	ns:RegisterCallback("BAGCHECK_STATE_UPDATED", function()
		if Tutorial.IsShown() then
			Tutorial.RefreshLayout()
			QueueDeferredRefresh()
		end
	end)

	ns:RegisterCallback("BAGCHECK_LOCALE_CHANGED", function()
		if Tutorial.IsShown() then
			Tutorial.RefreshLayout()
		end
	end)
end
