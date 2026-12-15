# What's new in TIGER 0.748 (15 December)

- Partition tables. A disk's first sector can carry a table of up to seven partitions. Each has a type (TIGER, NitrOS-9, RS-DOS or swap), a start and size, a name of up to 16 characters and its own ID, and the disk has an ID too.
- At start-up TIGER gives each drive a partition. On IDE and the MOOH's SD card, drives take the TIGER or NitrOS-9 partitions in order. On the CoCo SDC, DriveWire and the virtual hard disk, each drive takes the first partition of its own image. A disk with no table works as before.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
