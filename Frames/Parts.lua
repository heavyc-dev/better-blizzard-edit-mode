-------------------------------------------------------------------------------
--  Better Blizzard UI - hiding parts of the unit frames
--
--  Name, level, the resting "zzz" and the damage numbers on your portrait can
--  each be hidden per frame, from Edit Mode. Parts are made invisible (alpha),
--  never removed, so nothing of Blizzard's is disturbed and they come straight
--  back when the option is switched off.
--
--  Values are kept per Edit Mode layout (see EditModePanel.lua).
-------------------------------------------------------------------------------
local _, ns = ...

local TARGET_PARTS = {
    hideName  = { { "TargetFrameContent", "TargetFrameContentMain", "Name" } },
    hideLevel = { { "TargetFrameContent", "TargetFrameContentMain", "LevelText" },
                  { "TargetFrameContent", "TargetFrameContentMain", "LevelBackgroundCircle" } },
}

-- frame -> option key -> the parts it hides: a global name, or a key path
-- from the frame
local PARTS = {
    PlayerFrame = {
        hideName  = { "PlayerName" },
        hideLevel = { "PlayerLevelText", { "PlayerFrameContent", "PlayerFrameContentMain", "LevelBackgroundCircle" } },
        hideRest  = { { "PlayerFrameContent", "PlayerFrameContentContextual", "PlayerRestLoop" } },
        hideHits  = { { "PlayerFrameContent", "PlayerFrameContentMain", "HitIndicator" } },
    },
    TargetFrame = TARGET_PARTS,
    FocusFrame = TARGET_PARTS, -- the focus frame is built like the target frame
    -- the minimap; several names per part: whichever this client has
    MinimapCluster = {
        hideZoneText = { { "BorderTop" }, { "ZoneTextButton" }, "MinimapZoneTextButton" },
        hideTracking = { { "Tracking" }, { "TrackingFrame" }, "MiniMapTracking" },
        hideZoom     = { { global = "Minimap", "ZoomIn" }, { global = "Minimap", "ZoomOut" },
                         "MinimapZoomIn", "MinimapZoomOut" },
        hideCalendar = { "GameTimeFrame" },
        hideClock    = { "TimeManagerClockButton" },
    },
}

local function Part(frame, ref)
    if type(ref) == "string" then return _G[ref] end
    local f = ref.global and _G[ref.global] or frame
    for _, key in ipairs(ref) do
        f = f and f[key]
    end
    return f
end

-- true when this client's frame has that part
function ns.HasPart(name, key)
    local frame, refs = _G[name], PARTS[name] and PARTS[name][key]
    for _, ref in ipairs(frame and refs or {}) do
        if Part(frame, ref) then return true end
    end
    return false
end

function ns.RefreshParts()
    for name, keys in pairs(PARTS) do
        local frame = _G[name]
        for key, refs in pairs(keys) do
            local hide = frame and ns.GetLayoutValue(name, key)
            for _, ref in ipairs(refs) do
                local part = frame and Part(frame, ref)
                -- only touch a part we have hidden or are hiding
                if part and (hide or part.__bbuiHidden) then
                    part.__bbuiHidden = hide or nil
                    part:SetAlpha(hide and 0 or 1)
                    -- an invisible button shouldn't still catch clicks
                    if part.EnableMouse and not (part.IsProtected and part:IsProtected()) then
                        part:EnableMouse(not hide)
                    end
                end
            end
        end
    end
end

ns.OnLogin(function()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING", "EDIT_MODE_LAYOUTS_UPDATED" }) do
        ev:RegisterEvent(e)
    end
    -- a frame later: after Blizzard has redrawn the frame for the event
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshParts) end)
    ns.RefreshParts()
end)
