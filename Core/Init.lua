-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - Core
--  Namespace, saved settings, login callbacks, combat-safe queue, slash command.
-------------------------------------------------------------------------------
local ADDON, ns = ...

-- The few settings with no frame to click in Edit Mode. Everything else is an
-- option on its frame, kept per Edit Mode layout (UI/EditModePanel.lua).
ns.defaults = {
    alwaysText     = false, -- health / power numbers always shown (off: mouseover + combat)
    combinedBags   = true,  -- one bag window, sorted into sections
    bagView        = "bags", -- "bags" = real slot order, "sections" = grouped
    bagBarOpen     = false, -- bag bar next to the micro menu starts collapsed
    classTheme     = true,  -- class crest as the bag window's portrait
    nameplateFade  = true,  -- nameplates you aren't targeting drop to 60%
    nameplateWalls = true,  -- nameplates behind walls fade further
}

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
--  Game settings (CVars) a feature changes: the player's own value is kept the
--  first time, and put back when the feature is switched off.
-------------------------------------------------------------------------------
function ns.SetCVar(name, value)
    local current = GetCVar(name)
    if current == nil then return end -- this client doesn't have it
    if ns.db.cvars[name] == nil then ns.db.cvars[name] = current end
    if current ~= value then SetCVar(name, value) end
end

function ns.RestoreCVar(name)
    local old = ns.db.cvars[name]
    if old == nil then return end
    ns.db.cvars[name] = nil
    SetCVar(name, old)
end

-------------------------------------------------------------------------------
--  Modules register a callback that runs at PLAYER_LOGIN. One failing does not
--  stop the others.
-------------------------------------------------------------------------------
local initCallbacks = {}
function ns.OnLogin(fn) initCallbacks[#initCallbacks + 1] = fn end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        BetterBlizzardEditModeDB = BetterBlizzardEditModeDB or {}
        for k, v in pairs(ns.defaults) do
            if BetterBlizzardEditModeDB[k] == nil then BetterBlizzardEditModeDB[k] = v end
        end
        ns.db = BetterBlizzardEditModeDB
        if type(ns.db.cvars) ~= "table" then ns.db.cvars = {} end
        if type(ns.db.layoutValues) ~= "table" then ns.db.layoutValues = {} end
        ns.db.probe = nil -- support notes: read once, then gone
        -- settings of features that were removed
        for _, k in ipairs({ "buffReminders", "buffCombat", "buffGlow", "hotIcons", "setupDone", "setupStep",
            "layout", "layoutCheck", "classColors", "compactText", "partyLevels", "rangeColor", "castColors",
            "castTimeBelow", "castBarAlways", "tooltipCursor", "tooltipCombatHide" }) do
            ns.db[k] = nil
        end
    elseif event == "PLAYER_LOGIN" then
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
--  /bbem             options
--  /bbem probe       support: notes on this client's frames, saved on /reload
-------------------------------------------------------------------------------
SLASH_BETTERBLIZZARDEDITMODE1 = "/bbem"
SlashCmdList.BETTERBLIZZARDEDITMODE = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "probe" then
        -- say what went wrong rather than leaving the command sitting in the chat box
        local ok, err = pcall(ns.Probe)
        if not ok then ns.Print("Probe failed: %s", tostring(err)) end
    else
        ns.OpenOptions()
    end
end
