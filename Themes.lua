local addonName, WR = ...

local Themes = {}
WR.Themes = Themes

Themes.MEDIA_PATH = "Interface\\AddOns\\" .. addonName .. "\\Media\\"

Themes.ORDER = {
    "AUTO_CLASS",
    "CLASSIC",
    "HORDE",
    "ALLIANCE",
    "WARRIOR",
    "PALADIN",
    "HUNTER",
    "ROGUE",
    "PRIEST",
    "SHAMAN",
    "MAGE",
    "WARLOCK",
    "DRUID",
}

Themes.RING_OPTION_ORDER = {
    "GLOBAL",
    "AUTO_CLASS",
    "CLASSIC",
    "HORDE",
    "ALLIANCE",
    "WARRIOR",
    "PALADIN",
    "HUNTER",
    "ROGUE",
    "PRIEST",
    "SHAMAN",
    "MAGE",
    "WARLOCK",
    "DRUID",
}

local function makeArt(key)
    local base = Themes.MEDIA_PATH .. "Themes\\" .. key .. "\\"
    return base .. "Ring.tga", base .. "Hub.tga", base .. "Slot.tga", base .. "Pointer.tga"
end

Themes.LIST = {
    GLOBAL = {
        key = "GLOBAL",
        labelKey = "THEME_GLOBAL",
    },
    AUTO_CLASS = {
        key = "AUTO_CLASS",
        labelKey = "THEME_AUTO_CLASS",
    },
    CLASSIC = {
        key = "CLASSIC",
        labelKey = "THEME_CLASSIC",
        ambientStyle = "CLASSIC",
        soundKitName = "IG_ABILITY_OPEN",
        soundFallback = 836,
        primary = { 0.72, 0.52, 0.28 },
        accent  = { 0.95, 0.78, 0.42 },
        glow    = { 0.95, 0.72, 0.32 },
        border  = { 0.80, 0.60, 0.34 },
        hub     = { 0.14, 0.10, 0.06 },
        text    = { 1.00, 0.90, 0.72 },
    },
    HORDE = {
        key = "HORDE",
        labelKey = "THEME_HORDE",
        crestType = "FACTION",
        faction = "Horde",
        ambientStyle = "WAR_DRUM",
        soundKitName = "IG_QUEST_LIST_OPEN",
        soundFallback = 844,
        primary = { 0.80, 0.12, 0.18 },
        accent  = { 0.92, 0.65, 0.20 },
        glow    = { 1.00, 0.25, 0.22 },
        border  = { 0.88, 0.22, 0.22 },
        hub     = { 0.16, 0.04, 0.05 },
        text    = { 1.00, 0.82, 0.78 },
    },
    ALLIANCE = {
        key = "ALLIANCE",
        labelKey = "THEME_ALLIANCE",
        crestType = "FACTION",
        faction = "Alliance",
        ambientStyle = "REGAL_SHIMMER",
        soundKitName = "IG_CHARACTER_INFO_OPEN",
        soundFallback = 839,
        primary = { 0.12, 0.48, 0.92 },
        accent  = { 0.96, 0.78, 0.24 },
        glow    = { 0.30, 0.68, 1.00 },
        border  = { 0.28, 0.62, 0.98 },
        hub     = { 0.04, 0.09, 0.18 },
        text    = { 0.86, 0.94, 1.00 },
    },
    WARRIOR = {
        key = "WARRIOR",
        labelKey = "CLASS_WARRIOR",
        crestType = "CLASS",
        classToken = "WARRIOR",
        ambientStyle = "IRON_FORGE",
        soundKitName = "IG_ABILITY_OPEN",
        soundFallback = 836,
        primary = { 0.78, 0.61, 0.43 },
        accent  = { 0.95, 0.78, 0.52 },
        glow    = { 0.92, 0.70, 0.45 },
        border  = { 0.85, 0.67, 0.48 },
        hub     = { 0.14, 0.10, 0.07 },
        text    = { 0.98, 0.88, 0.74 },
    },
    PALADIN = {
        key = "PALADIN",
        labelKey = "CLASS_PALADIN",
        crestType = "CLASS",
        classToken = "PALADIN",
        ambientStyle = "HOLY_RADIANCE",
        soundKitName = "IG_SPELLBOOK_OPEN",
        soundFallback = 829,
        primary = { 0.96, 0.74, 0.32 },
        accent  = { 1.00, 0.88, 0.48 },
        glow    = { 1.00, 0.82, 0.36 },
        border  = { 0.98, 0.78, 0.38 },
        hub     = { 0.18, 0.12, 0.05 },
        text    = { 1.00, 0.94, 0.76 },
    },
    HUNTER = {
        key = "HUNTER",
        labelKey = "CLASS_HUNTER",
        crestType = "CLASS",
        classToken = "HUNTER",
        ambientStyle = "RETICLE_LOCK",
        soundKitName = "IG_MINIMAP_OPEN",
        soundFallback = 821,
        primary = { 0.46, 0.78, 0.38 },
        accent  = { 0.82, 0.96, 0.52 },
        glow    = { 0.45, 0.90, 0.40 },
        border  = { 0.65, 0.85, 0.45 },
        hub     = { 0.09, 0.14, 0.06 },
        text    = { 0.88, 0.98, 0.76 },
    },
    ROGUE = {
        key = "ROGUE",
        labelKey = "CLASS_ROGUE",
        crestType = "CLASS",
        classToken = "ROGUE",
        ambientStyle = "SHADOW_SNAP",
        soundKitName = "IG_ABILITY_PAGE_TURN",
        soundFallback = 842,
        primary = { 0.94, 0.84, 0.28 },
        accent  = { 0.68, 0.94, 0.34 },
        glow    = { 0.96, 0.84, 0.30 },
        border  = { 0.88, 0.78, 0.30 },
        hub     = { 0.10, 0.10, 0.12 },
        text    = { 1.00, 0.96, 0.70 },
    },
    PRIEST = {
        key = "PRIEST",
        labelKey = "CLASS_PRIEST",
        crestType = "CLASS",
        classToken = "PRIEST",
        ambientStyle = "DIVINE_ASCENSION",
        soundKitName = "IG_SPELLBOOK_OPEN",
        soundFallback = 829,
        primary = { 0.92, 0.94, 0.98 },
        accent  = { 0.98, 0.86, 0.48 },
        glow    = { 0.96, 0.94, 1.00 },
        border  = { 0.92, 0.90, 0.84 },
        hub     = { 0.12, 0.13, 0.18 },
        text    = { 0.98, 0.98, 1.00 },
    },
    SHAMAN = {
        key = "SHAMAN",
        labelKey = "CLASS_SHAMAN",
        crestType = "CLASS",
        classToken = "SHAMAN",
        ambientStyle = "STORM_CRACKLE",
        soundKitName = "IG_MAINMENU_OPTION_CHECKBOX_ON",
        soundFallback = 856,
        primary = { 0.08, 0.56, 0.94 },
        accent  = { 0.28, 0.82, 1.00 },
        glow    = { 0.24, 0.76, 1.00 },
        border  = { 0.20, 0.66, 0.96 },
        hub     = { 0.04, 0.09, 0.18 },
        text    = { 0.78, 0.94, 1.00 },
    },
    MAGE = {
        key = "MAGE",
        labelKey = "CLASS_MAGE",
        crestType = "CLASS",
        classToken = "MAGE",
        ambientStyle = "ARCANE_SPIN",
        soundKitName = "IG_SPELLBOOK_OPEN",
        soundFallback = 829,
        primary = { 0.25, 0.78, 0.96 },
        accent  = { 0.62, 0.86, 1.00 },
        glow    = { 0.35, 0.86, 1.00 },
        border  = { 0.42, 0.80, 0.98 },
        hub     = { 0.05, 0.10, 0.20 },
        text    = { 0.82, 0.96, 1.00 },
    },
    WARLOCK = {
        key = "WARLOCK",
        labelKey = "CLASS_WARLOCK",
        crestType = "CLASS",
        classToken = "WARLOCK",
        ambientStyle = "FEL_SPIN",
        soundKitName = "IG_MAINMENU_OPTION_CHECKBOX_ON",
        soundFallback = 856,
        primary = { 0.60, 0.36, 0.86 },
        accent  = { 0.44, 0.96, 0.42 },
        glow    = { 0.46, 0.94, 0.42 },
        border  = { 0.68, 0.44, 0.92 },
        hub     = { 0.12, 0.06, 0.18 },
        text    = { 0.88, 0.98, 0.84 },
    },
    DRUID = {
        key = "DRUID",
        labelKey = "CLASS_DRUID",
        crestType = "CLASS",
        classToken = "DRUID",
        ambientStyle = "NATURE_SWAY",
        soundKitName = "IG_QUEST_LIST_OPEN",
        soundFallback = 844,
        primary = { 0.36, 0.84, 0.42 },
        accent  = { 1.00, 0.76, 0.24 },
        glow    = { 0.42, 0.92, 0.46 },
        border  = { 0.88, 0.66, 0.26 },
        hub     = { 0.09, 0.15, 0.07 },
        text    = { 0.92, 0.98, 0.78 },
    },
}

for key, entry in pairs(Themes.LIST) do
    if key ~= "GLOBAL" and key ~= "AUTO_CLASS" then
        local rTex, hTex, sTex, pTex = makeArt(key)
        entry.ringTex = rTex
        entry.hubTex = hTex
        entry.slotTex = sTex
        entry.pointerTex = pTex
    end
end

function Themes.GetLabel(key)
    local entry = Themes.LIST[key]
    if entry and entry.labelKey then
        return WR.L(entry.labelKey)
    end
    return tostring(key or "")
end

function Themes.GetPlayerClassToken()
    local _, classToken = UnitClass("player")
    if classToken and Themes.LIST[classToken] then
        return classToken
    end
    return "WARRIOR"
end

function Themes.ResolveKey(themeKey)
    local key = themeKey
    if not key or key == "GLOBAL" then
        key = (WowRingDB and WowRingDB.settings and WowRingDB.settings.theme) or "AUTO_CLASS"
    end
    if key == "AUTO_CLASS" then
        key = Themes.GetPlayerClassToken()
    end
    if not Themes.LIST[key] then
        key = Themes.GetPlayerClassToken()
    end
    return key
end

function Themes.GetTheme(ring)
    local requested = ring and ring.theme or "GLOBAL"
    local resolvedKey = Themes.ResolveKey(requested)
    return Themes.LIST[resolvedKey] or Themes.LIST.CLASSIC
end

function Themes.ApplyCrestTexture(texture, theme)
    if not texture or not theme then
        return
    end
    if theme.hubTex then
        texture:SetTexture(theme.hubTex)
        texture:SetTexCoord(0, 1, 0, 1)
        texture:SetVertexColor(1, 1, 1, 1)
        return
    end
    local classToken = theme.classToken or Themes.GetPlayerClassToken()
    texture:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classToken]
    if coords then
        texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    else
        texture:SetTexCoord(0, 1, 0, 1)
    end
    texture:SetVertexColor(1, 1, 1, 1)
end
