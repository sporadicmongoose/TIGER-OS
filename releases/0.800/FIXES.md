# Fixes in TIGER 0.800

This release covers 0.799 to 0.800.

## 0.800 (22 December) [Kernal 0.2.29]

- **Writing to a HyFS hard drive on a stock 64K Color Computer 2 hung after making a folder, and could empty the whole volume.** TIGER unloaded File Tools while one of its own calls was still running. A HyFS volume written on a 64K machine with 0.793 to 0.799 may be damaged: check it with `tools/hyfs.py check`, or make it again.

## 0.799 (22 December)

No fixes.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
