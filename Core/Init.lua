-------------------------------------------------------------------------------
--  Better Blizzard UI - Core
--  Namespace, saved settings, login callbacks, slash command.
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
}

function ns.Print(msg, ...)
    print("|cffffd200Better Blizzard UI|r: " .. string.format(msg, ...))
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
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        BetterBlizzardUIDB = BetterBlizzardUIDB or {}
        for k, v in pairs(ns.defaults) do
            if BetterBlizzardUIDB[k] == nil then BetterBlizzardUIDB[k] = v end
        end
        ns.db = BetterBlizzardUIDB
    elseif event == "PLAYER_LOGIN" then
        for _, fn in ipairs(initCallbacks) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()(err) end
        end
    end
end)

-------------------------------------------------------------------------------
--  /bbui             options
--  /bbui buffs test  preview every buff reminder icon
-------------------------------------------------------------------------------
SLASH_BETTERBLIZZARDUI1 = "/bbui"
SlashCmdList.BETTERBLIZZARDUI = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "buffs" and arg == "test" then
        if ns.ToggleBuffTest then ns.ToggleBuffTest() end
    else
        ns.OpenOptions()
    end
end
