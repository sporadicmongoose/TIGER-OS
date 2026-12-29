# What's new in TIGER 0.8.66

This release covers 0.8.64 to 0.8.66.

## 0.8.66 (29 December)

### Changed

**Please update if you use a MOOH or a Color Computer 3.** Files of more than about 7K that you copied there with an earlier version, by dragging them to another drive or with Disk Copy, are probably damaged, without a message, and Verify Disk can't see it. Copy them again from the originals.

## 0.8.65 [Kernal 0.2.66] (29 December)

### Added

- **A terminal for programs** (`include/tty.inc`): the screen and the keyboard as handles 0, 1 and 2, read and written like files, with line editing and the VT100/ANSI sequences. 64 x 24 characters on a 256-dot screen, on a stock 64K too. No program of TIGER's uses it yet. Not in it: colors, bold, the serial line, programs ended by BREAK.
- **A task bar, first part:** a button for each window, to bring it to the front, minimize it or bring it back. "Task Bar" on the test disk turns it on and off. It shows while a program with windows is in front; a MOOH or a Color Computer 3 is needed.
- Text and numbers can be drawn into pictures in far memory.
- `textTo` (`include/memmap.inc`): PutChar draws to another place than the screen.

### Changed

- A window can have a menu of its own (WN_MENU), and the deskTop's old menu bar no longer stays over a program that has none.

## 0.8.64 (29 December)

### Changed

**If you copy files onto a HyFS drive, please update when you can** (below, Fixed); Verify Disk finds and repairs the damage.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
