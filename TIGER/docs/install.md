<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# Installing TIGER, and starting it from its own drive (0.8.82)

## The install disks
Two 720K disks (80 tracks, two sides). **INSTALL1.DSK** has all TIGER needs; **INSTALL2.DSK** the games and other
programs, the demos and the wallpapers ("INSTALL DISK 2", no system on it, any floppy drive). The first starts
with `DOS` and runs **Install TIGER** in place of the deskTop: a window in the look of "Set up TIGER"
(apps/instui.inc), with the work in apps/install.inc around File Copy's copy engine.

1. **Drive:** each hard drive that answers: IDE, a CoCo SDC image, the MOOH's SD card, DriveWire, an emulator's virtual
   hard disk.
2. **Space:** the TIGER partitions of the drive's table, or all of a drive that has none (at most 16M a volume; at least
   1M). **Partitions...** opens the Partitions tool and comes back; there, New on a disk without a table makes one.
   Another system's drive is left alone.
3. **Copy:** a place that has TIGER is **updated** if "Keep my files" is ticked: the system and the programs are
   replaced; USER's files, TIGER Prefs, the swap file and everything else stay. Otherwise it is **erased**; the page says
   so before Install is pressed.
4. **The second disk:** the installer asks for it. ENTER copies it, BREAK skips it: TIGER is complete without it. To add
   it later, install again with "Keep my files" ticked.
5. **Finish.** The Thistle disk starts the drive.

The keys: ENTER is the solid button, BREAK the other, up and down choose, P opens Partitions, K keeps the files.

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

## The hard drive image (0.8.40)
TIGERHD.VHD and TIGER2MB.DSK have two loaders. Track 34 (LSN 612 and 1224) is the CoCo SDC's, for SDC-DOS's `DOS`. LSN
1260, where `DD.BT` points, is `boothd.bin` with five drivers behind it (`tools/mkboothd.py any`): a driver's length of 0
at offset 41 means a table follows the loader, 5 bytes an entry (the kind as Thistle numbers it in its block's byte 39,
the driver's offset, its length), the last of kind 0 for a start without Thistle: IDE.

## With Thistle (0.8.22)
Thistle's boot entry "Hard drive" does the two steps above on an IDE drive or an emulator's virtual hard disk, partitioned or not. TIGER's
disks carry a copy, THISTLE.DSK, with the hard drive its first choice (`thistle/`, its source, and tools/mkthistle.py). Its "Boot disk" entry does
them on whatever the disk ROM reaches as a drive (HDB-DOS, SDC-DOS).

Thistle leaves a block about the machine at $01DA (`include/thistle.inc`). The Kernal keeps it at a cold start (`th_blk`,
0 if TIGER was started some other way). Used so far:
- the date and time, if both are right in Thistle: start-up sets the clock and doesn't ask for them;
- its settings (2026-12-27; below);

**Thistle's settings** are taken at every start (`apps/setup.asm`, th_in). Each item has a switch in TIGER, on at first;
one changed in TIGER's own Settings is switched off, so the user's last word counts. What is held back in Thistle (byte 45)
or was never saved there (byte 44 is 0) counts as not given. The floppy drives have no switch.

| Thistle | TIGER |
|---|---|
| printer speed | Settings > Printer, 600 baud and up |
| serial port: DriveWire, a modem, nothing | no printer |
| floppy drives: how many, tracks, sides | drives B to D, when TIGER is on the floppy it started from |
| pointer | Settings > Joystick; the port, left or right, stays. The CoCo Max is its cartridge, on a Color Computer 3 the Max 3 adapter |
| sound | Settings > Sound; the Games Master's slot from the slots Thistle found |
| monitor (Color Computer 3) | Settings > Display, and "Which monitor?" isn't asked |

The drives' step rate is remembered, not used. In TIGER Prefs: 53-61 Thistle's values as last seen (block bytes 16-23 and
26); 62 the switches, a bit each, 1 off: 0 date and time, 1 cartridges (not used yet), 2 printer and serial port, 3 sound,
4 joystick or mouse, 5 monitor; 63 the same bits, 1 for an item that was put in place. Switching an item on again clears
its bit in both.

**Settings > Thistle** (`apps/thset.asm`) has a check box for each item, and shows what Thistle keeps back itself ("Not
shared") and the ID of the Thistle disk. A change counts from the next start. All drives follow Thistle: no box.
A page of Settings that shows a value taken from Thistle says "Set in Thistle" at the right of its name (`apps/thmark.inc`);
one changed there and kept with OK switches that item off at once.

## Tested
`tools/check_install.py [ide] [part] [new] [again] [--machine coco3]` in XRoar: a blank IDE drive, a partitioned one, one
partitioned from the installer, and TIGER put on a second time with the files kept; every file compared, the allocation
map checked, and the drive then started by the Thistle disk. By hand: TIGERHD.VHD started by Thistle from IDE and from
the virtual hard disk; the MOOH's SD card and the Becker port (DriveWire) in 0.8.21. **Not tried:** a CoCo SDC,
DriveWire on the serial port, VCC itself, and any real hardware.
