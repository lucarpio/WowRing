local addonName, WR = ...

local Fonts = {}
WR.Fonts = Fonts

local registered = {}
local initialized = false

local BUILTIN_ORDER = {
    { value = "BLIZZ_FRIZ", label = "Friz Quadrata (Blizzard)", path = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" },
    { value = "BLIZZ_ARIAL", label = "Arial Narrow (Blizzard)", path = "Fonts\\ARIALN.TTF" },
    { value = "BLIZZ_MORPHEUS", label = "Morpheus (Blizzard)", path = "Fonts\\MORPHEUS.TTF" },
    { value = "BLIZZ_SKURRI", label = "Skurri (Blizzard)", path = "Fonts\\skurri.TTF" },
}

local BUILTIN_MAP = {}
for _, item in ipairs(BUILTIN_ORDER) do
    BUILTIN_MAP[item.value] = item.path
end

local function getLSM()
    if LibStub then
        local ok, lib = pcall(LibStub, "LibSharedMedia-3.0", true)
        if ok and lib then
            return lib
        end
    end
    return nil
end

local function extractFontAndOutline(fn)
    if type(fn) ~= "function" then
        return nil, nil
    end
    local ok, a, b, c = pcall(fn)
    if not ok or type(a) ~= "string" or a == "" then
        return nil, nil
    end
    local outline = nil
    if type(c) == "string" then
        outline = c
    elseif type(b) == "string" and not b:lower():match("%.ttf$") and not b:lower():match("%.otf$") then
        outline = b
    end
    if outline == nil then
        outline = "OUTLINE"
    end
    return a, outline
end

local function queryEllesmereFont()
    local api = WR.Skin and WR.Skin.GetAPI and WR.Skin.GetAPI()
    if api and api.GetFont then
        local path, outline = extractFontAndOutline(api.GetFont)
        if path then
            return path, outline
        end
    end
    return nil, nil
end

function Fonts.Resolve()
    local choice = (WowRingDB and WowRingDB.settings and WowRingDB.settings.font) or "AUTO"

    if choice ~= "AUTO" then
        if BUILTIN_MAP[choice] then
            return BUILTIN_MAP[choice], "OUTLINE", choice
        end
        local lsm = getLSM()
        if lsm and lsm.Fetch then
            local ok, path = pcall(lsm.Fetch, lsm, "font", choice, true)
            if ok and type(path) == "string" and path ~= "" then
                return path, "OUTLINE", choice
            end
        end
    end

    local ePath, eOutline = queryEllesmereFont()
    if ePath then
        return ePath, eOutline or "OUTLINE", "ELLESMERE"
    end

    if GameFontNormal and GameFontNormal.GetFont then
        local gPath, _, gFlags = GameFontNormal:GetFont()
        if type(gPath) == "string" and gPath ~= "" then
            return gPath, (gFlags and gFlags ~= "" and gFlags or "OUTLINE"), "UI"
        end
    end

    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", "OUTLINE", "UI"
end

function Fonts.GetActiveSourceLabel()
    local _, _, source = Fonts.Resolve()
    if source == "ELLESMERE" then
        return "EllesmereUI"
    elseif source == "UI" then
        return WR.L("FONT_SOURCE_UI")
    elseif BUILTIN_MAP[source] then
        for _, item in ipairs(BUILTIN_ORDER) do
            if item.value == source then
                return item.label
            end
        end
    end
    return tostring(source)
end

function Fonts.GetFontChoices()
    local items = {
        { value = "AUTO", label = WR.L("FONT_AUTO") },
    }
    local lsm = getLSM()
    if lsm and lsm.List then
        local ok, names = pcall(lsm.List, lsm, "font")
        if ok and type(names) == "table" then
            local sorted = {}
            for _, name in ipairs(names) do
                sorted[#sorted + 1] = name
            end
            table.sort(sorted)
            for _, name in ipairs(sorted) do
                items[#items + 1] = { value = name, label = name }
            end
            return items
        end
    end
    for _, item in ipairs(BUILTIN_ORDER) do
        items[#items + 1] = { value = item.value, label = item.label }
    end
    return items
end

function Fonts.Apply(fs, size, flagsOverride)
    if not fs or not fs.SetFont then
        return
    end
    local fontPath, defaultFlags, source = Fonts.Resolve()
    local flags = (flagsOverride ~= nil) and flagsOverride or defaultFlags
    local ok = pcall(fs.SetFont, fs, fontPath, size, flags)
    if not ok then
        pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, flags)
    end
    if flags == "" and source == "ELLESMERE" and fs.SetShadowOffset then
        fs:SetShadowOffset(1, -1)
        if fs.SetShadowColor then
            fs:SetShadowColor(0, 0, 0, 0.85)
        end
    end
end

function Fonts.Register(fs, size, flagsOverride)
    if not fs then
        return
    end
    registered[#registered + 1] = {
        fs = fs,
        size = size,
        flags = flagsOverride,
    }
    Fonts.Apply(fs, size, flagsOverride)
end

function Fonts.RefreshAll()
    for _, entry in ipairs(registered) do
        Fonts.Apply(entry.fs, entry.size, entry.flags)
    end
    if WR.ConfigUI and WR.ConfigUI.RefreshFontStatus then
        WR.ConfigUI.RefreshFontStatus()
    end
end

function Fonts.Initialize()
    if initialized then
        return
    end
    initialized = true

    local lsm = getLSM()
    if lsm and lsm.RegisterCallback then
        pcall(lsm.RegisterCallback, Fonts, "LibSharedMedia_Registered", function(_, mediatype)
            if mediatype == "font" then
                Fonts.RefreshAll()
                if WR.ConfigUI and WR.ConfigUI.RefreshAppearanceTab then
                    WR.ConfigUI.RefreshAppearanceTab()
                end
            end
        end)
    end
end
