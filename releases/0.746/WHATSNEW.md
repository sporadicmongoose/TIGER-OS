# What's new in TIGER 0.746 (15 December)

- **RAM0, a RAM disk on the CoCoPSG.** Its 512K of static RAM works as a drive named RAM0:. Choose it for a drive in *Settings > Drives*. At start-up TIGER writes an empty volume of 2,034 sectors (about 500K) with a 256K swap file if it finds none. It keeps its contents over a reset but not over power-off.
- **RAM0 is the swap drive,** ahead of any hard drive, because it is the fastest swap there is.
- A RAM disk only ever uses real RAM, never flash and never memory that could itself be swapped out.
- **Fixed in 0.749:** on a stock 64K Color Computer 2 with a large drive driver loaded (an IDE drive as a third drive, or RAM0), the deskTop's window for drive A could open showing "0 files".

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
