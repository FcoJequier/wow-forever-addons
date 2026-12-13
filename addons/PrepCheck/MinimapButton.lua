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
	local radius = 80
	local x = math.cos(rad) * radius
	local y = math.sin(rad) * radius
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CreateMinimapButton()
	if button or not Minimap then
		return
	end

	button = CreateFrame("Button", "PrepCheckMinimapButton", Minimap)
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
	bg:SetPoint("CENTER")

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20)
	icon:SetTexture(133633) -- INV_Misc_Bag_08
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint("CENTER")
	button.icon = icon

	local dot = button:CreateTexture(nil, "OVERLAY", nil, 2)
	dot:SetSize(8, 8)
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
				if ns.charDB and ns.charDB.minimap then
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

	button:SetScript("OnClick", function(_, mouseButton)
		if isDragging then
			return
		end
		if mouseButton == "RightButton" then
			if ns.Profiles and ns.Profiles.CycleProfile then
				local nextProfile = ns.Profiles.CycleProfile(1)
				ns:Print("Perfil activo: " .. tostring(nextProfile))
			end
		else
			if ns.UI and ns.UI.Toggle then
				ns.UI.Toggle()
			end
		end
	end)

	button:SetScript("OnEnter", function(self)
		if not GameTooltip then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("PrepCheck |cff88ccffv" .. ns.VERSION .. "|r")
		if ns.Profiles and ns.Profiles.EvaluateChecklist then
			local summary = ns.Profiles.EvaluateChecklist()
			GameTooltip:AddDoubleLine("Perfil:", summary.profileName, 0.8, 0.8, 0.8, 1, 1, 1)
			local listColor = (summary.missingTotal == 0) and "|cff44ee44" or "|cffffaa33"
			GameTooltip:AddDoubleLine(
				"Ítems listos:",
				string.format("%s%d / %d|r", listColor, summary.readyCount, summary.totalCount),
				0.8, 0.8, 0.8, 1, 1, 1
			)
			local durColor = summary.durabilityOk and "|cff44ee44" or "|cffff5555"
			GameTooltip:AddDoubleLine(
				"Durabilidad:",
				string.format("%s%d%%|r", durColor, summary.durabilityPct),
				0.8, 0.8, 0.8, 1, 1, 1
			)
			local bagColor = summary.freeSlotsOk and "|cff44ee44" or "|cffffaa33"
			GameTooltip:AddDoubleLine(
				"Bolsas libres:",
				string.format("%s%d|r", bagColor, summary.freeSlots),
				0.8, 0.8, 0.8, 1, 1, 1
			)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("|cffffffffClic izq.:|r Abrir / cerrar checklist", 0.7, 0.9, 1)
		GameTooltip:AddLine("|cffffffffClic der.:|r Cambiar perfil", 0.7, 0.9, 1)
		GameTooltip:AddLine("|cffffffffArrastrar:|r Mover botón", 0.7, 0.9, 1)
		GameTooltip:Show()
	end)

	button:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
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

ns:RegisterCallback("PREPCHECK_READY", function()
	CreateMinimapButton()
	MinimapButton.Refresh()
end)

ns:RegisterCallback("PREPCHECK_DATA_CHANGED", MinimapButton.Refresh)
ns:RegisterCallback("PREPCHECK_STATE_UPDATED", MinimapButton.Refresh)
