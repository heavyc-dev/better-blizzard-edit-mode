-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - starter layouts
--
--  A few ready-made Edit Mode layouts, offered next to Edit Mode's own layout
--  list (StarterLayouts.lua). Picking one adds it as an ordinary Edit Mode
--  layout: every frame is the stock Blizzard frame, and it can be adjusted,
--  renamed, copied or deleted in Edit Mode like any other.
--
--  Anchors are { point, relativeTo, relativePoint, x, y }. relativeTo may be
--  another Edit Mode frame so a group stays glued together on any screen
--  shape. Anything a layout doesn't mention stays where Blizzard's default
--  layout puts it.
--
--  Heights above the bottom edge are given as Rise(small, large): `small` on
--  a screen 768 units tall (Blizzard's default UI scale), `large` on one 1200
--  tall (UI scale 0.64), in proportion between and beyond. The bar stack is a
--  fixed number of units tall, so the frames above it need less room, as a
--  share of the screen, the more units the screen has.
--
--  Action bar keys map to Enum.EditModeActionBarSystemIndices:
--    MainBar = Action Bar 1, Bar2 = Action Bar 2, Bar3 = Action Bar 3,
--    RightBar1 / RightBar2 = Action Bars 4 / 5 (down the right edge)
--
--  buttons: how many action buttons the layout shows.
--  extras: this addon's own options the layout starts with, by frame.
-------------------------------------------------------------------------------
local _, ns = ...

ns.layoutOrder = { "stacked", "sideBars", "partyRow", "minimal" }

local function Rise(small, large) return { rise = true, small, large } end

local function Bar(below)
    if below then
        -- touching the bar under it; the offset is measured when applying
        return { anchor = { "BOTTOM", below, "TOP", 0, 0 }, stackGap = 0, icons = 12, rows = 1 }
    end
    return { anchor = { "BOTTOM", "UIParent", "BOTTOM", 0, 4 }, icons = 12, rows = 1 }
end

-- bottom-up: Action Bar 3, 2, then 1 on top, gryphons either side of the block
local function ThreeBars()
    local main = Bar("MultiBarBottomLeft")
    main.hideArt, main.hideScrolling = false, true
    return { MainBar = main, Bar2 = Bar("MultiBarBottomRight"), Bar3 = Bar() }, "MultiBarBottomRight"
end

local function TwoBars()
    local main = Bar("MultiBarBottomLeft")
    main.hideArt, main.hideScrolling = false, true
    return { MainBar = main, Bar2 = Bar() }, "MultiBarBottomLeft"
end

-- The parts every layout shares: you and your target either side of the cast
-- bar above the bars, stances beside your portrait, the pet bar on top of the
-- bars, the XP bar along the top of the screen (the bars are where it was),
-- the menu and bags in the bottom-right corner.
local function Layout(def)
    local bars, bottomBar = def.bars()
    bars.StanceBar = { anchor = { "RIGHT", "PlayerFrame", "LEFT", -4, 0 }, iconSize = 70, horizontal = false, rows = 1 }
    bars.PetActionBar = { anchor = { "BOTTOM", "MainActionBar", "TOP", 0, 2 } }
    def.actionBars = { enabled = def.enabled, bars = bars }
    def.bars, def.enabled = nil, nil
    def.endCaps = {
        Left  = { "BOTTOMRIGHT", bottomBar, "BOTTOMLEFT", 8, -4 },
        Right = { "BOTTOMLEFT", bottomBar, "BOTTOMRIGHT", -8, -4 },
    }
    def.unitFrames = def.unitFrames or {}
    def.unitFrames.Player = { anchor = { "RIGHT", "PlayerCastingBarFrame", "LEFT", -12, 0 } }
    -- -2: Blizzard's target art sits a little higher in its frame than the player's
    def.unitFrames.Target = { anchor = { "LEFT", "PlayerCastingBarFrame", "RIGHT", 12, -2 } }
    def.castBarLockToPlayer = false
    def.systems = {
        CastBar           = { anchor = { "CENTER", "UIParent", "BOTTOM", 0, def.castBar } },
        StatusTrackingBar = { anchor = { "TOP", "UIParent", "TOP", 0, 0 } },
        -- your buffs: dropped clear of the XP bar
        BuffFrame         = { system = "AuraFrame", index = "BuffFrame",
                              anchor = { "TOPRIGHT", "MinimapCluster", "TOPLEFT", -10, -18 } },
        MicroMenu         = { anchor = { "BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -4, 4 } },
        Bags              = { anchor = { "BOTTOMRIGHT", "MicroMenuContainer", "TOPRIGHT", 0, 4 } },
    }
    def.castBar = nil
    return def
end

local OFF = false
ns.layouts = {
    stacked = Layout({
        name = "Stacked",
        buttons = 36,
        description = "Three action bars stacked at the bottom center, between the gryphons. You and your target sit either side of the cast bar, just above.",
        bars = ThreeBars,
        enabled = { Bar2 = true, Bar3 = true, RightBar1 = OFF, RightBar2 = OFF },
        castBar = Rise(240, 330),
    }),
    sideBars = Layout({
        name = "Side Bars",
        buttons = 60,
        description = "Stacked, with two more bars down the right edge of the screen for everything else.",
        bars = ThreeBars,
        enabled = { Bar2 = true, Bar3 = true, RightBar1 = true, RightBar2 = true },
        castBar = Rise(240, 330),
    }),
    partyRow = Layout({
        name = "Party Row",
        buttons = 36,
        description = "Stacked, with your party side by side in the middle, under the cast bar: everyone's health where you are already looking.",
        bars = ThreeBars,
        enabled = { Bar2 = true, Bar3 = true, RightBar1 = OFF, RightBar2 = OFF },
        castBar = Rise(300, 375),
        unitFrames = {
            Party = { anchor = { "TOP", "UIParent", "BOTTOM", 0, Rise(240, 275) }, raidStyle = false },
        },
        extras = { PartyFrame = { horizontal = true } },
    }),
    minimal = Layout({
        name = "Minimal",
        buttons = 24,
        description = "Two stacked bars and little else: no gryphons, and the menu and bags stay out of sight until you point at them.",
        bars = TwoBars,
        enabled = { Bar2 = true, Bar3 = OFF, RightBar1 = OFF, RightBar2 = OFF },
        castBar = Rise(200, 290),
        extras = {
            MainActionBar = { hideGryphons = true }, MainMenuBar = { hideGryphons = true },
            MicroMenuContainer = { fadeOut = true },
            BagsBar = { fadeOut = true },
        },
    }),
}
