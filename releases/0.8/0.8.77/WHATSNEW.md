# What's new in TIGER 0.8.77

This release covers 0.8.75 to 0.8.77.

## 0.8.77 (30 December) [Kernal 0.2.68]

### Added

- **Cut, copy and paste of files** on the deskTop's file menu, on every machine, one file at a time.
- **A stock 64K can copy files onto a HyFS drive.** The copy gets today's date.

### Changed

- **New quick keys on the deskTop,** all with CLEAR: O open, D duplicate, X C V cut, copy and paste, F2 rename, K or DELETE delete, I info, P print, N new folder, W close, E eject.
- **More of the Kernal lives in far memory:** about 1.8K more is free in high memory.
- **Restart TIGER after an update on a hard drive.** The Kernal and the file "Kernal Part 2" must be of the same version.

## 0.8.76 (30 December)

### Added

- **Two screens for programs,** on a Color Computer 3: a program draws on the hidden one and then shows it, so a picture is never seen half drawn (`DM_FULL` with $80 added to B, and `DM_FLIP`; `include/displib.inc`).

### Changed

- **Boing Ball 3** uses it: the ball is no longer torn while it moves. It says that it needs 512K.

## 0.8.75 (30 December)

### Added

- **The desk at 640 x 225 in 4 colors,** on a Color Computer 3 with 512K.
- **Both color screens can be chosen** in Settings > Display: "320, 16 colors" and "640, 4 colors". The screen changes at the next start, and so does going back to another screen.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
