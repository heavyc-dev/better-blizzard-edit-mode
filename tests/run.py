"""Checks that run without the game (python tests/run.py; needs `pip install lupa`).

1. every Lua file parses
2. the toc lists every Lua file once, and nothing that isn't there
3. the option lists are sound: each option's functions exist, keys are unique
   per frame, defaults are valid
4. the value store behaves: changes made in Edit Mode are held until saved,
   reverting puts them back, and values follow a layout that is renamed,
   copied or deleted
5. the starter layouts are sound: the button count matches the bars a layout
   switches on, its own options exist on the frames it sets them for, and
   every anchor hangs off the screen or a frame the layout places
"""
import glob
import os
import re
import sys

import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOC = os.path.join(ROOT, "BetterBlizzardEditMode.toc")
failures = []


def check(ok, message):
    if not ok:
        failures.append(message)


def read(path):
    return open(path, encoding="utf-8").read().replace("\r\n", "\n")


lua_files = sorted(glob.glob(os.path.join(ROOT, "*", "*.lua")))
lua_files = [f for f in lua_files if os.path.basename(os.path.dirname(f)) != "tests"]
sources = {os.path.relpath(f, ROOT).replace("/", "\\"): read(f) for f in lua_files}

# 1. parse
L = lupa.LuaRuntime()
parse = L.eval("function(s, n) local f, e = (loadstring or load)(s, n) return e end")
for name, text in sources.items():
    err = parse(text, name)
    check(err is None, "does not parse: %s" % err)

# 2. toc
listed = [l.strip() for l in read(TOC).split("\n") if l.strip().endswith(".lua")]
check(len(listed) == len(set(listed)), "toc lists a file twice")
for name in listed:
    check(name in sources, "toc lists a missing file: %s" % name)
for name in sources:
    check(name in listed, "file not in the toc: %s" % name)
icon = re.search(r"## IconTexture: Interface\\AddOns\\BetterBlizzardEditMode\\(.+)", read(TOC))
check(icon and os.path.exists(os.path.join(ROOT, icon.group(1).strip().replace("\\", os.sep))), "toc icon file is missing")

# 3. options
panel = sources["UI\\EditModePanel.lua"]
options_block = panel[panel.index("-- Option: key, label, kind"):panel.index("local DEFAULTS = {}")]
defined = set()
for text in sources.values():
    defined.update(re.findall(r"function ns\.(\w+)", text))
    defined.update(re.findall(r"^ns\.(\w+)\s*=", text, re.M))
    defined.update(re.findall(r"ns\.(\w+), ns\.\w+(?:, ns\.\w+)? =", text))


def frame_list(file, variable):
    """the names in a `local VARIABLE = { "A", "B", ... }` list of a source file"""
    m = re.search(r"local %s = \{(.*?)\}" % variable, sources[file], re.S)
    return re.findall(r'"(\w+)"', m.group(1)) if m else []


bars = re.findall(r"(\w+) = \"\w+Button\"", sources["Frames\\ActionBars.lua"])
status = frame_list("Frames\\Fade.lua", "BARS")
fade = frame_list("Frames\\Fade.lua", "FADE") + status + bars
hide = frame_list("Frames\\Fade.lua", "HIDE") + status
combat = frame_list("Frames\\Fade.lua", "COMBAT")
check(bars and fade and hide and combat, "could not read the frame lists from Frames\\ActionBars.lua / Fade.lua")


def lua_list(names):
    return "{ " + ", ".join('"%s"' % n for n in names) + " }"


stub = "ns = {}\nns.actionBars = {}\nfor _, n in ipairs(%s) do ns.actionBars[n] = true end\n" % lua_list(bars)
stub += "ns.fadeFrames = %s\nns.hideFrames = %s\nns.combatFadeFrames = %s\n" % (lua_list(fade), lua_list(hide), lua_list(combat))
O = lupa.LuaRuntime()
O.execute(stub)
O.execute(options_block + "\nRESULT = OPTIONS")
options = O.globals().RESULT
check(options is not None and len(list(options.keys())) > 10, "the option lists did not load")
for frame in list(options.keys()):
    seen = set()
    for opt in options[frame].values():
        where = "%s / %s" % (frame, opt.label)
        check(opt.key not in seen, "key used twice on a frame: " + where)
        seen.add(opt.key)
        check(opt.apply in defined, "apply function is not defined (ns.%s): %s" % (opt.apply, where))
        check(opt.can is None or opt.can in defined, "can function is not defined (ns.%s): %s" % (opt.can, where))
        check(opt.kind in ("slider", "check", "choice"), "unknown kind: " + where)
        if opt.kind == "slider":
            check(opt.min <= opt.default <= opt.max, "slider default out of range: " + where)
            check((opt.max - opt.min) % opt.step == 0, "slider range is not a whole number of steps: " + where)
        if opt.kind == "choice":
            values = [c[1] for c in opt.choices.values()]
            check(opt.default in values, "choice default is not one of its choices: " + where)
        if opt.kind == "check":
            check(opt.default in (True, False), "check default is not true / false: " + where)

# 5. the starter layouts
LAYOUTS = lupa.LuaRuntime()
LAYOUTS.execute("NS = {}")
LAYOUTS.eval("function(s) return (loadstring or load)(s) end")(sources["Layout\\Layouts.lua"])("", LAYOUTS.globals().NS)
ns_layouts, order = LAYOUTS.globals().NS.layouts, list(LAYOUTS.globals().NS.layoutOrder.values())
check(3 <= len(order) <= 5, "there should be three to five starter layouts")
check(sorted(order) == sorted(ns_layouts.keys()), "layoutOrder and layouts name different layouts")
names = [ns_layouts[k].name for k in order]
check(len(names) == len(set(names)), "two starter layouts share a name")
PLACED = {"UIParent", "PlayerFrame", "PlayerCastingBarFrame", "MinimapCluster", "MicroMenuContainer",
          "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight"}


def anchors(layout):
    for group in (layout.actionBars.bars, layout.unitFrames, layout.systems):
        for cfg in group.values():
            yield cfg.anchor
    for a in layout.endCaps.values():
        yield a


for key in order:
    layout = ns_layouts[key]
    check(re.fullmatch(r"[A-Za-z ]{1,24}", layout.name), "layout name should be plain letters: %s" % layout.name)
    on = [k for k, v in layout.actionBars.enabled.items() if v]
    check(layout.buttons == 12 * (1 + len(on)), "button count does not match the bars switched on: " + layout.name)
    for bar in on:
        placed = bar in layout.actionBars.bars
        check(placed or bar.startswith("RightBar"), "bar switched on but not placed: %s / %s" % (layout.name, bar))
    for bar, cfg in layout.actionBars.bars.items():
        check(layout.actionBars.enabled[bar] is not False, "bar placed but switched off: %s / %s" % (layout.name, bar))
    for a in anchors(layout):
        check(a[2] in PLACED, "anchor hangs off a frame the layout does not place: %s / %s" % (layout.name, a[2]))
        y = a[5]
        if not isinstance(y, (int, float)):
            check(0 < y[1] <= y[2], "a height should not shrink on a taller screen: " + layout.name)
    for frame, values in (layout.extras or {}).items():
        keys = {opt.key: opt for opt in options[frame].values()} if options[frame] is not None else {}
        check(keys, "layout sets options on a frame that has none: %s / %s" % (layout.name, frame))
        for k, v in values.items():
            check(k in keys, "layout sets an option that does not exist: %s / %s.%s" % (layout.name, frame, k))

# 4. the value store
store_block = panel[panel.index("local NONE = {}"):panel.index("local Redraw -- the panel")]
STORE_TEST = r'''
-- a pretend game: one manager window, a list of saved layouts, an active one
local saved, active, editing = { "Mine" }, "Mine", false
ns = { db = { layoutValues = {} } }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local function Button()
    return { on = false, SetEnabled = function(self, on) self.on = on end }
end
EditModeManagerFrame = {
    IsShown = function() return editing end,
    GetActiveLayoutInfo = function() return { layoutName = active } end,
    SaveChangesButton = Button(), RevertAllChangesButton = Button(),
}
C_EditMode = { GetLayouts = function()
    local layouts = {}
    for i, name in ipairs(saved) do layouts[i] = { layoutName = name } end
    return { layouts = layouts }
end }
local DEFAULTS = { PlayerFrame = { classColor = true, barLength = 100 } }
local applied = 0
ns.RefreshFrames = function() applied = applied + 1 end

STORE_BLOCK

local Redraw = function() end
local function Discard(frame)
    if frame then pending[frame] = nil else wipe(pending) end
    ApplyAll()
end
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- defaults, and a change made outside Edit Mode is kept at once
eq(ns.GetOption("PlayerFrame", "classColor"), true, "default")
ns.SetLayoutValue("PlayerFrame", "barLength", 120)
eq(ns.db.layoutValues.Mine.PlayerFrame.barLength, 120, "kept at once outside Edit Mode")

-- in Edit Mode a change is seen but only held
editing = true
ns.SetLayoutValue("PlayerFrame", "barLength", 150)
eq(ns.GetOption("PlayerFrame", "barLength"), 150, "pending value is what is seen")
eq(ns.db.layoutValues.Mine.PlayerFrame.barLength, 120, "pending value is not kept yet")

-- reverting puts it back and redraws
Discard()
eq(ns.GetOption("PlayerFrame", "barLength"), 120, "reverted")
eq(applied > 0, true, "revert redraws")

-- saving keeps it; a value cleared in Edit Mode goes back to the default
ns.SetLayoutValue("PlayerFrame", "barLength", 140)
ns.SetLayoutValue("PlayerFrame", "classColor", false)
Commit()
eq(ns.db.layoutValues.Mine.PlayerFrame.barLength, 140, "saved")
eq(ns.GetOption("PlayerFrame", "classColor"), false, "saved off")
ns.SetLayoutValue("PlayerFrame", "classColor", nil)
eq(ns.GetOption("PlayerFrame", "classColor"), true, "cleared: the default shows while pending")
Commit()
eq(ns.db.layoutValues.Mine.PlayerFrame.classColor, nil, "cleared: nothing kept")

-- one press of Save is enough: Blizzard puts its buttons out while our change
-- is still held (so they are lit again), then tells us it saved
local save = EditModeManagerFrame.SaveChangesButton
ns.SetLayoutValue("PlayerFrame", "barLength", 140)
eq(save.on, true, "Save lit for a change of ours")
save:SetEnabled(false)
LightButtons()
Commit()
DimButtons()
eq(save.on, false, "Save goes out after one save")
eq(EditModeManagerFrame.RevertAllChangesButton.on, false, "Revert All goes out after one save")
-- but not while Blizzard still holds changes of its own
ns.SetLayoutValue("PlayerFrame", "barLength", 140)
blizzardDirty = true
wipe(pending)
DimButtons()
eq(save.on, true, "Save stays lit for Blizzard's own changes")
blizzardDirty = false
editing = false

-- layouts: first sight only notes the names
SyncLayouts()
eq(ns.db.layoutValues.Mine.PlayerFrame.barLength, 140, "first sync changes nothing")
-- renamed
saved, active = { "Renamed" }, "Renamed"
SyncLayouts()
eq(ns.db.layoutValues.Mine, nil, "rename: old name gone")
eq(ns.db.layoutValues.Renamed.PlayerFrame.barLength, 140, "rename: values follow")
-- copied: a new layout starts with the values of the one you were on
saved, active = { "Renamed", "Copy" }, "Copy"
SyncLayouts()
eq(ns.db.layoutValues.Copy.PlayerFrame.barLength, 140, "copy: values copied")
ns.db.layoutValues.Copy.PlayerFrame.barLength = 110
eq(ns.db.layoutValues.Renamed.PlayerFrame.barLength, 140, "copy: its own table")
-- deleted
saved, active = { "Copy" }, "Copy"
SyncLayouts()
eq(ns.db.layoutValues.Renamed, nil, "delete: values go")
eq(ns.db.layoutValues.Copy.PlayerFrame.barLength, 110, "delete: the others stay")
'''
S = lupa.LuaRuntime()
try:
    # the block's own Discard needs the panel; the test supplies a plain one
    block = store_block[:store_block.index("local function Discard(frame)")] if "local function Discard(frame)" in store_block else store_block
    S.execute(STORE_TEST.replace("STORE_BLOCK", block))
except Exception as e:  # noqa: BLE001 - report any Lua failure as a test failure
    failures.append("value store: %s" % e)

if failures:
    print("FAILED (%d)" % len(failures))
    for f in failures:
        print("  -", f)
    sys.exit(1)
print("ok: %d files, %d frames with options" % (len(sources), len(list(options.keys()))))
