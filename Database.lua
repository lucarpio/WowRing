local addonName, WR = ...

local DB = {}
WR.DB = DB

DB.MAX_ACTIONS = 12

DB.RAID_MARKER_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
DB.RAID_MARKER_COORDS = {
    [1] = { 0.00, 0.25, 0.00, 0.25 }, -- Star
    [2] = { 0.25, 0.50, 0.00, 0.25 }, -- Circle
    [3] = { 0.50, 0.75, 0.00, 0.25 }, -- Diamond
    [4] = { 0.75, 1.00, 0.00, 0.25 }, -- Triangle
    [5] = { 0.00, 0.25, 0.25, 0.50 }, -- Moon
    [6] = { 0.25, 0.50, 0.25, 0.50 }, -- Square
    [7] = { 0.50, 0.75, 0.25, 0.50 }, -- Cross
    [8] = { 0.75, 1.00, 0.25, 0.50 }, -- Skull
}

-- Maps WoW /wm index (1..8) to corresponding raid target icon index
DB.WORLD_MARKERS = {
    { wmId = 1, raidIcon = 6, labelKey = "WM_1" }, -- Square
    { wmId = 2, raidIcon = 4, labelKey = "WM_2" }, -- Triangle
    { wmId = 3, raidIcon = 3, labelKey = "WM_3" }, -- Diamond
    { wmId = 4, raidIcon = 7, labelKey = "WM_4" }, -- Cross
    { wmId = 5, raidIcon = 1, labelKey = "WM_5" }, -- Star
    { wmId = 6, raidIcon = 2, labelKey = "WM_6" }, -- Circle
    { wmId = 7, raidIcon = 5, labelKey = "WM_7" }, -- Moon
    { wmId = 8, raidIcon = 8, labelKey = "WM_8" }, -- Skull
}

local WORLD_MARKER_BY_ID = {}
for _, wm in ipairs(DB.WORLD_MARKERS) do
    WORLD_MARKER_BY_ID[wm.wmId] = wm
end

DB.DEFAULT_SETTINGS = {
    language = "en",
    font = "AUTO",
    theme = "AUTO_CLASS",
    ringRadius = 110,
    iconSize = 44,
    deadzone = 30,
    opacity = 0.95,
    animSpeed = 1.0,
    ambientAnim = true,
    playSound = true,
    showMinimap = true,
    allowInCombat = true,
    minimapAngle = 225,
    smartPriority = {
        food = "BEST",
        drink = "BEST",
        hp_potion = "BEST",
        mp_potion = "BEST",
        bandage = "BEST",
    },
}

local function copyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            copyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function generateRingID()
    WowRingDB._nextId = (WowRingDB._nextId or 0) + 1
    return string.format("ring_%d_%d", time(), WowRingDB._nextId)
end

local function createStarterRing()
    local hearthName, _, _, _, _, _, _, _, _, hearthIcon = WR.Compat.GetItemInfo(6948)
    local _, _, _, _, fallbackIcon = WR.Compat.GetItemInfoInstant(6948)
    return {
        id = "ring_utilidades",
        name = WR.L("STARTER_RING_NAME"),
        keybind = "",
        shared = true,
        theme = "GLOBAL",
        actions = {
            {
                kind = "smart_food",
                name = WR.L("SMART_FOOD_LABEL"),
                icon = WR.SmartItems.DEFAULT_FOOD_ICON,
            },
            {
                kind = "smart_drink",
                name = WR.L("SMART_DRINK_LABEL"),
                icon = WR.SmartItems.DEFAULT_DRINK_ICON,
            },
            {
                kind = "hearthstone",
                id = 6948,
                name = hearthName or WR.L("HEARTHSTONE_LABEL"),
                icon = hearthIcon or fallbackIcon or 134414,
            },
        },
    }
end

function DB.Initialize()
    if type(WowRingDB) ~= "table" then
        WowRingDB = {}
    end
    if type(WowRingCharDB) ~= "table" then
        WowRingCharDB = {}
    end

    if type(WowRingDB.settings) ~= "table" then
        WowRingDB.settings = {}
    end
    copyDefaults(WowRingDB.settings, DB.DEFAULT_SETTINGS)

    if type(WowRingDB.rings) ~= "table" then
        WowRingDB.rings = {}
    end
    if type(WowRingCharDB.rings) ~= "table" then
        WowRingCharDB.rings = {}
    end

    if not WowRingDB.initialized then
        WowRingDB.initialized = true
        if #WowRingDB.rings == 0 and #WowRingCharDB.rings == 0 then
            WowRingDB.rings[1] = createStarterRing()
        end
    end

    for _, ring in ipairs(WowRingDB.rings) do
        ring.shared = true
        ring.theme = ring.theme or "GLOBAL"
        ring.keybind = ring.keybind or ""
        ring.actions = ring.actions or {}
    end
    for _, ring in ipairs(WowRingCharDB.rings) do
        ring.shared = false
        ring.theme = ring.theme or "GLOBAL"
        ring.keybind = ring.keybind or ""
        ring.actions = ring.actions or {}
    end
end

function DB.ResetAppearanceDefaults()
    local lang = WowRingDB.settings.language or DB.DEFAULT_SETTINGS.language
    local smartPrio = WowRingDB.settings.smartPriority
    for k, v in pairs(DB.DEFAULT_SETTINGS) do
        if k ~= "language" and k ~= "smartPriority" then
            if type(v) == "table" then
                if type(WowRingDB.settings[k]) ~= "table" then
                    WowRingDB.settings[k] = {}
                end
                copyDefaults(WowRingDB.settings[k], v)
            else
                WowRingDB.settings[k] = v
            end
        end
    end
    WowRingDB.settings.language = lang
    if type(smartPrio) ~= "table" then
        smartPrio = {}
        WowRingDB.settings.smartPriority = smartPrio
    end
    copyDefaults(smartPrio, DB.DEFAULT_SETTINGS.smartPriority)
end

function DB.GetSmartPriority(category)
    if WowRingDB and WowRingDB.settings and type(WowRingDB.settings.smartPriority) == "table" then
        if WowRingDB.settings.smartPriority[category] == "WEAKEST" then
            return "WEAKEST"
        end
    end
    return "BEST"
end

function DB.SetSmartPriority(category, mode)
    if not category or not (WowRingDB and WowRingDB.settings) then
        return
    end
    if type(WowRingDB.settings.smartPriority) ~= "table" then
        WowRingDB.settings.smartPriority = {}
    end
    WowRingDB.settings.smartPriority[category] = (mode == "WEAKEST") and "WEAKEST" or "BEST"
end

function DB.GetAllRings()
    local list = {}
    for _, ring in ipairs(WowRingCharDB.rings) do
        list[#list + 1] = ring
    end
    for _, ring in ipairs(WowRingDB.rings) do
        list[#list + 1] = ring
    end
    return list
end

function DB.GetRingById(ringId)
    if not ringId then
        return nil
    end
    for _, ring in ipairs(WowRingCharDB.rings) do
        if ring.id == ringId then
            return ring
        end
    end
    for _, ring in ipairs(WowRingDB.rings) do
        if ring.id == ringId then
            return ring
        end
    end
    return nil
end

function DB.CreateRing(name, shared)
    local ring = {
        id = generateRingID(),
        name = (name and name ~= "") and name or WR.L("NEW_RING_NAME"),
        keybind = "",
        shared = shared == true,
        theme = "GLOBAL",
        actions = {},
    }
    if ring.shared then
        WowRingDB.rings[#WowRingDB.rings + 1] = ring
    else
        WowRingCharDB.rings[#WowRingCharDB.rings + 1] = ring
    end
    return ring
end

function DB.DuplicateRing(ringId)
    local src = DB.GetRingById(ringId)
    if not src then
        return nil
    end
    local copy = {
        id = generateRingID(),
        name = WR.L("COPY_SUFFIX", src.name or WR.L("RING_FALLBACK")),
        keybind = "",
        shared = src.shared == true,
        theme = src.theme or "GLOBAL",
        actions = {},
    }
    for _, act in ipairs(src.actions) do
        copy.actions[#copy.actions + 1] = {
            kind = act.kind,
            id = act.id,
            name = act.name,
            icon = act.icon,
        }
    end
    if copy.shared then
        WowRingDB.rings[#WowRingDB.rings + 1] = copy
    else
        WowRingCharDB.rings[#WowRingCharDB.rings + 1] = copy
    end
    return copy
end

function DB.DeleteRing(ringId)
    for i, ring in ipairs(WowRingCharDB.rings) do
        if ring.id == ringId then
            table.remove(WowRingCharDB.rings, i)
            return true
        end
    end
    for i, ring in ipairs(WowRingDB.rings) do
        if ring.id == ringId then
            table.remove(WowRingDB.rings, i)
            return true
        end
    end
    return false
end

function DB.SetRingShared(ringId, shared)
    local ring = DB.GetRingById(ringId)
    if not ring then
        return false
    end
    local wantShared = shared == true
    if (ring.shared == true) == wantShared then
        return true
    end

    local fromList = ring.shared and WowRingDB.rings or WowRingCharDB.rings
    local toList = wantShared and WowRingDB.rings or WowRingCharDB.rings
    for i, r in ipairs(fromList) do
        if r.id == ringId then
            table.remove(fromList, i)
            break
        end
    end
    ring.shared = wantShared
    toList[#toList + 1] = ring
    return true
end

function DB.ClearKeybindConflict(keybind, exceptRingId)
    if not keybind or keybind == "" then
        return
    end
    for _, ring in ipairs(DB.GetAllRings()) do
        if ring.id ~= exceptRingId and ring.keybind == keybind then
            ring.keybind = ""
        end
    end
end

function DB.HasAction(ringId, kind, id)
    local ring = DB.GetRingById(ringId)
    if not ring then
        return false
    end
    for _, act in ipairs(ring.actions) do
        if act.kind == kind and act.id == id then
            return true
        end
    end
    return false
end

function DB.AddAction(ringId, action)
    local ring = DB.GetRingById(ringId)
    if not ring or not action then
        return false, WR.L("ERR_RING_NOT_FOUND")
    end
    if #ring.actions >= DB.MAX_ACTIONS then
        return false, WR.L("ERR_MAX_ACTIONS")
    end
    ring.actions[#ring.actions + 1] = action
    return true
end

function DB.AddActionsBatch(ringId, actionsList)
    local ring = DB.GetRingById(ringId)
    if not ring or not actionsList then
        return 0, false
    end
    local added = 0
    local hitLimit = false
    for _, act in ipairs(actionsList) do
        if not DB.HasAction(ringId, act.kind, act.id) then
            if #ring.actions >= DB.MAX_ACTIONS then
                hitLimit = true
                break
            end
            ring.actions[#ring.actions + 1] = {
                kind = act.kind,
                id = act.id,
                name = act.name,
                icon = act.icon,
            }
            added = added + 1
        end
    end
    return added, hitLimit
end

function DB.RemoveAction(ringId, index)
    local ring = DB.GetRingById(ringId)
    if not ring or not ring.actions[index] then
        return false
    end
    table.remove(ring.actions, index)
    return true
end

function DB.MoveAction(ringId, index, delta)
    local ring = DB.GetRingById(ringId)
    if not ring then
        return false
    end
    local target = index + delta
    if not ring.actions[index] or not ring.actions[target] then
        return false
    end
    ring.actions[index], ring.actions[target] = ring.actions[target], ring.actions[index]
    return true
end

function DB.ResolveAction(action)
    if not action then
        return nil
    end

    if action.kind == "spell" then
        local info = WR.Compat.GetSpellInfo(action.id) or WR.Compat.GetSpellInfo(action.name)
        local name = (info and info.name) or action.name or tostring(action.id or WR.L("SPELL_FALLBACK"))
        local icon = (info and info.iconID) or action.icon or 134400
        local spellID = (info and info.spellID) or action.id
        local usable, noMana = WR.Compat.IsSpellUsable(spellID or name)
        local cdStart, cdDur, _, cdDurObj = WR.Compat.GetSpellCooldown(spellID or name)
        return {
            kind = "spell",
            actionType = "spell",
            attrKey = "spell",
            actionValue = name,
            name = name,
            icon = icon,
            spellID = spellID,
            usable = usable,
            noMana = noMana,
            count = nil,
            cdStart = cdStart,
            cdDuration = cdDur,
            cdDurationObj = cdDurObj,
        }
    elseif action.kind == "macro" then
        local macroName = action.id or action.name
        local name, icon = nil, nil
        if macroName and GetMacroInfo then
            name, icon = GetMacroInfo(macroName)
        end
        return {
            kind = "macro",
            actionType = "macro",
            attrKey = "macro",
            actionValue = name or macroName,
            name = name or macroName or WR.L("MACRO_FALLBACK"),
            icon = icon or action.icon or 134400,
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "item" or action.kind == "hearthstone" then
        local itemID = (action.kind == "hearthstone") and 6948 or action.id
        local isHearthstone = (action.kind == "hearthstone") or (itemID == 6948)
        local itemName, _, _, _, _, _, _, _, _, itemIcon = WR.Compat.GetItemInfo(itemID)
        if not itemIcon and itemID then
            local _, _, _, _, instantIcon = WR.Compat.GetItemInfoInstant(itemID)
            itemIcon = instantIcon
        end
        local count = WR.Compat.GetItemCount(itemID)
        local usable, noMana = WR.Compat.IsUsableItem(itemID)
        local cdStart, cdDur = WR.Compat.GetItemCooldown(itemID)
        local fallbackName = (action.kind == "hearthstone") and WR.L("HEARTHSTONE_LABEL") or WR.L("ITEM_FALLBACK", tostring(itemID))
        local baseName = itemName or action.name or fallbackName
        local bindLoc = isHearthstone and WR.Compat.GetBindLocation() or nil
        return {
            kind = action.kind,
            actionType = "item",
            attrKey = "item",
            actionValue = itemID and ("item:" .. tostring(itemID)) or nil,
            name = baseName,
            subLabel = bindLoc,
            listName = bindLoc and (baseName .. " (" .. bindLoc .. ")") or baseName,
            icon = itemIcon or action.icon or 134414,
            itemID = itemID,
            usable = usable and count > 0,
            noMana = noMana,
            count = count,
            cdStart = cdStart,
            cdDuration = cdDur,
        }
    elseif action.kind == "smart_food"
        or action.kind == "smart_drink"
        or action.kind == "smart_hp_potion"
        or action.kind == "smart_mp_potion"
        or action.kind == "smart_bandage" then
        local itemID, name, icon, count = WR.SmartItems.GetResolved(action.kind)
        local usable, noMana = true, false
        local cdStart, cdDur = 0, 0
        if itemID then
            usable, noMana = WR.Compat.IsUsableItem(itemID)
            cdStart, cdDur = WR.Compat.GetItemCooldown(itemID)
        else
            usable = false
        end
        return {
            kind = action.kind,
            actionType = itemID and "item" or nil,
            attrKey = itemID and "item" or nil,
            actionValue = itemID and ("item:" .. tostring(itemID)) or nil,
            name = name,
            icon = icon,
            itemID = itemID,
            usable = usable and count > 0,
            noMana = noMana,
            count = count,
            cdStart = cdStart,
            cdDuration = cdDur,
        }
    elseif action.kind == "smart_mount" then
        local macrotext, name, icon, usable = WR.SmartItems.GetMountResolved()
        return {
            kind = "smart_mount",
            actionType = macrotext and "macro" or nil,
            attrKey = macrotext and "macrotext" or nil,
            actionValue = macrotext,
            name = name,
            icon = icon,
            usable = usable,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "ready_check" then
        return {
            kind = "ready_check",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/readycheck",
            name = WR.L("READY_CHECK_LABEL"),
            icon = "Interface\\RAIDFRAME\\ReadyCheck-Ready",
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "pull_countdown" then
        return {
            kind = "pull_countdown",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/countdown 10",
            name = WR.L("PULL_10_LABEL"),
            icon = 134376,
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "pull_countdown_5" then
        return {
            kind = "pull_countdown_5",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/countdown 5",
            name = WR.L("PULL_5_LABEL"),
            icon = 134377,
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "raid_marker" then
        local rmId = tonumber(action.id) or 8
        if rmId < 1 or rmId > 8 then rmId = 8 end
        return {
            kind = "raid_marker",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/tm " .. tostring(rmId),
            name = WR.L("RM_" .. tostring(rmId)),
            icon = DB.RAID_MARKER_TEX,
            texCoord = DB.RAID_MARKER_COORDS[rmId],
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "raid_marker_clear" then
        return {
            kind = "raid_marker_clear",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/tm 0",
            name = WR.L("RM_CLEAR"),
            icon = "Interface\\RAIDFRAME\\ReadyCheck-NotReady",
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "world_marker" then
        local wmId = tonumber(action.id) or 1
        local info = WORLD_MARKER_BY_ID[wmId] or DB.WORLD_MARKERS[1]
        return {
            kind = "world_marker",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/wm [@cursor] " .. tostring(info.wmId),
            name = WR.L(info.labelKey),
            icon = DB.RAID_MARKER_TEX,
            texCoord = DB.RAID_MARKER_COORDS[info.raidIcon],
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    elseif action.kind == "world_marker_clear" then
        return {
            kind = "world_marker_clear",
            actionType = "macro",
            attrKey = "macrotext",
            actionValue = "/cwm all",
            name = WR.L("WM_CLEAR"),
            icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
            usable = true,
            noMana = false,
            count = nil,
            cdStart = 0,
            cdDuration = 0,
        }
    end

    return nil
end
