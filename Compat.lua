local addonName, WR = ...

local Compat = {}
WR.Compat = Compat

local issecretvalue = _G.issecretvalue or function() return false end

function Compat.IsSecret(val)
    return issecretvalue(val) == true
end

local scanTooltip = CreateFrame("GameTooltip", "WowRingScanTooltip", nil, "GameTooltipTemplate")
scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")

function Compat.GetSpellInfo(spellIDOrName)
    if not spellIDOrName then
        return nil
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellIDOrName)
        if info then
            return {
                name = info.name,
                iconID = info.iconID,
                spellID = info.spellID,
            }
        end
    elseif GetSpellInfo then
        local name, _, icon, _, _, _, spellID = GetSpellInfo(spellIDOrName)
        if name then
            return {
                name = name,
                iconID = icon,
                spellID = spellID or (type(spellIDOrName) == "number" and spellIDOrName or nil),
            }
        end
    end
    return nil
end

function Compat.GetSpellCooldown(spellIDOrName)
    if not spellIDOrName then
        return 0, 0, 1, nil
    end
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spellIDOrName)
        if info then
            if issecretvalue(info.startTime) or issecretvalue(info.duration) then
                local durObj = info.isActive and C_Spell.GetSpellCooldownDuration and C_Spell.GetSpellCooldownDuration(spellIDOrName) or nil
                return 0, 0, 1, durObj
            end
            return info.startTime or 0, info.duration or 0, info.isEnabled and 1 or 0, nil
        end
        return 0, 0, 1, nil
    elseif GetSpellCooldown then
        local start, duration, enabled = GetSpellCooldown(spellIDOrName)
        if issecretvalue(start) or issecretvalue(duration) then
            return 0, 0, 1, nil
        end
        return start or 0, duration or 0, enabled or 1, nil
    end
    return 0, 0, 1, nil
end

function Compat.IsSpellUsable(spellIDOrName)
    if not spellIDOrName then
        return true, false
    end
    if C_Spell and C_Spell.IsSpellUsable then
        local usable, noMana = C_Spell.IsSpellUsable(spellIDOrName)
        local u = (not issecretvalue(usable)) and (usable ~= false) or true
        local nm = (not issecretvalue(noMana)) and (noMana == true) or false
        return u, nm
    elseif IsUsableSpell then
        local usable, noMana = IsUsableSpell(spellIDOrName)
        local u = (not issecretvalue(usable)) and (usable ~= false) or true
        local nm = (not issecretvalue(noMana)) and (noMana == true) or false
        return u, nm
    end
    return true, false
end

function Compat.GetItemInfo(itemIDOrName)
    if not itemIDOrName then
        return nil
    end
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemIDOrName)
    elseif GetItemInfo then
        return GetItemInfo(itemIDOrName)
    end
    return nil
end

function Compat.GetItemInfoInstant(itemIDOrName)
    if not itemIDOrName then
        return nil
    end
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(itemIDOrName)
    elseif GetItemInfoInstant then
        return GetItemInfoInstant(itemIDOrName)
    end
    return nil
end

function Compat.GetItemCount(itemIDOrName)
    if not itemIDOrName then
        return 0
    end
    local count = 0
    if C_Item and C_Item.GetItemCount then
        count = C_Item.GetItemCount(itemIDOrName, false, false, false) or 0
    elseif GetItemCount then
        count = GetItemCount(itemIDOrName, false) or 0
    end
    if issecretvalue(count) then
        return 0
    end
    return count
end

function Compat.GetItemCooldown(itemID)
    if not itemID then
        return 0, 0, 1
    end
    if C_Container and C_Container.GetItemCooldown then
        local start, duration, enabled = C_Container.GetItemCooldown(itemID)
        if issecretvalue(start) or issecretvalue(duration) then
            return 0, 0, 1
        end
        return start or 0, duration or 0, enabled or 1
    elseif C_Item and C_Item.GetItemCooldown then
        local start, duration, enabled = C_Item.GetItemCooldown(itemID)
        if issecretvalue(start) or issecretvalue(duration) then
            return 0, 0, 1
        end
        return start or 0, duration or 0, enabled or 1
    elseif GetItemCooldown then
        local start, duration, enabled = GetItemCooldown(itemID)
        if issecretvalue(start) or issecretvalue(duration) then
            return 0, 0, 1
        end
        return start or 0, duration or 0, enabled or 1
    end
    return 0, 0, 1
end

function Compat.IsUsableItem(itemID)
    if not itemID then
        return true, false
    end
    if C_Item and C_Item.IsUsableItem then
        local usable, noMana = C_Item.IsUsableItem(itemID)
        local u = (not issecretvalue(usable)) and (usable ~= false) or true
        local nm = (not issecretvalue(noMana)) and (noMana == true) or false
        return u, nm
    elseif IsUsableItem then
        local usable, noMana = IsUsableItem(itemID)
        local u = (not issecretvalue(usable)) and (usable ~= false) or true
        local nm = (not issecretvalue(noMana)) and (noMana == true) or false
        return u, nm
    end
    return true, false
end

function Compat.GetContainerNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

function Compat.GetContainerItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        return C_Container.GetContainerItemID(bag, slot)
    elseif GetContainerItemID then
        return GetContainerItemID(bag, slot)
    end
    return nil
end

function Compat.GetContainerItemInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        return C_Container.GetContainerItemInfo(bag, slot)
    elseif GetContainerItemInfo then
        local texture, count, locked, quality, readable, lootable, itemLink, isFiltered, noValue, itemID = GetContainerItemInfo(bag, slot)
        if itemID or texture then
            return {
                iconFileID = texture,
                stackCount = count or 1,
                isLocked = locked,
                quality = quality,
                isReadable = readable,
                hasLoot = lootable,
                hyperlink = itemLink,
                itemID = itemID,
            }
        end
    end
    return nil
end

function Compat.GetSpellIDFromCursor(cursorSlot, bookType, cursorSpellID)
    if type(cursorSpellID) == "number" and cursorSpellID > 0 then
        return cursorSpellID
    end
    if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        if bookType == "pet" and Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet then
            bank = Enum.SpellBookSpellBank.Pet
        end
        local info = C_SpellBook.GetSpellBookItemInfo(cursorSlot, bank)
        if info then
            return info.spellID or info.actionID
        end
    end
    if GetSpellBookItemInfo then
        local _, id = GetSpellBookItemInfo(cursorSlot, bookType or "spell")
        if type(id) == "number" and id > 0 then
            return id
        end
    end
    return nil
end

function Compat.GetItemSpell(itemIDOrLink)
    if not itemIDOrLink then
        return nil, nil
    end
    local name, spellID = nil, nil
    if C_Item and C_Item.GetItemSpell then
        local ok, a, b = pcall(C_Item.GetItemSpell, itemIDOrLink)
        if ok then
            name, spellID = a, b
        end
    elseif GetItemSpell then
        local ok, a, b = pcall(GetItemSpell, itemIDOrLink)
        if ok then
            name, spellID = a, b
        end
    end
    if issecretvalue(name) then name = nil end
    if issecretvalue(spellID) then spellID = nil end
    return name, spellID
end

function Compat.GetSpellDescription(spellID)
    if not spellID then
        return nil
    end
    local desc = nil
    if C_Spell and C_Spell.GetSpellDescription then
        local ok, d = pcall(C_Spell.GetSpellDescription, spellID)
        if ok then
            desc = d
        end
    elseif GetSpellDescription then
        local ok, d = pcall(GetSpellDescription, spellID)
        if ok then
            desc = d
        end
    end
    if issecretvalue(desc) or type(desc) ~= "string" then
        return nil
    end
    return desc
end

function Compat.RequestLoadItemDataByID(itemID)
    if itemID and C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
end

local function isRedColor(r, g, b)
    if issecretvalue(r) or issecretvalue(g) or issecretvalue(b) then
        return false
    end
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
        return false
    end
    return r >= 0.85 and g <= 0.30 and b <= 0.30
end

local function extractColorRGB(colorObj)
    if not colorObj or issecretvalue(colorObj) or type(colorObj) ~= "table" then
        return nil, nil, nil
    end
    if type(colorObj.GetRGB) == "function" then
        local ok, r, g, b = pcall(colorObj.GetRGB, colorObj)
        if ok then
            return r, g, b
        end
    end
    return colorObj.r, colorObj.g, colorObj.b
end

local function extractTooltipDataEntries(data)
    local entries = {}
    if not (data and data.lines) then
        return entries
    end
    for _, line in ipairs(data.lines) do
        local left = line.leftText
        if type(left) == "string" and left ~= "" and not issecretvalue(left) then
            local r, g, b = extractColorRGB(line.leftColor)
            entries[#entries + 1] = { text = left, isRed = isRedColor(r, g, b) }
        end
        local right = line.rightText
        if type(right) == "string" and right ~= "" and not issecretvalue(right) then
            local r, g, b = extractColorRGB(line.rightColor)
            entries[#entries + 1] = { text = right, isRed = isRedColor(r, g, b) }
        end
    end
    return entries
end

function Compat.GetBagItemTooltipEntries(bag, slot, itemLink, itemID)
    local entries = {}
    local dataInstanceID = nil

    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and data then
            dataInstanceID = data.dataInstanceID
            entries = extractTooltipDataEntries(data)
        end
    end

    if #entries < 2 and itemLink and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, itemLink)
        if ok and data then
            local linkEntries = extractTooltipDataEntries(data)
            if #linkEntries > #entries then
                entries = linkEntries
            end
        end
    end

    if #entries < 2 and itemID and C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and data then
            local idEntries = extractTooltipDataEntries(data)
            if #idEntries > #entries then
                entries = idEntries
            end
        end
    end

    if #entries < 2 then
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanTooltip:ClearLines()
        scanTooltip:SetBagItem(bag, slot)
        local numLines = scanTooltip:NumLines()
        local fbEntries = {}
        for i = 1, numLines do
            local left = _G["WowRingScanTooltipTextLeft" .. i]
            local right = _G["WowRingScanTooltipTextRight" .. i]
            if left then
                local text = left:GetText()
                if type(text) == "string" and text ~= "" and not issecretvalue(text) then
                    local r, g, b = left:GetTextColor()
                    fbEntries[#fbEntries + 1] = { text = text, isRed = isRedColor(r, g, b) }
                end
            end
            if right then
                local text = right:GetText()
                if type(text) == "string" and text ~= "" and not issecretvalue(text) then
                    local r, g, b = right:GetTextColor()
                    fbEntries[#fbEntries + 1] = { text = text, isRed = isRedColor(r, g, b) }
                end
            end
        end
        if #fbEntries > #entries then
            entries = fbEntries
        end
    end

    return entries, dataInstanceID
end

function Compat.GetBagItemTooltipLines(bag, slot, itemLink, itemID)
    local entries, dataInstanceID = Compat.GetBagItemTooltipEntries(bag, slot, itemLink, itemID)
    local lines = {}
    for _, entry in ipairs(entries) do
        lines[#lines + 1] = entry.text
    end
    return lines, dataInstanceID
end

local AURA_ACCENT_MAP = {
    ["\195\129"] = "a", ["\195\161"] = "a",
    ["\195\137"] = "e", ["\195\169"] = "e",
    ["\195\141"] = "i", ["\195\173"] = "i",
    ["\195\147"] = "o", ["\195\179"] = "o",
    ["\195\154"] = "u", ["\195\186"] = "u",
    ["\195\145"] = "n", ["\195\177"] = "n",
}

local function normalizeAuraName(name)
    if type(name) ~= "string" or name == "" or issecretvalue(name) then
        return ""
    end
    local s = name:lower()
    for accented, ascii in pairs(AURA_ACCENT_MAP) do
        if s:find(accented, 1, true) then
            s = s:gsub(accented, ascii)
        end
    end
    return s
end

function Compat.HasWellFedBuff()
    for i = 1, 60 do
        local name = nil
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if ok and aura then
                name = aura.name
            elseif not ok or not aura then
                break
            end
        elseif UnitBuff then
            local ok, auraName = pcall(UnitBuff, "player", i)
            if ok and auraName then
                name = auraName
            else
                break
            end
        else
            break
        end

        if type(name) == "string" and name ~= "" and not issecretvalue(name) then
            local norm = normalizeAuraName(name)
            if norm:find("well fed", 1, true) or norm:find("bien alimentad", 1, true) then
                return true
            end
        end
    end
    return false
end

function Compat.GetPlayerMaxHealth()
    if not UnitHealthMax then
        return nil
    end
    local ok, val = pcall(UnitHealthMax, "player")
    if not ok or issecretvalue(val) or type(val) ~= "number" or val <= 0 then
        return nil
    end
    return val
end

function Compat.GetPlayerMaxMana()
    if not UnitPowerMax then
        return nil
    end
    local manaType = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
    local ok, val = pcall(UnitPowerMax, "player", manaType)
    if not ok or issecretvalue(val) or type(val) ~= "number" or val <= 0 then
        return nil
    end
    return val
end

function Compat.GetCurrentZoneNames()
    local names = {}
    local seen = {}
    local function addName(val)
        if type(val) == "string" and val ~= "" and not issecretvalue(val) and not seen[val] then
            seen[val] = true
            names[#names + 1] = val
        end
    end
    if GetRealZoneText then
        local ok, z = pcall(GetRealZoneText)
        if ok then addName(z) end
    end
    if GetZoneText then
        local ok, z = pcall(GetZoneText)
        if ok then addName(z) end
    end
    if GetSubZoneText then
        local ok, z = pcall(GetSubZoneText)
        if ok then addName(z) end
    end
    if GetInstanceInfo then
        local ok, instName = pcall(GetInstanceInfo)
        if ok then addName(instName) end
    end
    return names
end

function Compat.PlayOpenSound(theme)
    if not PlaySound then
        return
    end
    local kit = nil
    if theme and theme.soundKitName and SOUNDKIT and SOUNDKIT[theme.soundKitName] then
        kit = SOUNDKIT[theme.soundKitName]
    elseif theme and theme.soundFallback then
        kit = theme.soundFallback
    end
    if not kit then
        kit = (SOUNDKIT and (SOUNDKIT.IG_ABILITY_OPEN or SOUNDKIT.IG_CHARACTER_INFO_TAB or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)) or 836
    end
    pcall(PlaySound, kit, "SFX")
end

function Compat.RegisterSettingsPanel(panel, title)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, title)
        Settings.RegisterAddOnCategory(category)
        return category
    elseif InterfaceOptions_AddCategory then
        panel.name = title
        InterfaceOptions_AddCategory(panel)
        return panel
    end
    return nil
end

function Compat.OpenSpellbook()
    if InCombatLockdown and InCombatLockdown() then
        return false, "COMBAT"
    end
    if PlayerSpellsUtil then
        local spellbookTab = PlayerSpellsUtil.FrameTabs and PlayerSpellsUtil.FrameTabs.SpellBook or 1
        if PlayerSpellsFrame and PlayerSpellsFrame:IsShown() and PlayerSpellsFrame.SetTab then
            PlayerSpellsFrame:SetTab(spellbookTab)
        elseif PlayerSpellsUtil.ToggleSpellBookFrame then
            PlayerSpellsUtil.ToggleSpellBookFrame()
        elseif PlayerSpellsUtil.TogglePlayerSpellsFrame then
            PlayerSpellsUtil.TogglePlayerSpellsFrame(spellbookTab)
        end
        return true
    elseif ToggleSpellBook then
        if not (SpellBookFrame and SpellBookFrame:IsShown()) then
            ToggleSpellBook(BOOKTYPE_SPELL or "spell")
        elseif SpellBookFrame.Raise then
            SpellBookFrame:Raise()
        end
        return true
    end
    return false, "UNAVAILABLE"
end

function Compat.OpenMacroFrame()
    if InCombatLockdown and InCombatLockdown() then
        return false, "COMBAT"
    end
    if ShowMacroFrame then
        if not (MacroFrame and MacroFrame:IsShown()) then
            ShowMacroFrame()
        elseif MacroFrame and MacroFrame.Raise then
            MacroFrame:Raise()
        end
        return true
    end
    local loader = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if loader then
        pcall(loader, "Blizzard_MacroUI")
    end
    if ShowMacroFrame then
        ShowMacroFrame()
        return true
    elseif MacroFrame and ShowUIPanel then
        ShowUIPanel(MacroFrame)
        return true
    end
    return false, "UNAVAILABLE"
end

function Compat.GetBindLocation()
    if not GetBindLocation then
        return nil
    end
    local ok, loc = pcall(GetBindLocation)
    if not ok or issecretvalue(loc) or type(loc) ~= "string" or loc == "" then
        return nil
    end
    return loc
end
