-------------------------------------------------------------------------------
--  Better Blizzard UI - layout presets
--
--  Each one becomes an Edit Mode layout for the DEFAULT Blizzard frames (see
--  EditMode.lua), or is one of Blizzard's own presets (blizzard = its name).
--  Coordinates are UIParent units. Anchors are
--  { point, relativeTo, relativePoint, x, y }; relativeTo may be another Edit
--  Mode frame so groups stay glued together on any aspect ratio. Anything a
--  preset doesn't mention stays where Blizzard's "Modern" default puts it.
--
--  Action bar keys map to Enum.EditModeActionBarSystemIndices:
--    MainBar = Action Bar 1, Bar2 = Bottom Left (Action Bar 2),
--    Bar3 = Bottom Right (Action Bar 3), RightBar1/2 = Action Bars 4/5,
--    ExtraBar1..3 = Action Bars 6-8
--
--  preview: the little picture in the setup window. Rectangles
--  { kind, x, y, width, height } on a screen 100 wide and 56 tall, measured
--  from the bottom-left. kind: bar | unit | cast | map | chat | xp
-------------------------------------------------------------------------------
local _, ns = ...

ns.layoutOrder = { "modern", "classic", "stacked", "stacked2", "stackedSide" }

local MAP, CHAT = { "map", 88, 43, 11, 12 }, { "chat", 1, 2, 22, 10 }

-- player and target either side of a cast bar above the bar stack
local function AroundCastBar(y)
    return { "unit", 26, y - 3, 14, 6 }, { "cast", 41, y - 1, 18, 2 }, { "unit", 60, y - 3, 14, 6 }
end

-- the shared parts of the stacked layouts
local function Stacked(def)
    def.unitFrames = {
        Player = { anchor = { "RIGHT", "PlayerCastingBarFrame", "LEFT", -12, 0 } },
        -- -2: Blizzard's target art sits ~3px higher in its frame than the player's
        Target = { anchor = { "LEFT", "PlayerCastingBarFrame", "RIGHT", 12, -2 } },
    }
    -- stances / forms: a small column left of your portrait
    def.actionBars.bars.StanceBar = { anchor = { "RIGHT", "PlayerFrame", "LEFT", -4, 0 }, iconSize = 70,
                                      horizontal = false, rows = 1 }
    def.castBarLockToPlayer = false
    def.castBarShowTime = true
    def.systems = {
        CastBar           = { anchor = { "CENTER", "UIParent", "BOTTOM", 0, 375 } },
        -- the XP bar's usual spot is under Action Bar 1, where the stack now is
        StatusTrackingBar = { anchor = { "TOP", "UIParent", "TOP", 0, 0 } },
    }
    return def
end

-- three 12-wide bars stacked bottom-up and touching (Bar3 -> Bar2 -> Action
-- Bar 1), gryphons flanking the whole block. stackGap: button-to-button gap
-- (0 = touching), measured when applying.
local function ThreeBars()
    return {
        MainBar = { anchor = { "BOTTOM", "MultiBarBottomLeft", "TOP", 0, 0 }, stackGap = 0,
                    icons = 12, rows = 1, iconSize = 90, hideArt = false, hideScrolling = true },
        Bar2    = { anchor = { "BOTTOM", "MultiBarBottomRight", "TOP", 0, 0 }, stackGap = 0,
                    icons = 12, rows = 1, iconSize = 90 },
        Bar3    = { anchor = { "BOTTOM", "UIParent", "BOTTOM", 0, 4 },
                    icons = 12, rows = 1, iconSize = 90 },
    }
end
local THREE_CAPS = {
    Left  = { "BOTTOMRIGHT", "MultiBarBottomRight", "BOTTOMLEFT", 8, -4 },
    Right = { "BOTTOMLEFT", "MultiBarBottomRight", "BOTTOMRIGHT", -8, -4 },
}

ns.layouts = {
    modern = {
        name = "Blizzard Modern",
        description = "Blizzard's own modern layout, untouched.",
        blizzard = "Modern",
        preview = { MAP, CHAT, { "bar", 34, 2, 32, 3 }, { "unit", 20, 38, 14, 6 }, { "unit", 36, 38, 14, 6 },
                    { "cast", 41, 12, 18, 2 }, { "xp", 30, 0, 40, 1 } },
    },
    classic = {
        name = "Blizzard Classic",
        description = "Blizzard's own classic layout, untouched: one long bar along the bottom.",
        blizzard = "Classic",
        preview = { MAP, CHAT, { "bar", 24, 1, 52, 4 }, { "unit", 2, 48, 14, 6 }, { "unit", 18, 48, 14, 6 },
                    { "cast", 41, 12, 18, 2 } },
    },
    stacked = Stacked({
        name = "Three stacked bars",
        description = "Three action bars stacked at the bottom center inside the gryphons. You and your target sit either side of the cast bar.",
        actionBars = { enabled = { Bar2 = true, Bar3 = true }, bars = ThreeBars() },
        endCaps = THREE_CAPS,
        preview = { MAP, CHAT, { "bar", 34, 1, 32, 3 }, { "bar", 34, 4.5, 32, 3 }, { "bar", 34, 8, 32, 3 },
                    { "xp", 30, 55, 40, 1 }, AroundCastBar(20) },
    }),
    stacked2 = Stacked({
        name = "Two stacked bars",
        description = "The same, with two bars instead of three.",
        actionBars = {
            enabled = { Bar2 = true, Bar3 = false },
            bars = {
                MainBar = { anchor = { "BOTTOM", "MultiBarBottomLeft", "TOP", 0, 0 }, stackGap = 0,
                            icons = 12, rows = 1, iconSize = 90, hideArt = false, hideScrolling = true },
                Bar2    = { anchor = { "BOTTOM", "UIParent", "BOTTOM", 0, 4 },
                            icons = 12, rows = 1, iconSize = 90 },
            },
        },
        endCaps = {
            Left  = { "BOTTOMRIGHT", "MultiBarBottomLeft", "BOTTOMLEFT", 8, -4 },
            Right = { "BOTTOMLEFT", "MultiBarBottomLeft", "BOTTOMRIGHT", -8, -4 },
        },
        preview = { MAP, CHAT, { "bar", 34, 1, 32, 3 }, { "bar", 34, 4.5, 32, 3 },
                    { "xp", 30, 55, 40, 1 }, AroundCastBar(17) },
    }),
    stackedSide = Stacked({
        name = "Three stacked + side bars",
        description = "Three stacked bars, plus two more bars down the right edge of the screen.",
        actionBars = {
            enabled = { Bar2 = true, Bar3 = true, RightBar1 = true, RightBar2 = true },
            bars = ThreeBars(),
        },
        endCaps = THREE_CAPS,
        preview = { MAP, CHAT, { "bar", 34, 1, 32, 3 }, { "bar", 34, 4.5, 32, 3 }, { "bar", 34, 8, 32, 3 },
                    { "bar", 93, 12, 2.5, 26 }, { "bar", 96.5, 12, 2.5, 26 },
                    { "xp", 30, 55, 40, 1 }, AroundCastBar(20) },
    }),
}
