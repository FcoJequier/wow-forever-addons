local addonName, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local button = nil
local isDragging = false

local function UpdatePosition()
	if not button or not Minimap then
		return
	end
	local angle = (ns.charDB and ns.charDB.minimap and tonumber(ns.charDB.minimap.angle)) or 220
	local rad = math.rad(angle)
	local w = (Minimap.GetWidth and Minimap:GetWidth()) or 140
	local h = (Minimap.GetHeight and Minimap:GetHeight()) or 140
	local rx = (w / 2) + 5
	local ry = (h / 2) + 5
	local x = math.cos(rad) * rx
	local y = math.sin(rad) * ry
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		x = math.max(-rx, math.min(rx, x * 1.41421356))
		y = math.max(-ry, math.min(ry, y * 1.41421356))
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function ShowTooltip(self)
	if not GameTooltip then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("BagCheck |cff88ccffv" .. ns.VERSION .. "|r")
	if ns.Profiles and ns.Profiles.EvaluateChecklist then
		local summary = ns.Profiles.EvaluateChecklist()
		GameTooltip:AddDoubleLine(ns.L.MM_TT_PROFILE, summary.profileName, 0.8, 0.8, 0.8, 1, 1, 1)
		local listColor = (summary.missingTotal == 0) and "|cff44ee44" or "|cffffaa33"
		GameTooltip:AddDoubleLine(
			ns.L.MM_TT_READY,
			string.format("%s%d / %d|r", listColor, summary.readyCount, summary.totalCount),
			0.8, 0.8, 0.8, 1, 1, 1
		)
		local durColor = summary.durabilityOk and "|cff44ee44" or "|cffff5555"
		GameTooltip:AddDoubleLine(
			ns.L.MM_TT_DURABILITY,
			string.format("%s%d%%|r", durColor, summary.durabilityPct),
			0.8, 0.8, 0.8, 1, 1, 1
		)
		local bagColor = summary.freeSlotsOk and "|cff44ee44" or "|cffffaa33"
		GameTooltip:AddDoubleLine(
			ns.L.MM_TT_FREE_BAGS,
			string.format("%s%d|r", bagColor, summary.freeSlots),
			0.8, 0.8, 0.8, 1, 1, 1
		)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(ns.L.MM_TT_LEFT, 0.7, 0.9, 1)
	GameTooltip:AddLine(ns.L.MM_TT_RIGHT, 0.7, 0.9, 1)
	GameTooltip:AddLine(ns.L.MM_TT_DRAG, 0.7, 0.9, 1)
	GameTooltip:Show()
end

local function CreateMinimapButton()
	if button or not Minimap then
		return
	end

	button = CreateFrame("Button", "BagCheckMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")

	local overlay = button:CreateTexture(nil, "OVERLAY")
	overlay:SetSize(53, 53)
	overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	overlay:SetPoint("TOPLEFT")

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetPoint("CENTER", button, "CENTER", 0, 1)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20)
	icon:SetTexture("Interface\\AddOns\\BagCheck\\Media\\minimap_icon")
	icon:SetTexCoord(0, 1, 0, 1)
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", button, "CENTER", 0, 1)
	button.icon = icon

	local dot = button:CreateTexture(nil, "OVERLAY", nil, 2)
	dot:SetSize(7, 7)
	dot:SetPoint("BOTTOMRIGHT", -4, 4)
	dot:SetColorTexture(0.2, 0.9, 0.2, 1)
	button.statusDot = dot

	button:SetScript("OnDragStart", function(self)
		isDragging = true
		self:SetScript("OnUpdate", function()
			if not Minimap then
				return
			end
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			if scale and scale > 0 and mx and my then
				local angle = math.deg(math.atan2((cy / scale) - my, (cx / scale) - mx))
				if ns.charDB then
					ns.charDB.minimap = ns.charDB.minimap or { angle = 220, hide = false }
					ns.charDB.minimap.angle = angle
				end
				UpdatePosition()
			end
		end)
	end)

	button:SetScript("OnDragStop", function(self)
		isDragging = false
		self:SetScript("OnUpdate", nil)
	end)

	button:SetScript("OnHide", function(self)
		isDragging = false
		self:SetScript("OnUpdate", nil)
	end)

	button:SetScript("OnClick", function(self, mouseButton)
		if isDragging then
			return
		end
		if mouseButton == "RightButton" then
			if ns.Profiles and ns.Profiles.CycleProfile then
				local nextProfile = ns.Profiles.CycleProfile(1)
				ns:Print(ns.Locale.Format("MM_PROFILE_CHANGED", tostring(nextProfile)))
				if GameTooltip and GameTooltip:IsOwned(self) then
					ShowTooltip(self)
				end
			end
		else
			if ns.UI and ns.UI.Toggle then
				ns.UI.Toggle()
			end
		end
	end)

	button:SetScript("OnEnter", ShowTooltip)

	button:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)

	pcall(function()
		if Minimap and Minimap.HookScript then
			Minimap:HookScript("OnSizeChanged", UpdatePosition)
		end
	end)

	UpdatePosition()
end

function MinimapButton.UpdateVisibility()
	if not button then
		return
	end
	if ns.charDB and ns.charDB.minimap and ns.charDB.minimap.hide then
		button:Hide()
	else
		button:Show()
	end
end

function MinimapButton.Refresh()
	if not button then
		return
	end
	if ns.Profiles and ns.Profiles.EvaluateChecklist and button.statusDot then
		local summary = ns.Profiles.EvaluateChecklist()
		if summary.allReady then
			button.statusDot:SetColorTexture(0.2, 0.9, 0.2, 1)
		elseif summary.durabilityOk then
			button.statusDot:SetColorTexture(1.0, 0.75, 0.15, 1)
		else
			button.statusDot:SetColorTexture(0.95, 0.25, 0.25, 1)
		end
	end
	MinimapButton.UpdateVisibility()
end

ns:RegisterCallback("BAGCHECK_READY", function()
	CreateMinimapButton()
	MinimapButton.Refresh()
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, UpdatePosition)
	end
end)

ns:RegisterCallback("BAGCHECK_DATA_CHANGED", MinimapButton.Refresh)
ns:RegisterCallback("BAGCHECK_STATE_UPDATED", MinimapButton.Refresh)
ns:RegisterCallback("BAGCHECK_LOCALE_CHANGED", function()
	MinimapButton.Refresh()
	if button and GameTooltip and GameTooltip:IsOwned(button) then
		ShowTooltip(button)
	end
end)
