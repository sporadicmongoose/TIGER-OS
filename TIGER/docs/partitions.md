<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# Partitions (0.748)

A hard drive, an SD card or a disk image can be cut into partitions, each
holding one volume. TIGER reads the table at start-up and gives each drive
of the device's kind its own partition. The table is TIGER's own (no other
Color Computer system has one), so it is laid out here in full.

## The table: the device's sector 0

| Offset | Size | |
|---|---|---|
| $00 | 4 | the mark, "TPT1" |
| $04 | 1 | the table's version: 1 |
| $05 | 1 | entries used (1-7) |
| $06 | 3 | the device's sectors |
| $09 | 4 | the disk's ID: a random number, as a PC's disk signature |
| $0D | 19 | reserved (0) |
| $20 | 7 x 32 | the entries |

Each entry:

| Offset | Size | |
|---|---|---|
| $00 | 1 | the type ID (below) |
| $01 | 1 | flags: bit 0 the system volume, bit 1 hidden |
| $02 | 3 | the start, in sectors from the device's start |
| $05 | 3 | the size, in sectors |
| $08 | 4 | the partition's ID, random, shown XXXX-XXXX |
| $0C | 16 | the name, 0-ended unless all 16 are used |
| $1C | 4 | reserved (0) |

All numbers are big-endian, as everywhere on a 6809. Sectors are 256 bytes.

### Type IDs

Like a PC's partition types, one byte each:

| ID | Type | What is in it |
|---|---|---|
| 00 | empty | |
| 54 | TIGER | an RBF volume (its LSN 0 at the partition's start) |
| 4F | NitrOS-9 | an RBF volume |
| 52 | RS-DOS | a 35- or 40-track disk, 18 sectors a track |
| 82 | swap | TIGER's swap format without a file system: a header sector, then 8K slots (the same number Linux uses for swap) |
| 01 | FAT-12 | Moto-DOS's; TIGER leaves it alone |
| 06 | FAT-16 | Moto-DOS's; TIGER leaves it alone |
| 4D | Moto-DOS swap | left alone |
| 0B, 0C | FAT32 | reserved for FAT, if it comes |

Another ID is shown as "Other (xx)" and left alone.

### Volume IDs

Each RBF volume also carries its own ID, like a Windows volume serial or a
Linux UUID: DD.DSK (2 bytes) in its LSN 0, with the partition's ID making
it unique across devices. TIGER uses it to know a disk wherever it turns
up (an SD card moved to another drive).

## Which drive gets which partition

At every start-up the Drivers module (apps/drivers.asm, dr_ptab), once the
drives' drivers are loaded, reads each device's sector 0 through the drive's
own driver:

- **IDE and the MOOH's SD card** (one device, every drive of the kind on
  it): the first drive of the kind gets the device's first TIGER or
  NitrOS-9 partition, the next drive the next one, and so on.
- **The CoCo SDC, DriveWire and the virtual hard disk** (each drive an
  image or a server's drive of its own): each drive gets its own image's
  first TIGER or NitrOS-9 partition.
- **No table** (no "TPT1"): as before 0.748. The IDE drives are the hard
  drive's 16MB slices in order; every other drive is the whole device.
- **A table with no TIGER or NitrOS-9 partition left for the drive, or a GPT**
  (`EFI PART` in sector 1): the drive is not TIGER's (0.8.26). Its dv_part is
  $FF0000, and the Kernal's dk_rw refuses every sector with DEV_NOT_FOUND. The
  Partitions tool still reads the table, to add a partition to it. Before
  0.8.26 the whole device was used, and Install TIGER offered to erase it.
- **A FAT volume over the whole drive** (sector 0 begins $EB or $E9): refused
  the same way (0.8.27).
- **TPT1 with a GPT behind it:** the TPT1 table is used (docs/gpt-standard.md).
- **A packed OS-9 volume** (IDE and the MOOH's SD card, 0.8.34): NitrOS-9's
  llide driver fills both halves of each 512-byte sector; TIGER's drivers use
  the first only. Its sector 0 looks right to TIGER, everything after it is
  something else, and a write would damage it. Refused the same way, in a
  partition or over the whole drive. The test: with DD.DIR the root's
  descriptor, sector (DD.DIR + 1) / 2 of the volume as TIGER reads it is a
  directory's first sector (`..` and `.`), or a directory's descriptor whose
  first sector is DD.DIR + 1. A half-form volume has its allocation map there.
- A PC's MBR alone is not seen: its mark is in the half of sector 0 the
  drivers do not read.
- Floppies and RAM disks have no table.

The partition's start goes to the Kernal's dv_part for that drive, and every
sector the drive reads or writes is the start plus the volume's LSN
(dv_alsn, 24 bits: 0.747).

Swap partitions are not drives: SwapScan will list them beside swap files
(next). RS-DOS partitions will open in RS-DOS Disk.

## Limits

- 7 partitions on a device.
- A device up to 16M sectors (4GB): the start and size are 3 bytes.
- A TIGER or NitrOS-9 volume up to 65,536 sectors (16MB) until RBF's LSNs in
  the Kernal are 24 bits.

## Making one

`tools/mkpart.py OUT.vhd --part tiger:4096:WORK --part swap:1024 --part tiger:2048:GAMES`
builds an image (sizes in K); `tools/mkpart.py --list IMAGE` reads a table
back.

## The Partitions tool (0.750)

disk > utilities > Partitions (apps/parted.asm, an application kept in
System), in the style of GParted and KDE Partition Manager:

- **Stage 1, the view (0.750):** the drive (< > or the left and right keys
  go through the drives that can hold a table), the disk's ID, the disk
  drawn as one bar to scale (TIGER black, NitrOS-9 grey, RS-DOS lines, swap
  diamonds, free space white), and the list: each partition's name, type,
  size and the drive using it, with the free space between. The selected
  one (a click, or the up and down keys) shows its start and its ID below.
  A disk without a table says so. Close, the close box or BREAK leaves.
- **Stage 2 (0.756):** New, Delete, Name, Type, Undo and Apply buttons
  (or the keys N, D, R, T, U, A). New asks a name and a size in K (all the
  selected free space is offered); Type steps through TIGER, NitrOS-9,
  RS-DOS and swap; a partition a drive is using cannot be deleted or
  retyped. The changes are kept in memory, Undo takes the last back (four
  deep), and only Apply writes the disk: the table, then an empty RBF
  volume in each new TIGER or NitrOS-9 partition (LSN 0, the map, the root
  directory) and a swap header in each new swap partition. New partitions
  are given drives at the next start-up.
- **Shared drives (0.8.28):** Apply writes nothing on a drive whose table has
  byte $0D set (a GPT beside it) or a type TIGER does not make: writing sector
  0 would clear a PC's table in its second half.
- **A new table (0.8.36):** on a disk without one, New makes an empty table,
  in memory like the other changes; the disk's size is found by reading. The
  first partition starts at sector 64, so a GPT has its place later. Not on
  another system's disk. Started by Install TIGER, Close goes back to it.
- **Stage 3:** Resize (into free space; a volume shrinks only by its free
  space at the end, the files in the way named) and Move (its sectors
  copied, with progress); the system volume cannot be deleted.
