-------------------------------------------------------------------------------
--  Better Blizzard UI - layout presets
--
--  Each one becomes an Edit Mode layout for the DEFAULT Blizzard frames (see
--  EditMode.lua). Coordinates are UIParent units. Anchors are
--  { point, relativeTo, relativePoint, x, y }; relativeTo may be another Edit
--  Mode frame so groups stay glued together on any aspect ratio. Anything a
--  preset doesn't mention stays where Blizzard's own default puts it.
--
--  Action bar keys map to Enum.EditModeActionBarSystemIndices:
--    MainBar = Action Bar 1, Bar2 = Bottom Left (Action Bar 2),
--    Bar3 = Bottom Right (Action Bar 3), RightBar1/2 = Action Bars 4/5,
--    ExtraBar1..3 = Action Bars 6-8
-------------------------------------------------------------------------------
local _, ns = ...

ns.layoutOrder = { "stacked" }

ns.layouts = {
    -- three 12-wide bars stacked bottom-up and touching (Bar3 -> Bar2 ->
    -- Action Bar 1), gryphons flanking the whole block; cast bar centered
    -- above them with the player and target frames hugging its ends
    stacked = {
        name = "Stacked bars",
        description = "Three action bars stacked at the bottom center with the gryphons around them, and your own and your target's frame either side of the cast bar.",
        actionBars = {
            enabled = { Bar2 = true, Bar3 = true },
            -- stackGap: button-to-button gap (0 = touching), measured when applying
            bars = {
                MainBar   = { anchor = { "BOTTOM", "MultiBarBottomLeft", "TOP", 0, 0 }, stackGap = 0,
                              icons = 12, rows = 1, iconSize = 90, hideArt = false, hideScrolling = true },
                Bar2      = { anchor = { "BOTTOM", "MultiBarBottomRight", "TOP", 0, 0 }, stackGap = 0,
                              icons = 12, rows = 1, iconSize = 90 },
                Bar3      = { anchor = { "BOTTOM", "UIParent", "BOTTOM", 0, 4 },
                              icons = 12, rows = 1, iconSize = 90 },
                -- stances / forms: a small column left of your portrait
                StanceBar = { anchor = { "RIGHT", "PlayerFrame", "LEFT", -4, 0 }, iconSize = 70,
                              horizontal = false, rows = 1 },
            },
        },
        unitFrames = {
            Player = { anchor = { "RIGHT", "PlayerCastingBarFrame", "LEFT", -12, 0 } },
            -- -2: Blizzard's target art sits ~3px higher in its frame than the player's
            Target = { anchor = { "LEFT", "PlayerCastingBarFrame", "RIGHT", 12, -2 } },
        },
        endCaps = {
            Left  = { "BOTTOMRIGHT", "MultiBarBottomRight", "BOTTOMLEFT", 8, -4 },
            Right = { "BOTTOMLEFT", "MultiBarBottomRight", "BOTTOMRIGHT", -8, -4 },
        },
        castBarLockToPlayer = false,
        castBarShowTime = true,
        systems = {
            CastBar           = { anchor = { "CENTER", "UIParent", "BOTTOM", 0, 375 } },
            -- the XP bar's usual spot is under Action Bar 1, where the stack now is
            StatusTrackingBar = { anchor = { "TOP", "UIParent", "TOP", 0, 0 } },
        },
    },
}
