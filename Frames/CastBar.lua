-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - the player cast bar
--
--    * colored by spell type on Blizzard's own fill: heals green, channels
--      blue, damage orange, utility gold. Failed, interrupted and
--      uninterruptible casts keep Blizzard's colors so those signals still read.
--    * cast time centered under the bar instead of off its right end
--    * optionally, the empty bar frame stays on screen between casts
-------------------------------------------------------------------------------
local _, ns = ...

-- Every cast uses Blizzard's own green channel fill. Heals keep it as is;
-- other spell types use the SAME texture desaturated to grey and tinted, so
-- the detail stays identical and only the color changes. Fallback if the
-- atlas is missing: a plain bar tinted the same colors.
local GREEN_FILL = "ui-castingbar-filling-channel"
local FALLBACK_BAR = "Interface\\TargetingFrame\\UI-StatusBar"

local CAST_COLORS = {
    heal    = nil,                   -- untouched Blizzard green
    channel = { 0.35, 0.62, 1.00 },  -- blue
    damage  = { 1.00, 0.50, 0.15 },  -- orange
    utility = { 1.00, 0.82, 0.35 },  -- soft gold (hearthstone, crafting, mounts)
}
local FALLBACK_HEAL = { 0.36, 0.72, 0.30 }

local function HasGreenFill()
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(GREEN_FILL) ~= nil
end

local isSecret = issecretvalue or function() return false end

local function Helpful(spellID)
    if C_Spell and C_Spell.IsSpellHelpful then return C_Spell.IsSpellHelpful(spellID) end
    if IsHelpfulSpell then return IsHelpfulSpell(C_Spell.GetSpellName(spellID)) end
end

local function Harmful(spellID)
    if C_Spell and C_Spell.IsSpellHarmful then return C_Spell.IsSpellHarmful(spellID) end
    if IsHarmfulSpell then return IsHarmfulSpell(C_Spell.GetSpellName(spellID)) end
end

-- When the spell's own flags can't be read (spell ID hidden in combat, or
-- the lookup gives nothing), go by what you're targeting.
-- No usable flag: casting at something hostile is damage; anything else
-- (hearthstone, mounts, opening things...) is utility, never "heal".
local function KindFromTarget()
    if UnitExists("target") and UnitCanAttack("player", "target") then return "damage" end
    return "utility"
end

-- channel beats everything; then the spell's helpful/harmful flag; then target
local function CastKind(bar, channel)
    if channel then return "channel" end
    local unit = bar.unit or "player"
    local _, _, _, _, _, isTradeSkill, _, _, spellID = UnitCastingInfo(unit)
    local secret = spellID ~= nil and isSecret(spellID)
    -- crafting is always utility
    if isTradeSkill and not isSecret(isTradeSkill) then return "utility" end
    local kind
    if spellID and not secret then
        local okH, help = pcall(Helpful, spellID)
        local okX, harm = pcall(Harmful, spellID)
        if okX and harm and not isSecret(harm) then
            kind = "damage"
        elseif okH and help and not isSecret(help) then
            kind = "heal"
        end
        -- a spell that is neither (and not a tradeskill) is utility only if
        -- the game said so plainly; unknown answers fall through to target
        if not kind and okH and okX and help == false and harm == false then kind = "utility" end
    end
    kind = kind or KindFromTarget()
    return kind
end

-------------------------------------------------------------------------------
--  Cast bar
-------------------------------------------------------------------------------
local function TintCastBar(bar)
    if not bar then return end
    local tex = bar:GetStatusBarTexture()
    local kind = bar.barType
    local channel = kind == "channel" or (kind == nil and bar.channeling)
    local casting = kind == "standard" or (kind == nil and bar.casting)
    if not ns.GetOption("PlayerCastingBarFrame", "castColors") or not (channel or casting) then
        -- Blizzard's own states (interrupted, failed, uninterruptible) must
        -- never inherit our desaturation
        if tex and tex.SetDesaturated then tex:SetDesaturated(false) end
        return
    end
    local color = CAST_COLORS[CastKind(bar, channel)]
    if HasGreenFill() then
        bar:SetStatusBarTexture(GREEN_FILL)
        tex = bar:GetStatusBarTexture()
        if tex and tex.SetDesaturated then tex:SetDesaturated(color ~= nil) end
        local c = color or { 1, 1, 1 }
        bar:SetStatusBarColor(c[1], c[2], c[3])
    else
        local c = color or FALLBACK_HEAL
        bar:SetStatusBarTexture(FALLBACK_BAR)
        bar:SetStatusBarColor(c[1], c[2], c[3])
    end
end

-- Cast time sits centered under the bar instead of off its right end (where
-- it ran into the target frame). Plain text, so safe to move any time.
local function PlaceCastTime(bar)
    if not ns.GetOption("PlayerCastingBarFrame", "castTimeBelow") then return end
    local t = bar.CastTimeText or (bar:GetName() and _G[bar:GetName() .. "CastTimeText"])
    if not t then return end
    -- the border art hangs below the bar's own frame; go under whichever is lower
    local under = bar
    local border = bar.Border
    if border and border.GetBottom and border:GetBottom() and bar:GetBottom()
        and border:GetBottom() < bar:GetBottom() then
        under = border
    end
    -- a bit smaller than Blizzard's: 80% of its own size, same font + outline
    local font, size, flags = t:GetFont()
    if font and size then
        t.__bbemBaseSize = t.__bbemBaseSize or size
        local want = t.__bbemBaseSize * 0.8
        if math.abs(size - want) > 0.1 then t:SetFont(font, want, flags) end
    end
    local p, rel, _, _, y = t:GetPoint(1)
    if p == "TOP" and rel == under and y == -12 then return end
    t:ClearAllPoints()
    t:SetPoint("TOP", under, "BOTTOM", 0, -12)
    t:SetJustifyH("CENTER")
end

-------------------------------------------------------------------------------
--  Always-show cast bar: an empty, still copy of the cast bar's own frame art
--  (border + background, same textures, same place) shown while the real bar
--  is hidden. Casting shows the real bar on top as usual. Nothing fights
--  Blizzard's own show/fade logic.
-------------------------------------------------------------------------------
local ghost
local function BuildGhost(bar)
    if ghost then return end
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetAllPoints(bar)
    ghost:SetFrameStrata(bar:GetFrameStrata())
    ghost:SetFrameLevel(math.max(bar:GetFrameLevel() - 1, 0))
    -- only the bar's own background and border: everything else on a cast bar
    -- (name plate, glows, flash, shield, spark) made a mess when copied
    local wanted = {}
    for _, k in ipairs({ "Background", "Border" }) do
        local r = bar[k]
        if r and r.IsObjectType and r:IsObjectType("Texture") then wanted[#wanted + 1] = r end
    end
    ghost.copied = 0
    for _, r in ipairs(wanted) do
        do
            pcall(function()
                local layer, sub = r:GetDrawLayer()
                local t = ghost:CreateTexture(nil, layer, nil, sub)
                local atlas = r.GetAtlas and r:GetAtlas()
                if atlas then t:SetAtlas(atlas) else t:SetTexture(r:GetTexture()) end
                t:SetTexCoord(r:GetTexCoord())
                t:SetVertexColor(r:GetVertexColor())
                t:SetBlendMode(r:GetBlendMode())
                t:SetSize(r:GetSize())
                for i = 1, r:GetNumPoints() do
                    local p, rel, rp, x, y = r:GetPoint(i)
                    t:SetPoint(p, rel == bar and ghost or rel, rp, x, y)
                end
                if r:GetNumPoints() == 0 then t:SetAllPoints(ghost) end
                t:SetShown(r:IsShown())
                ghost.copied = ghost.copied + 1
            end)
        end
    end
    -- couldn't copy the art: a simple dark bar with a thin border instead
    if ghost.copied == 0 then
        local f = CreateFrame("Frame", nil, ghost, "BackdropTemplate")
        f:SetPoint("TOPLEFT", -2, 2)
        f:SetPoint("BOTTOMRIGHT", 2, -2)
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        f:SetBackdropColor(0, 0, 0, 0.5)
        f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        ghost.fallback = true
    end
end

local function UpdateGhost()
    local bar = PlayerCastingBarFrame or CastingBarFrame
    if not bar then return end
    if ns.GetOption("PlayerCastingBarFrame", "alwaysShow") then
        ns.Try("CastBar ghost", BuildGhost, bar)
        if ghost then ghost:SetShown(not bar:IsVisible()) end
    elseif ghost then
        ghost:Hide()
    end
end


-------------------------------------------------------------------------------
--  From Edit Mode, per layout: a wider bar, the spell's icon beside it, and
--  the time as "elapsed / total".
-------------------------------------------------------------------------------
local NAME = "PlayerCastingBarFrame"
local base = {} -- region -> Blizzard's own width

local function SetWidth(region, percent, least)
    if not region then return end
    base[region] = base[region] or region:GetWidth()
    region:SetWidth(math.max(least or 0, base[region] * percent / 100))
end

local baseHeight = {}
local function SetHeight(region, percent)
    if not region then return end
    baseHeight[region] = baseHeight[region] or region:GetHeight()
    region:SetHeight(baseHeight[region] * percent / 100)
end

local function ShowIcon(bar)
    local icon = bar.Icon
    if not icon then return end
    if not ns.GetLayoutValue(NAME, "showIcon") then
        if icon.__bbemShown then
            icon.__bbemShown = nil
            icon:Hide()
        end
        return
    end
    local _, _, texture = UnitCastingInfo("player")
    if not texture then _, _, texture = UnitChannelInfo("player") end
    if texture then icon:SetTexture(texture) end
    icon.__bbemShown = true
    icon:Show()
end

local function TotalTime(bar)
    local text = bar.CastTimeText
    if not text or ns.GetLayoutValue(NAME, "castTime") ~= "total" then return end
    local value, max = bar.value, bar.maxValue
    if not (value and max) or isSecret(value) or isSecret(max) then return end
    text:SetFormattedText("%.1f / %.1f", value, max)
end

local function Resize(bar)
    local percent = ns.GetLayoutValue(NAME, "barWidth") or 100
    SetWidth(bar, percent)
    SetWidth(bar.Text, percent)
    SetWidth(bar.BorderMask, percent, base[bar.BorderMask]) -- the mask is already wider than the bar
    local tall = ns.GetLayoutValue(NAME, "barHeight") or 100
    SetHeight(bar, tall)
    SetHeight(bar.BorderMask, tall)
    SetHeight(bar.Spark, tall)
    ShowIcon(bar)
end

local function HookCastBar()
    local bar = PlayerCastingBarFrame or CastingBarFrame
    if not bar or bar.__bbemTint then return end
    bar.__bbemTint = true
    bar:HookScript("OnShow", UpdateGhost)
    bar:HookScript("OnHide", UpdateGhost)
    bar:HookScript("OnEvent", function(self)
        TintCastBar(self)
        PlaceCastTime(self)
        ShowIcon(self)
    end)
    if type(bar.UpdateCastTimeText) == "function" then
        hooksecurefunc(bar, "UpdateCastTimeText", function(self) ns.Try("CastBar time", TotalTime, self) end)
    end
    bar:HookScript("OnShow", PlaceCastTime)
    PlaceCastTime(bar)
    if bar.UpdateCastBarTexture then
        hooksecurefunc(bar, "UpdateCastBarTexture", TintCastBar)
    end
end

function ns.RefreshCastBar()
    HookCastBar()
    local bar = PlayerCastingBarFrame or CastingBarFrame
    if bar then
        PlaceCastTime(bar)
        Resize(bar)
    end
    UpdateGhost()
end

ns.OnLogin(function()
    HookCastBar()
    C_Timer.After(1, ns.RefreshCastBar) -- after the layout has placed the cast bar
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshCastBar) end)
end)
