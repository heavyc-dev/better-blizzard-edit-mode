-------------------------------------------------------------------------------
--  Better Blizzard UI - your buffs and debuffs (the frames by the minimap)
--
--  Timer Text Size, from Edit Mode and per layout: the time left under each
--  icon, larger. Only the scale of the text changes.
-------------------------------------------------------------------------------
local _, ns = ...

local FRAMES = { "BuffFrame", "DebuffFrame" }

-- the time-left text of an aura button, under whichever name this client uses
local function Timer(button)
    return button.Duration or button.duration
end

local function Apply(name)
    local frame = _G[name]
    local buttons = frame and frame.auraFrames
    if type(buttons) ~= "table" then return end
    local scale = (ns.GetLayoutValue(name, "timerSize") or 100) / 100
    for _, button in ipairs(buttons) do
        local text = Timer(button)
        if text and text.SetTextScale then text:SetTextScale(scale) end
    end
end

function ns.HasAuraTimers(name)
    local frame = _G[name]
    local first = frame and type(frame.auraFrames) == "table" and frame.auraFrames[1]
    local text = first and Timer(first)
    return (text and text.SetTextScale) and true or false
end

local pending
function ns.RefreshAuraTimers()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = nil
        for _, name in ipairs(FRAMES) do pcall(Apply, name) end
    end)
end

ns.OnLogin(function()
    -- new icons appear as auras come and go
    for _, name in ipairs(FRAMES) do
        local frame = _G[name]
        if frame and type(frame.UpdateAuraButtons) == "function" then
            hooksecurefunc(frame, "UpdateAuraButtons", ns.RefreshAuraTimers)
        end
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:RegisterUnitEvent("UNIT_AURA", "player")
    ev:SetScript("OnEvent", ns.RefreshAuraTimers)
end)
