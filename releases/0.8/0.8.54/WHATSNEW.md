# What's new in TIGER 0.8.54

This release covers 0.8.50 to 0.8.54.

## 0.8.54 [Kernal 0.2.58] (28 December)

### Added

- **The TIGER menu has TIGER OS up its side.**
- **16 colors by number,** EGA's, with TIGER's orange for brown. DM_COLOR draws an area or a line in a color, or as what it is (selected, unavailable, shadow), on any screen: in color where there are 16, in dots where there are 2.

### Changed

- **Faster hard drives:** reading a sector takes a quarter less time on IDE and a third less on the MOOH's SD card; writing to the SD card takes two fifths less.
- The I/O Library leaves memory when nobody uses it and room is short.

## 0.8.53 [Kernal 0.2.57] (28 December)

### Changed

- **The Display Manager draws on any screen,** through the screen's driver. It no longer knows a screen's address, size or colours. For programs nothing changes.
- Settings > Memory and the User Manager run from far memory.

## 0.8.52 [Kernal 0.2.57] (28 December)

### Added

- **The deskTop on the Color Computer 3's own 320 x 225 screen,** drawn straight on it in 16 colours' worth of screen, black and white so far. Only in a test build (`make FULL320=1`) and with 512K; ordinary disks start as before. A full-screen mode and back works. The Display Manager's windows came in 0.8.53.

### Changed

- HyFS: 32 sectors of temporary space instead of 16, so the whole picture under a window goes to the drive.
- Set Up runs from far memory.

## 0.8.51 [Kernal 0.2.56] (28 December)

### Added

- **The driver framework** (docs/driver-standard.md): a driver is two parts, a small one that talks to the hardware and a full one in far memory with its settings, its features, its name and its picture. They find each other by name.
- Drivers are classed by what their hardware does (Display, Input, Storage, Printer, Serial, Sound, Clock, Memory, Network, Expansion, Other) and by how it is connected.

### Changed

- The video driver is the first made this way. Settings > Display shows what the driver of this machine's screen passes to it, and nothing else.
- For programs: VidSettings, VidModes and DM_MODES copy their list into a buffer of the caller's (X, its size in D).

## 0.8.50 [Kernal 0.2.56] (28 December)

### Changed

- **HyFS on a 64K machine:** the picture under a big window is kept on the drive, not in the program's memory. It used to take up to 3.25K from the program, or was lost.
- A screen's driver can take over the Kernal's drawing. Nothing looks different yet; it is the second step to a Color Computer 3's larger screens.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
