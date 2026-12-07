-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - the stock unit frames, a little better
--    * class-colored health (player / target / focus)
--    * compact "961 | 100%" health + power text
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
            -- (the pet frame sits inside the player frame: it is met first)
            if f == PetFrame or f == PlayerFrame or f == TargetFrame or f == FocusFrame or f == PartyFrame then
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

-- every bar whose text we may rewrite
local function TextBars()
    local bars, frames = {}, UnitFrames()
    frames[#frames + 1] = PetFrame
    for _, f in ipairs(ClassicPartyMembers()) do frames[#frames + 1] = f end
    for _, f in ipairs(frames) do
        if f then
            bars[#bars + 1] = f.healthbar
            bars[#bars + 1] = f.manabar
        end
    end
    return bars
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
    if PetFrame then
        HookText(PetFrame.healthbar, true)
        HookText(PetFrame.manabar, false)
    end
    if UnitFrameHealthBar_Update then
        hooksecurefunc("UnitFrameHealthBar_Update", function(bar, unit) ColorHealthBar(bar, unit) end)
    end
    HookParty()
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "GROUP_ROSTER_UPDATE", "UNIT_LEVEL", "PLAYER_LEVEL_UP" }) do
        ev:RegisterEvent(e)
    end
end)

ev:SetScript("OnEvent", function(_, event)
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        HookParty()
    else
        RecolorAll()
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "UNIT_LEVEL"
        or event == "PLAYER_LEVEL_UP" then
        C_Timer.After(0, function() ns.Try("PartyLevels", UpdatePartyLevels) end)
    end
end)

-- options call this so a switch takes effect without a reload
function ns.RefreshFrames()
    RecolorAll()
    -- text that is on screen now takes its new wording at once (back to
    -- Blizzard's own wording happens at the bar's next change)
    for _, bar in ipairs(TextBars()) do
        local fs, unit, mode = bar.TextString, bar.unit, TextMode(bar)
        if fs and fs:IsShown() and mode ~= "blizzard" and unit and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
            local f = bar:GetParent()
            while f and not f.healthbar do f = f:GetParent() end
            ns.Try("BarText", Write, fs, unit, (f and f.healthbar == bar) and true or false, mode)
        end
    end
    ns.Try("PartyLevels", UpdatePartyLevels)
end
