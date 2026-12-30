<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# HyFS, version 1 (2026-12-20)

(2026-12-21: named RIBF, Record-Indexed Block File, until 0.780; the
header's mark changed from "RIBF" to "HyFS" with the name.)

HyFS (Hybrid File System) is TIGER's native file system for hard
drive and SD partitions (and DriveWire volumes). It is never used on
floppies (2026-12-22): floppies stay RBF, and RS-DOS or DragonDOS for
exchanging disks. Its aims and choices are in
`TIGER-Design-Document.md`, "Two file systems"; this is the layout, byte
by byte, so any program can read and write it. `tools/hyfs.py` is the
reference implementation (format, folders, files, records, a check), and
`tools/test_hyfs.py` its tests.

All numbers are big-endian. Sectors are 256 bytes. "LSN" is a sector's
number from the volume's start (the partition's first sector is LSN 0).

## The parts of a volume

| LSN | What |
|---|---|
| 0 | the volume header |
| 1 .. | zone 0's allocation map, one sector a group |
| then | zone 0's group table |
| then (rounded up to a whole cluster, and no lower than 1 + sectors / 2048, rounded up) | zone 0's clusters |
| last | a copy of the volume header |

Version 1 volumes have one zone. The header has room for seven, so a
later version adds zones (each with its map, group table and clusters
after the one before) without moving anything.

## Clusters and addresses

A cluster is 2^S sectors, S from 0 to 7 (256 bytes to 32K), chosen at
format time and kept in the header. A zone holds up to 2^24 clusters. A
cluster's **address** is 4 bytes: its zone, then its 24-bit number in the
zone. Its first sector is the zone's first sector + number x 2^S.

Version 1 keeps a file's descriptor in a cluster of its own, so small
clusters suit volumes of many files.

**TIGER formats with 256-byte clusters (S = 0), its zone's first sector a
multiple of 8, and nothing kept in a descriptor ($27 = 2 is not made)**
(2026-12-21; it was 512-byte clusters). Then a cluster is a sector, and
the RBF view below can be written to as well as read (next section).
Volumes with larger clusters, or with records kept in their descriptors
(as `tools/hyfs.py` may make them with `--shift 1` and up), are read
through the view and are read only on TIGER for now.

**TIGER's RBF view (version 1).** Until the Kernal's file calls have an
HyFS path of their own, TIGER reads a HyFS volume through the "HyFS"
module, which shows it to the Kernal as an RBF volume: LSN 0 as an RBF
identification sector, LSNs 1 up as an RBF allocation map (one bit a
sector), a descriptor's sector as an RBF file descriptor, a folder's
blocks as RBF folder sectors. Two rules of the format keep that exact:
the zone's clusters start no lower than LSN 1 + sectors / 2048 (rounded
up), where an RBF map of the whole volume ends; and a folder block holds
at most 8 entries (an RBF folder sector's 8). With 512-byte clusters and
up, a small file's or folder's bytes kept in its descriptor are shown
as the second sector of the descriptor's cluster. Volumes of up to 65535
sectors (16MB) while the Kernal's sector numbers are 16 bits.

**Writing through the view (2026-12-21; 256-byte clusters only).** The
Kernal and File Tools write RBF sectors; the view turns each back into
HyFS as it is written, so every write path (SaveFile, WriteRecord,
DeleteFile, RenameFile, MakeDir, MoveFile, a program's own PutBlock)
works unchanged:

- **The map.** With S = 0 the RBF map is exact: a bit a sector, the
  sectors below the zone used, the zone's bits the HyFS map's bits
  (moved by the zone's first sector / 8 bytes), the bits past its end
  used. A map sector written is copied into the HyFS map, and the groups
  it touched summarised again (free clusters, longest run), with the
  zone's free count in both headers.
- **Data** sectors are written as they are.
- **A file descriptor** written to a sector that holds a HyFS descriptor
  updates it: the size, the modified time, the attributes and record
  0's extents from the RBF segments (more than two: an extent block,
  its cluster taken from the map, the Kernal's copy of that map sector
  marked too). Written anywhere else it is kept as it is (an RBF FD not
  yet in a folder, or a file's data: the view cannot tell them apart).
- **A folder block** is one the view remembers from its folder's
  descriptor (16 runs). A sector not remembered that has a folder block's
  form (its first entry, its CRC) is asked about: the first entry's
  descriptor names its folder, and the folder's own extents say whether
  the sector is still its (2026-12-27; a freed block keeps its form).
- **A folder that is full grows** by a block, wherever the drive has room
  (GetFreeDirBlk). The new block is sealed, empty, as soon as the folder's
  descriptor holds it, so the volume is sound even if nothing follows.
- **A folder sector** written (a remembered folder block) is turned into
  HyFS entries. An entry whose sector holds an RBF FD is first made a
  HyFS descriptor from it (its folder at $20 the folder written); an
  entry already a HyFS descriptor gets its folder at $20 set (a move).
  "." and ".." are not stored. Entries that the RBF sector cannot show
  (in the Trash, names over 29 bytes) are kept after the others if they
  fit, and the block may not hold more than its 254 bytes: names of 16
  bytes (GEOS's) always fit eight.
- **The folder a folder is in** (2026-12-29): HyFS keeps no "..", so the view puts the LSN of the parent's descriptor
  at $FC of a folder's RBF descriptor (the last segment's place, whose count at $FE is 0). The Kernal's `rbf_up` reads
  it there, and only on an RBF disk (0 there) from the ".." entry.
- **A descriptor whose entry goes** is remembered; when the map then
  frees its sector, its "RD" mark is cleared, so a stale descriptor is
  never taken for a new file's.
- **The order** stays as "Making a file, safely" asks: File Tools writes
  the data, then the FD, then the folder's entry.
- **Where it runs (0.782):** the "HyFS" module sorts nothing itself; the
  "HyFS Write" module (`drivers/hyfswrite.asm`) does all of the above. File
  Tools loads it for each of its calls that may write on such a drive
  (not the search path, FindFTypes, BldGDirEntry or SwapScan; its calls
  17-20 too, the temporary files') and lets it go after the outermost call. A write with no writer loaded (a
  program's own PutBlock, the Kernal's SaveFile or WriteFile outside File
  Tools) answers WR_PR_ON. On a 64K machine the writer needs about 26
  pages of the pool (2026-12-26, with the temporary files' calls); with less free it is not loaded and the call's
  writes answer WR_PR_ON.

**Temporary files: memory backed by HyFS (2026-12-26).** HyFS has no swap file and no swap partition: a
program's memory is a temporary file, one per program, each memory handle a record of it.

- **A temporary file** is a descriptor of kind 4 (hidden, system) in no folder. The header's $10 names the first
  temporary file and each one's $38 the next (0: the last). Its records live in the descriptor (0-6, for now).
- **Room without data.** HyGrow gives a record more clusters without writing them: each new extent's count has bit 23
  set (unwritten, reads as zeros). A run next to the record's last unwritten extent extends it, so a record grown in
  steps usually stays one run. The bit is per extent: the memory manager keeps its own note of which pages it has
  written.
- **The sectors.** HyRuns lists a record's runs (6 bytes each: the first LSN, 3 bytes, and the sectors, 3 bytes with
  bit 23 for unwritten), read once when a handle is made or grown. A page written back or read in is then a raw sector
  write or read through the HyFS module (`rv_raww`, `rv_rawr`): no HyFS Write, no load, no allocation, and a page's
  bytes are never shown as a descriptor.
- **Freed at once.** HyDel takes a temporary file out of the chain and frees every cluster, with no Trash.
- **After a crash.** The first HyTemp on a volume after a start-up deletes every temporary file left in the chain, so
  nothing is left behind.

On TIGER these are File Tools' calls 17-20 (HyTemp, HyGrow, HyRuns, HyDel; private, for the memory manager), done by
the HyFS Write module (`hy_*`) through the HyFS module's table (`rv_hy`, +17); the raw sectors are its +11 and +14.
Registers: HyTemp -> B:X = the file; HyGrow A = record, B:X, Y = clusters; HyRuns A = record, B:X, Y = a buffer,
U = its room in runs -> U = the runs; HyDel B:X. `tools/hyfs.py` has the same (`make_temp`, `grow`, `runs`,
`delete_temp`, `clear_temps`; `hyfs.py temp IMAGE R:N ...`), and `hyfs.py check` follows the chain.
`tools/check_hyfsmem.sh` runs it in XRoar on a stock 64K. A buffer given to these calls (HyRuns' Y, the raw
sectors' Y) must lie outside $2000-$3FFF on a MOOH or Color Computer 3: that window holds another block while the
call runs (the VM Manager uses `diskBlkBuf`).

**The bootstrap area (2026-12-26; required since 2026-12-27).** Every HyFS volume has a 64K bootstrap area: one run of 256
sectors reserved when it is formatted, named by the header ($28, $2C). It is the file system's own, like the map: no
file, no folder entry, and nobody sets its size. The memory manager sees it as the second 64K of far memory
($010000-$01FFFF, sector = first LSN + (address - $010000) / 256) and pages to it with raw sectors from the moment the
HyFS reader is loaded, before anything can be allocated, through one 512-byte buffer until its full buffers are set
up. The system's loaded-when-needed pieces (HyFS Memory, HyFS Write, the VM Manager's on-demand part) live there, so a
64K machine needs no free pool pages to make a program's temporary file. On TIGER the HyFS module's table +20 gives it
(A = drive -> B:X = first LSN, Y = sectors; carry set: none). `tools/hyfs.py` makes it at format (`boot_area`,
`add_boot`; `hyfs.py boot IMAGE` adds one to an older volume), and `hyfs.py check` counts it and reports a volume
without one.

**Its temporary part in a running system (2026-12-28).** Sectors 176 to 207 of the area are temporary RAM (32; it was 16 for a
few hours). What uses it: the picture under a window too big for the 3K save-under area, on a machine with no MMU
(`kernal/saveunder.asm`, `drivers/hyborrow.asm`). It took up to 13 pages of the program's memory, or was lost.
- The screen's own sectors go to 176 to 199 (8 rows each; row 0 is always 176). The 3K stays free but for 9 bytes and, while the
  picture is put back, one sector. One picture at a time; a second one goes into pages as before, and so does the first after
  an error or on a drive that cannot be written.
- The code is two pieces, in 206 (save) and 207 (put back), run in the disk cache's sector: it takes no memory. The Drivers
  module writes them at start-up, with 253 to 255. 200 to 205 are free.
- A desk accessory in banks over a program that can redraw itself (`recoverVector`) has its picture kept too. If it could not
  be, the program redraws, as before.
- Programs have no address or call for the area. `tools/check_picture.py` tests it.

**Sizes (2026-12-27).** The smallest volume is 512K (2048 sectors), the bootstrap area included. The largest is
whatever the system can address: 16MB on TIGER today (16-bit sector numbers), 4GB with 256-byte sectors and 24-bit
numbers.

## In a block of its own (MOOH, Color Computer 3; 2026-12-27)
With extended RAM to spare (four blocks or more left at start-up), the
Drivers module puts "HyFS" and "HyFS Write" together into the last 8K block,
and `bv_fs` points at "HyFS Gate" (`drivers/hyfsgate.asm`, three pages in the
pool): the block in the window, the call, the window put back. Its table is the
HyFS module's; byte +23 is 1: the writer is always there, and File Tools loads
nothing. A caller's buffer may lie in the window. Plain sectors are read and
written with the caller's window in, so the cache, the drivers and the
interrupts see no difference. The gate may not grow past three pages: a Color
Computer 3's deskTop (51 pages) would not fit any more. "HyFS Memory" stays a
module of the pool. `tools/check_hyfssys.py mooh` (or `coco3`) tries it.

## Borrowed pages (a stock 64K; 2026-12-27)

File Tools (15 pages) and HyFS Write (18) are needed together to move, delete
or rename a file, and beside a running program a stock 64K has no room for
both. So when `md_load` finds no room for one of them, pages of the running
program are lent: written to the bootstrap area, and read back when the
outermost File Tools call ends. Never lent: the stack's page, the code that
called, or what the call's own registers point at (File Tools' table `ftm_m`).
If pages can't be written out, the call fails before the volume is changed.
While File Tools itself isn't loaded yet its table can't be asked: the lending code
has a short rule of its own (`l_1`), which must not count a register the call
doesn't use, as what is left in it may point into the program.

- Sectors 208 to 252 of the area hold the pages. 253 to 255 hold the code that
  lends and gives back (`drivers/hyborrow.asm`, 256 bytes each), written there
  at each start by the Drivers module (`dr_lend`) and run in the disk cache's
  sector. The Kernal keeps only the calls (`bw_get`, `bw_put`).
- A program in banks has few pages of its own. HyFS Write may therefore have any
  from the program's first page up to File Tools: the far calls', the frames with
  its code, an accessory's. They all wait. While the Sound Library is in, only the
  program's own, as it plays by interrupts.
- (2026-12-30) FdMake and FdSize, as MakeDir, count only r0. And with File Tools itself in the program's pages, HyFS Write may have
  any of the others of that program: a whole one (TigerSHELL) could lend only the pages before File Tools, so there were none.
- Not used where HyFS has a block of its own, nor while the Scheduler is in.
- `tools/check_files.py` tries it.

## Starting from a HyFS volume (2026-12-27)

What starts TIGER is one protected file in the root, `.KERNAL`, in one piece
from sector 612, where Thistle, SDC-DOS and HDB-DOS look for a start-up track.
The bootstrap area isn't needed for it. The file holds:

| Sectors | What |
|---|---|
| 18 | the start-up track: `boot/boot.asm -DHDBOOT -DHYBOOT`, with the boot drivers. It reads the rest of the file without looking at any folder |
| 106 | the Kernal, its call of `cf_boot` changed to call the starter |
| 12 | the starter, `drivers/hystart.asm`, with the HyFS module in it |

The Kernal reads its first modules from the drive before the HyFS module can be
loaded, so the starter brings that module's reader with it, in the pool's first
pages. When the Drivers module has loaded the real one, the starter's pages are
free again. The reset button starts such a system from the beginning.

`tools/mkhystart.py` puts the file's parts together; `tools/mkhdd.py --hyfs
--hystart` puts it on a volume; `make build/coco2/tigerhy.vhd` makes a drive with
all of TIGER. `tools/check_hystart.py` starts it.

## The Kernal's banks (2026-12-29)

A partition can end behind its volume. That room is not the file system's: its
map, folders and addresses stop at the volume's last sector (offset $08 of the
header). It begins with the Kernal's banks, 16 of 8K (128K) as a rule. They
hold what starts TIGER until HyFS and the memory manager are in, and nothing
else needs them after that.

- The volume header says where they are: offset $30 the first sector, counted
  from the partition's, $34 how many sectors, 32 a bank; both 0: none. Up to 2,047.
- The partition's last sector marks them for a program that formats: "KBNK", the
  number of banks (2), a CRC-16. `tools/hyfs.py format_partition` keeps what is
  there unless it is told otherwise.
- `kernal/bankdrv.asm` switches them: one bank at a time, read or written by
  sectors with the driver the machine was started with. It has no call number.
- Bank 0 begins with a list: names, places and sizes of the modules, the
  Kernal's version and a sum (`tools/mkbanks.py`). A module begins a sector.
- The starter (`drivers/hystart.asm`) takes the Kernal's modules from there while
  it is in. Another version, no banks or a read error: the files, as before.

`tools/check_kbanks.py` starts a drive with the banks, with old ones and without.
Not yet: Format, Partitions, Verify Disk and the installer know nothing of them,
so an installed drive has none.

## The memory pool (2026-12-29)

What lies behind the Kernal's 16 banks (the first 512 of the sectors at $34) is
the memory pool: programs' memory, treated as the machine's own. It is set aside
at format, 640K as a rule, and is empty at each start. The file system can't
reach it, and memory there takes no clusters and no temporary file.

- It is given out in units of 2K. Unit 0 is its table: its first sector "POOL", 1, 0,
  the pool's units (2); the next seven hold 224 entries of 8 bytes, a run each:

| Offset | Size | |
|---|---|---|
| 0 | 1 | the program, 1-254; 0 free; $FF: this one and all after it never used |
| 1 | 1 | the record; $FF: holds the program's number only |
| 2 | 1 | the run's place in the record |
| 3 | 1 | the account (0: not kept yet) |
| 4 | 2 | its first unit |
| 6 | 2 | its units |

- `drivers/hypool.asm` ("Memory Pool") answers the calls that "HyFS Memory" answers
  for temporary files (HyTemp, HyGrow, HyRuns, HyDel), so the VM Manager uses either:
  the first drive with a pool, else the first that takes a temporary file.
- A record grows in one run as long as there is room behind it. More than is free
  is refused before anything is changed.
- `tools/hyfs.py check` looks at the table; `mkhdd.py --pool K` makes a pool.
  `tools/test_hypool.py` tries the module against a model, and
  `tools/check_hyfssmall.py --pool` runs three programs on it in XRoar.
- Not yet: Format, Partitions, Settings and the installer, which neither make nor
  show a pool; programs' code, which still comes from their files.

## The volume header (LSN 0, and a copy in the last sector)

| Offset | Size | |
|---|---|---|
| $00 | 4 | "HyFS" |
| $04 | 1 | the format's version: 1 |
| $05 | 1 | flags: bit 0 in use (set at mount, cleared at a clean unmount: set when mounted means "check first") |
| $06 | 1 | S, the cluster's size: 2^S sectors |
| $07 | 1 | zones (1 in version 1) |
| $08 | 4 | the volume's sectors (the partition's size) |
| $0C | 4 | the root folder's descriptor (an address) |
| $10 | 4 | the first temporary file's descriptor, 0 none (2026-12-26; it named a swap file before) |
| $14 | 7 | when it was last mounted (a time, below) |
| $1B | 7 | when it was made |
| $22 | 1 | the time zone in use, signed quarter hours from UTC |
| $23 | 4 | the volume's ID, random |
| $27 | 1 | the part held back, in 1/256ths (13: about 5%) |
| $28 | 4 | the bootstrap area's first cluster (2026-12-26; required, 2026-12-27) |
| $2C | 3 | the bootstrap area's clusters (256 sectors: 64K) |
| $2F | 1 | reserved (0) |
| $30 | 4 | the Kernal's banks: their first sector in the partition, 0 none (2026-12-29) |
| $34 | 2 | the banks' sectors |
| $36 | 10 | reserved (0) |
| $40 | 64 | the volume's name, UTF-8, 0-ended (63 bytes at most) |
| $80 | 7 x 16 | the zones (below) |
| $F0 | 14 | reserved (0) |
| $FE | 2 | CRC-16 of bytes $00-$FD |

A zone:

| Offset | Size | |
|---|---|---|
| +0 | 4 | its first cluster's first sector (LSN) |
| +4 | 3 | its clusters |
| +7 | 3 | its free clusters |
| +10 | 4 | its allocation map's first sector; its group table follows the map |
| +14 | 2 | its groups (one a map sector) |

An unused zone is all 0.

## The allocation map and the groups

One bit a cluster, 1 used, the high bit first (as RBF's). One sector of
the map covers 2048 clusters, and that is a **group**: the group table
keeps, for each, 4 bytes: its free clusters (2) and its longest free run
(2, at most $FFFF), so a free run is found without reading the map. Bits
past the zone's last cluster are 1.

## Times

7 bytes: the year (2), month, day, hour, minute, second; local time (the
header says which zone). All 0: not known (the clock was not set).

## CRC

CRC-16/CCITT: polynomial $1021, start $FFFF, no reflection, no final
XOR ("123456789" gives $29B1). The header, every descriptor and every
folder block carry one in their last two bytes; a reader that finds one
wrong reports the structure damaged and does not change it.

## Descriptors

A descriptor is the first sector of a cluster of its own. Its address is
the cluster's.

| Offset | Size | |
|---|---|---|
| $00 | 2 | "RD" |
| $02 | 1 | the descriptor's version: 1 |
| $03 | 1 | kind: 1 file, 2 folder, 3 swap, 4 temporary, 5 system |
| $04 | 2 | owner: group, user (as RBF's owner word) |
| $06 | 2 | permissions: bits 8-0 read, write, execute for owner, group, public (ext4's order) |
| $08 | 1 | attributes: bit 0 hidden, 1 system, 2 protected, 3 archive, 4 contiguous, 5 immutable, 6 append-only, 7 sticky |
| $09 | 1 | more: bit 0 new files take this folder's group, bit 1 in the Trash |
| $0A | 7 | created |
| $11 | 7 | modified (the contents) |
| $18 | 7 | changed (the name, permissions, owner, Trash) |
| $1F | 1 | compression: reserved for version 2 (see "Planned: compression"); 0 in version 1 |
| $20 | 4 | its folder's descriptor (the root's: its own) |
| $24 | 1 | its GEOS type (0 none) |
| $25 | 1 | its GEOS structure: 0 sequential, 1 VLIR |
| $26 | 1 | records: one more than the highest in use (0: none) |
| $27 | 1 | where the record table is: 0 here, at $40 (records 0-6); 1 in index blocks (the first at $28); 2 no table, record 0's bytes here at $40 (190 at most) |
| $28 | 3 | the first index block's cluster (in this zone) |
| $2B | 4 | the size: all its records' bytes |
| $2F | 2 | who put it in the Trash (a user) |
| $31 | 7 | when |
| $38 | 4 | a folder: its entries; a temporary file: the next temporary file's descriptor (0 none) |
| $3C | 2 | reserved (0) |
| $3E | 2 | reserved (0) |
| $40 | 190 | the record table (7 x 24 bytes, then 22 reserved), or record 0's bytes |
| $FE | 2 | CRC-16 of $00-$FD |

The file's clusters are all in the descriptor's zone.

### Records

A file is a set of numbered records, 0 to 254. A plain file is record 0
alone. GEOS programs see records 0-126 as VLIR records; 127 up are
TIGER's (the GEOS header block 127, the icon 128, the Info box's comment
129, a thumbnail 130), made only when used.

A record's entry, 24 bytes:

| Offset | Size | |
|---|---|---|
| +0 | 4 | its size in bytes |
| +4 | 4 | its type tag: four ASCII letters (`TEXT`, `PICT`, `ICON`, `THMB`, `SND `, `FONT`, `VIEW` ...), 0 none |
| +8 | 1 | its extents: 0 none (an empty record), 1 or 2 here, $80 in an extent block (its cluster in extent A's first 3 bytes) |
| +9 | 1 | flags: bit 0 in use (an entry with it clear is a record that does not exist) |
| +10 | 6 | extent A: a cluster (3) and a count of clusters (3) |
| +16 | 6 | extent B |
| +22 | 2 | reserved (0) |

An extent's count has bit 23 set while its clusters are reserved but not
yet written (they read as zeros). A record's bytes are its extents' in
order, as far as its size.

An **index block** (version 1: the first sector of a cluster) holds
records' entries when there are more than seven:

| Offset | Size | |
|---|---|---|
| $00 | 2 | "RI" |
| $02 | 1 | the first record here |
| $03 | 3 | the next index block's cluster, 0 none |
| $06 | 2 | reserved (0) |
| $08 | 10 x 24 | entries |
| $F8 | 6 | reserved (0) |
| $FE | 2 | CRC-16 of $00-$FD |

An **extent block** (the first sector of a cluster):

| Offset | Size | |
|---|---|---|
| $00 | 2 | "RX" |
| $02 | 1 | extents here |
| $03 | 3 | the next extent block's cluster, 0 none |
| $06 | 2 | reserved (0) |
| $08 | 41 x 6 | extents |
| $FE | 2 | CRC-16 of $00-$FD |

## Folders

A folder is a descriptor of kind 2 whose record 0 holds its entries. A
small folder keeps them in the descriptor ($27 = 2, 190 bytes); a larger
one in **folder blocks** of 256 bytes, record 0's bytes in 256-byte
steps, each ending in a CRC-16 of its first 254 bytes. An entry never
crosses a block. `.` and `..` are not stored: the descriptor's folder
address at $20 is `..`.

An entry:

| Offset | Size | |
|---|---|---|
| +0 | 1 | the entry's length in bytes (0: no more in this block) |
| +1 | 1 | the name's length (1-255) |
| +2 | 2 | the name's hash (below) |
| +4 | 4 | the descriptor's address (0: a free entry, its room reusable) |
| +8 | 1 | kind (as the descriptor's) |
| +9 | 1 | flags: bit 0 in the Trash, bit 1 hidden (bit 2 compressed: version 2, see "Planned: compression") |
| +10 | 1 | its GEOS type |
| +11 | 4 | its size (a folder's: 0) |
| +15 | n | the name, UTF-8 |

So a list of a folder reads no descriptor. The entry's kind, flags and
type are kept the same as the descriptor's, which is the one that counts
if they ever differ. The entry's size may lag behind the descriptor's
(2026-12-21: TIGER's view updates the descriptor as a file grows, the
entry when its block is next written), so a check does not report it.

**Names:** any bytes but 0 and `/`, up to 255; kept as written, matched
without case for ASCII and Latin-1 (a-z as A-Z; $E0-$FE but $F7 as $C0-$DE).

**The hash:** h = 0; for each byte of the name, case-folded as above:
h = (h rotated left 5 bits, in 16) XOR the byte.

## Making a file, safely

The order of writes: the data, then the descriptor, then the folder's
entry. A record replaced is written to new clusters, then switched in its
descriptor with one write, then the old clusters freed. The header's "in
use" bit is set at mount and cleared at a clean unmount; found set, a
check runs before anything is written (`tools/hyfs.py check` is the
reference).

## Check and repair (2026-12-29)

`tools/hyfs.py check IMAGE` lists what is wrong and writes nothing;
`tools/hyfs.py repair IMAGE` puts it right. The rules:

- Nothing is written before the whole volume has been read, and a repaired
  volume needs no second repair.
- **An entry is taken out** when it names no descriptor (no "RD" there), when
  it names a folder that is above it or a file that another entry has, or
  when the file's own folder address names another folder that has it. (A
  Trash holding itself, as 0.8.58 could make it, is the second kind. Until
  now `check` ran into that loop.)
- **Put right:** an entry's kind, a file's folder address, a folder's count,
  the map, the groups' table, the header's free count and its copy in the
  last sector.
- **A file no folder names** (a sound descriptor in clusters marked used that
  nothing else has) goes into the folder "Lost Files" as "Found 1", "Found 2"
  and so on. A lost folder keeps what is in it.
- **A descriptor with its "RD" but a wrong CRC is left alone**, with its
  entry. Its clusters are not known, so while there is one on the volume no
  cluster is freed: marked used is safe, marked free is not.
- A folder's entries are written into the blocks it already has. No cluster
  is taken before the map is right.

**On the machine:** Disk Utilities' Verify does the same for a HyFS drive
(`apps/hycheck.inc`). It looks first and writes nothing, then says how many
names, files and pieces of space are wrong, and asks before it repairs. It
needs a byte for eight clusters while it runs: 4K for 8 MB, 8K at most. Its
differences: what is in folders more than 16 deep is left alone, and 128 lost files
are found at a time (the next run finds the rest). `tools/test_hycheck.py`
compares it with `hyfs.py` on volumes damaged at random;
`tools/check_verify.py` runs it in XRoar.

## Planned: compression (version 2, 2026-12-21)

Per file, folder and volume, as NTFS's: "good enough", not the best.
Nothing here is written by version 1; the bytes named are kept 0 for it.

- **Where it is set:** the descriptor's $1F. Bits 0-3 the method (0 none,
  1 LZSA2's block format, see below; 2 up kept for later ones);
  bits 4-5 the unit (0 2K, 1 4K, 2 8K); bit 7, on a folder, "new files
  here are compressed". A new file takes its folder's byte; a new folder
  likewise. The volume header's reserved bytes at $28 will carry the
  root's default.
- **The method (2026-12-21: the tightest that still unpacks in real
  time):** LZSA2's open block format: tokens packed in nibbles, a
  "same offset as last time" match, literals and offsets byte-aligned.
  It packs tighter than LZSS or LZ4 and unpacks about as fast, with no
  bit-by-bit decoding, which a 6809 does slowly. Formats with better
  ratios (Exomizer, aPLib, ZX0) decode bit by bit and are too slow to
  read through. TIGER's packer and unpacker are its own, written from
  the format's description. On the machine, a quick greedy search packs
  as you save; `tools/hyfs.py` packs disk images with a slower, optimal
  search into the same format, so files made on a PC come out smaller
  and read the same way.
- **Units:** a record is compressed in units of a fixed size, each on its
  own, so reading the middle of a file unpacks one unit. A unit that does
  not shrink is kept as it is. Each record's units are listed in a unit
  block ("RZ", one cluster: each unit's first cluster and its packed
  length), named from the record's entry; a record flag (bit 1) says
  the record is compressed.
- **Sizes:** the record's size stays the unpacked size; the space used
  comes from its clusters. The deskTop and Info boxes show both.
- **Writing:** a changed unit is packed again and written to new
  clusters (its size changes), then the unit block, then the
  descriptor: the order "Making a file, safely" keeps.
- **Speed and memory:** a buffer of one unit. Unpacking is quick on a
  6809 (on a floppy-speed device, faster than reading the unpacked
  bytes); packing is slower, so saving takes the time. A 6309 copies the
  back-references with TFM. On a 64K Color Computer 2 it works too, since
  HyFS is a hard drive file system and the drive already holds the swap:
  the unpacker is a small part of the HyFS module, the packer a module of
  its own loaded only to save, and the unit's buffer (2K units there)
  comes from virtual memory when the pool has no room. Slower than on a
  machine with more memory, but usable. The same unpacker serves the Kernal's and the modules'
  packing.
- **Never compressed:** swap files (kind 3: the swap file in System is
  read and written by block number, at speed, and must stay one
  contiguous extent) and the files the Kernal reads before the HyFS
  module is loaded. A swap file ignores its folder's and the volume's
  setting; asking to compress one is refused.
- **Telling the OS and the deskTop, as Windows does:** a folder entry's
  flags gain bit 2 "compressed" (the file's or folder's $1F method is not
  0), so a folder list shows it without reading descriptors. The file
  system's information call returns it with the other attributes, and
  the packed size beside the real one. The deskTop marks such files and
  folders (Windows draws their names in blue; on a black-and-white screen
  TIGER's theme chooses the mark, such as the name in italics or a small
  badge on the icon), the Info box has a "Compressed" check box with
  "Apply to the files inside too" for a folder, and a change of the
  setting is reported to the deskTop so open windows redraw.
- **Version 1 readers** leave a version 2 volume alone (the header's
  version), so a compressed file is never read as packed bytes.

## Not in version 1

More than one zone; descriptors packed several to a cluster; a folder's
hash index; per-user quotas. Each comes with a version number of its own
in the header, and a version 1 reader leaves a later volume alone.
