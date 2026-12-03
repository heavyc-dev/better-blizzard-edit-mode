<p align="center"><img src="media/BetterBlizzardEditMode_logo_512.png" width="160" alt="Better Blizzard Edit Mode logo"></p>

# Better Blizzard Edit Mode

More options in Edit Mode, for Blizzard's own frames. Built and tested against the WoW Forever client
(Interface 16001). No libraries, no bundled art.

There is nothing to set up and no options panel. Open Edit Mode, click a frame, and its extra options
are in its settings box, under Blizzard's own. They belong to the layout you are editing, and Edit
Mode's own Save and Revert buttons save and revert them.

## The options

**Player, target and focus frames**

- **Bar Length**: longer health and power bars without a taller frame, on Blizzard's own frame art.
- **Bar Text**: value, percent, both, none, or Blizzard's own wording.
- **Class-Colored Health**, **Class Icon Portrait**, **Name Size**.
- Hide the name, level, PvP icon or leader icon; on your own frame also the group number, the resting
  icon and the damage numbers on your portrait.

**Party frames** (the classic ones)

- **Horizontal**: the members side by side instead of in a column, kept that way in combat.
- **Show In Raids**: your own group's frames stay up when the group is a raid.
- **Bar Length**, **Bar Text**, **Class Icon Portrait**, **Name Size**, **Level On Portraits**,
  **Hide Names**, **Hide Pets**.

**Action bars, stance bar, pet bar, micro menu, bag bar**

- **Show Only On Mouseover**, with **Faded Opacity** for how visible it stays the rest of the time.
- On action bars: hide macro names, hide keybind text, keybind text size, red icon when out of range;
  on Action Bar 1, hide the gryphons.

**Cast bar**

- **Bar Width**, **Bar Height**, **Show Spell Icon**, **Color By Spell Type**, **Cast Time** as
  remaining or elapsed / total, **Cast Time Under Bar**, **Always Show**.

**Minimap**

- **Collect Addon Buttons**: addon minimap buttons tucked into one slide-out button.
- Hide the zone name, tracking button, zoom buttons, calendar or clock.

**Buffs and debuffs, tooltip, small frames**

- Buffs and debuffs: **Timer Text Size**, **Stack Count Size**, **Hide Timers**.
- Tooltip: **Beside The Cursor**, **Fewer Tooltips In Combat**, **Tooltip Size**.
- Pet frame: **Bar Text**, **Hide Name**, **Show Only On Mouseover**.
- XP and reputation bars: **Hide**, **Show Only On Mouseover**, **Class-Colored Fill**.
- Quest tracker: **Show Only On Mouseover**, **Opacity In Combat**.
- Chat: **Hide Side Buttons**. Talking head, durability figure and vehicle seat: **Hide**.

Every frame's box also has **Reset Extra Options**. A renamed layout keeps its options, and a new
layout starts with the options of the one you were on; a layout shared as an import string carries
only Blizzard's own settings.

## Moving what Edit Mode can't

While Edit Mode is open, a few frames it has no place for get a blue box of their own: error messages,
target of target, focus target, loot rolls, alerts, zone objectives, totems and the ticket status. Drag
a box to move its frame; right-click it to put the frame back where Blizzard has it.

## What it does not do

Anything outside Edit Mode: bags, chat, quests, nameplates, meters, keybinds.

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

Copy this folder into `Interface\AddOns` as `BetterBlizzardEditMode`.

## License

MIT. See [LICENSE](LICENSE).

---

*Artificial intelligence tools may have been used to assist with data organization, drafting, or
analysis. Recommendations, conclusions, and advice are reviewed by a qualified professional and should
not be attributed to any automated system. Our firm maintains records in accordance with SEC books and
records requirements. Our firm takes measures to ensure client information is safeguarded.*
