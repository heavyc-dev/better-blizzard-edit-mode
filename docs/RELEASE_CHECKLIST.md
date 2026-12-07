# Release checklist

`python tests/run.py` covers what can be checked without the game. This list is the rest: taint,
combat, and whether Blizzard's Edit Mode still does things in the order the addon relies on. Run it on
the Forever client before tagging a release.

## 1. Has Blizzard's Edit Mode changed?

The hooks in `UI/EditModePanel.lua` depend on the order of steps inside a few of Blizzard's functions.
Blizzard's source is mirrored at `github.com/Gethe/wow-ui-source`, branch `forever`.

```
git clone --depth 1 --branch forever https://github.com/Gethe/wow-ui-source   # first time
git -C wow-ui-source pull && git -C wow-ui-source log -3 -- Interface/AddOns/Blizzard_EditMode
```

If `Blizzard_EditMode` changed since the last release, read these in `Shared/EditModeManager.lua` and
`Shared/EditModeDialogs.lua`, and mirror any change in `tests/lifecycle.lua` first:

| Blizzard function | What the addon relies on |
| --- | --- |
| `SaveLayouts` | calls `PrepareSystemsForSave` first (nothing else calls it), then saves, clears its change flags, then announces `EditMode.SavedLayouts` |
| `MakeNewLayout` | calls `RevertAllChanges` first, then `SaveLayouts`, then `C_EditMode.OnLayoutAdded` |
| `RevertAllChanges` | also run by `ExitEditMode`, after `editModeActive` is set to false |
| `OnLoad` | the Save and Revert All buttons get their handlers as `GenerateClosure(self.Method, self)`: a click runs the function as it was at load, not a later hook on it (so the Revert All button's click is hooked, not the method) |
| `SetHasActiveChanges` | the one place the Save and Revert All buttons are switched |
| `OnHide` / `IsEditModeLocked` | a hide while locked is not an exit |
| `EditModeLayoutDialog:ShowNewLayoutDialog(layoutInfo)` | called with the layout a new one is copied from |
| `ShowImportLayoutDialog` | the way in to importing a layout |
| `ValidateLayoutNameFromDialog` | a name is refused if any layout the character sees already has it |

## 2. In the game

Before starting: `/console taintLog 1`, then `/reload`. Afterwards look in `Logs/taint.log` for
`BetterBlizzardEditMode`; there should be no blocked actions. `/bbem debug` at the end should say
nothing has gone wrong.

Saving and reverting (use an option that is easy to see, such as Bar Length on the player frame):

- [ ] On a layout of your own: change one of the addon's options. Save lights. Press Save once: it goes
      out. `/reload`: the option is still set.
- [ ] Change an option, press Revert All Changes: it goes back, both buttons go out.
- [ ] Change an option on two frames, click one, press its Revert Changes: only that frame goes back.
- [ ] On Modern or Classic: change an option, press Save, name the new layout. You are on the new
      layout and the option is set. Switch back to the preset: it is not set there.
- [ ] Same, but cancel the naming box: the change is still there, Save still lit.
- [ ] Change an option, pick another layout from the list: chat says the change was dropped, and the
      other layout shows its own values.
- [ ] Move one of Blizzard's frames and change an option, pick another layout, answer Save and Switch.
      Switch back: both changes were kept on the first layout, and neither shows on the second.
- [ ] Change an option only, close Edit Mode: asked once. Try each answer on separate runs (Save and
      Exit keeps it, Exit drops it, Cancel keeps it unsaved and Save is lit when Edit Mode is reopened).
- [ ] Move one of Blizzard's frames and change an option, close Edit Mode: Blizzard asks, once. Save
      and Exit keeps both.

Layouts:

- [ ] Rename a layout: its options are still set. Copy it (gear, Copy Layout): the copy has them.
      Delete the copy.
- [ ] Make a character-specific layout, set an option, save. Log in on another character: it does not
      see that layout, and its own layouts are as they were.
- [ ] Starter Layouts: add one, reload happens, chat confirms. Quick Changes: set a size, reload
      happens, chat confirms.
- [ ] Quick Changes, Copy As Text: the box holds one line starting `!BBEM1!`. Paste From Text on
      another layout: the options change, Save lights, Save keeps them. Paste something else: chat
      says it is not the addon's text.

Combat (a training dummy will do):

- [ ] In combat, press every action bar button and the pet and stance bars: no "action blocked"
      message.
- [ ] Open and close Edit Mode in combat with an option changed: no blocked action, and the question
      on exit still works.
- [ ] With Horizontal party frames on, join a party and enter combat: the row holds.
- [ ] After a starter layout was added this session (post reload), fight: bars work.

## 3. Release

- [ ] `CHANGELOG.md`: the Unreleased section is named for the version.
- [ ] `python tests/run.py` passes.
- [ ] Tag `vX.Y.Z` and push the tag; the Release workflow builds the zip and uploads it.
- [ ] The GitHub release has the zip; the CurseForge page shows the new file.
