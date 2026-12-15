# What's new in TIGER 0.739 (13 December)

- **TIGER now starts from the virtual hard disk.** In 0.738 the driver loaded but the drive was not counted as a hard disk, so TIGER asked for the system disk. It now finds its system there, as it does on IDE, CoCo SDC and the MOOH's SD card. Tested with a launch disk in drive 0 and the TIGERHD.VHD image as hard disk 0: the deskTop opens from drive C.
- **Two hard disks work.** The first emulator hard disk is hard disk 0 and the second is hard disk 1.
- System Info names the kind: "virtual hard disk".

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
