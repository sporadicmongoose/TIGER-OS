# What's new in TIGER 0.790

## 0.790 (22 December) [Kernal 0.2.26]

### Added

- **Two sharper desks on the Color Computer 3:** Settings > Display > Screen offers 640 x 225 and 320 x 225, shown in the GIME's own modes.
- **A Color Computer 3 with a 6309** copies screen rows several times faster, and Scheduler 3 keeps the 6309's extra register across task switches.
- **TIGER records which machine it runs on and what it can do** (memory mapping, GIME video, fast clock and so on), so programs and drivers can ask for a feature rather than a machine.

### Changed

- **Background tasks on a Color Computer 3 no longer slow the deskTop to half speed.** Scheduler 3 shares one time budget between its tasks and switches a task out as soon as a system call it was in returns.
- **TigerPaint, TigerBASIC and Zork update at once on the colour desks.**

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
