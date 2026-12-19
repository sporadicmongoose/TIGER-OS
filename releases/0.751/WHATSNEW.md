# What's new in TIGER 0.751 (15 December, Kernal 0.2.16)

- Floppy controllers that show no index pulses, as some emulated controllers do, were taken for an empty drive. TIGER could not read its system disk, and the start-up box appeared with no text at all. The floppy driver now asks the controller for a track ID when it sees no pulse, and a disk is present if the controller answers within half a second. On real hardware with no disk nothing answers and nothing changes.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
