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
layout starts with the options of the one it was made from, changes you hadn't saved yet included
(saving from one of Blizzard's own layouts makes a new one this way). A layout shared as an import
string carries only Blizzard's own settings: this addon's options travel as a text of their own, see
Quick Changes below.

Changes belong to the layout you made them on. Edit Mode asks before you switch layouts only when one
of its own settings has changed, so if you switch with nothing but this addon's options unsaved, they
are dropped and a line in chat says so.

## Moving what Edit Mode can't

While Edit Mode is open, a few frames it has no place for get a blue box of their own: error messages,
target of target, focus target, loot rolls, alerts, zone objectives, totems and the ticket status. Drag
a box to move its frame; right-click it to put the frame back where Blizzard has it.

## Starter layouts

Beside the layout list on Edit Mode's window is a **Starter Layouts** button: four ready-made layouts
to start from. The one you pick is added to your layouts as an ordinary Edit Mode layout (your
interface reloads once), so you can move anything in it, rename it or delete it.

| Layout | Action buttons | |
| --- | --- | --- |
| Stacked | 36 | Three bars stacked at the bottom center between the gryphons; you and your target either side of the cast bar, just above. |
| Side Bars | 60 | Stacked, with two more bars down the right edge. |
| Party Row | 36 | Stacked, with your party side by side in the middle, under the cast bar. |
| Minimal | 24 | Two stacked bars, no gryphons; the menu and bags show when you point at them. |

A starter layout places the bars, your frame, your target, the cast bar and the frames around them.
Everything else is at Blizzard's default position and size, whatever your last layout had.

## Quick changes

Next to it, **Quick Changes** sets one size for every frame of a kind on the layout you are on, in one
go: Frame Size (unit frames), Action Button Size, Buff And Debuff Size. Each frame keeps its own
slider in Edit Mode. It works on your own layouts, not Blizzard's two, and reloads once.

The same menu has **Copy As Text** and **Paste From Text** for this addon's options on the layout you
are on. To hand a whole layout to someone, send them Edit Mode's own Share text and this one; they
import the first with Edit Mode's Import and paste the second. Pasted options are changes like any
other: Save keeps them, Revert All Changes puts things back.

## What it does not do

Anything outside Edit Mode: bags, chat, quests, nameplates, meters, keybinds.

## If something looks wrong

`/bbem debug` lists anything the addon tripped over since you logged in, and from then on says so in
chat as it happens (`/bbem debug` again to stop). `/bbem probe` writes notes about this client's frames
to the addon's saved settings for a bug report.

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