# What's new in TIGER 0.8.43

This release covers 0.8.41 to 0.8.43.

## 0.8.43 (28 December)

### Added

- **TIGERHY.VHD,** a ready hard drive image in HyFS, in the hard drive set. THISTLE.DSK starts it.
- Settings says "Set in Thistle" on the Joystick, Sound, Printer and Monitor pages when Thistle gave the value. Change it there and TIGER keeps yours.

### Changed

- **Color Computer 3: its own screens redraw two to three times as fast,** and background tasks no longer hold up the pointer and windows.
- **Color Computer 3: a song in the background takes 30% of the processor;** it was 50%. Without a hard drive there is no background sound.

## 0.8.42 [Kernal 0.2.50] (28 December)

### Added

- **A HyFS hard drive runs TIGER on a Color Computer 3 with 128K.** Until now it needed 512K.
- **For programmers:** a program in banks can be divided by a measured profile (`apps/NAME.prof`), so code that works together stays together.

### Changed

- **The deskTop runs from 24-bit memory,** the File Manager in it. It takes 5.75K of the 64K where the two took 17K, so it stays in memory beside more programs, and windows open and come forward faster on a 64K Color Computer 2.

## 0.8.41 [Kernal 0.2.49] (27 December)

### Added

- TIGER starts by itself from a HyFS hard drive, through Thistle. Until now a HyFS drive needed a launch disk.

### Changed

- Hard drives are faster: finding a sector near the end of a large drive took up to 60 ms longer than it needed. Moving a file on a 64K Color Computer 2 takes about 5 seconds instead of 14.
- HyFS checks its records four times as fast.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
