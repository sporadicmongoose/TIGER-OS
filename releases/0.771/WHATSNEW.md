# What's new in TIGER 0.771

This release covers 0.767 to 0.771.

## 0.771 (20 December)

### Changed

- **The folder line leaves out the volume's name,** which is already the window's title: it reads HD0:/USER/PETE, and HD0:/ at the top.

## 0.770 (20 December)

### Changed

- **The clock is an object of its own on the menu bar.** It sits at the bar's right end on any screen width and, when there is room, shows the date, the time and AM or PM, as GEOS does. A theme may leave it out.

## 0.769 (20 December)

### Added

- **For programmers on the Color Computer 3:** the video driver draws, fills, scrolls and flips screens for the Display manager, sets the palette, and offers two screens for smooth animation. The RG6 screen can be shown full screen in its artifact colours on the GIME, and a composite monitor gets the right colours.

### Changed

- **Solitaire** draws only through the Display manager.

## 0.768 (20 December)

### Added

- **Full-screen graphics for programs,** through the Display manager: a program asks for a mode, draws in it, and returns to the desktop. The modes on offer are listed, with waiting for the frame and setting colours. Full screen works on a stock Color Computer 2 for now.

## 0.767 (19 December)

### Added

- **The Display manager's drawing calls for programs:** copy a picture to the screen (plain, black only or through a mask, at any position, cut at the edges), read part of the screen back, scroll an area and fill it with a pattern. Programs no longer need to touch screen memory.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
