-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - Core
--  Namespace, saved settings, login callbacks, combat-safe queue, slash command.
--
--  Every option lives in Edit Mode, on the frame it belongs to, kept per Edit
--  Mode layout (UI/EditModePanel.lua). There is no options panel.
-------------------------------------------------------------------------------
local ADDON, ns = ...

function ns.Print(msg, ...)
    print("|cffffd200Better Blizzard Edit Mode|r: " .. string.format(msg, ...))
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
        ns.db = BetterBlizzardEditModeDB
        if type(ns.db.layoutValues) ~= "table" then ns.db.layoutValues = {} end
        ns.db.probe = nil -- support notes: read once, then gone
    elseif event == "PLAYER_LOGIN" then
        pcall(UndoRemovedFeatures)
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
--  /bbem probe       support: notes on this client's frames, saved on /reload
-------------------------------------------------------------------------------
SLASH_BETTERBLIZZARDEDITMODE1 = "/bbem"
SlashCmdList.BETTERBLIZZARDEDITMODE = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "probe" then
        -- say what went wrong rather than leaving the command sitting in the chat box
        local ok, err = pcall(ns.Probe)
        if not ok then ns.Print("Probe failed: %s", tostring(err)) end
    else
        ns.Print("Open Edit Mode (Esc > Edit Mode) and click a frame: its extra options are in its settings box.")
    end
end
