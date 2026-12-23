# What's new in TIGER 0.8.9

This release covers 0.8.6 to 0.8.9.

## 0.8.9 (23 December) [Kernal 0.2.32]

### Added

- **The hard drive image has every program:** TigerBASIC, Solitaire, Chess, Commander and TigerPAINT joined TigerWRITE and the accessories in Applications.

## 0.8.8 (23 December)

### Added

- **Default programs.** Double-clicking a file that isn't a program or a GEOS document opens it in its default program, chosen by its name's extension: .SNG in Music, .TXT, .ASC, .DOC and .MD in TigerWRITE, .SCR and .PIC in TigerPAINT, .DAF in the DAF Player, .Z3 and .Z5 in Zork (`docs/defaults.md`).

### Changed

- **Music plays the song it was opened for,** with no file box.

## 0.8.7 (23 December)

### Changed

- **The 360K set is split into a System disk and an Applications disk.** The System disk keeps only what TIGER needs to run. Every program and desk accessory (Calculator, Notepad, Minesweeper, Say & Play, Music, Fonts, Tora, TigerSHELL) is on the Applications disk, with the sample song. Open the Applications disk's window and its accessories fill the TIGER menu.

## 0.8.6 (23 December)

### Added

- **TigerSHELL 0.1,** a command shell in a window: dir, cd (folders, drives such as FD1:, paths), type, copy, rename, delete, makedir, run, devices, date, echo, cls, ver, exit, MODE for 32, 40 or 64 columns, with history and TAB to complete names. On the 360K set it's on the Applications disk.
- **The Console,** the text window TigerSHELL runs in, for any program to use (`include/conlib.inc`).

### Changed

- **TigerPaint and TigerWRITE draw through the Display Manager** in place of writing the screen themselves.
- **The Math Library has a 6309 version** that multiplies and divides two to three times faster. It comes onto the disks once TIGER picks it by itself on a 6309.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
