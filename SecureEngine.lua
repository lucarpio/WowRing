local addonName, WR = ...

local SecureEngine = {}
WR.SecureEngine = SecureEngine

SecureEngine.pendingRebuild = false

local proxyFrame = nil
local bindingsOwner = nil
local controller = nil

local PRE_CLICK_SNIPPET = [=[
    self:SetAttribute("type", nil)
    self:SetAttribute("typerelease", nil)
    self:SetAttribute("spell", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("item", nil)

    if button == "WRCancel" then
        if down then
            activeToken = nil
            activeRingId = nil
            self:ClearBindings()
            self:CallMethod("OnRingClosed", 0, true)
        end
        return false
    end

    local proxy = self:GetFrameRef("proxy")

    if down then
        if not self:GetAttribute("allow_in_combat") and PlayerInCombat() then
            return false
        end

        local ringId = self:GetAttribute("ring_" .. button .. "_id")
        if not ringId then
            return false
        end

        local nx, ny = 0.5, 0.5
        if proxy then
            local mx, my = proxy:GetMousePosition()
            if mx and my then
                nx, ny = mx, my
            end
        end

        local pw = (proxy and proxy:GetWidth()) or 1920
        local ph = (proxy and proxy:GetHeight()) or 1080
        local ox = nx * pw
        local oy = ny * ph

        activeToken = button
        activeRingId = ringId
        originX = ox
        originY = oy

        self:ClearBindings()
        self:SetBindingClick(true, "BUTTON2", self:GetName(), "WRCancel")
        self:SetBindingClick(true, "ESCAPE", self:GetName(), "WRCancel")

        self:CallMethod("OnRingOpened", ringId, ox, oy)
        return false
    end

    if activeToken ~= button then
        return false
    end

    if not self:GetAttribute("allow_in_combat") and PlayerInCombat() then
        self:ClearBindings()
        activeToken = nil
        activeRingId = nil
        self:CallMethod("OnRingClosed", 0, true)
        return false
    end

    self:ClearBindings()
    activeToken = nil
    activeRingId = nil

    local nx, ny = 0.5, 0.5
    if proxy then
        local mx, my = proxy:GetMousePosition()
        if mx and my then
            nx, ny = mx, my
        end
    end

    local pw = (proxy and proxy:GetWidth()) or 1920
    local ph = (proxy and proxy:GetHeight()) or 1080
    local dx = (nx * pw) - (originX or (pw * 0.5))
    local dy = (ny * ph) - (originY or (ph * 0.5))
    local dist = math.sqrt(dx * dx + dy * dy)

    local dz = self:GetAttribute("deadzone") or 30
    local count = self:GetAttribute("ring_" .. button .. "_count") or 0

    if count <= 0 or dist < dz then
        self:CallMethod("OnRingClosed", 0, true)
        return false
    end

    local twoPi = 2 * math.pi
    local angle = math.atan2(dx, dy)
    if angle < 0 then
        angle = angle + twoPi
    end
    local step = twoPi / count
    local idx = math.floor(((angle + step * 0.5) % twoPi) / step) + 1
    if idx < 1 or idx > count then
        idx = 1
    end

    local atype = self:GetAttribute("ring_" .. button .. "_" .. idx .. "_type")
    local akey = self:GetAttribute("ring_" .. button .. "_" .. idx .. "_attr") or atype
    local aval = self:GetAttribute("ring_" .. button .. "_" .. idx .. "_val")
    if not atype or not akey or not aval then
        self:CallMethod("OnRingClosed", 0, true)
        return false
    end

    self:SetAttribute(akey, aval)
    self:SetAttribute("type", atype)
    self:SetAttribute("typerelease", atype)
    self:CallMethod("OnRingClosed", idx, false)
    return nil
]=]

local POST_CLICK_SNIPPET = [=[
    self:SetAttribute("type", nil)
    self:SetAttribute("typerelease", nil)
    self:SetAttribute("spell", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("item", nil)
]=]

function SecureEngine.Initialize()
    if controller then
        return
    end

    proxyFrame = CreateFrame("Frame", "WowRingSecureProxy", UIParent, "SecureFrameTemplate")
    proxyFrame:SetAllPoints(UIParent)
    proxyFrame:EnableMouse(false)

    bindingsOwner = CreateFrame("Frame", "WowRingBindingsOwner", UIParent)

    controller = CreateFrame("Button", "WowRingController", UIParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
    controller:SetSize(1, 1)
    controller:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -100, 100)
    controller:RegisterForClicks("AnyDown", "AnyUp")
    controller:SetAttribute("pressAndHoldAction", true)
    controller:SetFrameRef("proxy", proxyFrame)

    controller.OnRingOpened = function(_, ringId, ox, oy)
        if WR.RingUI then
            WR.RingUI.Open(ringId, ox, oy)
        end
    end

    controller.OnRingClosed = function(_, selectedIdx, cancelled)
        if WR.RingUI then
            WR.RingUI.Close(selectedIdx, cancelled)
        end
    end

    SecureHandlerWrapScript(controller, "OnClick", controller, PRE_CLICK_SNIPPET, POST_CLICK_SNIPPET)
    SecureEngine.RebuildBindings()
end

function SecureEngine.RebuildBindings()
    if not controller then
        return
    end
    if InCombatLockdown() then
        SecureEngine.pendingRebuild = true
        return
    end

    SecureEngine.pendingRebuild = false
    ClearOverrideBindings(bindingsOwner)

    local deadzone = (WowRingDB and WowRingDB.settings and WowRingDB.settings.deadzone) or 30
    controller:SetAttribute("deadzone", deadzone)
    local allowCombat = not (WowRingDB and WowRingDB.settings and WowRingDB.settings.allowInCombat == false)
    controller:SetAttribute("allow_in_combat", allowCombat)

    local prevCount = controller:GetAttribute("num_rings") or 0
    for r = 1, prevCount do
        local oldToken = "WR" .. r
        local oldActionCount = controller:GetAttribute("ring_" .. oldToken .. "_count") or 0
        for i = 1, oldActionCount do
            controller:SetAttribute("ring_" .. oldToken .. "_" .. i .. "_type", nil)
            controller:SetAttribute("ring_" .. oldToken .. "_" .. i .. "_attr", nil)
            controller:SetAttribute("ring_" .. oldToken .. "_" .. i .. "_val", nil)
        end
        controller:SetAttribute("ring_" .. oldToken .. "_id", nil)
        controller:SetAttribute("ring_" .. oldToken .. "_count", nil)
    end

    local rings = WR.DB.GetAllRings()
    controller:SetAttribute("num_rings", #rings)

    for rIdx, ring in ipairs(rings) do
        local token = "WR" .. rIdx
        local count = #ring.actions
        controller:SetAttribute("ring_" .. token .. "_id", ring.id)
        controller:SetAttribute("ring_" .. token .. "_count", count)

        for i = 1, count do
            local resolved = WR.DB.ResolveAction(ring.actions[i])
            if resolved and resolved.actionType and resolved.actionValue then
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_type", resolved.actionType)
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_attr", resolved.attrKey or resolved.actionType)
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_val", resolved.actionValue)
            else
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_type", nil)
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_attr", nil)
                controller:SetAttribute("ring_" .. token .. "_" .. i .. "_val", nil)
            end
        end

        if ring.keybind and ring.keybind ~= "" then
            SetOverrideBindingClick(bindingsOwner, false, ring.keybind, "WowRingController", token)
        end
    end
end
