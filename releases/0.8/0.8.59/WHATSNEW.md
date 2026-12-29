# What's new in TIGER 0.8.59

## 0.8.59 [Kernal 0.2.63] (29 December)

### Added

- **Drawing calls for programs** (`include/draw.inc`): lines, boxes, polygons, circles and arcs, text, small pictures and copies of the screen, by one record that says the color, the line's width, the origin and the area to stay in. The same calls draw on every screen TIGER has.
- **Files by handles** (`include/tty.inc`, `include/file.inc`): open, read, write, seek, close, rename, folders and the rest, named and used as in POSIX, on floppies and HyFS.
- **A clipboard with room for 32K** (docs/clipboard.md), in several kinds at once: Notepad has Cut, Copy and Paste, and TigerSHELL has `clip` and `paste`. It works on the hard drive images of this version; on a drive installed or updated another way a copy says "no room" for now.
- **A window manager for programs,** first part (`include/winlib.inc`): up to 8 windows over one another, brought to the front by a click, moved, maximized and closed. "Window Test" on the test disk shows it. No program of TIGER's uses it yet.

### Changed

**If you use a HyFS hard drive, please update:** moving a folder with an earlier version can damage what is in it (below, Fixed).
- A program that doesn't fit in memory now says so in a box; it went back to the deskTop without a word.
- A Color Computer 3 with 512K has 4K more memory for programs.
- The Math Library no longer stays in memory after its program ends on a stock 64K.

### Known issue

- **File Copy can damage a HyFS drive.** If the drive's free space is in pieces, as after many deletions, a file dragged onto it from another drive can be lost and the drive's map damaged. Don't copy files onto a HyFS drive you want to keep until the disks after 0.8.63 are out; a fresh drive is fine. 0.8.63's Verify Disk finds and repairs the damage.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
