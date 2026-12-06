local addonName, WR = ...

local RingUI = {}
WR.RingUI = RingUI

local TWO_PI = 2 * math.pi
local OPEN_BASE_DURATION = 0.18
local CLOSE_EXEC_DURATION = 0.16
local CLOSE_CANCEL_DURATION = 0.12
local SPIRAL_OFFSET_RAD = 0.48

local RING_BASE_ALPHA = 0.24
local RING_ACCENT_TEX_ALPHA = 0.44
local RING_ACCENT_FALLBACK_ALPHA = 0.42
local RING_AURA_SCALE = 0.70
local RING_SHEEN_SCALE = 0.65
local SLICE_CONTENT_ALPHA = 1.0
local SLICE_UNHOVERED_ALPHA = 0.92
local HOVER_GLOW_ALPHA = 0.32
local HOVER_RIM_ALPHA = 0.28
local HOVER_BLOOM_ALPHA = 0.16
local EXEC_BLOOM_ALPHA = 0.34

local state = "HIDDEN" -- "HIDDEN", "OPENING", "OPEN", "CLOSING_EXEC", "CLOSING_CANCEL"
local stateElapsed = 0
local ambientTime = 0
local activeRing = nil
local activeTheme = nil
local resolvedActions = {}
local originX = 0
local originY = 0
local hoveredIndex = 0
local execSelectedIndex = 0
local smoothedPointerAngle = 0
local pointerInitialized = false
local refreshTimer = 0
local testExpireTimer = 0
local isTestPreview = false

local displayFrame = nil
local ringBase = nil
local ringAccent = nil
local ringAura = nil
local ringSheen = nil
local centerGlow = nil
local centerHub = nil
local centerCrest = nil
local pointerHolder = nil
local pointerTex = nil
local actionLabel = nil
local subLabel = nil
local slices = {}

local currentRingRot = 0
local currentAuraRot = 0
local currentGlowRot = 0
local closeStartRingRot = 0
local closeStartAuraRot = 0
local closeStartGlowRot = 0

local function clamp01(t)
    if t < 0 then
        return 0
    elseif t > 1 then
        return 1
    end
    return t
end

local function easeOutCubic(t)
    t = clamp01(t)
    local inv = 1 - t
    return 1 - inv * inv * inv
end

local function easeOutBack(t)
    t = clamp01(t)
    local c1 = 1.70158
    local c3 = c1 + 1
    local u = t - 1
    return 1 + c3 * u * u * u + c1 * u * u
end

local function easeInQuad(t)
    t = clamp01(t)
    return t * t
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

local function shortestAngleDelta(from, to)
    local diff = (to - from) % TWO_PI
    if diff > math.pi then
        diff = diff - TWO_PI
    end
    return diff
end

local function getCursorInUIParent()
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    if not scale or scale <= 0 then
        scale = 1
    end
    return cx / scale, cy / scale
end

local function computeSelection(dx, dy, count, deadzone)
    local dist = math.sqrt(dx * dx + dy * dy)
    local angle = math.atan2(dx, dy)
    if angle < 0 then
        angle = angle + TWO_PI
    end
    if count <= 0 or dist < deadzone then
        return 0, angle, dist
    end
    local step = TWO_PI / count
    local idx = math.floor(((angle + step * 0.5) % TWO_PI) / step) + 1
    if idx < 1 or idx > count then
        idx = 1
    end
    return idx, angle, dist
end

local function createSliceButton(parent, index)
    local slice = CreateFrame("Frame", nil, parent)
    slice:EnableMouse(false)

    local glow = slice:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(WR.Themes.MEDIA_PATH .. "SlotGlow.tga")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER")
    glow:SetAlpha(0)
    slice.glow = glow

    local icon = slice:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(slice)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    if slice.CreateMaskTexture and icon.AddMaskTexture then
        local mask = slice:CreateMaskTexture()
        mask:SetTexture(WR.Themes.MEDIA_PATH .. "SlotMask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
        slice.mask = mask
    end
    slice.icon = icon

    local border = slice:CreateTexture(nil, "OVERLAY", nil, 2)
    border:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
    border:SetPoint("CENTER")
    slice.border = border

    local hoverRim = slice:CreateTexture(nil, "BORDER", nil, 1)
    hoverRim:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
    hoverRim:SetBlendMode("ADD")
    hoverRim:SetPoint("CENTER")
    hoverRim:SetAlpha(0)
    slice.hoverRim = hoverRim

    local hoverBloom = slice:CreateTexture(nil, "BACKGROUND", nil, 2)
    hoverBloom:SetTexture(WR.Themes.MEDIA_PATH .. "SlotGlow.tga")
    hoverBloom:SetBlendMode("ADD")
    hoverBloom:SetPoint("CENTER")
    hoverBloom:SetAlpha(0)
    slice.hoverBloom = hoverBloom

    local cooldown = CreateFrame("Cooldown", nil, slice, "CooldownFrameTemplate")
    cooldown:SetAllPoints(slice)
    cooldown:EnableMouse(false)
    cooldown:SetDrawEdge(false)
    if cooldown.SetSwipeTexture then
        pcall(cooldown.SetSwipeTexture, cooldown, WR.Themes.MEDIA_PATH .. "SlotMask.tga")
    end
    slice.cooldown = cooldown

    local countText = slice:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    countText:SetPoint("BOTTOMRIGHT", slice, "BOTTOMRIGHT", -1, 1)
    countText:SetJustifyH("RIGHT")
    WR.Fonts.Register(countText, 13, "OUTLINE")
    slice.countText = countText

    slice.currentScale = 1
    slice.currentGlow = 0
    slice:Hide()
    return slice
end

local function applyThemeAndSizes()
    local settings = WowRingDB.settings
    local radius = settings.ringRadius or 110
    local iconSize = settings.iconSize or 44
    local theme = activeTheme or WR.Themes.GetTheme(activeRing)

    local baseDiam = (radius * 2) + iconSize + 36
    local artDiam = (radius * 2) + iconSize + 54
    ringBase:SetSize(baseDiam, baseDiam)
    ringBase:SetVertexColor(1, 1, 1, RING_BASE_ALPHA)
    ringAccent:SetSize(artDiam, artDiam)
    if theme.ringTex then
        ringAccent:SetTexture(theme.ringTex)
        ringAccent:SetVertexColor(1, 1, 1, RING_ACCENT_TEX_ALPHA)
        ringSheen:SetTexture(theme.ringTex)
    else
        ringAccent:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
        ringAccent:SetVertexColor(theme.primary[1], theme.primary[2], theme.primary[3], RING_ACCENT_FALLBACK_ALPHA)
        ringSheen:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
    end
    ringAura:SetSize(artDiam * 0.99, artDiam * 0.99)
    ringAura:SetVertexColor(theme.glow[1], theme.glow[2], theme.glow[3], 1)
    ringSheen:SetSize(artDiam, artDiam)
    ringSheen:SetVertexColor(theme.accent[1], theme.accent[2], theme.accent[3], 1)

    local hubSize = math.max(54, math.min(78, (settings.deadzone or 30) * 2.1))
    centerHub:SetSize(hubSize, hubSize)
    if theme.hubTex then
        centerHub:SetTexture(theme.hubTex)
        centerHub:SetVertexColor(1, 1, 1, 1)
        centerCrest:Hide()
    else
        centerHub:SetTexture(WR.Themes.MEDIA_PATH .. "CenterHub.tga")
        centerHub:SetVertexColor(0.95, 0.95, 0.98, 1)
        centerCrest:SetSize(hubSize * 0.72, hubSize * 0.72)
        WR.Themes.ApplyCrestTexture(centerCrest, theme)
        centerCrest:Show()
    end

    centerGlow:SetSize(hubSize * 2.4, hubSize * 2.4)
    centerGlow:SetVertexColor(theme.glow[1], theme.glow[2], theme.glow[3], 1)

    local pointerSpan = (radius - iconSize * 0.45) * 2
    if pointerSpan < 76 then
        pointerSpan = 76
    end
    pointerHolder:SetSize(pointerSpan, pointerSpan)
    if theme.pointerTex then
        pointerTex:SetTexture(theme.pointerTex)
        pointerTex:SetVertexColor(1, 1, 1, 0.96)
    else
        pointerTex:SetTexture(WR.Themes.MEDIA_PATH .. "Pointer.tga")
        pointerTex:SetVertexColor(theme.accent[1], theme.accent[2], theme.accent[3], 0.95)
    end

    actionLabel:SetTextColor(theme.text[1], theme.text[2], theme.text[3], 1)

    for i = 1, WR.DB.MAX_ACTIONS do
        local s = slices[i]
        s:SetSize(iconSize, iconSize)
        s.glow:SetSize(iconSize * 1.72, iconSize * 1.72)
        s.glow:SetVertexColor(theme.glow[1], theme.glow[2], theme.glow[3])
        s.hoverRim:SetSize(iconSize * 1.24, iconSize * 1.24)
        s.hoverRim:SetVertexColor(theme.accent[1], theme.accent[2], theme.accent[3])
        s.hoverBloom:SetSize(iconSize * 1.44, iconSize * 1.44)
        s.hoverBloom:SetVertexColor(theme.glow[1], theme.glow[2], theme.glow[3])
        if theme.slotTex then
            s.border:SetTexture(theme.slotTex)
            s.border:SetSize(iconSize * 1.24, iconSize * 1.24)
            s.border:SetVertexColor(1, 1, 1, SLICE_CONTENT_ALPHA)
        else
            s.border:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
            s.border:SetSize(iconSize * 1.14, iconSize * 1.14)
            s.border:SetVertexColor(theme.border[1], theme.border[2], theme.border[3], SLICE_CONTENT_ALPHA)
        end
    end
end

local function refreshResolvedActions()
    wipe(resolvedActions)
    if not activeRing then
        return
    end
    for i, action in ipairs(activeRing.actions) do
        local info = WR.DB.ResolveAction(action)
        resolvedActions[i] = info

        local slice = slices[i]
        if slice and info then
            slice.icon:SetTexture(info.icon or 134400)
            if info.texCoord then
                slice.icon:SetTexCoord(info.texCoord[1], info.texCoord[2], info.texCoord[3], info.texCoord[4])
            else
                slice.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
            end
            if not info.usable then
                if info.noMana then
                    slice.icon:SetVertexColor(0.35, 0.45, 0.95, SLICE_CONTENT_ALPHA)
                else
                    slice.icon:SetVertexColor(0.42, 0.42, 0.45, SLICE_CONTENT_ALPHA)
                end
            else
                slice.icon:SetVertexColor(1, 1, 1, SLICE_CONTENT_ALPHA)
            end

            if info.count ~= nil and not WR.Compat.IsSecret(info.count) then
                slice.countText:SetText(info.count > 0 and tostring(info.count) or "0")
                if info.count > 0 then
                    slice.countText:SetTextColor(1, 1, 1, 1)
                else
                    slice.countText:SetTextColor(1, 0.3, 0.3, 1)
                end
                slice.countText:Show()
            else
                slice.countText:Hide()
            end

            if info.cdDurationObj and slice.cooldown.SetCooldownFromDurationObject then
                pcall(slice.cooldown.SetCooldownFromDurationObject, slice.cooldown, info.cdDurationObj)
                slice.cooldown:Show()
            elseif info.cdStart and info.cdDuration
                and not WR.Compat.IsSecret(info.cdStart)
                and not WR.Compat.IsSecret(info.cdDuration)
                and info.cdDuration > 1.5 then
                slice.cooldown:SetCooldown(info.cdStart, info.cdDuration)
                slice.cooldown:Show()
            else
                slice.cooldown:Clear()
                slice.cooldown:Hide()
            end
        end
    end
end

local function updateCenterLabels(count)
    if count <= 0 then
        actionLabel:SetText(activeRing and activeRing.name or WR.L("RING_EMPTY"))
        subLabel:SetText(WR.L("NO_ACTIONS"))
        return
    end
    if hoveredIndex >= 1 and hoveredIndex <= count then
        local info = resolvedActions[hoveredIndex]
        actionLabel:SetText((info and info.name) or WR.L("ACTION_FALLBACK"))
        if info and info.count ~= nil and not WR.Compat.IsSecret(info.count) and info.count == 0 then
            subLabel:SetText(WR.L("OUT_OF_STOCK"))
        elseif isTestPreview then
            if info and info.subLabel and info.subLabel ~= "" then
                subLabel:SetText(info.subLabel .. " — " .. WR.L("PREVIEW_SUB"))
            else
                subLabel:SetText(WR.L("PREVIEW_SUB"))
            end
        elseif info and info.subLabel and info.subLabel ~= "" then
            subLabel:SetText(info.subLabel)
        else
            subLabel:SetText(activeRing and activeRing.name or "")
        end
    else
        actionLabel:SetText(WR.L("CANCEL"))
        subLabel:SetText(activeRing and activeRing.name or "")
    end
end

local function updateLayout(distScale, angleOffset, baseAlpha, dt)
    local settings = WowRingDB.settings
    local count = activeRing and #activeRing.actions or 0
    local radius = (settings.ringRadius or 110) * distScale
    local maxOpacity = (settings.opacity or 0.95) * baseAlpha
    local theme = activeTheme or WR.Themes.GetTheme(activeRing)

    displayFrame:SetAlpha(maxOpacity)

    if count > 0 then
        local step = TWO_PI / count
        for i = 1, count do
            local slice = slices[i]
            local theta = (i - 1) * step + angleOffset
            local sx = math.sin(theta) * radius
            local sy = math.cos(theta) * radius
            slice:ClearAllPoints()
            slice:SetPoint("CENTER", displayFrame, "CENTER", sx, sy)

            local isHovered = (state == "OPEN" or state == "OPENING") and (i == hoveredIndex)
            local isExecWinner = (state == "CLOSING_EXEC") and (i == execSelectedIndex)

            local targetScale = 1.0
            local targetGlow = 0.0
            if state == "OPENING" then
                targetScale = lerp(0.35, isHovered and 1.20 or 1.0, distScale)
                targetGlow = isHovered and 0.75 or 0.0
            elseif state == "OPEN" then
                targetScale = isHovered and 1.24 or 1.0
                targetGlow = isHovered and 1.0 or 0.0
            elseif state == "CLOSING_EXEC" then
                if isExecWinner then
                    targetScale = lerp(1.24, 1.54, easeOutCubic(clamp01(stateElapsed / (CLOSE_EXEC_DURATION / math.max(0.25, settings.animSpeed or 1.0)))))
                    targetGlow = 1.0
                else
                    targetScale = lerp(1.0, 0.35, 1 - distScale)
                    targetGlow = 0.0
                end
            elseif state == "CLOSING_CANCEL" then
                targetScale = lerp(1.0, 0.35, 1 - distScale)
                targetGlow = 0.0
            end

            local speed = math.min(1, dt * 20)
            slice.currentScale = lerp(slice.currentScale, targetScale, speed)
            slice.currentGlow = lerp(slice.currentGlow, targetGlow, speed)

            slice:SetScale(math.max(0.05, slice.currentScale))
            local pulse = 0.88 + 0.12 * math.sin(ambientTime * 5.5)
            local g = clamp01(slice.currentGlow)
            slice.glow:SetAlpha(clamp01(g * HOVER_GLOW_ALPHA * pulse))
            slice.hoverRim:SetAlpha(clamp01(g * HOVER_RIM_ALPHA * pulse))
            slice.hoverBloom:SetAlpha(clamp01(g * (isExecWinner and EXEC_BLOOM_ALPHA or HOVER_BLOOM_ALPHA) * pulse))

            if theme.slotTex then
                if isHovered or isExecWinner then
                    slice.border:SetVertexColor(
                        lerp(1, theme.accent[1], 0.25),
                        lerp(1, theme.accent[2], 0.25),
                        lerp(1, theme.accent[3], 0.25),
                        SLICE_CONTENT_ALPHA
                    )
                else
                    slice.border:SetVertexColor(1, 1, 1, SLICE_CONTENT_ALPHA)
                end
            else
                if isHovered or isExecWinner then
                    slice.border:SetVertexColor(
                        lerp(theme.border[1], theme.accent[1], 0.65),
                        lerp(theme.border[2], theme.accent[2], 0.65),
                        lerp(theme.border[3], theme.accent[3], 0.65),
                        SLICE_CONTENT_ALPHA
                    )
                else
                    slice.border:SetVertexColor(theme.border[1], theme.border[2], theme.border[3], SLICE_CONTENT_ALPHA)
                end
            end

            if state == "CLOSING_EXEC" and not isExecWinner then
                slice:SetAlpha(clamp01(distScale * 0.85))
            elseif (state == "OPEN" or state == "OPENING") and hoveredIndex > 0 and not isHovered then
                slice:SetAlpha(SLICE_UNHOVERED_ALPHA)
            else
                slice:SetAlpha(1.0)
            end
            slice:Show()
        end
    end

    for i = count + 1, WR.DB.MAX_ACTIONS do
        slices[i]:Hide()
    end
end

local THEME_ANIMS = {
    ARCANE_SPIN = {
        openSpeed = 1.05, openEase = "back", openSpiral = 0.56, openRingSpin = -0.38, openGlowPeak = 0.92, openAuraPeak = 0.32,
        closeSpeed = 1.05, closeExecSpin = -0.75, closeCancelSpin = 0.36, closeExecScaleEnd = 0.72, closeAuraFlash = 0.34,
        openEval = function(t)
            local wave = 0.5 + 0.5 * math.sin(t * 3.2)
            return -(t * 0.28), t * 0.42, -(t * 0.20), 1.0, 1.0 + 0.015 * math.sin(t * 3.2),
                   0.14 + 0.14 * wave, 0.08 + 0.14 * wave, 0.14 + 0.14 * wave, 1.0 + 0.08 * math.sin(t * 3.2), 0, 0
        end,
    },
    FEL_SPIN = {
        openSpeed = 1.02, openEase = "back", openSpiral = -0.52, openRingSpin = 0.40, openGlowPeak = 0.96, openAuraPeak = 0.34,
        closeSpeed = 1.04, closeExecSpin = 0.85, closeCancelSpin = -0.40, closeExecScaleEnd = 0.68, closeAuraFlash = 0.36,
        openEval = function(t)
            local fel = 0.5 + 0.5 * math.sin(t * 6.5) * math.cos(t * 2.7)
            return t * 0.24 + 0.025 * math.sin(t * 2.1), -(t * 0.34), t * 0.30, 1.0, 1.0 + 0.024 * math.sin(t * 5.0),
                   0.10 + 0.18 * fel, 0.08 + 0.26 * fel, 0.14 + 0.22 * fel, 1.02 + 0.09 * math.sin(t * 5.0), 0, 0
        end,
    },
    SHADOW_SNAP = {
        openSpeed = 1.35, openEase = "cubic", openSpiral = 0.22, openRingSpin = -0.26, openGlowPeak = 0.68, openAuraPeak = 0.28,
        closeSpeed = 1.28, closeExecSpin = -0.90, closeCancelSpin = 0.25, closeExecScaleEnd = 0.66, closeAuraFlash = 0.28,
        openEval = function(t)
            local g = math.max(0, math.cos(t * 2.4))
            local glint = g * g * g * g
            return -(t * 0.42 + 0.14 * math.sin(t * 2.4)), -(t * 0.62), -(t * 0.35), 1.0, 1.0 + 0.015 * glint,
                   0.08 + 0.24 * glint, 0.04 + 0.30 * glint, 0.08 + 0.20 * glint, 1.0 + 0.06 * glint, 0, 0
        end,
    },
    STORM_CRACKLE = {
        openSpeed = 1.18, openEase = "back", openSpiral = 0.44, openRingSpin = -0.34, openGlowPeak = 1.00, openAuraPeak = 0.38,
        closeSpeed = 1.12, closeExecSpin = -0.82, closeCancelSpin = 0.32, closeExecScaleEnd = 0.70, closeAuraFlash = 0.38,
        openEval = function(t)
            local raw = math.max(0, math.sin(t * 11.5) * math.sin(t * 4.7))
            local bolt = raw * raw
            local jx, jy = 0, 0
            if bolt > 0.40 then
                jx = math.sin(t * 83.0) * 1.4
                jy = math.cos(t * 97.0) * 1.4
            end
            return -(t * 0.34), t * 0.58, -(t * 0.48), 1.0, 1.0 + 0.022 * bolt,
                   0.10 + 0.28 * bolt, 0.06 + 0.36 * bolt, 0.10 + 0.36 * bolt, 1.04 + 0.10 * bolt, jx, jy
        end,
    },
    HOLY_RADIANCE = {
        openSpeed = 0.95, openEase = "cubic", openSpiral = 0.28, openRingSpin = 0.24, openGlowPeak = 0.98, openAuraPeak = 0.36,
        closeSpeed = 0.94, closeExecSpin = 0.46, closeCancelSpin = -0.22, closeExecScaleEnd = 1.06, closeAuraFlash = 0.38,
        openEval = function(t)
            local breath = 0.5 + 0.5 * math.sin(t * 2.4)
            return t * 0.16, -(t * 0.24), t * 0.14, 1.0, 1.0 + 0.022 * breath,
                   0.16 + 0.18 * breath, 0.10 + 0.18 * breath, 0.18 + 0.24 * breath, 1.0 + 0.12 * breath, 0, 0
        end,
    },
    DIVINE_ASCENSION = {
        openSpeed = 0.92, openEase = "cubic", openSpiral = -0.30, openRingSpin = -0.22, openGlowPeak = 0.90, openAuraPeak = 0.34,
        closeSpeed = 0.92, closeExecSpin = -0.44, closeCancelSpin = 0.20, closeExecScaleEnd = 1.12, closeAuraFlash = 0.36,
        openEval = function(t)
            local breath = 0.5 + 0.5 * math.sin(t * 1.9)
            return -(t * 0.13), t * 0.19, -(t * 0.12), 1.0 + 0.018 * math.sin(t * 1.9), 1.0 + 0.028 * math.sin(t * 1.9 - 0.6),
                   0.14 + 0.14 * breath, 0.08 + 0.12 * breath, 0.16 + 0.18 * breath, 1.0 + 0.10 * breath, 0, 0
        end,
    },
    NATURE_SWAY = {
        openSpeed = 0.96, openEase = "back", openSpiral = 0.58, openRingSpin = 0.34, openGlowPeak = 0.86, openAuraPeak = 0.28,
        closeSpeed = 0.96, closeExecSpin = 0.62, closeCancelSpin = -0.35, closeExecScaleEnd = 0.76, closeAuraFlash = 0.30,
        openEval = function(t)
            local pulse = 0.5 + 0.5 * math.sin(t * 2.2)
            return t * 0.19 + 0.09 * math.sin(t * 1.45), -(t * 0.14), t * 0.10, 1.0 + 0.014 * math.sin(t * 2.0), 1.0 + 0.018 * pulse,
                   0.10 + 0.12 * pulse, 0.08 + 0.16 * pulse, 0.12 + 0.14 * pulse, 1.0 + 0.06 * math.sin(t * 2.2), 0, 0
        end,
    },
    RETICLE_LOCK = {
        openSpeed = 1.18, openEase = "cubic", openSpiral = 0.12, openRingSpin = 0.20, openGlowPeak = 0.72, openAuraPeak = 0.30,
        closeSpeed = 1.20, closeExecSpin = 0.52, closeCancelSpin = -0.18, closeExecScaleEnd = 0.84, closeAuraFlash = 0.32,
        openEval = function(t)
            local period = 1.15
            local stepAngle = math.pi / 6
            local stepIdx = math.floor(t / period)
            local u = (t % period) / period
            local stepFrac = (u < 0.24) and easeOutBack(u / 0.24) or 1.0
            local lockFlash = 0
            if u >= 0.18 and u <= 0.44 then
                lockFlash = math.sin(((u - 0.18) / 0.26) * math.pi)
            end
            local totalAngle = (stepIdx + stepFrac) * stepAngle
            return -totalAngle, totalAngle * 0.5, -totalAngle * 0.25, 1.0, 1.0 + 0.020 * lockFlash,
                   0.08 + 0.26 * lockFlash, 0.04 + 0.24 * lockFlash, 0.08 + 0.22 * lockFlash, 1.0 + 0.08 * lockFlash, 0, 0
        end,
    },
    IRON_FORGE = {
        openSpeed = 1.10, openEase = "back", openSpiral = 0.30, openRingSpin = 0.26, openGlowPeak = 0.88, openAuraPeak = 0.30,
        closeSpeed = 1.12, closeExecSpin = 0.60, closeCancelSpin = -0.26, closeExecScaleEnd = 0.74, closeAuraFlash = 0.32,
        openEval = function(t)
            local b = math.max(0, math.sin(t * 3.6))
            local beat = b * b * b
            return t * 0.18, -(t * 0.12), t * 0.08, 1.0, 1.0 + 0.032 * beat,
                   0.08 + 0.20 * beat, 0.06 + 0.24 * beat, 0.10 + 0.24 * beat, 1.0 + 0.08 * beat, 0, 0
        end,
    },
    WAR_DRUM = {
        openSpeed = 1.14, openEase = "back", openSpiral = -0.44, openRingSpin = -0.34, openGlowPeak = 0.95, openAuraPeak = 0.36,
        closeSpeed = 1.15, closeExecSpin = -0.68, closeCancelSpin = 0.30, closeExecScaleEnd = 0.72, closeAuraFlash = 0.36,
        openEval = function(t)
            local s1 = math.max(0, math.sin(t * 4.2))
            local b1 = s1 * s1 * s1 * s1
            local s2 = math.max(0, math.sin(t * 4.2 - 0.65))
            local b2 = 0.60 * s2 * s2 * s2 * s2 * s2 * s2
            local drum = clamp01(b1 + b2)
            return -(t * 0.20 + 0.045 * math.sin(t * 4.2)), t * 0.26, -(t * 0.22), 1.0, 1.0 + 0.036 * drum,
                   0.10 + 0.26 * drum, 0.08 + 0.30 * drum, 0.12 + 0.30 * drum, 1.0 + 0.10 * drum, 0, 0
        end,
    },
    REGAL_SHIMMER = {
        openSpeed = 0.96, openEase = "cubic", openSpiral = 0.32, openRingSpin = 0.20, openGlowPeak = 0.86, openAuraPeak = 0.32,
        closeSpeed = 0.96, closeExecSpin = 0.42, closeCancelSpin = -0.22, closeExecScaleEnd = 0.80, closeAuraFlash = 0.32,
        openEval = function(t)
            local shimmer = 0.5 + 0.5 * math.sin(t * 2.6)
            return t * 0.11, -(t * 0.30), t * 0.12, 1.0, 1.0 + 0.015 * shimmer,
                   0.14 + 0.16 * shimmer, 0.08 + 0.16 * shimmer, 0.10 + 0.16 * shimmer, 1.0 + 0.06 * shimmer, 0, 0
        end,
    },
    CLASSIC = {
        openSpeed = 1.00, openEase = "back", openSpiral = 0.48, openRingSpin = 0.26, openGlowPeak = 0.84, openAuraPeak = 0.26,
        closeSpeed = 1.00, closeExecSpin = 0.48, closeCancelSpin = -0.24, closeExecScaleEnd = 0.74, closeAuraFlash = 0.28,
        openEval = function(t)
            local warm = 0.5 + 0.5 * math.sin(t * 2.2)
            return t * 0.14, -(t * 0.20), t * 0.09, 1.0, 1.0 + 0.014 * warm,
                   0.10 + 0.14 * warm, 0.06 + 0.14 * warm, 0.08 + 0.14 * warm, 1.0 + 0.05 * math.sin(t * 2.2), 0, 0
        end,
    },
}

local function setRingAndSheenOffset(jx, jy)
    ringAccent:ClearAllPoints()
    ringAccent:SetPoint("CENTER", displayFrame, "CENTER", jx or 0, jy or 0)
    ringSheen:ClearAllPoints()
    ringSheen:SetPoint("CENTER", displayFrame, "CENTER", jx or 0, jy or 0)
end

local function applyLayerRotations(ringRot, auraRot, glowRot)
    currentRingRot = ringRot or 0
    currentAuraRot = auraRot or 0
    currentGlowRot = glowRot or 0
    ringAccent:SetRotation(currentRingRot % TWO_PI)
    ringSheen:SetRotation(currentRingRot % TWO_PI)
    ringAura:SetRotation(currentAuraRot % TWO_PI)
    centerGlow:SetRotation(currentGlowRot % TWO_PI)
end

local function onUpdate(_, dt)
    if state == "HIDDEN" then
        return
    end

    local settings = WowRingDB.settings
    local speedMult = math.max(0.4, settings.animSpeed or 1.0)
    local animEnabled = (settings.ambientAnim ~= false)
    local count = activeRing and #activeRing.actions or 0

    stateElapsed = stateElapsed + dt
    if animEnabled then
        ambientTime = ambientTime + dt * speedMult
    end
    local ambientStyle = activeTheme and activeTheme.ambientStyle or "CLASSIC"
    local profile = THEME_ANIMS[ambientStyle] or THEME_ANIMS.CLASSIC

    if state == "OPENING" or state == "OPEN" then
        local cx, cy = getCursorInUIParent()
        local dx = cx - originX
        local dy = cy - originY
        local newHover, rawAngle = computeSelection(dx, dy, count, settings.deadzone or 30)
        hoveredIndex = newHover

        if not pointerInitialized then
            smoothedPointerAngle = rawAngle
            pointerInitialized = true
        else
            local diff = shortestAngleDelta(smoothedPointerAngle, rawAngle)
            smoothedPointerAngle = (smoothedPointerAngle + diff * math.min(1, dt * 24)) % TWO_PI
        end

        pointerTex:SetRotation(-smoothedPointerAngle)
        if hoveredIndex > 0 then
            pointerTex:SetAlpha(0.95)
        else
            pointerTex:SetAlpha(0.18)
        end

        refreshTimer = refreshTimer + dt
        if refreshTimer >= 0.12 then
            refreshTimer = 0
            pcall(refreshResolvedActions)
        end
        updateCenterLabels(count)

        if isTestPreview then
            testExpireTimer = testExpireTimer - dt
            if testExpireTimer <= 0 then
                RingUI.Close(0, true)
                return
            end
        end
    end

    if state == "OPENING" then
        local styleMult = animEnabled and profile.openSpeed or 1.0
        local dur = OPEN_BASE_DURATION / (speedMult * styleMult)
        local t = clamp01(stateElapsed / dur)
        local radScale = (animEnabled and profile.openEase == "cubic") and easeOutCubic(t) or easeOutBack(t)
        local spiralAmt = animEnabled and profile.openSpiral or SPIRAL_OFFSET_RAD
        local spiral = (1 - easeOutCubic(t)) * spiralAmt
        local ringScale = lerp(0.58, 1.0, radScale)

        ringBase:SetScale(ringScale)
        ringAccent:SetScale(ringScale)
        ringAura:SetScale(ringScale)
        ringSheen:SetScale(ringScale)
        centerHub:SetScale(lerp(0.60, 1.0, radScale))

        local pulse = math.sin(t * math.pi)
        if animEnabled then
            local ringRot = (1 - easeOutCubic(t)) * profile.openRingSpin
            local auraRot = -ringRot * 1.4
            applyLayerRotations(ringRot, auraRot, ringRot * 0.6)
            ringAura:SetAlpha(clamp01(pulse * profile.openAuraPeak * RING_AURA_SCALE))
            ringSheen:SetAlpha(clamp01(pulse * (profile.openAuraPeak * 0.85) * RING_SHEEN_SCALE))
            centerGlow:SetAlpha(clamp01(pulse * profile.openGlowPeak))
        else
            applyLayerRotations(0, 0, 0)
            ringAura:SetAlpha(0)
            ringSheen:SetAlpha(0)
            centerGlow:SetAlpha(pulse * 0.75)
        end
        centerGlow:SetScale(lerp(0.65, 1.65, easeOutCubic(t)))

        updateLayout(radScale, spiral, easeOutCubic(t), dt)

        if t >= 1 then
            state = "OPEN"
            stateElapsed = 0
            ambientTime = 0
            ringBase:SetScale(1)
            ringAccent:SetScale(1)
            ringAura:SetScale(1)
            ringSheen:SetScale(1)
            centerHub:SetScale(1)
            applyLayerRotations(0, 0, 0)
            if not animEnabled then
                ringAura:SetAlpha(0)
                ringSheen:SetAlpha(0)
                centerGlow:SetAlpha(0)
            end
        end
    elseif state == "OPEN" then
        if animEnabled then
            local ringRot, auraRot, glowRot, rScale, hScale, auraA, sheenA, glowA, glowS, jx, jy = profile.openEval(ambientTime)
            if hoveredIndex > 0 then
                glowA = glowA + 0.10
                auraA = auraA + 0.07
                sheenA = sheenA + 0.07
            end
            ringBase:SetScale(1)
            ringAccent:SetScale(rScale)
            ringAura:SetScale(rScale)
            ringSheen:SetScale(rScale)
            centerHub:SetScale(hScale)
            setRingAndSheenOffset(jx, jy)
            applyLayerRotations(ringRot, auraRot, glowRot)
            ringAura:SetAlpha(clamp01(auraA * RING_AURA_SCALE))
            ringSheen:SetAlpha(clamp01(sheenA * RING_SHEEN_SCALE))
            centerGlow:SetAlpha(clamp01(glowA))
            centerGlow:SetScale(glowS)
        else
            ringBase:SetScale(1)
            ringAccent:SetScale(1)
            ringAura:SetScale(1)
            ringSheen:SetScale(1)
            centerHub:SetScale(1)
            setRingAndSheenOffset(0, 0)
            applyLayerRotations(0, 0, 0)
            ringAura:SetAlpha(0)
            ringSheen:SetAlpha(0)
            centerGlow:SetAlpha(hoveredIndex > 0 and 0.18 or 0.06)
            centerGlow:SetScale(1.0)
        end

        updateLayout(1.0, 0.0, 1.0, dt)
    elseif state == "CLOSING_EXEC" then
        local styleMult = animEnabled and profile.closeSpeed or 1.0
        local dur = CLOSE_EXEC_DURATION / (speedMult * styleMult)
        local t = clamp01(stateElapsed / dur)
        local eq = easeInQuad(t)
        local collapse = 1 - eq
        local ringEnd = animEnabled and profile.closeExecScaleEnd or 0.72
        local rScale = lerp(1.0, ringEnd, eq)
        ringBase:SetScale(lerp(1.0, 0.72, eq))
        ringAccent:SetScale(rScale)
        ringAura:SetScale(rScale)
        ringSheen:SetScale(rScale)
        centerHub:SetScale(lerp(1.0, 0.72, eq))

        if animEnabled then
            local spin = easeOutCubic(t)
            local ringRot = closeStartRingRot + profile.closeExecSpin * spin
            local auraRot = closeStartAuraRot - profile.closeExecSpin * 1.3 * spin
            local glowRot = closeStartGlowRot + profile.closeExecSpin * 0.6 * spin
            applyLayerRotations(ringRot, auraRot, glowRot)
            local flash = math.sin(t * math.pi)
            ringAura:SetAlpha(clamp01(flash * profile.closeAuraFlash * RING_AURA_SCALE))
            ringSheen:SetAlpha(clamp01((1 - t) * profile.closeAuraFlash * RING_SHEEN_SCALE))
            centerGlow:SetAlpha((1 - t) * 0.65)
        else
            ringAura:SetAlpha(0)
            ringSheen:SetAlpha(0)
            centerGlow:SetAlpha((1 - t) * 0.55)
        end
        centerGlow:SetScale(lerp(1.0, 1.45, t))
        pointerTex:SetAlpha(0)

        updateLayout(lerp(0.35, 1.0, collapse), 0, 1 - eq, dt)

        if t >= 1 then
            state = "HIDDEN"
            displayFrame:Hide()
        end
    elseif state == "CLOSING_CANCEL" then
        local styleMult = animEnabled and profile.closeSpeed or 1.0
        local dur = CLOSE_CANCEL_DURATION / (speedMult * styleMult)
        local t = clamp01(stateElapsed / dur)
        local eq = easeInQuad(t)
        local collapse = 1 - eq
        local rScale = lerp(1.0, 0.60, eq)
        ringBase:SetScale(rScale)
        ringAccent:SetScale(rScale)
        ringAura:SetScale(rScale)
        ringSheen:SetScale(rScale)
        centerHub:SetScale(rScale)

        if animEnabled then
            local ringRot = closeStartRingRot + profile.closeCancelSpin * eq
            local auraRot = closeStartAuraRot - profile.closeCancelSpin * 1.2 * eq
            applyLayerRotations(ringRot, auraRot, closeStartGlowRot)
            ringAura:SetAlpha(clamp01((1 - t) * 0.16 * RING_AURA_SCALE))
            ringSheen:SetAlpha(clamp01((1 - t) * 0.14 * RING_SHEEN_SCALE))
        else
            ringAura:SetAlpha(0)
            ringSheen:SetAlpha(0)
        end
        centerGlow:SetAlpha(0)
        pointerTex:SetAlpha(0)

        local cancelSpiral = animEnabled and -profile.openSpiral * 0.45 or -0.22
        updateLayout(collapse, eq * cancelSpiral, 1 - eq, dt)

        if t >= 1 then
            state = "HIDDEN"
            displayFrame:Hide()
        end
    end
end

function RingUI.Initialize()
    if displayFrame then
        return
    end

    displayFrame = CreateFrame("Frame", "WowRingDisplayFrame", UIParent)
    displayFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    displayFrame:SetFrameLevel(50)
    displayFrame:SetSize(512, 512)
    displayFrame:EnableMouse(false)
    displayFrame:Hide()

    ringBase = displayFrame:CreateTexture(nil, "BACKGROUND")
    ringBase:SetTexture(WR.Themes.MEDIA_PATH .. "RingBase.tga")
    ringBase:SetPoint("CENTER")

    ringAccent = displayFrame:CreateTexture(nil, "BORDER")
    ringAccent:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
    ringAccent:SetPoint("CENTER")

    ringAura = displayFrame:CreateTexture(nil, "BORDER", nil, 2)
    ringAura:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
    ringAura:SetBlendMode("ADD")
    ringAura:SetPoint("CENTER")
    ringAura:SetAlpha(0)

    ringSheen = displayFrame:CreateTexture(nil, "BORDER", nil, 3)
    ringSheen:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
    ringSheen:SetBlendMode("ADD")
    ringSheen:SetPoint("CENTER")
    ringSheen:SetAlpha(0)

    centerGlow = displayFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    centerGlow:SetTexture(WR.Themes.MEDIA_PATH .. "CenterGlow.tga")
    centerGlow:SetBlendMode("ADD")
    centerGlow:SetPoint("CENTER")
    centerGlow:SetAlpha(0)

    centerHub = displayFrame:CreateTexture(nil, "ARTWORK", nil, 2)
    centerHub:SetTexture(WR.Themes.MEDIA_PATH .. "CenterHub.tga")
    centerHub:SetPoint("CENTER")

    centerCrest = displayFrame:CreateTexture(nil, "OVERLAY", nil, 1)
    centerCrest:SetPoint("CENTER", centerHub, "CENTER", 0, 0)

    pointerHolder = CreateFrame("Frame", nil, displayFrame)
    pointerHolder:SetPoint("CENTER")
    pointerHolder:EnableMouse(false)

    pointerTex = pointerHolder:CreateTexture(nil, "OVERLAY", nil, 3)
    pointerTex:SetTexture(WR.Themes.MEDIA_PATH .. "Pointer.tga")
    pointerTex:SetAllPoints(pointerHolder)

    actionLabel = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    actionLabel:SetPoint("TOP", centerHub, "BOTTOM", 0, -10)
    actionLabel:SetShadowOffset(1, -1)
    actionLabel:SetShadowColor(0, 0, 0, 0.95)
    WR.Fonts.Register(actionLabel, 16, "OUTLINE")

    subLabel = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subLabel:SetPoint("TOP", actionLabel, "BOTTOM", 0, -2)
    subLabel:SetTextColor(0.75, 0.78, 0.84, 0.9)
    subLabel:SetShadowOffset(1, -1)
    subLabel:SetShadowColor(0, 0, 0, 0.95)
    WR.Fonts.Register(subLabel, 11, "OUTLINE")

    for i = 1, WR.DB.MAX_ACTIONS do
        slices[i] = createSliceButton(displayFrame, i)
    end

    displayFrame:SetScript("OnUpdate", onUpdate)
end

function RingUI.Open(ringId, ox, oy)
    if InCombatLockdown() and WowRingDB and WowRingDB.settings and WowRingDB.settings.allowInCombat == false then
        return
    end

    if not displayFrame then
        RingUI.Initialize()
    end

    local ring = WR.DB.GetRingById(ringId)
    if not ring then
        return
    end

    isTestPreview = false
    testExpireTimer = 0
    activeRing = ring
    activeTheme = WR.Themes.GetTheme(ring)

    if ox and oy and not WR.Compat.IsSecret(ox) and not WR.Compat.IsSecret(oy) then
        originX, originY = ox, oy
    else
        originX, originY = getCursorInUIParent()
    end

    displayFrame:ClearAllPoints()
    displayFrame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", originX, originY)

    applyThemeAndSizes()
    pcall(refreshResolvedActions)

    hoveredIndex = 0
    execSelectedIndex = 0
    pointerInitialized = false
    refreshTimer = 0
    ambientTime = 0
    currentRingRot = 0
    currentAuraRot = 0
    currentGlowRot = 0
    closeStartRingRot = 0
    closeStartAuraRot = 0
    closeStartGlowRot = 0
    setRingAndSheenOffset(0, 0)
    applyLayerRotations(0, 0, 0)
    ringAura:SetAlpha(0)
    ringSheen:SetAlpha(0)
    ringAura:SetScale(1)
    ringSheen:SetScale(1)
    state = "OPENING"
    stateElapsed = 0

    for i = 1, WR.DB.MAX_ACTIONS do
        slices[i].currentScale = 0.35
        slices[i].currentGlow = 0
    end

    updateCenterLabels(#activeRing.actions)
    displayFrame:SetAlpha(0.01)
    displayFrame:Show()

    if WowRingDB.settings.playSound then
        WR.Compat.PlayOpenSound(activeTheme)
    end
end

function RingUI.OpenTest(ringId)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    RingUI.Open(ringId, (w or 1920) * 0.5, (h or 1080) * 0.5)
    isTestPreview = true
    testExpireTimer = 3.5
end

function RingUI.Close(selectedIdx, cancelled)
    if state == "HIDDEN" then
        return
    end
    isTestPreview = false
    stateElapsed = 0
    closeStartRingRot = currentRingRot
    closeStartAuraRot = currentAuraRot
    closeStartGlowRot = currentGlowRot
    setRingAndSheenOffset(0, 0)
    if not cancelled and selectedIdx and selectedIdx > 0 then
        execSelectedIndex = selectedIdx
        state = "CLOSING_EXEC"
    else
        execSelectedIndex = 0
        state = "CLOSING_CANCEL"
    end
end
