# TIGER virtual memory (design, 2026-11-02)

Decided with 2026-11-02: swap **files**, not partitions; a Linux-style `free`; swap files on several drives
pooled as one; sizes in 8K steps; and a virtual address space the memory manager looks after, on the CoCo 2 as well as
the CoCo 3. Draft for review before code.

## 1. The limit, and the answer to it

The 6809 cannot stop a program when it touches memory that is not there (no page faults, on either machine; the
CoCo 3's MMU remaps but does not trap). So memory cannot be paged behind a program's back. TIGER uses the PC's EMS
answer instead: a program owns **virtual pages** that live anywhere (RAM, banked RAM, the CoCo 3's extra RAM, swap
files) and asks the memory manager to put one in a **window** in its 64K when it needs it. The bookkeeping (where each
page is, what changed, what to push out) is the memory manager's; the program only says "page N in window W".

Programs must be written for the page calls. To make up for that, the memory manager also gives unmodified GEOS
programs the parts it can do on its own (section 7).

## 2. Pages and windows

- **Page:** 8K, the CoCo 3 MMU's block size and the swap file's step. A page is identified by a **VM handle** (an
  object the program allocated) and its page number within it.
- **Window:** where a mapped page is visible; VMMap returns its address and the program always uses that address
  (never a fixed one). Placement decided for speed (2026-11-02):
  - CoCo 3: fixed 8K windows on 8K boundaries ($2000, $4000, ...); mapping is one MMU register write.
  - CoCo 2: **no copy when the page is already in RAM:** the window is simply the RAM frame the page sits in, so
    VMMap returns that frame's address (a page cached in RAM maps in a few dozen cycles). A page coming from a slower
    tier is read straight into a free frame, which then is its window; nothing is copied twice. Frames are 8K runs of
    pages in the free pool (19K, $3400-$7FFF, beside the program's own code); programs that do not need the back
    screen may give up $1C00-$33FF (6K) for more frames.
- **Lifetime:** a page is mapped (in a window, locked), cached (in a RAM frame, not mapped), or out (in a slower tier).
  A page never written is "zero": it takes no space anywhere until first mapped.

## 3. Tiers (fastest first)

| Tier | CoCo 2 | CoCo 3 | Cost to map an 8K page |
|---|---|---|---|
| RAM frame | free-pool pages not in use | any of its 512K | CoCo 2: copy, about 40 ms; CoCo 3: MMU write, microseconds |
| Banked RAM | RAM boards (docket; probed at boot) | (not needed) | bank switch or copy |
| File-backed | code and overlays: reloaded from their own file, never written to swap | same | a file read |
| Swap | `.swap` files on the drives | same, rarely needed | about 1 s from a floppy |

A changed page goes down a tier only when the tier above is full (least recently used first). An unchanged
file-backed page is simply dropped and read again from its file.

## 4. Swap files

- Name `.swap` in the disk's root (TIGER does not show names beginning with "."; RBF has no hidden attribute, every
  FD.ATT bit is in use). Made in one contiguous segment, so slot N is the file's first LSN + 32*N: as fast as a
  partition, but an ordinary file to OS-9, Verify Disk and File Copy.
- Size in 8K steps, any size the disk's free space allows. **Every TIGER disk gets a 0K stub** (the header sector
  only), so the size can be changed at any time from Settings (memory) without making anything new (
  2026-11-02). Format offers a size ("swap: 0, 8, 16, 24, 32K ..."), so a developer can ship a runtime disk with a
  ready swap file for their program. Kept between sessions, emptied (not deleted) at start-up; no writes at boot
  beyond the header.
- First sector: a header: "TIGERSWP", version, slot count, the disk's ID. Slots follow.
- At start-up and when a drive's disk changes, the memory manager looks for `.swap` on every drive and adds what it
  finds to one pool. Each pooled file is remembered by drive and disk ID; if that disk leaves its drive while pages are
  on it, TIGER asks for it back before reading ("Put the disk TIGER back in drive B: it holds swapped memory").
- Swap is best on disks that stay put: the system disk on a one-drive machine, drive B or a RAM disk on larger ones.

## 5. The calls (TIGER jump table)

| Call | In | Out |
|---|---|---|
| VMAlloc | A = pages (bit 7 set: small pages of 2K) | X = VM handle; carry set: no room |
| VMFree | X = handle | |
| VMMap | X = handle, A = page, B = window | Y = the window's address; the page is locked there |
| VMUnmap | B = window, A = 0 clean / 1 changed | the page may move out later |
| VMWindow | A = how many windows the program wants | the windows' addresses (allocated from the pool) |
| VMFarCall | X = code handle, A = segment, Y = offset | calls the routine, loading the segment first if needed |
| VMLoadCode | r0 = a module file | X = code handle (file-backed segments) |
| VMInfo | | real RAM total/used/free, extended total/used/free (for `free`) |

The existing handle calls (mm_new, mm_lock, mm_unlock, mm_dispose) stay for small blocks inside real RAM.

## 6. Tables (in $9028-$97FF, the unused 6K)

- **Page table:** 2 bytes per virtual page: tier (3 bits), changed, mapped, and the slot or frame number. 128 pages (1MB
  of virtual space) = 256 bytes.
- **Frame table:** one entry per RAM frame: page owned, age (for least recently used).
- **Swap pool:** per file (up to 4): drive, disk ID, first LSN, slots; a bitmap of free slots (1 bit per 8K slot).

## 7. What unmodified programs get anyway

- **Whole-program swapping:** the deskTop and desk accessories move out to extended memory instead of being thrown
  away and reloaded; code is dropped and reread from its file, only changed data (the deskTop's file lists, an
  application's state under a desk accessory) is written. This is C64 GEOS's own "Swap File" (LdDeskAcc), generalised.
- **The RAM expansion calls:** StashRAM, FetchRAM, SwapRAM, VerifyRAM, DoRAMOp read and write the pooled extended
  memory, so programs written for a Commodore REU work (slower on floppy swap, fast on a CoCo 3 or a RAM board).
- **Overlay cache:** VLIR records (geoWrite's and geoPaint's code overlays) are kept in extended memory after the first
  read.
- **Idle reloading:** when the user has been idle a few seconds, pages likely to be wanted are brought back one sector
  per MainLoop pass (on the CoCo 2 disk I/O stops the CPU, so never while the user works).

## 8. `free`

```
            total    used    free
RAM           64K     45K     19K
Extended     232K     40K    192K   (B: 128K, C: 96K, RAM board: 0K)
```

In TIGER info now, in the shell later.

## 9. Order of work

1. **Done 2026-11-02.** Swap files: the 0K stub on every disk (mkdsk, Format), found and pooled (SwapScan, VMInfo),
   `.` names hidden, sizes set in geos > Swap Files... (8K steps, one piece), totals in System Info.
2. **Done 2026-11-02.** Pages and frames (VMAlloc, VMFree, VMMap, VMUnmap), least-recently-used eviction, the VM Test
   app. "Put the disk back" request: done 2026-11-02 (OK looks again, Cancel fails the call). Still to do: a banked-RAM tier.
3. Whole-program swapping for the deskTop and desk accessories.
4. The RAM expansion calls on the pool; the overlay cache.
5. VMFarCall and file-backed code segments.
6. Idle reloading. CoCo 3: the MMU tier (with Level 2).

Where the code lives (2026-11-02): the calls are the **VM Manager** module (apps/vmmgr.asm, about 1K) on the system
disk. The Kernal keeps four stubs and a loader (kernal/vmstub.asm): the first VMAlloc/VMFree/VMMap/VMUnmap loads the
module into the free pool (letting the resident deskTop go if need be), EnterDeskTop frees it. The module reaches
Kernal internals through build/coco2/ksyms.inc (tools/ksyms.py). The tables stay at $9028-$91D8.

## 10. Virtual registers and far calls (decided with 2026-11-02)

Agreed in a brainstorm on the hardware's limits. The 6809 cannot restart an instruction, so no hardware (not even a
cartridge board watching the bus) can make data paging invisible: an access to an absent page would complete with
garbage before any interrupt or HALT took effect. Calls, however, can be caught. So, in the spirit of GEOS's r0-r15
(zero-page bytes plus a convention), TIGER adds memory-based registers in the direct page ($70-$7F, free):

| Register | Bytes | What |
|---|---|---|
| w0-w3 | 1 each | Window registers: the virtual page in window n ($FF empty). Modelled on the CoCo 3 MMU's registers ($FFA0-$FFAF): write one, then `jsr VMSync`. CoCo 3: copied to the MMU (microseconds); CoCo 2: the page is found or loaded into a frame. |
| v0-v1 | 3 each | Stream registers: a virtual cursor (handle, page, offset). VGetByte / VPutByte / VSeek advance it and cross page boundaries, so a program like TigerWrite reads and writes its document as a stream and never sees pages. |

Far calls use SWI3 (free on the CoCo; OS-9 takes SWI2): `swi3 / fcb segment / fdb offset`. The handler loads the
segment if needed and jumps; the return goes through a stub that reloads the caller's segment if it was pushed out
(Borland VROOMM's answer to the overlay return problem). 6809 position-independent code means a segment runs from any
frame without relocation.

- The registers are part of a program's state: saved and restored with r0-r15 when a desk accessory opens over an
  application. C64 GEOS programs never touch them.
- **Tools (custom compilers and linkers where needed):** a TIGER
  linker splits a program into segments from tags in the source and turns cross-segment calls into SWI3 far calls, so
  code paging needs no hand work. Data stays explicit (handles, the window registers or the stream registers).
- **Keep the CoCo 2 lean (on feature creep):** the Kernal holds only the registers, VMSync's stub and the
  SWI3 handler; the rest stays in the VM Manager module, loaded when used. A 128K CoCo 3 carries everything easily.
- **Hardware:** no 6309 and no RAM expander (the machine, and the target: TIGER must not need them).
- **Open:** CoCo 2 page size. The 8K size is the CoCo 3 GIME's hardware block; the CoCo 2 has no MMU, so its
  software pages can be any size (2026-11-02: as small as 512 bytes or 1K, by performance). Smaller pages:
  more frames in the 19K pool, less thrashing, less read for a small change; larger: smaller tables (2 bytes per page:
  1MB of virtual space is 256 bytes at 8K, 2K at 1K) and fewer, longer disk transfers. To be timed in the simulator
  (512, 1K, 2K, 4K, 8K) when the stream registers are built; the CoCo 3 groups pages into 8K blocks.
- **Order:** data first (window and stream registers: TigerWrite is large in data, modest in code), then SWI3 far calls
  and the linker (step 5).

### Stream registers: built 2026-11-02

- **Where:** $71-$73 turned out to be taken (Color BASIC's RSTFLG/RSTVEC, TIGER's reset hook), so the registers sit
  at **$74-$7F**: v0 $74-$77, v1 $78-$7B, w0-w3 $7C-$7F (include/geosregs.inc). A stream register is **4 bytes**
  (one more than first planned): the VM handle, then a 24-bit byte position, big endian, so a program seeks by
  writing the position (no VSeek call needed) and a handle of up to 64 pages (512K) is addressable.
- **Calls (TIGER jump table, appended):** VGetByte (X = v0 or v1 -> A), VPutByte (X, A), VRead / VWrite (X, r0 =
  memory, r1 = count; r0 left past the bytes, r1 0), VFlush (X: unmap the stream's page). Errors: carry set, X =
  INV_RECORD (past the handle's pages, no such handle), INV_PARAM (X not v0/v1), or VMMap's. Like other disk-using GEOS
  calls they may change r0-r4 (a page coming from swap is read with the disk calls); VRead/VWrite keep their own
  place and count and leave r0/r1 as described.
- **How:** in the VM Manager module (apps/vmmgr.asm; the Kernal has five more stubs). Each stream keeps the page its
  position falls in mapped (state at VM_SS $85EE-$85F7: handle, page, address, written); moving off the page unmaps
  it (changed if written) and maps the next. Two streams on the same page share it (the second's unmap only passes
  its written flag on). VMFree forgets a stream's page on that handle; EnterDeskTop (vm_reset) clears both.
- **Desk accessories:** LdDeskAcc saves $74-$7F with the application's state and RstrAppl puts them back.
- **Speed:** a byte call goes through the Kernal stub and the module (~150 cycles); VRead/VWrite copy a page's worth
  per mapping, so bulk data should use them.
- **Verified:** VM Test now also writes 512 bytes by VPutByte (v0, across the $4000 page boundary) and 33 blocks of
  256 by VWrite (across $6000), then reads all back through v1 (VGetByte, VRead) and checks every byte, with the
  pages going through a 64K swap file.
- **Window registers and far calls: built 2026-11-03** (below).
- **Kernal space:** the low part is down to 55 bytes free; the module stubs (modstub.asm) should move to the high
  part (1,493 free) before the next additions there.

### A program bigger than the map (2026-12-22)

apps/bigcode.asm with tools/mkbigcode.py is a worked example: ten code segments, about 80,000 bytes, in the records
of a VLIR file. The program loads them with VMLoadVLIR (r0 = the name, r1 = 0), puts the handle in vmCode, and calls
with `swi3 / fcb segment / fdb offset`; it restores vmCode and calls VMFree when done. Each segment is position
independent and at most 8K.

**Building the segments (2026-12-23):** `tools/mkfar.py --auto` takes one assembly source and cuts it into segments
itself. Write plain `lbsr`, `bsr` and `jsr`; a call that ends up crossing segments becomes a far call. `export label`
names the routines the main program calls; the include file gets `label_SEG` and `label_OFF`.

- It cuts only where control cannot run on (after rts, rti, jmp, bra, lbra, `puls ...,pc` or data).
- Code that branches to, or takes the address of, something (tables, data, jump tables) stays in the same segment as
  it. Data used by many routines therefore pulls them together.
- It stops the build when such a group is over 8K, when a routine called from another segment reads or drops its
  caller's stack (arguments or the return address: the far call moves them), or when code is not position independent.
  The stack check reads the code in order and can miss a case that only one branch reaches.
- Addresses made from plain numbers, and labels built inside macros, are not seen.
- Each far call costs time, and on a 64K machine may load a segment from disk.

Without `--auto`, each source is one segment and `farcall label` marks the calls. tools/mkbigcode.py builds Big Code
with `--auto`, byte for byte as the hand-made version. tools/test_mkfar.py runs random programs whole and split.

Run in XRoar (`make build/coco2/bigcode.dsk`): all ten segments ran and their sum was right, on a stock 64K Color
Computer 2 with an 80K swap file and on one with a MOOH. From the double-click to the result, floppy loading
included: about 140 s on the 64K machine, about 40 s with the MOOH (to the nearest 4 s).

A call names its segment: a plain `jsr` or `jmp` cannot leave the segment it is in. That is also why a trap on
an empty code slot (SWI) would add nothing here: the address jumped to does not say which segment was meant.

## 11. The MOOH cartridge: virtual memory's RAM tier (built 2026-11-02)

Tormod Volden's MOOH (512K, a CoCo 3-style MMU, an SD card; emulated in XRoar as `cart mooh`) and
asked for it after the stream registers, as GeoBASIC may need it for testing. Registers from XRoar's mooh.c (written
by Volden): 64 blocks of 8K; task registers $FFA0-$FFA7 / $FFA8-$FFAF (6 bits, readable); $FF90 bit 6 MMU on,
bit 3 constant RAM; $FF91 bit 0 the task. Block $3F in $0000-$DFFF is the CoCo's own RAM; $E000-$FEFF is always the
cartridge's while the MMU is on; the VDG shows only the CoCo's RAM.

- **Found at start-up** (kernal/hw.asm mooh_init, before anything else): a task register written and read back
  ($15, $2A; nothing answers at $FFA0 on a plain CoCo 2). Then every 8K is the CoCo's own ($3F) except $E000-$FEFF,
  which gets block $3E: on a cold start the Kernal's top part is first copied there (through the empty free pool,
  MMU off, then on); after a reset (the MOOH turns its MMU off) a warm start maps $3E back as it was, the running
  Kernal, just as the CoCo's own RAM would keep it. moohN ($85F8) = 62: blocks 0-$3D for virtual memory.
- **Extra RAM, not swap (2026-11-03):** the MOOH's 512K is RAM and is reported as such: System Info
  shows it as "Extra RAM" (its K and how much is free), apart from "Swap", which is only the swap files on storage
  devices. On a CoCo 3 the internal 128K/512K is plain RAM ("RAM") as well. Internally the VM Manager still numbers
  the MOOH's blocks with the swap slots:
- **Slot numbering:** the MOOH's blocks are slots 0-61, before the swap files' (VMInfo counts them; slots are taken
  lowest first, so the MOOH fills before any disk). VMMap/eviction copy a page between its RAM frame and its block
  through a window: an 8K segment of $2000-$7FFF that the frame does not touch, mapped to the block 256 bytes at a time
  with interrupts off (mooh_xfer, in the Kernal's top part: the window can hide the free pool, where the VM Manager
  runs; found the hard way, a crash on the first try).
- **Verified (tools/simboot.py --mooh, a model of the MOOH after mooh.c):** boots; VM Test with no swap file passes
  (pages and both streams; 0 sector writes); a reset with the MOOH comes back to the deskTop (warm start).
- **Later:** mapping a page straight into a program's 8K window (no copy) once programs reserve aligned windows (the
  window registers w0-w3); the SD card (65SPI at $FF6C-$FF6F) as a drive; the CoCo 3 driver shares the register model.

## 12. Window registers and far calls (built 2026-11-03)

- **Window registers w0-w3 ($7C-$7F):** each holds a virtual page's number ($FF none), as the CoCo 3 MMU's registers
  hold block numbers. **VMPage** (A = handle, B = page -> A = its number) gives the numbers; **VMSync** makes the
  windows hold what the registers say: a window whose register changed lets its old page go (as changed: a window is
  memory the program may have written) and maps the new one; **wAddr** ($91E5, 2 bytes per window) says where each
  is. Carry set: X the error, A the window. State: VM_WC ($91ED-$91F0). Two windows on one page share it.
  On a CoCo 2 without a MOOH a window is a RAM frame in the free pool, and the pool beside a program has room for
  about one 8K frame: one window at a time in practice (two need 16K free).
- **Far calls:** `swi3 / fcb segment / fdb offset`. Segments are the pages of the handle in **vmCode** ($91FA), each
  8K (or 2K, from a handle of 2K pages; 8K on a MOOH or Color Computer 3) of position-independent code. Since
  2026-12-27 the code is the module "Far Calls" (apps/farcall.asm): the first far call loads it (kernal/modstub.asm
  fc_swi3) and it takes the SWI3 vector, until EnterDeskTop lets it go. The routine runs with the caller's registers;
  its RTS comes back through fc_ret. Calls nest (6 bytes of stack each). fc_cur ($91FB) / fc_base ($91FC) are the
  segment running and where.
  - **A segment that waits for a call comes back at the address it left.** So its own BSRs may be open, and the
    Kernal may hold an address in it, while other segments run: a menu's or a dialog box's routine may make far calls.
    Its frame is its *home* until its first call has returned (fc_cnt, vmcommon.inc). When there is no memory for
    another frame, a segment goes in the home used longest ago; one frame is enough.
  - **Data may borrow a waiting segment's frame** when no other is free. So a segment lets go of the pages it mapped
    (VMUnmap) before it returns; if data is still mapped in that frame, the caller cannot come back: panic.
  - A callee that cannot be mapped: the call is skipped, carry set, X the error. Code pages are let go as unchanged
    (no self-modifying segments).
  - A call between two segments in memory reads the VM tables itself: about 1.4 ms with its return on a stock machine
    (tools/check_far.py times it).
- **Two bugs found by the tests and fixed:** (1) a page read back from a swap slot kept its "has a copy" flag while
  its table entry's second byte, shared between slot and frame, now held the frame; dropped unchanged later, it was
  read back from slot 0. Now a page read from its slot frees the slot and is written out again when it leaves its
  frame. (2) dc_init cleared $91D9-$91F9, wiping the window state between the cache tags and IDs.
- **Verified (simboot --mooh, and with a 64K swap file):** VM Test: pages, both streams, window 0 holding page 0 then
  page 5, and a far call into segment 0 that far-calls segment 1 (A: 40 -> 43), the two segments sharing the one
  frame, so the return maps segment 0 back from extended memory.
- **Cost of fix (1):** every page that leaves its frame is written again, even unchanged (the swap file run of VM
  Test now takes ~650 s simulated instead of ~300). The cure is a slot table of its own (128 bytes) so an unchanged
  page can be dropped; wanted when there is room.
- **Later:** the far-call state saved with a
  desk accessory; MOOH direct mapping (no copy) for windows.

## 13. The CoCo 3's own RAM in Level I (built 2026-11-03)


- The GIME's MMU is the MOOH's (same task registers at $FFA0-$FFAF, $FF90 bit 6, $FF91 task), so the MOOH's RAM
  tier serves the CoCo 3 too. The Kernal's start-up (cc3_init, from mooh_init) tells them apart by the GIME's
  palette registers ($FFB0 reads back on a CoCo 3 only), sets $FF90 = $CC (CoCo-compatible video, MMU on, $FExx
  constant, SCS for the disk controller), maps task 0 as BASIC does (blocks $38-$3F) and sizes the RAM through
  segment 3: 128K gives blocks $30-$37 (8 x 8K), 512K gives $00-$37 (56 x 8K).
- memmap: **mmuKind** ($85F9: 0 none, 1 MOOH, 2 CoCo 3) and **moohB0** ($85FA: the first block, $30 on a 128K
  CoCo 3); moohN is the block count as before. mooh_xfer adds moohB0 and, on a CoCo 3, puts back block $38 + the
  window's segment (the MOOH's own RAM is block $3F in every segment).
- Nothing else of the CoCo 3 is used in Level I: same 256 x 192 VDG-compatible screen, 0.89 MHz, no GIME video or
  interrupts. Those are Level 2's.
- System Info on a CoCo 3: Computer "Color Computer 3", RAM "512K" (or 128K), Extra RAM "448K internal, n free".
- Simulator: `simboot.py --coco3 128|512` models the GIME's MMU and palette only (class Gime); the 64K at blocks
  $38-$3F is the bus's own RAM.

## 14. Decided 2026-11-09: the NX32, parking the deskTop, extended memory in every program

- **The NX32: on hold** (2026-11-09: more a 32K upgrade for the Dragon 32 than a full expansion like the
  MOOH; kept for the Dragon build). As found: (Tormod Volden's RAM cartridge, as XRoar emulates it, src/nx32.c): 32K banks (1, 4 or 16 of them:
  32K to 512K) that replace $8000-$FEFF while the SAM is in map type 0 (ROM mode) and the cartridge's map is on.
  Writing $FFBF with the bank number in the data turns the map on at that bank; writing $FFBE turns it off. It also
  carries an SD card interface at $FF6C-$FF6F and can carry a Becker port. TIGER runs in map type 1 (all RAM), with
  the Kernal at $9500 and up, so it reaches the NX32 the way it reaches the MOOH: as a copy tier. A small
  routine below $8000, with interrupts off, switches to map type 0, maps the bank, copies a page to or from
  low RAM, and switches back. It joins the MOOH as a RAM tier for virtual memory and the disk cache, detected at
  start-up.
- **Parking the deskTop:** when a desk accessory needs more room than the pool has beside the deskTop, the
  deskTop's pages go to the fastest tier there is (the MOOH, the NX32, else the swap file) and come back as they were
  when it closes: no reload from the disk, no listing or menus read again. Without any of them it is let go as now.
- **Programs assume extended memory and swap are there** (2026-11-09: needed when a CoCo 2 program
  runs on a CoCo 3 under TIGER Level 2): written against VMAlloc/VMMap from the start, never against a fixed
  amount of RAM; coding rule 13 in the design document.
- **Every program on TIGER's disks uses extended memory when it needs it** (2026-11-09): what fits in the 64K stays there; only what does not goes to pages (VMAlloc/VMMap). Fonts first
  (a large size's record), then Notepad (more pages), Tora (its frames), the deskTop (more than 64 files, its icon
  cache), the Calculator and the rest.

### Parking the deskTop: what the work needs (found 2026-11-09, before starting)

- **Why VM alone cannot help a desk accessory:** VMMap puts a page in an 8K RAM frame of the free pool. Beside the
  resident deskTop a stock 64K CoCo 2 has about 4 free pages (1K), so no frame exists while the deskTop is there;
  virtual memory serves applications (which replace the deskTop) but not accessories. Parking the deskTop is what
  frees frames for them.
- **Kernal room:** none to spare. The high part's last free bytes are taken by the floppy driver placed after it
  (mkkimg stops the build past $FEEE); the low part has 12, the memory manager 4. Room to find first: the 22 module
  call stubs in modstub.asm (VM Manager 12, Video 6, File Selector 4) are 6 bytes each; a 3-byte form (BSR to one
  dispatcher, then the routine's number as a byte read from the return address, as tk_go does) saves about 56.
- **Where the code runs:** the VM Manager module cannot do the parking (it would itself need pool room, which is
  the problem). Park: a small routine kept in the deskTop module, called by LdDeskAcc through a hook, copies the
  deskTop's pages to the MOOH (mooh_xfer) or the swap file's slots (rbf_write_lsn) and marks its pages free in the
  page bitmap, keeping its handle. Unpark (RstrAppl, after the accessory's pages and the modules it loaded are let
  go): a short loop in the Kernal marks the same pages used again and reads them back, then returns into the
  deskTop as RstrAppl does now; if any page was taken meanwhile, or nothing was parked, EnterDeskTop reloads it
  as today.
- With a MOOH the Disk Cache module already makes the reload quicker (the deskTop's file and its folder reads
  come from extended RAM); parking matters most for the swap-file setups.

## 14. Backed pages (built 2026-12-23; provisional call)

A handle's pages can live in runs of sectors, such as a file's, instead of swap slots. No swap file is needed and
nothing is copied: a page is read from its sectors when mapped, written back there only when changed, and otherwise
dropped. This is the paging side of memory backed by HyFS files.

- **VMBack (2026-12-26; the system's own, not in the jump table):** A = the handle, r0 -> the drive (0 = A), the
  number of runs, then each run as first sector (3 bytes) and sectors (3 bytes). Every page of the handle must be
  unused. Page p is then sectors 32p to 32p+31 of the runs; a run may end inside a page. It is kept from programs
  because a wrong run list writes over other files. VMAlloc with A = 0 is an error again.
- **Small pages (2026-12-26):** VMAlloc with bit 7 of A set makes a handle of 1-64 pages of 2K instead of 8K. A
  frame holds 8 pool pages instead of 32, so one fits on a 64K machine where an 8K frame does not. VMMap, VMUnmap,
  VMFree and VMFlush work as for any handle; the size belongs to the handle, and a frame carries its size (the
  frame table's byte 3), so frames of both sizes share the pool and are evicted one for the other. Swap slots of
  small pages are quarters of an 8K slot (slot number = 4 x slot + quarter). Streams, windows and SWLoad are not
  for small handles.
- **VMFlush (2026-12-26; public):** A = the handle. Changed pages still in frames are written to their runs. A
  mapped page counts only for what an earlier VMUnmap told. On memory with no backing it does nothing.
- **Limits:** 4 handles backed at once, 16 runs each, sector numbers of 16 bits. No disk ID is checked: whoever backs
  a handle keeps the disk in place and the runs where they are.
- **VMFree writes nothing:** a changed page still in a frame is lost. That suits temporary memory; a file to be kept
  needs VMFlush first.
- **On a MOOH or Color Computer 3** a backed page is used through a RAM frame, not mapped as a block.
- **Test:** `make build/coco2/bktest.dsk`, then `tools/check_backed.py` (and `--mooh`). Not yet tried: the stream and
  window registers or far calls on backed pages, a hard drive, or a Color Computer 3.

## 15. Big handles (built 2026-12-26; far memory)

A handle of up to 32752 pages of 512 bytes (16376K), whose place is computed rather than looked up, so no page table has
to hold it (a table of 8192 pages does not fit in the Kernal's RAM).

- **VMAllocW (public, jump table):** X = pages of 512 bytes (1-32752) -> A = the handle. Up to 256 pages it first tries
  an ordinary small handle (of ceil(X/4) pages of 2K; its VMMapW and VMUnmapW then work in 512-byte units). Otherwise the handle lives in a **HyFS temporary file** (docs/hyfs.md, "Temporary files"): one file a program, made at its first big handle (HyTemp) on the first hard drive that takes one, one record a big handle (so 4 handles, records 0-3), grown to the handle's size (HyGrow: the extent is the bitmap sectors, one bit a page, written yet, 2048 pages a sector, then 2 sectors a page). The record's runs (HyRuns, up to 6, read through diskBlkBuf: a buffer in the MOOH's window is not filled; 24-bit first sectors) are kept in the handle's entry, and a page's sector is found by walking them; the sectors are read and written as they are on the disk (the HyFS module's raw sectors), one run at a time. Pages never written read as zeros; the bitmap sector is kept in the module (written through). VMFree keeps the record (its clusters reused by the next big handle, grown if it is short); the file is deleted (HyDel) when the last big handle is freed and when the program ends (vm_reset), and a crash is cleaned up by the next HyTemp on the volume.
- **VMMapW / VMUnmapW (public):** A = the handle, X = the page of 512 bytes (0-32751), Y = changed on unmap -> VMMapW: Y = the
  address. They also take ordinary handles with a page below 256.
- **VMMap, VMUnmap, VMBack refuse a big handle** (the page byte cannot name its pages). VMFree gives the extent back;
  VMFlush writes its changed pages.
- **Spans (2026-12-26):** a frame holding big pages is marked in the frame table and has a 6-byte record (handle,
  first page, count, mapped mask, changed mask). It holds 1 to 4 adjacent pages of 512 bytes, as memory allows: a fault
  takes 4 (aligned, 2K), else 2, else 1, never fewer than the free pool less a reserve of 8 pool pages (2K) allows
  for the larger sizes, and never overlapping a page already in a frame. A single page takes a frame as before, even
  into the reserve. Frames, ages and eviction are the ordinary ones. Unmapped pages of a span are written back
  (changed ones only) when the frame goes.
- **Limits:** the volume must be HyFS with 256-byte clusters on a hard drive (a swap file on an RBF drive no longer holds big handles); sector numbers are 16 bits in the Kernal's calls but 24 on the disk. At most 4 big handles at once (one record each), and a record in at most 6 runs. HyFS's calls load the "HyFS Memory" module (4.4K, 18 pool pages in one piece) for each call, so a handle on HyFS is made while that much is free.
- **Room:** the VM Manager with the sliding text was about 9.7K with its data (38 pool pages), too big for the 8K
  block a window library gets on a MOOH or Color Computer 3, so it took pool pages, and beside the HyFS driver, the
  I/O Manager and the running program a frame (2 pages) did not fit ("insufficient space", error 3, at the first
  VMMapW of a big handle). The sliding text (SWOpen, SWRead, SWInsert, SWDelete, SWPack, SWLoad) is now a module of
  its own, `VM Text` (apps/vmsw.asm, 1.6K, loaded at the first of those calls, in the pool): the manager is 6.8K of
  code and 0.8K of data, so it loads into its block and takes no pool page there. The jump-table addresses are the
  same; the module's calls go through the manager's stubs, and one more stub (k_VMNfIO, not a public call) does
  the stream read or write it needs with no frame taken.
- **The manager's resident part (2026-12-27):** the stream registers' code (VGetByte, VPutByte, VRead, VWrite, VFlush
  and the k_VMNfIO read or write) is a module of its own, `VM Streams` (apps/vmstream.asm, 0.9K with its two 256-byte
  piece buffers), loaded at the first stream call and let go at EnterDeskTop. The manager keeps a six-byte trampoline
  for each in its export table (so every address in the jump table is the same) that goes to it through its
  descriptor; the module reaches the manager's page-table, slot and I/O routines (`vm_pte`, `vm_salloc`,
  `vm_sfree`, `vm_sio`) through the manager's descriptor, so it works with the manager in a window block as in the
  pool. The first and count of the piece being moved (`pv_pc`, `pv_np`) are two bytes of fixed RAM both share
  (`VM_SHARE`, memmap.inc). The manager is 6.6K as a result. `tools/check_stream.py` (apps/sttest.asm, with
  `--mooh` only: no swap needed) runs the stream calls with frames across page boundaries; `tools/check_sw.py
  --mooh` runs them with pieces only.
- **Swap slots of small pages (fixed 2026-12-27):** a 2K page's quarter of a swap slot was never given back, neither
  when the page was read back in nor by VMFree, so a swap file filled up for good until the program ended.
  `tools/check_vmfree.py` (apps/lftest.asm: 16K written, read and freed eight times beside 24K of swap) checks it.
- **How much fits on a stock 64K:** the swap file plus the 2K frames in the pool: 28K with the 360K disk's 24K file.
  Linear Test wants 40K, so it needs the 720K test disk (64K of swap) or a MOOH.
- **Ordinary handles on a HyFS drive (2026-12-27).** A HyFS drive has no swap file, so an ordinary handle's page (8K,
  or 2K for linear memory up to 128K) that finds no MOOH block and no swap slot goes to the program's HyFS temporary
  file: record 4 for 8K pages, record 5 for 2K pages. There are 128 virtual pages in all, so each has a fixed place
  (page x 32 or x 8 sectors in) and nothing is given out or taken back. In the page table its slot is `HY_SLOT` + the
  page. VMAlloc makes the room, before frames take the pool, and only when all the pages promised so far do not fit
  the MOOH's blocks and the swap files; so on a HyFS drive VMAlloc uses the disk and `diskBlkBuf` (r0-r15 are kept).
  The file goes when the program ends, or when a big handle is freed and no handle is left.
- **HyFS's calls without File Tools (2026-12-27).** The manager loads "HyFS Memory" for HyTemp, HyGrow, HyRuns and
  HyDel itself and calls the HyFS module (+17), and gives idle frames back first. File Tools (14 pages) and it (18)
  did not both fit beside a program on a stock 64K, where a big handle now works. It still needs 18 pages in one
  piece: a program with VM Text (SWOpen) leaves two pieces of 13 and 12, and gets no file.
- **VM Load (2026-12-27):** VMLoadVLIR and VMBack are the module `VM Load` (apps/vmload.asm, 0.6K, 3 pool pages), read
  in for the call and let go when it returns. Its descriptor and name are built on the stack, so the Kernal holds
  nothing for it but two more entries in the manager's table (`vm_piece_mx` and `bk_set`, its calls back). VMBlock stays
  in the manager: the Kernal's far calls use it. The manager is 6.6K. `make build/coco2/bigcode.dsk` with a HyFS drive as
  IDEHD runs 80,000 bytes of code on a stock 64K, its 8K pages in the temporary file.
- **Tests:** `tools/test_linmem.py` (the library against a model, handles up to 4.7M); `tools/check_hyfsbig.sh` (a
  3000K handle in a HyFS temporary file, `--sectors` makes the volume big enough);
  `make build/coco2/hyfsbig.dsk` for the test disk; `tools/check_sw.py` (apps/swtest.asm: the sliding text, on a
  stock machine and with `--mooh`).

## 16. Programs in banks (built 2026-12-27)
A program's code can stay in its own file and run from there, with a small part of it in the 64K. The source is an
ordinary module's; `tools/mkprog.py` divides it. No swap file is used, and the same file runs on a stock 64K, a MOOH and
a Color Computer 3.

- **Applications and desk accessories (Settings' panels too).** One of each can have its code in banks at a time. Not
  yet: libraries, and modules a program loads itself. The deskTop, with what was the module File Manager, is one
  program in banks since 2026-12-28 (below).
- **Making one:** `make build/coco2/banks/NAME.mod` for `apps/NAME.asm` (or `tools/mkprog.py -Iinclude -Ibuild/coco2
  -Iapps -DTARGET=2 apps/NAME.asm OUT.mod`), then the .mod goes on a disk as any program's. `--report` lists what stayed
  in the 64K and why.
- **What stays in the 64K:** all data; code that uses its caller's stack, changes itself or runs in an interrupt; branch
  tables; and what the source names with `resident LABEL[,LABEL]`. A routine whose address is taken (menus, icons,
  vectors) moves out, and a stub of 6 bytes stands for it, so the Kernal can call it: nothing need be marked.
- **What the source must do:** as any module it is position independent; and a page mapped with VMMap is let
  go (VMUnmap) before the routine returns.
- **A desk accessory:** the tool knows one by its RstrAppl. A far call finds out whose it is (`which`, apps/farcall.asm):
  one made in the running piece belongs to that piece's program, one in a resident part to the program whose it is.
  `cd_d` has the accessory's handle, vmCode stays the application's. Its first far call puts `fc_out` in the place of
  LdDeskAcc's return; there, after RstrAppl, "VM Bank" (A bit 7) frees all it had, and the piece that ran before is back
  at its address. With no MMU the deskTop waiting under it may go, as for a module, and is read again after it.
- **The picture under an accessory** ("TW" before its start): divided, its mark is "Tw". With no MMU that picture is not
  kept in the pool when the program under it can redraw (`recoverVector`): up to 13 pages, which the accessory's code and
  the UI Library need. **An application should set recoverVector to a routine that draws its whole screen;** without one
  the picture is kept as before, or lost where it finds no room.
- **Speed:** a call from one piece to another takes about 1.6 ms on a stock 64K when both are in memory (1 ms with an
  MMU), else a read of 2K from the drive. Menus, boxes and drawing show no difference. Code that calls back and forth all the
  time does: Chess divided answers in 40 to 90 seconds from a HyFS drive on a stock 64K, where whole it takes about 4 (with
  a MOOH: 4 at most). **Keep such a loop in one routine group or name it `resident`; and leave a program whole that fits well.**
- **The file:** the module, then from the next whole sector banks of 8K. A bank is one unit of 8K, or (as mkprog.py makes
  them) four units of 2K, whole in themselves. A unit's last two bytes are the place in it of a list (0: none) of the
  addresses of the resident part in it: each byte the distance to the next address's high byte (from -1), 255 only a step
  of 255, 0 the end. The resident part begins on a page, so its page is added to that byte.
- **The call:** VMLoadVLIR with r0 = 0, as the program starts. A bit 0: units of 2K; bit 1: the program makes no other VM
  call. It sets vmCode, whose bit 7 (`CD_PCS`) says that pages are 8K while far calls count pieces of 2K. -> A = the
  handle, B = its pages. mkprog.py writes this call, and a box "Not enough memory for it." if it fails.
- **With no MMU** nothing is read then: a page is backed by the file, read into a frame when called and corrected there
  (`cd_fix`). It is never written. When the pool has no room for something else, frames with code that neither runs nor
  waits are given up (`fc_give`, apps/farcall.asm).
- **With a MOOH or a Color Computer 3** the blocks are filled once, at that call (`vb_fill`); no frame is used.
- **More code than blocks** (2026-12-30; a Color Computer 3 with 128K has three): what found no block stays in its file. When
  a far call needs it, VMBlock reads it into a block (`ci_in` in vmmgr.asm), in place of code that nobody waits in: not the
  segment that runs, nor one a far call on the system's stack goes back to, as a library called from there may have noted its
  block. That one is read again when it is next called. It needs one page of the pool while it reads. If every block's code
  waits, a frame in the pool is asked for as before.
- **"VM Bank"** (apps/vmbank.asm, 1.0K) does the call, read in for it as "VM Load" is.
- **"VM Core"** (apps/vmmgr.asm with `VMCORE`, 1.9K) is loaded in place of the VM Manager (7.1K) on a machine with no MMU
  when bit 1 is set: code only, no data (VMAlloc answers INSUFF_SPACE), no swap. It takes a second frame only when the
  Display Manager is loaded or still fits; for the deskTop always a second, and a third only then. mkprog.py sets the bit when the source makes no VM call; `--full-vm` prevents it.
- **Pieces that wait** are in a list of 16 (`FC_WT`), application and accessory together: a chain of far calls through
  more than 16 different pieces is refused (carry set, X = INSUFF_SPACE).
- **Fixed on the way:** on a MOOH or Color Computer 3 the VM Manager's tables were not cleared when a program ended, so
  each that left without VMFree kept its handles until the next cold start; the manager's search for a frame counted wrongly after the first, so only two of the four frames
  were ever used and a wrong one could go back to the pool; the windows' registers started as page 0, not as none; and a
  far call that finds no room for its module has an idle 8K frame put away first.
- **Background tasks (2026-12-28):** a task may be in banks as the program is, and Yield, Sleep or end in a piece. Give
  Spawn the routine as always: it gets its stub. A task lets go what it mapped (VMUnmap) before it yields or sleeps.
  With no MMU a piece stays at its address until everyone who waits in it, program or task, has returned: `fc_ctx`
  (memmap.inc) says who runs, one bit each ($80 the program, $40-$08 the tasks), and an entry of `FC_WT` has the bits of
  those who wait, beside its frame. The list has no gaps, whatever the order they return in. The scheduler keeps the
  piece each one is in, and has the far calls put it back (`back`, six bytes before their first routine). A task that
  ends or is killed gives up its places. The 16 places are for the program and its tasks together. **Keep a task's loop
  in few pieces:** with no MMU each turn may read the drive, for the task's piece and then the program's.
- **Tests:** `tools/check_tkbank.py` (a program and three tasks in ten pieces), `tools/check_banks.py` (two programs, divided and whole, must look the same).

### The deskTop in banks (2026-12-28)
- **What it is:** apps/desktop.asm includes the routines of apps/fm, which were the module "File Manager" (its loader and
  run-time relocations are gone). 15.8K, of which 5.5K stays in memory: 23 pages, where the deskTop had 51 and File
  Manager 17 more whenever it was wanted. Two frames and the UI Library fit beside it on a stock 64K started from HyFS.
- **Another program starts from it:** `vm_gone` (kernal.asm) gives back its pieces, VM Core and the far calls. The
  resident part stays while there is room; EnterDeskTop starts it again from the same file (`dt_r1`).
- **An accessory over it asks for memory** (VMAlloc, VMAllocW, or VMLoadVLIR without bit 1): VM Core has none, so the
  deskTop goes, VM Core with it, and the whole VM Manager comes (`vm_up`). The deskTop is read again after the accessory.
- **A drive's icon:** one click opens it, so the second press of a double click there is passed over (dt_obj_arm).
- **TIGER's own disk cannot be ejected** with no MMU: the code is read from it as it is wanted.
- **The 156K disk** carries the VM modules for it, without Calculator, File Info, Rename
  Disk, Verify Disk and the panels Display, Keyboard Mouse, Joystick and Thistle.

### Which routines share a piece (2026-12-28)
A program whose routines are badly spread reads its file all the time: the deskTop's first division took 10 seconds an
icon. mkprog.py now
- counts a call in a loop as many, and puts a copy of a small routine that calls no others in each piece that uses it;
- takes a measured run: `--profile FILE`, "from to count" a line. Make one with `--map` (where each routine is) and
  `tools/traceprof.c`, which reads XRoar's trace of the program on a machine with no MMU:
  `xrdev.py DISK SCRIPT -- -trap seconds=N -trap-trace | traceprof MAP > PROFILE`. The deskTop's is
  apps/desktop/desktop.prof (595 steps from piece to piece without it, 112 with it, in the same session). A program in
  banks/ takes `apps/NAME.prof` if there is one: Chess's (259 steps, then 24). Without one the tool guesses from loops
  and calls: **measure a program that thinks or draws much.** A profile may be old: names no longer there are passed over;
- tries several layouts, moves routines about while that is a gain, and keeps the best;
- keeps in memory what a routine calls that reads bytes after its caller's call: their address is in the caller's piece.

### The mouse button and slow code (2026-12-28)
- `mouseData` stands still while a piece is read (m_bhold, apps/farcall.asm): a handler that begins with `tst mouseData`
  was read from a floppy for longer than the click lasted, and took the press for a release.
- A click made while a program is busy is not lost: the main loop hands over the press, if it is not older than 1.5
  seconds, and then the release (the second press of a double click came while the first was being drawn).
  (2026-12-29) A double click counts by when its presses were made, not by when they are handed over: two
  made while the program is busy come as two, and the second counts though the first one's work took longer
  than the double-click time. `tools/check_clicks.py` tries it.

### The Display Manager in two modules (2026-12-28)
TigerDraw and the Display manager's calls for programs shared a module but no routine. They are two now, each under 2K, the size of
a code frame on a stock 64K:

| Module | What | Size | Pages |
|---|---|---|---|
| Display Manager (`apps/tdraw.asm`) | TigerDraw: the theme's scripts | 1,949 | 8 (it was 15) |
| Display Calls (`apps/dispcalls.asm`) | IOCall 96-125: DM_BLIT, DM_FULL... | 1,847 | 8 |

- **Nothing changes for a program.** The Display Manager reads Display Calls in on the first call; the Kernal calls it. It is
  let go together with it. Its descriptor is `dc_desc` (memmap.inc).
- **On a MOOH, and since 2026-12-29 on a Color Computer 3 with 12 free 8K blocks or more, neither takes pool pages:** the Display
  Manager has block F to itself, Display Calls is in block B. In the window that must be the Draw Library's block, as
  it hands Display Calls buffers of its own; when it has no room there it is in the pool, and the Kernal calls it with the caller's
  block still in the window. With fewer blocks (128K) and on a stock 64K both are in the pool, and go when something needs the room.
- **A disk with the Display Manager needs Display Calls too,** or the calls answer with an error.
- On a MOOH both are window libraries, in a block outside the pool. On a stock 64K and a Color Computer 3 they are in the pool, not
  in frames yet.
