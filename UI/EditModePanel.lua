-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - extra options in Edit Mode
--
--  Click a frame in Edit Mode and Blizzard opens its small settings box. For
--  frames we have more options for, our rows appear in that same box, under
--  Blizzard's own settings and above its buttons, built from Blizzard's own
--  slider, checkbox and dropdown. They are saved and reverted by Edit Mode's
--  own Save and Revert buttons, and kept per Edit Mode layout: the game's
--  layout data only takes its own settings, so ours live in the addon's
--  settings under the layout's name and change with it when you switch.
--
--  What is hooked here, and why at those points, follows Blizzard's
--  Blizzard_EditMode/Shared/EditModeManager.lua and EditModeDialogs.lua (the
--  `forever` branch of github.com/Gethe/wow-ui-source). tests/lifecycle.lua
--  plays those functions back in the same order; docs/RELEASE_CHECKLIST.md
--  says what to look at when Blizzard changes them.
-------------------------------------------------------------------------------
local _, ns = ...

-- Option: key, label, kind ("slider" | "check" | "choice"), apply (the ns
-- function that makes it take effect), can (an ns function: does this
-- client's frame support it?), default (what it is until set; a check with
-- none is off). slider: min, max, step, suffix. choice: choices
-- { { value, label } }.
local function Check(key, label, apply, default, can)
    return { key = key, label = label, kind = "check", apply = apply, default = default or false, can = can }
end
local function Slider(key, label, apply, min, max, step, default, can)
    return { key = key, label = label, kind = "slider", apply = apply, min = min, max = max, step = step,
             default = default, suffix = "%", can = can }
end

local BAR_LENGTH = Slider("barLength", "Bar Length", "RefreshBarLength", 100, 160, 5, 100, "CanSetBarLength")
local BAR_TEXT = { key = "barText", label = "Bar Text", kind = "choice", apply = "RefreshFrames", default = "both",
                   choices = { { "both", "Value | Percent" }, { "value", "Value" }, { "percent", "Percent" },
                               { "none", "None" }, { "blizzard", "Blizzard's" } } }
local CLASS_COLOR = Check("classColor", "Class-Colored Health", "RefreshFrames", true)
local CLASS_PORTRAIT = Check("classPortrait", "Class Icon Portrait", "RefreshPortraits")
local NAME_SIZE = Slider("nameSize", "Name Size", "RefreshParts", 80, 160, 10, 100, "HasNameSize")
-- the "Hide ..." switches of a frame are shown together, as one dropdown of ticks
local function Hide(key, label)
    local opt = Check(key, label, "RefreshParts", false, "HasPart")
    opt.group = "Hide"
    return opt
end

local OPTIONS = {
    PlayerFrame = { BAR_LENGTH, BAR_TEXT, CLASS_COLOR, CLASS_PORTRAIT, NAME_SIZE,
                    Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level"),
                    Hide("hidePvP", "Hide PvP Icon"), Hide("hideLeader", "Hide Leader Icon"), Hide("hideGlow", "Hide Glow"),
                    Hide("hideGroup", "Hide Group Number"),
                    Hide("hideRest", "Hide Resting Icon"), Hide("hideHits", "Hide Portrait Damage Numbers") },
    TargetFrame = { BAR_LENGTH, BAR_TEXT, CLASS_COLOR, CLASS_PORTRAIT, NAME_SIZE,
                    Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level"),
                    Hide("hidePvP", "Hide PvP Icon"), Hide("hideLeader", "Hide Leader Icon"), Hide("hideGlow", "Hide Glow") },
    FocusFrame  = { BAR_LENGTH, BAR_TEXT, CLASS_COLOR, CLASS_PORTRAIT, NAME_SIZE,
                    Hide("hideName", "Hide Name"), Hide("hideLevel", "Hide Level"),
                    Hide("hidePvP", "Hide PvP Icon"), Hide("hideLeader", "Hide Leader Icon"), Hide("hideGlow", "Hide Glow") },
    PartyFrame  = { Check("horizontal", "Horizontal", "RefreshPartyRow"),
                    Check("showInRaid", "Show In Raids", "RefreshPartyRow"),
                    BAR_LENGTH, BAR_TEXT, Check("levelBadge", "Level On Portraits", "RefreshFrames", true),
                    CLASS_PORTRAIT, NAME_SIZE, Hide("hideName", "Hide Names"), Hide("hidePets", "Hide Pets") },
    MinimapCluster = { Check("collectButtons", "Collect Addon Buttons", "RefreshMinimapButtons"),
                       Hide("hideZoneText", "Hide Zone Name"), Hide("hideTracking", "Hide Tracking Button"),
                       Hide("hideZoom", "Hide Zoom Buttons"), Hide("hideCalendar", "Hide Calendar"),
                       Hide("hideClock", "Hide Clock") },
    PlayerCastingBarFrame = {
        Slider("barWidth", "Bar Width", "RefreshCastBar", 100, 200, 10, 100),
        Slider("barHeight", "Bar Height", "RefreshCastBar", 100, 200, 10, 100),
        Check("castColors", "Color By Spell Type", "RefreshCastBar", true),
        Check("showIcon", "Show Spell Icon", "RefreshCastBar"),
        { key = "castTime", label = "Cast Time", kind = "choice", apply = "RefreshCastBar", default = "remaining",
          choices = { { "remaining", "Remaining" }, { "total", "Elapsed / Total" } } },
        Check("castTimeBelow", "Cast Time Under Bar", "RefreshCastBar", true),
        Check("alwaysShow", "Always Show", "RefreshCastBar"),
    },
    GameTooltipDefaultContainer = {
        Check("atCursor", "Beside The Cursor", "RefreshTooltips", true),
        Check("combatHide", "Fewer Tooltips In Combat", "RefreshTooltips"),
        Slider("scale", "Tooltip Size", "RefreshTooltips", 80, 150, 10, 100),
    },
}

local TIMER_SIZE = Slider("timerSize", "Timer Text Size", "RefreshAuraTimers", 100, 180, 10, 100, "HasAuraTimers")
local COUNT_SIZE = Slider("countSize", "Stack Count Size", "RefreshAuraTimers", 100, 180, 10, 100, "HasAuraTimers")
local HIDE_TIMERS = Check("hideTimers", "Hide Timers", "RefreshAuraTimers", false, "HasAuraTimers")
OPTIONS.BuffFrame, OPTIONS.DebuffFrame = { TIMER_SIZE, COUNT_SIZE, HIDE_TIMERS }, { TIMER_SIZE, COUNT_SIZE, HIDE_TIMERS }

-- frames that can fade until the mouse is over them (Fade.lua)
local FADE = Check("fadeOut", "Show Only On Mouseover", "RefreshFade")
local FADE_ALPHA = Slider("fadeAlpha", "Faded Opacity", "RefreshFade", 0, 100, 10, 0)
local function Add(name, opt)
    OPTIONS[name] = OPTIONS[name] or {}
    table.insert(OPTIONS[name], opt)
end
Add("PetFrame", BAR_TEXT)
Add("PetFrame", Hide("hideName", "Hide Name"))
for _, name in ipairs(ns.fadeFrames) do
    Add(name, FADE)
    Add(name, FADE_ALPHA)
end
for _, name in ipairs(ns.hideFrames) do Add(name, Check("hide", "Hide", "RefreshFade")) end
for _, name in ipairs(ns.combatFadeFrames) do
    Add(name, Slider("combatAlpha", "Opacity In Combat", "RefreshFade", 0, 100, 10, 100))
end
Add("MainStatusTrackingBarContainer", Check("classFill", "Class-Colored Fill", "RefreshStatusBars"))
Add("TalkingHeadFrame", Check("hide", "Hide", "RefreshTalkingHead"))
Add("ChatFrame1", Check("hideButtons", "Hide Side Buttons", "RefreshParts", false, "HasPart"))
for _, name in ipairs({ "TargetFrame", "FocusFrame", "PartyFrame" }) do
    Add(name, Slider("auraSize", "Buff And Debuff Size", "RefreshAuraSize", 80, 200, 10, 100, "HasAuraSize"))
end

-- every action bar: its buttons too; Action Bar 1 also has the gryphons
for name in pairs(ns.actionBars) do
    local list = OPTIONS[name]
    list[#list + 1] = Check("hideMacroNames", "Hide Macro Names", "RefreshActionBars")
    list[#list + 1] = Check("hideKeybinds", "Hide Keybind Text", "RefreshActionBars")
    list[#list + 1] = Slider("keybindSize", "Keybind Text Size", "RefreshActionBars", 80, 160, 10, 100)
    list[#list + 1] = Check("rangeColor", "Red Icon Out Of Range", "RefreshActionBars", true)
    list[#list + 1] = Check("hideGryphons", "Hide Gryphons", "RefreshActionBars", false, "HasGryphons")
end

local DEFAULTS = {} -- frame name -> key -> default
for name, list in pairs(OPTIONS) do
    DEFAULTS[name] = {}
    for _, opt in ipairs(list) do DEFAULTS[name][opt.key] = opt.default end
end

-------------------------------------------------------------------------------
--  Values, and Edit Mode's own Save / Revert
--
--  A change made while Edit Mode is open is shown at once but only kept in
--  `pending`, exactly like a change to one of Blizzard's settings: Edit
--  Mode's Save button keeps it, "Revert All Changes", the frame's own
--  "Revert Changes" or leaving without saving throws it away.
--
--  Blizzard's buttons are only switched on (and listened to); none of
--  Blizzard's own change-tracking is written to.
--
--  Values are kept under the layout's name. Edit Mode keeps a name to one
--  layout among those a character sees, but two characters can each have a
--  layout of their own with the same name: an account layout's values (and
--  those for Blizzard's own layouts) are in the account's settings, a
--  character layout's in that character's.
-------------------------------------------------------------------------------
local NONE = {} -- stands for "no value" in pending (a mover put back, say)
local pending = {} -- frame name -> key -> value
local pendingFor -- the layout they were made on, while there are any: { name, char }
local carried -- what Revert All just threw away, for a layout made in the same breath: { values, name, at, saving }
local blizzardDirty, dirtyAtExit = false, false -- does Blizzard hold unsaved changes of its own?

local function IsCharacterLayout(info)
    local character = Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character
    return character ~= nil and info.layoutType == character
end

-- the layout Edit Mode is on: its name, and whether it is the character's own
local function Active()
    local mgr = EditModeManagerFrame
    local ok, info = pcall(function() return mgr:GetActiveLayoutInfo() end)
    if not (ok and info and info.layoutName) then return "Default", false end
    return info.layoutName, IsCharacterLayout(info)
end

local function Editing()
    local mgr = EditModeManagerFrame
    return (mgr and mgr:IsShown()) and true or false
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = Copy(v) end
    return c
end

-- every layout's values, the account's or the character's
local function Values(char)
    return char and ns.cdb.layoutValues or ns.db.layoutValues
end

-- one layout's values (nil when it has none). Before character layouts had
-- their values with the character they were with the account's, under the
-- same name: taken over the first time they are asked for.
local function Kept(name, char)
    if not char then return ns.db.layoutValues[name] end
    local own = ns.cdb.layoutValues
    if own[name] == nil and (ns.cdb.schema or 0) < 1 and ns.db.layoutValues[name] ~= nil then
        own[name] = Copy(ns.db.layoutValues[name])
    end
    return own[name]
end

function ns.GetLayoutValue(frame, key)
    local p = pending[frame]
    if p and p[key] ~= nil then
        if p[key] == NONE then return nil end
        return p[key]
    end
    local l = Kept(Active())
    return l and l[frame] and l[frame][key]
end

-- an option's value: what is set for this layout, else the option's default
function ns.GetOption(frame, key)
    local value = ns.GetLayoutValue(frame, key)
    if value == nil then
        local d = DEFAULTS[frame]
        value = d and d[key]
    end
    return value
end

-- kept for the layout given, else for the one Edit Mode is on
local function Store(frame, key, value, name, char)
    if name == nil then name, char = Active() end
    Kept(name, char) -- (an older character layout's values are taken over before one is changed)
    local all = Values(char)
    all[name] = all[name] or {}
    all[name][frame] = all[name][frame] or {}
    all[name][frame][key] = value
end

-- a layout's values, set whole (a starter layout's, as it is added)
function ns.SetLayoutExtras(name, char, values)
    ns.db.layoutValues[name], ns.cdb.layoutValues[name] = nil, nil -- one of this name is replaced, whoever's it was
    Values(char)[name] = Copy(values)
end

-- Save / Revert All on Edit Mode's window, Revert Changes in the frame's box:
-- lit while we hold changes (Blizzard lights them only for its own)
local function LightButtons()
    local mgr, dialog = EditModeManagerFrame, EditModeSystemSettingsDialog
    if not next(pending) then return end
    if mgr then
        if mgr.SaveChangesButton then mgr.SaveChangesButton:SetEnabled(true) end
        if mgr.RevertAllChangesButton then mgr.RevertAllChangesButton:SetEnabled(true) end
    end
    local attached = dialog and dialog.attachedToSystem
    local name = attached and attached.GetName and attached:GetName()
    local revert = dialog and dialog.Buttons and dialog.Buttons.RevertChangesButton
    if revert and name and pending[name] then revert:SetEnabled(true) end
end

-- ...and put out again once our changes are saved or thrown away, unless
-- Blizzard holds changes of its own. (Blizzard sets its buttons while a revert
-- is under way, when ours are still held, so they are lit again for changes
-- that are gone a moment later.)
local function DimButtons()
    local mgr, dialog = EditModeManagerFrame, EditModeSystemSettingsDialog
    if mgr and not next(pending) and not blizzardDirty then
        if mgr.SaveChangesButton then mgr.SaveChangesButton:SetEnabled(false) end
        if mgr.RevertAllChangesButton then mgr.RevertAllChangesButton:SetEnabled(false) end
    end
    local attached = dialog and dialog.attachedToSystem
    local name = attached and attached.GetName and attached:GetName()
    local revert = dialog and dialog.Buttons and dialog.Buttons.RevertChangesButton
    if revert and name and not pending[name] then
        -- back to what Blizzard would show for its own changes to this frame
        local ok, has = pcall(function() return attached:HasActiveChanges() end)
        if ok then revert:SetEnabled(has and true or false) end
    end
end

function ns.SetLayoutValue(frame, key, value)
    if not Editing() then return Store(frame, key, value) end
    if not next(pending) then
        local name, char = Active()
        pendingFor = { name = name, char = char }
    end
    carried = nil -- a new change: what was thrown away before is history
    pending[frame] = pending[frame] or {}
    pending[frame][key] = value == nil and NONE or value
    LightButtons()
end

-- everything that reads these values, drawn again
local APPLY = { "RefreshBarLength", "RefreshFrames", "RefreshParts", "RefreshActionBars", "RefreshCastBar",
                "RefreshAuraTimers", "RefreshPartyRow", "RefreshMovers", "RefreshFade", "RefreshPortraits",
                "RefreshTooltips", "RefreshMinimapButtons", "RefreshStatusBars", "RefreshAuraSize" }
local function ApplyAll()
    for _, fn in ipairs(APPLY) do
        if ns[fn] then ns.Try(fn, ns[fn]) end
    end
end

function ns.HasPendingChanges() return next(pending) ~= nil end

-- held changes kept: for the layout they were made on, whichever Edit Mode is
-- on by now
local function Commit()
    local at = pendingFor or {}
    for frame, keys in pairs(pending) do
        for key, value in pairs(keys) do
            if value == NONE then value = nil end
            Store(frame, key, value, at.name, at.char)
        end
    end
    wipe(pending)
    pendingFor = nil
end

local Redraw -- the panel, defined below: shows the values again
local function Discard(frame)
    if frame then
        if not pending[frame] then return end
        pending[frame] = nil
    else
        if not next(pending) then return end
        wipe(pending)
    end
    if not next(pending) then pendingFor = nil end
    DimButtons()
    ApplyAll()
    Redraw()
end

-------------------------------------------------------------------------------
--  Our values are kept under the layout's name, so they have to follow what
--  happens to layouts in Edit Mode: a renamed layout keeps its values, a new
--  layout starts with the values of the one it was made from (Blizzard starts
--  it as a copy of that one too), a deleted layout's values go. Worked out by
--  comparing the saved layouts' names with the last time we looked.
--
--  Blizzard makes a layout in this order (EditModeManager.lua, MakeNewLayout):
--  revert all changes, then save the new layout, which was copied earlier
--  with the unsaved changes in it. That is what saving from one of Blizzard's
--  own layouts does. So the changes of ours that the revert threw away are
--  kept aside (`carried`) and, if a save follows at once, go into the new
--  layout too.
--
--  (A layout imported from a string carries only Blizzard's settings: ours
--  have their own text, see ExportExtras below.)
-------------------------------------------------------------------------------
local known, lastActive -- saved layouts as last seen: name -> "a" (account) / "c" (character); the layout active then
local copyFrom -- the layout Blizzard's new-layout box was opened for; false for an import (made from none)

local function Layouts()
    local ok, info = pcall(C_EditMode.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then return nil end
    local set = {}
    for _, l in ipairs(info.layouts) do
        if l.layoutName then set[l.layoutName] = IsCharacterLayout(l) and "c" or "a" end
    end
    return set
end

local function SyncLayouts()
    local now = Layouts()
    if not now then return end
    if not known then
        -- first sight: just note the names. The game has told us whose each
        -- layout is, so the character's older ones can all be taken over now.
        for name, kind in pairs(now) do
            if kind == "c" then Kept(name, true) end
        end
        ns.cdb.schema = 1
    else
        local added, removed = {}, {}
        for name in pairs(now) do
            if not known[name] then added[#added + 1] = name end
        end
        for name in pairs(known) do
            if not now[name] then removed[#removed + 1] = name end
        end
        if #added == 1 and #removed == 1 then -- renamed
            local from, to = removed[1], added[1]
            local values = Values(known[from] == "c")[from]
            Values(known[from] == "c")[from] = nil
            Values(now[to] == "c")[to] = values
            if pendingFor and pendingFor.name == from then
                pendingFor = { name = to, char = now[to] == "c" }
            end
        elseif #added == 1 and #removed == 0 then -- new
            local to, from, fromChar = added[1], copyFrom, nil
            if from == nil and lastActive then from, fromChar = lastActive.name, lastActive.char end
            if fromChar == nil then fromChar = from and known[from] == "c" end
            local values = from and Copy(Kept(from, fromChar)) or {}
            if from and carried and carried.name == from and (carried.saving or carried.at == GetTime()) then
                for frame, keys in pairs(carried.values) do
                    values[frame] = values[frame] or {}
                    for key, value in pairs(keys) do
                        if value == NONE then value = nil end
                        values[frame][key] = Copy(value)
                    end
                end
            end
            Values(now[to] == "c")[to] = next(values) and values or nil
            carried = nil
        else -- deleted
            for _, name in ipairs(removed) do Values(known[name] == "c")[name] = nil end
        end
        if #added > 0 then copyFrom = nil end
    end
    known = now
    local name, char = Active()
    lastActive = { name = name, char = char }
end

-- Changes are held for the layout they were made on. Edit Mode only asks
-- before switching layouts when it has changes of its own, so ours can be
-- left behind by a switch: they go, as Blizzard's do when you answer
-- "Switch", and we say so.
local function LeftBehind()
    if not pendingFor then return false end
    local name, char = Active()
    if pendingFor.name == name and pendingFor.char == char then return false end
    wipe(pending)
    pendingFor = nil
    DimButtons()
    ns.Print("You switched layouts with changes to this addon's options not saved: they were dropped.")
    return true
end

-------------------------------------------------------------------------------
--  A layout's values as a line of text, to hand on along with the layout
--  (Edit Mode's own share text has room for Blizzard's settings only).
--
--    !BBEM1!PlayerFrame:barLength=120,classColor=0;UIErrorsFrame:pos=0.0/-140.5
--
--  A switch is 1 or 0, a slider its number, a choice its value, a moved
--  frame's place x/y. Only what differs from the default is written. Reading
--  one takes what it knows and is in range, and leaves the rest out.
-------------------------------------------------------------------------------
local TEXT_MARK = "!BBEM1!"
local OPTION = {} -- frame name -> key -> option
for name, list in pairs(OPTIONS) do
    OPTION[name] = {}
    for _, opt in ipairs(list) do OPTION[name][opt.key] = opt end
end
local POS = { key = "pos", kind = "pos" }
for _, name in ipairs(ns.moverFrames or {}) do
    OPTION[name] = OPTION[name] or {}
    OPTION[name].pos = POS
end

local function Sorted(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
end

local function ToText(opt, value)
    if opt.kind == "check" then return value and "1" or "0" end
    if opt.kind == "slider" then return type(value) == "number" and ("%d"):format(value) or nil end
    if opt.kind == "choice" then return type(value) == "string" and value or nil end
    if opt.kind == "pos" and type(value) == "table" and tonumber(value.x) and tonumber(value.y) then
        return ("%.1f/%.1f"):format(value.x, value.y)
    end
end

local function FromText(opt, raw)
    if opt.kind == "check" then
        if raw == "1" then return true elseif raw == "0" then return false end
    elseif opt.kind == "slider" then
        local n = tonumber(raw)
        if n and n >= opt.min and n <= opt.max then
            return opt.min + math.floor((n - opt.min) / opt.step + 0.5) * opt.step
        end
    elseif opt.kind == "choice" then
        for _, c in ipairs(opt.choices) do
            if c[1] == raw then return raw end
        end
    elseif opt.kind == "pos" then
        local x, y = raw:match("^(%-?[%d%.]+)/(%-?[%d%.]+)$")
        x, y = tonumber(x), tonumber(y)
        if x and y and math.abs(x) <= 10000 and math.abs(y) <= 10000 then return { x = x, y = y } end
    end
end

local function Same(a, b)
    if type(a) == "table" and type(b) == "table" then
        return math.abs(a.x - b.x) < 0.05 and math.abs(a.y - b.y) < 0.05
    end
    return a == b
end

-- the layout you are on, as you see it now (changes not saved yet included)
function ns.ExportExtras()
    local frames = {}
    for _, name in ipairs(Sorted(OPTION)) do
        local parts = {}
        for _, key in ipairs(Sorted(OPTION[name])) do
            local opt, value = OPTION[name][key], ns.GetLayoutValue(name, key)
            if value ~= nil and not Same(value, opt.default) then
                local text = ToText(opt, value)
                if text then parts[#parts + 1] = key .. "=" .. text end
            end
        end
        if #parts > 0 then frames[#frames + 1] = name .. ":" .. table.concat(parts, ",") end
    end
    return TEXT_MARK .. table.concat(frames, ";")
end

-- Reads such a text: frame -> key -> value, and how many entries were left
-- out as unknown or out of range. nil if it is not one of ours.
local function ParseExtras(text)
    if type(text) ~= "string" then return nil end
    text = text:match("^%s*(.-)%s*$")
    if text:sub(1, #TEXT_MARK) ~= TEXT_MARK then return nil end
    local values, left = {}, 0
    for entry in text:sub(#TEXT_MARK + 1):gmatch("[^;]+") do
        local name, rest = entry:match("^%s*([%w_]+):(.*)$")
        if name and OPTION[name] then
            for key, raw in rest:gmatch("([%w_]+)=([^,]*)") do
                local opt = OPTION[name][key]
                local value
                if opt then value = FromText(opt, raw) end
                if value ~= nil then
                    values[name] = values[name] or {}
                    values[name][key] = value
                else
                    left = left + 1
                end
            end
        else
            left = left + 1
        end
    end
    return values, left
end

-- Makes the layout you are on match the text: what the text has is set, every
-- other option goes back to its default. In Edit Mode these are changes like
-- any other, held until Save. Returns how many options changed and how many
-- entries were left out; or nil if the text is not one of ours.
function ns.ImportExtras(text)
    local values, left = ParseExtras(text)
    if not values then return nil end
    local changed = 0
    for name, opts in pairs(OPTION) do
        for key, opt in pairs(opts) do
            local want = values[name] and values[name][key]
            if want ~= nil and Same(want, opt.default) then want = nil end
            local have = ns.GetLayoutValue(name, key)
            if have ~= nil and Same(have, opt.default) then have = nil end
            if not Same(want, have) then
                ns.SetLayoutValue(name, key, want)
                changed = changed + 1
            end
        end
    end
    if changed > 0 then
        ApplyAll()
        Redraw()
    end
    return changed, left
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

-- Several on/off options in one dropdown, each a tick (Blizzard's dropdown
-- lists the ticked ones as its text). row.members is set each time the row is
-- shown: { { key, label, apply } }.
local function BuildMulti(row, opt)
    local dd = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    dd:SetWidth(200)
    dd:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
    if dd.SetDefaultText then dd:SetDefaultText(_G.NONE or "None") end -- (NONE alone is this file's own marker)
    dd:SetupMenu(function(_, root)
        for _, m in ipairs(row.members or {}) do
            root:CreateCheckbox(m.label, function() return ns.GetOption(row.frame, m.key) and true or false end,
                function()
                    ns.SetLayoutValue(row.frame, m.key, not ns.GetOption(row.frame, m.key))
                    ns[m.apply]()
                end)
        end
    end)
    row.Set = function()
        if dd.GenerateMenu then dd:GenerateMenu() end -- redraw the text for this frame's ticks
    end
end

local BUILD = { slider = BuildSlider, check = BuildCheck, choice = BuildChoice, multi = BuildMulti }

-- does this client have Blizzard's dropdown? (found out once, by making one)
local dropdowns
local function HasDropdowns()
    if dropdowns == nil then
        local ok, dd = pcall(CreateFrame, "DropdownButton", nil, UIParent, "WowStyle1DropdownTemplate")
        dropdowns = (ok and dd and dd.SetupMenu) and true or false
        if ok and dd then dd:Hide() end
    end
    return dropdowns
end

-------------------------------------------------------------------------------
--  The rows, inside Blizzard's box
--
--  Our rows sit between Blizzard's settings and its buttons. They are not
--  children of Blizzard's box and Blizzard's layout code never sees them: after
--  each time Blizzard lays its box out, its button block is hung under our rows
--  and the box is made tall enough to hold everything. Only anchors and a
--  height are set (nothing Blizzard reads back in Lua), and Blizzard sets its
--  own again at its next layout, so a frame without options of ours is
--  untouched.
-------------------------------------------------------------------------------
local ROW_H, ROW_GAP = 32, 2 -- as Blizzard's own setting rows
local holder
local rows = {} -- frame name .. key -> row

-- an option's value now: what is set, else its default
local function Current(name, opt)
    return ns.GetOption(name, opt.key)
end

local function Row(name, opt)
    local id = name .. opt.key
    if rows[id] then return rows[id] end
    local row = CreateFrame("Frame", nil, holder)
    row:SetSize(330, ROW_H)
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    row.label:SetPoint("LEFT")
    row.label:SetWidth(100)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(opt.label)
    BUILD[opt.kind](row, opt, function(v)
        if Current(name, opt) == v then return end -- being shown its own value: not a change
        ns.SetLayoutValue(name, opt.key, v)
        ns[opt.apply]()
    end)
    rows[id] = row
    return row
end

-- "Reset Extra Options", under our rows: every option of ours on this frame
-- back to its default (Blizzard's own reset button only puts the frame's
-- position back). Like any other change it is held until Edit Mode's Save.
local resetButton
local function ResetButton()
    if resetButton then return resetButton end
    local ok, b = pcall(CreateFrame, "Button", nil, holder, "EditModeSystemSettingsDialogButtonTemplate")
    if not (ok and b) then
        b = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
        b:SetSize(180, 28)
    end
    b:SetText("Reset Extra Options")
    local function Click()
        for _, opt in ipairs(b.list or {}) do
            for _, o in ipairs(opt.members or { opt }) do
                if ns.GetLayoutValue(b.frame, o.key) ~= nil then ns.SetLayoutValue(b.frame, o.key, nil) end
            end
        end
        ApplyAll()
        Redraw()
    end
    if b.SetOnClickHandler then b:SetOnClickHandler(Click) else b:SetScript("OnClick", Click) end
    resetButton = b
    return b
end

-- Blizzard's buttons under our rows, and the box tall enough. Works from where
-- things are, so running it twice changes nothing.
local function Fit()
    local dialog = EditModeSystemSettingsDialog
    if not (holder and holder:IsShown()) then return end
    local settings, buttons = dialog.Settings, dialog.Buttons
    holder:ClearAllPoints()
    buttons:ClearAllPoints()
    if settings:IsShown() then
        holder:SetPoint("TOPLEFT", settings, "BOTTOMLEFT", 0, -ROW_GAP)
        buttons:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -12)
    else -- a frame with no settings of Blizzard's: ours come straight under the title
        holder:SetPoint("TOP", dialog.Title, "BOTTOM", 0, -12)
        buttons:SetPoint("TOP", holder, "BOTTOM", 0, -12)
    end
    local top, bottom = dialog:GetTop(), buttons:GetBottom()
    if top and bottom then dialog:SetHeight(top - bottom + 20) end -- 20: the box's own bottom margin
end

local function ShowFor(systemFrame)
    local dialog = EditModeSystemSettingsDialog
    if systemFrame ~= dialog.attachedToSystem then return end
    local name = systemFrame and systemFrame.GetName and systemFrame:GetName()
    local shown = 0
    for _, row in pairs(rows) do row:Hide() end
    -- what this frame has, with each group of switches (the "Hide ..." ones)
    -- folded into one dropdown row where the group first appears
    local list, groups = {}, {}
    for _, opt in ipairs(name and OPTIONS[name] or {}) do
        if not opt.can or ns[opt.can](name, opt.key) then
            if opt.group and HasDropdowns() then
                local g = groups[opt.group]
                if not g then
                    g = { kind = "multi", key = "group" .. opt.group, label = opt.group, members = {} }
                    groups[opt.group] = g
                    list[#list + 1] = g
                end
                -- "Hide Name" under a row called Hide is just "Name"
                local label = opt.label:gsub("^" .. opt.group .. " ", "")
                g.members[#g.members + 1] = { key = opt.key, label = label, apply = opt.apply }
            else
                list[#list + 1] = opt
            end
        end
    end
    for _, opt in ipairs(list) do
        local row = Row(name, opt)
        row.frame, row.members = name, opt.members
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -shown * (ROW_H + ROW_GAP))
        row.Set(Current(name, opt))
        row:Show()
        shown = shown + 1
    end
    holder:SetShown(shown > 0)
    if shown > 0 then
        local reset = ResetButton()
        reset.frame, reset.list = name, list
        reset:ClearAllPoints()
        reset:SetPoint("TOPLEFT", 0, -shown * (ROW_H + ROW_GAP) - 4)
        holder:SetSize(330, shown * (ROW_H + ROW_GAP) + 4 + reset:GetHeight())
        Fit()
    end
    LightButtons()
end

function Redraw()
    local dialog = EditModeSystemSettingsDialog
    if holder and dialog and dialog:IsShown() and dialog.attachedToSystem then ShowFor(dialog.attachedToSystem) end
end

-- Blizzard's own question for unsaved changes, word for word and with its
-- three answers, for changes that are only ours (Blizzard asks only about its
-- own). Edit Mode has already closed by the time we can ask, and reopening it
-- from an addon is what breaks action bars in combat, so Cancel keeps the
-- changes as they are - on screen, still unsaved - for the next time Edit Mode
-- is opened. Escape is Cancel, as in Blizzard's.
StaticPopupDialogs["BETTERBLIZZARDEDITMODE_UNSAVED"] = {
    text = HUD_EDIT_MODE_UNSAVED_CHANGES_EXIT_DIALOG_TITLE or "You have unsaved changes. Do you want to save them?",
    button1 = HUD_EDIT_MODE_SAVE_AND_EXIT or "Save and Exit",
    -- drawn left to right as 1, 2, 3: Blizzard's order
    button2 = HUD_EDIT_MODE_EXIT or "Exit",
    button3 = CANCEL or "Cancel",
    OnAccept = function()
        Commit()
        ApplyAll()
    end,
    OnCancel = function() Discard() end, -- the second button
    noCancelOnEscape = true, -- Escape must not count as the second button (Exit)
    -- closed with the changes still held (Cancel, or Escape) and Edit Mode not
    -- open again: say where they stand
    OnHide = function()
        if next(pending) and not Editing() then
            ns.Print("Your changes are still unsaved. Open Edit Mode to save them or carry on.")
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function Hook()
    local dialog, mgr = EditModeSystemSettingsDialog, EditModeManagerFrame
    if not (dialog and mgr) or holder then return end
    if not (dialog.Settings and dialog.Buttons and dialog.Title and type(dialog.UpdateDialog) == "function") then return end
    holder = CreateFrame("Frame", "BetterBlizzardEditModeEditRows", UIParent)
    holder:SetFrameStrata(dialog:GetFrameStrata())
    holder:SetFrameLevel(dialog:GetFrameLevel() + 10)
    holder:Hide()

    hooksecurefunc(dialog, "UpdateDialog", function(_, systemFrame) ShowFor(systemFrame) end)
    if type(dialog.Layout) == "function" then hooksecurefunc(dialog, "Layout", Fit) end
    if type(dialog.UpdateButtons) == "function" then hooksecurefunc(dialog, "UpdateButtons", LightButtons) end
    dialog:HookScript("OnHide", function() holder:Hide() end)

    -- layouts renamed, made, deleted or switched (first sight of them: just
    -- note the names)
    local layouts = CreateFrame("Frame")
    layouts:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    layouts:SetScript("OnEvent", function()
        SyncLayouts()
        if LeftBehind() then
            ApplyAll()
            Redraw()
        end
    end)
    -- which layout a new one is being made from: Blizzard's box for naming it
    -- is opened with that layout, and the import box with none
    local naming = EditModeLayoutDialog
    if naming and type(naming.ShowNewLayoutDialog) == "function" then
        hooksecurefunc(naming, "ShowNewLayoutDialog", function(_, info)
            copyFrom = type(info) == "table" and info.layoutName or nil
        end)
    end
    if type(mgr.ShowImportLayoutDialog) == "function" then
        hooksecurefunc(mgr, "ShowImportLayoutDialog", function() copyFrom = false end)
    end

    -- Edit Mode's own Save. Ours are kept as Blizzard's save starts: the first
    -- thing SaveLayouts does is PrepareSystemsForSave, and nothing else calls
    -- it. Not when "EditMode.SavedLayouts" is announced at its end: Blizzard's
    -- own "Save and Switch" listens to that too and may be told first, and
    -- then Edit Mode is already on another layout.
    local function Saving()
        -- a save straight after a revert is Blizzard making a layout; any
        -- other time, what the revert threw away is gone for good
        if carried then
            if carried.at == GetTime() then carried.saving = true else carried = nil end
        end
        Commit()
    end
    local early = type(mgr.PrepareSystemsForSave) == "function"
    if early then hooksecurefunc(mgr, "PrepareSystemsForSave", Saving) end
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.SavedLayouts", function()
            if not early then Saving() end
            SyncLayouts() -- a save may have made, renamed or deleted a layout
            DimButtons()
            ApplyAll() -- a new layout name may have come with the save
        end, ns)
    end
    for method, fn in pairs({
        -- Blizzard runs this as the first step of making a layout, so what
        -- is thrown away is kept aside for a moment (see SyncLayouts). (And
        -- every time Edit Mode closes, by which point it has marked Edit Mode
        -- inactive: that case is the OnHide below.)
        RevertAllChanges = function(self)
            if self.editModeActive == false then return end
            if pendingFor and next(pending) then
                local values = {}
                for frame, keys in pairs(pending) do
                    values[frame] = {}
                    for key, value in pairs(keys) do values[frame][key] = value end
                end
                carried = { values = values, name = pendingFor.name, at = GetTime() }
            end
            Discard()
        end,
        RevertSystemChanges = function(_, systemFrame)
            local name = systemFrame and systemFrame.GetName and systemFrame:GetName()
            if name then Discard(name) end
        end,
        -- Blizzard just set the buttons for its own changes: note whether it
        -- has any (and whether it still had some as Edit Mode closed), then
        -- light them again for ours
        SetHasActiveChanges = function(self, has)
            if not has and blizzardDirty and self.editModeActive == false then dirtyAtExit = true end
            blizzardDirty = has and true or false
            LightButtons()
        end,
    }) do
        if type(mgr[method]) == "function" then hooksecurefunc(mgr, method, fn) end
    end
    -- The Revert All button itself does not come through the hook above:
    -- Blizzard fixes the button's handler when the window loads
    -- (GenerateClosure(self.RevertAllChanges, self)), so a click runs
    -- Blizzard's function as it was then. Its click is hooked instead.
    local revertAll = mgr.RevertAllChangesButton
    if revertAll and revertAll.HookScript then revertAll:HookScript("OnClick", function() Discard() end) end
    -- Left Edit Mode with changes of ours still unsaved. If Blizzard had
    -- unsaved changes of its own it has already asked, and the answer was not
    -- "save" (that would have saved ours too): put ours back as well. If it
    -- had none, nobody has asked: ask.
    mgr:HookScript("OnHide", function()
        -- hidden for a moment with Edit Mode still on (Blizzard does this while
        -- another window needs the screen): nothing has ended
        if type(mgr.IsEditModeLocked) == "function" and mgr:IsEditModeLocked() then return end
        local asked = blizzardDirty or dirtyAtExit
        blizzardDirty, dirtyAtExit = false, false
        if not next(pending) then return end
        if asked then Discard() else StaticPopup_Show("BETTERBLIZZARDEDITMODE_UNSAVED") end
    end)
    -- back in Edit Mode with the question still up: the changes are simply
    -- still unsaved, as they were
    mgr:HookScript("OnShow", function() StaticPopup_Hide("BETTERBLIZZARDEDITMODE_UNSAVED") end)
end

ns.OnLogin(function()
    Hook()
    if not holder then -- Edit Mode loads later on this client
        local ev = CreateFrame("Frame")
        ev:RegisterEvent("ADDON_LOADED")
        ev:SetScript("OnEvent", function() Hook() end)
    end
end)
