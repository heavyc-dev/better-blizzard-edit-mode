-------------------------------------------------------------------------------
--  Better Blizzard UI - settings
--
--  ns.sections is the one list of switches; the options panel (Esc > Options >
--  AddOns > Better Blizzard UI, or /bbui) and the setup window (Setup.lua) are
--  both drawn from it. The panel is Blizzard's own Settings panel.
--
--  Item: { key, label, tooltip, refresh } - refresh names the ns function that
--  makes the switch take effect without a reload.
-------------------------------------------------------------------------------
local _, ns = ...

ns.sections = {
    { title = "Unit frames", items = {
        { "classColors", "Class-colored health",
          "Player, target and focus health in class colors.", "RefreshFrames" },
        { "compactText", "Compact health text (961 | 100%)",
          "One line of value | percent instead of the game's own wording.", "RefreshFrames" },
        { "alwaysText", "Always show health / mana numbers",
          "On your own, target and party frames. Off: on mouseover and in combat.", "RefreshFrames" },
        { "partyLevels", "Level on party portraits",
          "A small level circle on each party member's portrait, colored by how their level compares to yours.",
          "RefreshFrames" },
    } },
    { title = "Party & raid", items = {
        { "buffReminders", "Missing buff reminders",
          "Icons on your own, party and raid frames for your buffs they're missing and debuffs you can remove. Click one to cast it on that player.",
          "RefreshBuffReminders" },
        { "buffCombat", "Reminders in combat too",
          "Keeps the icons clickable in combat: bright while needed, hidden while not. Their spots are fixed when combat starts, so a hidden spot still casts if you click it.",
          "RefreshBuffReminders" },
        { "buffGlow", "Glow on reminders", "A soft pulsing glow around each reminder icon.", "RefreshBuffReminders" },
        { "hotIcons", "Your HoTs on your and party frames",
          "Your heal-over-time spells and shields under the left side of your own and each teammate's frame, with a timer. Updates in combat.",
          "RefreshHots" },
    } },
    { title = "Cast bar", items = {
        { "castColors", "Color by spell type",
          "Heals green, channels blue, damage orange, everything else gold, on Blizzard's own bar art. Failed and uninterruptible casts keep their usual colors.",
          "RefreshCastBar" },
        { "castTimeBelow", "Cast time under the bar",
          "The cast time sits centered under the bar instead of off its right end. Turning off needs /reload.",
          "RefreshCastBar" },
        { "castBarAlways", "Always show the cast bar",
          "Keeps the empty cast bar frame on screen between casts.", "RefreshCastBar" },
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
    { title = "Tooltips", items = {
        { "tooltipCursor", "Tooltips beside the cursor",
          "Tooltips that normally sit in the bottom-right corner appear beside your cursor instead." },
        { "tooltipCombatHide", "Fewer tooltips in combat",
          "In combat, no tooltips for friendly units and their frames or for action buttons. Enemies, items, buffs and debuffs keep theirs. Hold Alt to see a hidden one anyway." },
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
    local cat, layout = Settings.RegisterVerticalLayoutCategory("Better Blizzard UI")
    category = cat

    local function Button(label, onClick, tooltip)
        layout:AddInitializer(CreateSettingsButtonInitializer("", label, onClick, tooltip, true))
    end

    Button("Run setup", function() ns.ShowSetup() end,
        "Opens the short setup window again: pick a layout, then tick what you want.")

    for _, section in ipairs(ns.sections) do
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.title))
        for _, item in ipairs(section.items) do
            local key = item[1]
            local setting = Settings.RegisterAddOnSetting(cat, "BETTERBLIZZARDUI_" .. key, key,
                ns.db, Settings.VarType.Boolean, item[2], ns.defaults[key])
            setting:SetValueChangedCallback(function() ns.RefreshSetting(item) end)
            Settings.CreateCheckbox(cat, setting, item[3])
        end
        if section.title == "Party & raid" then
            Button("Preview buff icons", function() ns.ToggleBuffTest() end,
                "Shows every reminder icon on your frames so you can see where they sit. Click again to stop.")
        end
    end

    Settings.RegisterAddOnCategory(cat)
end

function ns.OpenOptions()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        ns.ShowSetup()
    end
end

ns.OnLogin(function()
    local ok, err = pcall(Build)
    if not ok then ns.Print("Options panel unavailable (%s). /bbui setup still works.", tostring(err)) end
end)
