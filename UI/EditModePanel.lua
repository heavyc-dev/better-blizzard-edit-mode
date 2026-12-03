-------------------------------------------------------------------------------
--  Better Blizzard UI - extra options in Edit Mode
--
--  Click a frame in Edit Mode and Blizzard opens its small settings box. For
--  frames we have more options for, a panel in the same style sits flush
--  under that box, with Blizzard's own slider, checkbox and dropdown, so the
--  two read as one.
--
--  Blizzard's box is left alone (nothing is added inside it, so nothing of
--  Blizzard's runs through addon code); ours only follows it.
--
--  Values are kept per Edit Mode layout: the game's layout data only takes
--  its own settings, so ours live in the addon's settings under the layout's
--  name and change with it when you switch layouts.
-------------------------------------------------------------------------------
local _, ns = ...

-- Option: key, label, kind ("slider" | "check" | "choice"), apply (the ns
-- function that makes it take effect), can (an ns function: does this
-- client's frame support it?). slider: min, max, step, default, suffix.
-- choice: choices { { value, label } }; no stored value = follow the
-- addon-wide switch.
local BAR_LENGTH = { key = "barLength", label = "Bar Length", kind = "slider", min = 100, max = 160, step = 5,
                     default = 100, suffix = "%", apply = "RefreshBarLength", can = "CanSetBarLength" }
local BAR_TEXT = { key = "barText", label = "Bar Text", kind = "choice", apply = "RefreshFrames", choices = {
    { "both", "Value | Percent" }, { "value", "Value" }, { "percent", "Percent" },
    { "none", "None" }, { "blizzard", "Blizzard's" },
}, default = function() return ns.db.compactText and "both" or "blizzard" end }
local function Hide(key, label)
    return { key = key, label = label, kind = "check", apply = "RefreshParts", can = "HasPart" }
end

local OPTIONS = {
    PlayerFrame = { BAR_LENGTH, BAR_TEXT, Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level"),
                    Hide("hideRest", "Hide Resting Icon"), Hide("hideHits", "Hide Portrait Damage Numbers") },
    TargetFrame = { BAR_LENGTH, BAR_TEXT, Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level") },
    FocusFrame  = { BAR_LENGTH, BAR_TEXT, Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level") },
    PartyFrame  = { { key = "horizontal", label = "Horizontal", kind = "check", apply = "RefreshPartyRow" },
                    { key = "showInRaid", label = "Show In Raids", kind = "check", apply = "RefreshPartyRow" },
                    BAR_LENGTH, BAR_TEXT },
    MinimapCluster = { Hide("hideZoneText", "Hide Zone Name"), Hide("hideTracking", "Hide Tracking Button"),
                       Hide("hideZoom", "Hide Zoom Buttons"), Hide("hideCalendar", "Hide Calendar"),
                       Hide("hideClock", "Hide Clock") },
}
local TIMER_SIZE = { key = "timerSize", label = "Timer Text Size", kind = "slider", min = 100, max = 180, step = 10,
                     default = 100, suffix = "%", apply = "RefreshAuraTimers", can = "HasAuraTimers" }
OPTIONS.BuffFrame, OPTIONS.DebuffFrame = { TIMER_SIZE }, { TIMER_SIZE }

OPTIONS.PlayerCastingBarFrame = {
    { key = "barWidth", label = "Bar Width", kind = "slider", min = 100, max = 200, step = 10, default = 100,
      suffix = "%", apply = "RefreshCastBar" },
    { key = "showIcon", label = "Show Spell Icon", kind = "check", apply = "RefreshCastBar" },
    { key = "castTime", label = "Cast Time", kind = "choice", apply = "RefreshCastBar", default = "remaining",
      choices = { { "remaining", "Remaining" }, { "total", "Elapsed / Total" } } },
}

-- every action bar; Action Bar 1 also has the gryphons
local function Check(key, label, can)
    return { key = key, label = label, kind = "check", apply = "RefreshActionBars", can = can }
end
for name in pairs(ns.actionBars) do
    OPTIONS[name] = { Check("hideMacroNames", "Hide Macro Names"), Check("hideKeybinds", "Hide Keybind Text"),
                      Check("fadeOut", "Show Only On Mouseover"), Check("hideGryphons", "Hide Gryphons", "HasGryphons") }
end

local function LayoutName()
    local mgr = EditModeManagerFrame
    local ok, info = pcall(function() return mgr:GetActiveLayoutInfo() end)
    return ok and info and info.layoutName or "Default"
end

function ns.GetLayoutValue(frame, key)
    local l = ns.db.layoutValues[LayoutName()]
    return l and l[frame] and l[frame][key]
end

function ns.SetLayoutValue(frame, key, value)
    local all, name = ns.db.layoutValues, LayoutName()
    all[name] = all[name] or {}
    all[name][frame] = all[name][frame] or {}
    all[name][frame][key] = value
end

local panel
local rows = {} -- frame name .. key -> row

local function Border(f)
    local ok, border = pcall(CreateFrame, "Frame", nil, f, "DialogBorderTranslucentTemplate")
    if ok and border then
        border:SetAllPoints()
        return
    end
    Mixin(f, BackdropTemplateMixin or {})
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
            insets = { left = 6, right = 6, top = 6, bottom = 6 },
        })
        f:SetBackdropColor(0, 0, 0, 0.8)
    end
end

-------------------------------------------------------------------------------
--  Controls. Each builder gives the row a Set(value) and calls onChange(value)
--  when the player changes it.
-------------------------------------------------------------------------------
-- Blizzard's own slider (the one Edit Mode uses); a plain one if it's missing
local function BuildSlider(row, opt, onChange)
    local M = MinimalSliderWithSteppersMixin
    local ok, s = pcall(CreateFrame, "Frame", nil, row, "MinimalSliderWithSteppersTemplate")
    if ok and s and s.Init and M and M.Event and M.Label and CreateMinimalSliderFormatter then
        s:SetSize(200, 20)
        local steps = (opt.max - opt.min) / opt.step
        local formatters = { [M.Label.Right] = CreateMinimalSliderFormatter(M.Label.Right,
            function(v) return ("%d%s"):format(v + 0.5, opt.suffix or "") end) }
        row.Set = function(v) s:Init(v, opt.min, opt.max, steps, formatters) end
        row.Set(opt.default)
        s:RegisterCallback(M.Event.OnValueChanged, function(_, v)
            onChange(math.floor(v / opt.step + 0.5) * opt.step)
        end, row)
    else
        s = CreateFrame("Slider", nil, row, "UISliderTemplate")
        s:SetSize(170, 16)
        s:SetMinMaxValues(opt.min, opt.max)
        s:SetValueStep(opt.step)
        s:SetObeyStepOnDrag(true)
        local value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        value:SetPoint("LEFT", s, "RIGHT", 6, 0)
        row.Set = function(v)
            s:SetValue(v)
            value:SetText(("%d%s"):format(v, opt.suffix or ""))
        end
        s:SetScript("OnValueChanged", function(_, v, user)
            value:SetText(("%d%s"):format(v, opt.suffix or ""))
            if user then onChange(v) end
        end)
    end
    s:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
end

local function BuildCheck(row, _, onChange)
    local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    cb:SetSize(28, 28)
    cb:SetPoint("LEFT", -4, 0)
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    row.label:SetWidth(280)
    cb:SetScript("OnClick", function(self) onChange(self:GetChecked() and true or false) end)
    row.Set = function(v) cb:SetChecked(v and true or false) end
end

-- Blizzard's dropdown; a button that steps through the choices if it's missing
local function BuildChoice(row, opt, onChange)
    local current
    local function LabelOf(value)
        for _, c in ipairs(opt.choices) do
            if c[1] == value then return c[2] end
        end
    end
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetWidth(200)
        dd:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
        dd:SetupMenu(function(_, root)
            for _, c in ipairs(opt.choices) do
                root:CreateRadio(c[2], function() return current == c[1] end, function()
                    current = c[1]
                    onChange(c[1])
                end)
            end
        end)
        row.Set = function(v)
            current = v
            if dd.GenerateMenu then dd:GenerateMenu() end -- redraw the shown choice
        end
        return
    end
    local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    b:SetSize(200, 22)
    b:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
    b:SetScript("OnClick", function()
        local nextIndex = 1
        for i, c in ipairs(opt.choices) do
            if c[1] == current then nextIndex = i % #opt.choices + 1 end
        end
        current = opt.choices[nextIndex][1]
        b:SetText(LabelOf(current))
        onChange(current)
    end)
    row.Set = function(v)
        current = v
        b:SetText(LabelOf(v) or "")
    end
end

local BUILD = { slider = BuildSlider, check = BuildCheck, choice = BuildChoice }

local function Row(name, opt)
    local id = name .. opt.key
    if rows[id] then return rows[id] end
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(330, 32)
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    row.label:SetPoint("LEFT")
    row.label:SetWidth(100)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(opt.label)
    BUILD[opt.kind](row, opt, function(v)
        if ns.GetLayoutValue(name, opt.key) == v then return end
        ns.SetLayoutValue(name, opt.key, v)
        ns[opt.apply]()
    end)
    rows[id] = row
    return row
end

local function ShowFor(systemFrame)
    local dialog = EditModeSystemSettingsDialog
    local name = systemFrame and systemFrame.GetName and systemFrame:GetName()
    local shown = 0
    for _, row in pairs(rows) do row:Hide() end
    for _, opt in ipairs(name and OPTIONS[name] or {}) do
        if not opt.can or ns[opt.can](name, opt.key) then
            local row = Row(name, opt)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 24, -14 - shown * 34)
            local value = ns.GetLayoutValue(name, opt.key)
            if value == nil then
                value = opt.default
                if type(value) == "function" then value = value() end
            end
            row.Set(value)
            row:Show()
            shown = shown + 1
        end
    end
    if shown == 0 or not (dialog and dialog:IsShown()) then
        panel:Hide()
        return
    end
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", dialog, "BOTTOMLEFT", 0, 8) -- tucked under Blizzard's box
    panel:SetPoint("TOPRIGHT", dialog, "BOTTOMRIGHT", 0, 8)
    panel:SetHeight(28 + shown * 34)
    panel:Show()
end

local function Hook()
    local dialog = EditModeSystemSettingsDialog
    if not dialog or panel then return end
    panel = CreateFrame("Frame", "BetterBlizzardUIEditPanel", UIParent)
    panel:SetFrameStrata(dialog:GetFrameStrata())
    panel:SetFrameLevel(dialog:GetFrameLevel())
    panel:EnableMouse(true)
    panel:Hide()
    Border(panel)
    for _, method in ipairs({ "AttachToSystemFrame", "UpdateDialog" }) do
        if type(dialog[method]) == "function" then
            hooksecurefunc(dialog, method, function(_, systemFrame) ShowFor(systemFrame) end)
        end
    end
    dialog:HookScript("OnHide", function() panel:Hide() end)
end

ns.OnLogin(function()
    Hook()
    if not panel then -- Edit Mode loads later on this client
        local ev = CreateFrame("Frame")
        ev:RegisterEvent("ADDON_LOADED")
        ev:SetScript("OnEvent", function() Hook() end)
    end
end)
