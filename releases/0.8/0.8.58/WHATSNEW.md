# What's new in TIGER 0.8.58

This release covers 0.8.55 to 0.8.58.

## 0.8.58 [Kernal 0.2.59] (29 December)

### Added

- **The Kernal is in two parts** (docs/kernal-parts.md). Dialog boxes, folders and record files are in "Kernal Part 2" in System, outside the 64K, and come in when they are called. No call has changed. This file and the Kernal belong together: copy both when you update by hand.
- Scrolling for programs works with documents of up to 16MB: places are 24 bits.

### Changed

- The 320 x 225 test build draws faster.
- DM_COLOR answers a value it doesn't know with an error instead of drawing something else.
- LNCHHD.DSK, the launch disk for a hard drive, is a 720K disk now.
- A stock 64K started from a floppy has 2K less memory for programs. Hard drives are not affected.

## 0.8.57 [Kernal 0.2.58] (28 December)

### Added

- **Scrolling for any program** (docs/scrolling.md): by line, page or to the ends, a line made visible, a part of the screen, and the scroll bar's numbers. The program gives one drawing routine. TigerSHELL uses it.
- System fonts drawn for screens 320 and 640 dots wide. Nothing uses them yet.

### Changed

- The 156K TIGER disks are gone from the build. TIGER still reads 35-track disks.

## 0.8.56 [Kernal 0.2.58] (28 December)

### Changed

- **A Color Computer 3 keeps its full speed with the Speech/Sound Cartridge.** Music and speech sound as before. A real, unmodified cartridge may be faint at that speed; it hasn't been tried on one.

## 0.8.55 [Kernal 0.2.58] (28 December)

### Added

- DM_COLOR draws text in a color too, with a color or nothing behind it.

### Changed

- Four of the 16 colors' looks: dark grey and light red in dots, green and yellow on a composite monitor.
- The driver standard: no driver changes the computer's speed.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
