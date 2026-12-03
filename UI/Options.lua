-------------------------------------------------------------------------------
--  Better Blizzard UI - Options (Esc > Options > AddOns > Better Blizzard UI,
--  or /bbui). Blizzard's own Settings panel, one switch per feature. Everything
--  is on at install; the panel is only for switching a part off.
-------------------------------------------------------------------------------
local _, ns = ...

local category

local function Build()
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local cat, layout = Settings.RegisterVerticalLayoutCategory("Better Blizzard UI")
    category = cat

    local function Checkbox(key, label, tooltip, onChange)
        local setting = Settings.RegisterAddOnSetting(cat, "BETTERBLIZZARDUI_" .. key, key,
            ns.db, Settings.VarType.Boolean, label, ns.defaults[key])
        if onChange then setting:SetValueChangedCallback(onChange) end
        Settings.CreateCheckbox(cat, setting, tooltip)
    end
    local function Header(text)
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
    local function Frames() ns.RefreshFrames() end
    local function Buffs() ns.RefreshBuffReminders() end

    Header("Unit frames")
    Checkbox("classColors", "Class-colored health",
        "Player, target and focus health in class colors.", Frames)
    Checkbox("compactText", "Compact health text (961 | 100%)",
        "One line of value | percent instead of the game's own wording.", Frames)
    Checkbox("alwaysText", "Always show health / mana numbers",
        "On your own, target and party frames. Off: on mouseover and in combat.", Frames)
    Checkbox("partyLevels", "Level on party portraits",
        "A small level circle on each party member's portrait, colored by how their level compares to yours.",
        Frames)

    Header("Party & raid")
    Checkbox("buffReminders", "Missing buff reminders",
        "Icons on your own, party and raid frames for your buffs they're missing and debuffs you can remove. Click one to cast it on that player.",
        Buffs)
    Checkbox("buffCombat", "Reminders in combat too",
        "Keeps the icons clickable in combat: bright while needed, hidden while not. Their spots are fixed when combat starts, so a hidden spot still casts if you click it.",
        Buffs)
    Checkbox("buffGlow", "Glow on reminders", "A soft pulsing glow around each reminder icon.", Buffs)
    Checkbox("hotIcons", "Your HoTs on your and party frames",
        "Your heal-over-time spells and shields under the left side of your own and each teammate's frame, with a timer. Updates in combat.",
        function() ns.RefreshHots() end)
    layout:AddInitializer(CreateSettingsButtonInitializer("", "Preview buff icons",
        function() ns.ToggleBuffTest() end,
        "Shows every reminder icon on your frames so you can see where they sit. Click again to stop.", true))

    Header("Cast bar")
    local function CastBar() ns.RefreshCastBar() end
    Checkbox("castColors", "Color by spell type",
        "Heals green, channels blue, damage orange, everything else gold, on Blizzard's own bar art. Failed and uninterruptible casts keep their usual colors.",
        CastBar)
    Checkbox("castTimeBelow", "Cast time under the bar",
        "The cast time sits centered under the bar instead of off its right end. Turning off needs /reload.",
        CastBar)
    Checkbox("castBarAlways", "Always show the cast bar",
        "Keeps the empty cast bar frame on screen between casts.", CastBar)

    Header("Bags")
    Checkbox("combinedBags", "One bag window",
        "All bags in one window made from Blizzard's own bag art, with a sort button and a Sections view. Stands down when another bag addon is running. Turning off needs /reload.",
        function() ns.RefreshBags() end)

    Header("Nameplates")
    local function Nameplates() ns.RefreshNameplates() end
    Checkbox("nameplateFade", "Fade nameplates you aren't targeting",
        "With a target selected, every other nameplate drops to 60% so yours stands out.", Nameplates)
    Checkbox("nameplateWalls", "Fade nameplates behind walls",
        "Nameplates of units you can't see fade further.", Nameplates)

    Header("Tooltips")
    Checkbox("tooltipCursor", "Tooltips beside the cursor",
        "Tooltips that normally sit in the bottom-right corner appear beside your cursor instead.")
    Checkbox("tooltipCombatHide", "Fewer tooltips in combat",
        "In combat, no tooltips for friendly units and their frames or for action buttons. Enemies, items, buffs and debuffs keep theirs. Hold Alt to see a hidden one anyway.")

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
