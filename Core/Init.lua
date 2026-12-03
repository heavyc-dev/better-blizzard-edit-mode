-------------------------------------------------------------------------------
--  Better Blizzard UI - Core
--  Namespace, saved settings, login callbacks, combat-safe queue, slash command.
-------------------------------------------------------------------------------
local ADDON, ns = ...

-- Defaults are the product: everything is on at install, and the options panel
-- only exists to switch a part off.
ns.defaults = {
    classColors   = true,  -- class-colored health on player / target / focus
    compactText   = true,  -- "961 | 100%" health and power text
    alwaysText    = false, -- health / power numbers always shown (off: mouseover + combat)
    partyLevels   = true,  -- level badge on each party member's portrait
    buffReminders = true,  -- icons for your missing buffs and removable debuffs; click to cast
    buffCombat    = true,  -- ...kept up (and clickable) in combat
    buffGlow      = true,  -- pulsing glow on those icons
    hotIcons      = true,  -- your HoTs and shields under your own and party frames
    castColors    = true,  -- cast bar colored by spell type
    castTimeBelow = true,  -- cast time centered under the bar
    castBarAlways = false, -- empty cast bar frame stays on screen between casts
    combinedBags  = true,  -- one bag window, sorted into sections
    bagView       = "bags", -- "bags" = real slot order, "sections" = grouped
    bagBarOpen    = false, -- bag bar next to the micro menu starts collapsed
    classTheme    = true,  -- class crest as the bag window's portrait
    nameplateFade = true,  -- nameplates you aren't targeting drop to 60%
    nameplateWalls = true, -- nameplates behind walls fade further
    tooltipCursor = true,  -- tooltips beside the cursor
    tooltipCombatHide = false, -- combat: no friendly-unit / action button tooltips (Alt shows one)
}

function ns.Print(msg, ...)
    print("|cffffd200Better Blizzard UI|r: " .. string.format(msg, ...))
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
        BetterBlizzardUIDB = BetterBlizzardUIDB or {}
        for k, v in pairs(ns.defaults) do
            if BetterBlizzardUIDB[k] == nil then BetterBlizzardUIDB[k] = v end
        end
        ns.db = BetterBlizzardUIDB
        if type(ns.db.cvars) ~= "table" then ns.db.cvars = {} end
        if type(ns.db.layoutValues) ~= "table" then ns.db.layoutValues = {} end
        ns.db.probe = nil -- support notes: read once, then gone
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
--  /bbui             options
--  /bbui setup       the setup window (layout, then what you want on)
--  /bbui buffs test  preview every buff reminder icon
--  /bbui probe       support: notes on this client's frames, saved on /reload
-------------------------------------------------------------------------------
SLASH_BETTERBLIZZARDUI1 = "/bbui"
SlashCmdList.BETTERBLIZZARDUI = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "buffs" and arg == "test" then
        if ns.ToggleBuffTest then ns.ToggleBuffTest() end
    elseif cmd == "setup" then
        ns.ShowSetup()
    elseif cmd == "probe" then
        ns.Probe()
    else
        ns.OpenOptions()
    end
end
