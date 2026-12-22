# What's new in TIGER 0.793

This release covers 0.791 to 0.793.

## 0.793 (22 December) [Kernal 0.2.27]

### Changed

- **The Display Manager is one module:** TigerDraw (how boxes, menus and windows are drawn) and the Display manager's calls for programs (drawing pictures, reading them back, scrolling, filling, full-screen modes, palettes and the vertical blank) now live together, as the design intends. The I/O Library is 1.7K smaller.
- **Full-screen modes are no longer refused on a MOOH or a Color Computer 3.**

## 0.792 (22 December)

### Added

- **User accounts,** on a system that starts from a hard drive, an SD card or DriveWire:
  - At the first start, TIGER asks for your name and makes your account, an admin, with a home folder (USER/your name, with Documents, Pictures and Downloads).
  - With one account TIGER starts straight to the deskTop; with two or more, a sign-in box lists them.
  - **Settings > Users** (the User Manager) adds accounts, makes an account an admin or a standard user, and deletes accounts. At least one admin always stays, and the signed-in account can't be deleted. A deleted account's home folder is kept.
  - Passwords come later.

## 0.791 (22 December)

### Changed

- **The Color Computer 3's colour and wide desks take less of the processor:** their background refresh only converts rows that changed.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
