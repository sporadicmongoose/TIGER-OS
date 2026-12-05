# Separate memory maps for programs: a design note

2026-11-28, TIGER 0.701 (Kernal 0.989). The user's request (2026-11-28): "start on the separate maps design
first", after asking how OS-9 would run a program too big for TIGER's pool, and whether separate maps would
make the "big program" mode (dropped) unnecessary. Nothing here is built yet. This note sizes the work and
proposes an order.

## 1. What the hardware gives

- **A MOOH (CoCo 2) or a CoCo 3 has two complete sets of block registers** (tasks): $FFA0-$FFA7 for task 0
  and $FFA8-$FFAF for task 1, each choosing the 8K block for one of the 64K's eight segments. Bit 0 of $FF91
  says which set the CPU uses (include/hw.inc MOOH_TASK). Switching maps is one store: a few cycles.
- **Constant RAM** (MOOH_INIT0 bit 3) keeps $FE00-$FEFF the same in every map. Gate code and the interrupt
  entry can live there safely.
- **The CoCo 2's VDG shows only the base RAM's low blocks.** So the screen ($0400-$1BFF) must stay at the
  same place in every map. NitrOS-9 for the MOOH works the same way.
- **A stock 64K CoCo 2 has no maps.** Nothing here applies there: it keeps splitting programs into a core plus
  records (claude/NOTE-for-apps-tigerbasic-memory.md).

## 2. Today's layout (every machine)

| Range | What | Who uses it |
|---|---|---|
| $0000-$03FF | direct page (r0-r15), vectors, system state, the process table, the stack | everyone |
| $0400-$1BFF | the screen | everyone |
| $1C00-$27FF | the save-under area | the Kernal |
| $2000-$3FFF | (MOOH/CoCo 3) the paging window: window libraries, fonts, VM pages | the Kernal |
| $2800/$4000-$7CFF | the pool: the program, desk accessories, modules | programs |
| $7D00-$7FFF | the system font, the drivers | the Kernal |
| $8000-$97FF | the Kernal's variables, buffers, VM tables, the memory manager | the Kernal and GEOS programs (they read and write many variables directly) |
| $9800-$BFFF | the jump table ($9800 on), then the Kernal's low part | everyone calls the jump table |
| $C000-$FEFF | the Kernal's high part (dialogs, menus, files, the drivers at $FA83...) | the Kernal |
| $FF00-$FFFF | I/O, the CPU vectors | hardware |

## 3. What the program and the Kernal share

A GEOS program does not only call the Kernal. It also:
- **passes pointers in registers:** strings (PutString), bitmaps (BitmapUp), menu, icon and dialog tables
  (DoMenu, DoIcons, DoDlgBox), file names (FindFile, OpenRecordFile), sector and record buffers (ReadLSN,
  ReadRecord, WriteRecord), VM buffers (VRead, SWRead);
- **puts data after the call** (inline calls): i_Rectangle, i_FrameRectangle, i_RecoverRectangle,
  i_GraphicsString, i_BitmapUp, i_PutString, i_FillRam, i_MoveData, i_ImprintRectangle, DoInlineReturn.
  The Kernal reads these through the return address;
- **reads and writes the Kernal's variables directly** ($0100-$03FF and $8000-$97FF: mouseXPos, curDrive,
  dlgBoxRamBuf...);
- **gives the Kernal routines to call back:** appMain, mouseVector, keyVector, inputVector, mouseFaultVec,
  otherPressVec, StringFaultVec, recoverVector; menu and icon routines; dialog box routines; processes; the
  far call targets.

The jump table has 241 GEOS and 80 TIGER entries (321). About two thirds take a pointer or call back.

## 4. Three ways to do it

### A. Full separation, as OS-9 Level II
The program gets its own 64K. The Kernal lives in task 0. Every call switches, and every pointer is copied
across (OS-9's F$Move).
- **For:** the most room (about 56K for the program).
- **Against:**
  - Every pointer-taking call changes, about 200 of them, and the inline calls need their data copied.
  - Every direct read of a Kernal variable breaks, so GEOS-style programs would have to be rewritten.
  - Callbacks need the reverse copy.
- **Size:** a redesign of the Kernal's core, 10 or more sessions. This is TIGER/3's long-term shape.

### B. The upper area (proposed)
Both maps are the same from $0000 to $BFFF: the direct page, the screen, the pool, the variables, the jump
table and the Kernal's low part. Only **$C000-$FEFF** differs:
- **Task 0 (the system):** the Kernal's high part, as now.
- **Task 1 (the program):** two blocks of the program's own (about 16K, 63 pages), on top of the pool.

What it takes:
- **The gate.** On a MOOH or CoCo 3, the jump table entries are patched at start-up from `JMP target` to
  `JSR kgate` (still 3 bytes, so no addresses change). kgate takes the entry's number from the return
  address, switches to task 0, calls the target from a table (2 bytes an entry, 642 bytes in the high part:
  953 free today), switches back and returns. The stock 64K keeps the plain JMPs. The patch works like the
  6309 patches (tools/mk6309.py).
- **Callbacks.** Where the Kernal calls a program's routine (the vectors above, menu, icon and dialog
  routines, processes), a small `ucall` switches to task 1 when the address is $C000 or above. Low
  addresses need no switch, since they are the same in both maps.
- **Interrupts.** The IRQ and FIRQ entry switches to task 0 and puts the task back before RTI. It sits in
  constant RAM or the low part, both the same in every map. The disk drivers' interrupt paths are in the
  high part: they run in task 0.
- **One rule for the program:** anything it hands to the Kernal stays below $C000. That covers strings,
  tables, file names, buffers and inline calls' code. The upper area holds the program's own code and data:
  the interpreter's parts, its private tables, its work space. Nothing changes for programs that do not use
  the upper area.
- **Loading.** The upper area is filled from the program's records: VMLoadVLIR puts them in blocks, and a
  new call (`UpperMap`: segment 6 and 7 of task 1 = VM pages i and j) maps them. That also allows overlays
  by remapping. It is released at EnterDeskTop.
- **Room on a MOOH:**
  - With a program that uses it, the pool's 61-64 pages plus 63 more pages of code and private data.
  - TigerBASIC's 66 pages, or Zork's 85, then fit: the core and its records partly in the upper area.
  - Desk accessories still use the pool. The window libraries, fonts and VM stay as they are.
- **Size:** about 3-4 sessions:
  1. the gate and its start-up patch;
  2. ucall at the callback sites and the interrupt entry;
  3. UpperMap and the loader, with a test program;
  4. the Applications chat's first user (TigerBASIC).

### C. A bigger shared pool by moving the Kernal (rejected)
Move more of the Kernal into blocks so the pool grows downward and upward.
- **For:** no task switching.
- **Against:** the Kernal's variables and low part are what programs touch directly. Every move needs the
  window libraries' kind of mapping, and the gain is a few pages.

## 5. Recommendation

1. **B for the MOOH and the CoCo 3 now.** It keeps every program working unchanged and gives a program that
   asks for it about 63 more pages. Its one rule (nothing handed to the Kernal above $C000) is easy for TIGER's
   own programs to follow.
2. **A for TIGER/3 later.** B's gate and ucall are the first half of it: what A adds is the copying.
3. **The stock 64K keeps the split approach** (a core plus records, the sliding text, VM for data).

## 6. Open questions for the user

- Should the upper area also be offered to desk accessories (one at a time), or only to the application?
- Should B's gate be on all the time on a MOOH (a few cycles a call), or only while a program using the upper
  area runs (patched in at LdApplic, out at EnterDeskTop)? The second costs nothing for other programs.
- Is it worth a check in the gate that catches a pointer at $C000 or above (a "bad pointer" box for
  programmers), or is the rule enough?

## 7. Decisions (2026-11-28, the user: "Start on one and two")

Taken as the defaults while building, to be changed if the user says:
- **The application only.** Desk accessories keep to the pool (one upper area, one owner).
- **The gate only while it is wanted:** the jump table is patched to the gate when a program first
  calls UpperMap, and put back at EnterDeskTop; every other program runs exactly as now.
- **No bad-pointer check** for now (the rule is documented; a check can come later).

## 8. As built (0.704)

- UpperMap, the VM Manager's 21st call: A = handle, B = page -> X = ucall. Pages must be in
  their blocks (VMBlock, VMLoadVLIR; not a stream page held in a RAM frame).
- The gate: apps/vmupper.asm, 5 pool pages (code ~460 bytes, the target table 719 bytes indexed
  by the entry's address less $9810: the jump table has two pad bytes at $9A0E). Found by
  vu_gate from EnterDeskTop's entry (the VM Manager may be read again meanwhile).
- Task 0 calls: no cost beyond ~40 cycles; task 1 calls: ~150 cycles each way plus copying the
  six segment registers.
- Inline: only UICall/IOCall (one byte) from upper code.

## 9. Both A and B; accessories as widgets (the user, 2026-11-28)

"for the memory mapper: was option A and B should be used as that will give programs the
largest memory chunk as memory management is very important. Also I think Accessories should be
treated no different to programs but can be treated akin to Widgets from KDE and Windows 7 era."

The plan that follows from it (MOOH and CoCo 3; a stock 64K unchanged):

**Two kinds of program, chosen by a flag in the program's header:**
- **B programs** (built, 0.704): every GEOS-style program as it is, the shared low 48K, plus the
  16K upper area if it asks (UpperMap). Nothing changes for existing programs.
- **A programs** ("own map"): a program with a map of its own. Shared with the system: only
  segment 0 ($0000-$1FFF: the direct page and stack, the vectors, the screen, which the CoCo 2's
  VDG must see in base RAM, and a small gate page) and the I/O page. Everything else, $2000-
  $FEFF, is the program's: about 56K, against 61-64 pages (~16K) today and ~32K with B.

**What A takes, on top of B's gate:**
1. The gate and a copy of the jump table in segment 0 (shared), so an A program calls the
   Kernal at the usual addresses; each call switches to the system map and back (B's gate,
   always taking the task-1 path).
2. Pointer arguments: the Kernal reads and writes the program's memory through the paging
   window (the caller's block mapped at $2000 while the call runs), described per call by a
   table (which register, what it points to: a string, a fixed size, a count). About 200 calls;
   the commonest first, the rest refused from A programs until described.
3. Callbacks (menus, icons, dialog routines, vectors, processes): the reverse gate, to the
   program's map for the call.
4. Kernal variables: A programs reach them through calls (and a read-only copy of the common
   ones in the gate page), not by address.
5. The loader: LdApplic gives an A program its blocks and loads it into its map.

**Accessories as programs, shown as widgets:**
- An accessory is a program like any other (A or B kind), with a map of its own, so it never
  takes the application's memory and no longer needs the 3K save-under limit.
- Shown as a widget: a small window that lives on the desktop (or over a program), can be moved,
  kept open beside the application, and remembered where it was (the registry), as KDE's
  Plasma widgets and Windows 7's gadgets: Clock, Calculator, Notepad, the music player.
- They run together cooperatively: one event loop, each widget's events delivered in its own map
  (the map switch is a few cycles); a 512K machine holds many at once.
- On a stock 64K they stay as today (one at a time, over the program).

**Order:** (1) A's gate page and jump-table copy in segment 0, and the per-call pointer table
for a first set of calls; (2) the loader for A programs and a test program; (3) callbacks and
the variable copy; (4) accessories as A programs; (5) widgets: several at once, movable,
remembered places (with the windowing work in the UI API). A guess of 8-12 sessions for 1-4,
the widgets with the windowing items.

## 10. Programs and the hardware (the user, 2026-11-28)

"programs are not allowed to directly access the hardware and must go through the kernel (like
OS-9 Levels 1 and 2) unless a watchdog can be added to prevent rogue programs from writing
directly into the kernel?"

The 6809 has no protection hardware (no supervisor mode, no memory protection): on OS-9 Level 1
and 2 the rule is a convention too. Level 2's maps keep the kernel out of sight, but the I/O page
($FF00-$FFFF, the MMU registers among it) is visible to every program, so nothing can stop a
program that writes there. So: prevent what can be prevented, detect the rest.

1. **The rule:** programs reach the hardware only through the Kernal and its drivers (sound, disk,
   keyboard, joystick, printer, the MMU through the VM calls), written into the programmer's notes.
2. **Out of sight (A programs):** the Kernal's code and variables are not in an A program's map, so
   it cannot write them by accident; only the shared segment 0 and the I/O page are exposed.
3. **A watchdog in the 60 Hz IRQ (cheap):** each tick checks the MMU's system-map registers and
   the task bit against the Kernal's copy, and a few bytes of the jump table and vectors; a
   rolling checksum of the Kernal's code a little at a time (all of it every few seconds). On a
   mismatch: the program is stopped, the damage repaired (registers from the copy, Kernal code
   from its block or the disk), and a box says which program did it.
4. **A check before running:** a build tool (as svcheck) and the loader look in a program for
   stores to $FF00-$FFFF and to the Kernal's addresses, and warn or refuse; programs that need
   hardware (games, a sound tool) declare it in their header.

## 11. As built: A step 1 (0.706)

The calls go by SWI2 (`swi2` / `fdb call`), not a copy of the jump table in segment 0: segment 0
on a MOOH has no room (the screen, the save-under area, the hard drive's driver at $1D00). There
are 16 bytes of stubs at $0270 (A_STUB); the dispatcher sits in pool pages, which the program
never sees. Pointer arguments go through two 512-byte buffers, by a per-call table (vmatask.asm
a_desc). The program's stack must stay below $2000 (the dispatcher reads its frame in task 0).
Library "Maps" (apps/maps.asm) holds UpperMap and ATask. Next: step 2, the loader (an A program's
header flag, LdApplic giving it its blocks), and the table grown to the common calls.

## 12. As built: the watchdog (0.707)

apps/drivers.asm dr_wd and the wd_ code it copies to 3 pool pages at the pool's top; the map from
tools/mkwdmap.py (build/wdmap.inc). It checks the MMU's segments 4-7 every tick and sums the Kernal's
code a block a tick. A MOOH or CoCo 3 keeps a copy in 4 blocks and puts the code back from it. The
program is stopped through vidQuit. Left: the box naming the program, a stock 64K's repair from the
.KERNAL file, and the check before running.

## 13. As built: A step 2, the loader (0.708)

ARun (Maps routine 3, apps/maps.asm): X = 0 and U = the LSN of the file's descriptor (or X = a
name in the current folder), B = the sector where the image starts (counted after GEOS's two header
sectors, found by "GEO"). It takes 7 VM pages, copies the image in through the window, then ATask
0/1/2 and VMFree. The file: apps/astart.inc (the starter, which reads f_cur_fd before the library
loads, as loading it moves f_cur_fd) + the image (org $2000) joined by tools/mkaprog.py.

**Found: a MOOH cannot keep a program's writes apart yet.** On a CoCo 2 the SAM writes the
motherboard RAM on every CPU write; the MOOH only takes over reads. So a task-1 write to $4E74
also lands in the CoCo's own $4E74, which task 0 uses ($3F, "own", for $0000-$DFFF). On a CoCo 3
every block is real and it works. Until the fix, ARun runs on a CoCo 3 only. The fix: at start-up
on a MOOH, the system's segments 1-6 move from own RAM into 6 MOOH blocks (segment 0 stays own,
for the VDG's screen, and is shared by both tasks anyway), and every `#MOOH_OWN` used as "the
window's own block" becomes a variable. The same write-through touches option B's upper area on a
MOOH (the program's writes to $9800-$DFFF reach the system's own RAM there) and must be checked.
Next after that: the table of swi2 calls grown, callbacks (step 3).

## 14. As built: the system in MOOH blocks (0.709)

The fix from section 13, as the user pointed out it should have been from the start (NitrOS-9
Level II on the MOOH): at a cold start segments 2-6 are copied into blocks $39-$3D, and task 0's
segments 1-6 are blocks $38-$3D (segment 1 is the paging window only on a MOOH: no copy). Segment 0
stays the Color Computer's own RAM, shared by every map. A Test runs on a MOOH ("every byte right").
Option B's upper area is safe by the same change (task 1's writes to $C000-$FEFF reach own RAM the
system no longer uses). Left: a warm start (reset) maps the blocks again but runs its first steps
from the own RAM as it was at boot; the jump table's gate patches are not in that copy.
