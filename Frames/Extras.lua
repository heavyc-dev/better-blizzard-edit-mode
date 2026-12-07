-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - a few single options, each on its own frame in
--  Edit Mode and kept per layout:
--
--    * XP / reputation bars: Class-Colored Fill
--    * Target, focus and party frames: Buff And Debuff Size
--    * Talking head: Hide (the pop-up with a character speaking to you is
--      closed as soon as it opens, voice included)
-------------------------------------------------------------------------------
local _, ns = ...

-------------------------------------------------------------------------------
--  XP bar in your class color: Blizzard's plain white bar, tinted, the way the
--  health bars are done. Blizzard recolors the bar as it updates; ours is put
--  back each time.
-------------------------------------------------------------------------------
local XP = "MainStatusTrackingBarContainer"
local WHITE_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local setting = false

-- the status bars inside a tracking bar container (the bar frames carry a
-- .StatusBar)
local function StatusBars(container)
    local list = {}
    for _, child in ipairs({ container:GetChildren() }) do
        if child.StatusBar then list[#list + 1] = child.StatusBar end
        for _, inner in ipairs({ child:GetChildren() }) do
            if inner.StatusBar then list[#list + 1] = inner.StatusBar end
        end
    end
    return list
end

local function Tint(sb)
    if setting or not ns.GetOption(XP, "classFill") then return end
    local _, class = UnitClass("player")
    local c = class and (C_ClassColor and C_ClassColor.GetClassColor(class) or RAID_CLASS_COLORS[class])
    if not c then return end
    setting = true
    sb:SetStatusBarTexture(WHITE_BAR)
    sb:SetStatusBarColor(c.r, c.g, c.b)
    setting = false
    sb.__bbemTinted = true
end

function ns.RefreshStatusBars()
    local container = _G[XP]
    if not container then return end
    for _, sb in ipairs(StatusBars(container)) do
        if not sb.__bbemHooked then
            sb.__bbemHooked = true
            hooksecurefunc(sb, "SetStatusBarColor", Tint)
            if sb.SetStatusBarTexture then hooksecurefunc(sb, "SetStatusBarTexture", Tint) end
        end
        Tint(sb)
    end
end

-------------------------------------------------------------------------------
--  Buff and debuff size on the target, focus and party frames: the whole row
--  of icons is scaled, so spacing and wrapping stay as Blizzard lays them out.
-------------------------------------------------------------------------------
local function AuraContainers(name)
    local list, frame = {}, _G[name]
    if not frame then return list end
    if name == "PartyFrame" then
        for i = 1, 4 do
            local m = frame["MemberFrame" .. i]
            if m and m.AuraFrameContainer then list[#list + 1] = m.AuraFrameContainer end
        end
    elseif type(frame.GetAuraContainer) == "function" then
        local ok, container = pcall(frame.GetAuraContainer, frame)
        if ok and container then list[1] = container end
    end
    return list
end

function ns.HasAuraSize(name) return #AuraContainers(name) > 0 end

function ns.RefreshAuraSize()
    for _, name in ipairs({ "TargetFrame", "FocusFrame", "PartyFrame" }) do
        local scale = (ns.GetOption(name, "auraSize") or 100) / 100
        for _, container in ipairs(AuraContainers(name)) do
            if scale ~= 1 or container.__bbemScaled then
                if InCombatLockdown() and container.IsProtected and container:IsProtected() then
                    ns.RunOutOfCombat("auraSize", ns.RefreshAuraSize)
                else
                    container.__bbemScaled = scale ~= 1 or nil
                    container:SetScale(scale)
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
--  Talking head
-------------------------------------------------------------------------------
local function HookTalkingHead()
    local frame = TalkingHeadFrame
    if not frame or frame.__bbemHooked or type(frame.PlayCurrent) ~= "function" then return end
    frame.__bbemHooked = true
    hooksecurefunc(frame, "PlayCurrent", function(self)
        if ns.GetOption("TalkingHeadFrame", "hide") and type(self.CloseImmediately) == "function" then
            self:CloseImmediately()
        end
    end)
end
function ns.RefreshTalkingHead() HookTalkingHead() end

ns.OnLogin(function()
    HookTalkingHead()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "GROUP_ROSTER_UPDATE",
        "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "ADDON_LOADED" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" then return HookTalkingHead() end -- it loads on first use
        C_Timer.After(0, function()
            ns.Try("RefreshStatusBars", ns.RefreshStatusBars)
            ns.Try("RefreshAuraSize", ns.RefreshAuraSize)
        end)
    end)
    ns.Try("RefreshStatusBars", ns.RefreshStatusBars)
    ns.Try("RefreshAuraSize", ns.RefreshAuraSize)
end)
