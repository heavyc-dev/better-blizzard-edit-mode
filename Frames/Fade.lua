-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - fading and hiding whole frames
--
--  From Edit Mode, per layout:
--    * Show Only On Mouseover, with Faded Opacity for how visible the frame
--      stays the rest of the time (0% = gone): the pet frame, action bars,
--      the stance and pet bars, the micro menu, the bag bar, the XP / reputation bars and the
--      quest tracker
--    * Opacity In Combat, on the quest tracker
--    * Hide: the durability figure, the vehicle seat indicator and the XP /
--      reputation bars
--
--  Only the frame's opacity changes (never shown, hidden or moved), so it is
--  safe in combat and nothing of Blizzard's is disturbed. A faded frame is
--  shown in full while Edit Mode is open, and while you are dragging a spell
--  or item.
-------------------------------------------------------------------------------
local _, ns = ...

local BARS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
local FADE = { "PetFrame", "StanceBar", "PetActionBar", "MicroMenuContainer", "BagsBar", "ObjectiveTrackerFrame",
               BARS[1], BARS[2] }
for name in pairs(ns.actionBars) do FADE[#FADE + 1] = name end
local HIDE = { "DurabilityFrame", "VehicleSeatIndicator", BARS[1], BARS[2] }
local COMBAT = { "ObjectiveTrackerFrame" }
ns.fadeFrames, ns.hideFrames, ns.combatFadeFrames = FADE, HIDE, COMBAT

-- frame -> { rest = opacity when not hovered (nil: full), combat = opacity in combat (nil: as out of it) }
local active = {}
local touched = {} -- frames whose opacity we have changed
local fader = CreateFrame("Frame")
fader:Hide()

local function Editing()
    local emf = EditModeManagerFrame
    return (emf and emf.IsEditModeActive and emf:IsEditModeActive()) and true or false
end

local function Target(frame, rule)
    if Editing() then return 1 end
    local hovered = frame:IsMouseOver()
    if not hovered then
        local flyout = SpellFlyout
        hovered = (GetCursorInfo() ~= nil) or (flyout and flyout:IsShown() and flyout:IsMouseOver()) or false
    end
    if hovered and not rule.hidden then return 1 end
    local alpha = rule.rest or 1
    if rule.combat and InCombatLockdown() then alpha = math.min(alpha, rule.combat) end
    return alpha
end

fader:SetScript("OnUpdate", function(_, elapsed)
    for frame, rule in pairs(active) do
        local target, alpha = Target(frame, rule), frame:GetAlpha()
        if alpha ~= target then
            local step = elapsed / 0.2 -- 0.2s from one end to the other
            frame:SetAlpha(target > alpha and math.min(target, alpha + step) or math.max(target, alpha - step))
        end
    end
end)

local function Rule(frame)
    local rule = active[frame]
    if not rule then
        rule = {}
        active[frame] = rule
    end
    return rule
end

function ns.RefreshFade()
    wipe(active)
    for _, name in ipairs(FADE) do
        local frame = _G[name]
        if frame and ns.GetOption(name, "fadeOut") then
            Rule(frame).rest = (ns.GetOption(name, "fadeAlpha") or 0) / 100
        end
    end
    for _, name in ipairs(COMBAT) do
        local frame = _G[name]
        local alpha = frame and (ns.GetOption(name, "combatAlpha") or 100) / 100
        if alpha and alpha < 1 then Rule(frame).combat = alpha end
    end
    for _, name in ipairs(HIDE) do
        local frame = _G[name]
        if frame and ns.GetOption(name, "hide") then
            local rule = Rule(frame)
            rule.rest, rule.hidden = 0, true -- still shown in Edit Mode, so it can be found and unticked
        end
    end
    for frame in pairs(active) do touched[frame] = true end
    for frame in pairs(touched) do
        if not active[frame] then
            touched[frame] = nil
            frame:SetAlpha(1)
        end
    end
    fader:SetShown(next(active) ~= nil)
end

ns.OnLogin(function()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshFade) end)
    ns.RefreshFade()
end)
