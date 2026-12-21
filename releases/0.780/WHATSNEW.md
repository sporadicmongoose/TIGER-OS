# What's new in TIGER 0.780

This release covers 0.778 to 0.780.

## 0.780 (21 December, Kernal 0.2.22)

### Changed

- **TIGER's own file system is renamed HyFS, the Hybrid File System** (it was RIBF). Its module is called "HyFS", and a volume is marked "HyFS" at its start. No released disk used the old mark.

## 0.779 (21 December)

### Added

- **For programmers:** TigerDraw scripts take four values from the caller (P0 to P3), so one script can draw a button as wide as its label, a scroll bar's thumb in its place, or a check box on or off. New commands: TD_MEASURE (a label's width), TD_PARAM, TD_PADD and TD_IFP.

## 0.778 (20 December, Kernal 0.2.21)

### Added

- **For video drivers:** the Kernal reports every row of the screen it changes, through a hook a video driver can take over. This prepares the four-colour desktop on the Color Computer 3.

### Changed

- Some of the Kernal's messages moved to make room. You will notice nothing.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
