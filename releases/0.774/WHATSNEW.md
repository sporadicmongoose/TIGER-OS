# What's new in TIGER 0.774

This release covers 0.772 to 0.774.

## 0.774 (20 December, Kernal 0.2.19)

### Changed

- **TigerDraw is a module of its own.** The box, menu and dialog drawing engine moved out of the Kernal and loads with the first box, which frees 818 bytes in the Kernal for what comes next. On a 64K Color Computer 2 the first menu after start-up may take a moment longer to open.

## 0.773 (20 December)

### Changed

- **Settings:** the chosen category's highlight covers the whole row.
- **TigerPaint:** ENTER saves in the Save box, and pictures are written as record files.

## 0.772 (20 December)

### Changed

- **Settings > Drives is a list.** Up to four floppy drives, each with its tracks, sides and size, then every other drive by its device name, scrolling when there are more than fit. "Add a drive..." is at the end; a chosen drive's settings appear under the list, with Change kind and Remove for drives that are not floppies. The arrow keys move the choice.
- The note after changing drives speaks of device names, not drive letters.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
