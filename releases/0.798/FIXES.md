# Fixes in TIGER 0.798

This release covers 0.794 to 0.798.

## 0.798 (22 December) [Kernal 0.2.28]

- **Full-screen modes on a MOOH and a Color Computer 3:** the Display Manager now loads above the memory window it maps the screen through, so it no longer maps over its own code. On a MOOH the CG3 mode's bottom third showed the old screen; it's drawn right now.

## 0.797 (22 December)

- **Floppy Format's last bytes were overwritten by its own checksum,** which broke the end of the Dragon's track-writing path. The build now warns about any module made that way.

## 0.796 (22 December)

- **The File Selector shows its list on a 64K Color Computer 2 again** (since 0.789 it said "Not enough memory for the list").

## 0.795 (22 December)

No fixes.

## 0.794 (22 December)

No fixes.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
