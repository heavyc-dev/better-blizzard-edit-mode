-------------------------------------------------------------------------------
--  Better Blizzard UI - extra options in Edit Mode
--
--  Click a frame in Edit Mode and Blizzard opens its small settings box. For
--  frames we have more options for, a panel in the same style sits flush
--  under that box, with Blizzard's own slider, so the two read as one.
--
--  Blizzard's box is left alone (nothing is added inside it, so nothing of
--  Blizzard's runs through addon code); ours only follows it.
--
--  Values are kept per Edit Mode layout: the game's layout data only takes
--  its own settings, so ours live in the addon's settings under the layout's
--  name and change with it when you switch layouts.
-------------------------------------------------------------------------------
local _, ns = ...

-- frame name -> { { key, label, min, max, step, default, suffix, apply } }
local OPTIONS = {
    PlayerFrame = { { key = "barLength", label = "Bar Length", min = 100, max = 160, step = 5, default = 100,
                      suffix = "%", apply = "RefreshBarLength", can = "CanSetBarLength" } },
    TargetFrame = { { key = "barLength", label = "Bar Length", min = 100, max = 160, step = 5, default = 100,
                      suffix = "%", apply = "RefreshBarLength", can = "CanSetBarLength" } },
}

local function LayoutName()
    local mgr = EditModeManagerFrame
    local ok, info = pcall(function() return mgr:GetActiveLayoutInfo() end)
    return ok and info and info.layoutName or "Default"
end

function ns.GetLayoutValue(frame, key)
    local l = ns.db.layoutValues[LayoutName()]
    return l and l[frame] and l[frame][key]
end

local function SetLayoutValue(frame, key, value)
    local all, name = ns.db.layoutValues, LayoutName()
    all[name] = all[name] or {}
    all[name][frame] = all[name][frame] or {}
    all[name][frame][key] = value
end

local panel
local rows = {}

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

-- Blizzard's own slider (the one Edit Mode uses); a plain one if it's missing
local function Slider(row, opt, onChange)
    local M = MinimalSliderWithSteppersMixin
    local ok, s = pcall(CreateFrame, "Frame", nil, row, "MinimalSliderWithSteppersTemplate")
    if ok and s and s.Init and M and M.Event and M.Label and CreateMinimalSliderFormatter then
        s:SetSize(200, 20)
        local steps = (opt.max - opt.min) / opt.step
        local formatters = { [M.Label.Right] = CreateMinimalSliderFormatter(M.Label.Right,
            function(v) return ("%d%s"):format(v + 0.5, opt.suffix or "") end) }
        row.Set = function(v) s:Init(v, opt.min, opt.max, steps, formatters) end
        row.Set(opt.default)
        s:RegisterCallback(M.Event.OnValueChanged, function(_, v) onChange(v) end, row)
        return s
    end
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
    return s
end

local function Row(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(320, 32)
    row:SetPoint("TOPLEFT", 20, -14 - (i - 1) * 34)
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    row.label:SetPoint("LEFT")
    row.label:SetWidth(100)
    row.label:SetJustifyH("LEFT")
    rows[i] = row
    return row
end

local function ShowFor(systemFrame)
    local dialog = EditModeSystemSettingsDialog
    local name = systemFrame and systemFrame.GetName and systemFrame:GetName()
    local list = name and OPTIONS[name]
    local shown = 0
    for _, row in ipairs(rows) do row:Hide() end
    for _, opt in ipairs(list or {}) do
        if not opt.can or ns[opt.can](name) then
            shown = shown + 1
            local row = Row(shown)
            row.label:SetText(opt.label)
            row.frame, row.opt = name, opt
            if not row.slider then
                row.slider = Slider(row, opt, function(v)
                    local o = row.opt
                    v = math.floor(v / o.step + 0.5) * o.step
                    if ns.GetLayoutValue(row.frame, o.key) == v then return end
                    SetLayoutValue(row.frame, o.key, v)
                    ns[o.apply]()
                end)
                row.slider:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
            end
            row.Set(ns.GetLayoutValue(name, opt.key) or opt.default)
            row:Show()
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
