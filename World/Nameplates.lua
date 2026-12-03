-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - nameplates: the settings Blizzard's own nameplates
--  have but its options panel doesn't show.
--
--    * fade: plates you are not targeting drop to 60% opacity
--    * walls: plates behind walls / out of line of sight fade further
--
--  Only game settings (CVars) change; switching a part off puts your own
--  values back.
-------------------------------------------------------------------------------
local _, ns = ...

local SETS = {
    nameplateFade  = { nameplateSelectedAlpha = "1", nameplateNotSelectedAlpha = "0.6" },
    nameplateWalls = { nameplateOccludedAlphaMult = "0.4" },
}

local function Apply()
    if InCombatLockdown() then
        ns.RunOutOfCombat("nameplates", Apply)
        return
    end
    for key, set in pairs(SETS) do
        for name, value in pairs(set) do
            if ns.db[key] then ns.SetCVar(name, value) else ns.RestoreCVar(name) end
        end
    end
end

ns.RefreshNameplates = Apply
ns.OnLogin(Apply)
