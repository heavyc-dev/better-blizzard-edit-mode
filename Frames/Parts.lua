-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - hiding parts of the unit frames and the minimap
--
--  From Edit Mode, per frame and per layout:
--    * hide the name, level, PvP icon, leader icon, group number, the resting
--      "zzz" and the damage numbers on your portrait
--    * on the party frames: hide names, hide pets
--    * on the minimap: hide the zone name, tracking button, zoom buttons,
--      calendar and clock
--    * Name Size on the unit and party frames
--
--  Parts are made invisible (alpha), never removed, so nothing of Blizzard's
--  is disturbed and they come straight back when the option is switched off.
-------------------------------------------------------------------------------
local _, ns = ...

local function P(...) return { "PlayerFrameContent", "PlayerFrameContentContextual", ... } end
local function PM(...) return { "PlayerFrameContent", "PlayerFrameContentMain", ... } end
local function T(...) return { "TargetFrameContent", "TargetFrameContentContextual", ... } end
local function TM(...) return { "TargetFrameContent", "TargetFrameContentMain", ... } end

local TARGET_PARTS = {
    hideName   = { TM("Name") },
    hideLevel  = { TM("LevelText"), TM("LevelBackgroundCircle") },
    hidePvP    = { T("PvpIcon"), T("PrestigePortrait"), T("PrestigeBadge") },
    hideLeader = { T("LeaderIcon"), T("GuideIcon") },
    hideGlow   = { { "TargetFrameContainer", "Flash" } }, -- the combat flash around the frame
}

-- frame -> option key -> the parts it hides: a global name, a key path from
-- the frame, or { global = "Name", ...path } from another frame. Several names
-- for one part: whichever this client has.
local PARTS = {
    PlayerFrame = {
        hideName   = { "PlayerName" },
        hideLevel  = { "PlayerLevelText", PM("LevelBackgroundCircle") },
        hideRest   = { P("PlayerRestLoop") },
        hideHits   = { PM("HitIndicator") },
        hidePvP    = { P("PVPIcon"), PM("PvpBackgroundIcon"), P("PrestigePortrait"), P("PrestigeBadge"), P("PvpTimerText") },
        hideLeader = { P("LeaderIcon"), P("GuideIcon") },
        hideGroup  = { P("GroupIndicator") },
        -- the rested glow and the combat flash around the frame
        hideGlow   = { PM("StatusTexture"), { "PlayerFrameContainer", "FrameFlash" } },
    },
    TargetFrame = TARGET_PARTS,
    FocusFrame = TARGET_PARTS, -- the focus frame is built like the target frame
    -- for each of the four party member frames
    PartyFrame = {
        hideName = { { "Name" } },
        hidePets = { { "PetFrame" } },
    },
    PetFrame = { hideName = { "PetName" } },
    -- the buttons beside the chat window
    ChatFrame1 = {
        hideButtons = { "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
                        "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "FriendsMicroButton",
                        "ChatFrame1ButtonFrame" },
    },
    MinimapCluster = {
        hideZoneText = { { "BorderTop" }, { "ZoneTextButton" }, "MinimapZoneTextButton" },
        hideTracking = { { "Tracking" }, { "TrackingFrame" }, "MiniMapTracking" },
        hideZoom     = { { global = "Minimap", "ZoomIn" }, { global = "Minimap", "ZoomOut" },
                         "MinimapZoomIn", "MinimapZoomOut" },
        hideCalendar = { "GameTimeFrame" },
        hideClock    = { "TimeManagerClockButton" },
    },
}

-- the name text of each frame, for Name Size
local NAMES = {
    PlayerFrame = { "PlayerName" },
    TargetFrame = { TM("Name") },
    FocusFrame = { TM("Name") },
    PartyFrame = { { "Name" } },
}

-- the frames a name stands for: itself, or the four party member frames
local function Frames(name)
    local frame = _G[name]
    if not frame then return {} end
    if name ~= "PartyFrame" then return { frame } end
    local list = {}
    for i = 1, 4 do list[#list + 1] = frame["MemberFrame" .. i] end
    return list
end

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
    local refs = PARTS[name] and PARTS[name][key]
    local frame = Frames(name)[1]
    for _, ref in ipairs(frame and refs or {}) do
        if Part(frame, ref) then return true end
    end
    return false
end

function ns.HasNameSize(name)
    local frame, refs = Frames(name)[1], NAMES[name]
    local text = frame and refs and Part(frame, refs[1])
    return (text and text.SetTextScale) and true or false
end

function ns.RefreshParts()
    for name, keys in pairs(PARTS) do
        for _, frame in ipairs(Frames(name)) do
            for key, refs in pairs(keys) do
                local hide = ns.GetOption(name, key)
                for _, ref in ipairs(refs) do
                    local part = Part(frame, ref)
                    -- only touch a part we have hidden or are hiding
                    if part and (hide or part.__bbemHidden) then
                        part.__bbemHidden = hide or nil
                        -- Blizzard fades some of these itself (the glows pulse):
                        -- keep a hidden one hidden
                        if hide and not part.__bbemGuard then
                            part.__bbemGuard = true
                            hooksecurefunc(part, "SetAlpha", function(self, alpha)
                                if self.__bbemHidden and alpha ~= 0 then self:SetAlpha(0) end
                            end)
                        end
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
    for name, refs in pairs(NAMES) do
        local scale = (ns.GetOption(name, "nameSize") or 100) / 100
        for _, frame in ipairs(Frames(name)) do
            for _, ref in ipairs(refs) do
                local text = Part(frame, ref)
                if text and text.SetTextScale and (scale ~= 1 or text.__bbemScaled) then
                    text.__bbemScaled = scale ~= 1 or nil
                    text:SetTextScale(scale)
                end
            end
        end
    end
end

ns.OnLogin(function()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING", "GROUP_ROSTER_UPDATE", "EDIT_MODE_LAYOUTS_UPDATED" }) do
        ev:RegisterEvent(e)
    end
    -- a frame later: after Blizzard has redrawn the frame for the event
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshParts) end)
    ns.RefreshParts()
end)
