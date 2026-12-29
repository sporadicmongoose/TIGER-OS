# What's new in TIGER 0.8.63

This release covers 0.8.60 to 0.8.63.

## 0.8.63 [Kernal 0.2.65] (29 December)

### Added

- **Verify Disk checks and repairs a HyFS drive.** It looks first and writes nothing, says what is wrong, and repairs when you say Yes. Files that no folder names any more go into "Lost Files". **If you moved folders on a HyFS drive with 0.8.58 or earlier, run it once** (Settings, Disk Utilities); a Trash that can't be emptied is such a case. `tools/hyfs.py` has `repair` for images.
- For the SDK: a way to load a module "Terminal" for the terminals to come.

### Changed

- Programs are placed as high in memory as they go, so what is free stays in one piece: larger programs with windows start on a stock 64K.
- When memory is short, the message is "not enough memory" (error 64). Error 3 now always means that the disk is full. A program that tests for 3 after loading a library must test for 64.

### Known issue

- **File Copy can damage a HyFS drive.** If the drive's free space is in pieces, as after many deletions, a file dragged onto it from another drive can be lost and the drive's map damaged. Don't copy files onto a HyFS drive you want to keep until the disks after 0.8.63 are out; a fresh drive is fine. Verify Disk finds and repairs the damage.

## 0.8.62 [Kernal 0.2.64] (29 December)

### Added

- The main loop has a place for a task bar (`barVec`, `barRows` in `include/memmap.inc`). There is no bar yet.

### Changed

- The window manager is smaller: on a stock 64K a program with windows has about 2.8K of near memory now (1.5K in 0.8.60).

## 0.8.61 (29 December)

### Added

- **Pictures in far memory for programs** (`DR_NEWPIC`, `include/draw.inc`): up to 1023 x 255 dots, drawn into with the same calls as the screen and copied to and from it. For a MOOH and a Color Computer 3; a stock 64K answers "no room". "Picture Test" on the test disk shows it.

### Changed

- A stock 64K has a drawing library of its own ("Draw 64K" in System, without pictures), which leaves programs 512 bytes more. If you update by hand, copy it too.

## 0.8.60 (29 December)

### Added

- **Pipes for programs** (`FD_PIPE`, `include/file.inc`): two at a time, 256 bytes each, read and written with the same calls as files.
- **Window manager, second part** (`include/winlib.inc`): windows sized with the pointer, minimized and brought back, panels that close at a press outside them, boxes that hold the button until they are answered. On a stock 64K a program with windows has about 1.5K of near memory left.
- The SDK kit has the headers of the clipboard and the window manager.

### Changed

- **The clipboard makes its own file** on a hard drive that hasn't got it: at the first copy, and on a stock 64K as TIGER starts. (On a stock 64K started from HyFS there is no room for that; the HyFS image of 0.8.59 has the file.)

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
