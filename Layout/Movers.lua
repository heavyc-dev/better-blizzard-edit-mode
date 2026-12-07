-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - moving what Edit Mode can't
--
--  A few of Blizzard's frames have no place in Edit Mode. While Edit Mode is
--  open each of them gets a blue box like Edit Mode's own: drag it to move
--  the frame, right-click it to put the frame back where Blizzard has it.
--
--  A moved frame is pinned to the screen (it no longer follows the frame
--  Blizzard hangs it on), and pinned again whenever Blizzard re-places it.
--  Positions are kept per Edit Mode layout (see EditModePanel.lua).
-------------------------------------------------------------------------------
local _, ns = ...

-- name, label, and for frames that are empty or tiny until they have
-- something to show: the box size, and the edge they grow from
local MOVERS = {
    { "UIErrorsFrame", "Error Messages" },
    { "TargetFrameToT", "Target of Target" },
    { "FocusFrameToT", "Focus Target" },
    { "GroupLootContainer", "Loot Rolls", w = 256, h = 80, edge = "BOTTOM" },
    { "AlertFrame", "Alerts", w = 250, h = 60, edge = "BOTTOM" },
    { "UIWidgetTopCenterContainerFrame", "Zone Objectives", w = 220, h = 50, edge = "TOP" },
    { "TotemFrame", "Totems", w = 120, h = 36 },
    { "TicketStatusFrame", "Ticket Status" },
}

-- their names, for the panel (a moved frame's place is one of a layout's values)
ns.moverFrames = {}
for i, def in ipairs(MOVERS) do ns.moverFrames[i] = def[1] end

local original = {} -- frame -> the anchors Blizzard gave it
local placing = false

local function Scale(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end

local function Place(def)
    local name = def[1]
    local f = _G[name]
    if not f then return end
    local pos = ns.GetLayoutValue(name, "pos")
    if not pos and not original[f] then return end -- never moved: Blizzard's
    if InCombatLockdown() and f:IsProtected() then
        ns.RunOutOfCombat("movers", ns.RefreshMovers)
        return
    end
    if not original[f] then
        local points = {}
        for i = 1, f:GetNumPoints() do points[i] = { f:GetPoint(i) } end
        original[f] = points
        -- Blizzard re-places some of these as it goes: pin it again right after
        hooksecurefunc(f, "SetPoint", function()
            if placing or not ns.GetLayoutValue(name, "pos") then return end
            C_Timer.After(0, function() Place(def) end)
        end)
    end
    placing = true
    f:ClearAllPoints()
    if pos then
        local edge, s = def.edge or "CENTER", Scale(f)
        f:SetPoint(edge, UIParent, edge, pos.x / s, pos.y / s)
    else
        for _, p in ipairs(original[f]) do f:SetPoint(unpack(p)) end
    end
    placing = false
end

function ns.RefreshMovers()
    for _, def in ipairs(MOVERS) do ns.Try("Place " .. def[1], Place, def) end
end

-------------------------------------------------------------------------------
--  The boxes, shown while Edit Mode is open
-------------------------------------------------------------------------------
local boxes = {}

local function Fit(box)
    local def, f = box.def, _G[box.def[1]]
    local edge, s = def.edge or "CENTER", Scale(f)
    local w, h = f:GetWidth() * s, f:GetHeight() * s
    box:SetSize(math.max(def.w or 0, w, 110), math.max(def.h or 0, h, 26))
    box:ClearAllPoints()
    if f:GetLeft() then
        box:SetPoint(edge, f, edge)
    else
        box:SetPoint("CENTER")
    end
end

local function Box(def)
    local box = CreateFrame("Button", nil, UIParent)
    box.def = def
    box:SetFrameStrata("HIGH")
    box:SetMovable(true)
    box:SetClampedToScreen(true)
    box:RegisterForDrag("LeftButton")
    box:RegisterForClicks("RightButtonUp")
    local fill = box:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.0, 0.56, 1.0, 0.30) -- Edit Mode's blue
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2 }, { "TOPRIGHT", "BOTTOMRIGHT", 2 } }) do
        local line = box:CreateTexture(nil, "BORDER")
        line:SetColorTexture(0.35, 0.78, 1.0, 0.9)
        line:SetPoint(side[1])
        line:SetPoint(side[2])
        if side[3] then line:SetWidth(side[3]) else line:SetHeight(side[4]) end
    end
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    label:SetText(def[2])
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local edge = def.edge or "CENTER"
        local x = self:GetCenter() - UIParent:GetCenter()
        local y
        if edge == "BOTTOM" then y = self:GetBottom() - UIParent:GetBottom()
        elseif edge == "TOP" then y = self:GetTop() - UIParent:GetTop()
        else y = select(2, self:GetCenter()) - select(2, UIParent:GetCenter()) end
        ns.SetLayoutValue(def[1], "pos", { x = x, y = y })
        Place(def)
        Fit(self)
    end)
    box:SetScript("OnClick", function(self)
        ns.SetLayoutValue(def[1], "pos", nil)
        Place(def)
        Fit(self)
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(def[2], 1, 1, 1)
        GameTooltip:AddLine("Drag to move. Right-click to put it back where Blizzard has it.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", GameTooltip_Hide)
    return box
end

local function ShowBoxes(show)
    for i, def in ipairs(MOVERS) do
        if _G[def[1]] then
            if show then
                boxes[i] = boxes[i] or Box(def)
                Fit(boxes[i])
                boxes[i]:Show()
            elseif boxes[i] then
                boxes[i]:Hide()
            end
        end
    end
end

ns.OnLogin(function()
    local emf = EditModeManagerFrame
    if emf then
        emf:HookScript("OnShow", function() ShowBoxes(true) end)
        emf:HookScript("OnHide", function() ShowBoxes(false) end)
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", function() C_Timer.After(0.5, ns.RefreshMovers) end)
end)
