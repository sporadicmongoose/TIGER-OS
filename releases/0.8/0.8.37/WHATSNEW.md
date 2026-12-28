# What's new in TIGER 0.8.37

## 0.8.37 [Kernal 0.2.46] (27 December)

### Added

- **For programmers: programs in banks.** An ordinary program, its source unchanged, can be divided by a tool so that a small part stays in the 64K and the rest runs from the program's own file, 8K at a time, on every machine. No program on the disks uses it yet.
- **A new Thistle.** Every Thistle disk gets a number of its own when its settings are first saved, and docs/settings.md in its source describes the saved settings for any system.

### Changed

- **Thistle's settings are taken at every start,** not only the first one: printer, sound, joystick or mouse, monitor and the floppy drives. The drives' step rate is not used yet.
- When memory runs out, code that a program in banks isn't using makes room first.
- Wallpaper 5 is on the Extras disk only, no longer on the 360K system disk.
- With 512K, the I/O Library has an 8K block of its own, which leaves programs 6K more memory while it is in use.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
