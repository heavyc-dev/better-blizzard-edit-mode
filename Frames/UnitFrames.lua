-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - the stock unit frames, a little better
--    * class-colored health (player / target / focus)
--    * compact "961 | 100%" health + power text
--    * that text held on screen in combat (or always, as an option)
--    * a level badge on each party member's portrait
--
--  WoW Forever runs the 12.x engine: unit health/power can be "secret" values
--  in combat. Never do math on them; hand them to AbbreviateNumbers /
--  UnitHealthPercent / SetFormattedText, which accept secrets.
-------------------------------------------------------------------------------
local _, ns = ...

-------------------------------------------------------------------------------
--  Health bar class colors
-------------------------------------------------------------------------------
local WHITE_BAR = "Interface\\TargetingFrame\\UI-StatusBar"

local function ClassColorFor(unit)
    if not unit or not UnitIsPlayer(unit) then return nil end
    local _, class = UnitClass(unit)
    return class and (C_ClassColor and C_ClassColor.GetClassColor(class) or RAID_CLASS_COLORS[class])
end

-- which Edit Mode frame a bar belongs to (its options are kept under that name)
local function FrameName(bar)
    local key = bar.__bbemFrame
    if key == nil then
        key = false
        local f = bar:GetParent()
        while f do
            if f == PlayerFrame or f == TargetFrame or f == FocusFrame or f == PartyFrame then
                key = f:GetName()
                break
            end
            f = f:GetParent()
        end
        bar.__bbemFrame = key
    end
    return key
end

-- Blizzard's own look back on a bar we colored
local function RestoreHealthBar(bar)
    if not bar.__bbemColored then return end
    bar.__bbemColored = nil
    if bar.__bbemAtlas then bar:SetStatusBarTexture(bar.__bbemAtlas) end
    bar:SetStatusBarColor(1, 1, 1)
end

local function ColorHealthBar(bar, unit)
    if not bar then return end
    local name = FrameName(bar)
    if not (name and ns.GetOption(name, "classColor")) then return RestoreHealthBar(bar) end
    unit = unit or bar.unit
    local tex = bar:GetStatusBarTexture()
    if bar.__bbemAtlas == nil then
        -- remember Blizzard's art so NPC targets can get it back
        bar.__bbemAtlas = tex and tex.GetAtlas and tex:GetAtlas() or false
    end
    local c = ClassColorFor(unit)
    if c then
        -- Blizzard's health art is a green atlas; tinting it gives mud
        bar:SetStatusBarTexture(WHITE_BAR)
        bar:SetStatusBarColor(c.r, c.g, c.b)
        bar.__bbemColored = true
    else
        RestoreHealthBar(bar)
    end
end

local function UnitFrames()
    return { PlayerFrame, TargetFrame, FocusFrame }
end

local function RecolorAll()
    for _, f in ipairs(UnitFrames()) do
        if f and f.healthbar then ColorHealthBar(f.healthbar, f.unit) end
    end
end

-------------------------------------------------------------------------------
--  Compact text: "961 | 100%"
-------------------------------------------------------------------------------
local Abbrev = AbbreviateNumbers or function(v) return v end
local SCALE100 = CurveConstants and CurveConstants.ScaleTo100

-- current value and percent; either may be secret, so they only go to
-- functions that accept secrets
local function Values(unit, isHealth)
    if isHealth then
        local cur = UnitHealth(unit)
        if UnitHealthPercent and SCALE100 then return cur, UnitHealthPercent(unit, true, SCALE100) end
        local max = UnitHealthMax(unit)
        return cur, max > 0 and cur / max * 100 or 0
    end
    local pType = UnitPowerType(unit)
    local cur = UnitPower(unit, pType)
    if UnitPowerPercent and SCALE100 then return cur, UnitPowerPercent(unit, pType, true, SCALE100) end
    local max = UnitPowerMax(unit, pType)
    return cur, max > 0 and cur / max * 100 or 0
end

local function Write(fs, unit, isHealth, mode)
    if mode == "none" then return fs:SetText("") end
    local cur, pct = Values(unit, isHealth)
    if mode == "value" then
        fs:SetFormattedText("%s", Abbrev(cur))
    elseif mode == "percent" then
        fs:SetFormattedText("%d%%", pct)
    else
        fs:SetFormattedText("%s | %d%%", Abbrev(cur), pct)
    end
end

-- How a bar's text reads: the frame's "Bar Text" in Edit Mode. "blizzard"
-- leaves the game's wording alone.
local function TextMode(bar)
    local name = FrameName(bar)
    return name and ns.GetOption(name, "barText") or "blizzard"
end

local function HookText(bar, isHealth)
    if not bar or bar.__bbemText or not bar.UpdateTextStringWithValues then return end
    bar.__bbemText = true
    hooksecurefunc(bar, "UpdateTextStringWithValues", function(self, textString)
        local mode = TextMode(self)
        if mode == "blizzard" then return end
        local unit = self.unit
        if not unit or not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return end
        local fs = textString or self.TextString
        if not fs or not fs:IsShown() then return end
        Write(fs, unit, isHealth, mode)
    end)
end

-------------------------------------------------------------------------------
--  Blizzard's classic party member frames, in order
-------------------------------------------------------------------------------
local function ClassicPartyMembers()
    local list, pf = {}, PartyFrame
    if pf and pf.PartyMemberFramePool and pf.PartyMemberFramePool.EnumerateActive then
        for f in pf.PartyMemberFramePool:EnumerateActive() do list[#list + 1] = f end
    else
        for i = 1, 4 do
            local f = (pf and pf["MemberFrame" .. i]) or _G["PartyMemberFrame" .. i]
            if f then list[#list + 1] = f end
        end
    end
    table.sort(list, function(a, b)
        return (a.layoutIndex or a:GetID() or 0) < (b.layoutIndex or b:GetID() or 0)
    end)
    return list
end

ns.ClassicPartyMembers = ClassicPartyMembers

-------------------------------------------------------------------------------
--  Level badge on each teammate's portrait: a dark circle with a gold rim at
--  the portrait's bottom-left, like your own frame's level circle. The number
--  is colored by difficulty (grey / green / yellow / orange / red vs. you).
--  Plain (non-secure) frames, so it updates in combat too.
-------------------------------------------------------------------------------
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local BADGE = 18

local function LevelBadge(m)
    if m.__bbemLevel then return m.__bbemLevel end
    local portrait = m.portrait or m.Portrait or (m.PartyMemberFrameContainer and m.PartyMemberFrameContainer.Portrait)
    local b = CreateFrame("Frame", nil, m)
    b:SetSize(BADGE, BADGE)
    if portrait then
        b:SetPoint("CENTER", portrait, "BOTTOMLEFT", 5, 5)
    else
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 2, -30)
    end
    b:SetFrameLevel(m:GetFrameLevel() + 8)
    b:EnableMouse(false)
    local rim = b:CreateTexture(nil, "BORDER")
    rim:SetTexture(CIRCLE)
    rim:SetAllPoints()
    rim:SetVertexColor(0.72, 0.6, 0.3) -- worn gold, like the frame art
    local bg = b:CreateTexture(nil, "ARTWORK")
    bg:SetTexture(CIRCLE)
    bg:SetPoint("TOPLEFT", 1.5, -1.5)
    bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    bg:SetVertexColor(0.05, 0.05, 0.05, 0.95)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", 0.5, 0)
    m.__bbemLevel = b
    return b
end

local function UpdatePartyLevels()
    for _, m in ipairs(ClassicPartyMembers()) do
        local unit = m.unit
        if not ns.GetOption("PartyFrame", "levelBadge") then
            if m.__bbemLevel then m.__bbemLevel:Hide() end
        elseif unit and UnitExists(unit) then
            local b = LevelBadge(m)
            local lvl = UnitLevel(unit)
            if lvl and lvl > 0 then
                b.text:SetText(lvl)
                local c = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
                if c then b.text:SetTextColor(c.r, c.g, c.b) else b.text:SetTextColor(1, 0.82, 0) end
            else
                b.text:SetText("??")
                b.text:SetTextColor(1, 0.1, 0.1)
            end
            b:Show()
        elseif m.__bbemLevel then
            m.__bbemLevel:Hide()
        end
    end
end

-- party members get the same compact text as player / target
local function HookParty()
    for _, f in ipairs(ClassicPartyMembers()) do
        HookText(f.healthbar, true)
        HookText(f.manabar, false)
    end
end

-------------------------------------------------------------------------------
--  Health/power text: mouseover always works (statusText CVar 0). With
--  "always show" on (alwaysText) or during combat we hold it shown by
--  switching that CVar to 1, and back to 0 when neither applies.
--
--  Not through the bars' ShowStatusBarText(): called from an addon it runs
--  Blizzard's text update as addon code, which may not compare the (secret)
--  health values and errors out, and it leaves the bar's lock counter written
--  by an addon so every later update of that bar fails the same way.
-------------------------------------------------------------------------------
local function TextBars()
    local bars, frames = {}, UnitFrames()
    for _, f in ipairs(ClassicPartyMembers()) do frames[#frames + 1] = f end
    for _, f in ipairs(frames) do
        if f then
            bars[#bars + 1] = f.healthbar
            bars[#bars + 1] = f.manabar
        end
    end
    return bars
end

-- Goes by the CVar itself, not a remembered state, so it also recovers when
-- something else (a crash mid-fight) changed it. A player who already has the
-- numbers always on keeps them: we only switch off what we switched on.
local function SetCombatText(inCombat)
    local show = (inCombat or ns.db.alwaysText) and true or false
    local on = GetCVar("statusText") == "1"
    if show then
        if on then return end
        ns.db.combatTextHeld = true -- it was us: ours to switch back off
        pcall(SetCVar, "statusText", "1")
    else
        if not on or not ns.db.combatTextHeld then return end -- off, or the player's own choice
        ns.db.combatTextHeld = nil
        pcall(SetCVar, "statusText", "0")
    end
    -- the game re-reads the CVar at the bar's next change; until then show /
    -- hide the text ourselves (plain widget calls, nothing of Blizzard's run)
    for _, bar in ipairs(TextBars()) do
        local fs = bar.TextString
        if fs then
            if show then
                fs:Show()
                local unit = bar.unit
                local mode = TextMode(bar)
                if mode ~= "blizzard" and unit and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
                    local f = bar:GetParent()
                    while f and not f.healthbar do f = f:GetParent() end
                    pcall(Write, fs, unit, (f and f.healthbar == bar) and true or false, mode)
                end
            elseif not bar:IsMouseOver() then
                fs:Hide()
            end
        end
    end
end

-------------------------------------------------------------------------------
--  Wiring
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")

ns.OnLogin(function()
    for _, f in ipairs(UnitFrames()) do
        if f then
            HookText(f.healthbar, true)
            HookText(f.manabar, false)
        end
    end
    if UnitFrameHealthBar_Update then
        hooksecurefunc("UnitFrameHealthBar_Update", function(bar, unit) ColorHealthBar(bar, unit) end)
    end
    HookParty()
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UNIT_LEVEL",
        "PLAYER_LEVEL_UP" }) do
        ev:RegisterEvent(e)
    end
end)

ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        SetCombatText(true)
        return
    end
    SetCombatText(event ~= "PLAYER_REGEN_ENABLED" and InCombatLockdown())
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        HookParty()
    else
        RecolorAll()
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "UNIT_LEVEL"
        or event == "PLAYER_LEVEL_UP" then
        C_Timer.After(0, function() pcall(UpdatePartyLevels) end)
    end
end)

-- options call this so a switch takes effect without a reload
function ns.RefreshFrames()
    RecolorAll()
    SetCombatText(InCombatLockdown())
    -- text that is on screen now takes its new wording at once (back to
    -- Blizzard's own wording happens at the bar's next change)
    for _, bar in ipairs(TextBars()) do
        local fs, unit, mode = bar.TextString, bar.unit, TextMode(bar)
        if fs and fs:IsShown() and mode ~= "blizzard" and unit and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
            local f = bar:GetParent()
            while f and not f.healthbar do f = f:GetParent() end
            pcall(Write, fs, unit, (f and f.healthbar == bar) and true or false, mode)
        end
    end
    pcall(UpdatePartyLevels)
end
