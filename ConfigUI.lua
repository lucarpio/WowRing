local addonName, WR = ...

local ConfigUI = {}
WR.ConfigUI = ConfigUI

local mainFrame = nil
local tabButtons = {}
local tabPanels = {}
local currentTab = 1

local selectedRingId = nil
local selectedActionIndex = 0
local isListeningKeybind = false

local ringListButtons = {}
local actionListButtons = {}
local previewSlices = {}

-- Common Actions Palette state & pooled widgets
local expandedGroups = {
    consumables = true,
    utility = true,
    leader = false,
    raid_markers = false,
}
local commonGroupHeaders = {}
local commonActionRows = {}
local draggingCommonAction = nil
local dragGhost = nil

-- References populated during Initialize()
local ui = {
    staticButtons = {},
}

local function formatConfigTitle()
    local raw = WR.L("CONFIG_TITLE")
    if WR.Skin and WR.Skin.IsActive() then
        local clean = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local suffix = clean:match("—%s*(.+)$") or clean:match("%-%s*(.+)$")
        return WR.Skin.FormatBrandedTitle(suffix)
    end
    return raw
end

local BACKDROP_DARK = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local BACKDROP_SUB = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function applyDarkBackdrop(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB)
    if not frame.SetBackdrop and BackdropTemplateMixin then
        Mixin(frame, BackdropTemplateMixin)
    end
    if frame.SetBackdrop then
        frame:SetBackdrop(BACKDROP_SUB)
        frame:SetBackdropColor(bgR or 0.07, bgG or 0.08, bgB or 0.11, bgA or 0.94)
        frame:SetBackdropBorderColor(borderR or 0.25, borderG or 0.30, borderB or 0.38, 0.9)
    end
end

local function styleButton(btn)
    local fs = btn:GetFontString()
    if fs then
        fs:SetFontObject("GameFontNormalSmall")
    end
    return btn
end

local function setIconTextureAndCrop(tex, iconPath, texCoord, defaultInset)
    tex:SetTexture(iconPath or 134400)
    if texCoord then
        tex:SetTexCoord(texCoord[1], texCoord[2], texCoord[3], texCoord[4])
    else
        local pad = defaultInset or 0.06
        tex:SetTexCoord(pad, 1 - pad, pad, 1 - pad)
    end
end

local function createDropdown(parent, width, itemsOrProvider, getValue, onSelect, frameName)
    local dd = CreateFrame("Frame", frameName, parent, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(dd, width)

    local function getItems()
        if type(itemsOrProvider) == "function" then
            return itemsOrProvider()
        end
        return itemsOrProvider
    end

    local function initMenu(self, level)
        local current = getValue()
        for _, item in ipairs(getItems()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = item.label
            info.value = item.value
            info.checked = (current == item.value)
            info.func = function()
                UIDropDownMenu_SetSelectedValue(dd, item.value)
                UIDropDownMenu_SetText(dd, item.label)
                onSelect(item.value)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end

    dd.Refresh = function()
        local items = getItems()
        UIDropDownMenu_Initialize(dd, initMenu)
        local cur = getValue()
        for _, item in ipairs(items) do
            if item.value == cur then
                UIDropDownMenu_SetSelectedValue(dd, item.value)
                UIDropDownMenu_SetText(dd, item.label)
                return
            end
        end
    end

    dd.Refresh()
    return dd
end

local function createSlider(parent, labelKey, minVal, maxVal, step, formatFn, getVal, setVal)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(290, 44)

    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(WR.L(labelKey))
    WR.Fonts.Register(title, 11)
    container.title = title
    container.labelKey = labelKey

    local valueText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valueText:SetPoint("TOPRIGHT", 0, 0)
    WR.Fonts.Register(valueText, 11)
    container.valueText = valueText

    local slider = CreateFrame("Slider", nil, container, "OptionsSliderTemplate")
    container.slider = slider
    slider:SetPoint("TOPLEFT", 0, -16)
    slider:SetPoint("TOPRIGHT", 0, -16)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    if slider.Low then slider.Low:Hide() end
    if slider.High then slider.High:Hide() end
    if slider.Text then slider.Text:Hide() end

    local suppress = false
    slider:SetScript("OnValueChanged", function(_, val)
        val = math.floor((val / step) + 0.5) * step
        valueText:SetText(formatFn(val))
        if not suppress then
            setVal(val)
        end
    end)

    container.Refresh = function()
        suppress = true
        title:SetText(WR.L(container.labelKey))
        local v = getVal()
        slider:SetValue(v)
        valueText:SetText(formatFn(v))
        suppress = false
    end

    return container
end

local function ensureSelection()
    local rings = WR.DB.GetAllRings()
    if #rings == 0 then
        selectedRingId = nil
        selectedActionIndex = 0
        return nil
    end
    local ring = WR.DB.GetRingById(selectedRingId)
    if not ring then
        ring = rings[1]
        selectedRingId = ring.id
        selectedActionIndex = (#ring.actions > 0) and 1 or 0
    else
        if #ring.actions == 0 then
            selectedActionIndex = 0
        elseif selectedActionIndex < 1 or selectedActionIndex > #ring.actions then
            selectedActionIndex = 1
        end
    end
    return ring
end

local function stopKeybindCapture()
    if not isListeningKeybind then
        return
    end
    isListeningKeybind = false
    if ui.keybindCatcher then
        ui.keybindCatcher:Hide()
    end
    ConfigUI.RefreshRingDetail()
end

local function startKeybindCapture()
    local ring = ensureSelection()
    if not ring or not ui.keybindCatcher then
        return
    end
    isListeningKeybind = true
    ui.keybindBtn:SetText(WR.L("KEYBIND_PRESS"))
    ui.keybindCatcher:Show()
end

local function formatBindingCombo(key)
    if not key or key == "" then
        return ""
    end
    if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
        return nil
    end
    local mods = ""
    if IsAltKeyDown() then mods = mods .. "ALT-" end
    if IsControlKeyDown() then mods = mods .. "CTRL-" end
    if IsShiftKeyDown() then mods = mods .. "SHIFT-" end
    return mods .. key
end

local function resetDropHint()
    if ui.dropHint then
        ui.dropHint:SetText(WR.L("DROP_TIP"))
        ui.dropHint:SetTextColor(0.55, 0.58, 0.65)
    end
end

local function addCommonAction(templateAction)
    local ring = ensureSelection()
    if not ring or not templateAction then
        return
    end
    local resolved = WR.DB.ResolveAction(templateAction)
    local copy = {
        kind = templateAction.kind,
        id = templateAction.id,
        name = (resolved and resolved.name) or templateAction.name,
        icon = (resolved and resolved.icon) or templateAction.icon,
    }
    local ok, err = WR.DB.AddAction(ring.id, copy)
    if ok then
        selectedActionIndex = #ring.actions
        resetDropHint()
        WR.SecureEngine.RebuildBindings()
        ConfigUI.Refresh()
    elseif err then
        print("|cffff5555WowRing:|r " .. err)
    end
end

local function buildRaidMarkerActions()
    local list = {}
    local order = { 8, 7, 6, 4, 3, 5, 2, 1 }
    for _, rmId in ipairs(order) do
        list[#list + 1] = {
            kind = "raid_marker",
            id = rmId,
        }
    end
    list[#list + 1] = { kind = "raid_marker_clear" }
    return list
end

local function addAllGroupActions(groupKey)
    local ring = ensureSelection()
    if not ring or groupKey ~= "raid_markers" then
        return
    end
    local list = buildRaidMarkerActions()
    local added, hitLimit = WR.DB.AddActionsBatch(ring.id, list)
    if added > 0 then
        selectedActionIndex = #ring.actions
        resetDropHint()
        WR.SecureEngine.RebuildBindings()
        ConfigUI.Refresh()
    end
    if hitLimit then
        print("|cffffcc55WowRing:|r " .. WR.L("MSG_RING_FULL_LIMIT", added))
    elseif added > 0 then
        print("|cff00d1ffWowRing:|r " .. WR.L("MSG_BATCH_ADDED", added))
    else
        print("|cffff5555WowRing:|r " .. WR.L("ERR_MAX_ACTIONS"))
    end
end

local function handleCursorDrop()
    local ring = ensureSelection()
    if not ring then
        return
    end

    local kind, a, b, c = GetCursorInfo()
    if not kind then
        return
    end

    local action = nil
    if kind == "spell" then
        local spellID = WR.Compat.GetSpellIDFromCursor(a, b, c)
        local info = spellID and WR.Compat.GetSpellInfo(spellID)
        if info and info.name then
            action = {
                kind = "spell",
                id = info.spellID or spellID,
                name = info.name,
                icon = info.iconID or 134400,
            }
        end
    elseif kind == "item" then
        local itemID = a
        local itemName, _, _, _, _, _, _, _, _, itemIcon = WR.Compat.GetItemInfo(itemID)
        if not itemIcon and itemID then
            local _, _, _, _, instantIcon = WR.Compat.GetItemInfoInstant(itemID)
            itemIcon = instantIcon
        end
        if itemID then
            action = {
                kind = "item",
                id = itemID,
                name = itemName or WR.L("ITEM_FALLBACK", tostring(itemID)),
                icon = itemIcon or 134400,
            }
        end
    elseif kind == "macro" then
        local macroIndex = a
        local macroName, macroIcon = GetMacroInfo(macroIndex)
        if macroName then
            action = {
                kind = "macro",
                id = macroName,
                name = macroName,
                icon = macroIcon or 134400,
            }
        end
    end

    if action then
        local ok, err = WR.DB.AddAction(ring.id, action)
        ClearCursor()
        if ok then
            selectedActionIndex = #ring.actions
            resetDropHint()
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
        elseif err then
            print("|cffff5555WowRing:|r " .. err)
        end
    end
end

local function ensureDragGhost()
    if dragGhost then
        return dragGhost
    end
    dragGhost = CreateFrame("Frame", "WowRingDragGhost", UIParent)
    dragGhost:SetSize(34, 34)
    dragGhost:SetFrameStrata("TOOLTIP")
    dragGhost:EnableMouse(false)
    dragGhost:Hide()

    local icon = dragGhost:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(dragGhost)
    dragGhost.icon = icon

    local border = dragGhost:CreateTexture(nil, "OVERLAY")
    border:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
    border:SetSize(40, 40)
    border:SetPoint("CENTER")
    border:SetVertexColor(0.35, 0.85, 1.0, 0.95)

    dragGhost:SetScript("OnUpdate", function(self)
        local cx, cy = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale() or 1
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / scale, cy / scale)
    end)

    return dragGhost
end

local function refreshPreview(ring)
    local theme = WR.Themes.GetTheme(ring)
    if theme.ringTex then
        ui.previewRingAccent:SetTexture(theme.ringTex)
        ui.previewRingAccent:SetVertexColor(1, 1, 1, 0.44)
    else
        ui.previewRingAccent:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
        ui.previewRingAccent:SetVertexColor(theme.primary[1], theme.primary[2], theme.primary[3], 0.42)
    end
    if theme.hubTex then
        ui.previewHub:SetTexture(theme.hubTex)
        ui.previewHub:SetVertexColor(1, 1, 1, 1)
        ui.previewCrest:Hide()
    else
        ui.previewHub:SetTexture(WR.Themes.MEDIA_PATH .. "CenterHub.tga")
        ui.previewHub:SetVertexColor(0.95, 0.95, 0.98, 1)
        WR.Themes.ApplyCrestTexture(ui.previewCrest, theme)
        ui.previewCrest:Show()
    end

    local count = ring and #ring.actions or 0
    if count == 0 then
        ui.previewEmptyText:Show()
    else
        ui.previewEmptyText:Hide()
    end

    local previewRadius = 70
    local twoPi = 2 * math.pi
    for i = 1, WR.DB.MAX_ACTIONS do
        local btn = previewSlices[i]
        if ring and i <= count then
            local resolved = WR.DB.ResolveAction(ring.actions[i])
            local theta = (i - 1) * (twoPi / count)
            local sx = math.sin(theta) * previewRadius
            local sy = math.cos(theta) * previewRadius
            btn:ClearAllPoints()
            btn:SetPoint("CENTER", ui.previewBox, "CENTER", sx, sy)
            setIconTextureAndCrop(btn.icon, resolved and resolved.icon, resolved and resolved.texCoord, 0.06)

            if theme.slotTex then
                btn.border:SetTexture(theme.slotTex)
                btn.border:SetSize(40, 40)
            else
                btn.border:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
                btn.border:SetSize(37, 37)
            end

            if i == selectedActionIndex then
                btn:SetScale(1.16)
                if theme.slotTex then
                    local r = 1 + (theme.accent[1] - 1) * 0.25
                    local g = 1 + (theme.accent[2] - 1) * 0.25
                    local b = 1 + (theme.accent[3] - 1) * 0.25
                    btn.border:SetVertexColor(r, g, b, 1)
                else
                    btn.border:SetVertexColor(theme.accent[1], theme.accent[2], theme.accent[3], 1)
                end
                btn.glow:SetVertexColor(theme.glow[1], theme.glow[2], theme.glow[3])
                btn.glow:SetAlpha(0.32)
                if btn.hoverRim then
                    btn.hoverRim:SetVertexColor(theme.accent[1], theme.accent[2], theme.accent[3], 0.28)
                end
            else
                btn:SetScale(1.0)
                if theme.slotTex then
                    btn.border:SetVertexColor(1, 1, 1, 1)
                else
                    btn.border:SetVertexColor(theme.border[1], theme.border[2], theme.border[3], 1)
                end
                btn.glow:SetAlpha(0)
                if btn.hoverRim then
                    btn.hoverRim:SetAlpha(0)
                end
            end
            btn:Show()
        else
            btn:Hide()
        end
    end
end

local function getActionTag(kind)
    if kind == "smart_food" then return WR.L("TAG_FOOD")
    elseif kind == "smart_drink" then return WR.L("TAG_DRINK")
    elseif kind == "smart_hp_potion" then return WR.L("TAG_HP")
    elseif kind == "smart_mp_potion" then return WR.L("TAG_MP")
    elseif kind == "smart_bandage" then return WR.L("TAG_BANDAGE")
    elseif kind == "smart_mount" then return WR.L("TAG_MOUNT")
    elseif kind == "ready_check" or kind == "pull_countdown" or kind == "pull_countdown_5" then return WR.L("TAG_LEADER")
    elseif kind == "raid_marker" or kind == "raid_marker_clear" then return WR.L("TAG_RM")
    elseif kind == "world_marker" or kind == "world_marker_clear" then return WR.L("TAG_WM")
    elseif kind == "macro" then return WR.L("TAG_MACRO")
    end
    return ""
end

function ConfigUI.RefreshCommonActions()
    if not ui.commonContent then
        return
    end

    local hasRing = ensureSelection() ~= nil

    for _, g in ipairs(commonGroupHeaders) do g:Hide() end
    for _, r in ipairs(commonActionRows) do r:Hide() end

    local grpIdx, rowIdx = 0, 0
    local y = 0

    local function addActionRow(templateAction, indent)
        rowIdx = rowIdx + 1
        local row = commonActionRows[rowIdx]
        if not row then
            row = CreateFrame("Button", nil, ui.commonContent)
            row:SetHeight(25)
            applyDarkBackdrop(row, 0.10, 0.11, 0.15, 0.9, 0.22, 0.26, 0.34)
            row:RegisterForDrag("LeftButton")

            row.icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
            row.icon:SetSize(18, 18)
            row.icon:SetPoint("LEFT", 4, 0)

            row.addBtn = styleButton(CreateFrame("Button", nil, row, "UIPanelButtonTemplate"))
            row.addBtn:SetSize(22, 20)
            row.addBtn:SetPoint("RIGHT", -3, 0)
            row.addBtn:SetText("+")
            row.addBtn:SetScript("OnClick", function(self)
                addCommonAction(self:GetParent().actionData)
            end)

            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.label:SetPoint("RIGHT", row.addBtn, "LEFT", -4, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            WR.Fonts.Register(row.label, 11)

            row:SetScript("OnDragStart", function(self)
                if not ensureSelection() or not self.actionData then
                    return
                end
                local resolved = WR.DB.ResolveAction(self.actionData)
                draggingCommonAction = self.actionData
                local ghost = ensureDragGhost()
                setIconTextureAndCrop(ghost.icon, resolved and resolved.icon, resolved and resolved.texCoord, 0.06)
                ghost:Show()
            end)

            row:SetScript("OnDragStop", function()
                if dragGhost then
                    dragGhost:Hide()
                end
                if draggingCommonAction then
                    local overPreview = ui.previewBox and ui.previewBox:IsMouseOver()
                    local overSlots = ui.actScroll and ui.actScroll:IsMouseOver()
                    if overPreview or overSlots then
                        addCommonAction(draggingCommonAction)
                    end
                    draggingCommonAction = nil
                end
            end)

            if WR.Skin and WR.Skin.IsActive() then
                WR.Skin.SkinRow(row)
                WR.Skin.SkinButton(row.addBtn, true)
            end

            commonActionRows[rowIdx] = row
        end

        local leftPad = indent or 0
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", leftPad, -y)
        row:SetWidth(210 - leftPad)

        local resolved = WR.DB.ResolveAction(templateAction)
        row.actionData = templateAction
        setIconTextureAndCrop(row.icon, resolved and resolved.icon, resolved and resolved.texCoord, 0.08)
        row.label:SetText((resolved and (resolved.listName or resolved.name)) or templateAction.name or WR.L("ACTION_FALLBACK"))
        row.addBtn:SetEnabled(hasRing)
        row:Show()
        y = y + 27
    end

    local function addCollapsibleGroup(groupKey, labelKey, tipKey, actionsList, showAddAll)
        grpIdx = grpIdx + 1
        local grp = commonGroupHeaders[grpIdx]
        if not grp then
            grp = CreateFrame("Frame", nil, ui.commonContent)
            grp:SetSize(210, 24)
            applyDarkBackdrop(grp, 0.13, 0.16, 0.22, 0.95, 0.28, 0.34, 0.45)

            grp.toggleBtn = CreateFrame("Button", nil, grp)
            grp.toggleBtn:SetPoint("TOPLEFT", 4, 0)
            grp.toggleBtn:SetPoint("BOTTOMRIGHT", -58, 0)

            grp.label = grp.toggleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            grp.label:SetAllPoints(grp.toggleBtn)
            grp.label:SetJustifyH("LEFT")
            grp.label:SetTextColor(1.0, 0.86, 0.42)
            WR.Fonts.Register(grp.label, 11)

            grp.toggleBtn:SetScript("OnClick", function()
                local k = grp.groupKey
                expandedGroups[k] = not expandedGroups[k]
                ConfigUI.RefreshCommonActions()
            end)

            grp.addAllBtn = styleButton(CreateFrame("Button", nil, grp, "UIPanelButtonTemplate"))
            grp.addAllBtn:SetSize(54, 20)
            grp.addAllBtn:SetPoint("RIGHT", -2, 0)
            grp.addAllBtn:SetScript("OnClick", function()
                addAllGroupActions(grp.groupKey)
            end)
            grp.addAllBtn:SetScript("OnEnter", function(self)
                if grp.tipKey then
                    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                    GameTooltip:SetText(WR.L(grp.tipKey), 1, 1, 1, 1, true)
                    GameTooltip:Show()
                end
            end)
            grp.addAllBtn:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            if WR.Skin and WR.Skin.IsActive() then
                WR.Skin.SkinRow(grp, { isGroup = true })
                WR.Skin.SkinButton(grp.addAllBtn, true)
                WR.Skin.RegisterAccentText(grp.label)
            end

            commonGroupHeaders[grpIdx] = grp
        end

        local isExpanded = expandedGroups[groupKey] == true
        grp.groupKey = groupKey
        grp.tipKey = tipKey
        grp:ClearAllPoints()
        grp:SetPoint("TOPLEFT", 0, -y)
        grp.label:SetText((isExpanded and "[-] " or "[+] ") .. WR.L(labelKey))
        grp.toggleBtn:ClearAllPoints()
        grp.toggleBtn:SetPoint("TOPLEFT", 4, 0)
        if showAddAll then
            grp.toggleBtn:SetPoint("BOTTOMRIGHT", -58, 0)
            grp.addAllBtn:SetText(WR.L("BTN_ADD_ALL"))
            grp.addAllBtn:SetEnabled(hasRing)
            grp.addAllBtn:Show()
        else
            grp.toggleBtn:SetPoint("BOTTOMRIGHT", -4, 0)
            grp.addAllBtn:Hide()
        end
        grp:Show()
        y = y + 26

        if isExpanded then
            for _, act in ipairs(actionsList) do
                addActionRow(act, 6)
            end
            y = y + 2
        end
    end

    -- 1. Consumables (Auto)
    addCollapsibleGroup("consumables", "CAT_CONSUMABLES", nil, {
        { kind = "smart_food" },
        { kind = "smart_drink" },
        { kind = "smart_hp_potion" },
        { kind = "smart_mp_potion" },
        { kind = "smart_bandage" },
    }, false)

    -- 2. Travel & Utility
    addCollapsibleGroup("utility", "CAT_UTILITY", nil, {
        { kind = "smart_mount" },
        { kind = "hearthstone", id = 6948 },
    }, false)

    -- 3. Leader Tools
    addCollapsibleGroup("leader", "CAT_LEADER", nil, {
        { kind = "ready_check" },
        { kind = "pull_countdown" },
        { kind = "pull_countdown_5" },
    }, false)

    -- 4. Collapsible Raid Markers + "+ All"
    addCollapsibleGroup("raid_markers", "CAT_RAID_MARKERS", "TIP_ADD_ALL_RAID", buildRaidMarkerActions(), true)

    ui.commonContent:SetHeight(math.max(120, y + 6))
end

function ConfigUI.RefreshLocale()
    if not mainFrame then
        return
    end
    ui.title:SetText(formatConfigTitle())
    ui.combatBanner:SetText(WR.L("COMBAT_BANNER"))
    if tabButtons[1] and tabButtons[1].label then
        tabButtons[1].label:SetText(WR.L("TAB_RINGS"))
    end
    if tabButtons[2] and tabButtons[2].label then
        tabButtons[2].label:SetText(WR.L("TAB_APPEARANCE"))
    end
    if tabButtons[3] and tabButtons[3].label then
        tabButtons[3].label:SetText(WR.L("TAB_CONSUMABLES"))
    end

    ui.listHeader:SetText(WR.L("YOUR_RINGS"))
    ui.newBtn:SetText(WR.L("BTN_NEW"))
    ui.dupBtn:SetText(WR.L("BTN_DUPLICATE"))
    ui.delBtn:SetText(WR.L("BTN_DELETE"))

    ui.nameLbl:SetText(WR.L("LBL_NAME"))
    ui.keyLbl:SetText(WR.L("LBL_KEYBIND"))
    ui.sharedText:SetText(WR.L("CHK_SHARED"))
    ui.themeLbl:SetText(WR.L("LBL_THEME"))
    ui.previewEmptyText:SetText(WR.L("PREVIEW_DROP_HINT"))
    ui.actTitle:SetText(WR.L("RING_SLOTS"))
    ui.addSkillBtn:SetText(WR.L("BTN_ADD_SKILL"))
    ui.addMacroBtn:SetText(WR.L("BTN_ADD_MACRO"))
    ui.testRingBtn:SetText(WR.L("BTN_TEST_RING"))
    ui.moveUpBtn:SetText(WR.L("BTN_MOVE_UP"))
    ui.moveDownBtn:SetText(WR.L("BTN_MOVE_DOWN"))
    ui.removeActBtn:SetText(WR.L("BTN_REMOVE"))
    resetDropHint()

    ui.commonHeader:SetText(WR.L("COMMON_ACTIONS"))
    ui.commonSubHint:SetText(WR.L("COMMON_SUBHINT"))

    ui.appearanceHeader:SetText(WR.L("APPEARANCE_HEADER"))
    ui.langLbl:SetText(WR.L("LBL_LANGUAGE"))
    ui.fontLbl:SetText(WR.L("LBL_FONT"))
    ui.globalThemeLbl:SetText(WR.L("LBL_GLOBAL_THEME"))
    ui.ambientAnimText:SetText(WR.L("CHK_AMBIENT_ANIM"))
    ui.soundText:SetText(WR.L("CHK_PLAY_SOUND"))
    ui.minimapText:SetText(WR.L("CHK_SHOW_MINIMAP"))
    ui.combatText:SetText(WR.L("CHK_ALLOW_COMBAT"))
    ui.previewBtn:SetText(WR.L("BTN_TEST_RING"))
    ui.resetBtn:SetText(WR.L("BTN_RESET_APPEARANCE"))
    if ui.consumablesHeader then
        ui.consumablesHeader:SetText(WR.L("CONSUMABLES_HEADER"))
    end
    if ui.consumablesDesc then
        ui.consumablesDesc:SetText(WR.L("CONSUMABLES_DESC"))
    end
    if ui.rescanBagsBtn then
        ui.rescanBagsBtn:SetText(WR.L("BTN_RESCAN_BAGS"))
    end
    ui.catchText:SetText(WR.L("KEYBIND_OVERLAY"))

    ui.ringThemeDD:Refresh()
    ui.globalThemeDD:Refresh()
    ui.langDD:Refresh()
    ui.fontDD:Refresh()
    ConfigUI.RefreshFontStatus()
    ui.radiusSlider:Refresh()
    ui.iconSizeSlider:Refresh()
    ui.deadzoneSlider:Refresh()
    ui.opacitySlider:Refresh()
    ui.animSpeedSlider:Refresh()
    ConfigUI.RefreshCommonActions()
    ConfigUI.RefreshConsumablesTab()
end

function ConfigUI.RefreshRingList()
    local rings = WR.DB.GetAllRings()
    for i = 1, math.max(#rings, #ringListButtons) do
        local btn = ringListButtons[i]
        local ring = rings[i]
        if ring then
            if not btn then
                btn = CreateFrame("Button", nil, ui.ringListContent)
                btn:SetSize(164, 34)
                btn:SetPoint("TOPLEFT", 0, -((i - 1) * 36))
                applyDarkBackdrop(btn, 0.11, 0.12, 0.16, 0.9, 0.22, 0.26, 0.34)

                btn.title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.title:SetPoint("TOPLEFT", 8, -4)
                btn.title:SetPoint("RIGHT", -8, 0)
                btn.title:SetJustifyH("LEFT")
                WR.Fonts.Register(btn.title, 11)

                btn.meta = btn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                btn.meta:SetPoint("BOTTOMLEFT", 8, 4)
                btn.meta:SetPoint("RIGHT", -8, 0)
                btn.meta:SetJustifyH("LEFT")
                WR.Fonts.Register(btn.meta, 10)

                btn:SetScript("OnClick", function(self)
                    stopKeybindCapture()
                    selectedRingId = self.ringId
                    local r = WR.DB.GetRingById(self.ringId)
                    selectedActionIndex = (r and #r.actions > 0) and 1 or 0
                    ConfigUI.Refresh()
                end)

                if WR.Skin and WR.Skin.IsActive() then
                    WR.Skin.SkinRow(btn)
                end

                ringListButtons[i] = btn
            end

            btn.ringId = ring.id
            btn.title:SetText(ring.name or WR.L("RING_FALLBACK"))
            local scope = ring.shared and WR.L("SCOPE_ACCOUNT") or WR.L("SCOPE_CHARACTER")
            local keyLabel = (ring.keybind and ring.keybind ~= "") and ("[" .. ring.keybind .. "]") or WR.L("NO_KEY_BOUND")
            btn.meta:SetText(scope .. "  " .. keyLabel)

            if WR.Skin and WR.Skin.IsActive() then
                WR.Skin.SetRowSelected(btn, ring.id == selectedRingId)
            elseif ring.id == selectedRingId then
                btn:SetBackdropColor(0.16, 0.28, 0.42, 0.96)
                btn:SetBackdropBorderColor(0.30, 0.72, 1.0, 1)
            else
                btn:SetBackdropColor(0.11, 0.12, 0.16, 0.85)
                btn:SetBackdropBorderColor(0.22, 0.26, 0.34, 0.8)
            end
            btn:Show()
        elseif btn then
            btn:Hide()
        end
    end
    ui.ringListContent:SetHeight(math.max(100, #rings * 36))
end

function ConfigUI.RefreshRingDetail()
    local ring = ensureSelection()
    local hasRing = ring ~= nil

    ui.nameEdit:SetEnabled(hasRing)
    ui.keybindBtn:SetEnabled(hasRing)
    ui.sharedCheck:SetEnabled(hasRing)
    ui.addSkillBtn:SetEnabled(hasRing)
    ui.addMacroBtn:SetEnabled(hasRing)
    ui.testRingBtn:SetEnabled(hasRing)

    if not ring then
        ui.nameEdit:SetText("")
        ui.keybindBtn:SetText(WR.L("KEYBIND_UNASSIGNED"))
        ui.sharedCheck:SetChecked(false)
        refreshPreview(nil)
        for _, b in ipairs(actionListButtons) do b:Hide() end
        return
    end

    ui.suppressCallbacks = true
    ui.nameEdit:SetText(ring.name or "")
    ui.sharedCheck:SetChecked(ring.shared == true)
    ui.ringThemeDD:Refresh()
    ui.suppressCallbacks = false

    if not isListeningKeybind then
        if ring.keybind and ring.keybind ~= "" then
            ui.keybindBtn:SetText("|cff66ff99" .. ring.keybind .. "|r")
        else
            ui.keybindBtn:SetText(WR.L("KEYBIND_ASSIGN"))
        end
    end

    refreshPreview(ring)

    local count = #ring.actions
    for i = 1, math.max(count, #actionListButtons) do
        local btn = actionListButtons[i]
        local act = ring.actions[i]
        if act then
            if not btn then
                btn = CreateFrame("Button", nil, ui.actionListContent)
                btn:SetSize(202, 26)
                btn:SetPoint("TOPLEFT", 0, -((i - 1) * 28))
                applyDarkBackdrop(btn, 0.10, 0.11, 0.15, 0.9, 0.22, 0.26, 0.34)

                btn.icon = btn:CreateTexture(nil, "ARTWORK", nil, 2)
                btn.icon:SetSize(20, 20)
                btn.icon:SetPoint("LEFT", 4, 0)

                btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.label:SetPoint("LEFT", btn.icon, "RIGHT", 6, 0)
                btn.label:SetPoint("RIGHT", -6, 0)
                btn.label:SetJustifyH("LEFT")
                btn.label:SetWordWrap(false)
                WR.Fonts.Register(btn.label, 11)

                btn:SetScript("OnClick", function(self)
                    if GetCursorInfo() then
                        handleCursorDrop()
                        return
                    end
                    selectedActionIndex = self.idx
                    ConfigUI.RefreshRingDetail()
                end)
                btn:SetScript("OnReceiveDrag", handleCursorDrop)

                if WR.Skin and WR.Skin.IsActive() then
                    WR.Skin.SkinRow(btn)
                end

                actionListButtons[i] = btn
            end

            local resolved = WR.DB.ResolveAction(act)
            btn.idx = i
            setIconTextureAndCrop(btn.icon, resolved and resolved.icon, resolved and resolved.texCoord, 0.08)

            local tag = getActionTag(act.kind)
            btn.label:SetText(string.format("%d. %s%s", i, tag, (resolved and (resolved.listName or resolved.name)) or act.name or WR.L("ACTION_FALLBACK")))

            if WR.Skin and WR.Skin.IsActive() then
                WR.Skin.SetRowSelected(btn, i == selectedActionIndex)
            elseif i == selectedActionIndex then
                btn:SetBackdropColor(0.16, 0.28, 0.42, 0.96)
                btn:SetBackdropBorderColor(0.30, 0.72, 1.0, 1)
            else
                btn:SetBackdropColor(0.10, 0.11, 0.15, 0.85)
                btn:SetBackdropBorderColor(0.22, 0.26, 0.34, 0.8)
            end
            btn:Show()
        elseif btn then
            btn:Hide()
        end
    end
    ui.actionListContent:SetHeight(math.max(60, count * 28))

    ui.moveUpBtn:SetEnabled(selectedActionIndex > 1)
    ui.moveDownBtn:SetEnabled(selectedActionIndex >= 1 and selectedActionIndex < count)
    ui.removeActBtn:SetEnabled(selectedActionIndex >= 1 and selectedActionIndex <= count)
end

function ConfigUI.RefreshFontStatus()
    if ui.fontStatus then
        ui.fontStatus:SetText(WR.L("FONT_ACTIVE_FMT", WR.Fonts.GetActiveSourceLabel()))
    end
end

function ConfigUI.RefreshAppearanceTab()
    if not ui.globalThemeDD then
        return
    end
    ui.langDD:Refresh()
    ui.fontDD:Refresh()
    ConfigUI.RefreshFontStatus()
    ui.globalThemeDD:Refresh()
    ui.radiusSlider:Refresh()
    ui.iconSizeSlider:Refresh()
    ui.deadzoneSlider:Refresh()
    ui.opacitySlider:Refresh()
    ui.animSpeedSlider:Refresh()
    ui.ambientAnimCheck:SetChecked(WowRingDB.settings.ambientAnim ~= false)
    ui.soundCheck:SetChecked(WowRingDB.settings.playSound == true)
    ui.minimapCheck:SetChecked(WowRingDB.settings.showMinimap == true)
    ui.combatCheck:SetChecked(WowRingDB.settings.allowInCombat ~= false)

    local theme = WR.Themes.GetTheme(nil)
    WR.Themes.ApplyCrestTexture(ui.globalThemeCrest, theme)
    ui.globalThemeSwatch:SetColorTexture(theme.primary[1], theme.primary[2], theme.primary[3], 1)
end

function ConfigUI.RefreshConsumablesTab()
    if not ui.consumablesRows then
        return
    end
    if ui.wellFedStatus then
        if WR.SmartItems.hasWellFed then
            ui.wellFedStatus:SetText("|cff66ff99" .. WR.L("LBL_WELL_FED_ACTIVE") .. "|r")
        else
            ui.wellFedStatus:SetText("|cffffcc55" .. WR.L("LBL_WELL_FED_INACTIVE") .. "|r")
        end
    end
    for _, row in ipairs(ui.consumablesRows) do
        row.label:SetText(WR.L(row.cat.labelKey))
        row.dd:Refresh()
        local itemID, name, icon, count = WR.SmartItems.GetResolved(row.cat.kind)
        setIconTextureAndCrop(row.icon, icon, nil, 0.08)
        local ref = WR.SmartItems[row.cat.refField]
        if itemID and ref then
            local pwrTag = ref.hasPower and string.format(" (%.0f)", ref.power) or ""
            local summary = string.format("%s x%d%s", tostring(name), tonumber(count) or 0, pwrTag)
            row.status:SetText(WR.L("LBL_ACTIVE_ITEM_FMT", summary))
            row.status:SetTextColor(0.85, 0.92, 1.0)
        else
            row.status:SetText(WR.L("LBL_ACTIVE_ITEM_FMT", WR.L("LBL_ACTIVE_NONE")))
            row.status:SetTextColor(0.65, 0.65, 0.70)
        end
    end
end

function ConfigUI.RefreshCombatBanner()
    if not ui.combatBanner then
        return
    end
    if InCombatLockdown() or WR.SecureEngine.pendingRebuild or WR.SmartItems.pendingCombatRescan then
        ui.combatBanner:Show()
    else
        ui.combatBanner:Hide()
    end
end

function ConfigUI.Refresh()
    if not mainFrame or not mainFrame:IsShown() then
        return
    end
    ConfigUI.RefreshRingList()
    ConfigUI.RefreshRingDetail()
    ConfigUI.RefreshCommonActions()
    ConfigUI.RefreshAppearanceTab()
    ConfigUI.RefreshConsumablesTab()
    ConfigUI.RefreshCombatBanner()
end

function ConfigUI.OpenTab(tabIndex)
    currentTab = tabIndex or 1
    for i, panel in ipairs(tabPanels) do
        if i == currentTab then
            panel:Show()
        else
            panel:Hide()
        end
    end
    for i, btn in ipairs(tabButtons) do
        if WR.Skin and WR.Skin.IsActive() then
            WR.Skin.SetTabSelected(btn, i == currentTab)
        elseif i == currentTab then
            btn:SetBackdropColor(0.16, 0.28, 0.42, 0.96)
            btn:SetBackdropBorderColor(0.30, 0.72, 1.0, 1)
        else
            btn:SetBackdropColor(0.09, 0.10, 0.14, 0.9)
            btn:SetBackdropBorderColor(0.22, 0.26, 0.34, 0.85)
        end
    end
    if mainFrame and not mainFrame:IsShown() then
        mainFrame:Show()
    end
    ConfigUI.Refresh()
end

function ConfigUI.Open()
    if not mainFrame then
        ConfigUI.Initialize()
    end
    if not (InCombatLockdown and InCombatLockdown()) then
        if WR.SmartItems.Scan() then
            WR.SecureEngine.RebuildBindings()
        end
    end
    mainFrame:Show()
    ConfigUI.Refresh()
end

function ConfigUI.Toggle()
    if not mainFrame then
        ConfigUI.Initialize()
    end
    if mainFrame:IsShown() then
        stopKeybindCapture()
        mainFrame:Hide()
    else
        if not (InCombatLockdown and InCombatLockdown()) then
            if WR.SmartItems.Scan() then
                WR.SecureEngine.RebuildBindings()
            end
        end
        mainFrame:Show()
        ConfigUI.Refresh()
    end
end

local function buildRingsTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)

    -- Column 1: Ring List
    local leftBox = CreateFrame("Frame", nil, panel)
    leftBox:SetPoint("TOPLEFT", 12, -10)
    leftBox:SetPoint("BOTTOMLEFT", 12, 12)
    leftBox:SetWidth(194)
    applyDarkBackdrop(leftBox, 0.05, 0.06, 0.09, 0.92)
    ui.leftBox = leftBox

    local listHeader = leftBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    listHeader:SetPoint("TOPLEFT", 10, -10)
    WR.Fonts.Register(listHeader, 13)
    ui.listHeader = listHeader

    local scroll = CreateFrame("ScrollFrame", "WowRingListScroll", leftBox, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -32)
    scroll:SetPoint("BOTTOMRIGHT", -28, 44)
    ui.ringListScroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(164, 200)
    scroll:SetScrollChild(content)
    ui.ringListContent = content

    local newBtn = styleButton(CreateFrame("Button", nil, leftBox, "UIPanelButtonTemplate"))
    newBtn:SetSize(56, 24)
    newBtn:SetPoint("BOTTOMLEFT", 8, 10)
    newBtn:SetScript("OnClick", function()
        stopKeybindCapture()
        local ring = WR.DB.CreateRing(WR.L("DEFAULT_RING_NAME_FMT", #WR.DB.GetAllRings() + 1), false)
        selectedRingId = ring.id
        selectedActionIndex = 0
        WR.SecureEngine.RebuildBindings()
        ConfigUI.Refresh()
    end)
    ui.newBtn = newBtn
    ui.staticButtons[#ui.staticButtons + 1] = newBtn

    local dupBtn = styleButton(CreateFrame("Button", nil, leftBox, "UIPanelButtonTemplate"))
    dupBtn:SetSize(60, 24)
    dupBtn:SetPoint("LEFT", newBtn, "RIGHT", 3, 0)
    dupBtn:SetScript("OnClick", function()
        if not selectedRingId then return end
        stopKeybindCapture()
        local copy = WR.DB.DuplicateRing(selectedRingId)
        if copy then
            selectedRingId = copy.id
            selectedActionIndex = (#copy.actions > 0) and 1 or 0
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
        end
    end)
    ui.dupBtn = dupBtn
    ui.staticButtons[#ui.staticButtons + 1] = dupBtn

    local delBtn = styleButton(CreateFrame("Button", nil, leftBox, "UIPanelButtonTemplate"))
    delBtn:SetSize(56, 24)
    delBtn:SetPoint("LEFT", dupBtn, "RIGHT", 3, 0)
    delBtn:SetScript("OnClick", function()
        if not selectedRingId then return end
        stopKeybindCapture()
        WR.DB.DeleteRing(selectedRingId)
        selectedRingId = nil
        WR.SecureEngine.RebuildBindings()
        ConfigUI.Refresh()
    end)
    ui.delBtn = delBtn
    ui.staticButtons[#ui.staticButtons + 1] = delBtn

    -- Column 2: Ring Details & Interactive Preview
    local centerBox = CreateFrame("Frame", nil, panel)
    centerBox:SetPoint("TOPLEFT", leftBox, "TOPRIGHT", 8, 0)
    centerBox:SetPoint("BOTTOMLEFT", leftBox, "BOTTOMRIGHT", 8, 0)
    centerBox:SetWidth(476)
    applyDarkBackdrop(centerBox, 0.05, 0.06, 0.09, 0.92)
    ui.centerBox = centerBox

    local nameLbl = centerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameLbl:SetPoint("TOPLEFT", 14, -14)
    WR.Fonts.Register(nameLbl, 11)
    ui.nameLbl = nameLbl

    local nameEdit = CreateFrame("EditBox", nil, centerBox, "InputBoxTemplate")
    nameEdit:SetSize(155, 22)
    nameEdit:SetPoint("LEFT", nameLbl, "RIGHT", 10, 0)
    nameEdit:SetAutoFocus(false)
    nameEdit:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    nameEdit:SetScript("OnTextChanged", function(self)
        if ui.suppressCallbacks then return end
        local ring = ensureSelection()
        if ring then
            ring.name = self:GetText()
            ConfigUI.RefreshRingList()
        end
    end)
    ui.nameEdit = nameEdit

    local keyLbl = centerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    keyLbl:SetPoint("LEFT", nameEdit, "RIGHT", 14, 0)
    WR.Fonts.Register(keyLbl, 11)
    ui.keyLbl = keyLbl

    local keybindBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    keybindBtn:SetSize(155, 24)
    keybindBtn:SetPoint("LEFT", keyLbl, "RIGHT", 8, 0)
    keybindBtn:SetScript("OnClick", function()
        if isListeningKeybind then
            stopKeybindCapture()
        else
            startKeybindCapture()
        end
    end)
    ui.keybindBtn = keybindBtn
    ui.staticButtons[#ui.staticButtons + 1] = keybindBtn

    -- Second Row: Account Shared + Per-Ring Theme
    local sharedCheck = CreateFrame("CheckButton", nil, centerBox, "UICheckButtonTemplate")
    sharedCheck:SetSize(24, 24)
    sharedCheck:SetPoint("TOPLEFT", 10, -44)
    local sharedText = centerBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sharedText:SetPoint("LEFT", sharedCheck, "RIGHT", 2, 0)
    WR.Fonts.Register(sharedText, 11)
    sharedCheck:SetScript("OnClick", function(self)
        if ui.suppressCallbacks then return end
        local ring = ensureSelection()
        if ring then
            WR.DB.SetRingShared(ring.id, self:GetChecked())
            ConfigUI.RefreshRingList()
        end
    end)
    ui.sharedCheck = sharedCheck
    ui.sharedText = sharedText

    local themeLbl = centerBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    themeLbl:SetPoint("LEFT", sharedText, "RIGHT", 18, 0)
    WR.Fonts.Register(themeLbl, 11)
    ui.themeLbl = themeLbl

    local function getRingThemeItems()
        local items = {}
        for _, key in ipairs(WR.Themes.RING_OPTION_ORDER) do
            items[#items + 1] = { value = key, label = WR.Themes.GetLabel(key) }
        end
        return items
    end
    local ringThemeDD = createDropdown(centerBox, 140, getRingThemeItems,
        function()
            local ring = ensureSelection()
            return (ring and ring.theme) or "GLOBAL"
        end,
        function(val)
            if ui.suppressCallbacks then return end
            local ring = ensureSelection()
            if ring then
                ring.theme = val
                ConfigUI.RefreshRingDetail()
            end
        end,
        "WowRingRingThemeDD"
    )
    ringThemeDD:SetPoint("LEFT", themeLbl, "RIGHT", -8, -2)
    ui.ringThemeDD = ringThemeDD

    -- Interactive Drag & Drop Ring Preview
    local previewBox = CreateFrame("Button", nil, centerBox)
    previewBox:SetSize(222, 222)
    previewBox:SetPoint("TOPLEFT", 14, -78)
    applyDarkBackdrop(previewBox, 0.04, 0.05, 0.07, 0.95, 0.20, 0.25, 0.34)
    previewBox:RegisterForDrag("LeftButton")
    previewBox:SetScript("OnReceiveDrag", handleCursorDrop)
    previewBox:SetScript("OnMouseUp", function()
        if GetCursorInfo() then
            handleCursorDrop()
        end
    end)
    ui.previewBox = previewBox

    local pBase = previewBox:CreateTexture(nil, "BACKGROUND")
    pBase:SetTexture(WR.Themes.MEDIA_PATH .. "RingBase.tga")
    pBase:SetSize(198, 198)
    pBase:SetPoint("CENTER")
    pBase:SetAlpha(0.24)

    local pAccent = previewBox:CreateTexture(nil, "BORDER")
    pAccent:SetTexture(WR.Themes.MEDIA_PATH .. "RingAccent.tga")
    pAccent:SetSize(204, 204)
    pAccent:SetPoint("CENTER")
    ui.previewRingAccent = pAccent

    local pHub = previewBox:CreateTexture(nil, "ARTWORK")
    pHub:SetTexture(WR.Themes.MEDIA_PATH .. "CenterHub.tga")
    pHub:SetSize(50, 50)
    pHub:SetPoint("CENTER")
    ui.previewHub = pHub

    local pCrest = previewBox:CreateTexture(nil, "OVERLAY")
    pCrest:SetSize(30, 30)
    pCrest:SetPoint("CENTER", pHub, "CENTER", 0, 0)
    ui.previewCrest = pCrest

    local pEmpty = previewBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pEmpty:SetPoint("BOTTOM", previewBox, "BOTTOM", 0, 12)
    pEmpty:SetWidth(200)
    pEmpty:SetTextColor(0.65, 0.72, 0.80)
    WR.Fonts.Register(pEmpty, 11)
    ui.previewEmptyText = pEmpty

    for i = 1, WR.DB.MAX_ACTIONS do
        local s = CreateFrame("Button", nil, previewBox)
        s:SetSize(32, 32)
        s.idx = i

        s.glow = s:CreateTexture(nil, "BACKGROUND")
        s.glow:SetTexture(WR.Themes.MEDIA_PATH .. "SlotGlow.tga")
        s.glow:SetBlendMode("ADD")
        s.glow:SetSize(48, 48)
        s.glow:SetPoint("CENTER")

        s.icon = s:CreateTexture(nil, "ARTWORK")
        s.icon:SetAllPoints(s)
        s.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        if s.CreateMaskTexture and s.icon.AddMaskTexture then
            local mask = s:CreateMaskTexture()
            mask:SetTexture(WR.Themes.MEDIA_PATH .. "SlotMask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(s.icon)
            s.icon:AddMaskTexture(mask)
        end

        s.border = s:CreateTexture(nil, "OVERLAY")
        s.border:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
        s.border:SetSize(37, 37)
        s.border:SetPoint("CENTER")

        s.hoverRim = s:CreateTexture(nil, "BORDER", nil, 1)
        s.hoverRim:SetTexture(WR.Themes.MEDIA_PATH .. "SlotBorder.tga")
        s.hoverRim:SetBlendMode("ADD")
        s.hoverRim:SetSize(40, 40)
        s.hoverRim:SetPoint("CENTER")
        s.hoverRim:SetAlpha(0)

        s:SetScript("OnClick", function(self)
            if GetCursorInfo() then
                handleCursorDrop()
                return
            end
            selectedActionIndex = self.idx
            ConfigUI.RefreshRingDetail()
        end)
        s:SetScript("OnReceiveDrag", handleCursorDrop)
        s:Hide()
        previewSlices[i] = s
    end

    -- Buttons directly below Preview: + Add Skill, + Add Macro, Test Animation
    local addSkillBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    addSkillBtn:SetSize(108, 24)
    addSkillBtn:SetPoint("TOPLEFT", previewBox, "BOTTOMLEFT", 0, -10)
    addSkillBtn:SetScript("OnClick", function()
        local ok, reason = WR.Compat.OpenSpellbook()
        if ok then
            ui.dropHint:SetText(WR.L("HINT_SPELLBOOK_OPEN"))
            ui.dropHint:SetTextColor(0.45, 0.88, 1.0)
        elseif reason == "COMBAT" then
            print("|cffff5555WowRing:|r " .. WR.L("ERR_COMBAT_OPEN_PANEL"))
        end
    end)
    ui.addSkillBtn = addSkillBtn
    ui.staticButtons[#ui.staticButtons + 1] = addSkillBtn

    local addMacroBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    addMacroBtn:SetSize(108, 24)
    addMacroBtn:SetPoint("LEFT", addSkillBtn, "RIGHT", 6, 0)
    addMacroBtn:SetScript("OnClick", function()
        local ok, reason = WR.Compat.OpenMacroFrame()
        if ok then
            ui.dropHint:SetText(WR.L("HINT_MACRO_OPEN"))
            ui.dropHint:SetTextColor(0.45, 0.88, 1.0)
        elseif reason == "COMBAT" then
            print("|cffff5555WowRing:|r " .. WR.L("ERR_COMBAT_OPEN_PANEL"))
        end
    end)
    ui.addMacroBtn = addMacroBtn
    ui.staticButtons[#ui.staticButtons + 1] = addMacroBtn

    local testRingBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    testRingBtn:SetSize(222, 24)
    testRingBtn:SetPoint("TOPLEFT", addSkillBtn, "BOTTOMLEFT", 0, -6)
    testRingBtn:SetScript("OnClick", function()
        local ring = ensureSelection()
        if ring then
            WR.RingUI.OpenTest(ring.id)
        end
    end)
    ui.testRingBtn = testRingBtn
    ui.staticButtons[#ui.staticButtons + 1] = testRingBtn

    -- Right Half of Center Box: Action List + Controls
    local actTitle = centerBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    actTitle:SetPoint("TOPLEFT", previewBox, "TOPRIGHT", 14, 0)
    WR.Fonts.Register(actTitle, 13)
    ui.actTitle = actTitle

    local actScroll = CreateFrame("ScrollFrame", "WowRingActionScroll", centerBox, "UIPanelScrollFrameTemplate")
    actScroll:SetPoint("TOPLEFT", actTitle, "BOTTOMLEFT", 0, -6)
    actScroll:SetPoint("BOTTOMRIGHT", centerBox, "BOTTOMRIGHT", -28, 72)
    actScroll:EnableMouse(true)
    actScroll:SetScript("OnReceiveDrag", handleCursorDrop)
    actScroll:SetScript("OnMouseUp", function()
        if GetCursorInfo() then
            handleCursorDrop()
        end
    end)
    ui.actScroll = actScroll

    local actContent = CreateFrame("Frame", nil, actScroll)
    actContent:SetSize(202, 180)
    actScroll:SetScrollChild(actContent)
    ui.actionListContent = actContent

    local moveUpBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    moveUpBtn:SetSize(64, 24)
    moveUpBtn:SetPoint("BOTTOMLEFT", actScroll, "BOTTOMLEFT", 0, -32)
    moveUpBtn:SetScript("OnClick", function()
        local ring = ensureSelection()
        if ring and WR.DB.MoveAction(ring.id, selectedActionIndex, -1) then
            selectedActionIndex = selectedActionIndex - 1
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
        end
    end)
    ui.moveUpBtn = moveUpBtn
    ui.staticButtons[#ui.staticButtons + 1] = moveUpBtn

    local moveDownBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    moveDownBtn:SetSize(64, 24)
    moveDownBtn:SetPoint("LEFT", moveUpBtn, "RIGHT", 5, 0)
    moveDownBtn:SetScript("OnClick", function()
        local ring = ensureSelection()
        if ring and WR.DB.MoveAction(ring.id, selectedActionIndex, 1) then
            selectedActionIndex = selectedActionIndex + 1
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
        end
    end)
    ui.moveDownBtn = moveDownBtn
    ui.staticButtons[#ui.staticButtons + 1] = moveDownBtn

    local removeActBtn = styleButton(CreateFrame("Button", nil, centerBox, "UIPanelButtonTemplate"))
    removeActBtn:SetSize(66, 24)
    removeActBtn:SetPoint("LEFT", moveDownBtn, "RIGHT", 5, 0)
    removeActBtn:SetScript("OnClick", function()
        local ring = ensureSelection()
        if ring and WR.DB.RemoveAction(ring.id, selectedActionIndex) then
            if selectedActionIndex > #ring.actions then
                selectedActionIndex = #ring.actions
            end
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
        end
    end)
    ui.removeActBtn = removeActBtn
    ui.staticButtons[#ui.staticButtons + 1] = removeActBtn

    local dropHint = centerBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    dropHint:SetPoint("TOPLEFT", moveUpBtn, "BOTTOMLEFT", 0, -6)
    dropHint:SetWidth(212)
    dropHint:SetJustifyH("LEFT")
    WR.Fonts.Register(dropHint, 10)
    ui.dropHint = dropHint

    -- Column 3: Common Actions Palette
    local commonBox = CreateFrame("Frame", nil, panel)
    commonBox:SetPoint("TOPLEFT", centerBox, "TOPRIGHT", 8, 0)
    commonBox:SetPoint("BOTTOMRIGHT", -12, 12)
    applyDarkBackdrop(commonBox, 0.05, 0.06, 0.09, 0.92)
    ui.commonBox = commonBox

    local commonHeader = commonBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    commonHeader:SetPoint("TOPLEFT", 10, -10)
    WR.Fonts.Register(commonHeader, 13)
    ui.commonHeader = commonHeader

    local commonSubHint = commonBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    commonSubHint:SetPoint("TOPLEFT", commonHeader, "BOTTOMLEFT", 0, -2)
    WR.Fonts.Register(commonSubHint, 10)
    ui.commonSubHint = commonSubHint

    local commonScroll = CreateFrame("ScrollFrame", "WowRingCommonScroll", commonBox, "UIPanelScrollFrameTemplate")
    commonScroll:SetPoint("TOPLEFT", 8, -42)
    commonScroll:SetPoint("BOTTOMRIGHT", -28, 10)
    ui.commonScroll = commonScroll

    local commonContent = CreateFrame("Frame", nil, commonScroll)
    commonContent:SetSize(212, 300)
    commonScroll:SetScrollChild(commonContent)
    ui.commonContent = commonContent

    return panel
end

local function buildAppearanceTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)
    panel:Hide()

    local box = CreateFrame("Frame", nil, panel)
    box:SetPoint("TOPLEFT", 12, -10)
    box:SetPoint("BOTTOMRIGHT", -12, 12)
    applyDarkBackdrop(box, 0.05, 0.06, 0.09, 0.92)
    ui.appearanceBox = box

    local header = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 22, -18)
    WR.Fonts.Register(header, 15)
    ui.appearanceHeader = header

    -- Language selector (left) + Global theme selector (right)
    local langLbl = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    langLbl:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -20)
    WR.Fonts.Register(langLbl, 12)
    ui.langLbl = langLbl

    local langDD = createDropdown(box, 140, WR.Locale.LANGUAGES,
        function() return WR.Locale.GetLanguage() end,
        function(val) WR.Locale.SetLanguage(val) end,
        "WowRingLangDD"
    )
    langDD:SetPoint("LEFT", langLbl, "RIGHT", 4, -3)
    ui.langDD = langDD

    local themeLbl = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    themeLbl:SetPoint("TOPLEFT", 440, -56)
    WR.Fonts.Register(themeLbl, 12)
    ui.globalThemeLbl = themeLbl

    local function getGlobalThemeItems()
        local items = {}
        for _, key in ipairs(WR.Themes.ORDER) do
            items[#items + 1] = { value = key, label = WR.Themes.GetLabel(key) }
        end
        return items
    end
    local globalThemeDD = createDropdown(box, 175, getGlobalThemeItems,
        function() return WowRingDB.settings.theme end,
        function(val)
            WowRingDB.settings.theme = val
            ConfigUI.RefreshAppearanceTab()
            WR.MinimapButton.Refresh()
        end,
        "WowRingGlobalThemeDD"
    )
    globalThemeDD:SetPoint("LEFT", themeLbl, "RIGHT", 4, -3)
    ui.globalThemeDD = globalThemeDD

    local swatch = box:CreateTexture(nil, "ARTWORK")
    swatch:SetSize(22, 22)
    swatch:SetPoint("LEFT", globalThemeDD, "RIGHT", 0, 3)
    ui.globalThemeSwatch = swatch

    local crest = box:CreateTexture(nil, "OVERLAY")
    crest:SetSize(36, 36)
    crest:SetPoint("LEFT", swatch, "RIGHT", 10, 0)
    ui.globalThemeCrest = crest

    -- Font selector row (Auto EllesmereUI / UI / LibSharedMedia)
    local fontLbl = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontLbl:SetPoint("TOPLEFT", 22, -96)
    WR.Fonts.Register(fontLbl, 12)
    ui.fontLbl = fontLbl

    local fontDD = createDropdown(box, 200, function() return WR.Fonts.GetFontChoices() end,
        function() return (WowRingDB and WowRingDB.settings and WowRingDB.settings.font) or "AUTO" end,
        function(val)
            WowRingDB.settings.font = val
            WR.Fonts.RefreshAll()
            ConfigUI.RefreshAppearanceTab()
        end,
        "WowRingFontDD"
    )
    fontDD:SetPoint("LEFT", fontLbl, "RIGHT", 4, -3)
    ui.fontDD = fontDD

    local fontStatus = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fontStatus:SetPoint("LEFT", fontDD, "RIGHT", 4, 3)
    WR.Fonts.Register(fontStatus, 10)
    ui.fontStatus = fontStatus

    -- Left Column Sliders
    local radiusSlider = createSlider(box, "SLIDER_RADIUS", 70, 180, 5,
        function(v) return WR.L("FMT_PX", v) end,
        function() return WowRingDB.settings.ringRadius end,
        function(v) WowRingDB.settings.ringRadius = v end
    )
    radiusSlider:SetPoint("TOPLEFT", 22, -140)
    ui.radiusSlider = radiusSlider

    local iconSlider = createSlider(box, "SLIDER_ICON_SIZE", 32, 64, 2,
        function(v) return WR.L("FMT_PX", v) end,
        function() return WowRingDB.settings.iconSize end,
        function(v) WowRingDB.settings.iconSize = v end
    )
    iconSlider:SetPoint("TOPLEFT", radiusSlider, "BOTTOMLEFT", 0, -18)
    ui.iconSizeSlider = iconSlider

    local deadzoneSlider = createSlider(box, "SLIDER_DEADZONE", 16, 60, 2,
        function(v) return WR.L("FMT_PX", v) end,
        function() return WowRingDB.settings.deadzone end,
        function(v)
            WowRingDB.settings.deadzone = v
            WR.SecureEngine.RebuildBindings()
        end
    )
    deadzoneSlider:SetPoint("TOPLEFT", iconSlider, "BOTTOMLEFT", 0, -18)
    ui.deadzoneSlider = deadzoneSlider

    -- Right Column Sliders & Toggles
    local opacitySlider = createSlider(box, "SLIDER_OPACITY", 0.40, 1.00, 0.05,
        function(v) return WR.L("FMT_PCT", math.floor(v * 100 + 0.5)) end,
        function() return WowRingDB.settings.opacity end,
        function(v) WowRingDB.settings.opacity = v end
    )
    opacitySlider:SetPoint("TOPLEFT", 440, -140)
    ui.opacitySlider = opacitySlider

    local animSpeedSlider = createSlider(box, "SLIDER_ANIM_SPEED", 0.5, 2.0, 0.1,
        function(v) return WR.L("FMT_SPEED", v) end,
        function() return WowRingDB.settings.animSpeed end,
        function(v) WowRingDB.settings.animSpeed = v end
    )
    animSpeedSlider:SetPoint("TOPLEFT", opacitySlider, "BOTTOMLEFT", 0, -18)
    ui.animSpeedSlider = animSpeedSlider

    local ambientAnimCheck = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
    ambientAnimCheck:SetSize(24, 24)
    ambientAnimCheck:SetPoint("TOPLEFT", animSpeedSlider, "BOTTOMLEFT", -4, -10)
    local ambientAnimText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ambientAnimText:SetPoint("LEFT", ambientAnimCheck, "RIGHT", 4, 0)
    WR.Fonts.Register(ambientAnimText, 12)
    ambientAnimCheck:SetScript("OnClick", function(self)
        WowRingDB.settings.ambientAnim = self:GetChecked() == true
    end)
    ui.ambientAnimCheck = ambientAnimCheck
    ui.ambientAnimText = ambientAnimText

    local soundCheck = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
    soundCheck:SetSize(24, 24)
    soundCheck:SetPoint("TOPLEFT", ambientAnimCheck, "BOTTOMLEFT", 0, -3)
    local soundText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    soundText:SetPoint("LEFT", soundCheck, "RIGHT", 4, 0)
    WR.Fonts.Register(soundText, 12)
    soundCheck:SetScript("OnClick", function(self)
        WowRingDB.settings.playSound = self:GetChecked() == true
    end)
    ui.soundCheck = soundCheck
    ui.soundText = soundText

    local minimapCheck = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
    minimapCheck:SetSize(24, 24)
    minimapCheck:SetPoint("TOPLEFT", soundCheck, "BOTTOMLEFT", 0, -3)
    local minimapText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    minimapText:SetPoint("LEFT", minimapCheck, "RIGHT", 4, 0)
    WR.Fonts.Register(minimapText, 12)
    minimapCheck:SetScript("OnClick", function(self)
        WowRingDB.settings.showMinimap = self:GetChecked() == true
        WR.MinimapButton.Refresh()
    end)
    ui.minimapCheck = minimapCheck
    ui.minimapText = minimapText

    local combatCheck = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
    combatCheck:SetSize(24, 24)
    combatCheck:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 0, -3)
    local combatText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    combatText:SetPoint("LEFT", combatCheck, "RIGHT", 4, 0)
    WR.Fonts.Register(combatText, 12)
    combatCheck:SetScript("OnClick", function(self)
        WowRingDB.settings.allowInCombat = self:GetChecked() == true
        WR.SecureEngine.RebuildBindings()
    end)
    ui.combatCheck = combatCheck
    ui.combatText = combatText

    local previewBtn = styleButton(CreateFrame("Button", nil, box, "UIPanelButtonTemplate"))
    previewBtn:SetSize(220, 28)
    previewBtn:SetPoint("BOTTOMLEFT", 22, 18)
    previewBtn:SetScript("OnClick", function()
        local ring = ensureSelection()
        if ring then
            WR.RingUI.OpenTest(ring.id)
        end
    end)
    ui.previewBtn = previewBtn
    ui.staticButtons[#ui.staticButtons + 1] = previewBtn

    local resetBtn = styleButton(CreateFrame("Button", nil, box, "UIPanelButtonTemplate"))
    resetBtn:SetSize(180, 28)
    resetBtn:SetPoint("BOTTOMRIGHT", -22, 18)
    resetBtn:SetScript("OnClick", function()
        WR.DB.ResetAppearanceDefaults()
        WR.SecureEngine.RebuildBindings()
        WR.MinimapButton.Refresh()
        ConfigUI.Refresh()
    end)
    ui.resetBtn = resetBtn
    ui.staticButtons[#ui.staticButtons + 1] = resetBtn

    return panel
end

local CONSUMABLE_PRIORITY_ROWS = {
    { key = "food", labelKey = "CAT_PRIO_FOOD", kind = "smart_food", ddName = "WowRingPrioFoodDD", refField = "bestFood" },
    { key = "drink", labelKey = "CAT_PRIO_DRINK", kind = "smart_drink", ddName = "WowRingPrioDrinkDD", refField = "bestDrink" },
    { key = "hp_potion", labelKey = "CAT_PRIO_HP_POT", kind = "smart_hp_potion", ddName = "WowRingPrioHpPotDD", refField = "bestHealthPotion" },
    { key = "mp_potion", labelKey = "CAT_PRIO_MP_POT", kind = "smart_mp_potion", ddName = "WowRingPrioMpPotDD", refField = "bestManaPotion" },
    { key = "bandage", labelKey = "CAT_PRIO_BANDAGE", kind = "smart_bandage", ddName = "WowRingPrioBandageDD", refField = "bestBandage" },
}

local function buildConsumablesTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)
    panel:Hide()

    local box = CreateFrame("Frame", nil, panel)
    box:SetPoint("TOPLEFT", 12, -10)
    box:SetPoint("BOTTOMRIGHT", -12, 12)
    applyDarkBackdrop(box, 0.05, 0.06, 0.09, 0.92)
    ui.consumablesBox = box

    local header = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 22, -18)
    WR.Fonts.Register(header, 15)
    ui.consumablesHeader = header

    local desc = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    desc:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    desc:SetWidth(880)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    WR.Fonts.Register(desc, 11)
    ui.consumablesDesc = desc

    local wellFedStatus = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wellFedStatus:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -10)
    WR.Fonts.Register(wellFedStatus, 11)
    ui.wellFedStatus = wellFedStatus

    local function getPriorityItems()
        return {
            { value = "BEST", label = WR.L("PRIO_BEST") },
            { value = "WEAKEST", label = WR.L("PRIO_WEAKEST") },
        }
    end

    ui.consumablesRows = {}
    for i, cat in ipairs(CONSUMABLE_PRIORITY_ROWS) do
        local row = CreateFrame("Frame", nil, box)
        row:SetPoint("TOPLEFT", 22, -(104 + (i - 1) * 48))
        row:SetPoint("TOPRIGHT", -22, -(104 + (i - 1) * 48))
        row:SetHeight(40)
        applyDarkBackdrop(row, 0.09, 0.10, 0.14, 0.9, 0.22, 0.26, 0.34)

        local icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
        icon:SetSize(24, 24)
        icon:SetPoint("LEFT", 10, 0)
        row.icon = icon

        local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lbl:SetPoint("LEFT", icon, "RIGHT", 10, 0)
        lbl:SetWidth(190)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        WR.Fonts.Register(lbl, 12)

        local dd = createDropdown(row, 150, getPriorityItems,
            function() return WR.DB.GetSmartPriority(cat.key) end,
            function(val)
                WR.DB.SetSmartPriority(cat.key, val)
                if InCombatLockdown and InCombatLockdown() then
                    WR.SmartItems.pendingCombatRescan = true
                    print("|cffffcc55WowRing:|r " .. WR.L("MSG_COMBAT_SCAN_DEFERRED"))
                else
                    WR.SmartItems.Scan()
                    WR.SecureEngine.RebuildBindings()
                end
                ConfigUI.Refresh()
            end,
            cat.ddName
        )
        dd:SetPoint("LEFT", lbl, "RIGHT", 4, -2)

        local status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("LEFT", dd, "RIGHT", 4, 2)
        status:SetPoint("RIGHT", -12, 0)
        status:SetJustifyH("LEFT")
        status:SetWordWrap(false)
        WR.Fonts.Register(status, 11)

        ui.consumablesRows[i] = {
            cat = cat,
            frame = row,
            icon = icon,
            label = lbl,
            dd = dd,
            status = status,
        }
    end

    local rescanBtn = styleButton(CreateFrame("Button", nil, box, "UIPanelButtonTemplate"))
    rescanBtn:SetSize(180, 28)
    rescanBtn:SetPoint("BOTTOMLEFT", 22, 18)
    rescanBtn:SetScript("OnClick", function()
        if InCombatLockdown and InCombatLockdown() then
            WR.SmartItems.pendingCombatRescan = true
            print("|cffffcc55WowRing:|r " .. WR.L("MSG_COMBAT_SCAN_DEFERRED"))
            WR.SmartItems.PrintDebug()
        else
            WR.SmartItems.Scan()
            WR.SecureEngine.RebuildBindings()
            ConfigUI.Refresh()
            WR.SmartItems.PrintDebug()
        end
    end)
    ui.rescanBagsBtn = rescanBtn
    ui.staticButtons[#ui.staticButtons + 1] = rescanBtn

    return panel
end

function ConfigUI.Initialize()
    if mainFrame then
        return
    end

    mainFrame = CreateFrame("Frame", "WowRingConfigFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mainFrame:SetSize(960, 510)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:SetClampedToScreen(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
    mainFrame:Hide()
    ui.mainFrame = mainFrame

    if mainFrame.SetBackdrop then
        mainFrame:SetBackdrop(BACKDROP_DARK)
        mainFrame:SetBackdropColor(0.05, 0.06, 0.09, 0.96)
        mainFrame:SetBackdropBorderColor(0.28, 0.36, 0.48, 1)
    end

    tinsert(UISpecialFrames, "WowRingConfigFrame")

    local title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    WR.Fonts.Register(title, 15)
    ui.title = title

    local closeBtn = CreateFrame("Button", nil, mainFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function()
        stopKeybindCapture()
        mainFrame:Hide()
    end)
    ui.closeBtn = closeBtn

    local combatBanner = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    combatBanner:SetPoint("RIGHT", closeBtn, "LEFT", -10, 0)
    combatBanner:SetTextColor(1, 0.45, 0.35)
    WR.Fonts.Register(combatBanner, 11)
    combatBanner:Hide()
    ui.combatBanner = combatBanner

    -- Tabs
    local tabKeys = { "TAB_RINGS", "TAB_APPEARANCE", "TAB_CONSUMABLES" }
    local prevTab = nil
    for i, key in ipairs(tabKeys) do
        local tb = CreateFrame("Button", nil, mainFrame)
        tb:SetSize(i == 1 and 120 or (i == 2 and 195 or 140), 26)
        if prevTab then
            tb:SetPoint("LEFT", prevTab, "RIGHT", 6, 0)
        else
            tb:SetPoint("TOPLEFT", 16, -42)
        end
        applyDarkBackdrop(tb, 0.09, 0.10, 0.14, 0.9, 0.22, 0.26, 0.34)
        local fs = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("CENTER")
        fs:SetText(WR.L(key))
        WR.Fonts.Register(fs, 11)
        tb.label = fs
        tb.Text = fs
        tb:SetScript("OnClick", function()
            stopKeybindCapture()
            ConfigUI.OpenTab(i)
        end)
        tabButtons[i] = tb
        prevTab = tb
    end

    local body = CreateFrame("Frame", nil, mainFrame)
    body:SetPoint("TOPLEFT", 0, -68)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    ui.body = body

    tabPanels[1] = buildRingsTab(body)
    tabPanels[2] = buildAppearanceTab(body)
    tabPanels[3] = buildConsumablesTab(body)

    -- Keybind Catcher Overlay
    local catcher = CreateFrame("Button", nil, mainFrame)
    catcher:SetAllPoints(mainFrame)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableKeyboard(true)
    catcher:EnableMouse(true)
    catcher:SetPropagateKeyboardInput(false)
    catcher:Hide()

    local catchBg = catcher:CreateTexture(nil, "BACKGROUND")
    catchBg:SetAllPoints(catcher)
    catchBg:SetColorTexture(0, 0, 0, 0.55)

    local catchText = catcher:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    catchText:SetPoint("CENTER")
    WR.Fonts.Register(catchText, 15)
    ui.catchText = catchText

    local function assignAndFinish(combo)
        local ring = ensureSelection()
        if ring then
            WR.DB.ClearKeybindConflict(combo, ring.id)
            ring.keybind = combo or ""
            WR.SecureEngine.RebuildBindings()
        end
        stopKeybindCapture()
        ConfigUI.Refresh()
    end

    catcher:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then
            assignAndFinish("")
            return
        end
        local combo = formatBindingCombo(key)
        if combo then
            assignAndFinish(combo)
        end
    end)

    catcher:SetScript("OnMouseDown", function(_, mouseBtn)
        if mouseBtn == "LeftButton" then
            stopKeybindCapture()
            return
        end
        if mouseBtn == "RightButton" then
            return
        end
        local mapped = mouseBtn
        if mouseBtn == "MiddleButton" then
            mapped = "BUTTON3"
        elseif mouseBtn == "Button4" then
            mapped = "BUTTON4"
        elseif mouseBtn == "Button5" then
            mapped = "BUTTON5"
        end
        local combo = formatBindingCombo(mapped)
        if combo then
            assignAndFinish(combo)
        end
    end)

    ui.keybindCatcher = catcher
    ConfigUI.RefreshLocale()
    ConfigUI.OpenTab(1)
    mainFrame:Hide()
end

function ConfigUI.ApplyEllesmereSkin()
    if not mainFrame or not (WR.Skin and WR.Skin.IsActive()) then
        return
    end

    WR.Skin.SkinShell(mainFrame)

    if ui.title then
        ui.title:ClearAllPoints()
        ui.title:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 12, -5)
    end
    if ui.closeBtn then
        ui.closeBtn:SetSize(24, 24)
        ui.closeBtn:ClearAllPoints()
        ui.closeBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -2, -1)
        WR.Skin.SkinCloseButton(ui.closeBtn)
    end
    if ui.combatBanner and ui.closeBtn then
        ui.combatBanner:ClearAllPoints()
        ui.combatBanner:SetPoint("RIGHT", ui.closeBtn, "LEFT", -10, 0)
    end

    for i, tb in ipairs(tabButtons) do
        tb:ClearAllPoints()
        if i == 1 then
            tb:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 12, -31)
        else
            tb:SetPoint("LEFT", tabButtons[i - 1], "RIGHT", 2, 0)
        end
        WR.Skin.SkinTab(tb)
        WR.Skin.SetTabSelected(tb, i == currentTab)
    end

    if ui.body then
        ui.body:ClearAllPoints()
        ui.body:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 0, -58)
        ui.body:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", 0, 0)
    end

    WR.Skin.SkinPanel(ui.leftBox)
    WR.Skin.SkinPanel(ui.centerBox)
    WR.Skin.SkinPanel(ui.commonBox)
    WR.Skin.SkinPanel(ui.appearanceBox)
    WR.Skin.SkinPanel(ui.consumablesBox)
    WR.Skin.SkinPanel(ui.previewBox, { inset = true })

    for _, btn in ipairs(ui.staticButtons) do
        WR.Skin.SkinButton(btn, true)
    end

    WR.Skin.SkinEditBox(ui.nameEdit, { padInput = true })
    WR.Skin.SkinCheckbox(ui.sharedCheck)
    WR.Skin.SkinCheckbox(ui.ambientAnimCheck)
    WR.Skin.SkinCheckbox(ui.soundCheck)
    WR.Skin.SkinCheckbox(ui.minimapCheck)
    WR.Skin.SkinCheckbox(ui.combatCheck)

    WR.Skin.SkinDropdown(ui.ringThemeDD)
    WR.Skin.SkinDropdown(ui.langDD)
    WR.Skin.SkinDropdown(ui.globalThemeDD)
    WR.Skin.SkinDropdown(ui.fontDD)

    WR.Skin.SkinScrollBar(ui.ringListScroll)
    WR.Skin.SkinScrollBar(ui.actScroll)
    WR.Skin.SkinScrollBar(ui.commonScroll)

    if ui.radiusSlider and ui.radiusSlider.slider then WR.Skin.SkinSlider(ui.radiusSlider.slider) end
    if ui.iconSizeSlider and ui.iconSizeSlider.slider then WR.Skin.SkinSlider(ui.iconSizeSlider.slider) end
    if ui.deadzoneSlider and ui.deadzoneSlider.slider then WR.Skin.SkinSlider(ui.deadzoneSlider.slider) end
    if ui.opacitySlider and ui.opacitySlider.slider then WR.Skin.SkinSlider(ui.opacitySlider.slider) end
    if ui.animSpeedSlider and ui.animSpeedSlider.slider then WR.Skin.SkinSlider(ui.animSpeedSlider.slider) end

    WR.Skin.RegisterAccentText(ui.listHeader)
    WR.Skin.RegisterAccentText(ui.actTitle)
    WR.Skin.RegisterAccentText(ui.commonHeader)
    WR.Skin.RegisterAccentText(ui.appearanceHeader)
    WR.Skin.RegisterAccentText(ui.consumablesHeader)

    if ui.consumablesRows then
        for _, row in ipairs(ui.consumablesRows) do
            WR.Skin.SkinRow(row.frame)
            WR.Skin.SkinDropdown(row.dd)
        end
    end

    for _, btn in ipairs(ringListButtons) do
        WR.Skin.SkinRow(btn)
    end
    for _, btn in ipairs(actionListButtons) do
        WR.Skin.SkinRow(btn)
    end
    for _, row in ipairs(commonActionRows) do
        WR.Skin.SkinRow(row)
        WR.Skin.SkinButton(row.addBtn, true)
    end
    for _, grp in ipairs(commonGroupHeaders) do
        WR.Skin.SkinRow(grp, { isGroup = true })
        WR.Skin.SkinButton(grp.addAllBtn, true)
        WR.Skin.RegisterAccentText(grp.label)
    end

    ConfigUI.OnEllesmereLooksChanged()
    ConfigUI.Refresh()
end

function ConfigUI.OnEllesmereLooksChanged()
    if not mainFrame or not (WR.Skin and WR.Skin.IsActive()) then
        return
    end
    if ui.title then
        ui.title:SetText(formatConfigTitle())
    end
end
