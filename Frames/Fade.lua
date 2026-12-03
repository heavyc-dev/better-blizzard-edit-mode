-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - fading and hiding whole frames
--
--  From Edit Mode, per layout:
--    * Show Only On Mouseover, with Faded Opacity for how visible the frame
--      stays the rest of the time (0% = gone): action bars, the stance and pet
--      bars, the micro menu and the bag bar
--    * Hide: the durability figure and the vehicle seat indicator
--
--  Only the frame's opacity changes (never shown, hidden or moved), so it is
--  safe in combat and nothing of Blizzard's is disturbed. A faded frame is
--  shown in full while Edit Mode is open, and while you are dragging a spell
--  or item.
-------------------------------------------------------------------------------
local _, ns = ...

local FADE = { "StanceBar", "PetActionBar", "MicroMenuContainer", "BagsBar" }
for name in pairs(ns.actionBars) do FADE[#FADE + 1] = name end
local HIDE = { "DurabilityFrame", "VehicleSeatIndicator" }
ns.fadeFrames, ns.hideFrames = FADE, HIDE

local active = {} -- frame -> the opacity it rests at
local touched = {} -- frames whose opacity we have changed
local fader = CreateFrame("Frame")
fader:Hide()

local function Editing()
    local emf = EditModeManagerFrame
    return (emf and emf.IsEditModeActive and emf:IsEditModeActive()) and true or false
end

local function Target(frame, rest)
    if Editing() then return 1 end
    if rest >= 1 then return 1 end
    if frame:IsMouseOver() or GetCursorInfo() then return 1 end
    local flyout = SpellFlyout
    if flyout and flyout:IsShown() and flyout:IsMouseOver() then return 1 end
    return rest
end

fader:SetScript("OnUpdate", function(_, elapsed)
    for frame, rest in pairs(active) do
        local target, alpha = Target(frame, rest), frame:GetAlpha()
        if alpha ~= target then
            local step = elapsed / 0.2 -- 0.2s from one end to the other
            frame:SetAlpha(target > alpha and math.min(target, alpha + step) or math.max(target, alpha - step))
        end
    end
end)

function ns.RefreshFade()
    wipe(active)
    for _, name in ipairs(FADE) do
        local frame = _G[name]
        if frame then
            if ns.GetOption(name, "fadeOut") then
                active[frame] = (ns.GetOption(name, "fadeAlpha") or 0) / 100
                touched[frame] = true
            elseif touched[frame] then
                touched[frame] = nil
                frame:SetAlpha(1)
            end
        end
    end
    for _, name in ipairs(HIDE) do
        local frame = _G[name]
        if frame then
            if ns.GetOption(name, "hide") then
                active[frame] = 0 -- shown in Edit Mode, so it can still be found and unticked
                touched[frame] = true
            elseif touched[frame] then
                touched[frame] = nil
                frame:SetAlpha(1)
            end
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
