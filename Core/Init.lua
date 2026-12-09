-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - Core
--  Namespace, saved settings, login callbacks, combat-safe queue, caught errors,
--  slash command.
--
--  Every option lives in Edit Mode, on the frame it belongs to, kept per Edit
--  Mode layout (UI/EditModePanel.lua). There is no options panel.
-------------------------------------------------------------------------------
local ADDON, ns = ...

function ns.Print(msg, ...)
    print("|cffffd200Better Blizzard Edit Mode|r: " .. string.format(msg, ...))
end

-------------------------------------------------------------------------------
--  Caught errors. Work done on Blizzard's frames runs through ns.Try so that
--  one frame this client builds differently cannot break the rest. What it
--  catches is kept for the session (each different error once, with a count),
--  shown by /bbem debug and written out by /bbem probe.
-------------------------------------------------------------------------------
ns.errors, ns.errorOrder = {}, {} -- "what: message" -> times seen; and in order of first sight

function ns.Try(what, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if ok then return true, a, b end
    local line = ("%s: %s"):format(tostring(what), tostring(a))
    if not ns.errors[line] then
        ns.errorOrder[#ns.errorOrder + 1] = line
        if ns.db and ns.db.debug then ns.Print("|cffff6060error|r %s", line) end
    end
    ns.errors[line] = (ns.errors[line] or 0) + 1
    return false, a
end

-------------------------------------------------------------------------------
--  Combat queue: work the game only allows out of combat waits for
--  PLAYER_REGEN_ENABLED. Keyed so repeated requests collapse into one.
-------------------------------------------------------------------------------
local queued, queueOrder = {}, {}
function ns.RunOutOfCombat(key, fn)
    if not InCombatLockdown() then
        fn()
        return
    end
    if not queued[key] then queueOrder[#queueOrder + 1] = key end
    queued[key] = fn
end

-------------------------------------------------------------------------------
--  Modules register a callback that runs at PLAYER_LOGIN. One failing does not
--  stop the others.
-------------------------------------------------------------------------------
local initCallbacks = {}
function ns.OnLogin(fn) initCallbacks[#initCallbacks + 1] = fn end

-------------------------------------------------------------------------------
--  Small shared helpers.
-------------------------------------------------------------------------------
-- Values the game hides from addons in combat can't be compared or counted:
-- test with this first. (Clients without secret values have nothing hidden.)
ns.IsSecret = issecretvalue or function() return false end

-- Copy of a table and every table in it; anything else is returned as it is.
-- (Blizzard's CopyTable errors on a value that is not a table.)
function ns.DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = ns.DeepCopy(v) end
    return c
end

-- Is this Edit Mode layout (from the game's list) the character's own?
function ns.IsCharacterLayout(info)
    local character = Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character
    return character ~= nil and info.layoutType == character
end

-- Is Edit Mode on? Blizzard's own flag: set as it enters and cleared as it
-- exits (before its RevertAllChanges), and still set while Edit Mode is only
-- hidden for a moment (locked, for a settings window opened from it), which
-- the manager's IsShown is not.
function ns.EditModeActive()
    local mgr = EditModeManagerFrame
    return (mgr and mgr.IsEditModeActive and mgr:IsEditModeActive()) and true or false
end

-- The layout Edit Mode is on: its name and whether it is the character's own,
-- or nil when the game doesn't say.
function ns.ActiveLayout()
    local mgr = EditModeManagerFrame
    local ok, info = pcall(function() return mgr:GetActiveLayoutInfo() end)
    if not (ok and info and info.layoutName) then return nil end
    return info.layoutName, ns.IsCharacterLayout(info)
end

-------------------------------------------------------------------------------
--  Run fn a frame after the Edit Mode layout changes (and after any other
--  events given), once Blizzard has placed and redrawn its frames for it.
-------------------------------------------------------------------------------
function ns.OnLayoutChanged(fn, ...)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    for i = 1, select("#", ...) do ev:RegisterEvent((select(i, ...))) end
    ev:SetScript("OnEvent", function() C_Timer.After(0, fn) end)
end

-------------------------------------------------------------------------------
--  Saved settings carry the number of the format they are in (`schema`), the
--  account's (BetterBlizzardEditModeDB) and each character's
--  (BetterBlizzardEditModeCharDB) separately. A change to the format adds a
--  step here that brings older settings up to it, and raises the number.
--  Settings written by a newer version than this one are left exactly as
--  they are.
--
--    account 1  features from before 0.9 undone (UndoRemovedFeatures)
--    character 1  the character's own layouts keep their options with the
--                 character; before, they were with the account's, under
--                 the layout's name (taken over in UI/EditModePanel.lua,
--                 once the game has told us which layouts are whose)
-------------------------------------------------------------------------------
ns.SCHEMA = 1

-- Earlier versions had features outside Edit Mode (one bag window, nameplate
-- fading, health numbers held on screen in combat) that changed game settings.
-- Those features are gone: put the player's own settings back, once.
local function UndoRemovedFeatures()
    local db = ns.db
    if type(db.cvars) == "table" then
        for name, value in pairs(db.cvars) do pcall(SetCVar, name, value) end
    end
    if db.combatTextHeld then pcall(SetCVar, "statusText", "0") end
    for _, k in ipairs({ "cvars", "combatTextHeld", "alwaysText", "combinedBags", "bagView", "bagBarOpen",
        "bagPos", "bagError", "classTheme", "nameplateFade", "nameplateWalls", "buffReminders", "buffCombat",
        "buffGlow", "hotIcons", "setupDone", "setupStep", "layout", "layoutCheck", "classColors", "compactText",
        "partyLevels", "rangeColor", "castColors", "castTimeBelow", "castBarAlways", "tooltipCursor",
        "tooltipCombatHide" }) do
        db[k] = nil
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        BetterBlizzardEditModeDB = BetterBlizzardEditModeDB or {}
        BetterBlizzardEditModeCharDB = BetterBlizzardEditModeCharDB or {}
        ns.db, ns.cdb = BetterBlizzardEditModeDB, BetterBlizzardEditModeCharDB
        if type(ns.db.layoutValues) ~= "table" then ns.db.layoutValues = {} end
        if type(ns.cdb.layoutValues) ~= "table" then ns.cdb.layoutValues = {} end
        ns.db.probe = nil -- support notes: read once, then gone
    elseif event == "PLAYER_LOGIN" then
        local schema = tonumber(ns.db.schema) or 0
        if schema < 1 then
            ns.Try("UndoRemovedFeatures", UndoRemovedFeatures)
            ns.db.schema = 1
        elseif schema > ns.SCHEMA then
            ns.Print("Your settings were saved by a newer version of this addon. They are left as they are; update the addon to be sure they are read right.")
        end
        for _, fn in ipairs(initCallbacks) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()(err) end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        local order = queueOrder
        queueOrder = {}
        for _, key in ipairs(order) do
            local fn = queued[key]
            queued[key] = nil
            if fn then fn() end
        end
    end
end)

-------------------------------------------------------------------------------
--  /bbem             where the options are
--  /bbem debug       show errors the addon caught, and say so as they happen
--  /bbem probe       support: notes on this client's frames, saved on /reload
-------------------------------------------------------------------------------
SLASH_BETTERBLIZZARDEDITMODE1 = "/bbem"
SlashCmdList.BETTERBLIZZARDEDITMODE = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "probe" then
        -- say what went wrong rather than leaving the command sitting in the chat box
        local ok, err = pcall(ns.Probe)
        if not ok then ns.Print("Probe failed: %s", tostring(err)) end
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug or nil
        ns.Print(ns.db.debug and "Debug on: errors the addon catches are shown here as they happen. /bbem debug again to stop."
            or "Debug off.")
        if #ns.errorOrder == 0 then
            ns.Print("Nothing has gone wrong since you logged in.")
        else
            ns.Print("Caught since you logged in:")
            for _, line in ipairs(ns.errorOrder) do
                print(("  %s  |cff808080x%d|r"):format(line, ns.errors[line]))
            end
        end
    else
        ns.Print("Open Edit Mode (Esc > Edit Mode) and click a frame: its extra options are in its settings box.")
    end
end
