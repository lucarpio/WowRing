local addonName, WR = ...

local Core = CreateFrame("Frame", "WowRingEventFrame")
WR.Core = Core

local settingsWidgets = {}
local rescanPending = false
local mountRescanPending = false
local pendingRetryCount = 0
local MAX_PENDING_RETRIES = 3
local PENDING_RETRY_DELAYS = { 0.3, 0.7, 1.4 }

local scheduleSmartRescan

local function runSmartRescan()
    rescanPending = false
    if InCombatLockdown and InCombatLockdown() then
        WR.SmartItems.pendingCombatRescan = true
        return
    end
    local changed = WR.SmartItems.Scan()
    if changed then
        WR.SecureEngine.RebuildBindings()
    end
    if WR.ConfigUI then
        WR.ConfigUI.Refresh()
    end
    if WR.SmartItems.HasPendingData() and pendingRetryCount < MAX_PENDING_RETRIES then
        pendingRetryCount = pendingRetryCount + 1
        scheduleSmartRescan(PENDING_RETRY_DELAYS[pendingRetryCount], true)
    else
        pendingRetryCount = 0
    end
end

scheduleSmartRescan = function(delay, isRetry)
    if not isRetry then
        pendingRetryCount = 0
    end
    if not (C_Timer and C_Timer.After) then
        runSmartRescan()
        return
    end
    if rescanPending then
        return
    end
    rescanPending = true
    C_Timer.After(delay or 0.2, runSmartRescan)
end

local function runMountRescan()
    mountRescanPending = false
    local changed = WR.SmartItems.ScanMounts()
    if changed then
        WR.SecureEngine.RebuildBindings()
        if WR.ConfigUI then
            WR.ConfigUI.Refresh()
        end
    end
end

local function scheduleMountRescan(delay)
    if not (C_Timer and C_Timer.After) then
        runMountRescan()
        return
    end
    if mountRescanPending then
        return
    end
    mountRescanPending = true
    C_Timer.After(delay or 0.2, runMountRescan)
end

function Core.RefreshLocale()
    if settingsWidgets.desc then
        settingsWidgets.desc:SetText(WR.L("SETTINGS_DESC"))
    end
    if settingsWidgets.openBtn then
        settingsWidgets.openBtn:SetText(WR.L("BTN_OPEN_CONFIG"))
    end
end

local function registerBlizzardSettings()
    local panel = CreateFrame("Frame", "WowRingBlizzardSettingsPanel", UIParent)
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff00d1ffWowRing|r")
    WR.Fonts.Register(title, 16)
    settingsWidgets.panel = panel
    settingsWidgets.title = title

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    WR.Fonts.Register(desc, 12)
    settingsWidgets.desc = desc

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(210, 28)
    openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    openBtn:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            HideUIPanel(SettingsPanel)
        end
        if WR.ConfigUI then
            WR.ConfigUI.Open()
        end
    end)
    settingsWidgets.openBtn = openBtn

    Core.RefreshLocale()
    WR.Compat.RegisterSettingsPanel(panel, "WowRing")
end

function Core.ApplyEllesmereSkin()
    if not (WR.Skin and WR.Skin.IsActive()) then
        return
    end
    if settingsWidgets.openBtn then
        WR.Skin.SkinButton(settingsWidgets.openBtn, true)
    end
    Core.OnEllesmereLooksChanged()
end

function Core.OnEllesmereLooksChanged()
    if not (WR.Skin and WR.Skin.IsActive()) then
        return
    end
    if settingsWidgets.title then
        settingsWidgets.title:SetText(WR.Skin.FormatBrandedTitle())
    end
end

local function registerSlashCommands()
    SLASH_WOWRING1 = "/wowring"
    SLASH_WOWRING2 = "/wr"
    SlashCmdList["WOWRING"] = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
        if cmd == "test" then
            local rings = WR.DB.GetAllRings()
            if rings[1] then
                WR.RingUI.OpenTest(rings[1].id)
            end
        elseif cmd == "scan" then
            if InCombatLockdown and InCombatLockdown() then
                WR.SmartItems.pendingCombatRescan = true
                print("|cffffcc55WowRing:|r " .. WR.L("MSG_COMBAT_SCAN_DEFERRED"))
                WR.SmartItems.PrintDebug()
            else
                pendingRetryCount = 0
                WR.SmartItems.Scan()
                WR.SecureEngine.RebuildBindings()
                if WR.ConfigUI then
                    WR.ConfigUI.Refresh()
                end
                WR.SmartItems.PrintDebug()
            end
        elseif cmd == "reset" then
            WR.DB.ResetAppearanceDefaults()
            WR.Fonts.RefreshAll()
            WR.SecureEngine.RebuildBindings()
            if WR.ConfigUI then
                WR.ConfigUI.Refresh()
            end
            if WR.MinimapButton then
                WR.MinimapButton.Refresh()
            end
            print(WR.L("MSG_RESET"))
        else
            if WR.ConfigUI then
                WR.ConfigUI.Toggle()
            end
        end
    end
end

Core:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        WR.DB.Initialize()
        WR.Fonts.Initialize()
        WR.SmartItems.Scan()
        WR.RingUI.Initialize()
        WR.SecureEngine.Initialize()
        WR.ConfigUI.Initialize()
        WR.MinimapButton.Initialize()
        registerBlizzardSettings()
        if WR.Skin and WR.Skin.Initialize then
            WR.Skin.Initialize()
        end
        registerSlashCommands()
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        WR.Fonts.RefreshAll()
        WR.SmartItems.Scan()
        WR.SecureEngine.RebuildBindings()
        WR.MinimapButton.Refresh()
        if C_Timer and C_Timer.After then
            C_Timer.After(1.0, runSmartRescan)
            C_Timer.After(3.0, runSmartRescan)
        end
        if event == "PLAYER_LOGIN" then
            print(WR.L("MSG_LOADED"))
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "TOOLTIP_DATA_UPDATE" or event == "SPELL_DATA_LOAD_RESULT" then
        if WR.SmartItems.HasPendingData() and not (InCombatLockdown and InCombatLockdown()) then
            scheduleSmartRescan(0.2, true)
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if InCombatLockdown and InCombatLockdown() then
            WR.SmartItems.pendingCombatRescan = true
        else
            pendingRetryCount = 0
            local changed = WR.SmartItems.Scan()
            if changed then
                WR.SecureEngine.RebuildBindings()
            end
            if WR.ConfigUI then
                WR.ConfigUI.Refresh()
            end
            if WR.SmartItems.HasPendingData() then
                pendingRetryCount = 1
                scheduleSmartRescan(PENDING_RETRY_DELAYS[1], true)
            end
        end
    elseif event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_UPDATE" then
        scheduleSmartRescan(0.25)
    elseif event == "UNIT_AURA" then
        local hasWellFed = WR.Compat.HasWellFedBuff()
        if hasWellFed ~= WR.SmartItems.hasWellFed then
            if InCombatLockdown and InCombatLockdown() then
                WR.SmartItems.pendingCombatRescan = true
            else
                scheduleSmartRescan(0.15)
            end
        end
    elseif event == "SPELLS_CHANGED" or event == "UPDATE_MACROS" then
        WR.SecureEngine.RebuildBindings()
        if WR.ConfigUI then
            WR.ConfigUI.Refresh()
        end
    elseif event == "NEW_MOUNT_ADDED" then
        runMountRescan()
    elseif event == "COMPANION_UPDATE" then
        if arg1 == nil or arg1 == "MOUNT" then
            scheduleMountRescan(0.15)
        end
    elseif event == "MOUNT_JOURNAL_USABILITY_CHANGED" then
        scheduleMountRescan(0.25)
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        if event == "ZONE_CHANGED_NEW_AREA" then
            scheduleMountRescan(0.25)
        end
        scheduleSmartRescan(0.25)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if WR.SmartItems.pendingCombatRescan then
            pendingRetryCount = 0
            WR.SmartItems.Scan()
            WR.SecureEngine.RebuildBindings()
            if WR.ConfigUI then
                WR.ConfigUI.Refresh()
            end
            if WR.SmartItems.HasPendingData() then
                pendingRetryCount = 1
                scheduleSmartRescan(PENDING_RETRY_DELAYS[1], true)
            end
        elseif WR.SecureEngine.pendingRebuild then
            WR.SecureEngine.RebuildBindings()
        end
        if WR.ConfigUI then
            WR.ConfigUI.RefreshCombatBanner()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if WowRingDB and WowRingDB.settings and WowRingDB.settings.allowInCombat == false and WR.RingUI then
            WR.RingUI.Close(0, true)
        end
        if WR.ConfigUI then
            WR.ConfigUI.RefreshCombatBanner()
        end
    elseif event == "HEARTHSTONE_BOUND" then
        if WR.ConfigUI then
            WR.ConfigUI.Refresh()
        end
    end
end)

Core:RegisterEvent("ADDON_LOADED")
Core:RegisterEvent("PLAYER_LOGIN")
Core:RegisterEvent("PLAYER_ENTERING_WORLD")
Core:RegisterEvent("BAG_UPDATE_DELAYED")
Core:RegisterEvent("PLAYER_REGEN_ENABLED")
Core:RegisterEvent("PLAYER_REGEN_DISABLED")
Core:RegisterEvent("SPELLS_CHANGED")
Core:RegisterEvent("UPDATE_MACROS")
pcall(Core.RegisterEvent, Core, "NEW_MOUNT_ADDED")
pcall(Core.RegisterEvent, Core, "COMPANION_UPDATE")
pcall(Core.RegisterEvent, Core, "MOUNT_JOURNAL_USABILITY_CHANGED")
pcall(Core.RegisterEvent, Core, "ZONE_CHANGED_NEW_AREA")
pcall(Core.RegisterEvent, Core, "ZONE_CHANGED")
pcall(Core.RegisterEvent, Core, "ZONE_CHANGED_INDOORS")
pcall(Core.RegisterEvent, Core, "GET_ITEM_INFO_RECEIVED")
pcall(Core.RegisterEvent, Core, "TOOLTIP_DATA_UPDATE")
pcall(Core.RegisterEvent, Core, "SPELL_DATA_LOAD_RESULT")
pcall(Core.RegisterEvent, Core, "PLAYER_LEVEL_UP")
pcall(Core.RegisterEvent, Core, "SKILL_LINES_CHANGED")
pcall(Core.RegisterEvent, Core, "TRADE_SKILL_UPDATE")
pcall(Core.RegisterEvent, Core, "HEARTHSTONE_BOUND")
if Core.RegisterUnitEvent then
    pcall(Core.RegisterUnitEvent, Core, "UNIT_AURA", "player")
else
    pcall(Core.RegisterEvent, Core, "UNIT_AURA")
end
