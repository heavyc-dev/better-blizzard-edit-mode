# Better Blizzard UI

The default World of Warcraft UI, a little better. Blizzard's own frames, with the handful of things
they are missing. Built and tested against the WoW Forever client (Interface 16001). No libraries, no
bundled art.

It works the moment it is installed. There is nothing to set up.

## What it does

**Unit frames**

- Class-colored health on the player, target and focus frames.
- Compact health and power text: `961 | 100%`.
- That text shows on mouseover and in combat (or always, as an option).
- A level circle on each party member's portrait, colored by how their level compares to yours.

**Party and raid frames**

- Reminder icons on your own, party and raid frames for buffs you can cast that they are missing, and
  for debuffs you can remove. Click an icon to cast it on that player. They stay clickable in combat.
- Your heal-over-time spells and shields under your own and each party member's frame, with a timer.

Each of these is one switch in Options > AddOns > Better Blizzard UI (`/bbui`). All are on by default.

## What it does not do

Moving and resizing bars and frames is Edit Mode's job, and Edit Mode already does it. Chat, bags,
quests, meters, keybinds and the minimap are not this addon's purpose.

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
