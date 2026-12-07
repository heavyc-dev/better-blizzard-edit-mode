-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - your buffs and debuffs (the frames by the minimap)
--
--  From Edit Mode and per layout: Timer Text Size (the time left under each
--  icon), Stack Count Size, and Hide Timers. Only the texts' scale and
--  opacity change.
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
    local scale = (ns.GetOption(name, "timerSize") or 100) / 100
    local countScale = (ns.GetOption(name, "countSize") or 100) / 100
    local hide = ns.GetOption(name, "hideTimers")
    for _, button in ipairs(buttons) do
        local text = Timer(button)
        if text then
            if text.SetTextScale then text:SetTextScale(scale) end
            if hide or text.__bbemHidden then
                text.__bbemHidden = hide or nil
                text:SetAlpha(hide and 0 or 1)
            end
        end
        local count = button.Count or button.count
        if count and count.SetTextScale then count:SetTextScale(countScale) end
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
        for _, name in ipairs(FRAMES) do ns.Try("Auras " .. name, Apply, name) end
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
