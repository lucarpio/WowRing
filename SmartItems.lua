local addonName, WR = ...

local SmartItems = {}
WR.SmartItems = SmartItems

SmartItems.DEFAULT_FOOD_ICON = 134062
SmartItems.DEFAULT_DRINK_ICON = 132794
SmartItems.DEFAULT_HP_POT_ICON = 134832
SmartItems.DEFAULT_MP_POT_ICON = 134851
SmartItems.DEFAULT_BANDAGE_ICON = 133685
SmartItems.DEFAULT_MOUNT_ICON = 132261

SmartItems.bestFood = nil
SmartItems.bestDrink = nil
SmartItems.bestHealthPotion = nil
SmartItems.bestManaPotion = nil
SmartItems.bestBandage = nil
SmartItems.mountInfo = nil
SmartItems.bagMount = nil
SmartItems.hasPendingData = false
SmartItems.hasWellFed = false
SmartItems.pendingCombatRescan = false
SmartItems._lastSeenConsumables = {}
SmartItems._lastDiagnostics = {}

local ACCENT_MAP = {
    ["\195\129"] = "a", ["\195\161"] = "a",
    ["\195\128"] = "a", ["\195\160"] = "a",
    ["\195\137"] = "e", ["\195\169"] = "e",
    ["\195\136"] = "e", ["\195\168"] = "e",
    ["\195\141"] = "i", ["\195\173"] = "i",
    ["\195\140"] = "i", ["\195\172"] = "i",
    ["\195\147"] = "o", ["\195\179"] = "o",
    ["\195\146"] = "o", ["\195\178"] = "o",
    ["\195\154"] = "u", ["\195\186"] = "u",
    ["\195\156"] = "u", ["\195\188"] = "u",
    ["\195\153"] = "u", ["\195\185"] = "u",
    ["\195\145"] = "n", ["\195\177"] = "n",
}

local function normalizeText(str)
    if type(str) ~= "string" or str == "" then
        return ""
    end
    local s = str:lower()
    for accented, ascii in pairs(ACCENT_MAP) do
        if s:find(accented, 1, true) then
            s = s:gsub(accented, ascii)
        end
    end
    return s
end

local function containsAny(haystack, needles)
    if not haystack or haystack == "" then
        return false
    end
    for _, word in ipairs(needles) do
        if haystack:find(word, 1, true) then
            return true
        end
    end
    return false
end

local USE_PREFIX_CUES = {
    "use:",
    "uso:",
    "usa:",
}

local SEATED_CUES = {
    "must remain seated",
    "remain seated",
    "seated",
    "while eating",
    "while drinking",
    "permanecer sentado",
    "estar sentado",
    "sentado",
    "mientras comes",
    "mientras bebes",
    "mientras tomas",
    "al comer",
    "al beber",
}

local FOOD_SPELL_CUES = {
    "food",
    "comida",
    "refreshment",
    "refrigerio",
    "eating",
    "well fed",
    "bien alimentado",
}

local FOOD_HINT_CUES = {
    "while eating",
    "mientras comes",
    "al comer",
    "well fed",
    "bien alimentado",
}

local DRINK_SPELL_CUES = {
    "drink",
    "bebida",
    "refreshment",
    "refrigerio",
    "drinking",
}

local DRINK_HINT_CUES = {
    "while drinking",
    "mientras bebes",
    "mientras tomas",
    "al beber",
}

local NON_FOOD_NAME_CUES = {
    "scroll",
    "pergamino",
    "oil",
    "aceite",
    "poison",
    "veneno",
    "sharpening",
    "weightstone",
    "piedra de afilar",
    "piedra de peso",
    "cauldron",
    "caldero",
}

local ELIXIR_FLASK_CUES = {
    "elixir",
    "flask",
    "frasco",
    "scroll",
    "pergamino",
}

local HEALTH_CUES = {
    "health",
    "salud",
    "vida",
    "vitalidad",
}

local HEAL_CUES = {
    "health",
    "salud",
    "vida",
    "heals",
    "heal ",
    "sana",
    "cura",
    "sanacion",
    "curacion",
    "damage",
    "dano",
}

local MANA_CUES = {
    "mana",
}

local RESTORE_VERBS = {
    "restore",
    "restaura",
    "recupera",
    "replenish",
    "devuelve",
    "heal",
    "sana",
    "cura",
    "regenera",
    "repone",
}

local BANDAGE_CUES = {
    "bandage",
    "venda",
    "vendaje",
    "first aid",
    "primeros auxilios",
}

local BUFF_FOOD_CUES = {
    "well fed",
    "bien alimentad",
    "spend at least",
    "si pasas al menos",
    "si dedicas al menos",
    "at least 10 sec",
    "al menos 10 s",
    "al menos 10 seg",
}

local TRANSIENT_RED_CUES = {
    "cooldown",
    "reutilizacion",
    "recarga",
    "combat",
    "combate",
    "dead",
    "muerto",
    "silenced",
    "silenciado",
    "stunned",
    "aturdido",
    "moving",
    "movimiento",
    "mounted",
    "montado",
}

local ZONE_RESTRICT_CUES = {
    "only usable in ",
    "usable only in ",
    "solo se puede usar en ",
    "solo utilizable en ",
    "unicamente usable en ",
}

local HEALTHSTONE_CUES = {
    "healthstone",
    "piedra de salud",
}

local MANA_GEM_CUES = {
    "mana gem",
    "gema de mana",
    "mana agate",
    "mana jade",
    "mana citrine",
    "mana ruby",
    "mana emerald",
    "mana sapphire",
    "agata de mana",
    "jade de mana",
    "citrino de mana",
    "rubi de mana",
    "esmeralda de mana",
    "zafiro de mana",
}

local POTION_CUES = {
    "potion",
    "pocion",
    "pocima",
    "draught",
    "brebaje",
    "tonic",
    "tonico",
    "healthstone",
    "piedra de salud",
    "mana gem",
    "gema de mana",
    "rejuvenation",
    "rejuvenecimiento",
}

local HP_POTION_NAME_CUES = {
    "healing potion",
    "health potion",
    "pocion de sanacion",
    "pocion de curacion",
    "pocion de vida",
    "pocion de salud",
    "rejuvenation",
    "rejuvenecimiento",
}

local MP_POTION_NAME_CUES = {
    "mana potion",
    "pocion de mana",
    "rejuvenation",
    "rejuvenecimiento",
}

local POTION_HP_BODY_CUES = {
    "health",
    "salud",
    "vida",
    "heals",
    "sana",
    "cura",
}

local MOUNT_ITEM_CUES = {
    "summons and dismisses a rideable",
    "summons and dismisses your",
    "invoca y retira una montura",
    "invoca y retira a tu",
}

local CONJURED_CUES = {
    "conjured",
    "conjurad",
}

function SmartItems.HasPendingData()
    return SmartItems.hasPendingData == true
end

local RESTRICTED_MOUNT_TYPES = {
    [232] = true, -- Vashj'ir seahorse (underwater only)
    [241] = true, -- Qiraji battle tanks (AQ40 only)
    [242] = true, -- Spectral mounts (dead only)
    [254] = true, -- Aquatic mounts (underwater only)
}

local function getPlayerFactionIndex()
    if not UnitFactionGroup then
        return nil
    end
    local faction = UnitFactionGroup("player")
    if faction == "Horde" then
        return 0
    elseif faction == "Alliance" then
        return 1
    end
    return nil
end

local function isRestrictedMountType(mountID)
    if not (C_MountJournal and C_MountJournal.GetMountInfoExtraByID) then
        return false
    end
    local ok, _, _, _, _, mountTypeID = pcall(C_MountJournal.GetMountInfoExtraByID, mountID)
    if ok and mountTypeID and RESTRICTED_MOUNT_TYPES[mountTypeID] then
        return true
    end
    return false
end

local function buildMountMacro(pool)
    local suffix = "\n/dismount [mounted]"
    if #pool == 1 then
        return "/cast [nomounted] " .. pool[1].name .. suffix
    end

    local prefix = "/castrandom [nomounted] "
    local names = {}
    local namesLen = 0
    local maxNamesLen = 250 - #prefix - #suffix

    for _, m in ipairs(pool) do
        if not m.name:find(",", 1, true) then
            local sepLen = (#names > 0) and 1 or 0
            if namesLen + sepLen + #m.name <= maxNamesLen then
                names[#names + 1] = m.name
                namesLen = namesLen + sepLen + #m.name
            end
            if #names >= 12 then
                break
            end
        end
    end

    if #names == 0 then
        return "/cast [nomounted] " .. pool[1].name .. suffix
    elseif #names == 1 then
        return "/cast [nomounted] " .. names[1] .. suffix
    end
    return prefix .. table.concat(names, ",") .. suffix
end

local function scanMountsFromJournal()
    if not C_MountJournal or not C_MountJournal.GetMountIDs or not C_MountJournal.GetMountInfoByID then
        return nil
    end

    local ids = C_MountJournal.GetMountIDs()
    if not ids or #ids == 0 then
        if SmartItems.mountInfo and SmartItems.mountInfo.fromJournal then
            return SmartItems.mountInfo
        end
        return nil
    end

    local playerFaction = getPlayerFactionIndex()
    local favIDs = {}

    local usableFavGeneral = {}
    local collectedFavGeneral = {}
    local usableGeneral = {}
    local collectedGeneral = {}
    local usableAny = {}
    local collectedAny = {}

    for _, mountID in ipairs(ids) do
        local name, _, icon, _, isUsable, _, isFavorite, isFactionSpecific, faction, shouldHideOnChar, isCollected = C_MountJournal.GetMountInfoByID(mountID)
        if type(name) == "string" and name ~= "" and not WR.Compat.IsSecret(name) and isCollected and not shouldHideOnChar then
            local wrongFaction = isFactionSpecific and playerFaction ~= nil and faction ~= nil and faction ~= playerFaction
            if not wrongFaction then
                local entry = { name = name, icon = icon or SmartItems.DEFAULT_MOUNT_ICON }
                local restricted = isRestrictedMountType(mountID)

                collectedAny[#collectedAny + 1] = entry
                if isUsable then
                    usableAny[#usableAny + 1] = entry
                end
                if isFavorite then
                    favIDs[#favIDs + 1] = tostring(mountID)
                end
                if not restricted then
                    collectedGeneral[#collectedGeneral + 1] = entry
                    if isUsable then
                        usableGeneral[#usableGeneral + 1] = entry
                    end
                    if isFavorite then
                        collectedFavGeneral[#collectedFavGeneral + 1] = entry
                        if isUsable then
                            usableFavGeneral[#usableFavGeneral + 1] = entry
                        end
                    end
                end
            end
        end
    end

    local favKey = table.concat(favIDs, ",")
    local collectedCount = #collectedAny

    local pool = nil
    local usedFallback = false
    if #usableFavGeneral > 0 then
        pool = usableFavGeneral
    elseif #collectedFavGeneral > 0 then
        pool = collectedFavGeneral
        usedFallback = true
    elseif #usableGeneral > 0 then
        pool = usableGeneral
    elseif #collectedGeneral > 0 then
        pool = collectedGeneral
        usedFallback = true
    elseif #usableAny > 0 then
        pool = usableAny
    elseif #collectedAny > 0 then
        pool = collectedAny
        usedFallback = true
    end

    if not pool or #pool == 0 then
        return nil
    end

    if usedFallback
        and SmartItems.mountInfo
        and SmartItems.mountInfo.fromJournal
        and SmartItems.mountInfo.isUsableSnapshot
        and SmartItems.mountInfo.favKey == favKey
        and SmartItems.mountInfo.collectedCount == collectedCount then
        return SmartItems.mountInfo
    end

    return {
        macrotext = buildMountMacro(pool),
        icon = pool[1].icon,
        count = #pool,
        fromJournal = true,
        isUsableSnapshot = not usedFallback,
        favKey = favKey,
        collectedCount = collectedCount,
    }
end

local EFFECT_STOP_CUES = {
    "if you spend",
    "si pasas",
    "si dedicas",
    "must remain seated",
    "remain seated",
    "debes permanecer",
    "permanecer sentado",
    "well fed",
    "bien alimentad",
}

local HEALTH_TARGET_PATTERNS = {
    "p%.? de salud",
    "p%.? de vida",
    "p%.? de dano",
    "puntos de salud",
    "puntos de vida",
    "puntos de dano",
    "health",
    "salud",
    "vida",
    "damage",
    "dano",
}

local MANA_TARGET_PATTERNS = {
    "p%.? de mana",
    "puntos de mana",
    "mana",
}

local PER_SEC_CUES = {
    "per sec",
    "per second",
    "por segundo",
    "cada segundo",
    "/sec",
    "/s",
}

local function isThousandsGrouped(s, sepPat)
    local rest = s:match("^%d%d?%d?(" .. sepPat .. "%d%d%d.*)$")
    if not rest then
        return false
    end
    return rest:gsub(sepPat .. "%d%d%d", "") == ""
end

local function parseLocalizedNumber(raw)
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    local s = raw:match("^%s*(.-)%s*$")
    if not s or s == "" then
        return nil
    end
    local hasDot = s:find(".", 1, true) ~= nil
    local hasComma = s:find(",", 1, true) ~= nil
    if hasDot and hasComma then
        local lastDot = s:match(".*()%.")
        local lastComma = s:match(".*(),")
        if lastDot > lastComma then
            s = s:gsub(",", "")
        else
            s = s:gsub("%.", ""):gsub(",", ".")
        end
    elseif hasComma then
        if isThousandsGrouped(s, ",") then
            s = s:gsub(",", "")
        else
            s = s:gsub(",", ".")
        end
    elseif hasDot then
        if isThousandsGrouped(s, "%.") then
            s = s:gsub("%.", "")
        end
    end
    return tonumber(s)
end

local function truncateBuffOrSeatTail(normStr)
    local earliest = nil
    for _, cue in ipairs(EFFECT_STOP_CUES) do
        local idx = normStr:find(cue, 1, true)
        if idx and (not earliest or idx < earliest) then
            earliest = idx
        end
    end
    if earliest and earliest > 1 then
        return normStr:sub(1, earliest - 1)
    end
    return normStr
end

local function extractNumericFromSegment(seg, maxPool)
    if not seg or seg == "" then
        return nil
    end
    -- Strip trailing duration clauses like "over 8 sec" or "durante 8 s"
    local clean = seg:gsub("%s+over%s+%d+[%.,]?%d*%s*sec.*$", "")
    clean = clean:gsub("%s+for%s+%d+[%.,]?%d*%s*sec.*$", "")
    clean = clean:gsub("%s+durante%s+%d+[%.,]?%d*%s*s[eg]*.*$", "")
    clean = clean:gsub("%s+en%s+%d+[%.,]?%d*%s*s[eg]*.*$", "")

    -- 1) Percentage: e.g. "35%" or "35 %"
    local pctRaw = clean:match("([%d%.,]+)%s*%%")
    if pctRaw then
        local pct = parseLocalizedNumber(pctRaw)
        if pct and pct > 0 then
            if maxPool and maxPool > 0 then
                return (pct / 100) * maxPool
            end
            return pct * 100
        end
    end

    -- 2) Range: "140 to 180", "140 a 180", "140 y 180", "140-180"
    local n1, n2 = clean:match("([%d%.,]+)%s+to%s+([%d%.,]+)")
    if not n1 then
        n1, n2 = clean:match("([%d%.,]+)%s+a%s+([%d%.,]+)")
    end
    if not n1 then
        n1, n2 = clean:match("([%d%.,]+)%s+y%s+([%d%.,]+)")
    end
    if not n1 then
        n1, n2 = clean:match("([%d%.,]+)%s*%-%s*([%d%.,]+)")
    end
    if n1 and n2 then
        local v1 = parseLocalizedNumber(n1)
        local v2 = parseLocalizedNumber(n2)
        if v1 and v2 and v1 > 0 and v2 > 0 then
            return (v1 + v2) * 0.5
        end
    end

    -- 3) Last standalone number in segment (closest to the target cue)
    local lastNum = nil
    for numStr in clean:gmatch("([%d][%d%.,]*)") do
        local stripped = numStr:gsub("[%.%,]+$", "")
        local v = parseLocalizedNumber(stripped)
        if v and v > 0 then
            lastNum = v
        end
    end
    return lastNum
end

local function extractDurationSeconds(sent)
    local d = sent:match("for%s+(%d+)%s*sec")
        or sent:match("over%s+(%d+)%s*sec")
        or sent:match("durante%s+(%d+)%s*s")
        or sent:match("en%s+(%d+)%s*s")
    return d and tonumber(d) or nil
end

local function collectTargetMatches(sent)
    local matches = {}
    local occupied = {}

    local function isFree(s, e)
        for _, span in ipairs(occupied) do
            if not (e < span[1] or s > span[2]) then
                return false
            end
        end
        return true
    end

    local function scanKind(patterns, kind)
        for _, pat in ipairs(patterns) do
            local pos = 1
            while true do
                local s, e = sent:find(pat, pos)
                if not s then
                    break
                end
                local prevOk = (s == 1) or not sent:sub(s - 1, s - 1):match("[%a]")
                local nextOk = (e == #sent) or not sent:sub(e + 1, e + 1):match("[%a]")
                if prevOk and nextOk and isFree(s, e) then
                    occupied[#occupied + 1] = { s, e }
                    matches[#matches + 1] = { s = s, e = e, kind = kind }
                end
                pos = e + 1
            end
        end
    end

    scanKind(HEALTH_TARGET_PATTERNS, "hp")
    scanKind(MANA_TARGET_PATTERNS, "mp")
    table.sort(matches, function(a, b) return a.s < b.s end)
    return matches
end

local function extractRestorePower(tooltipEntries, spellDesc, maxHealth, maxMana)
    local texts = {}
    for _, entry in ipairs(tooltipEntries) do
        local norm = normalizeText(entry.text)
        if containsAny(norm, USE_PREFIX_CUES) or containsAny(norm, RESTORE_VERBS) then
            texts[#texts + 1] = norm
        end
    end
    if type(spellDesc) == "string" and spellDesc ~= "" then
        texts[#texts + 1] = normalizeText(spellDesc)
    end

    local bestHp, bestMp = nil, nil

    for _, rawNorm in ipairs(texts) do
        local effectBody = truncateBuffOrSeatTail(rawNorm)
        effectBody = effectBody:gsub("([%s%d])p%.%s+", "%1p "):gsub("([%s%d])ptos?%.%s+", "%1ptos "):gsub("([%s%d])pts%.%s+", "%1pts ")
        local normalizedBreaks = effectBody:gsub(";", "\n"):gsub("%.%s+", "\n"):gsub("%.$", "\n")
        for sent in normalizedBreaks:gmatch("[^\n]+") do
            local hasRestoreOrUse = containsAny(sent, RESTORE_VERBS) or containsAny(sent, USE_PREFIX_CUES)
            if hasRestoreOrUse then
                local isPerSec = containsAny(sent, PER_SEC_CUES)
                local durSec = isPerSec and extractDurationSeconds(sent) or nil
                local mult = (isPerSec and durSec and durSec > 0) and durSec or 1

                local matches = collectTargetMatches(sent)
                if #matches > 0 then
                    local prevEnd = 0
                    for idx, m in ipairs(matches) do
                        local win = sent:sub(prevEnd + 1, m.s - 1)
                        local maxPool = (m.kind == "mp") and maxMana or maxHealth
                        local val = extractNumericFromSegment(win, maxPool)
                        if not val then
                            local nextStart = (matches[idx + 1] and (matches[idx + 1].s - 1)) or #sent
                            local postWin = sent:sub(m.e + 1, nextStart)
                            val = extractNumericFromSegment(postWin, maxPool)
                        end
                        if val and val > 0 then
                            local total = val * mult
                            if m.kind == "hp" then
                                if not bestHp or total > bestHp then
                                    bestHp = total
                                end
                            else
                                if not bestMp or total > bestMp then
                                    bestMp = total
                                end
                            end
                        end
                        prevEnd = m.e
                    end
                elseif not containsAny(sent, MANA_CUES) and containsAny(sent, { "heal", "sana", "cura" }) then
                    local val = extractNumericFromSegment(sent, maxHealth)
                    if val and val > 0 then
                        local total = val * mult
                        if not bestHp or total > bestHp then
                            bestHp = total
                        end
                    end
                end
            end
        end
    end

    return bestHp, bestMp
end

local function checkConsumableUsable(entries, fullNorm, minLevel, playerLevel)
    if minLevel > playerLevel then
        return false, "min_level(" .. tostring(minLevel) .. ">" .. tostring(playerLevel) .. ")"
    end

    for _, entry in ipairs(entries) do
        if entry.isRed then
            local norm = normalizeText(entry.text)
            if not containsAny(norm, TRANSIENT_RED_CUES) then
                return false, "red:" .. tostring(entry.text)
            end
        end
    end

    for _, cue in ipairs(ZONE_RESTRICT_CUES) do
        local _, cueEnd = fullNorm:find(cue, 1, true)
        if cueEnd then
            local snippet = fullNorm:sub(cueEnd + 1):match("^([^\n%.]+)") or ""
            snippet = snippet:match("^%s*(.-)%s*$") or ""
            if snippet ~= "" then
                local zoneNames = WR.Compat.GetCurrentZoneNames()
                if #zoneNames > 0 then
                    local matchedZone = false
                    for _, zName in ipairs(zoneNames) do
                        local zNorm = normalizeText(zName)
                        if zNorm ~= "" and (snippet:find(zNorm, 1, true) or zNorm:find(snippet, 1, true)) then
                            matchedZone = true
                            break
                        end
                    end
                    if not matchedZone then
                        return false, "zone:" .. snippet
                    end
                end
            end
        end
    end

    return true, nil
end

local function compareCandidateStrength(a, b)
    if a.hasPower and b.hasPower then
        local diff = a.power - b.power
        if math.abs(diff) > 0.01 then
            return (diff > 0) and 1 or -1
        end
    elseif a.hasPower ~= b.hasPower then
        -- Prefer candidates with a parsed tooltip power if the other lacks one only when levels are missing,
        -- otherwise compare itemLevel/minLevel cleanly so unparsed items don't falsely beat higher-tier ones.
        local aLvl = (a.itemLevel or 1) + (a.minLevel or 0) * 10
        local bLvl = (b.itemLevel or 1) + (b.minLevel or 0) * 10
        if aLvl ~= bLvl then
            return (aLvl > bLvl) and 1 or -1
        end
        return a.hasPower and 1 or -1
    end

    if (a.itemLevel or 1) ~= (b.itemLevel or 1) then
        return ((a.itemLevel or 1) > (b.itemLevel or 1)) and 1 or -1
    end
    if (a.minLevel or 0) ~= (b.minLevel or 0) then
        return ((a.minLevel or 0) > (b.minLevel or 0)) and 1 or -1
    end
    return 0
end

local function isBetterCandidate(a, b, mode)
    local cmp = compareCandidateStrength(a, b)
    if cmp ~= 0 then
        if mode == "WEAKEST" then
            return cmp < 0
        end
        return cmp > 0
    end

    if a.isFree ~= b.isFree then
        return a.isFree == true
    end
    if a.count ~= b.count then
        return a.count < b.count
    end
    if (a.itemLevel or 1) ~= (b.itemLevel or 1) then
        if mode == "WEAKEST" then
            return (a.itemLevel or 1) < (b.itemLevel or 1)
        end
        return (a.itemLevel or 1) > (b.itemLevel or 1)
    end
    if (a.minLevel or 0) ~= (b.minLevel or 0) then
        if mode == "WEAKEST" then
            return (a.minLevel or 0) < (b.minLevel or 0)
        end
        return (a.minLevel or 0) > (b.minLevel or 0)
    end
    return (a.itemID or 0) < (b.itemID or 0)
end

local function selectBestFromPool(pool, mode)
    if not pool or #pool == 0 then
        return nil
    end
    if mode == "WEAKEST" then
        local best = nil
        for _, c in ipairs(pool) do
            if not best or isBetterCandidate(c, best, "WEAKEST") then
                best = c
            end
        end
        return best
    end

    local bestFree = nil
    local bestRegular = nil
    for _, c in ipairs(pool) do
        if c.isFree then
            if not bestFree or isBetterCandidate(c, bestFree, "BEST") then
                bestFree = c
            end
        else
            if not bestRegular or isBetterCandidate(c, bestRegular, "BEST") then
                bestRegular = c
            end
        end
    end

    if bestFree and bestRegular then
        if bestFree.hasPower and bestRegular.hasPower then
            if bestFree.power >= (bestRegular.power * 0.80) then
                return bestFree
            end
            return bestRegular
        end
        if (bestFree.itemLevel or 1) >= ((bestRegular.itemLevel or 1) * 0.80) then
            return bestFree
        end
        return bestRegular
    end
    return bestFree or bestRegular
end

local function makeCandidate(itemID, name, icon, defaultIcon, count, itemLevel, minLevel, power, isFree, isBuffFood)
    return {
        itemID = itemID,
        name = name,
        icon = icon or defaultIcon,
        count = count or 1,
        itemLevel = itemLevel or 1,
        minLevel = minLevel or 0,
        power = power,
        hasPower = (type(power) == "number" and power > 0),
        isFree = (isFree == true),
        isBuffFood = (isBuffFood == true),
    }
end

function SmartItems.Scan(forceWhileCombat)
    if InCombatLockdown and InCombatLockdown() and not forceWhileCombat then
        SmartItems.pendingCombatRescan = true
        return false
    end

    SmartItems.pendingCombatRescan = false

    local prevFoodID = SmartItems.bestFood and SmartItems.bestFood.itemID or nil
    local prevDrinkID = SmartItems.bestDrink and SmartItems.bestDrink.itemID or nil
    local prevHpPotID = SmartItems.bestHealthPotion and SmartItems.bestHealthPotion.itemID or nil
    local prevMpPotID = SmartItems.bestManaPotion and SmartItems.bestManaPotion.itemID or nil
    local prevBandageID = SmartItems.bestBandage and SmartItems.bestBandage.itemID or nil
    local prevMountText = SmartItems.mountInfo and SmartItems.mountInfo.macrotext or nil

    SmartItems.hasPendingData = false
    SmartItems.hasWellFed = WR.Compat.HasWellFedBuff()
    wipe(SmartItems._lastSeenConsumables)
    wipe(SmartItems._lastDiagnostics)

    local playerLevel = UnitLevel("player") or 1
    local maxHealth = WR.Compat.GetPlayerMaxHealth()
    local maxMana = WR.Compat.GetPlayerMaxMana()
    local maxBags = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

    local consumableClass = (Enum and Enum.ItemClass and Enum.ItemClass.Consumable) or 0
    local miscClass = (Enum and Enum.ItemClass and Enum.ItemClass.Miscellaneous) or 15
    local subPotion = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.Potion) or 1
    local subElixir = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.Elixir) or 2
    local subFlask = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.Flask) or 3
    local subFood = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.FoodAndDrink) or 5
    local subBandage = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.Bandage) or 7

    local seen = {}
    local foodCandidates = {}
    local drinkCandidates = {}
    local hpPotCandidates = {}
    local mpPotCandidates = {}
    local bandageCandidates = {}
    local bagMount = nil

    for bag = 0, maxBags do
        local numSlots = WR.Compat.GetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local itemInfo = WR.Compat.GetContainerItemInfo(bag, slot)
            local itemID = (itemInfo and itemInfo.itemID) or WR.Compat.GetContainerItemID(bag, slot)
            if itemID and not seen[itemID] then
                seen[itemID] = true
                local itemRef = (itemInfo and itemInfo.hyperlink) or itemID
                local name, _, _, itemLevel, minLevel, _, _, _, _, icon, _, classID, subClassID = WR.Compat.GetItemInfo(itemRef)
                if classID == nil or subClassID == nil or icon == nil then
                    local _, _, _, _, instIcon, instClass, instSubClass = WR.Compat.GetItemInfoInstant(itemRef)
                    icon = icon or instIcon
                    classID = classID or instClass
                    subClassID = subClassID or instSubClass
                end
                icon = icon or (itemInfo and itemInfo.iconFileID)

                if not name then
                    SmartItems.hasPendingData = true
                    WR.Compat.RequestLoadItemDataByID(itemID)
                else
                    minLevel = minLevel or 0
                    itemLevel = itemLevel or 1
                    local count = WR.Compat.GetItemCount(itemID)
                    if count == 0 and itemInfo and itemInfo.stackCount then
                        count = itemInfo.stackCount
                    end
                    if count > 0 then
                        local nameNorm = normalizeText(name)
                        local isConsumable = (classID == nil or classID == consumableClass or classID == 0)
                        local isBandageHint = (subClassID == subBandage) or containsAny(nameNorm, BANDAGE_CUES)
                        local isMisc = (classID == miscClass)

                        if isConsumable or isBandageHint or isMisc then
                            local entries = WR.Compat.GetBagItemTooltipEntries(bag, slot, itemInfo and itemInfo.hyperlink, itemID)
                            if #entries < 2 then
                                SmartItems.hasPendingData = true
                            end
                            local spellName, spellID = WR.Compat.GetItemSpell(itemRef)
                            local spellDesc = spellID and WR.Compat.GetSpellDescription(spellID) or nil

                            local parts = {}
                            for _, entry in ipairs(entries) do
                                parts[#parts + 1] = entry.text
                            end
                            if type(spellName) == "string" and spellName ~= "" then
                                parts[#parts + 1] = spellName
                            end
                            if type(spellDesc) == "string" and spellDesc ~= "" then
                                parts[#parts + 1] = spellDesc
                            end

                            local fullNorm = normalizeText(table.concat(parts, "\n"))
                            local spellNorm = normalizeText(spellName or "")
                            local hasUseEffect = (spellID ~= nil)
                                or (spellNorm ~= "")
                                or containsAny(fullNorm, USE_PREFIX_CUES)

                            if isConsumable or isBandageHint then
                                local hpPower, mpPower = extractRestorePower(entries, spellDesc, maxHealth, maxMana)
                                local usableItem, rejectReason = checkConsumableUsable(entries, fullNorm, minLevel, playerLevel)

                                if #SmartItems._lastSeenConsumables < 12 then
                                    SmartItems._lastSeenConsumables[#SmartItems._lastSeenConsumables + 1] = {
                                        name = name,
                                        itemID = itemID,
                                        subClassID = subClassID,
                                        spellName = spellName,
                                        lineCount = #entries,
                                    }
                                end

                                if #SmartItems._lastDiagnostics < 24 then
                                    SmartItems._lastDiagnostics[#SmartItems._lastDiagnostics + 1] = {
                                        name = name,
                                        itemID = itemID,
                                        classID = classID,
                                        subClassID = subClassID,
                                        itemLevel = itemLevel,
                                        minLevel = minLevel,
                                        count = count,
                                        hpPower = hpPower,
                                        mpPower = mpPower,
                                        usable = usableItem,
                                        reason = rejectReason,
                                        hasUse = hasUseEffect,
                                    }
                                end

                                if usableItem and (hasUseEffect or (isConsumable and subClassID == subBandage)) then
                                    local isSeated = containsAny(fullNorm, SEATED_CUES)
                                    local isBandageItem = (subClassID == subBandage)
                                        or containsAny(nameNorm, BANDAGE_CUES)
                                        or containsAny(spellNorm, BANDAGE_CUES)
                                        or (containsAny(fullNorm, BANDAGE_CUES) and not isSeated)

                                    if isBandageItem and ((subClassID == subBandage) or containsAny(fullNorm, HEAL_CUES) or hpPower ~= nil) then
                                        bandageCandidates[#bandageCandidates + 1] = makeCandidate(
                                            itemID, name, icon, SmartItems.DEFAULT_BANDAGE_ICON,
                                            count, itemLevel, minLevel, hpPower, false, false
                                        )
                                    end

                                    if isConsumable then
                                        local isHealthstone = containsAny(nameNorm, HEALTHSTONE_CUES)
                                        local isManaGem = containsAny(nameNorm, MANA_GEM_CUES)
                                        local isElixirOrFlask = (subClassID == subElixir or subClassID == subFlask)
                                            or (not isHealthstone and not isManaGem and containsAny(nameNorm, ELIXIR_FLASK_CUES))

                                        local isPotionItem = not isSeated
                                            and not isBandageItem
                                            and not isElixirOrFlask
                                            and (
                                                (subClassID == subPotion)
                                                or isHealthstone
                                                or isManaGem
                                                or containsAny(nameNorm, POTION_CUES)
                                                or containsAny(spellNorm, POTION_CUES)
                                            )

                                        if isPotionItem then
                                            local hasRestoreVerb = containsAny(fullNorm, RESTORE_VERBS)

                                            if isHealthstone
                                                or (containsAny(fullNorm, POTION_HP_BODY_CUES) and hasRestoreVerb)
                                                or containsAny(nameNorm, HP_POTION_NAME_CUES) then
                                                hpPotCandidates[#hpPotCandidates + 1] = makeCandidate(
                                                    itemID, name, icon, SmartItems.DEFAULT_HP_POT_ICON,
                                                    count, itemLevel, minLevel, hpPower, isHealthstone, false
                                                )
                                            end

                                            if isManaGem
                                                or (containsAny(fullNorm, MANA_CUES) and hasRestoreVerb)
                                                or containsAny(nameNorm, MP_POTION_NAME_CUES) then
                                                mpPotCandidates[#mpPotCandidates + 1] = makeCandidate(
                                                    itemID, name, icon, SmartItems.DEFAULT_MP_POT_ICON,
                                                    count, itemLevel, minLevel, mpPower, isManaGem, false
                                                )
                                            end
                                        end

                                        local isFoodOrDrinkCandidate = not isBandageItem
                                            and not isPotionItem
                                            and not isElixirOrFlask
                                            and not containsAny(nameNorm, NON_FOOD_NAME_CUES)
                                            and (
                                                (subClassID == subFood)
                                                or isSeated
                                                or containsAny(spellNorm, FOOD_SPELL_CUES)
                                                or containsAny(spellNorm, DRINK_SPELL_CUES)
                                            )

                                        if isFoodOrDrinkCandidate then
                                            local restoresHealth = containsAny(fullNorm, HEALTH_CUES)
                                            local restoresMana = containsAny(fullNorm, MANA_CUES)
                                            local isFoodHint = containsAny(spellNorm, FOOD_SPELL_CUES) or containsAny(fullNorm, FOOD_HINT_CUES)
                                            local isDrinkHint = containsAny(spellNorm, DRINK_SPELL_CUES) or containsAny(fullNorm, DRINK_HINT_CUES)
                                            local isConjured = containsAny(fullNorm, CONJURED_CUES) or containsAny(nameNorm, CONJURED_CUES)
                                            local isBuffFood = containsAny(fullNorm, BUFF_FOOD_CUES)

                                            if restoresHealth or (isFoodHint and not (restoresMana and not restoresHealth)) then
                                                foodCandidates[#foodCandidates + 1] = makeCandidate(
                                                    itemID, name, icon, SmartItems.DEFAULT_FOOD_ICON,
                                                    count, itemLevel, minLevel, hpPower, isConjured, isBuffFood
                                                )
                                            end

                                            if restoresMana or (isDrinkHint and not restoresHealth) then
                                                drinkCandidates[#drinkCandidates + 1] = makeCandidate(
                                                    itemID, name, icon, SmartItems.DEFAULT_DRINK_ICON,
                                                    count, itemLevel, minLevel, mpPower, isConjured, false
                                                )
                                            end
                                        end
                                    end
                                end
                            end

                            if not bagMount and ((isMisc and subClassID == 5) or containsAny(fullNorm, MOUNT_ITEM_CUES)) then
                                bagMount = {
                                    macrotext = "/use [nomounted] item:" .. tostring(itemID) .. "\n/dismount [mounted]",
                                    icon = icon or SmartItems.DEFAULT_MOUNT_ICON,
                                    count = 1,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    local foodMode = WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority("food") or "BEST"
    local drinkMode = WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority("drink") or "BEST"
    local hpMode = WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority("hp_potion") or "BEST"
    local mpMode = WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority("mp_potion") or "BEST"
    local bandageMode = WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority("bandage") or "BEST"

    local buffFoods = {}
    local normalFoods = {}
    for _, f in ipairs(foodCandidates) do
        if f.isBuffFood then
            buffFoods[#buffFoods + 1] = f
        else
            normalFoods[#normalFoods + 1] = f
        end
    end

    local selectedFoodPool
    if not SmartItems.hasWellFed then
        selectedFoodPool = (#buffFoods > 0) and buffFoods or normalFoods
    else
        selectedFoodPool = (#normalFoods > 0) and normalFoods or buffFoods
    end

    local bestFood = selectBestFromPool(selectedFoodPool, foodMode)
    local bestDrink = selectBestFromPool(drinkCandidates, drinkMode)
    local bestHpPot = selectBestFromPool(hpPotCandidates, hpMode)
    local bestMpPot = selectBestFromPool(mpPotCandidates, mpMode)
    local bestBandage = selectBestFromPool(bandageCandidates, bandageMode)

    SmartItems.bestFood = bestFood
    SmartItems.bestDrink = bestDrink
    SmartItems.bestHealthPotion = bestHpPot
    SmartItems.bestManaPotion = bestMpPot
    SmartItems.bestBandage = bestBandage
    SmartItems.bagMount = bagMount
    SmartItems.mountInfo = scanMountsFromJournal() or bagMount

    local newFoodID = bestFood and bestFood.itemID or nil
    local newDrinkID = bestDrink and bestDrink.itemID or nil
    local newHpPotID = bestHpPot and bestHpPot.itemID or nil
    local newMpPotID = bestMpPot and bestMpPot.itemID or nil
    local newBandageID = bestBandage and bestBandage.itemID or nil
    local newMountText = SmartItems.mountInfo and SmartItems.mountInfo.macrotext or nil

    return (prevFoodID ~= newFoodID)
        or (prevDrinkID ~= newDrinkID)
        or (prevHpPotID ~= newHpPotID)
        or (prevMpPotID ~= newMpPotID)
        or (prevBandageID ~= newBandageID)
        or (prevMountText ~= newMountText)
end

function SmartItems.ScanMounts()
    local prevMountText = SmartItems.mountInfo and SmartItems.mountInfo.macrotext or nil
    SmartItems.mountInfo = scanMountsFromJournal() or SmartItems.bagMount
    local newMountText = SmartItems.mountInfo and SmartItems.mountInfo.macrotext or nil
    return prevMountText ~= newMountText
end

function SmartItems.GetResolved(kind)
    local map = {
        smart_food = { ref = SmartItems.bestFood, emptyKey = "SMART_FOOD_EMPTY", defIcon = SmartItems.DEFAULT_FOOD_ICON },
        smart_drink = { ref = SmartItems.bestDrink, emptyKey = "SMART_DRINK_EMPTY", defIcon = SmartItems.DEFAULT_DRINK_ICON },
        smart_hp_potion = { ref = SmartItems.bestHealthPotion, emptyKey = "SMART_HP_POT_EMPTY", defIcon = SmartItems.DEFAULT_HP_POT_ICON },
        smart_mp_potion = { ref = SmartItems.bestManaPotion, emptyKey = "SMART_MP_POT_EMPTY", defIcon = SmartItems.DEFAULT_MP_POT_ICON },
        smart_bandage = { ref = SmartItems.bestBandage, emptyKey = "SMART_BANDAGE_EMPTY", defIcon = SmartItems.DEFAULT_BANDAGE_ICON },
    }
    local entry = map[kind]
    if entry then
        if entry.ref then
            local count = WR.Compat.GetItemCount(entry.ref.itemID)
            if count > 0 then
                return entry.ref.itemID, entry.ref.name, entry.ref.icon, count
            elseif InCombatLockdown and InCombatLockdown() then
                return entry.ref.itemID, entry.ref.name, entry.ref.icon, 0
            end
        end
        return nil, WR.L(entry.emptyKey), entry.defIcon, 0
    end
    return nil, "", 134400, 0
end

function SmartItems.GetMountResolved()
    if SmartItems.mountInfo and SmartItems.mountInfo.macrotext then
        return SmartItems.mountInfo.macrotext, WR.L("SMART_MOUNT_LABEL"), SmartItems.mountInfo.icon or SmartItems.DEFAULT_MOUNT_ICON, true
    end
    return nil, WR.L("SMART_MOUNT_EMPTY"), SmartItems.DEFAULT_MOUNT_ICON, false
end

function SmartItems.PrintDebug()
    local function fmt(entry)
        if not entry then
            return "|cffff6666none|r"
        end
        local pwr = entry.hasPower and string.format(" pwr=%.0f", entry.power) or string.format(" ilvl=%d", tonumber(entry.itemLevel) or 1)
        return string.format("|cff66ff99%s|r (#%d x%d%s)", tostring(entry.name), tonumber(entry.itemID) or 0, tonumber(entry.count) or 0, pwr)
    end
    local function modeOf(cat)
        return (WR.DB and WR.DB.GetSmartPriority and WR.DB.GetSmartPriority(cat)) or "BEST"
    end
    print("|cff00d1ffWowRing Scan:|r"
        .. " WellFed=" .. (SmartItems.hasWellFed and "|cff66ff99yes|r" or "|cffffcc55no|r")
        .. " | Modes[F=" .. modeOf("food") .. ",D=" .. modeOf("drink") .. ",HP=" .. modeOf("hp_potion") .. ",MP=" .. modeOf("mp_potion") .. ",Aid=" .. modeOf("bandage") .. "]"
    )
    print("  Selected:"
        .. " Food=" .. fmt(SmartItems.bestFood)
        .. " | Drink=" .. fmt(SmartItems.bestDrink)
        .. " | HP=" .. fmt(SmartItems.bestHealthPotion)
        .. " | MP=" .. fmt(SmartItems.bestManaPotion)
        .. " | Aid=" .. fmt(SmartItems.bestBandage)
        .. " | Mount=" .. ((SmartItems.mountInfo and SmartItems.mountInfo.count) and ("|cff66ff99" .. SmartItems.mountInfo.count .. "|r") or "|cffff6666none|r")
    )
    if #SmartItems._lastDiagnostics > 0 then
        local maxShow = math.min(#SmartItems._lastDiagnostics, 16)
        for i = 1, maxShow do
            local d = SmartItems._lastDiagnostics[i]
            local status = d.usable and "|cff66ff99OK|r" or ("|cffff6666SKIP:" .. tostring(d.reason) .. "|r")
            local hpStr = d.hpPower and string.format("%.0f", d.hpPower) or "-"
            local mpStr = d.mpPower and string.format("%.0f", d.mpPower) or "-"
            print(string.format("  [%s] %s (#%d) cls=%s/%s ilvl=%d min=%d x%d hp=%s mp=%s",
                status, tostring(d.name), tonumber(d.itemID) or 0, tostring(d.classID), tostring(d.subClassID),
                tonumber(d.itemLevel) or 1, tonumber(d.minLevel) or 0, tonumber(d.count) or 0, hpStr, mpStr))
        end
    end
end
