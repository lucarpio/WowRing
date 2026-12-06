local addonName, WR = ...

local Skin = {}
WR.Skin = Skin

local S = nil
local initialized = false

local trackedRows = setmetatable({}, { __mode = "k" })
local trackedCheckboxes = setmetatable({}, { __mode = "k" })
local trackedSliders = setmetatable({}, { __mode = "k" })
local trackedAccentTexts = setmetatable({}, { __mode = "k" })
local skinnedScrolls = setmetatable({}, { __mode = "k" })
local skinnedDropdowns = setmetatable({}, { __mode = "k" })
local panelHosts = setmetatable({}, { __mode = "k" })

local function getPanelHost(frame)
    local host = panelHosts[frame]
    if host then
        return host
    end
    host = CreateFrame("Frame", nil, frame)
    host:SetAllPoints(frame)
    host:EnableMouse(false)
    host:SetFrameLevel(frame:GetFrameLevel())
    frame:HookScript("OnShow", function(self)
        host:SetFrameLevel(self:GetFrameLevel())
    end)
    panelHosts[frame] = host
    return host
end

function Skin.IsActive()
    return S ~= nil
end

function Skin.GetAPI()
    return S
end

function Skin.GetAccentColor()
    if S and S.GetAccentColor then
        local ok, r, g, b = pcall(S.GetAccentColor)
        if ok and r and g and b then
            return r, g, b
        end
    end
    return 0.30, 0.72, 1.0
end

function Skin.GetAccentHex()
    local r, g, b = Skin.GetAccentColor()
    return string.format(
        "%02x%02x%02x",
        math.floor(r * 255 + 0.5),
        math.floor(g * 255 + 0.5),
        math.floor(b * 255 + 0.5)
    )
end

function Skin.GetPanelColor()
    if S and S.GetPanelColor then
        local ok, r, g, b, a = pcall(S.GetPanelColor)
        if ok and r and g and b then
            return r, g, b, a or 0.92
        end
    end
    return 0.08, 0.08, 0.08, 0.92
end

function Skin.FormatBrandedTitle(suffix)
    local base = string.format("|cff%sWowRing|r", Skin.GetAccentHex())
    if suffix and suffix ~= "" then
        return base .. " |cff9a9a9a— " .. suffix .. "|r"
    end
    return base
end

function Skin.ClearBackdrop(frame)
    if frame and frame.SetBackdrop then
        pcall(frame.SetBackdrop, frame, nil)
    end
end

function Skin.SkinShell(frame, opts)
    if not S or not frame then
        return
    end
    Skin.ClearBackdrop(frame)
    if S.Shell then
        S.Shell(frame, opts)
    end
end

function Skin.SkinPanel(frame, opts)
    if not S or not frame then
        return
    end
    Skin.ClearBackdrop(frame)
    if S.Panel then
        S.Panel(getPanelHost(frame), opts)
    end
end

function Skin.SkinCloseButton(btn)
    if not S or not btn then
        return
    end
    if S.CloseButton then
        S.CloseButton(btn)
    end
end

function Skin.SkinButton(btn, useStateLabel)
    if not S or not btn then
        return
    end
    if S.Button then
        S.Button(btn)
    end
    if useStateLabel ~= false then
        if S.StateButtonLabel then
            S.StateButtonLabel(btn)
        end
    elseif S.WhiteButtonLabel then
        S.WhiteButtonLabel(btn)
    end
end

function Skin.SkinEditBox(eb, opts)
    if not S or not eb then
        return
    end
    if S.EditBox then
        S.EditBox(eb, opts or { padInput = true })
    end
end

function Skin.SkinCheckbox(cb)
    if not S or not cb then
        return
    end
    if S.Checkbox then
        S.Checkbox(cb, { borderInset = 4, hover = 0.18 })
    end
    trackedCheckboxes[cb] = true
    local checked = cb.GetCheckedTexture and cb:GetCheckedTexture()
    if checked then
        local r, g, b = Skin.GetAccentColor()
        checked:SetVertexColor(r, g, b, 1)
    end
end

function Skin.SkinTab(tab)
    if not S or not tab then
        return
    end
    Skin.ClearBackdrop(tab)
    if S.Tab then
        S.Tab(tab, { darkActive = true })
    end
end

function Skin.SetTabSelected(tab, selected)
    if not S or not tab then
        return
    end
    if S.SetTabSelection then
        S.SetTabSelection(tab, selected == true)
    end
end

function Skin.SkinDropdown(dd)
    if not S or not dd or skinnedDropdowns[dd] then
        return
    end
    skinnedDropdowns[dd] = true

    local name = dd.GetName and dd:GetName()
    for _, key in ipairs({ "Left", "Middle", "Right" }) do
        local region = dd[key] or (name and _G[name .. key])
        if region and region.SetAlpha then
            region:SetAlpha(0)
        end
    end

    local btn = dd.Button or (name and _G[name .. "Button"])
    if btn then
        if btn.SetNormalTexture then btn:SetNormalTexture("") end
        if btn.SetPushedTexture then btn:SetPushedTexture("") end
        if btn.SetDisabledTexture then btn:SetDisabledTexture("") end
        if btn.SetHighlightTexture then btn:SetHighlightTexture("") end
        if S.FadeRegions then
            S.FadeRegions(btn)
        end

        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", dd, "TOPLEFT", 16, -3)
        btn:SetPoint("BOTTOMRIGHT", dd, "BOTTOMRIGHT", -16, 4)

        if S.Dropdown then
            S.Dropdown(btn)
        end

        local text = dd.Text or (name and _G[name .. "Text"])
        if text then
            text:SetParent(btn)
            text:ClearAllPoints()
            text:SetPoint("LEFT", btn, "LEFT", 8, 0)
            text:SetPoint("RIGHT", btn, "RIGHT", -24, 0)
            text:SetJustifyH("LEFT")
            if S.White then
                S.White(text)
            end
            if WR.Fonts and WR.Fonts.Register then
                WR.Fonts.Register(text, 11)
            end
        end
    elseif S.Dropdown then
        S.Dropdown(dd)
    end
end

function Skin.SkinScrollBar(scrollFrame)
    if not S or not scrollFrame or skinnedScrolls[scrollFrame] then
        return
    end
    skinnedScrolls[scrollFrame] = true

    local sfName = scrollFrame.GetName and scrollFrame:GetName()
    local sb = scrollFrame.ScrollBar or (sfName and _G[sfName .. "ScrollBar"])
    if not sb then
        return
    end

    if sb.Track and S.ScrollBar then
        S.ScrollBar(sb)
        return
    end

    if S.FadeRegions then
        S.FadeRegions(sb)
    end

    local sbName = sb.GetName and sb:GetName()
    for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
        local stepBtn = sb[key] or (sbName and _G[sbName .. key])
        if stepBtn then
            if stepBtn.SetNormalTexture then stepBtn:SetNormalTexture("") end
            if stepBtn.SetPushedTexture then stepBtn:SetPushedTexture("") end
            if stepBtn.SetDisabledTexture then stepBtn:SetDisabledTexture("") end
            if stepBtn.SetHighlightTexture then stepBtn:SetHighlightTexture("") end
            if S.FadeRegions then
                S.FadeRegions(stepBtn)
            end
            stepBtn:SetAlpha(0)
        end
    end

    local thumb = sb.ThumbTexture
        or (sb.GetThumbTexture and sb:GetThumbTexture())
        or (sbName and _G[sbName .. "ThumbTexture"])
    if thumb then
        thumb:SetColorTexture(1, 1, 1, 0.30)
        thumb:SetSize(4, 28)
        sb:HookScript("OnEnter", function()
            thumb:SetColorTexture(1, 1, 1, 0.55)
        end)
        sb:HookScript("OnLeave", function()
            thumb:SetColorTexture(1, 1, 1, 0.30)
        end)
    end
end

function Skin.SkinSlider(slider)
    if not S or not slider or trackedSliders[slider] then
        return
    end

    Skin.ClearBackdrop(slider)
    local thumb = slider.GetThumbTexture and slider:GetThumbTexture()
    local keep = thumb and { [thumb] = true } or nil
    if S.FadeRegions then
        S.FadeRegions(slider, keep)
    end

    local track = slider:CreateTexture(nil, "BACKGROUND", nil, 0)
    track:SetColorTexture(0.02, 0.02, 0.02, 0.95)
    track:SetHeight(4)
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)

    local brdTop = slider:CreateTexture(nil, "BORDER", nil, 1)
    brdTop:SetColorTexture(0.24, 0.24, 0.24, 1)
    brdTop:SetHeight(1)
    brdTop:SetPoint("BOTTOMLEFT", track, "TOPLEFT", -1, 0)
    brdTop:SetPoint("BOTTOMRIGHT", track, "TOPRIGHT", 1, 0)

    local brdBot = slider:CreateTexture(nil, "BORDER", nil, 1)
    brdBot:SetColorTexture(0.24, 0.24, 0.24, 1)
    brdBot:SetHeight(1)
    brdBot:SetPoint("TOPLEFT", track, "BOTTOMLEFT", -1, 0)
    brdBot:SetPoint("TOPRIGHT", track, "BOTTOMRIGHT", 1, 0)

    local brdLeft = slider:CreateTexture(nil, "BORDER", nil, 1)
    brdLeft:SetColorTexture(0.24, 0.24, 0.24, 1)
    brdLeft:SetWidth(1)
    brdLeft:SetPoint("TOPRIGHT", track, "TOPLEFT", 0, 0)
    brdLeft:SetPoint("BOTTOMRIGHT", track, "BOTTOMLEFT", 0, 0)

    local brdRight = slider:CreateTexture(nil, "BORDER", nil, 1)
    brdRight:SetColorTexture(0.24, 0.24, 0.24, 1)
    brdRight:SetWidth(1)
    brdRight:SetPoint("TOPLEFT", track, "TOPRIGHT", 0, 0)
    brdRight:SetPoint("BOTTOMLEFT", track, "BOTTOMRIGHT", 0, 0)

    local fill = slider:CreateTexture(nil, "ARTWORK", nil, 1)
    fill:SetHeight(4)
    fill:SetPoint("LEFT", track, "LEFT", 0, 0)
    local r, g, b = Skin.GetAccentColor()
    fill:SetColorTexture(r, g, b, 1)

    if thumb then
        thumb:SetColorTexture(0.95, 0.95, 0.95, 1)
        thumb:SetSize(8, 14)
    end

    local function updateFill()
        local minV, maxV = slider:GetMinMaxValues()
        local val = slider:GetValue()
        local span = (maxV or 1) - (minV or 0)
        local pct = (span > 0) and (((val or minV or 0) - (minV or 0)) / span) or 0
        if pct < 0 then
            pct = 0
        elseif pct > 1 then
            pct = 1
        end
        local w = slider:GetWidth() or 0
        if w <= 0 then
            w = 260
        end
        if pct <= 0.001 then
            fill:Hide()
        else
            fill:SetWidth(math.max(1, w * pct))
            fill:Show()
        end
    end

    slider:HookScript("OnValueChanged", updateFill)
    slider:HookScript("OnSizeChanged", updateFill)
    updateFill()

    trackedSliders[slider] = {
        fill = fill,
        track = track,
        thumb = thumb,
        updateFill = updateFill,
    }
end

function Skin.SkinRow(frame, opts)
    if not S or not frame or trackedRows[frame] then
        return
    end
    opts = opts or {}
    Skin.ClearBackdrop(frame)
    if S.Panel then
        S.Panel(getPanelHost(frame), opts.isGroup and nil or { inset = true })
    end
    if frame.icon then
        frame.icon:SetDrawLayer("ARTWORK", 2)
        frame.icon:SetAlpha(1)
    end
    if frame.IsObjectType and frame:IsObjectType("Button") then
        local hl = frame:CreateTexture(nil, "HIGHLIGHT")
        hl:SetColorTexture(1, 1, 1, 0.06)
        hl:SetAllPoints(frame)
    end

    local wash = frame:CreateTexture(nil, "ARTWORK", nil, -2)
    wash:SetAllPoints(frame)
    wash:Hide()

    local bar = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    bar:Hide()

    trackedRows[frame] = {
        selected = false,
        bar = bar,
        wash = wash,
        isGroup = opts.isGroup == true,
    }
end

function Skin.SetRowSelected(frame, selected)
    if not S or not frame then
        return
    end
    if not trackedRows[frame] then
        Skin.SkinRow(frame)
    end
    local info = trackedRows[frame]
    if not info then
        return
    end
    info.selected = (selected == true)
    local r, g, b = Skin.GetAccentColor()
    info.bar:SetColorTexture(r, g, b, 1)
    info.bar:SetShown(info.selected)
    info.wash:SetColorTexture(r, g, b, 0.16)
    info.wash:SetShown(info.selected)
end

function Skin.RegisterAccentText(fs)
    if not fs then
        return
    end
    trackedAccentTexts[fs] = true
    if S then
        local r, g, b = Skin.GetAccentColor()
        fs:SetTextColor(r, g, b, 1)
    end
end

function Skin.RefreshLooks()
    if not S then
        return
    end
    local r, g, b = Skin.GetAccentColor()

    for fs in pairs(trackedAccentTexts) do
        if fs.SetTextColor then
            fs:SetTextColor(r, g, b, 1)
        end
    end

    for cb in pairs(trackedCheckboxes) do
        local checked = cb.GetCheckedTexture and cb:GetCheckedTexture()
        if checked then
            checked:SetVertexColor(r, g, b, 1)
        end
    end

    for _, data in pairs(trackedSliders) do
        if data.fill then
            data.fill:SetColorTexture(r, g, b, 1)
        end
    end

    for _, info in pairs(trackedRows) do
        if info.selected then
            info.bar:SetColorTexture(r, g, b, 1)
            info.wash:SetColorTexture(r, g, b, 0.16)
        end
    end

    if WR.Fonts and WR.Fonts.RefreshAll then
        WR.Fonts.RefreshAll()
    end
    if WR.ConfigUI and WR.ConfigUI.OnEllesmereLooksChanged then
        WR.ConfigUI.OnEllesmereLooksChanged()
    end
    if WR.Core and WR.Core.OnEllesmereLooksChanged then
        WR.Core.OnEllesmereLooksChanged()
    end
end

function Skin.Initialize()
    if initialized then
        return
    end
    initialized = true

    if EllesmereUI and EllesmereUI.RegisterSkin then
        pcall(EllesmereUI.RegisterSkin, "WowRing", function(api)
            S = api
            if S and S.OnLooksChanged then
                pcall(S.OnLooksChanged, Skin.RefreshLooks)
            end
            if WR.Fonts and WR.Fonts.RefreshAll then
                WR.Fonts.RefreshAll()
            end
            if WR.ConfigUI and WR.ConfigUI.ApplyEllesmereSkin then
                WR.ConfigUI.ApplyEllesmereSkin()
            end
            if WR.Core and WR.Core.ApplyEllesmereSkin then
                WR.Core.ApplyEllesmereSkin()
            end
            Skin.RefreshLooks()
        end)
    end
end
