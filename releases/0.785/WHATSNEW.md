# What's new in TIGER 0.785

This release covers 0.781 to 0.785.

## 0.785 (22 December, Kernal 0.2.23)

### Changed

- **Printing needs much less memory.** The printing calls are in a small module of their own, the Print Library (about 7 pages), instead of the whole I/O Library (about 26). A program printing on a 64K Color Computer 2 now has room to do it.

## 0.784 (22 December)

### Added

- **For theme makers:** a theme can be up to 512 bytes and hold 16 shapes. New shapes: a horizontal scroll bar, a slider, a tab, a window's resize grip and a pop-up menu.

### Changed

- Themes made for earlier versions still work.

## 0.783 (22 December)

### Added

- **For theme makers:** themes carry shapes for push buttons, check boxes, radio buttons and vertical scroll bars, ready for the interface to draw them.

## 0.782 (22 December)

### Added

- **HyFS volumes can be written to.** On a hard drive volume in TIGER's own format, folders can be made, files made, written, moved, renamed and deleted, as on any other disk. A new module, HyFS Write, is loaded only while a file operation runs. On a 64K Color Computer 2 it needs about 15 pages of free memory; with less, the operation reports the volume as write-protected.

## 0.781 (21 December)

### Changed

- **HyFS volumes use 256-byte clusters,** so TIGER can soon write to them as well as read them. Volumes made with larger clusters can still be read.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
