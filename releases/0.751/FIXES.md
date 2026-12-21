# Fixes in TIGER 0.751

## 0.751 (15 December, Kernal 0.2.16)

- **Floppy controllers that show no index pulses** were taken for an empty drive, so TIGER could not read its system disk and the start-up box had no text. The floppy driver now asks the controller for a track ID instead.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
