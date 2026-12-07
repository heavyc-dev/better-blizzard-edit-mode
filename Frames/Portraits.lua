-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - class icon portraits
--
--  "Class Icon Portrait" on a unit frame in Edit Mode (per layout): players
--  show their class's icon in the portrait ring instead of their face, from
--  Blizzard's own class icon sheet. Creatures keep their portrait.
--
--  Blizzard redraws a portrait whenever the unit changes; ours is put back
--  right after each time.
-------------------------------------------------------------------------------
local _, ns = ...

local CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"

-- which Edit Mode frame a unit frame's options are kept under
local function Owner(frame)
    if frame == PlayerFrame or frame == TargetFrame or frame == FocusFrame then return frame:GetName() end
    if PartyFrame and frame:GetParent() == PartyFrame then return "PartyFrame" end
end

local function Apply(frame)
    local portrait, unit = frame and frame.portrait, frame and frame.unit
    if not (portrait and unit) then return end
    local name = Owner(frame)
    local coords
    if name and ns.GetOption(name, "classPortrait") and UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    end
    if coords then
        portrait:SetTexture(CIRCLES)
        portrait:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        portrait.__bbemClass = true
    elseif portrait.__bbemClass then
        portrait.__bbemClass = nil
        portrait:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(portrait, unit)
    end
end

local function Each(fn)
    for _, f in ipairs({ PlayerFrame, TargetFrame, FocusFrame }) do ns.Try("Portraits", fn, f) end
    for i = 1, 4 do
        local m = PartyFrame and PartyFrame["MemberFrame" .. i]
        if m then ns.Try("Portraits party", fn, m) end
    end
end

function ns.RefreshPortraits() Each(Apply) end

ns.OnLogin(function()
    if UnitFramePortrait_Update then
        hooksecurefunc("UnitFramePortrait_Update", function(frame) ns.Try("Portraits update", Apply, frame) end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "GROUP_ROSTER_UPDATE", "EDIT_MODE_LAYOUTS_UPDATED" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshPortraits) end)
    ns.RefreshPortraits()
end)
