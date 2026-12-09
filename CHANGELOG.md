# Changelog

## 1.0.1

- Changing an option from a settings window opened inside Edit Mode now waits for Save, like every other
  change made in Edit Mode, instead of saving at once.
- Internal tidy-up: shared helpers for refreshing on a layout change, copying settings and reading the
  active layout. No other change in behaviour.

## 1.0.0

- Fixed: saving from one of Blizzard's own layouts (which makes a new layout) lost the changes you had
  just made to this addon's options. They now go into the new layout.
- Fixed: with only this addon's options changed, switching layouts carried the changes over to the
  layout you switched to, where Save then kept them. They now stay with the layout they were made on:
  a switch drops them, and says so in chat.
- Fixed: the Revert All Changes button now always puts this addon's options back too.
- Fixed: with Blizzard's "Save and Switch", this addon's options could be saved to the layout switched
  to instead of the one they were made on.
- Fixed: a copy made of a layout you were not on started with the options of the layout you were on.
  An imported layout now starts with none.
- A character's own layouts keep this addon's options with that character, so two characters can each
  have a layout of the same name. Existing ones are taken over as they are.
- Quick Changes: Copy As Text and Paste From Text, for this addon's options on the layout you are on,
  to share along with Edit Mode's own layout text.
- `/bbem debug`: lists errors the addon caught, and reports them as they happen.

## 0.10.0

- Edit Mode: a Starter Layouts button beside the layout list, with four ready-made layouts to start
  from: Stacked (36 buttons), Side Bars (60), Party Row (36) and Minimal (24). The one you pick is
  added to your layouts as an ordinary Edit Mode layout.
- Edit Mode: a Quick Changes button next to it sets one size for every frame of a kind on the layout
  you are on: Frame Size, Action Button Size, Buff And Debuff Size.
- Fixed: after saving a change to one of this addon's options, Edit Mode's Save button stayed lit, as
  if it had to be pressed a second time. The same for Revert All Changes and a frame's Revert Changes.

## 0.9.1

- Release notes tidied. No changes to the addon itself.

## 0.9.0

First public version.

- Class-colored health on the player, target and focus frames.
- Compact health and power text (`961 | 100%`).
- Level circle on party portraits.
- Cast bar colored by spell type, cast time under the bar, optional always-on empty bar.
- Tooltips beside the cursor; optional fewer tooltips in combat.
- Edit Mode: more options for the frame you click, in a panel under Blizzard's own settings box, kept
  per layout. Bar Length (player, target, focus): longer health and power bars on Blizzard's own frame
  art. Bar Text (player, target, focus, party): value, percent, both, none or Blizzard's wording. Hide
  Name, Hide Level, and on your own frame Hide Resting Icon and Hide Portrait Damage Numbers.
- Action bars: per bar in Edit Mode, hide macro names, hide keybind text, show only on mouseover, hide
  the gryphons. Button icons turn red when out of range.
- Edit Mode: Bar Length on the classic party frames; hide the minimap's zone name, tracking button,
  zoom buttons, calendar or clock; Timer Text Size on your buffs and debuffs.
- Edit Mode: Horizontal for the classic party frames (side by side, kept in combat), and Show In Raids
  (your own group's frames stay up in a raid).
- Options that belong to a frame are on that frame in Edit Mode, per layout: class-colored health,
  level on party portraits, cast bar colors and time, tooltip position, red out-of-range icons.
- Edit Mode: Show Only On Mouseover with Faded Opacity for action bars, the stance and pet bars, the
  micro menu and the bag bar; Hide for the durability figure and vehicle seat; cast bar height.
- Minimap in Edit Mode: Collect Addon Buttons tucks addon minimap buttons into one slide-out button.
- Unit and party frames in Edit Mode: Class Icon Portrait, Name Size, Hide PvP Icon, Hide Leader Icon,
  Hide Group Number; party Hide Names and Hide Pets.
- Edit Mode: Keybind Text Size on action bars, Tooltip Size, Stack Count Size and Hide Timers on buffs
  and debuffs.
- Edit Mode: a frame's Hide switches are one dropdown of ticks; Hide Glow on the player, target and
  focus frames.
- Edit Mode: XP and reputation bars (Hide, Show Only On Mouseover, Class-Colored Fill); quest tracker
  (Show Only On Mouseover, Opacity In Combat); Buff And Debuff Size on target, focus and party frames;
  talking head Hide; chat Hide Side Buttons.
- Layouts: a renamed layout keeps its options, and a new layout starts with the options of the one
  you were on.
- Edit Mode: Reset Extra Options on each frame; Bar Text, Hide Name and Show Only On Mouseover on the
  pet frame.
- Cast bar in Edit Mode: bar width, spell icon, cast time as remaining or elapsed / total.
- Edit Mode can move error messages, target of target, focus target, loot rolls, alerts, zone
  objectives, totems and the ticket status.