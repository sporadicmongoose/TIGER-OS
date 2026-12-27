<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# Installing TIGER, and starting it from its own drive (0.8.21)

## The install disk
`INSTALL.DSK` (360K: 40 tracks, two sides) starts with `DOS` and runs **Install TIGER** (apps/install.inc, around File
Copy's copy engine) in place of the deskTop.

1. It offers each hard drive that answers: IDE, a CoCo SDC image, the MOOH's SD card, DriveWire, an emulator's virtual
   hard disk. The size shown is found by reading the drive, at most 16M a volume.
2. A drive that has TIGER can be **updated**: the system and the programs are replaced; USER's files, TIGER Prefs, the
   swap file and everything else stay. Otherwise, or on No, it is **erased** after a second question.
3. The system is copied. Then the Applications and Extras disks, or any other TIGER disk, one after another.

On a partitioned drive only TIGER's own partition is touched (docs/partitions.md). A volume is RBF for now, not HyFS.
On a CoCo SDC the install disk is in drive 0 and the hard drive image in drive 1; to start from it, mount the image in
drive 0. A stock 64K takes about ten minutes for the first disk.

While the install disk is in drive A, no hard drive is taken for the system or for swap (apps/drivers.asm looks for the
program "Install TIGER" there), and HyFS's view is not loaded: the drive is read and written as it is.

## The boot track
A drive TIGER was installed on carries its own boot track: 18 sectors, `boot/boot.asm -DHDBOOT` with the drive's own
boot driver at its end (drivers/*.asm `-DHDBOOT`, drivers/hdboot.inc). One loader serves every kind of drive, because it
reads with that driver, in all-RAM mode: no ROM's disk routines are used.

**To start it,** a boot manager or a DOS:
1. finds the track: the volume's LSN 0 has its first sector in `DD.BT` ($15, 3 bytes) and its size in `DD.BSZ` ($18,
   2 bytes: 4608). It is LSN 612, with a copy at LSN 1224: track 34 of a disk of 18 sectors a track, one side or two,
   so SDC-DOS's and HDB-DOS's `DOS` can find it on a drive with no partitions;
2. loads the 18 sectors at $2600, checks that they begin `OS`, and jumps to $2602. The stack may be anywhere: the track
   sets its own. Interrupts may be on or off, and the ROMs in or out.

| Offset | Size | |
|---|---|---|
| 0 | 2 | `OS` |
| 2 | 2 | a branch to the code |
| 4 | 8 | .KERNAL: sectors, load address, entry, the 16-bit sum of its bytes |
| 38 | 3 | the volume's first sector on the device (a partition's start; 0: the whole device) |
| 41 | 2 | the driver's length |
| 4606 | 2 | the 16-bit sum of the 4,606 bytes before |

It reads `.KERNAL` from the root folder, checks its sum, leaves the driver for the Kernal (as drive A until start-up has
made it the hard drive), sets the Kernal's partition start for it, and jumps in. A changed `.KERNAL` needs a new boot
track: the installer always writes both.

`System/Boot Tracks` on the install disk holds the loader and the drivers; tools/mkboothd.py makes it, and single tracks.

**With no floppy driver in memory, floppies cannot be used after such a start** (the same as an image started on a CoCo
SDC). To do: the floppy driver as a file, loaded beside the hard drive's.

## With Thistle (0.8.22)
Thistle's boot entry "Hard drive" does the two steps above on an IDE drive, partitioned or not. Its "Boot disk" entry does
them on whatever the disk ROM reaches as a drive (HDB-DOS, SDC-DOS).

Thistle leaves a block about the machine at $01DA (`include/thistle.inc`). The Kernal keeps it at a cold start (`th_blk`,
0 if TIGER was started some other way). Used so far:
- the date and time, if both are right in Thistle: start-up sets the clock and doesn't ask for them;
- its settings, as TIGER's first ones (2026-12-27; `apps/setup.asm`, th_in; below);
- Install TIGER's last box names Thistle's menu.

**First settings.** What the user saved in Thistle's Setup is taken at TIGER's first start. After that TIGER's own Settings
win, unless a value has changed in Thistle since TIGER last saw it: then that one is taken. Settings never saved in Thistle
(block byte 44 is 0) are only remembered.

| Thistle | TIGER |
|---|---|
| printer speed | Settings > Printer, 600 baud and up |
| serial port: DriveWire, a modem, nothing | no printer |
| floppy drives: how many, tracks, sides | drives B to D, when TIGER is on the floppy it started from |
| pointer | Settings > Joystick; the port, left or right, stays. The CoCo Max is its cartridge, on a Color Computer 3 the Max 3 adapter |
| sound | Settings > Sound; the Games Master's slot from the slots Thistle found |
| monitor (Color Computer 3) | Settings > Display, and "Which monitor?" isn't asked |

The drives' step rate is remembered, not used. TIGER Prefs 52 is 1 when 53-61 hold Thistle's values as last seen (block
bytes 16-23 and 26).

## Tested
`tools/check_install.py [ide] [part] [--machine coco3]` in XRoar: a blank IDE drive and a partitioned one, every file
compared, the allocation map checked, and the drive then started by its own boot track. By hand: Thistle's own disk starting an installed
IDE drive (whole on a Color Computer 2, a partition on a Color Computer 3), the MOOH's SD card and
the Becker port (DriveWire). **Not tried:** a CoCo SDC, the virtual hard disk, DriveWire on the serial port, and any real
hardware.
