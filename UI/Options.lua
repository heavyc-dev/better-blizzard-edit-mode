-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - the options panel (Esc > Options > AddOns > Better
--  Blizzard Edit Mode, or /bbem). Blizzard's own Settings panel.
--
--  Only the few switches with no frame to click in Edit Mode live here.
--  Everything that belongs to a frame is in Edit Mode, on that frame
--  (EditModePanel.lua).
--
--  Item: { key, label, tooltip, refresh } - refresh names the ns function that
--  makes the switch take effect without a reload.
-------------------------------------------------------------------------------
local _, ns = ...

ns.sections = {
    { title = "Unit frames", items = {
        { "alwaysText", "Always show health / mana numbers",
          "On your own, target and party frames. Off: on mouseover and in combat.", "RefreshFrames" },
    } },
    { title = "Bags", items = {
        { "combinedBags", "One bag window",
          "All bags in one window made from Blizzard's own bag art, with a sort button and a Sections view. Stands down when another bag addon is running. Turning off needs /reload.",
          "RefreshBags" },
    } },
    { title = "Nameplates", items = {
        { "nameplateFade", "Fade nameplates you aren't targeting",
          "With a target selected, every other nameplate drops to 60% so yours stands out.", "RefreshNameplates" },
        { "nameplateWalls", "Fade nameplates behind walls",
          "Nameplates of units you can't see fade further.", "RefreshNameplates" },
    } },
}

-- make a switch take effect now
function ns.RefreshSetting(item)
    local fn = item[4] and ns[item[4]]
    if fn then fn() end
end

local category

local function Build()
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local cat, layout = Settings.RegisterVerticalLayoutCategory("Better Blizzard Edit Mode")
    category = cat

    for _, section in ipairs(ns.sections) do
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.title))
        for _, item in ipairs(section.items) do
            local key = item[1]
            local setting = Settings.RegisterAddOnSetting(cat, "BETTERBLIZZARDEDITMODE_" .. key, key,
                ns.db, Settings.VarType.Boolean, item[2], ns.defaults[key])
            setting:SetValueChangedCallback(function() ns.RefreshSetting(item) end)
            Settings.CreateCheckbox(cat, setting, item[3])
        end
    end

    Settings.RegisterAddOnCategory(cat)
end

function ns.OpenOptions()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        ns.Print("The options panel isn't available on this client.")
    end
end

ns.OnLogin(function()
    local ok, err = pcall(Build)
    if not ok then ns.Print("Options panel unavailable (%s).", tostring(err)) end
end)
