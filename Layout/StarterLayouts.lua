-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - starter layouts: adding one
--
--  A starter layout (Layouts.lua) becomes an ordinary Edit Mode layout under
--  its own name. Every frame stays the stock Blizzard frame; only the data
--  Edit Mode itself saves is written, so it can be adjusted in Edit Mode
--  afterwards, and your other layouts stay in Edit Mode's list.
--
--    * start from a copy of Blizzard's default layout so every system and
--      setting exists with sane values
--    * patch anchors and a few settings
--    * C_EditMode.SaveLayouts(Blizzard's + saved layouts), SetActiveLayout
--    * reload right after, so Edit Mode reads it itself, untainted
--  Nothing of Edit Mode's own Lua is called.
-------------------------------------------------------------------------------
local _, ns = ...

local function Enum_(tbl, key)
    local t = Enum and Enum[tbl]
    return t and t[key]
end

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = DeepCopy(v) end
    return c
end

-- Presets first, then saved layouts: the shape SaveLayouts expects.
local function LayoutsForSave()
    local ok, info = pcall(C_EditMode.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then return nil end
    local mgr = EditModePresetLayoutManager
    local presets = mgr and mgr.GetCopyOfPresetLayouts and mgr:GetCopyOfPresetLayouts()
    if type(presets) ~= "table" or #presets == 0 then return nil end
    local n = #presets
    for i = 1, #info.layouts do presets[n + i] = info.layouts[i] end
    info.layouts = presets
    return info, n, presets[1]
end

local function FindSystem(layout, system, index)
    for _, sys in ipairs(layout.systems) do
        if sys.system == system and (index == nil or sys.systemIndex == index) then
            return sys
        end
    end
end

local function GetSetting(sys, setting)
    for _, s in ipairs(sys.settings) do
        if s.setting == setting then return s end
    end
    local s = { setting = setting, value = 0 }
    sys.settings[#sys.settings + 1] = s
    return s
end

local function SetSetting(sys, settingKey, enumTbl, value)
    local setting = Enum_(enumTbl, settingKey)
    if setting == nil or not sys then return false end
    GetSetting(sys, setting).value = value
    return true
end

-- Slider settings: some are stored as the display value, some as a step index
-- ((value - min) / step). Best source is the live system frame: compare its
-- raw and display values and read min/step from Blizzard's display info.
-- Fallback: compare the untouched preset's raw value to the known default.
-- Skip (and report) if neither proves the encoding.
local skipped = {}

local function SliderInfo(system, setting)
    local mgr = EditModeSettingDisplayInfoManager
    local list = mgr and mgr.GetSystemSettingDisplayInfo and mgr:GetSystemSettingDisplayInfo(system)
    for _, info in ipairs(list or {}) do
        if info.setting == setting then return info end
    end
end

local function EncodeFromLiveFrame(frame, system, setting, value)
    if type(frame) == "string" then frame = _G[frame] end
    if not (frame and frame.GetSettingValue) then return nil end
    local okR, raw = pcall(frame.GetSettingValue, frame, setting, true)
    local okD, disp = pcall(frame.GetSettingValue, frame, setting)
    if not (okR and okD and type(raw) == "number" and type(disp) == "number") then return nil end
    if raw == disp then return value end
    local info = SliderInfo(system, setting)
    local min = info and info.minValue
    if not min then return nil end
    -- never write past what the Edit Mode slider allows
    if info.maxValue then value = math.min(value, info.maxValue) end
    value = math.max(value, min)
    -- stored as (value - min) / step; seen on this client with the slider's
    -- step (icon size) and with step 1 even when the slider moves by 2 (party
    -- frame width/height: raw 26 = 98 wide, min 72)
    for _, step in ipairs({ info.stepSize or 1, 1 }) do
        if step > 0 and math.abs(raw - (disp - min) / step) < 0.01 then
            return math.floor((value - min) / step + 0.5)
        end
    end
end

local function SetSlider(sys, baseSys, settingKey, enumTbl, value, spec, frameName)
    local setting = Enum_(enumTbl, settingKey)
    if setting == nil or not sys or not baseSys then return end
    local encoded = EncodeFromLiveFrame(frameName, sys.system, setting, value)
    local raw = GetSetting(baseSys, setting).value
    if encoded then
        -- proven by the live frame
    elseif raw == spec.default then
        encoded = value
    elseif spec.min and spec.step and raw == (spec.default - spec.min) / spec.step then
        encoded = math.floor((value - spec.min) / spec.step + 0.5)
    end
    if encoded then
        GetSetting(sys, setting).value = encoded
    else
        skipped[#skipped + 1] = settingKey
    end
end

-- a height above the bottom edge: a number, or Rise(small, large) from
-- Layouts.lua, which is `small` on a screen 768 units tall and `large` on one
-- 1200 tall, in proportion between and beyond
local function Height(y)
    if type(y) ~= "table" then return y end
    local screen = math.max(768, UIParent:GetHeight() or 768)
    return math.floor(y[1] + (y[2] - y[1]) * (screen - 768) / 432 + 0.5)
end

local function SetAnchor(sys, a)
    if not sys or not a then return end
    sys.isInDefaultPosition = false
    sys.anchorInfo = {
        point = a[1], relativeTo = a[2], relativePoint = a[3],
        offsetX = a[4], offsetY = Height(a[5]),
    }
    -- second anchor slot (used by a few systems) must not fight the first
    sys.anchorInfo2 = nil
end

-------------------------------------------------------------------------------
--  Patch a layout table in place from a preset.
-------------------------------------------------------------------------------
local ICON_SIZE   = { default = 100, min = 50, step = 10 }
local PARTY_W     = { default = 72 }
local PARTY_H     = { default = 36 }
local FRAME_SIZE  = { default = 100 }

-- Edit Mode system frames, for reading live slider encodings.
local BAR_FRAME = {
    MainBar = "MainActionBar", Bar2 = "MultiBarBottomLeft", Bar3 = "MultiBarBottomRight",
    RightBar1 = "MultiBarRight", RightBar2 = "MultiBarLeft",
    ExtraBar1 = "MultiBar5", ExtraBar2 = "MultiBar6", ExtraBar3 = "MultiBar7",
    StanceBar = "StanceBar", PetActionBar = "PetActionBar",
}
local UNIT_FRAME = { Player = "PlayerFrame", Target = "TargetFrame", Focus = "FocusFrame", Party = "PartyFrame" }

-- Stacked bars: each bar frame has its own padding around its buttons (Action
-- Bar 1 carries extra art space), so equal anchor gaps don't look equal.
-- Measure the live frames and return the anchor offset that gives exactly
-- `gap` UI units between the lower bar's buttons and this bar's buttons.
local BUTTON_PREFIX = {
    MainActionBar = "ActionButton", MultiBarBottomLeft = "MultiBarBottomLeftButton",
    MultiBarBottomRight = "MultiBarBottomRightButton",
}

local function ButtonPadding(frameName)
    local f, prefix = _G[frameName], BUTTON_PREFIX[frameName]
    if not (f and prefix and f:GetTop()) then return nil end
    local ui = UIParent:GetEffectiveScale()
    local fs = f:GetEffectiveScale() / ui
    local top, bottom
    for i = 1, 12 do
        local b = _G[prefix .. i]
        if b and b:IsShown() and b:GetTop() then
            local s = b:GetEffectiveScale() / ui
            top = math.max(top or -math.huge, b:GetTop() * s)
            bottom = math.min(bottom or math.huge, b:GetBottom() * s)
        end
    end
    if not top then return nil end
    -- Action Bar 1's outline (shown with the gryphons) is part of what you
    -- see, so measure from it rather than from the buttons
    local art = f.BorderArt
    if art and art:IsShown() and art:GetTop() then
        local s = art:GetEffectiveScale() / ui
        top = math.max(top, art:GetTop() * s)
        bottom = math.min(bottom, art:GetBottom() * s)
    end
    return f:GetTop() * fs - top, bottom - f:GetBottom() * fs, fs
end

local function StackedOffset(selfName, belowName, gap)
    local belowTop = select(1, ButtonPadding(belowName))
    local _, selfBottom, selfScale = ButtonPadding(selfName)
    if not (belowTop and selfBottom) then return nil end
    -- anchor offsets are in the anchored frame's own scale
    return (gap - belowTop - selfBottom) / selfScale
end

local function ApplyPresetToLayout(layout, base, preset)
    local S = Enum.EditModeSystem

    -- Action bars
    local AB = S.ActionBar
    for key, cfg in pairs(preset.actionBars.bars) do
        local idx = Enum_("EditModeActionBarSystemIndices", key)
        local sys = idx and FindSystem(layout, AB, idx)
        local baseSys = idx and FindSystem(base, AB, idx)
        if sys then
            local anchor = cfg.anchor
            if cfg.stackGap then
                local y = StackedOffset(BAR_FRAME[key], anchor[2], cfg.stackGap)
                if y then anchor = { anchor[1], anchor[2], anchor[3], anchor[4], y } end
            end
            SetAnchor(sys, anchor)
            local H = Enum_("ActionBarOrientation", "Horizontal") or 0
            local V = Enum_("ActionBarOrientation", "Vertical") or 1
            if cfg.horizontal ~= nil then
                SetSetting(sys, "Orientation", "EditModeActionBarSetting", cfg.horizontal and H or V)
            end
            if cfg.rows  then SetSetting(sys, "NumRows",  "EditModeActionBarSetting", cfg.rows)  end
            if cfg.icons then SetSetting(sys, "NumIcons", "EditModeActionBarSetting", cfg.icons) end
            if cfg.hideArt ~= nil then
                SetSetting(sys, "HideBarArt", "EditModeActionBarSetting", cfg.hideArt and 1 or 0)
            end
            if cfg.hideScrolling ~= nil then
                SetSetting(sys, "HideBarScrolling", "EditModeActionBarSetting", cfg.hideScrolling and 1 or 0)
            end
            if cfg.showEmpty ~= nil then
                SetSetting(sys, "AlwaysShowButtons", "EditModeActionBarSetting", cfg.showEmpty and 1 or 0)
            end
            if cfg.visible then
                local v = Enum_("ActionBarVisibleSetting", cfg.visible)
                if v then SetSetting(sys, "VisibleSetting", "EditModeActionBarSetting", v) end
            end
            if cfg.iconSize then
                SetSlider(sys, baseSys, "IconSize", "EditModeActionBarSetting", cfg.iconSize, ICON_SIZE,
                    BAR_FRAME[key])
            end
        end
    end

    -- Unit frames
    local UF = S.UnitFrame
    for key, cfg in pairs(preset.unitFrames) do
        local idx = Enum_("EditModeUnitFrameSystemIndices", key)
        local sys = idx and FindSystem(layout, UF, idx)
        local baseSys = idx and FindSystem(base, UF, idx)
        if sys then
            SetAnchor(sys, cfg.anchor)
            if cfg.raidStyle ~= nil then
                SetSetting(sys, "UseRaidStylePartyFrames", "EditModeUnitFrameSetting", cfg.raidStyle and 1 or 0)
            end
            if cfg.horizontal ~= nil then
                SetSetting(sys, "UseHorizontalGroups", "EditModeUnitFrameSetting", cfg.horizontal and 1 or 0)
            end
            if cfg.width then
                SetSlider(sys, baseSys, "FrameWidth", "EditModeUnitFrameSetting", cfg.width, PARTY_W, UNIT_FRAME[key])
            end
            if cfg.height then
                SetSlider(sys, baseSys, "FrameHeight", "EditModeUnitFrameSetting", cfg.height, PARTY_H, UNIT_FRAME[key])
            end
            if cfg.frameSize then
                SetSlider(sys, baseSys, "FrameSize", "EditModeUnitFrameSetting", cfg.frameSize, FRAME_SIZE, UNIT_FRAME[key])
            end
        end
    end

    -- Gryphons. On WoW Forever each end cap is its own Edit Mode system; by
    -- default they sit at the outer ends of the classic row (bar + micro +
    -- bags). Read each cap frame's system id at runtime: no enum name needed.
    local bar = MainActionBar or MainMenuBar
    local caps = bar and bar.EndCaps
    for side, a in pairs(preset.endCaps or {}) do
        local cap = caps and caps[side .. "EndCap"]
        local sys = cap and cap.system and FindSystem(layout, cap.system, cap.systemIndex)
        if sys then
            SetAnchor(sys, a)
        else
            skipped[#skipped + 1] = side .. " gryphon"
        end
    end

    -- Player cast bar
    if S.CastBar then
        local cb = FindSystem(layout, S.CastBar)
        SetSetting(cb, "LockToPlayerFrame", "EditModeCastBarSetting", preset.castBarLockToPlayer and 1 or 0)
        if preset.castBarShowTime ~= nil then
            SetSetting(cb, "ShowCastTime", "EditModeCastBarSetting", preset.castBarShowTime and 1 or 0)
        end
    end

    -- Everything else: anchors (+ chat size)
    for key, cfg in pairs(preset.systems or {}) do
        local system = S[cfg.system or key]
        -- systems with several frames (buffs / debuffs) name theirs by index
        local index = cfg.index and Enum_("EditMode" .. (cfg.system or key) .. "SystemIndices", cfg.index)
        local sys = system and (not cfg.index or index) and FindSystem(layout, system, index)
        if cfg.index and not sys then skipped[#skipped + 1] = key end
        if sys then
            SetAnchor(sys, cfg.anchor)
            if key == "ChatFrame" and cfg.width and cfg.height then
                -- chat size is stored split into hundreds + remainder
                local E = "EditModeChatFrameSetting"
                if Enum_(E, "WidthHundreds") then
                    SetSetting(sys, "WidthHundreds", E, math.floor(cfg.width / 100))
                    SetSetting(sys, "WidthTensAndOnes", E, cfg.width % 100)
                    SetSetting(sys, "HeightHundreds", E, math.floor(cfg.height / 100))
                    SetSetting(sys, "HeightTensAndOnes", E, cfg.height % 100)
                end
            end
        end
    end
end

-- which of bars 2-5 a layout switches on (true) or off (false); bars it
-- doesn't mention are left as they are
local BAR_PROXY = {
    Bar2 = "PROXY_SHOW_ACTIONBAR_2", Bar3 = "PROXY_SHOW_ACTIONBAR_3",
    RightBar1 = "PROXY_SHOW_ACTIONBAR_4", RightBar2 = "PROXY_SHOW_ACTIONBAR_5",
}

local function ShowBars(enabled)
    if not (Settings and Settings.SetValue) then return end
    for key, proxy in pairs(BAR_PROXY) do
        if enabled[key] ~= nil then pcall(Settings.SetValue, proxy, enabled[key]) end
    end
end

local function Reload()
    if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
end

-------------------------------------------------------------------------------
--  Can this layout be added right now? Returns the layouts as SaveLayouts wants
--  them, how many of them are Blizzard's own, Blizzard's default layout, and
--  whether one of this name is already there; or nil and why not.
-------------------------------------------------------------------------------
local function Ready(preset)
    if InCombatLockdown() then return nil, "Leave combat first, then add the layout." end
    if not (C_EditMode and C_EditMode.GetLayouts and C_EditMode.SaveLayouts
        and C_EditMode.SetActiveLayout and Enum and Enum.EditModeSystem and Enum.EditModeLayoutType) then
        return nil, "Edit Mode layouts can't be added on this client."
    end
    local info, presetCount, modern = LayoutsForSave()
    if not info then return nil, "Edit Mode's layouts aren't ready yet. Try again in a moment." end
    local exists, account, character = false, 0, 0
    for i = presetCount + 1, #info.layouts do
        local l = info.layouts[i]
        if l.layoutName == preset.name then
            exists = true
        elseif l.layoutType == Enum.EditModeLayoutType.Character then
            character = character + 1
        else
            account = account + 1
        end
    end
    local max = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
    local layoutType = Enum.EditModeLayoutType.Account
    if account >= max then
        if character >= max then
            return nil, "You have as many layouts as Edit Mode keeps. Delete one first."
        end
        layoutType = Enum.EditModeLayoutType.Character
    end
    return info, presetCount, modern, exists, layoutType
end

-------------------------------------------------------------------------------
--  Add a starter layout and switch to it, then reload. Only the game's own
--  layout functions are called, and the reload straight after means Edit Mode
--  reads the new layout itself, as it does at every login. Call it from a
--  click: the reload needs one.
-------------------------------------------------------------------------------
function ns.AddStarterLayout(key)
    local preset = ns.layouts[key]
    if not preset then return false end
    local info, presetCount, modern, _, layoutType = Ready(preset)
    if not info then
        ns.Print(presetCount) -- the reason, when there are no layouts to return
        return false
    end

    wipe(skipped)
    local layout = DeepCopy(modern)
    layout.layoutName = preset.name
    layout.layoutType = layoutType
    ApplyPresetToLayout(layout, modern, preset)

    -- an earlier one of this name is replaced; every other layout is left as it is
    local layouts = info.layouts
    for i = #layouts, presetCount + 1, -1 do
        if layouts[i].layoutName == preset.name then table.remove(layouts, i) end
    end
    -- account layouts come before character layouts
    local slot = #layouts + 1
    if layoutType == Enum.EditModeLayoutType.Account then
        for i = presetCount + 1, #layouts do
            if layouts[i].layoutType == Enum.EditModeLayoutType.Character then
                slot = i
                break
            end
        end
    end
    table.insert(layouts, slot, layout)
    info.activeLayout = slot

    C_EditMode.SaveLayouts(info)
    C_EditMode.SetActiveLayout(slot)
    ShowBars(preset.actionBars.enabled)

    -- this addon's own options for the layout (they are kept under its name)
    ns.SetLayoutExtras(preset.name, layoutType == Enum.EditModeLayoutType.Character, preset.extras or {})
    ns.db.layoutAdded = { key = key, name = preset.name,
                          skipped = #skipped > 0 and table.concat(skipped, ", ") or nil }
    Reload()
    return true
end

-- after that reload: did the game keep it? Say so either way.
ns.OnLogin(function()
    local added = ns.db.layoutAdded
    if type(added) ~= "table" then return end
    ns.db.layoutAdded = nil
    C_Timer.After(2, function()
        local ok, info = pcall(C_EditMode.GetLayouts)
        local mgr = EditModePresetLayoutManager
        local presets = mgr and mgr.GetCopyOfPresetLayouts and mgr:GetCopyOfPresetLayouts() or {}
        local active = ok and type(info) == "table" and info.activeLayout
        local l = active and (presets[active] or (info.layouts and info.layouts[active - #presets]))
        local name = l and l.layoutName
        if added.quick then
            ns.Print(added.quick)
        elseif name == added.name then
            ns.Print("Layout added: %s. Move anything you like in Edit Mode.", added.name)
            if added.skipped then ns.Print("Left as they were on this client: %s.", added.skipped) end
        else
            ns.Print("The game didn't keep the layout (it is on %s). Nothing else was changed.", tostring(name))
        end
    end)
end)

-------------------------------------------------------------------------------
--  Quick changes: one size for every frame of a kind, on the layout you are
--  on. Edit Mode has the slider on each frame; this sets them all at once.
--  The layout is saved the same way as above and the interface reloads.
-------------------------------------------------------------------------------
local QUICK = {
    { label = "Frame Size", what = "your unit frames", system = "UnitFrame",
      enum = "EditModeUnitFrameSetting", setting = "FrameSize", values = { 100, 110, 120, 130, 150 } },
    { label = "Action Button Size", what = "your action bars", system = "ActionBar",
      enum = "EditModeActionBarSetting", setting = "IconSize", values = { 70, 80, 90, 100, 110, 120 } },
    { label = "Buff And Debuff Size", what = "your buffs and debuffs", system = "AuraFrame",
      enum = "EditModeAuraFrameSetting", setting = "IconSize", values = { 80, 100, 120, 140 } },
}
ns.quickChanges = QUICK

-- the frame Edit Mode has for a system, to read how it stores a slider
local function SystemFrame(system, index)
    local mgr = EditModeManagerFrame
    for _, frame in ipairs(mgr and mgr.registeredSystemFrames or {}) do
        if frame.system == system and (index == nil or frame.systemIndex == index) then return frame end
    end
end

-- the layout you are on, if it is one of your own (Blizzard's can't be changed)
local function OwnLayout()
    if InCombatLockdown() then return nil, "Leave combat first." end
    if not (C_EditMode and C_EditMode.GetLayouts and C_EditMode.SaveLayouts and Enum and Enum.EditModeSystem) then
        return nil, "Edit Mode layouts can't be changed on this client."
    end
    local info, presetCount = LayoutsForSave()
    if not info then return nil, "Edit Mode's layouts aren't ready yet. Try again in a moment." end
    local layout = info.layouts[info.activeLayout]
    if not layout or info.activeLayout <= presetCount then
        return nil, "Blizzard's own layouts can't be changed. Switch to a layout of your own first: a starter layout will do."
    end
    return info, layout
end

function ns.QuickChange(index, value)
    local change = QUICK[index]
    local info, layout = OwnLayout()
    if not (change and info) then
        if change then ns.Print(layout) end -- the reason, when there is no layout to return
        return false
    end
    local system, setting = Enum.EditModeSystem[change.system], Enum_(change.enum, change.setting)
    local count = 0
    if system ~= nil and setting ~= nil then
        for _, sys in ipairs(layout.systems) do
            if sys.system == system then
                local frame = SystemFrame(system, sys.systemIndex)
                local slider = SliderInfo(system, setting)
                local wanted = value
                if slider and slider.minValue then wanted = math.max(wanted, slider.minValue) end
                if slider and slider.maxValue then wanted = math.min(wanted, slider.maxValue) end
                local encoded = EncodeFromLiveFrame(frame, system, setting, wanted)
                -- only where the frame has this slider and its stored form is known
                for _, s in ipairs(sys.settings) do
                    if s.setting == setting and encoded then
                        s.value = encoded
                        count = count + 1
                    end
                end
            end
        end
    end
    if count == 0 then
        ns.Print("%s can't be set from here on this client. Each frame still has its own slider in Edit Mode.", change.label)
        return false
    end
    C_EditMode.SaveLayouts(info)
    ns.db.layoutAdded = { quick = ("%s set to %d%% on %s, in the layout %s."):format(change.label, value, change.what,
        tostring(layout.layoutName)) }
    Reload()
    return true
end

-------------------------------------------------------------------------------
--  The buttons: beside the layout list on Edit Mode's window. Our own frames,
--  placed over the window; nothing is added to Blizzard's.
-------------------------------------------------------------------------------
StaticPopupDialogs["BETTERBLIZZARDEDITMODE_CONFIRM"] = {
    text = "%s",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, run) run() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- changes made in Edit Mode and not saved yet do not survive the reload
local function Unsaved()
    local mgr = EditModeManagerFrame
    local ok, has = pcall(function() return mgr:HasActiveChanges() end)
    local ours = ns.HasPendingChanges and ns.HasPendingChanges()
    return ((ok and has) or ours) and "\n\nChanges you haven't saved will be lost." or ""
end

local function AskLayout(key)
    local preset = ns.layouts[key]
    local info, why, _, exists = Ready(preset)
    if not info then
        ns.Print(why)
        return
    end
    local text = exists
        and "Put the layout \"%s\" back as it came?\n\nThis replaces your layout of that name. Your other layouts are kept. Your interface will reload."
        or "Add the layout \"%s\" and switch to it?\n\nYour other layouts are kept. Your interface will reload."
    StaticPopup_Show("BETTERBLIZZARDEDITMODE_CONFIRM", text:format(preset.name) .. Unsaved(), nil,
        function() ns.AddStarterLayout(key) end)
end

local function AskQuick(index, value)
    local change = QUICK[index]
    local info, layout = OwnLayout()
    if not info then
        ns.Print(layout)
        return
    end
    local text = ("Set %s to %d%% on %s, in the layout \"%s\"?\n\nYour interface will reload."):format(
        change.label, value, change.what, tostring(layout.layoutName))
    StaticPopup_Show("BETTERBLIZZARDEDITMODE_CONFIRM", text .. Unsaved(), nil,
        function() ns.QuickChange(index, value) end)
end

local function LayoutMenu(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Starter Layouts")
        for _, key in ipairs(ns.layoutOrder) do
            local preset = ns.layouts[key]
            local item = root:CreateButton(("%s  |cff808080%d buttons|r"):format(preset.name, preset.buttons),
                function() AskLayout(key) end)
            item:SetTooltip(function(tooltip)
                GameTooltip_SetTitle(tooltip, preset.name)
                GameTooltip_AddNormalLine(tooltip, preset.description)
            end)
        end
    end)
end

-------------------------------------------------------------------------------
--  This addon's options for the layout you are on, as text: to hand on along
--  with the layout (Edit Mode's own Share text carries Blizzard's settings
--  only). Copying is Ctrl+C out of a box, as an addon cannot write to the
--  clipboard. Pasted options are changes like any other, held until Save.
-------------------------------------------------------------------------------
local function EditBox(dialog) return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox or dialog.EditBox end
local function CloseBox(box) box:GetParent():Hide() end

StaticPopupDialogs["BETTERBLIZZARDEDITMODE_COPY"] = {
    text = "This addon's options on the layout \"%s\". Press Ctrl+C to copy them.\n\nEdit Mode's own Share copies the rest of the layout.",
    button1 = CLOSE or "Close",
    hasEditBox = 1, editBoxWidth = 260, maxLetters = 0,
    OnShow = function(dialog, text)
        local box = EditBox(dialog)
        box:SetMaxLetters(0)
        box:SetText(text or "")
        box:HighlightText()
        box:SetFocus()
    end,
    EditBoxOnEnterPressed = CloseBox,
    EditBoxOnEscapePressed = CloseBox,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function Paste(text)
    local changed, left = ns.ImportExtras(text)
    if not changed then
        ns.Print("That isn't this addon's options text. (A layout itself goes in through Edit Mode's own Import.)")
    elseif changed == 0 then
        ns.Print("This layout already has those options.")
    else
        ns.Print("%d option%s changed. Save in Edit Mode to keep them, or Revert All Changes.", changed, changed == 1 and "" or "s")
    end
    if left and left > 0 then
        ns.Print("%d entr%s in the text this version doesn't know: left out.", left, left == 1 and "y is" or "ies are")
    end
end

StaticPopupDialogs["BETTERBLIZZARDEDITMODE_PASTE"] = {
    text = "Paste this addon's options text (Ctrl+V) to use it on the layout \"%s\".\n\nOptions the text doesn't mention go back to their defaults.",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = 1, editBoxWidth = 260, maxLetters = 0,
    OnShow = function(dialog)
        local box = EditBox(dialog)
        box:SetMaxLetters(0)
        box:SetText("")
        box:SetFocus()
    end,
    OnAccept = function(dialog) Paste(EditBox(dialog):GetText()) end,
    EditBoxOnEnterPressed = function(box)
        Paste(box:GetText())
        CloseBox(box)
    end,
    EditBoxOnEscapePressed = CloseBox,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function ActiveLayoutName()
    local mgr = EditModeManagerFrame
    local ok, info = pcall(function() return mgr:GetActiveLayoutInfo() end)
    return ok and info and info.layoutName or "?"
end

local function QuickMenu(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Quick Changes")
        for index, change in ipairs(QUICK) do
            local sub = root:CreateButton(change.label)
            for _, value in ipairs(change.values) do
                sub:CreateButton(value .. "%", function() AskQuick(index, value) end)
            end
        end
        if ns.ExportExtras and ns.ImportExtras then
            root:CreateDivider()
            root:CreateTitle("This Addon's Options")
            root:CreateButton("Copy As Text", function()
                StaticPopup_Show("BETTERBLIZZARDEDITMODE_COPY", ActiveLayoutName(), nil, ns.ExportExtras())
            end)
            root:CreateButton("Paste From Text", function()
                StaticPopup_Show("BETTERBLIZZARDEDITMODE_PASTE", ActiveLayoutName())
            end)
        end
    end)
end

local function Button(name, text, tip, menu, mgr)
    local button = CreateFrame("Button", name, UIParent, "UIPanelButtonTemplate")
    button:SetText(text)
    button:SetSize(button:GetTextWidth() + 24, 24)
    button:SetFrameStrata(mgr:GetFrameStrata())
    button:SetFrameLevel(mgr:GetFrameLevel() + 10)
    button:SetScript("OnClick", menu)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip_SetTitle(GameTooltip, text)
        GameTooltip_AddNormalLine(GameTooltip, tip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetShown(mgr:IsShown())
    mgr:HookScript("OnShow", function() button:Show() end)
    mgr:HookScript("OnHide", function() button:Hide() end)
    return button
end

ns.OnLogin(function()
    local mgr = EditModeManagerFrame
    local dropdown = mgr and mgr.LayoutDropdown
    if not (dropdown and MenuUtil and MenuUtil.CreateContextMenu) then return end
    local layouts = Button("BetterBlizzardEditModeLayoutsButton", "Starter Layouts",
        "Ready-made layouts to start from. The one you pick is added to your layouts, and you can move anything in it.",
        LayoutMenu, mgr)
    layouts:SetPoint("LEFT", dropdown, "RIGHT", 10, 0)
    local quick = Button("BetterBlizzardEditModeQuickButton", "Quick Changes",
        "One size for every frame of a kind at once, on the layout you are on: unit frames, action buttons, buffs and debuffs. Also: this addon's options as text, to copy or paste.",
        QuickMenu, mgr)
    quick:SetPoint("LEFT", layouts, "RIGHT", 6, 0)
end)
