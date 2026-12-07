-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - the classic party frames side by side
--
--  Blizzard stacks the classic (portrait) party frames in a column; only its
--  raid-style frames can go horizontal. With "Horizontal" ticked for the party
--  frame in Edit Mode, the shown members are placed in a row instead, exactly
--  where Edit Mode has the party frame, and the party frame takes the row's
--  size so Edit Mode's box around it (and its preview when you are alone)
--  shows the row. Placed by a middle point, the row stays centered there.
--
--  Members are secure frames, so they are placed out of combat. In combat a
--  small secure handler keeps the row: when a teammate dies, is raised, joins
--  or leaves, Blizzard stacks the party again, and the handler puts the shown
--  frames back side by side.
--
--  Kept per Edit Mode layout (see EditModePanel.lua).
-------------------------------------------------------------------------------
local _, ns = ...

local GAP = 28 -- room for the offline / phased icon beside each frame

local ROW_SNIPPET = [[
    if not PlayerInCombat() then return end
    local n, w, gap = self:GetAttribute("n") or 0, self:GetAttribute("w"), self:GetAttribute("gap")
    local anchor = self:GetFrameRef("anchor")
    if not (w and gap and anchor and self:GetAttribute("on")) then return end
    local shown, count = newtable(), 0
    for i = 1, n do
        local f = self:GetFrameRef("m" .. i)
        if f and f:IsShown() then
            count = count + 1
            shown[count] = f
        end
    end
    if count == 0 then return end
    -- hung on the same point of the row as out of combat: 0 left, 0.5 middle, 1 right
    local start = -(self:GetAttribute("fx") or 0) * (count * w + (count - 1) * gap)
    local relPoint, x, y = self:GetAttribute("relPoint"), self:GetAttribute("x") or 0, self:GetAttribute("y") or 0
    for i = 1, count do
        local f = shown[i]
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", anchor, relPoint, x + start + (i - 1) * (w + gap), y)
    end
]]

local keeper
local function Arm(on, members, w, gap, fx, anchor, relPoint, x, y)
    if not RegisterStateDriver then return end
    if not keeper then
        if not on then return end
        keeper = CreateFrame("Frame", "BetterBlizzardEditModePartyRow", UIParent, "SecureHandlerStateTemplate")
        for i = 1, 4 do
            keeper:SetAttribute("_onstate-row" .. i, ROW_SNIPPET)
            RegisterStateDriver(keeper, "row" .. i, ("[@party%d,noexists] 0; [@party%d,dead] 1; 2"):format(i, i))
        end
    end
    keeper:SetAttribute("on", on)
    if not on then return end
    for i, f in ipairs(members) do keeper:SetFrameRef("m" .. i, f) end
    keeper:SetFrameRef("anchor", anchor)
    keeper:SetAttribute("n", #members)
    keeper:SetAttribute("w", w)
    keeper:SetAttribute("gap", gap)
    keeper:SetAttribute("fx", fx)
    keeper:SetAttribute("relPoint", relPoint)
    keeper:SetAttribute("x", x)
    keeper:SetAttribute("y", y)
end

-------------------------------------------------------------------------------
--  "Show In Raids": Blizzard hides the classic party frames once the group is
--  a raid. With this ticked, your own subgroup's frames stay up. The game's
--  unit watch does the showing (it may, in combat too, a moment after Blizzard
--  hides them on a roster change); Blizzard's own code is left as it is.
--  Blizzard stops filling the frames in while it thinks they are hidden, so
--  name, portrait and bar values are set here on roster changes; the bars
--  keep themselves current after that. Not used with raid-style party frames.
-------------------------------------------------------------------------------
local watched = {}

local function Unit(f)
    return f.unitToken or ("party" .. (f.layoutIndex or f:GetID() or 1))
end

local function ForceInRaid()
    if not (ns.GetLayoutValue("PartyFrame", "showInRaid") and IsInRaid()) then return false end
    local emf = EditModeManagerFrame
    return not (emf and emf.UseRaidStylePartyFrames and emf:UseRaidStylePartyFrames())
end

-- out of combat only (called from Layout)
local function Watch(members)
    local on = ForceInRaid()
    for _, f in ipairs(members) do
        if on and not watched[f] then
            watched[f] = true
            RegisterUnitWatch(f)
        elseif not on and watched[f] then
            watched[f] = nil
            UnregisterUnitWatch(f)
            if IsInRaid() or not UnitExists(Unit(f)) then f:Hide() end -- back to how Blizzard has it
        end
    end
    return on
end

local function Fill(f)
    local unit = Unit(f)
    if not UnitExists(unit) then return end
    if f.Portrait then SetPortraitTexture(f.Portrait, unit) end
    if f.Name then f.Name:SetText(GetUnitName(unit, false)) end
    local health = f.HealthBarContainer and f.HealthBarContainer.HealthBar
    if health then
        health:SetMinMaxValues(0, UnitHealthMax(unit))
        health:SetValue(UnitHealth(unit))
    end
    if f.ManaBar then
        local kind = UnitPowerType(unit)
        f.ManaBar:SetMinMaxValues(0, UnitPowerMax(unit, kind))
        f.ManaBar:SetValue(UnitPower(unit, kind))
    end
end

local COLUMN_GAP = 10
local partySize -- the party frame's own size, from before we first changed it
local stacked = {} -- member -> the anchors Blizzard last gave it
local placing = false

local function Layout()
    local pf = PartyFrame
    if not pf then return end
    if InCombatLockdown() then
        ns.RunOutOfCombat("partyRow", Layout)
        return
    end
    local members = ns.ClassicPartyMembers()
    local on = ns.GetLayoutValue("PartyFrame", "horizontal") and true or false
    local forced = Watch(members)
    if not on and not forced then
        -- back into Blizzard's column, exactly where it had each one
        for _, f in ipairs(members) do
            local points = stacked[f]
            if points then
                stacked[f] = nil
                f:ClearAllPoints()
                for _, p in ipairs(points) do f:SetPoint(unpack(p)) end
            end
        end
        if partySize then
            pf:SetSize(partySize[1], partySize[2])
            partySize = nil
        end
        ns.Try("PartyRow arm", Arm, false)
        return
    end
    local shown = {}
    for _, f in ipairs(members) do
        -- kept up in a raid: the game shows it a moment after this runs
        if f:IsShown() or (forced and UnitExists(Unit(f))) then shown[#shown + 1] = f end
        if forced then ns.Try("PartyRow fill", Fill, f) end
    end
    if #shown == 0 then return end

    -- longer bars (Bar Length) reach past the frame's own width: leave room
    local w = shown[1]:GetWidth()
    local gap = GAP + w * 0.6 * ((ns.GetLayoutValue("PartyFrame", "barLength") or 100) - 100) / 100
    -- The block of frames (a row, or our own column in a raid) sits exactly
    -- where Edit Mode has the party frame: Edit Mode pins the party frame by one
    -- of its nine points (a corner, an edge's middle or its center), and the
    -- block is hung on that same point. So a party frame placed by its center
    -- or a middle point keeps the block centered there as members come and go.
    -- Worked out from the pin itself, not from the party frame's edges, which
    -- Blizzard keeps resizing to its own column.
    local h = shown[1]:GetHeight()
    local n = #shown
    local blockW = on and (n * w + (n - 1) * gap) or w
    local blockH = on and h or (n * h + (n - 1) * COLUMN_GAP)
    local point, relTo, relPoint, x, y = pf:GetPoint(1)
    local k = pf:GetEffectiveScale() / shown[1]:GetEffectiveScale()
    local fx = point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5
    local fy = point:find("TOP") and 0 or point:find("BOTTOM") and 1 or 0.5
    local anchor, ax, ay = relTo or UIParent, (x or 0) * k, (y or 0) * k
    placing = true
    for i, f in ipairs(shown) do
        if not stacked[f] then
            local points = {}
            for p = 1, f:GetNumPoints() do points[p] = { f:GetPoint(p) } end
            stacked[f] = points
        end
        f:ClearAllPoints()
        if on then
            f:SetPoint("TOPLEFT", anchor, relPoint, ax - fx * blockW + (i - 1) * (w + gap), ay + fy * blockH)
        else
            f:SetPoint("TOPLEFT", anchor, relPoint, ax - fx * blockW, ay + fy * blockH - (i - 1) * (h + COLUMN_GAP))
        end
    end
    -- the party frame itself takes the block's size, so Edit Mode's box around
    -- it shows what is really there (Blizzard sets it back at its next layout,
    -- and this runs again right after)
    partySize = partySize or { pf:GetSize() }
    pf:SetSize(blockW / k, blockH / k)
    placing = false
    if not on then
        ns.Try("PartyRow arm", Arm, false)
        return
    end
    -- the same row, for the secure handler to restore during a fight: the shown
    -- ones in order, then the rest (someone who joins mid-fight)
    local list, seen = {}, {}
    for _, f in ipairs(shown) do list[#list + 1], seen[f] = f, true end
    for _, f in ipairs(members) do
        if not seen[f] then list[#list + 1] = f end
    end
    ns.Try("PartyRow arm", Arm, true, list, w, gap, fx, anchor, relPoint, ax, ay + fy * blockH)
end

local function Queue()
    if placing then return end
    C_Timer.After(0, Layout)
end
ns.RefreshPartyRow = Queue

local hooked = {}
local function Hook()
    local pf = PartyFrame
    if not pf then return end
    if not hooked[pf] then
        hooked[pf] = true
        -- Blizzard stacks them again on each of these
        for _, fn in ipairs({ "Layout", "UpdatePartyFrames" }) do
            if type(pf[fn]) == "function" then hooksecurefunc(pf, fn, Queue) end
        end
    end
    for _, f in ipairs(ns.ClassicPartyMembers()) do
        if not hooked[f] then
            hooked[f] = true
            f:HookScript("OnShow", Queue)
            f:HookScript("OnHide", Queue)
        end
    end
end

ns.OnLogin(function()
    Hook()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "EDIT_MODE_LAYOUTS_UPDATED",
        "PLAYER_REGEN_ENABLED" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function()
        Hook()
        Queue()
    end)
    Queue()
end)
