local addonName, WR = ...

local MinimapButton = {}
WR.MinimapButton = MinimapButton

local button = nil

local function updatePosition()
    if not button then
        return
    end
    local angleDeg = (WowRingDB and WowRingDB.settings and WowRingDB.settings.minimapAngle) or 225
    local rad = math.rad(angleDeg)
    local radius = 80
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton.Refresh()
    if not button then
        return
    end
    local show = WowRingDB and WowRingDB.settings and WowRingDB.settings.showMinimap
    if show then
        button:Show()
    else
        button:Hide()
    end

    local theme = WR.Themes.GetTheme(nil)
    if button.crest then
        WR.Themes.ApplyCrestTexture(button.crest, theme)
    end
    if button.ringTint then
        button.ringTint:SetVertexColor(theme.primary[1], theme.primary[2], theme.primary[3], 0.95)
    end
    updatePosition()
end

function MinimapButton.Initialize()
    if button or not Minimap then
        return
    end

    button = CreateFrame("Button", "WowRingMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WR.Themes.MEDIA_PATH .. "CenterHub.tga")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER")
    bg:Hide()

    local crest = button:CreateTexture(nil, "ARTWORK")
    crest:SetSize(23, 23)
    crest:SetPoint("CENTER")
    if button.CreateMaskTexture and crest.AddMaskTexture then
        local mask = button:CreateMaskTexture()
        mask:SetTexture(WR.Themes.MEDIA_PATH .. "SlotMask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(crest)
        crest:AddMaskTexture(mask)
    end
    button.crest = crest

    local ringTint = button:CreateTexture(nil, "OVERLAY")
    ringTint:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
    ringTint:SetSize(25, 25)
    ringTint:SetPoint("CENTER")
    button.ringTint = ringTint

    local border = button:CreateTexture(nil, "OVERLAY", nil, 2)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT", 0, 0)

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "LeftButton" and WR.ConfigUI then
            WR.ConfigUI.Toggle()
        elseif mouseButton == "RightButton" and WR.ConfigUI then
            WR.ConfigUI.OpenTab(2)
        end
    end)

    button:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale() or 1
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            WowRingDB.settings.minimapAngle = angle
            updatePosition()
        end)
    end)

    button:SetScript("OnDragStop", function(self)
        self.isDragging = false
        self:SetScript("OnUpdate", nil)
    end)

    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cff00d1ffWowRing|r")
        GameTooltip:AddLine(WR.L("MINIMAP_LEFT"), 0.9, 0.9, 0.9)
        GameTooltip:AddLine(WR.L("MINIMAP_RIGHT"), 0.9, 0.9, 0.9)
        GameTooltip:AddLine(WR.L("MINIMAP_DRAG"), 0.65, 0.65, 0.65)
        GameTooltip:Show()
    end)

    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    MinimapButton.Refresh()
end
