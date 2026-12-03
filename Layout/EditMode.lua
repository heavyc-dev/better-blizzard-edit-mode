-------------------------------------------------------------------------------
--  Better Blizzard UI - layouts
--
--  A layout is an ordinary Edit Mode layout, named "Better Blizzard UI", built
--  from one of the presets in Layouts.lua and made active. Every frame stays
--  the stock Blizzard frame; only the data Edit Mode itself saves is written,
--  so it can be adjusted in Edit Mode afterwards, and your own layouts stay
--  in Edit Mode's layout list to switch back to.
--
--    * start from a copy of Blizzard's "Modern" preset so every system and
--      setting exists with sane values
--    * patch anchors + a few settings
--    * C_EditMode.SaveLayouts(presets + saved layouts) then SetActiveLayout
--    * ReloadUI right after, so Edit Mode picks it up untainted
--  EditModeManagerFrame:ImportLayout is avoided: it errors until Edit Mode has
--  been opened once in the session.
-------------------------------------------------------------------------------
local _, ns = ...

local LAYOUT_NAME = "Better Blizzard UI"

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

local function EditModeOpen()
    local emf = EditModeManagerFrame
    return emf and (emf.editModeActive or emf:IsShown()) or false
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

local function EncodeFromLiveFrame(frameName, system, setting, value)
    local frame = frameName and _G[frameName]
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

local function SetAnchor(sys, a)
    if not sys or not a then return end
    sys.isInDefaultPosition = false
    sys.anchorInfo = {
        point = a[1], relativeTo = a[2], relativePoint = a[3],
        offsetX = a[4], offsetY = a[5],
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

-- which of bars 2-8 a layout switches on (true) or off (false); bars it
-- doesn't mention are left as they are
local BAR_PROXY = {
    Bar2 = "PROXY_SHOW_ACTIONBAR_2", Bar3 = "PROXY_SHOW_ACTIONBAR_3",
    RightBar1 = "PROXY_SHOW_ACTIONBAR_4", RightBar2 = "PROXY_SHOW_ACTIONBAR_5",
    ExtraBar1 = "PROXY_SHOW_ACTIONBAR_6", ExtraBar2 = "PROXY_SHOW_ACTIONBAR_7",
    ExtraBar3 = "PROXY_SHOW_ACTIONBAR_8",
}

local function ShowBars(enabled)
    if not (Settings and Settings.SetValue) then return end
    for key, proxy in pairs(BAR_PROXY) do
        if enabled[key] ~= nil then pcall(Settings.SetValue, proxy, enabled[key]) end
    end
end

-------------------------------------------------------------------------------
--  Apply a layout, then reload. Call it from a click: the reload needs one.
--  Returns false (with a message) when it can't run right now.
-------------------------------------------------------------------------------
function ns.ApplyLayout(key)
    local preset = ns.layouts[key]
    if not preset then return false end
    if InCombatLockdown() then
        ns.Print("Leave combat first, then apply the layout.")
        return false
    end
    if EditModeOpen() then
        ns.Print("Close Edit Mode first.")
        return false
    end
    if not (C_EditMode and C_EditMode.GetLayouts and C_EditMode.SaveLayouts
        and C_EditMode.SetActiveLayout and Enum and Enum.EditModeSystem) then
        ns.Print("Edit Mode isn't available on this client.")
        return false
    end
    local info, presetCount, modern = LayoutsForSave()
    if not info then
        ns.Print("Edit Mode layouts aren't ready yet; try again in a moment.")
        return false
    end

    -- one of Blizzard's own presets: just switch to it
    if preset.blizzard then
        for i = 1, presetCount do
            if info.layouts[i].layoutName == preset.blizzard then
                C_EditMode.SetActiveLayout(i)
                ns.db.layout, ns.db.layoutCheck = key, preset.blizzard
                ReloadUI()
                return true
            end
        end
        ns.Print("This client doesn't have Blizzard's %s layout.", preset.blizzard)
        return false
    end

    wipe(skipped)
    local layout = DeepCopy(modern)
    layout.layoutName = LAYOUT_NAME
    layout.layoutType = Enum.EditModeLayoutType.Account
    ApplyPresetToLayout(layout, modern, preset)

    -- replace any earlier copy of our layout; yours are left as they are
    local layouts = info.layouts
    for i = #layouts, presetCount + 1, -1 do
        if layouts[i].layoutName == LAYOUT_NAME then table.remove(layouts, i) end
    end
    -- keep it grouped with Account layouts (before the first Character layout)
    local slot = #layouts + 1
    for i = presetCount + 1, #layouts do
        if layouts[i].layoutType == Enum.EditModeLayoutType.Character then
            slot = i
            break
        end
    end
    table.insert(layouts, slot, layout)
    info.activeLayout = slot

    C_EditMode.SaveLayouts(info)
    C_EditMode.SetActiveLayout(slot)
    ShowBars(preset.actionBars.enabled)

    ns.db.layout, ns.db.layoutCheck = key, LAYOUT_NAME
    ReloadUI()
    return true
end

-- after that reload: did the game keep it? Say so either way.
ns.OnLogin(function()
    local want = ns.db.layoutCheck
    if not want then return end
    ns.db.layoutCheck = nil
    C_Timer.After(2, function()
        local ok, info = pcall(C_EditMode.GetLayouts)
        local presets = EditModePresetLayoutManager and EditModePresetLayoutManager:GetCopyOfPresetLayouts() or {}
        local active = ok and info and info.activeLayout
        local l = active and (presets[active] or (info.layouts and info.layouts[active - #presets]))
        local name = l and l.layoutName
        local preset = ns.layouts[ns.db.layout]
        if name == want then
            ns.Print("Layout applied: %s. Adjust it any time in Edit Mode.", preset and preset.name or want)
        else
            ns.Print("The layout wasn't kept by the game (active: %s). Try /bbui setup again.", tostring(name))
        end
    end)
end)
