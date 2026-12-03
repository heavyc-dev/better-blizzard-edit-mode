# Better Blizzard UI

The default World of Warcraft UI, a little better. Blizzard's own frames, with the handful of things
they are missing. Built and tested against the WoW Forever client (Interface 16001). No libraries, no
bundled art.

It works the moment it is installed, and a short setup window gets it the way you want in under a minute.

## What it does

**Unit frames**

- Class-colored health on the player, target and focus frames.
- Compact health and power text: `961 | 100%`.
- That text shows on mouseover and in combat (or always, as an option).
- A level circle on each party member's portrait, colored by how their level compares to yours.

**Cast bar**

- Colored by spell type on Blizzard's own bar art: heals green, channels blue, damage orange, everything
  else gold. Failed and uninterruptible casts keep their usual colors.
- Cast time centered under the bar. Optionally, the empty bar stays on screen between casts.

**Bags**

- One bag window built from Blizzard's own bag art, with a sort button and a Sections view. Items
  click, drag, sell and show tooltips exactly like stock bags.

**Nameplates**

- Two settings the game has but its options panel doesn't show: fade the nameplates you aren't
  targeting, and fade the ones behind walls.

**Tooltips**

- Tooltips beside the cursor instead of in the corner. Optionally, fewer tooltips in combat.

Each of these is one switch in Options > AddOns > Better Blizzard UI (`/bbui`). Game settings a feature
changes are put back when you switch it off.

## More options in Edit Mode

Click a unit frame in Edit Mode and more options appear under Blizzard's own settings for it. They
belong to the layout you are editing.

- **Bar Length** (player, target, focus): longer health and power bars without a taller frame, on
  Blizzard's own frame art.
- **Bar Text** (player, target, focus, party): value, percent, both, none, or Blizzard's own wording.
- **Hide Name**, **Hide Level** (player, target, focus), and on your own frame **Hide Resting Icon** and
  **Hide Portrait Damage Numbers**.
- **Bar Length** on the classic party frames too (one value for all four).
- **Show In Raids** on the classic party frames: your own group's frames stay up when the group is a
  raid.
- **Horizontal** on the classic party frames: the members side by side instead of in a column, kept
  that way in combat.
- On the minimap: hide the zone name, tracking button, zoom buttons, calendar or clock.
- On your buffs and debuffs: **Timer Text Size**.
- On the cast bar: **Bar Width**, **Show Spell Icon**, and **Cast Time** as remaining or elapsed / total.
- On each action bar: **Hide Macro Names**, **Hide Keybind Text**, **Show Only On Mouseover**, and on
  Action Bar 1 **Hide Gryphons**.

## Moving what Edit Mode can't

While Edit Mode is open, a few frames it has no place for get a blue box of their own: error messages,
target of target, focus target, loot rolls, alerts, zone objectives, totems and the ticket status. Drag
a box to move its frame; right-click it to put the frame back where Blizzard has it.

## Setup

The first time you log in, a short setup window opens: pick a layout, then tick what you want. Every
tick takes effect straight away. Close it at any point and the defaults stand; `/bbui setup` opens it
again.

A layout is an ordinary Edit Mode layout named "Better Blizzard UI". You can keep adjusting it in Edit
Mode, and your own layouts stay in Edit Mode's list to switch back to.

The setup window shows a small picture of each one to pick from:

- **Blizzard Modern** and **Blizzard Classic:** Blizzard's own two layouts, untouched.
- **Three stacked bars:** three action bars stacked at the bottom center inside the gryphons, with your
  own and your target's frame either side of the cast bar.
- **Two stacked bars:** the same with two bars.
- **Three stacked + side bars:** three stacked bars plus two more down the right edge.

Picking one reloads the interface once, then setup carries on where it left off.

## What it does not do

Moving and resizing what Edit Mode already moves is Edit Mode's job. Chat, quests, meters, keybinds and
the minimap are not this addon's purpose.

## Tenets

Do one thing. Make it feel native. Then stop.

1. **One purpose.** The addon only does what its name says. Anything off-purpose belongs in a different
   addon or nowhere.
2. **Zero setup.** It works the moment it's installed. Defaults are the product, and settings are the
   exception.
3. **Native first.** Use Blizzard frames and the classic/Forever look. No custom UI unless the default UI
   can't do the job.
4. **No visual noise.** No giant popups, map clutter, or tooltip spam. If players notice it when they
   don't need it, it's too loud.
5. **Every feature has to earn its place.** If it's easy to add, that's a reason to be suspicious of it.
6. **Finished is a feature.** Fix the edge cases, cut dead code, and ship. After that, it only changes
   when the game changes.

## Install

Copy this folder into `Interface\AddOns` as `BetterBlizzardUI`.

## License

MIT. See [LICENSE](LICENSE).

---

*Artificial intelligence tools may have been used to assist with data organization, drafting, or
analysis. Recommendations, conclusions, and advice are reviewed by a qualified professional and should
not be attributed to any automated system. Our firm maintains records in accordance with SEC books and
records requirements. Our firm takes measures to ensure client information is safeguarded.*
