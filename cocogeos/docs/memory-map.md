# TIGER on a 64K CoCo 2: where the memory goes

Assessment, 2026-11-02 (the user asked: video, I/O, buffers, user space). Figures from include/memmap.inc and the
Kernal listing of this build (kernal 720K, deskTop 13.8K).

**Since 0.525 (2026-11-08):** the 6K back screen is gone. $1C00-$27FF is the 3K save-under area and the program
space starts at $2800: **22K**. The pointer's images live at $8C00 (RAM, made at start-up). The rows below are
updated; the rest of this page is the 2026-11-02 assessment.

## The whole 64K at a glance

| Range | Size | What | Notes |
|---|---|---|---|
| $0000-$00FF | 256 | Direct page | GEOS registers r0-r15 and a0-a9, the Kernal's fast variables |
| $0100-$012F | 48 | Vectors, reset stub, keyboard buffer | |
| $0130-$01FF | 208 | System state | menus, icons, dialogs, pointer save-under, clock |
| $0200-$027F | 128 | Process table | 16 GEOS processes |
| $0280-$03FF | 384 | Stack | |
| **$0400-$1BFF** | **6,144** | **Screen** (PMODE 4, 256 x 192) | what you see |
| **$1C00-$27FF** | **3,072** | **Save-under area** (0.525) | what open submenus, dialog boxes and desk accessories cover (kernal/saveunder.asm); bigger areas go to extended RAM or the program redraws |
| **$2800-$7FFF** | **22,528** | **Free pool: all program space** | 88 pages of 256 (was 76 with the 6K back screen) |
| $8000-$84FF | 1,280 | GEOS disk and file buffers | sector, file header, directory head, track/sector table, directory entry, disk names |
| $8500-$85FF | 256 | Memory manager | page bitmap (32), handles (128), utility and keyboard-mouse settings (27), the Trash's place for its accessory (trashLsn $85B6), the Clock offered (clkAsked $85B8), an accessory's answer (daReply $85FF); a few bytes spare |
| $8600-$86FF | 256 | Allocation map buffer | one sector of a disk's free-space map |
| $8C00-$8D3F | 320 | The pointer's 8 shifts (0.525) | made at start-up from one arrow; SetMsePic writes here |
| $8700-$9027 | 2,344 | deskTop caches | header icons of 32 files (of up to 64: a later page's icons are read when it is first shown), title, folder path (kept out of the deskTop module so it is smaller) |
| $9028-$91D8 | 433 | Virtual memory tables | pages, swap slots, frames, handles |
| $91D9-$91FA | 34 | Disk cache tags | which sector of which drive, its age; each drive's disk ID |
| $9200-$94FF | 768 | **Disk cache** (I/O manager) | the 3 sectors read most recently; never handed out by the memory manager |
| $9500-$97FF | 768 | **Memory manager** | moved out of the Kernal (2026-11-02); 22 bytes free |
| $9800-$BFDF | 10,208 | Kernal, low part | **101 bytes free** |
| $BFE0-$BFFF | 32 | Bus hole | unusable in all-RAM mode |
| $C000-$FEFF | 16,128 | Kernal, high part | **1,527 bytes free** (2026-11-02, the file selector moved out) |
| $FF00-$FFFF | 256 | I/O | PIAs (keyboard, joystick, sound, VDG), disk controller, SAM, CPU vectors |

**Totals (65,536):** video 12,288 (screen + back screen, 19%); Kernal 26,336 (40%); system variables, stack,
buffers and tables 5,593 (8.5%); I/O 256; bus hole 32; program space 19,456 (30%); disk cache 1,575 (2.4%), nothing unused but 5 bytes.

## The Kernal (26K), by part

| Part | Bytes | | Part | Bytes |
|---|---|---|---|---|
| GEOS file calls on RBF (files.asm) | 4,653 | | Disk driver (WD1793) | 1,258 |
| Dialog boxes | 2,321 | | Virtual memory: stubs and loader (the calls are the VM Manager module, 1K, loaded on first use) | ~330 |
| Dialog button pictures | 672 | | Start-up, configuration, panic | 967 |
| Mouse, joystick, keyboard mouse | 1,637 | | RBF volume layer | 958 |
| Pointer pictures | 320 | | Utilities (math, CRC, strings) | 804 |
| Graphics (lines, rectangles, bitmaps) | 1,897 | | Memory manager (now at $9500, outside the Kernal) | 746 |
| Patterns | 280 | | Keyboard | 676 |
| Text and fonts | 1,417 | | Text input | 632 |
| System font (BSW 8) | ~700 (measured 2026-11-07) | | Jump tables (GEOS + TIGER) | 567 |
| Menus (incl. keyboard menus) | 1,385 | | MainLoop, processes | 333 |
| Icons | 294 | | File duplicate, modules, hardware | 702 |

## Program space: the 19K free pool

| What is in it | Size |
|---|---|
| The deskTop, while resident | 15.7K (2026-11-02: 64 files; 63 pages with its data) |
| Left beside it | about 5K |
| Calculator | 5.2K (just fits, or needs the deskTop moved out) |
| Notepad | 3K |
| System Info, File Info, panels | 1-2.5K each |
| File Selector (while a box with DBGETFILES is open) | 3.2K (2K code, 1.2K list of 64) |
| An application (GEOS app or TIGER module) | the whole 19K once the deskTop is let go |
| Virtual memory frames | 8K each, taken from the pool when a program maps pages |

When a desk accessory does not fit beside the deskTop, the deskTop is let go and read back from disk when the
accessory closes (2026-11-02). Programs larger than 19K must load in parts (GEOS VLIR overlays, or TIGER's
virtual memory).

## Where room could come from

1. **The spare 1.5K at $91D9** (2026-11-02): half is the disk cache (3 sectors, the I/O manager's; the memory
   manager never hands it out), half holds the memory manager itself ($9500-$97FF).
2. **Managers out of the Kernal (done 2026-11-02):** the memory manager sits at $9500; virtual memory's calls are
   the "VM Manager" module on the system disk, loaded into the free pool on the first VM call and let go when the
   deskTop returns. Kernal free space went from 546 to about 1,650 bytes. The disk driver (I/O manager) is next.
3. **The back screen (6K)**: done in 0.525. A 3K save-under area replaces it (the user, 2026-11-08), so programs
   have 22K; docs/ui-design.md.
4. **The deskTop (15.7K)** is the biggest single user of program space. Its rarely used parts (settings box, info
   boxes, folder handling, disk commands) could become small modules loaded on demand, as File Info and the panels
   already are. Getting it under about 11K would let every accessory fit beside it.
5. **The CoCo 3** removes the squeeze: 128K/512K, the MMU maps 8K blocks, and the screen and back screen can live
   outside the program's 64K.

## A stock 64K CoCo: slimming plan (the user, 2026-11-03)

The user asked whether RAM can be cleared on a stock 64K machine: drivers that are not needed moved out, saner
defaults for 64K, features kept on disk and loaded when used. Measured 2026-11-03: the deskTop module is 16,166 bytes
(64 of the pool's 76 pages), so System Info shows "0K free of 19K" while it is open beside the deskTop. Plan, in
order of gain:
1. **The deskTop in parts** (about 5K back): its rarely used code (the settings box, the info boxes, folder
   handling, the disk commands, the clock window) as small modules loaded from the system disk when chosen, as
   File Info and the panels already are. Target: the deskTop under 11K, so every accessory fits beside it.
2. **Start-up code thrown away** (about 1K of Kernal): configuration, hardware detection (ROM, Multi-Pak, MOOH
   probes) run once; moved into a boot module that is let go after start-up.
3. **Only the drivers present stay resident**: MOOH copy and far-call code, CoCo 3 paths and the keyboard-mouse
   tables only when that hardware or setting is in use, loaded from disk otherwise.
4. **Defaults for 64K**: the file list's icon cache sized to one page of icons instead of 32, and the back screen
   kept (GEOS needs it).
A swap file does not free RAM: it only gives programs that use virtual memory (VM Test now, TigerBASIC later)
pages beyond the pool. 32K is enough for that on a 360K disk; the 720K disk can take 64K.

