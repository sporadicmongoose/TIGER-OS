# What's new in TIGER 0.8.84

This release covers 0.8.83 to 0.8.84.

## 0.8.84 (30 December) [Kernal 0.2.71]

### Added

- **The task bar is the default** on a MOOH and a Color Computer 3 with 512K that start from a hard drive or an SD card. The emblem opens the start menu, each open folder has a button, and the clock is at the right. **The menus are in the windows** and there is no menu bar at the top. A 64K machine and the floppies have the menu bar, as before.
- **Ten commands for TigerSHELL:** cut, tr, uniq, cal, od, cmp, diff, find, du and man. `man ls` shows a page about ls.
- **Settings > Sound has a page for each sound device,** with only the settings it has.

### Changed

- **The User folder is for accounts alone:** samples are in System/Examples now, and the Boing Balls' data in System/Libraries. A drive that is updated keeps the old copies in User; you can delete them.
- The manual covers 0.8.82.

## 0.8.83 (30 December)

### Added

- **For the system: task bar or menu bar is a setting now,** kept with your other settings, with a default by machine. The page for it in Settings and the deskTop above the task bar come next; until then the deskTop has its menu bar.
- **For driver writers: a graphics card can take over drawing calls** from programs that were never made for it (`docs/drivers.md`, "A graphics card"). "Card Test" on the test disk shows it with a card that isn't there: Boing Ball 3, unchanged, has a blue ball.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
