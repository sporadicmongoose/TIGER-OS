# TIGER on the Color Computer 3

How the Color Computer 3's own parts of TIGER fit together: what each one does, how they share
the hardware, how to test them, and what is still open. The general design is in
`TIGER-Design-Document.md`; memory and maps are in `memory-map.md`, `separate-maps.md` and
`virtual-memory.md`.

## Speed
A Color Computer 3 always runs TIGER at 1.79 MHz or faster (start.asm sets the fast rate; only
Speech drops it, for its own timing). Nothing in these drivers times itself by counting cycles:
slices, samples and frames come from the GIME timer and the 60 Hz IRQ. So a faster processor
(a 6309, an accelerated board) only adds headroom. The costs given below are at 1.79 MHz, the
worst case.

## The 6309
Every 6309 path sits beside the 6809 one and is chosen by the COMD test (`$10 $43`: COMD on a
6309, COMA on a 6809).
- **Scheduler 3** keeps each task's W (TR_W) and the main loop's W. It never leaves its FIRQ
  frame with RTI, so native mode can't take E and F from a 6809 frame. FIRQ must stay the fast
  kind (MD's FM clear).
- **GIME Video** copies screen rows (every Dv call and the full-screen modes) and fills the wide
  desks by TFM, keeping W around each.
- **GIME Sound** needs nothing. It is safe in native mode, and native mode is where its gain is.
- **Tests.** `tools/sim6809.py` has a 6309 mode (COMD, LDW/STW, PSHSW/PULSW, TFM); test_sched3 and
  test_video3 run their 6309 cases with it. In XRoar, add `-machine-cpu 6309`.

## The rule
One TIGER runs on every machine. The Kernal finds a GIME at start-up (`mmuKind` = 2), and the
Color Computer 3's parts are modules loaded only there. They sit under the shared managers, and
programs never ask for a machine by name:

| Manager | Color Computer 3 module | File |
|---|---|---|
| Display (Video) | GIME Video | `drivers/video3.asm` |
| Sound (Sound Library) | GIME Sound | `drivers/sound3.asm` (loaded by `apps/snd_c3.asm`) |
| Scheduler | Scheduler 3 | `drivers/sched3.asm` |

Video (`drivers/video.asm`) is the Display manager's driver on every machine. It loads GIME
Video when a GIME mode or a GIME desk is needed, and frees it after. Video's mode list, the Dv
calls and `include/displib.inc` are the program-facing side.

## GIME Video
Exports (by number, through Video):

| # | Name | What |
|---|---|---|
| 0 | g_full | a full-screen GIME mode (VidFull) |
| 1 | g_gui | the GIME back to the GUI's mode |
| 2 | v_palette | VidPalette |
| 3 | v_ppout | the program's colours again (the monitor changed) |
| 4-10 | Dv calls | DvInfo, DvBlit, DvFill, DvScroll, DvFlip, DvSave, DvRestore |
| 11 | g_desk | the GIME desks (below) |

- **Mode names** are the chips' own: VDG RG2/CG3/RG3/CG6/RG6; GIME HRES/CRES/LPF.
- **Screens** are VM blocks next to each other (`v_take`). The palette is owned by the driver
  through shadows, and composite codes go through `v_cmp`.

### The desks (g_desk)
The GUI draws a 1-bit 256 x 192 screen at $0400. On a Color Computer 3 the driver can show it
through the GIME instead (Settings > Display > Screen):

| Screen | vidCfg | g_desk kind | GIME mode | Blocks | Pool pages |
|---|---|---|---|---|---|
| Colour | 2 | 1 | 256 x 192 x 4: pairs of dots as artifact colours, on RGB too | 2 | 5 |
| 640 x 225 | 3 | 2 | 640 x 225 x 4: each dot 2 wide, centred | 5 | 3 |
| 320 x 225 | 4 | 3 | 320 x 225 x 16: dot for dot, centred | 5 | 3 |

How it works:
- **The resident part.** It is copied into pool pages at the pool's top (`mm_newtop`, so the
  pool stays in one piece). It is found again through `g_dirty`'s JMP and the "DSK3" mark. Video
  is freed at every EnterDeskTop, so the desk can't live in it.
- **`g_dirty`** (Kernal): a 3-byte RTS slot that the desk turns into a JMP. A = first row, B =
  last row; every register and CC are kept.
  - The Kernal calls it before writing, with IRQs held: m_rb, g_dirchk, the pointer and sprites,
    and the font's direct path.
  - Modules and the deskTop's icons call it after writing.
  - It only marks rows (a 24-byte bitmap).
- **The IRQ part** is chained in front of the Kernal's handler (SV_IRQ). Each 60th it turns up to
  16 marked rows, plus one row of a sweep round the screen. The sweep shows within about 3 s what
  a program wrote without `g_dirty` (TigerPaint, TigerBASIC, the Z-machine player, the DAF player
  and Sprites write the screen themselves). It works through the window as win3, put back after,
  and does nothing while `dk_live` (a disk waiting) or `vidFull` is set.
- **Hiding.** VDG and full-screen GIME modes hide the desk; VidGUI shows it again; VidApply 6
  (the phase) refreshes its colours.
- **Rows of the wide desks** start at (row + 16) x 160 + 16. That is a multiple of 16, so 4 output
  bytes never cross a block's end; the next block is mapped when one is full.
- **Not marked:** the start-up screen and Swap Windows (the sweep covers them).

## Background sound: GIME Sound
- It plays three square voices on the DAC from the GIME timer's FIRQ, so songs play while
  programs run (`SN_BGPLAY`, `SNF_BGSONG`, `SN_STAT` bit 1, `DV_BG`).
- **Rates:** 4986 samples a second, or 8860 while the library itself plays.
- **Cost:** about 43% of the processor at 1.79 MHz while anything sounds (less on a faster
  processor), and nothing when quiet.
- **The 60 Hz step:** every 60th the FIRQ also runs the Sound Library's step, in its own block
  through the window.
- **Before its handler** (the protocol other modules read):

| Offset | Holds |
|---|---|
| -10 | the handler it chains to |
| -8 | "SND3" |
| -4 | the Scheduler's slice vector |
| -2 | the slice count in samples |
| -1 | on |

## Scheduler 3
The same calls and task table as `drivers/sched.asm`, plus preemption by the GIME timer's FIRQ.
- **Who is stopped.** Only background tasks, and only at a safe point: the task's own code, the
  module its entry is in. The program, the GUI and the Kernal are never stopped.
- **The budget.** S3_SLICE lines in all for each pass's ready tasks. It is halved after a pass that
  comes two 60ths late and grows after one on time, so busy tasks get what the program leaves.
- **The return trap.** When a slice ends inside a jump-table call, the call's return into the task
  is found on its stack and made to switch out. The i_ calls, UICall and IOCall are never
  trapped: they read bytes after their JSR, and their addresses are fixed in `sched3.asm` (JT_*).
  When the trap can't be used, the task is looked at again every 2 lines.
- **Sharing the timer.** While GIME Sound has the timer, slices are counted in its samples
  instead. The trap is not used then.
- **The task table.** TR_SIZE is 55. The Task Manager reads it through List.

## Start-up (the system's file)
- It keeps vidCfg 2-4 on a Color Computer 3 and calls VidApply 0 after the drivers, so the desk
  comes on at boot.
- It asks for the monitor (RGB or composite) once, after the clock (`apps/clock.asm`, mon_ask).

## Testing
- **Model tests** (`make tests`): `tools/test_video3.py` (modes, Dv calls, all three desks),
  `tools/test_sound3.py`, `tools/test_sched3.py` (preemption, the trap, sharing with GIME Sound).
- **Programs on the test disk:**
  - GIME Test (the modes).
  - Sound Test (a song in the background while a bar is drawn).
  - Task Test: two tasks that never yield, a song, and the 60ths the GUI missed. It builds with
    `-DNOSONG`, `-DONLYLOOP`, `-DONLYCALL` or `-DNOTASKS`.
- **XRoar.** Use the Color Computer 3 machine with the 40-track double-sided (360K) disk:
  `tools/xrdev.py <disk> <script> --machine coco3 -- -tv-input rgb`.
  - The emulator and its ROMs: github.com/milliluk/xroar-dev.
  - For a disk that starts in a desk, build it with `TPREFS_SCR=2` (Colour), `3` (640 x 225) or
    `4` (320 x 225).
  - A fresh disk asks for the clock and the monitor first. Click the Clock box's OK at (168,139)
    and the Monitor box's RGB at (94,140).

## Open
1. **Full resolution** (stage C, part 2). The Kernal draws into a 640 x 225 or 320 x 225 1-bit
   screen, which the driver converts with no magnification. This needs screen size variables and
   a hook on g_row in the Kernal.
2. **Slicing by GIME Sound's samples** is sensitive to timing. With a song playing and two busy
   tasks, the GUI still misses about one 60th in ten (Task Test: 24 of 240).
3. **Colour drawing** straight to the GIME screen, for programs that want colour (after 1).
4. **The platform layer.** A Color Computer 3 module for the planned Platform Services table, and
   the frame interrupt moved to the GIME's own timer.
