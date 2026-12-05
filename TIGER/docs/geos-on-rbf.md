# GEOS files on RBF (TIGER native file format)

Settled by the user on 2026-10-30 (Step 19). TIGER disks are OS-9 RBF volumes
(`tools/mkrbf.py`, read back independently by `tools/rbf.py`); this page says
how a GEOS file - directory entry, header block, VLIR records - lives inside
one ordinary RBF file, and how GEOS's track/sector numbers map onto RBF.

## Block numbers seen by GEOS apps

GEOS passes blocks around as a track and sector pair (`r1L` = track,
`r1H` = sector) and treats track 0 as "no block / end of chain". On TIGER:

    track  = (LSN / 256) + 1        sector = LSN mod 256
    LSN    = (track - 1) * 256 + sector

Track is never 0, no division is needed, and 65,280 sectors (about 16MB) are
reachable. GetBlock, PutBlock, ReadBlock, WriteBlock, VerWriteBlock and
NewDisk take this form; the floppy driver underneath turns an LSN into the
CoCo's physical track 0-34 / sector 1-18 using DD.SPT (LSN 0 is track 0
sector 1). Example: the boot track's first sector is LSN 612 = track 3,
sector 100.

## One GEOS file = one RBF file

The RBF file holds plain 256-byte sectors with **no link bytes**, so an OS-9
tool can copy the file to another disk and it still works. Offsets below
are in blocks of 256 bytes from the start of the file (file-relative, not
LSNs). All multi-byte values inside the file are low byte first, as GEOS
files are on the C64.

| Block | Contents |
| --- | --- |
| 0 | TIGER metadata (below) |
| 1 | The GEOS header block, byte for byte as on the C64 (starts `$00,$FF`) |
| 2.. | Sequential file: the data, `FD.SIZ - 512` bytes |
| 2-3 | VLIR file: the record table (below) |
| 4.. | VLIR file: the records, each starting on a block boundary |

Block 0:

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | 3 | `GEO` signature |
| $03 | 1 | version, 1 |
| $04 | 1 | flags: bit 0 = VLIR |
| $05 | 30 | the GEOS directory entry, as on the C64 (CBM type, name padded with $A0, structure, GEOS type, date, size); its track/sector fields are 0 on disk and filled in by the Kernal |
| $23 | 1 | long name length, 0 = none |
| $24 | up to 220 | long name (later steps) |

VLIR record table (blocks 2-3, 127 entries of 4 bytes):

| Bytes | Contents |
| --- | --- |
| 0-1 | first block of the record, file-relative; 0 = no data |
| 2-3 | length in bytes. With first block 0: 0 = record not in use (GEOS `0,0`), $FFFF = empty record (GEOS `0,$FF`) |

An RBF file without the `GEO` signature is shown to GEOS as a non-GEOS file
(GEOS type 0, sequential, no header block) whose data is the whole file.

## What the Kernal hands out

- Directory entry (`dirEntryBuf`, 30 bytes, C64 layout): built from block 0
  (GEOS files) or from the RBF name and descriptor (plain files).
- **First data block** (`OFF_DE_TR_SC`) = the file's RBF descriptor (FD)
  LSN, for every file. ReadFile given an FD reads the whole sequential data,
  or record 0 of a VLIR file.
- **Header block** (`OFF_GHDR_PTR`) = the real LSN of block 1, so GetBlock on
  it returns the header itself. 0,0 for a plain file.
- VLIR index (in `fileHeader` after OpenRecordFile) is made from the record
  table: each record's pair is the real LSN of its first block. ReadFile on
  such a block reads that record to its stored length.
- ReadFile resolves a block that is not an FD against the file the Kernal
  opened last (FindFile, GetFHdrInfo, OpenRecordFile, LdFile), which is how
  GEOS apps use it (SamVlir copies the index, closes the file and later calls
  ReadFile on the saved pairs).
- File data has no link bytes, so ReadByte's link-following does not apply;
  apps that walk link bytes themselves will not work.

## Names

The RBF directory name is made from the GEOS name: letters, digits and
`. _ $ -` kept, everything else (space included) turned into `_`, with
OS-9's bit 7 on the last character. FindFile matches a GEOS name against the
RBF names loosely (case-insensitive, space = `_`), then confirms against the
exact 16-character GEOS name kept in block 0.

## Disk-level calls

- GetDirHead / PutDirHead move LSN 0 (the RBF identification sector) in and
  out of `curDirHead`, returning r1 = track 1, sector 0.
- OpenDisk copies DD.NAM (up to 16 characters, padded with $A0) into the
  current drive's name buffer and sets `isGEOS` to $FF: every RBF volume
  carries the GEOS layer, so there is no separate "GEOS format" stamp.
- CalcBlksFree counts the clear bits of the RBF allocation bitmap (LSN 1..,
  1 = in use, the opposite of the C64's BAM).

## Memory

The GEOS disk buffers sit just below the Kernal, as on the C64:
`$9100` FD cache (Kernal), `$9200` block-0 scratch (Kernal), `$9300`
diskBlkBuf, `$9400` fileHeader, `$9500` curDirHead, `$9600` fileTrScTab,
`$9700` dirEntryBuf, `$971E` disk names (4 x 18). Applications get
`$3400-$90FF`.
