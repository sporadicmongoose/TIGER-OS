# TIGER — to-do list for the hand-over

State: TIGER 0.716, Kernal 0.995, TigerWRITE 0.049 (2026-12-06). Changes: `docs/changelog-0.6-on.md`.
Details: `handoff-new-session.md` in the project. Credit is limited, so work in small, tested steps.

## In order

**Next, the user's order (2026-11-28):** (1) (0.705: DONE) the registry finished (the panels save into it
and the Kernal reads it on a hard drive system; it moves into System, protected); (2) (0.706: DONE) separate
maps, option A step 1 (docs/separate-maps.md section 9); (3) (0.707: DONE, first part) the watchdog (section 10). Left: the box naming the program,
the stock 64K's repair from .KERNAL, the check before running. A step 2 (the loader): DONE 0.708,
CoCo 3 only; the MOOH write-through fixed in 0.709 (the system in MOOH blocks).
NEXT: A steps 3-5 (callbacks, accessories as A programs, widgets); the swi2 call table grown.

**The CoCo 3 version gets a handoff of its own (the user, 2026-11-17: "for the coco 3 version we
will be doing another handoff"):** the CoCo 3 work (its screens, colours, MMU, the 512K deskTop,
the dedicated TigerWRITE) is not started from this list (the 6309 work is: it starts here on
the CoCo 2 and is carried over and expanded on the CoCo 3, the user, 2026-11-17); when its time comes, a separate hand-over
document is written for it (state of the shared code, what carries over: the 6309 work, the image
standard, the UI windowing, the one icon set) and the CoCo 3 items below move there.
Reference pictures for it (2026-11-17): the parrot in every CoCo 3 mode (320 x 200/225 x 16, 640 x
200/225 x 4: art/coco3pic.py, docs/look/coco3-parrot: GIME screen bytes and palettes) beside the
CoCo 2's two, in the TIGER Look Book's "Pictures" section.

**The order from here (the user, 2026-11-18):** (1) the three-way boot on every launch disk, the Boot
disk retired; (2) **one combined Kernal pass**: room made, 6309 stage 1, the 6K swap hooks, one Kernal
version and one round of tests (64K, MOOH, IDE, SD, DriveWire, floppy). **Done in 0.664 (Kernal
0.972) by another way: hooks need no Kernal room.** A start-up module patches the Kernal's own code
in place (as a driver is put in), its patches made at build time from the Kernal's listing and every
old byte checked first (tools/mk6309.py): the 6309's TFM over the copy and fill loops. The 6K swap
save-under will plug in the same way (a patch over sv_push's "does not fit" path); the lighter-Kernal
moves stay the direction, done when something needs the room. Left for 6309 stage 1: System Info to
say which CPU; more loops if measuring shows them (Rectangle's fills, the font cache); the
IDE/CoCoSDC sector moves gain nothing from TFM (their data alternates two ports), only from native
mode; (3) the 6K swap save-under
module and the Memory page in Settings; (4) 6309 native mode, on its own after the rest is stable.
**The direction: a lighter Kernal that pulls what it needs from the hard drive (the user, 2026-11-18:
"that's what i was hoping for: a more lighter kernel where it pulls what it needs off the HDD such as
drivers")**, taken off hold: a small core (interrupts, the memory manager, the module loader and gate,
what every frame needs) and the rest as modules, three kinds: (a) loaded when first called, as File
Tools and the Text Box are (rarely used calls: folders, the dialog boxes' rarer commands, the file
selector's stub, ...): pool pages only while in use; (b) loaded once at start-up and kept, as the
drivers are (things used all the time); (c) hooks, a 3-byte jump point the Kernal keeps in front of a
routine that a start-up module may take over (the 6309 module, the swap save-under): with none loaded
the Kernal's own code runs. Each move frees far more than its stub costs (a call's body 50-200 bytes,
its stub and table entry 5-7). On a hard drive or SD card the loads are quick; a MOOH or CoCo 3 keeps
them in blocks (the disk cache); floppies still work, slower on a first call. The combined pass
starts it; the old "Lighter Kernal, OS-9 style" note under On hold is this.
**With extra RAM nothing is dropped (the user, 2026-11-18: "if the extra ram is there (like a MOOH)
there is no need to drop the modules (most modules can stack in a 8k block)"):** on a MOOH or CoCo 3
a module, once loaded, stays: packed with others into 8K blocks (the 8K rule's sharing), run through
the library window as groups A and B are (0.600); never let go, so each is read from the disk once
(or all at start-up), and the system behaves like OS-9's: everything present, no "no room" mid-
session. Limits: a module runs only while its block is in the window, so modules that call each
other share a block (as group A does); modules that call back into the program (the Toolkit, the
File Selector, the panels, the VM Manager) stay in the pool. A stock 64K keeps loading and letting go.

**Two new items (the user, 2026-11-17; to be placed in the order with the user):**
- **6309 support on the CoCo 2** ("as that will also aide in the coco3's development"). The
  Hitachi 6309 is a drop-in 6809 with more registers (E, F, W, V), new instructions (TFM block
  moves, MULD/DIVD, bit operations) and a native mode (most instructions 1-2 cycles faster, about
  15-30% overall). Steps: (1) find it at start-up (an instruction the 6809 treats differently)
  and say so in System Info; (2) the extra instructions where time goes (screen copies, the save-
  under, BitmapUp, the wallpaper painter, the sector moves, the software sound and voice) as a
  second set of routines chosen once, the 6809 ones kept; they work in emulation mode, so no risk;
  (3) native mode last: an interrupt then stacks W too (2 bytes more), so every place that reads
  the interrupt frame (the Kernal's IRQ and FIRQ code, the sound drivers' timing loops, counted in
  cycles) is checked first. XRoar runs a 6309 (-cpu 6309) for testing; the CoCo 3 work shares it.
  **Agreed for later (the user, 2026-11-17: "ok add them to the to do for later"), in two stages:**
  Stage 1 (easy, no risk to a 6809, about 1-2 sessions): the 6309 found at start-up; TFM in the
  IDE/CoCoSDC sector moves (its fixed-source mode reads the drive's port straight into memory, as
  NitrOS-9 does), the 3K save-under, screen copies, the wallpaper painter, overlay and module
  loads: those 2-3 times faster. **This is also the swap answer:** the 6309 has no mapping hardware,
  so a CoCo 2 still runs code only from its 64K, but an 8K block from a hard drive's or SD card's
  swap comes in in about a third of the CPU time (6809 about 90,000 cycles, 0.1 s), so program
  switching and overlays from swap get quicker on a stock 64K (no gain on floppies or
  DriveWire/FujiNet: the drive or the line is the limit; a MOOH stays the real answer).
  Stage 2 (moderate, about 2-4 sessions): native mode, 10-30% on everything; first the interrupt
  frame checked (W stacked), and the cycle-timed code given 6309 timings or run in 6809 mode while
  it works: the DriveWire/Becker bit-banger (15.5 cycles a bit), the software sound (pitch) and the
  voice (sample rate). Tested with XRoar's 6309, then on real 6309 CoCo 2s: the user says there are users running
  6309-upgraded CoCo 2s (2026-11-17), so real testers exist and a 6809 fallback must always stay.
- **The image standard (the user, 2026-11-17: "the image Standard should follow how geos handled
  images? will that work for both coco2 and 3 graphic modes?"):** yes, extended. GEOS keeps pictures
  as BitmapUp's compacted bitmap (runs of repeats and of bytes as they are), in Photo Scrap and
  geoPaint's VLIR records, one bit a pixel (the C64's colour by 8 x 8 card, kept apart). TIGER's:
  the same compaction and VLIR records, a header saying width, height and bits a pixel: 1 (the
  CoCo 2's PMODE 4, black and white or artifact colour, a flag says which), 2 (the CoCo 3's 4
  colours) or 4 (its 16), a palette record for 2 and 4; a 1-bit picture read and written as a GEOS
  Photo Scrap as it is. A wallpaper becomes such a file (the screen in records, its sample as
  another), the picker listing them by name; a 16-colour picture shown on a CoCo 2 by a dither
  table, as the icons will be.
- **Games for the Productivity set (the user, 2026-11-17):** Minesweeper done in 0.663 (a desk
  accessory; 0.664: a drawn face and a Help button, the user's notes). Still to do, in this order: **Solitaire** (Klondike), **a full application** (the user,
  2026-11-18: the whole screen, past the 3K an accessory may cover; the deskTop redraws after it as
  after any program; on the apps menu), with the
  cards bouncing off the screen's foot when the game is won: the cards drawn as TIGER's own (one
  bit; rank and suit in a small font, the court cards as simple drawings), dragged by the pointer
  (a card or a run), draw one or three, the bounce leaving its trail as it goes (agreed 2026-11-18: each step one PUT of the card over
  the trail, nothing saved under it; BitmapUp is byte-aligned, so each bouncing card gets four
  pre-shifted copies, 0/2/4/6 dots, about 800 bytes, and moves in 2-dot steps, which artifact
  colour needs anyway; paced by the 60 Hz tick so a 6309 runs it alike; a click or key stops it
  and the table is redrawn from the game's own record; mock-ups in docs/look/games); about 2-3
  sessions, the trail kept within the 3K save-under rule (the screen restored from the program
  under it at the end). **Chess**, an application (its engine needs the room): the board and
  pieces drawn as TIGER's own, a move by click or drag, legal moves only (castling, en passant,
  promotion), a small search (alpha-beta, a few plies, levels by depth), take back, save a game;
  about 3-5 sessions. **The CoCo 3 gets its own native ports of all three** (the user,
  2026-11-17), with its colours and screens, in its own hand-over.
- **Plain words on the Memory page (the user, 2026-11-18: "word the 3k memory selections into
  something that a user who don't know what 3k means will understand", as Windows' own):** no sizes
  or "save-under" on screen. Proposed: a heading "When windows open over each other, keep what is
  behind them:" and three choices: "In memory (best with floppies)", "On the hard drive, and use the
  memory to speed up the disk", "On the hard drive, and give the memory to programs (recommended)";
  a line under each in plain words ("Windows may open a moment slower; programs get more room"). The
  numbers only in a "Details" line or System Info.
- **Done in 0.666 (the driver, the card image, a launch disk; a start from the card through SDBOOT still to do).** **The MOOH's own SD card (the user, 2026-11-18: "did the mooh had its own SD card reader and can that
  be taken advantage of?"): yes.** The MOOH board carries an SPI interface (a 65SPI/B) with a microSD
  socket beside its 512K (NitrOS-9 Level 2 and FUZIX boot and run from it; its SDBOOT ROM loads a
  kernel from the card). To do: a TIGER disk driver for it (drivers/moohsd.asm, a drive kind "MOOH SD"
  in Settings > Drives, as IDE and CoCoSDC are): the card read as raw sectors (SD blocks are 512 bytes:
  two TIGER sectors a block, or the half wanted), the same hard drive image as the IDE's (tigerhd.vhd
  written to the card), the swap file on it. Then a MOOH alone is a whole TIGER machine: 512K, a hard
  drive, fast swap, no other cartridge (a launch disk for it, and later a start from the card itself
  through SDBOOT, no floppy at all). Testable here: XRoar emulates the MOOH's SPI and SD card
  (-cart mooh -load-sd IMAGE). Speed to measure (SPI a byte at a time: likely close to IDE). Caution:
  the card shared with NitrOS-9/FUZIX images is the user's choice; TIGER's driver writes only its own
  image's sectors. About 1-2 sessions.
- **(0.687: DONE) Fix for later (the user, 2026-11-21): ENTER and BREAK/ESC on every OK and Cancel button.**
  Wherever an (OK) or (CANCEL) button shows (the Kernal's dialog boxes, the UI Library's button
  pair UI_PAIR and its single buttons, the panels, the accessories' own windows, the File
  Selector, TigerWRITE's boxes), ENTER presses OK and BREAK or ESC presses Cancel (Cancel's
  absent: BREAK/ESC closes as the close box does). Done once in the shared code (DoDlgBox's key
  handling, the UI Library's button calls) so every program gets it; the Memory page already does
  it by hand (swapset.asm p_key). Check: the button shown pressed for a moment, as a click does.
- **(0.687: DONE) Fix for later (the user, 2026-11-18, with a screenshot of 0.672): the Memory page's Windows
  tab heading, in bold, "Keep what is behind a window:", to read "GUI Refresh Memory"**
  (swapset.asm s_keep; check it still fits the tab's width in bold).
- **The Memory page: agreed as drawn (the user, 2026-11-18: "Build it as drawn"; mock-ups art/memory_mock.py: tabs This computer / Swap files / Windows, a Details box with the numbers, the hints in TIGER 4). Build order: (a) done in 0.672: the page itself (swapset.asm, the file still "Swap Files"), the choice in TIGER Prefs byte 47; (b) **done in 0.674** (Swap Windows, apps/swapwin.asm; changelog 0.674): the swap save-under behind both hard drive choices, the area down to 1K and its 8 pages to the pool for both until (c); (c) **done in 0.686** (changelog 0.686): with choice 1 those 8 pages plus DC_DATA are an 11-sector cache behind the xc_ hook (Swap Windows rc_*), not program room; the deskTop then has 1 pool page free, so its save-unders go to the swap file. Open from stage 2: the geos menu is 2.3K, past the 1K kept, so it goes to the swap file (no wait seen on IDE; to watch on DriveWire); the area could keep 2K if the user prefers. **(b) as it was worked out (2026-11-21):** the Drivers module reads Prefs byte 47 at start-up; with 1 or 2 and a swap file on a hard drive kind, it puts in patches (tools/mk6309.py's way, every old byte checked): sv_push's "does not fit" path (sp_big: today the MOOH snapshot, pool pages or lost) writes the whole 6K screen to a reserved swap slot (24 sectors, the first slot taken at start-up) as kind 1 with a disk flag; rr_dir's kind-1 path reads the sector holding the row (8 rows a sector) into diskBlkBuf, one sector cached; sv_drop1 frees it. With 2, the 3K area given to programs: SV_END lowered to keep 1K for menus and small boxes, the pool's first page (FREE_POOL, the memory manager's constants: every use listed from the listing) lowered by 8 pages; with 1, those 8 pages the disk cache's (12 sectors). Tests: menus, dialog boxes, accessories over the deskTop and TigerWRITE, on IDE, the CoCo SDC, DriveWire and the MOOH SD; (d) the several-windows switch with multi-window (later, the user, 2026-11-18). For (b): the Drivers module reads byte 47 at start-up and patches the Kernal as the 6309 patches do; the pool start (FREE_POOL) and SV_END are build constants in the memory manager and saveunder.asm: the patch list needs them; menus keep a small area of their own (a menu written to the disk on every open would be slow).** - **A "Memory" page in Settings (the user, 2026-11-18: "put it in a new Memory settings and merge
  the swap settings into it"; like Windows' "best performance / best appearance" choice):** one
  page for everything about memory: (1) the swap files, today's Swap Files accessory folded in
  (each drive's swap size in 8K steps, the disk's free space); (2) **where windows keep what they
  cover** (the save-under): *In memory (3K)*: today's, the default, the only choice on floppies or
  with no swap; *On swap, the 3K as a disk cache*: the 3K holds the 12 sectors last used (the disk
  cache module's store on a 64K machine), worth most on DriveWire/FujiNet; *On swap, the 3K for
  programs*: the pool starts 3K lower (12 pages more: the voice's 52-page run, the deskTop, the
  File Manager, TigerWRITE's fonts), recommended for IDE and SD; the two swap choices offered only
  when the swap file is on a hard drive, SD card, DriveWire or FujiNet, and taking effect at the next
  start-up (the pool's start is set then); every window then saves to a swap slot, written straight
  from the screen, up to the whole 6K screen (no RAM buffer); (3) the multi-window switch for
  DriveWire/FujiNet (planned above); (4) what there is: base memory, a MOOH's or CoCo 3's blocks,
  swap, free (System Info's numbers). Before it: the Kernal room-making, then the 6K swap
  save-under module (estimates: IDE/SD about 0.1 s for a full 6K each way, a small box 0.01-0.05 s;
  DriveWire/FujiNet 0.5-0.6 s; a 6309 about 3 times faster on IDE/SD; a MOOH or CoCo 3 at once from
  a spare 8K block). To check first: whether menus use the same save area (if so, every menu would
  go to disk under the swap choices; menus might keep a small area of their own). Order (the user,
  2026-11-18): after the launch disks.
- **The CoCo 2's speed poke as a setting (the user, 2026-11-18: asked whether a 6309 CoCo 2 uses the
  high speed mode; "Yes" to adding it):** the SAM's address-dependent rate (POKE 65495,0: $FFD7 on,
  $FFD6 off; full double speed, $FFD9, stops the display and refresh and is never used). In
  all-RAM mode the upper 32K (much of the Kernal) runs at 1.79 MHz, the lower 32K (programs) at
  0.89. Independent of the CPU: a 6809 or a 6309, the gains add. A choice on the Memory/System page
  in plain words ("Faster (may not work on every CoCo 2)"), off by default; taking effect at once,
  with a "keep this setting?" box that reverts on its own after a few seconds if the screen is lost.
  Timed code back to normal speed while it runs (the CoCo 3's hooks mostly there): floppy
  transfers, the DriveWire/Becker bit-banger, the software sound and voice. To check on real
  hardware (the 6309 CoCo 2 testers): stability in all-RAM mode, cartridges at the fast I/O rate.
  Not on a CoCo 3 (it has its own double speed) or a Dragon until tried.
  Confirmed again (the user, 2026-12-08): off by default, since not every CoCo 2 supports it. Also
  scaled to the speed while it is on: the short delay loops (the floppy's settle loop, the SDC wait
  after a command, the hi-res joystick's pacing, already read from mmuKind).
- **Accessories and programs alike (the user, 2026-11-18: "merge the accessory and main UI libraries
  so that the accessories can access the same libraries as the main programs and even their window
  features ... allow the accessories be moved around and treated no different than programs"):**
  the libraries are already one set (an accessory calls the UI Library, File Tools, the Font and Sound
  Libraries as a program does: Minesweeper's window is the UI Library's). What differs today is the
  run model: an accessory runs over a program that stays in memory, its window fixed (centred, the
  user's 2026-11-13 rule for the CoCo 2) and limited to the 3K save-under; a program has the whole
  screen. To do with the windowing items: one kind of thing that runs, its windows from the UI
  Library's window calls (open, move to the front, drag by the title bar, redraw when uncovered,
  close); an accessory then a small program whose window can be moved, a program one whose window
  happens to fill the screen. Dragging needs the covered area kept: the 6K swap save-under (a hard
  drive or SD card), a MOOH's or CoCo 3's blocks; on a plain 64K with floppies they stay fixed as
  today (redraw on move as the fallback, if the owner can redraw). Builds on: the 6K swap save-
  under, the window record (multi-window, stage 3 of the deskTop split), the program switching.
- **Windowing in the UI API** ("so that both accessories and programs alike can share a common
  interface"): one set of window calls in the UI Library for every program and accessory: open a
  window (frame, title, close box, its contents as a table: item 9), move it to the front, draw
  its contents again when uncovered, close; the deskTop, the File Manager's windows, Settings, the
  accessories and TigerWRITE all on it. The same calls on a stock 64K (one window, the 3K save-
  under) and with the hard drive's swap or a MOOH (several, below); the window record the
  multi-window and switching items need. Joins item 9 (windows as tables) and the windowing items
  below.

**The CoCo 3 speaking in the background (seen 2026-11-18):** music on a CoCo 3 plays with the
pointer moving (the GIME timer's FIRQ); the software voice still runs with interrupts off at normal
speed, so the pointer rests while it speaks. To do: the voice's samples from the timer's FIRQ as the
music's are (the frames made between them), double speed kept. **The pointer moving during software
sound on a CoCo 2 (the user, 2026-11-18, asked: the 6309):** a sliced sample loop, one joystick
compare and a few bytes of the pointer drawn between samples, the left port so the DAC is not heard;
clicks still wait for the end. Comfortable on a 6309 in native mode, tight on a 6809: after native
mode.
**Done in 0.669, preliminary: TIGER boots on a Dragon 64 to the deskTop (XRoar, DragonDOS, the Becker port; changelog 0.669). 0.670: IDE beside DragonDOS (works), DriveWire by the printer-port adapter (untried: no emulator), the CoCo SDC beside DragonDOS (found; images untried in XRoar), the floppy write tried. Left: printer and serial, System Info naming the Dragon, the MOOH on a Dragon, real-hardware tests.** **Preliminary Dragon 64 support (the user, 2026-11-18: "as long as you can boot on a standard
Dragon 64. This will also test the three-way boot"; parallel and serial ports later):** with the
three-way boot: the launch disks' `BOOT` side starts TIGER on a stock Dragon 64 with DragonDOS:
the Dragon's floppy controller (DragonDOS's WD2797 at $FF40, its own control register) and keyboard
matrix as drivers, the Kernal's few CoCo assumptions made checks (the ROM calls, the start's memory
set-up); the deskTop up, files read and written. Tested in XRoar's Dragon 64 (ROMs local only).
The printer (parallel) and serial port drivers later. The steps (worked out 2026-11-18, after the
three-way disks): (1) the Dragon loader in track 0's sectors 3-18 (the launch disks' place, held
since 0.668): reads LSN 0, the root folder and the Dragon Kernal (a second Kernal file, .KERNALD,
on each launch disk) straight from the WD2797, no DragonDOS calls; (2) the Dragon Kernal, one
build switch: the floppy driver for DragonDOS's controller (the WD2797 at $FF40-$FF43, the drive
latch at $FF48: drive, motor, density, precompensation, NMI on INTRQ; data by DRQ on the cartridge
FIRQ line, as DragonDOS reads), the keyboard (the Dragon's rows are the CoCo's turned by two:
digits first), the machine kind for System Info; (3) checked in XRoar's Dragon 64 with DragonDOS
1.0. Open: on a stock Dragon 64 there is no hard drive, so the System must come from a floppy (a
156K system disk made three-way, or a 180K DragonDOS-sized one): to settle with the user.
**Done in 0.668: the three-way launch disks, the Boot disk retired (the Dragon side a message until the Dragon loader).** **Next (the user, 2026-11-17):** (1) every 156K launch disk starts the Boot disk's three ways:
`DOS` (track 34, as now), `RUN"TIGER"` on Disk BASIC 1.0 (an RS-DOS directory on track 17,
TIGER.BAS and a BOOT.BIN that runs this disk's own track 34), and a Dragon's `BOOT` greeting
(track 0, sectors 3-18: held back in TIGER's map, the root folder after them; tools/mkrbf.py
learns to keep single sectors); then the Boot disk goes (the user, 2026-11-18: "Yes, you can retire the separate boot disk"; earlier: "we shouldnt need the
dedicated dragon/rsdos boot disk unless the other boot disks can be made the same way").
(2) `make release` cut to the launch disks and the hard drive images. (3) Then the deskTop
split again (info, then steps 2-5).
**Done 0.656 (Text Box module): TigerWRITE saves on a MOOH too.** Left from it: TigerWRITE on a MOOH cannot name a document: GetString lives in the Toolkit (12 pages), which has
no room beside TigerWRITE in a MOOH's 56-page pool. Plan: GetString back into the Kernal (it is
basic to every text field), the room made by moving a larger, rarely used call out to the
Toolkit (MakeDir and the like: a jump-table entry costs nothing more); the same room then also
holds the stick-read hold for background cartridge speech on the right port (0.655 did the left).
**(CLOSED 2026-11-22) Right-port pointer during cartridge sound (0.660 left it frozen):** kept as
it is (the user, 2026-11-22: "the right port pointer seemed fine so far"). Also open: Display's wallpaper samples ignore the colour answer. (Fixed in 0.667: an accessory opened from the apps menu or by
double-click in a window is run by the deskTop after the File Manager is let go.) (0.687: done too) an
accessory opened for a document (ao_fnd) on the document's drive is run by the deskTop.
**Memory rule changed (the user, 2026-11-17):** "we dont have to worry about swap latency for
floppies anymore and treat the swapfile on the sdcards as ram": a swap file on an SD card (the
CoCoSDC, FujiNet's) counts as RAM in coding rule 13; floppy swap latency is no longer designed for.
**Wallpapers from a paint program (the user, 2026-11-17: "if saved as a wallpaper it will store a
small copy of the image so that the wallpaper viewer in the display settings can pull from it"):**
yes, the format already allows it: a wallpaper file is the 6144-byte PMODE 4 screen, then (from
byte 6144) its 64 x 48 sample in BitmapUp's form, 389 bytes (art/wallpapers.py thumb(); the
Panels engine's ST_PICTURE reads it). A paint program's "save as wallpaper" writes the same
(the sample made by the same quarter-size rule). To do with it: Display's picker to list the
wallpaper files there are (a class or a folder, System/Wallpapers) rather than the fixed
"Wallpaper 1-6", and the setting to keep a name, not a number; a documented format note.
TigerWRITE's TIGER-4 view's "TIGER 4 / 63 columns" are internal names; the menu says "63 columns".
**The save-under area (the user, 2026-11-17: "for now maintain the 3k redraw window as if it
was still being used for floppies. but we should be able to revert back to a 6k redraw window with
the swapfile on HDD/SSD"):** 3K stays the base (floppies, a plain 64K, DriveWire/FujiNet). Planned:
a 6K snapshot tier used only when it exists and a window or box is over 3K: a MOOH's or CoCo 3's
8K block (at once), else a hard drive's or SD card's swap slot (estimate 0.1-0.2 s each way on a
CoCo 2; DriveWire/FujiNet about 0.6 s at 115,200 baud: left at 3K unless the user says). The save
and restore in a module (the Kernal is full); the Kernal only a "too big for 3K: the snapshot" test
in its window and dialog code (svcheck's limit then by machine). Later, not now.
**Multi-window on a stock 64K (the user, 2026-11-17: "as long as the swap is on a fast enough
drive (direct ssd/sd card/ide access)"):** yes for several File Manager windows (re-entrant: one
code, a ~500-byte record each): what a window covered comes back from a per-window snapshot in a
swap slot (IDE/SD), else the owner redraws from its record (slower, any drive). Several programs
at once (stage 7): on 64K a switch swaps the ~14K program out and the other in, a guess of 0.25-0.5
s on IDE/SD (to measure): fine for switching by a click, not for two running together (a MOOH or
CoCo 3 switches blocks at once). Snapshot and switching code in modules, as the drivers are.
**TO DO: a windowing system on the hard drive's swap (the user, 2026-11-17: "a windowing system
that can handle the HDD swapfile (HDD/sdcard only) so if a user tries to use this on floppy it will
not work and is treated the same way as it is currently"):** several windows (and later programs)
with their snapshots and switches in a swap file, enabled only when the swap file is on a hard
drive or SD card (IDE, CoCoSDC; a MOOH or CoCo 3 uses its own memory blocks). A swap file on a
floppy, or none, leaves everything as today: one window, the 3K save-under, no switching; nothing
offered that cannot work (no error, the multi-window choices simply absent). DriveWire/FujiNet
swap counts as a hard drive for now (the user, 2026-11-17: "for testing purposes, let's include
the drivewire and fujinet as HDD (we can test it with real users)"), with a switch in Settings to
turn the multi-window support on or off (for testing). Default (the user agreed, 2026-11-17): on whenever the
swap file is on a hard drive, an SD card, DriveWire or FujiNet; the final default settled after
real users have tried DriveWire and FujiNet. A module, as the drivers are; the test
for the swap's drive kind made once at start-up (SwapScan knows the drive).
**VCC (the user, 2026-11-17):** TIGER did not boot with VCC's stock FD-502 (fixed in 0.654,
tools/test_vcc.py); the user's VCC for Linux (KDE/Vulkan port, with XRoar's wd279x core as a
second controller) is at /mnt/user-data/uploads (not built here: Qt 6, KF6, Vulkan and a CoCo 3
ROM needed). To be confirmed by the user in VCC.

**Next (the user, 2026-11-14), in this order:**
0. **Done in 0.612: the speech** (the user, 2026-11-14, a change of plans: "finish up on the
   voice support ... first then proceed with the arrangement"): see "Speech for every sound
   device" below.
1. Done in 0.613: the self-tests made to work again (`make tests`; "those are important").
2. Done in 0.614: **test programs are not for distributed disks (the user, 2026-11-14):** VM
   Test and Font Test are on a test disk of their own (`make build/coco2/tigertest.dsk`, in the
   release as -720k-80track-tests).
3. Done in 0.614: the keyboard as a driver (in D below; docs/drivers.md "Keyboard drivers").
4. Done in 0.615: the hard-drive start-up drives fix (Known issues).
**Done in 0.694: the 15MB .vhd boots on the CoCo SDC** (drive 0, DOS; changelog 0.694). 0.695: the
image is drive C once started (the hard drive: swap, system, the Memory page's choices); a
floppy image in the SDC's drive 1 is drive D. Left: try it on a real SDC (SDC-DOS's DOS reading
LSN 612); a 720K image (JVC header) in drive 1 by sector number, untried.

Done in 0.616: CoCo SDC support (the user, 2026-11-14: "work on the cocoSDC support first as
that's been people was asking for"): drivers/sdc.asm, a launch disk and hard drive images.
Done in 0.617: the "garbled" software sound (the user, 2026-11-14) was a 60 Hz buzz while
Music or Say & Play is open and not playing: the sound was on from open to close, and the
mouse's joystick reads were heard; now on only while it plays. Also found: the release disks'
BACH.SNG is refused by Music: not so (0.622: the test clicked before the list was drawn).
Done in 0.618: the Joystick panel's port waits for OK (the user, 2026-11-14).
Done in 0.619: SN_PREP, the Speech Library read when Say & Play opens (the user, 2026-11-14:
"if the speech api is used then it would make sense to load it first").
Done in 0.620: the deskTop file-list fixes; then a full disk set (the user, 2026-11-14).
Done in 0.621: the Boot disk and the introduction file (D below).
**Next (the user, 2026-11-14: "get write completed as you can, work on the printing API so
printers can be used, then 1, 2, 3"):** TigerWRITE (E below) as far as it goes; then the
printing API with real printer drivers (item 12 / File > print, the null printer first); then
the theme table (item 10), the new look (item 11), File > print everywhere.
**Networking, after the printing API (the user, 2026-11-14: TCP/IP "yes"):** one network API
for programs (open a connection to an address and port, send, receive, close; UDP later), with
drivers under it as the disk drivers are: FujiNet first (its ESP32 runs TCP/IP itself; TIGER
sends its network commands over the DriveWire link it already uses), then DriveWire 4's virtual
serial channels (the PC server makes the connection), and a native 6809 stack (a uIP-sized one)
only later, for an Ethernet cartridge or the LAST PAK, on the CoCo 3 or a MOOH (too big beside
a program on a 64K CoCo 2). First uses: the clock set from the internet at start-up (no clock
prompt with FujiNet), a terminal program (telnet, BBSes), fetching files. Rough size: the API, the
FujiNet driver and the clock one session; the terminal another. XRoar has no FujiNet: real tests
on the user's hardware. (PostScript printing: asked about and set aside for now, the user,
2026-11-14.)
**The interface after the features (the user, 2026-11-14: "if we can update the interface once
everything is done we'll go from there ... GEOWrite didn't have the best interface even with the
lack of memory"):** the features first, on the present screen; then the interface reworked.
**A ribbon-like strip on the UI Library's tabs (the user, 2026-11-14: "the tabs might even help
out tiger write by creating a Ribbon-like interface"):** on the CoCo 2 one compact row in place
of today's boxes row: a few short tabs (Text, Paragraph, Page, Insert) at its left, the chosen
tab's buttons beside them (Text: font, size, bold, italic, underline; Paragraph: left, centre,
right, full, spacing, indent; Page: margins, header, footer, page break), the whole strip hidden
by a key to give the text its row back; on the CoCo 3 version a fuller ribbon (two rows, room on
the 640 screen). After the editing features, with the interface rework.
A model to look at for it (the user, 2026-11-14: "ms-word 1.1 may have had the best interface
it's simple and BW"): early Word for Windows' plain black-and-white layout (ideas only).
**Found in the full-page tests (TigerWRITE 0.031, 2026-11-14):** on a 6,900-byte page a line
down at the window's foot took some 10 s (0.030: the window drawn twice or more a line; 0.031:
found without drawing, drawn once: about half). Still too slow: each draw measures every line
from the page's start, and the whole window is drawn for a one-line move. **Done in TigerWRITE
0.032:** the line table with checkpoints every 8 lines, and one-line moves that scroll the
screen's rows and draw only the new line (a line down inside the window under 0.13 s; past its
edge 0.5-0.9 s). Left from it: on 64K the menu-bar clock is not drawn while large fonts are
held (the UI Library is let go for them); typing at the end of a full page (no room to grow).
The full-page tests done in TigerWRITE 0.033 (down, up, across, the draft and 63-column
views, joining paragraphs; moving across no longer redraws the window). Next, the user's list
(2026-11-15): selection, cut, copy and paste (done in 0.034: drag to select, edit menu and
CLEAR+X/C/V, the clipboard in memory; left: a keyboard "select" (below, in place of SHIFT+arrows), the drag scrolling the window, the
"Text  Scrap" file for other programs, a second cursor bar after deleting to the page's end on
the MOOH). **Fixed in 0.035 by overlays** (twov.asm: TigerWRITE 49 pages again, its rarely used code in
five overlays "TW Ov A".."E"; new code for items 4-7 goes into overlays, the resident part
kept at 49 pages or less; **done in TigerWRITE 0.042: the overlays from memory (one VLIR file, "TW Overlays")**; was: the overlays from an 8K block on a MOOH or swap, under the 8K rule,
is the next step for speed: today they are read from the disk). Add-on hooks (a spell checker
and the like) in place: docs/tigerwrite-addons.md, the loader and a Tools tab on the ribbon with
the interface rework. **From DeskMate's Text Editor (looked at 2026-11-15, the user's DeskMate disk; its help file and
how it runs; the user agreed):** to the smaller TigerWRITE items: (1) a keyboard "select" - a
command that starts a block at the cursor, the arrows then extending it (SHIFT+LEFT and
SHIFT+RIGHT are TIGER's delete and tab, and it serves a joystick-only machine); (2) CLEAR+UP
and CLEAR+DOWN to the page's start and end, CLEAR+LEFT and CLEAR+RIGHT to the line's start and
end, SHIFT+UP and SHIFT+DOWN a screen up or down; (3) an insert/overstrike toggle. Find and
Replace (item 7) on its model: find from the cursor; change from the cursor to the document's
end. For later: save or print the selected block as a file, merge a file in at the cursor; a
help file for TigerWRITE (and each program), read only when asked for. (How DeskMate fits in
64K: one shared runtime, 8.6K, draws for every program, so its text program is 7.5K; one font,
32 columns, the whole file in memory.) Item 4, the font and style menus: done in 0.036. Repagination: done in 0.038 (page mode; TIGER 0.635 fixed InsertRecord); **Find and Replace done in TigerWRITE 0.043**; next the sliding window (on the system's sliding text, 0.689), show marks and the status line, then the smaller items (the user, 2026-11-15: "work on the big ones first"). Item 5, the ruler's margins, indent and tabs: done in 0.037 (TigerWRITE 50 pages: tested on the MOOH; 55 was too many - keep the resident part small). **The sliding window (the user, 2026-11-15), with repagination:** on a
MOOH, a CoCo 3 or a hard drive's swap, the whole document as one stream in 8K blocks from page 1
(geoWrite's page-break codes kept as the markers), edited through a small window in base memory
(1.5-2K, more than a screen) that writes back and slides along, crossing into the next block
near a block's end; each block kept part-empty (about 7K used) so an insert shifts one block
only; a full block gets another 8K block inserted after it (the user, 2026-11-15: "we insert
another 8K block"), and a page break typed in pushes the pages after it down, which takes care of
overflow as well; a full block is split (its second half moved into the new one, so both have
room), a small table in base memory keeps the blocks' order (2 bytes a block); neighbours that
fit in one block are merged on save (the user, 2026-11-15: the save already walks the stream),
or at once if a split finds no free block; page breaks are places in the stream (typed ones
hard, repagination's soft, moved down as text is added); repagination ends a page at its height
or at geoWrite's 7000 bytes, whichever comes first (the user, 2026-11-15), at the last word
before the limit; a soft break is where one page record ends on save, no code in the text; saved back to the page records at the markers. Frees the
window slot for the libraries, gives long documents and instant page turns, and makes
repagination a matter of text flowing in the stream. A stock 64K CoCo 2 on floppies keeps the
page-at-a-time mode. **The sliding window: how it will be built (2026-11-15), on the VM Manager's stream registers
(docs/virtual-memory.md section 10: VGetByte/VPutByte/VSeek over a VM handle, made for this):**
(1) at open, on a machine with VM (a MOOH, a CoCo 3, a hard drive's swap), every page record read
into one VM handle as a stream, page break codes at the pages' ends, a table of where each page
starts; page turns then come from memory (the first gain, alone useful); (2) the page buffer
becomes the window: the part of the stream on show and around it (2K), written back to the
stream and moved along when the cursor or the view nears its ends; the stream kept in 8K blocks
with slack, split when one fills (the block order table), merged on save; (3) repagination on
the stream: soft breaks as places, moved as text changes; (4) save: the stream cut into page
records at the breaks (records inserted as pages grow: InsertRecord, fixed in 0.635); (5) a 64K
CoCo 2 on floppies keeps the page mode. Then the font and style menus; alignment, indent and spacing while editing; repagination;
Find and Replace.
**TigerWRITE's two faces (the user, 2026-11-14; changed the same day: "lets forgo the
wordperfect style since that mostly applies to text mode wordperfect. MS word 1 would be a better
match"):** the model for both is early Word for Windows (1.x): a plain black-and-white graphical
word processor (ideas only: no names, logos or look copied). The CoCo 2 version stays on course,
geoWrite's layout, with Word 1's best ideas added as features: show/hide the marks (paragraph
ends, tabs, spaces, page breaks drawn as symbols, over geoWrite's escape codes), a status line
(page, line, column), a CLEAR key for every command, Find and Replace; later spelling, word
count, styles flattened to plain codes on a geoWrite save. Order: lost keys and full-page
tests; selection, cut, copy, paste; the font and style menus; alignment, indent, spacing;
repagination; show marks and the status line; Find and Replace. **A dedicated CoCo 3 version**
(the user: "it could work if we make a dedicated coco 3 version") takes Word 1's layout as its
model: a toolbar row, a ribbon of font, size and character styles, the ruler with its paragraph
buttons, the whole page's width on the 640 x 225 screen, the status bar; on the same engine
(geoWrite files, records, the Font Library, line breaking), as geoWrite 128 stood beside
geoWrite 64. After the CoCo 3 base runs; the CoCo 2 work now carries over to it (keep the
screen's size and the window's in one place).
**When time permits (the user, 2026-11-14): "add a coCOSDC boot or prep disk and or shared HDD
image":** the shared hard drive image done in 0.616 (the user: "you dont have to rename the VHD
just make sure the other HDD files all can use it": tigerhd.vhd serves IDE, DriveWire and the
SDC as it is); still to do, a prep disk that writes the SDC's STARTUP.CFG or mounts images (its "M:" command) from TIGER.
Then: the deskTop list fixes; the boot disk and the
introduction file; TigerWRITE's lost keys and full-page tests; the new look, theme table first.

**Tried by the user (2026-11-14):** all-virtual on a hard drive's swap against a MOOH on a
CoCo 2: "very little difference" (it will vary with the set-up; an SD card's wear is no
worry at these sizes). Rule 13's count of a hard drive's swap as real capacity holds.

**First, ahead of the rest (the user, 2026-11-11):**

A. **The I/O Library, then one Disk Utilities program.** A shared module, loaded on demand like the UI
   Library, for what Disk Copy, File Copy, Format and Verify each do their own way: copy memory
   (base first, then VM: rule 13 in one place), runs of sectors with retries, the allocation map a
   sector at a time, opening a drive and its kind, progress and the error box. Order: the list of
   calls agreed with the user; Disk Copy and File Copy onto it (results as 0.567); Format and
   Verify; then one Disk Utilities program (rename, copy, verify, format) and the deskTop's disk menu
   folded into it (the user: that was always the plan; open, close and eject: to place). Written so
   it can run from the library window (B). **Done in 0.570:** the library (IO_GETMEM, IO_FREEMEM,
   IO_RDSEC, IO_WRSEC, IO_OPEN) and Disk Copy on it; 0.571: File Copy on it. **0.575: Disk Utilities**, one
   box with the four tools, each still its own file read when chosen; the disk menu: open, close,
   eject, utilities (eject has no other place yet; the menu can go when it has). **2026-11-12:
   Format and Verify onto the library looked at: not worth it** (they call ReadLSN/WriteLSN
   directly; about 100 bytes shared). **Left, inside
   only:** the map calls (IO_MAPGET, IO_MAPFLUSH, IO_MAPTEST, IO_MAPMARK, IO_MAPNEXTFREE),
   IO_PROGRESS and IO_ERROR, with Format and Verify on them (the code the four share is about 0.8K
   of their 7.4K). The introduction file still names the old disk menu (with D below).
B. **The library window on a MOOH.** Read 2026-11-11: NitrOS-9 Level 2 for the MOOH
   (gitlab.com/tormod/level2mooh) is the CoCo 3 kernel with a dozen patches: the MMU on from boot,
   every slot a MOOH block, code run from them; the screen at fixed addresses the kernel keeps for
   itself, shown from the CoCo's own RAM because a CoCo 1/2 write lands there too whatever block is
   mapped; vectors from the fixed RAM at the top. So code CAN run from MOOH blocks (TIGER's Kernal
   top 8K already does, block $3E). The one rule: the screen's addresses ($0400-$1BFF) are never
   written through another block, so slot 0 stays; under a switched slot the base RAM is scrap.
   **0.598: its first part done, the fonts** (kernal/fontx.asm): the Font Library's fonts in
   two blocks, read through the window only while a character is drawn, so the program may
   still lie under it. **0.600: the second part done, libraries' code from the window**: two
   more blocks when 8 are free; group A = File Tools, I/O, Font, Sound; group B = the UI Library.
   The window's pool pages are taken only while they are loaded (a dynamic reservation, not a
   fixed program limit). Libraries that call back into a program (Toolkit, File Selector, the
   panels, the VM Manager) stay in the pool. Left: the window from swap with no MOOH (below).
   Plan: $6000-$7FFF a library window on MOOH machines, the program in $2000-$5FFF.
   **Sizes count in whole 8K blocks (the user, 2026-11-11): a 16.1K program takes 24K.** So:
   the program area is two blocks, of which $2000-$27FF is the save-under area's: 14K usable. The
   deskTop with its file list is 16.6K: about 2.6K to shed (built-in icons 1.2K to the System
   file, the trash code 0.9K to the Trash module, the list code tightened), and a size limit the
   build checks, as the Kernal's: a byte over costs a block, and the next block is the window.
   Small libraries share a block: the UI Library (3.5K), the VM Manager (3K) and the disk cache
   (0.6K) are 7.1K, one block, all present at once and calling each other directly; the I/O
   Library starts a second. Each program and library group gets a block budget.
   The window's block can come from swap too (the user, 2026-11-11): with no MOOH it is copied
   in from the swap file when a library is called, and back if its data changed: one mechanism,
   three speeds (MOOH at once, a hard drive's swap quick, a floppy's up to 32 sectors a switch). A stock 64K CoCo 2 gains nothing: there the deskTop is slimmed (icons 1.2K, the
   trash code 0.9K to the Trash module, the VM list code tightened) or the modules take turns.
C. **Done in 0.572:** the deskTop's file list, 16 files kept and read as the rows are shown, on
   every machine (the user, 2026-11-11), 255 files a folder; the VM list (`wip-dtvm`) dropped.
   "Swap: 0K" in System Info: done in 0.574 (and a swap file is looked at with a MOOH too).
D. **The introduction file (the user, 2026-11-11; "the manual is for later"):** a "Starting TIGER"
   section near the top, a case a machine: Disk BASIC 1.1 (`DOS`); Disk BASIC 1.0, which has no
   `DOS`: a short type-in BASIC starter (a small machine-language routine reading track 34 through
   DSKCON and jumping to it, saved once to any RS-DOS disk or cassette) and a ready-made starter
   disk image, tried against a 1.0 ROM first; the Dragon 64: does not start yet (DragonDOS's BOOT
   reads track 0, where the TIGER disk keeps its own sectors: room to set aside; with the Dragon
   build).
   **Done in 0.621: the Boot disk and the introduction file's "Starting TIGER"** (the Dragon
   side greets and returns to BASIC until the Dragon build). **The boot disk (the user, 2026-11-13):** a Boot disk beside the System disk (the System disk
   as it is: `DOS` on Disk BASIC 1.1). The Boot disk is a standard RS-DOS disk that is also a
   DragonDOS disk (the RS-DOS directory on track 17, DragonDOS's on track 20, the shared sectors
   marked used in both): `DOS` (its track 34), `RUN"TIGER"` or LOADM on Disk BASIC 1.0, `BOOT`
   on a Dragon (its track 0). Each starts one small loader: which machine (by its ROM), "Insert
   your TIGER System Disk", a key, TIGER's start-up sectors read with the ROM's own disk call
   (DSKCON, or DragonDOS's), and run; it tells TIGER which machine it is on. Steps: the CoCo
   paths tested in XRoar; the DragonDOS side with a stub in XRoar's Dragon 64; the Dragon start
   with the Dragon build. Fallback if the two-format disk is fussy: one small boot disk each.
   **The Dragon by drivers (the user, 2026-11-13: "could be accomplished by future drivers"):**
   the floppy (WD2797 at other addresses, its own control register), the keyboard (another table),
   printer and serial as drivers, chosen at start from what the boot disk reports; the Kernal's
   few CoCo assumptions (addresses, the start's memory set-up, ROM calls) made checks. Meanwhile:
   new Kernal code machine-neutral (hardware through drivers or tables).
   **The keyboard as a driver (the user, 2026-11-13: "in case someone has an XT adaptor"):** the
   Kernal keeps the buffer, repeat and handing keys out; a driver answers which keys changed each
   60th: the CoCo matrix (built in, the default from the first moment), the Dragon's table, the
   CoCo 3's extra keys, adapters that send codes (XT, PS/2, serial; those that copy the matrix in
   hardware already work), other layouts. Chosen in Settings or from the boot disk. Small; can
   come early (system level).
   **0.614: the mechanism done** (kernal/kbd.asm, KeyDriver; tools/test_kbd.py): a driver fills
   the virtual CoCo matrix each 60th (or queues a code of its own); the built-in CoCo matrix is
   the default. Left: drivers for real adapters and the Dragon, and choosing one in Settings.
E. **TigerWRITE, under way (the user, 2026-11-11: open and save first).** Order:
   1. Done: a sample geoWrite document, "Sample Letter", in USER on the TigerWRITE disks
      (`tools/gwdoc.py`, mkdsk `--gwdoc`; `--dump FILE` shows a document's records): two pages,
      rulers, font changes, tabs, a page break.
   2. Done (TigerWRITE 0.003, TIGER 0.577): open, close, the pages turned, the text shown in the
      system font, the arrows across and down the page. Not yet: alignment, indent, line
      spacing, the header and footer, pictures. (A page: geoWrite's full 7000 bytes since
      TigerWRITE 0.004.)
   3. Done (TigerWRITE 0.005, TIGER 0.579): file > update, and a changed page written on a page
      turn, close and quit; the Kernal's record calls written for TIGER's files. To do when
      there is typing: try a page that grows (a new run at the file's end); then the tidying
      (the sectors left behind, the 48-segment limit, the size in block 0, DeleteRecord and its
      kin); "save changes?" on quit, close and open; repagination.
   4b. Done (TigerWRITE 0.013): the ruler 8 rows high as geoWrite's; the row of boxes under it
      (LEFT/CENTER/RIGHT/FULL, SPACING 1/1.5/2, in TIGER 4, showing the first paragraph's;
      clicking them: with editing); the page box right of the style menu (number + position mark).
      0.014: the box is the whole page, the mark the window on it (its width the window's).
      With editing: the mark dragged to move the window, as geoWrite's.
      The user, 2026-11-11 (for later, with a geoWrite 64 screen): the first item of the
      tiger (geos) menu is the info of the application in front: "deskTop info" on the deskTop,
      "TigerWRITE info" in TigerWRITE (TIGER's own info not shown there). geoWrite's geos
      menu: geoWrite info, the desk accessories, change printer. Its title bar when a document
      is open: striped, the name in the middle. At the page's full width the mark fills the
      page box side to side (done in 0.014 for the draft and 64-column views).
   5a. In hand (TigerWRITE 0.019): typing works (cursor, insert, delete, arrows, click; the
      cursor's line drawn alone after a key; waiting keys taken in one batch: twedit.asm).
      The page is in pool pages sized to it (0.019), so two fonts fit on 64K. Layout settled
      by the user: boxes row, line, ruler, line, text. Saved and read back: yes, also a page
      that grew (WriteRecord's new-run path).
      0.020: file > new, an empty document at start, "save as" on the first save (File Tools
      routine 8 makes the file).
      0.591 (from the user's first test of the 720K disk): the File Selector lists ".." and,
      at the top, the other drives; a document opened on the deskTop starts TigerWRITE.
      Open: the deskTop's ao_find looks at only 4 files of a class for the program.
      0.592: the 156K system disk builds again (no swap stub: mkdsk --swap -1; 0K free on
      it). TigerWRITE is NOT for that disk (the user): its own 156K disk "TigerWRITE" is
      essentials only (see changelog 0.592), no swap (41K free; the user allowed "maybe 24K":
      left off until TigerWRITE uses virtual memory). Kernal 0.950 clears dataFileName at
      start. NOTE: plain "make" builds only tiger.dsk; the other disks are made by name.
      0.593 (TigerWRITE 0.022): redraws cut down (the user: the flicker): a line from the edit
      on; cursor moves draw no text; a changed break draws from the cursor's line down.
      MEMORY IS AT THE EDGE on a system disk: TigerWRITE takes the deskTop's room at start.
      Every growth of twedit.asm risks the fonts again: overlays, or the fonts in extended
      RAM, soon. STILL TO DO for redraws: stop a from-the-line-down draw where the lines
      below start as they did.
      0.595 (TigerWRITE 0.024): a key's redraw stops at the first line below the cursor's
      that starts where it did on the row it did (gl_tab, gl_adj in twpage.asm).
      RULE (the user, 2026-11-12): system-level fixes and updates go before an application's.
      FONT LIBRARY (the user, 2026-11-12; 0.596-0.597, Kernal 0.951, TigerWRITE 0.025):
      apps/fontlib.asm, include/fontlib.inc; an as-needed library answering to the Kernal,
      beside the display driver. TigerWRITE uses it. FN_USE, FN_DROP, FN_FIND, FN_LIST,
      FN_SIZES all tested by Font Test (apps/fntest.asm, make build/coco2/fntest.dsk).
      0.597 fixed font numbers above 255 (Manx, 600). The Fonts accessory stays apart (it
      keeps nothing; the library beside the deskTop does not fit). 1168 bytes: 5 pool pages.
      0.598 (Kernal 0.952): the fonts in extended RAM (kernal/fontx.asm): two 8K blocks, the
      window $6000-$7FFF mapped only while a character is drawn. Item B's first part.
      NEXT:
      (1) done in 0.595; and in TigerWRITE 0.030 no key is lost to a long draw: each line
          drawn moves the keys waiting into TigerWRITE's own queue of 64, used first (test:
          54 keys typed fast at the top of a page, ENTER every third: 0.029 lost 14, 0.030 none).
      (2) test: UP, following the cursor down the window and across, the draft and 63-column
          views, delete joining paragraphs, a full page (7000 bytes), the pool full.
      (3) "save changes?" on quit/close/open: done in 0.026. Clicking the boxes: done in 0.028
          (and spacing drawn); FULL drawn justified in 0.029. The page-box mark dragged: done in 0.027 (across; down
          not yet: the window's top would need the lines' count to stop at the end).
      (4) VICE: geoWrite 64 runs here and is driven by tools/vicegeos.py (0.594): boot
          GEOS64.D64 in drive 8, APPS64.D64 (a copy, files deleted for room) in 9; click
          drive B (293,72), geoWrite (108,57), file (38,7), open (48,19), "Open" (103,87),
          Open (223,65): ReadMe is open. GEOS coordinates = screenshot - (32,35). Keys: real
          ones through xdotool (poking keyData does not work). SPEECH/SOUND (the user, 2026-11-12): 0.599: the Sound Library and Say & Play done (bytes
          checked in XRoar; not heard: the patched XRoar fakes speech, has no AY chip; its
          status bit 6 is the User Guide's inverted; its -trap-byte refuses every trap).
          0.601: Music, the DeskMate song player (the user's BACH.SNG from PC DeskMate; the
          format in docs/deskmate-sng.md): a voice a tone, tempo Slower/Faster (the file's own
          tempo not found yet: more songs would tell), a click or key stops. Timing checked with
          the register writes stubbed (the patched XRoar's cartridge has no AY: each byte it is
          sent counts as text and it goes busy for seconds). Real-cartridge test: the user.
          0.603: Music reads DeskMate's songs properly (every note, the pitch an octave up,
          the file's tempo; checked against the user's 22 Personal DeskMate 2 songs, used for
          analysis only). 0.605: the sound manager (item 6): the Sound Library plays notes by
          voice and key on whichever device's driver there is (the Speech/Sound Cartridge's
          first, snd_ssc.asm), and whole songs (SN_SONG, SN_PLAY): repeats, first and second
          endings, tempo changes, the triplet and double-dotted lengths (docs/deskmate-sng.md).
          Music and Say & Play on it; a click or a key stops a song (a press already held at
          the start does not).
          0.602: the mouse kept the sound mux off the cartridge (CA2/CB2 are both the joystick
          axis and the sound source): fixed, Kernal 0.955. The user's XRoar's cartridge rewritten
          from the Service Manual (an AY-3-8913, the status bits right, headless audio): Music
          heard in a recording, in tune. The 60 Hz tick under cartridge sound (the mouse's
          joystick read puts the mux on the DAC for a few microseconds each frame): answered by
          the LEFT port (the user's idea, 2026-11-12): mux 2 (left X) is the cartridge's own
          setting, mux 3 (left Y) silence, so no DAC spike; recorded clean with the normal build
          (xrdev --left). In the tester notes. Tried in 0.622 and left out: sound off ($FF23 bit
          3) for the read only changes the tick's shape (recorded); the left port is the answer.
          XRoar: speech is now an original text-to-speech (sp_tts.c), about half the words
          recognised by an offline recogniser; the real voice would mean porting MAME's
          coco_ssc (TMS7040 + SP0256) with the user's own ROM dumps (not shipped).
          xroar-dev-all-patched (the user's zip/tar.gz, 2026-11-12): 57 patches on XRoar 1.12.1;
          adds the Speech and Sound cart (-cart speech), WordPak 2+ (-cart wordpak), CoCoVGA
          (-cocovga), CoCo 3 2MB (-m coco3-2m etc.), CoCo SDC, CoCo XT. Built headless with
          build/build-linux.sh; tools/xrdev.py uses it (XRDEV). TIGER's tests give the same
          pictures as the old build; TIGER boots with -cocovga. For later: CoCo 3 2MB for the
          CoCo 3 version; WordPak/CoCoVGA as video drivers; speech as a sound device.
      vice-mcp (the user's zip, 2026-11-12)
          builds headless here and is driven by tools/vicemcp.py (build line in its
          header): clicks, screenshots and keys work (keys only by the matrix tool with
          press and release by hand; 1.5 s after each key). A new workspace needs the zip
          and the build again (about 5 minutes); tools/vicegeos.py needs only apt's VICE.
          Use it next for: the ruler's margin and tab marks, the menus, text selection.
      Later: fonts in extended RAM (item B), code in overlays as geoWrite's.
   4. Done (TigerWRITE 0.006-0.012): the window, the ruler, the clock; the views (page, draft,
      63 columns inside the outline since 0.015, was 64: options menu; TIGER 4); the page view's fonts and styles, geoWrite's way.
      Left for later: justified text, line spacing, super- and subscript, decimal tabs,
      pictures; the fonts' buffer in extended RAM (the library window, item B) so a MOOH
      machine holds more; the font manager moved to a library with Fonts (the accessory) on
      it; the font and style menus (they act on text: with editing).
      **geoWrite 64's screen (the user's picture, 2026-11-11), beside TigerWRITE's:** the menus;
      right of them a small page box (the page's number, and where the view is on the page);
      then the name in a striped tab; the ruler across the whole width with the margin and tab
      marks on it; under the ruler a row of boxes to click: LEFT, CENTER, RIGHT, FULL
      (justification) and line spacing 1, 1 1/2, 2; then the text, no frame, a bar for the
      cursor. TigerWRITE has the ruler, the page number, the name (in a window's title bar: the
      user's choice). To add with editing: the margin and tab marks on the ruler; the row of
      justification and spacing boxes (in TIGER 4 it fits 256 dots; it costs a line of text); the
      cursor.
   5. Typing and editing; the edit code a library Notepad can share.
   **The disks (the user, 2026-11-11): 156K standard, a bigger one if need be; no swap file on
   them** (one on another drive's disk is used; booted straight into TigerWRITE it may not need
   one). `make build/coco2/tigerwrite156.dsk`: the program, its modules, three fonts (California,
   Roma, University: the user agreed, 2026-11-11; all eight left 2.75K free) and the sample. `tigerwrite360.dsk`, `tigerwrite720.dsk`: the same, more room.
   The 360K and 720K disks may carry more as needed (the user, 2026-11-11: extra fonts, a swap
   file, and so on).
   `make build/coco2/tigerdocs.dsk`: a documents disk for drive B, the sample and a 32K swap
   file: the swap tests run with it (TigerWRITE's drives set to two floppies).
   **Extra memory and the CoCo 3 (the user, 2026-11-11):** TigerWRITE uses a MOOH's or a CoCo 3's
   memory through virtual memory, without knowing which it is. Whether the CoCo 3 gets a version
   of its own, as the C128 has geoWrite 128, is undecided (the user is weighing it): the gain
   there is the 640-dot screen, the whole page's width on show. Until then: the screen's width
   and the window's size in TigerWRITE come from one place, not constants through the code, so
   one program can serve both or a second build is cheap.
   **Test every step with the swap file (the user, 2026-11-11):** the documents disk in drive B
   has a 32K one; stock and with the MOOH. The page is 480 dots wide, the screen 256: a window onto it,
   scrolled sideways, as geoWrite on the C64.


1. **Memory, next steps** (0.608: a desk accessory takes File Tools' and the UI Library's room
   before the deskTop's; the deskTop's size checked at build, 55 of 56 pages; Tora's frames are
   kept by the Disk Cache on a MOOH or CoCo 3; the window from swap on a 64K CoCo 2 would cost
   room; System Info stays on VM_SB: VMInfo mixes RAM and swap)
   - Tora reads its animation frames from its own file as needed, so it fits beside the deskTop
     (it is 8.9K and is the accessory that still makes the deskTop go).
   - The same for Notepad, the Calculator and the deskTop: each checks what it needs and uses extended
     memory only when the 64K cannot hold it (coding rule 13).
   - Remove C64-era memory leftovers from the Kernal as found. (The module call stubs: done in 0.559.)
2. **Item 9 — windows described as tables.** A program lists its window and controls (title, text,
   rules, radio buttons, spinners, the button pair); the UI Library draws them and says which was
   clicked. Keep the UI Library no bigger: Fonts sits on a page boundary, so check 18 and 24 point still show.
3. **Item 10 — the theme table.** **Done in 0.713** (docs/themes.md, docs/tigerdraw.md): the record,
   loaded at every start, and TigerDraw's scripts in it. The look in one place, used by the Kernal's dialogs and menus too,
   ready for the CoCo 3's colour themes.
   **The user may change the colours and the theme (the user, 2026-11-13)**: a Theme page in
   Settings (the desktop's colour, pattern or later a picture; the accent, orange by default;
   the palette's 16 on a CoCo 3), kept with the other settings.
   **Settings storage (the user, 2026-11-13: "TIGER.pref might need to become a registry when a
   Harddrive is involved. save the TIGER.pref for removable media"):** on a floppy (removable
   media) TIGER Prefs stays as it is, a small fixed record. On a hard drive, a registry: one
   file of named keys and values in sections (e.g. Sound/Device, Speech/Voice, Theme/Accent, a
   driver's own pages, each program's settings, the 512K deskTop's object places), read and
   written through Kernal calls (get, set, delete a key) so drivers and programs keep their own
   settings without new fixed bytes. On first start from a hard drive, the registry is made from
   TIGER Prefs; a floppy started beside a hard drive keeps using its own TIGER Prefs.
   **(0.703: first part DONE)** the calls (I/O Library IO_RGET/RSET/RDEL/RLIST/RMAKE,
   apps/iolreg.asm) and Start-up making the registry and copying TIGER Prefs' settings into it at
   every start. **Next:** the panels (Drives, Clock, Input, Display, Multi-Pak, Sound, Memory)
   save into the registry on a hard drive system and the Kernal's start-up reads them from it
   (then TIGER Prefs is the floppy's alone, and the copy at start stops); the Memory choice
   (Prefs byte 47) as a key; programs' own keys (the Applications chat: claude/NOTE-for-apps-
   registry.md); later, the registry growing past 2K.
   **(0.705: DONE, in System, protected, kept current by the panels; changelog 0.705.)**
   **For a future update (the user, 2026-11-28: "yes, add the change for a future update"):
   the registry in the System folder**, not the top folder (it is critical to the system, as
   the Kernal file, drivers and libraries are; users tidy the top folder). (1) "TIGER Registry"
   made and found in System (iolreg.asm rg_find/rg_dirput walk System, one folder deeper);
   (2) Start-up moves one made by 0.703-0.704 in the top folder into System (its directory
   entry moved, nothing copied); (3) the file marked protected, so Delete and the Trash ask or
   refuse; (4) floppies keep TIGER Prefs where it is.
4. **Item 11 — the new look.** Modernised, not rounded everywhere (small rounded parts come out as circles),
   then the old Classic drawing code removed.
   **The user, 2026-11-13:** it replaces both the current look and Classic: TIGER's own look,
   "its own thing for TIGER", across the board (graphic title bars, icons with dithered
   shadows, borders, extra details), and one that carries to the CoCo 3 (e.g. a 640 x 225
   version of the 256 x 192 look). So: designed as rules and sizes in the theme table (item 10),
   not pixels fixed in code: bar heights, border widths, shadow depth and dither, spacing; the
   icons drawn for each pixel shape (the 640-dot screen's pixels are narrow: icons are redrawn
   for that screen, not stretched; and the CoCo 3's icons are a set of their own anyway, with
   4 to 16 colours, the user noted 2026-11-13). Mock-ups, first draft (2026-11-13, kept in the
   scratchpad's mock/mock.py, not shipped): the deskTop, the file menu over a held icon, and
   Settings as one window with a category list and paged tabs (a driver adds its pages).
   **Second draft chosen as the direction (the user, 2026-11-13: "OK NOW you're onto
   something..."; the first looked dated and "more Mac than its own"):** art/look_mock.py,
   pictures in docs/look/: rounded shapes everywhere; solid black and dither in equal parts; the
   tiger-stripe motif at the right of each solid title bar; a solid menu bar with the tiger mark
   and the clock on a white pill; the drives on a solid rounded shelf; a dithered path bar, a
   slim dithered scroll track with a solid thumb, a solid status foot; labels on rounded pills;
   new icons (applications as rounded solid tiles with a white glyph and a dithered foot,
   documents as white pages with a solid fold, a black badge and a dithered foot); Settings as a
   dithered category list with a solid pill, solid/dithered tabs, a segmented switch, filled
   sliders, a solid default button. Next: refine with the user, then the 640 x 225 version.
   Plan and estimate (7-13 sessions):
   (1) mock-ups at real size (deskTop, window, dialog, menu, icon sheet), agreed before code;
   (2) the theme table and the drawing moved out of the Kernal into a theme module (the Kernal
   has a few hundred bytes free); (3) frames and controls from the theme; (4) about 40 icons;
   (5) every program checked, the 156K disks re-fitted (11K free), Classic removed. Risks:
   Kernal room, the deskTop at 55 of 56 pages (its art to a file), the 156K disk.
   (0.610, the user, 2026-11-13: the drive icons redrawn as a square 5 1/4" disk and a 3 1/2"
   disk with its shutter, ahead of the rest of the new look; drawings of the drives themselves
   were tried and dropped.)
   - **Dithered shadows on all the icons (the user, 2026-11-13; the drives done in 0.610, "the
     rest can follow later"):** the deskTop's file icons, the Settings and Disk Utilities icons,
     the dialog boxes' and windows' shadows, as part of the new look.
   - **One icon set, drawn once (the user, 2026-11-13):** each icon is drawn once, as the 320 x
     225 screen's 24 x 21 in 16 colours; the 640 screen's (each pixel two dots wide, the colours
     mapped to its 4) and the CoCo 2's (one bit: light colours white, dark ones and lines black,
     the middle ones a half pattern) are made from it by tables, as the mock-ups already do
     (art/look_coco3.py M4, art/look_mock.py ONE). Made when the icon is loaded: a 16-entry
     table doubles a pixel's width and maps its colour, cheap on a 6809, so a file carries one
     picture; the maps live in the theme, so a user's theme changes them too. An icon may carry
     a hand-drawn version for a mode as an option, where the made one is not good enough.
   - **The PC character set for the terminal (the user, 2026-11-13: "we'll use them since I like
     the tandy look and it fits with the coco as it too is a tandy machine"):** code page 437,
     all 256 characters (lines, double lines, blocks, shades, suits, arrows, accents), as a
     font the Font Library loads, so any program can use it. 8 x 8 (the 640 screen): the Tandy
     1000's font from the Ultimate Oldschool PC Font Pack (VileR, int10h.org; CC BY-SA 4.0:
     credit it, the font file keeps that licence and ships with its licence text, as the OFL
     fonts do; TIGER's code is not affected). 4 x 8 (the 320 screen's virtual 80 columns): our
     own, drawn to follow the 8 x 8 one's shapes. **Fetched 2026-11-13** (v2.2, its LICENSE.TXT
     is CC BY-SA 4.0, (c) 2016-2020 VileR): fonts/tandy1k/ holds the Tandy 1000 (II) 8 x 8
     (200-line) and 8 x 9 (225-line) as text, with the licence and a README crediting it. The
     8 x 9 gives a full-screen 80 x 25 that fills the CoCo 3's 225 lines exactly.
   - **The inverted halo (the user, 2026-11-13: "black on black or white on white don't work.
     there should be an inverted halo if that was to happen"):** wherever an icon's (or a
     shape's) edge would meet the same colour behind it, a 1-pixel ring of the opposite colour is
     drawn round it (as the pointer has); in the mock-ups since 2026-11-13 (the drives on the
     black shelf). A rule of the drawing code, not of each icon.
   - **RS-DOS file icons in the new look (the user, 2026-11-13):** .TXT (text), .BIN (machine
     language) and .BAS (BASIC program) each an icon of its own (the old set has rsbas, rsdata,
     rsbin, rstext: redrawn in the new style).
   - **TIGER's files told from OS-9's at a glance, not by text alone (the user, 2026-11-13):** a
     mark on the icon itself (e.g. a corner badge or a different foot: the TIGER foot dithered,
     OS-9's a solid band with "OS9"), the same rule for RS-DOS's, so a disk of mixed files reads
     at a glance.
   - **The CoCo 2: one window at a time (the user, 2026-11-13):** the deskTop shows one window;
     opening another replaces it; desk accessories open centred on the screen. **A 128K CoCo 3
     works close to the CoCo 2 version** (one window, accessories centred); **a 512K CoCo 3 may
     have several windows, moved and placed by the user** (the user, 2026-11-13). Chosen by the
     memory found at start, not by the machine alone.
     **The 512K CoCo 3's full deskTop (the user, 2026-11-13: "the drives and even other
     documents can rest independently on the background like OS/2"):** drives, the printer, the
     trash, documents, folders and programs are objects on the desktop itself, each where the user
     put it (the places kept); windows open over them, several, moved and sized. On a 128K CoCo 3
     the layout is fixed as on the CoCo 2 (unless it fits in memory); the 512K deskTop stays
     backwards compatible with CoCo 2 TIGER (the same programs and calls). Mock-ups:
     docs/look/coco3-*-workplace.png. **Order for the CoCo 3 version (the user, 2026-11-13):**
     first the static deskTop for 128K (as the CoCo 2's: fixed places, one window, the drive
     shelf), then movable windows if they fit, then the 512K full deskTop.
     **Multitasking (the user, 2026-11-13: agreed):** the CoCo 2 and a 128K CoCo 3 stay
     cooperative, as GEOS (the event loop; desk accessories and background jobs on timers: music,
     a print spooler, the clock). The 512K CoCo 3 is preemptive, as NitrOS-9: each program its
     own MMU map (so its own direct page, r0-r15), a scheduler on the 60 Hz tick (a switch about
     100-200 cycles of a 60th's 15,000-30,000), the deskTop the screen's one owner drawing for the
     others (or a drawing lock: the Kernal is not re-entrant); CoCo 2 TIGER programs run
     unchanged, one task each. The limit is drawing, not switching: keep redraws small. **The drive shelf (the solid bar of drives at the right)
     stays for the fixed deskTop** (the CoCo 2 and a 128K CoCo 3; the user, 2026-11-13: "the
     drive bar is a good idea for fixed position desktop"); the 512K deskTop has the drives loose
     on the background instead.
   - **The window itself follows the pointer on a 512K CoCo 3 (the user, 2026-11-14):** a
     dragged window is shown whole as it moves, not as an outline. Not by the scroll registers
     alone (the user's first idea: they move the whole picture, and a split moves everything on
     the window's lines with it; usable only when the window is alone on its rows over a plain
     background). By a fast copy: the window's picture kept off-screen (512K has the room), each
     move the background put back and the window copied to its new place; a 200 x 100 window in
     16 colours is about 10K, about two frames a move at double speed: an estimate of 10-15
     moves a second, in 2-pixel steps sideways (byte-aligned). To measure. A 128K CoCo 3 and
     the CoCo 2 keep the outline.
   - **The third draft is the agreed look (the user, 2026-11-13: "YES! those are the
     mockups!").** Build from art/look_coco3.py and docs/look (the TIGER Look Book).
   - **Third draft, the CoCo 3 (the user, 2026-11-13: the icons "a bit cartoony", "excess
     dither when solid colors, patterns, or even an image could work. OS/2 Warp and even windows
     did it this way"):** icons drawn as the objects themselves, lit from the top left (a light
     and a dark edge), thin dark outlines, real colours, no tiles; a solid desktop (teal) or a
     woven pattern (the 4-colour screen), later a picture; solid shadows in 16 colours,
     dithered in 4 (the user: a solid black shadow makes the icon lines look bold). The 640 screen's 4
     colours are black, buff, light grey and orange. The CoCo 2's icons to follow in the same
     manner (one bit: lit with dither only where it must).
   - **CoCo 3 colours (the user, 2026-11-13):** 16 colours, not BASIC's 9 (its RGB defaults
     repeat registers 8-15): TIGER sets its own 16 from the 64 (the 9 plus dark and light grey,
     navy, brown, dark green, purple, sky blue). In 16 colours the parts are solid; dither is
     kept for backgrounds and shadows ("it don't have to rely on dither as much"); the 4-colour
     640 screen keeps dither as the CoCo 2 does.
   - **The CoCo 3 mock-ups (2026-11-13):** art/look_coco3.py, docs/look/coco3-*.png: 320 x 225 in
     16 colours and 640 x 225 in 4, the CoCo 3's default RGB colours; the deskTop (icons and a
     list view on the 640 screen), Settings, TigerWRITE (the whole page's width on the 640
     screen), Save As, Music, and the colour icon sets (the 640's drawn twice as wide). Kept as
     an Artifact gallery for the user too ("TIGER Look Book",
     claude.ai/artifact/BH4p2ERdK8R5Dr9awH1jkH; its page is docs/look/index.html). Ideas in them to confirm: a "Robot" voice, a Network
     page in Settings, Music's progress bar and voice levels, the list view's columns.
   - **The file menu on one button (the user, 2026-11-13; later):** for a one-button mouse or a
     joystick, press and hold on an icon for 3 seconds without moving: the file menu (the context
     menu) opens over the icon; move to an item and let go to choose it; let go off the menu to
     cancel. Moving the pointer within the 3 seconds makes it a drag, as now.
5. **Item 12 — File > print**, last. Needs a printer driver.
6. **Sound devices behind one interface (the user, 2026-11-12: "for future reference": as MS-DOS
   programs had drivers for each sound card).** GEOS has no sound API (a beep), so TIGER's own: the
   Sound Library becomes the manager, the cartridges drivers (module class MC_SOUND, loaded as
   the disk drivers are, chosen in Settings): the Speech/Sound Cartridge (AY-3-8913, 3 tones +
   noise, speech), the Orchestra-90/CC (two 8-bit DACs: the tones made in software), the CoCo's
   own 6-bit DAC (1-2 voices in software), the Games Master Cartridge (SN76489, 3 tones + noise,
   DeskMate's own chip). Calls by voice and piano key (note on/off, volume, quiet, how many
   voices, speech if any), not by chip register: Music and Say & Play then play on any of them.
   **Interchangeable (the user, 2026-11-12: "make sure it's interchangeable ... the same song can
   also play on the Orchestra-90"):** a program never names a device. It asks the manager how many
   voices there are and plays notes by voice, key and length; the driver chosen in Settings (or
   found: the cartridge's status at $FF7E, else the DAC) makes them. A song with more voices than
   the device has drops the highest-numbered ones, so every song plays somewhere.
   Planned drivers:
   - Speech/Sound Cartridge: 3 voices + noise + speech (today's Sound Library, as a driver).
   - Software synthesis, one engine for the DACs (the user, 2026-11-12: three voices; a key stops
     it): each voice a 16-bit phase counter, its top bit the square wave; summed and written each
     sample, ~70-75 cycles a sample for 3 voices: ~12 kHz on a 0.89 MHz CoCo 2 (more on a CoCo 3
     at double speed). Interrupts off while it plays; every 256 samples (~50 a second) the loop
     reads the keyboard (any key stops) and steps the song, between samples, so the timing stays
     even (no interrupt: one would hold up a sample 60 times a second, a buzz). The samples
     counted put the clock right afterwards; the mouse rests meanwhile (no joystick ticks).
     Outputs: the CoCo's 6-bit DAC ($FF20, the mux on the DAC); the Orchestra-90's two 8-bit DACs
     (left $FF7A, right $FF7B, the mux on the cartridge: the voices spread over the two sides).
   - CoCo 3: its own software driver (the user, 2026-11-12: the GIME handles its interrupts;
     three voices with the mouse moving is doable): the GIME timer's FIRQ at a steady rate
     makes each sample (FIRQ saves only PC and CC), ~8 kHz at double speed is about half the
     CPU, so the sound plays in the background with the mouse and the rest running. (The CoCo 2
     cannot: its only fast interrupt, HSYNC at ~15.7 kHz, leaves under 60 cycles each.) The
     mouse's joystick read shares the DAC: done inside the FIRQ, just after a sample, the sample
     put back after, so the glitch is a few microseconds between samples. (The Orchestra-90 has
     no such clash: its sound is not the CoCo's DAC.)
   - Games Master Cartridge (SN76489): 3 voices + noise, written as notes like the cartridge's.
   Music's DeskMate songs (up to 3 voices) then play on any of these.
   **0.605: the manager done** (apps/soundlib.asm, include/soundlib.inc): SN_OPEN (voices,
   SNF_ bits), SN_NOTE (voice, piano key), SN_QUIET, SN_RUN (D 60ths: notes sounded that long,
   a key or click ends it), SN_SONG / SN_PLAY (DeskMate songs, the player in the manager),
   SN_SAY, SN_STAT, SN_REG (the cartridge's own). A driver is a table (voices, flags, find,
   open, close, note, quiet, run, say, stat, reg); DV_RUN calls the manager's sm_tick each 60th
   (counted by VSYNC, or by samples for a software driver), which reads the keyboard and the
   buttons straight from the PIA (interrupts may be off). The drivers live in the library for
   now (the first: the Speech/Sound Cartridge, apps/snd_ssc.asm).
   **0.606: the drivers done**: the CoCo's DAC and the Orchestra-90 in software (snd_soft.asm,
   101-cycle loops, interrupts off, the pause each tick made up in the phases, AddTicks after),
   the Games Master Cartridge (snd_gmc.asm, its Multi-Pak slot), a CoCo 3's own on the GIME
   timer FIRQ (snd_c3.asm, the mouse live), Settings > Sound (sndset.asm; sndCfg, Prefs 42-43).
   All checked in XRoar with the same song. Left: the drivers as loadable modules (when the
   library outgrows its block: 5K now); the cartridges' sound check on real hardware (the
   Orchestra-90's addresses are MAME's and XRoar's; the GIME timer's rate is the books' 3.58 MHz,
   as XRoar has it).
   **Tried (the user, 2026-11-14):** the user, in XRoar: the DeskMate songs on the three-voice
   software sound and on the Speech/Sound Cartridge, "sings good on both sides". A tester, on
   real hardware: "it worked" (which devices: to ask). Still unchecked on real hardware for
   certain: the Orchestra-90, the Games Master Cartridge, the CoCo 3's timer driver.
   **Tried (the user, 2026-11-15):** the three-voice software sound on a CoCo 3 "worked in
   real-time, no pauses" (which driver - the CoCo 3's timer one or the DAC loop - and real
   hardware or XRoar: to ask). The CoCo 3's timer driver (the music with the mouse live), with
   the pointer jittering at rest: fixed in 0.638 (the joystick's DAC read held from the FIRQ);
   to be tried again by the user.
   **The deskTop is 55 of its 55 pages (0.638):** the next deskTop change needs room made first.
   **The deskTop split: a shell and a File Manager (the user, 2026-11-15: "ok, split the desktop
   into chunks ... icons to be placed on the desktop ... multi-window support ... on KDE and
   windows their file managers are independent of their desktops"; and "can backgrounds be added
   now?"): IN HAND, before the sliding window.** The design and its six stages:
   docs/desktop-split.md (1 the module and its gate - the gate done in 0.640; file operations: move 0.650, delete 0.651, open 0.652, info next; a bare desk at start-up 0.652; 2 the listing and
   drawing; 3 the window's state in a record; 4 multi-window; 5 desk icons; 6 backgrounds).
   **0.607: the Productivity disk** (156K, drive B, not bootable): Calculator, Tora, Music,
   Say & Play, the Sound Library, Sprites, BACH.SNG; the 156K OS disk 16K free. A library is
   found on the caller's drive when the system drive has none. Left: the DriveWire and Becker
   156K disks still carry Calculator and Tora (the same split could follow).
   **0.609 (the user, 2026-11-12):** the Calculator back on the 156K OS disk; a Music and Sound
     disk for the user only (Music, Say & Play, the Sound Library, BACH.SNG and 12 more DeskMate
     songs from the user's DeskMate 2; built by a scratch script, the songs are not in git and
     the disk is not in the release set). Never the 9 copyrighted songs (Cinnamon Girl, Engine
     Engine Number Nine, Exodus, Falling in Love, Dream a Little Dream of Me, Proud Mary,
     Walking on Sunshine, Toulouse Street, Wipe Out).
   **Fixed in 0.606:** Settings' panels did not open since 0.600 (the deskTop let go for Settings
   and read again forgot the panel chosen; it now runs it when it starts).

## MIDI in the sound manager (the user, 2026-11-14)

"There are a lot of CoCos still being used for MIDI work." The Sound Library gains MIDI as a
kind of device beside the tone devices: calls to send a note on and off by channel, key and
velocity, a program change, a controller, and raw bytes; a song (SN_PLAY) can go out as MIDI
too, a voice a channel. First a **dummy driver**: it takes every MIDI call and sends nothing
(or keeps the last bytes for a test to read), so programs and the calls can be written and
tried with no interface. Then the real ones as drivers, chosen in Settings > Sound: the
CoCo MIDI Pak kind (a 6850 serial chip in the cartridge port) and the serial port's bit-banger
at 31,250 baud if it can be timed. MIDI in (a keyboard played into a program) after that.

## Speech for every sound device (the user, 2026-11-13: "ok go with formant synthesis")

**Done in 0.612** (changelog): the Speech Library (apps/speech.asm, 9.6K; tools/mkspeech.py its
tables and model, tools/test_speech.py the check), Say & Play's three-line text, Settings > Sound's
voice and speed. Measured: the model's words are recognised about half the time by an offline
recogniser (a PC speech program of the 1990s, espeak, about 0.7 on the same test); on the 6809 a
little lower (about 0.45), as the steps between samples cost time (some 25% of it). Left, if wanted:
the voice's quality (more rules, stress, the steps' cost cut further), the Speech Library loaded
earlier (the first SN_SAY waits for the disk), the CoCo 3 speaking in the background on its timer.
The plan, as written:
1. **Say & Play's text box made bigger:** wider, more than one line, a sentence or two.
2. **Software speech, by formant synthesis:** a Speech Library (as-needed, loaded only when
   something speaks, about 6-10K), so that SN_SAY speaks on every device: the CoCo's DAC, the
   Orchestra-90, the CoCo 3's timer (the Speech/Sound Cartridge keeps its own voice). Text to
   speech sounds by original spelling rules and a short list of irregular words; each sound a few
   bytes (three formant frequencies, loudness, length) made by a buzz at the voice's pitch (or
   hiss for s, f, sh) through three formants, from tables (lookups and adds, no multiplies a
   sample), the sounds gliding into each other. If the stops (t, k, p) are not clear, a few tiny
   recorded bursts (1-2K, our own). Nothing from the SP0256's ROM or from any commercial speech
   program. On a CoCo 2 the pointer rests while it speaks (interrupts off, as for the software
   music); programs unchanged.
   Rejected: copying the SP0256's 12-stage filter (4-5 times too slow on a CoCo 2, short on a
   CoCo 3, its ROM copyrighted); recorded phoneme samples (10-40K, choppy joins, a voice change
   needs a second set).
3. **Voice settings in Settings > Sound:** male or female (higher pitch, formants shifted up),
   and a speed; kept in TIGER Prefs with the other sound settings. The software voice only (the
   cartridge has one fixed voice; no pitch command known): the panel says so.

## The Sprites library made game-ready (the user, 2026-11-13)

The library has no sprite count: a sprite is a record the program owns (SP_SIZE, 489 bytes for
32 x 32: 9 of state, three 160-byte buffers), as many as there are records; the library is
under 1K, loaded only when used. Its limits are memory (8 sprites about 3.9K of a 64K CoCo 2's
14K), the 6809's time (no sprite hardware), and overlap (each sprite keeps only what was under
it). To add:
1. **A timing test:** 1, 4 and 8 sprites, 8 x 8 to 32 x 32, moved each 60th: how many fit in a
   frame on a CoCo 2 (and a CoCo 3 at double speed); the numbers written down here and in the
   programmer's notes.
2. **A call for a list of sprites:** all erased in the reverse of the order drawn, then all drawn
   again, so overlapping sprites never put back a stale piece of each other.
3. **Hit testing:** whether two sprites' boxes overlap, and whether a sprite's own pixels (its
   mask) touch another's (or a point, for the pointer).
4. **The sprites' buffers in extended RAM (the user, 2026-11-13):** on a MOOH or a CoCo 3, a
   sprite's three buffers live in extended memory blocks, mapped into the library window
   ($6000-$7FFF, as the fonts are) only during a call; the program keeps only the small state
   (about 16 bytes a sprite). An 8K block holds 17 full-size sprites' buffers, so a game can
   have dozens without touching its 14K. A call asks for room for N sprites (carry set if the
   memory is not there); in base memory as now when they fit. Not from the swap file: a sprite
   is redrawn many times a second, so it must be real RAM.
   **A game may require it** (the user: "the MOOH would be a hardware requirement going forward
   ie the game will not run without it or equivalent memory"): the program says how much it
   needs; without a MOOH, a CoCo 3 or equivalent RAM, TIGER says so in a box ("needs a MOOH or a
   CoCo 3") and the game does not start, rather than running badly.
5. **The frames from swap or disk, the buffers in RAM (the user, 2026-11-13):** a hard drive's
   swap is too slow for the buffers (each move moves about 1K: an IDE drive on a CoCo 2 roughly
   15-25 ms a sprite, a 60th is 16.7; DriveWire or FujiNet at 115,200 baud about 90 ms; a MOOH
   or CoCo 3 block one register write; estimates, to be measured with item 1). So: the buffers
   always in real RAM (base memory for a few sprites, MOOH or CoCo 3 blocks for many); the
   pictures (animation frames, 256 bytes for 32 x 32, changed a few times a second) and a level's
   graphics may come from the swap file or the disk as they are needed (as Tora's frames do),
   so a game can have more art than memory. A game with a few sprites then runs on a 64K CoCo 2
   with a hard drive; dozens of sprites need the MOOH or a CoCo 3.
Later: CoCo 3 colour and wider sprites (the record's format number leaves room).

## Item 1, memory: Tora done in 0.559

Tora reads its frames from its own file into two slots, and runs beside the deskTop on the 720K disk
and on the 360K disk with the MOOH (changelog 0.559). When a module finds no room, the UI Library goes
first, then the deskTop only while a desk accessory runs.

- **Next, the user's plan:** keep the frames in extended memory (MOOH, CoCo 3) or a swap file when
  present, so Tora does not read the disk as the cat turns. That means reading a 256-byte piece without
  mapping an 8K frame, a VM Manager addition: through `mooh_xfer` from the block, or `ReadLSN` from the
  swap slot. Use Tora's own file when neither is present. Tora's 32 frames are exactly one 8K page.
- Then Notepad, the Calculator and the deskTop the same way (coding rule 13).
- Learned: the earlier "disk hang" was a module load failing for lack of room and being retried at
  every step. With `-disk-fast`, a sector that is never found waits forever instead of failing
  (the five-index-pulse timeout cannot trip).

Tools that worked: `xrdev.py DISK SCRIPT -- -trap seconds=T -trap-ram F.ram` at several times, then
match each module's first bytes in the dump to see what is loaded where; `-debug-fdc 0x13 -v 2` for
the controller and drive-select log; `-backtrace -trap-backtrace`.

## VM/swap compliance (the user, 2026-11-10: every program, and TIGER itself)

Audit, 2026-11-10 (0.560): only VM Test uses the stream and window registers; Toolkit uses VMAlloc/VMMap
for its RAM-expansion emulation; System Info, Swap Files and Trash only call VMInfo.

- **Fine as they are** (no bulk data): Calculator, Clock, Clock Info, Settings and panels, Rename, Verify,
  File Info, File Selector, TIGER Info, Swap Files, Trash, drivers, libraries. Format's 7K track buffer is
  written by the controller and stays in base memory (base memory first).
- **To do, in this order (proposed, waiting for the user's OK):**
  1. Done in 0.561: the stream registers work with no frame free, a 256-byte piece at a time (MOOH or
     swap file). The window registers (`VMSync`) still need a frame.
  2. Done in 0.562: Fonts lets the UI Library go when the pool is short (fixes Fonts with the MOOH).
  3. Done in 0.563: Notepad's pages from its file, up to 64. (A VM cache of them beside the deskTop
     does not fit: the VM Manager is 12 pages. It comes with the big Notepad window, step 5.)
  4. Done in 0.567: Disk Copy and File Copy, base memory taken at run time, then VM (MOOH, swap files
     not on a drive being copied); File Copy's hard-drive fix in 0.564.
  5. deskTop: done. The big-window rule in 0.568; the file list in 0.572, without VM: 16 files
     kept, read as their rows are shown (see C above).
  6. Tora's frames in VM; System Info through `VMInfo` instead of the MMU registers.
  7. TigerWRITE on VM from the start.

## The paging window (the user, 2026-11-21; stage 1 done in 0.680)

"Give an 8k window dedicated for paging" / "start with the 8k page memory and a 8k buffer before
everything" / "can in-memory VLIR work?". On a MOOH or CoCo 3, $2000-$3FFF is the paging window
(hw.inc WIN_), never the pool's; a stock CoCo 2 is unchanged. **Stage 1 (0.680): done** - the
window moved there, the pool from $4000 (61 pages, one run), the save-under area 1K + the
snapshot block, the disk cache beside the drivers. Next, in order:
1. (0.682: DONE) **Several back-copies, any size:** 4 snapshot blocks (16+ free), each the
   whole screen; db_fits allows any size while one is free. Left: svcheck (the build's 3K check
   on the programs' windows) still applies to every program; a program for MOOH/CoCo 3 only
   could be let past it by a flag in its header.
2. (0.683: DONE) **The disk cache module and the system font out of the pool**: the cache's
   code in DC_DATA, the font in the fonts' block 0; the pool $4000-$7FFF (61 pages for a
   program with the IDE driver). Left: the boot drive's driver (3 pages at the pool's top).
3. (0.684: DONE: VMLoadVLIR, VMBlock, direct far calls; TigerWRITE's overlays are the
   Applications chat's to move onto it) **In-memory VLIR (worked out 2026-11-21):** the far calls (modstub.asm fc_swi3)
   and the VM Manager exist, but on a MOOH a page is copied into an 8K RAM frame in the pool
   (VMMap), which a big program has no room for. So: (a) **direct mapping**: a page that lives
   in a MOOH/CoCo 3 block (its "slot") mapped straight into the paging window ($2000, as win3:
   wl_go, the fonts, the save-under and mooh_xfer all put win3 back, so code there may call
   the window libraries), the far calls using it (fc_swi3, fc_ret, fc_back) when it is
   there, the frame path otherwise (swap on a stock 64K); (b) **VMLoadVLIR** (a new VM
   Manager call, a Kernal stub after k_VMPage and a jump-table entry at the end: r0 = a VLIR
   file, r1 = a table for the records' lengths -> X = a handle, page i = record i, each read
   once with ReadRecord straight into its block through the window); code records then run by
   `swi3 / fcb record / fdb offset` with vmCode = the handle, data records through the window
   or stream registers. First user: TigerWRITE's overlays (the Applications chat's: its note
   claude/NOTE-for-phase2-tigerwrite.md asks for these calls).
   Old text: **In-memory VLIR:** a VLIR file's records loaded once into blocks (a record table in base
   memory); code records (overlays, up to 8K, assembled for $2000) mapped into the window and
   called (the Kernal's far call, vmCode/fc_cur); data records copied from the blocks;
   on a stock 64K the same calls read the disk. First user: TigerWRITE's overlays.
4. (0.684: CLOSED, folded into File Tools) **Kernal extensions as records**: File Tools already
   holds the Kernal's moved calls (RenameFile, MakeDir, the record calls, the path builder) and
   since 0.680 is a window library with a whole 8K block (no pool cost on a MOOH/CoCo 3, read
   when first called on a stock CoCo 2): it is the Kernal's extension. More calls move there
   when the Kernal needs the room (0.684: 446 bytes free low, 127 after the floppy driver).
   Was: **Kernal extensions as records** ("Kernal Ext" in System): loaded into blocks at start-up on
   a MOOH/CoCo 3, read on demand on a stock CoCo 2: the Kernal's room.
5. A note to the Applications chat (done for stage 1: claude/NOTE-for-apps-paging-window.md):
   TigerBASIC (66 pages) and Zork (85) as a resident part plus records.

## Programs that need less memory (the user, 2026-11-22: "we really need to get that
"Sliding" memory windows taken care of so that programs dont need so much ram")

1. (0.688: DONE) the VM Manager always present on a MOOH/CoCo 3 (its own block C), far calls
   answered by the Kernal: records and far calls work beside any program.
2. **(0.689: DONE, the sliding text: SWOpen, SWRead, SWInsert, SWDelete; 0.697: SWPack,
   SWLoad and WriteRecord from a sliding text (r7 = $FFFF); changelog 0.697.)** A sliding-window service in the VM Manager, for every program. A program
   gives a small buffer of its own (1-2K) and a VM handle holding its data (a document, a BASIC
   program's text, a story file); the service keeps the buffer showing the part around a
   position: written back and slid on when the position nears an edge; bytes inserted and
   deleted, only the 8K block they are in shifted, a full block split (the block order table,
   2 bytes a block), neighbours merged when they fit. The data in MOOH/CoCo 3 blocks, or swap on a
   stock 64K. TigerWRITE (its sliding window), TigerBASIC (the program text) and Zork (the story
   file) on it, rather than each their own. Then the Applications chat's notes.
3. Programs as a core plus segments (the user, 2026-11-22: "shouldn't basic or zork work by
   segmentation"): TigerBASIC and Zork split into a resident core and VLIR records (far calls):
   the Applications chat's, on 1 and 2.
4. Later, a safety net: a "big program" mode (the paging window closed, the pool from $2800, 85
   pages on a MOOH as on a stock 64K) for a program nobody splits. **DROPPED (the user, 2026-11-28):
   separate address spaces (item 5) are the answer, and TigerBASIC/Zork split (a core plus
   records, the sliding text, VM for data: claude/NOTE-for-apps-tigerbasic-memory.md, after how
   geoBASIC fitted the C64). As looked at:** every user of the $2000 window must stand aside while such a
   program runs, since its pages would be under the window: the window libraries (A-D: File
   Tools, I/O, Font, UI, File Manager, VM Manager, Sound) to the pool, the fonts and the system
   font out of block 0 (the system font back into RAM), the far calls through frames, the VM's
   block copies (mooh_xfer) through another segment. In effect the MOOH run as a stock 64K with
   fast swap; 2-3 sessions. The likely form: a start-up choice on the Memory page ("all 85 pages
   for programs, no library window"), not per program.
5. **(0.704: stage 1 DONE, the upper area: UpperMap and the gate, apps/vmupper.asm; changelog
   0.704.) Next: the Applications chat's TigerBASIC/Zork on it; CoCo 3 timer sound (TINS
   shadow); LdApplic of another program with the gate in; the random seed ($D800) fix.**
   **Both A and B (the user, 2026-11-28: "option A and B should be used ... memory management
   is very important"; accessories "no different to programs" but shown "akin to Widgets from
   KDE and Windows 7 era"):** A programs with a map of their own (~56K), B kept for every
   GEOS-style program; accessories as programs in their own maps, shown as movable widgets.
   The plan and order: docs/separate-maps.md section 9.
   TIGER/3: separate address spaces, as OS-9 Level II (the user asked how OS-9 and NitrOS-9 did
   it, 2026-11-22): the Kernal in its own map (a system task), a program in a nearly empty 64K
   (about 56K), switched on each call; memory in 8K blocks as now.

## (0.685: DONE, first part) The Programs launcher: the start menu (the user, 2026-11-21: "DT_APPL_MAX = 8 is limiting
the amount of programs ... replaced with a more robust system like how windows's start menu or
KDE does it ... so it can handle as many as the system allows"; "this needs to be done anyways
as the apps menu was a precursor to the start menu"). Next after in-memory VLIR.

- (0.685) apps > All programs... opens Programs (apps/programs.asm). Left: the apps menu's 7
  as the recently used ones (kept in TIGER Prefs) rather than the first 7 found; the geos menu
  the same; typing to jump in the list; the fixed name tables freed (the deskTop is 53 of 53
  pages: room first).
- The apps menu: up to 8 recent programs (kept in TIGER Prefs), then "All programs...".
- "All programs..." opens the Programs window (a new system module, beside File Tools; on a
  MOOH/CoCo 3 a window library in a block): a scrolling UI Library list read from the folders
  when it opens - Applications and its subfolders (each subfolder a category heading, as KDE's
  menu: Applications/Games, Applications/Tools), System's accessories, USER's - sorted, as
  many as the folders hold (255 a folder); typing a name's first letters jumps to it.
- The geos menu the same for desk accessories: the most used, then "All accessories...".
- The fixed name tables DT_APNM/DT_DANM ($8B00-$8BFE, 9 + 6 names) and DT_APPL_MAX go; their
  255 bytes are free for other use. The Applications chat's programs need no change.

## Known issues to fix along the way

- (0.676: FIXED) WriteLSN errors were lost (xc_rwl's `clr xc_wl` cleared the carry).
- **The lighter Kernal, continued (the user, 2026-11-21: "go ahead with that plan"; the Kernal
  "should be able to pull from the system folder and its subfolders ... like any modern
  system").** Done: 0.675, start-up's second half as the Start-up module (System/Drivers).
  Left, with what stopped them in 0.676:
  - (0.678: DONE the user's way) RS-DOS reading out of the Kernal altogether: the Kernal opens
    TIGER disks only, as OS-9; RS-DOS Disk (a Disk Utilities tool) reads RS-DOS disks.
    Next for it: copy a file from the RS-DOS disk onto a TIGER disk (its type kept, the RS-DOS
    icons); later writing RS-DOS disks, in the accessory, not the Kernal.
  - **MS-DOS FAT disks in Disk Utilities (the user, 2026-11-21: "once things settle down, you
    dont have to do it now"):** another reader beside RS-DOS Disk: FAT12 360K/720K floppies
    (and FAT16 on an SD card later), list and copy onto a TIGER disk; nothing in the Kernal.
  - **From the apps chat's note (2026-11-21):** (0.681: MERGED) LdApplic letting the UI Library
    go before failing; (0.680: the paging window: 55-61 pages) a program on a MOOH got 53 pages
    at most; still open: the apps and geos menus stop at 8 entries.
  - **The sound (the user, 2026-11-21).** **0.679: DONE, the synth as the default** (the user:
    "3 voice sound and 1 noise where the coco has more granular control of each voice such as
    sawtooth, triangle, rectangle pulse width modulation, (white) noise" instead of DAF's
    wavetable, heard in a mock-up: "that sounds great!", and "can it replace the original 3
    voice sound as the default?"). In the Sound Library's own DAC and Orchestra-90 drivers
    (apps/snd_soft.asm), SN_VOICE ($E1, include/soundlib.inc): each of 3 voices a pulse (width,
    sweep), a sawtooth or a triangle; voice 3 a pitched noise; a volume and an ADSR envelope
    each; 187 cycles a sample on the DAC (4785 Hz), 196 on the Orchestra-90. A program that
    never calls SN_VOICE keeps the old 101-cycle square loop (8860 Hz). tools/test_synth.py
    runs it in sim6809. DAF's wavetable player is not used (its idea of envelopes and the noise
    kept). **Next:**
    - The apps chat to use SN_VOICE (Music's instruments, Say & Play's tune): a note for it in
      the project (claude/NOTE-for-apps-synth.md).
    - The CoCo 3: the synth on the GIME timer's FIRQ in the background (snd_c3.asm is still the
      square voices); the envelopes and sweeps are already per 60th, so a sample is the loop's
      ~150 cycles: about 8 kHz takes ~70% of a CoCo 3 at double speed - perhaps 4.8 kHz there too.
    - Vibrato and pitch slides per voice (per 60th: cheap); ring modulation and hard sync later.
    - Songs with instruments: DeskMate's .SNG has none; a TIGER song format (or settings in a
      song's header) for the voices' waves and envelopes.
    - Sound cartridges and the LAST PAK as before: songs mapped onto the Speech/Sound Pak's and
      the Games Master Cartridge's chips for background play on a CoCo 2; a timer driver for
      the LAST PAK, which will have a FIRQ (the user: "it don't exist yet"). A stock CoCo 2 has
      no usable timer (HSYNC can't be divided), the MOOH none either (XRoar's MOOH: MMU, ROM
      bank, 65SPI/B, Becker). Keep the timer hook separate so the LAST PAK slots in.
    **Three kinds of sound (the user, 2026-11-21: "yes"; from how Dungeons of Daggorath does
    it, its disassembly at computerarcheology.com: its 60 Hz IRQ toggles the heartbeat's "pop"
    on the single-bit sound at $FF22 and the wizard's square wave on the DAC; its effects are
    short busy loops with the IRQ left on, so timers and keys go on):** (a) **songs**: the synth
    above, foreground on a stock CoCo 2; (b) **effects**: short bursts played with interrupts ON
    (the pointer and clock keep going; the song loops turn them off), queued by programs; (c)
    **ambient**: heartbeats, ticks, drones changed once a frame in TIGER's own 60 Hz IRQ, on the
    single-bit output ($FF22 bit 1) so the joystick's DAC reads do not clash: under everything,
    on every machine. (c) next: am_tick in k_irq after sl_tick, a pattern of frame counts (up
    to 8, 0 at the end) toggling $FF22 bit 1, set by a Sound Library call, stopped at
    EnterDeskTop. **(0.701: DONE, SN_AMBIENT.)** Then (b).
  - The MOOH/CoCo 3 font and library-window code (fontx.asm, ~700 bytes): fx_init could go to
    Start-up only if Drivers' SwapScan does not count moohN first (it does); the rest is used
    on every character drawn: a hook costs time. Leave unless room is needed.
  - Next candidates: SwapScan/VMInfo to the VM Manager (the memory manager's only room), the
    folder calls (RenameFile, MakeDir: ~400 bytes) to File Tools, WriteTrack/VerWriteBlock to
    Format.
- **The Gemini programs (brought in 2026-11-21 by the apps chat; its changelog entry "Applications: the Gemini programs").** Left, for the user to
  place: (1) on a MOOH a program gets 61 pages since 0.680 (58 with the disk cache): TigerBASIC
  (66) and Zork (85) still do not start there (the in-memory VLIR records are the way); the
  LdApplic fix (the UI Library let go before failing) is the system chat's to merge; (2) the apps and geos menus stop at 8 entries (DT_APNM, 9 x 17 bytes); (3) TigerPAINT:
  saves the whole screen with its palette and menu bar, "Save Wallpaper" writes no 64 x 48
  sample (art/wallpapers.py thumb()), its pictures not yet the agreed image standard; Display to
  list wallpaper files by name first; (4) DAF Player is a test bed only, not for the disks (the user,
  2026-11-21: "to see if the engine can be used in place of the sound driver on TIGER"): its
  engine (3 wavetable voices + noise, ADSR, 179 cycles, about 5 kHz) weighed as a Sound Library
  driver beside snd_soft's square waves (101 cycles, 8.9 kHz);
  (5) Commander and Zork's saves onto the I/O Library's map calls; (6) Solitaire: the bouncing
  cards on a win (agreed 2026-11-18), tested on real input; (7) TigerBASIC: the new core under way (the
  user, 2026-11-21: option 2; docs/tigerbasic-design.md and its stages; stage 1, the numbers,
  done); the Gemini interpreter's editor and TIGER commands carry over; the geoBASIC manual
  asked of the user for each command's exact syntax; sound after the Phase 2 work; (8) where each ships: TigerBASIC on the development disks,
  the games with the Productivity set, each Zork on its own disk (the user, 2026-11-21: Zork is
  open source, released by Microsoft, its owner).

- **(0.698: FIXED, the working space in a VM block while it speaks; pool pages per call on 64K)
  (0.646) A MOOH: the software voice does not load beside a desk accessory (since 0.645).** With
  the window reserved for libraries the pool is 56 pages ($2800-$5FFF): the disk cache (3), Say &
  Play (5) and the Speech Library (52 in one run) cannot fit. Fix: on a MOOH or CoCo 3 the voice's
  working space (14 pages: its tables, ring, phonemes) in an 8K block of its own, mapped while it
  speaks (interrupts off, no library called meanwhile), the module alone in the pool (38 pages);
  or the voice made smaller. NEXT after the order the user set (wallpapers, then 4,1,2,3,5) - or
  first if the user says.
- (0.687: FIXED) Display's wallpaper samples are not shifted: with the colour question answered Red their
  colours are swapped (the desk's wallpaper is right since 0.658): shift them too.
- (0.657: FIXED, the painter hides the pointer) the square of tile pattern by the pointer.
- (0.687: DONE, Start-up kc_paper) The wallpaper before the clock at start-up (the user, 2026-11-17): the Kernal shows the clock
  before the deskTop loads; it would load the File Manager's painter itself (about 20 bytes).
- (0.687: FIXED, < > pass them) A wallpaper the disk does not carry (the 360K disk has 2, the 156K none) still shows in the
  picture setting: an empty frame, and the desk stays as tiles. To show only those on the disk.
- (0.700: found fixed) On 64K (no UI Library) the deskTop's own footer in the Trash reads "1 files5K in Trash" (the
  MOOH: "1 file 5K in Trash"); seen 0.650, older. To be fixed with the listing (split step 2).
- (0.649: FIXED, the keys in the icon cache) On a MOOH the view's sort finds no pool page for its keys (the pool full beside the
  deskTop): the folder's order. To use spare room in the File Manager's window block, or the
  deskTop's DT_XDATA.
- **The Kernal's high part is full (0.644): the floppy driver has 1 byte left after it.** Before
  the next Kernal change, room to make: something of the high part into a module (the dialog
  boxes' less used commands, the file selector's stub, ...).
- (Confirmed by the user on 0.644, 2026-11-15: "speech/sound works".)
- (0.644: the silent voice FIXED without it: LdDeskAcc lets File Tools and the UI Library go first.
  The split stays an idea for more room.) **The Speech Library split in two (the user, 2026-11-15: "there has to be a better way to do
  software synth, even if it's robotic sounding as long as its clear"; the formant voice is clear,
  only its size failed it):** Of its 38 module pages the English rules are about 5.5K
  (speech_tab.inc rg_*), the synthesis 2.7K of code and 520 bytes of sine; 14 pages of working
  space. Two modules: "Speech Rules" (text to phonemes, all of the text first, then let go) and
  "Speech" (the voice: the phonemes spoken, with its working space): the largest one run about
  26 pages, not 52 (fits the 49 the user's switching left). Both kept when there is room (a MOOH,
  a CoCo 3). Then perhaps the rules packed and the 8 volume tables 4. Tested against the user's
  sequence (tools/xrdev.py poke).
- (Set aside, the user, 2026-11-15: "we just have to forget about male/female voices for now")
- **A recorded allophone voice, Mozer-style (the user, 2026-11-15: "what about implementing a
  similar technology that ESS used?" ... "no canned phrases, using phonetics much like the
  speech/sound pak"):** in place of the formant synthesizer: TIGER's text-to-phoneme rules as now,
  then a set of recorded allophones (as the cartridge's SP0256 has, about 60) joined and played on
  the DAC; each allophone stored with Mozer's compression (clean-room from the expired patent and
  public descriptions: one pitch period repeated, phase made zero so half a period mirrors the
  other, the quiet part of each period dropped, a few bits a sample by delta coding: 90-625 bytes a
  second of speech, as ESS's). A PC-side encoder (Python) from WAV; a small 6809 player. Its
  memory: the player and the set, a few K, against today's 52 pages. The voices (the user, 2026-11-15: "use a
  openly available narrator voice one male and one female"): CMU ARCTIC, bdl (US male) and slt
  (US female), Carnegie Mellon University 2003, "free for use for any purpose (commercial or
  otherwise)": keep CMU's notice, mark the changes, keep the authors' names (a VOICES notice on
  the disks and in the source). Downloaded from festvox.org (the 0.95 releases with their Sphinx
  phone labels: lab/*.lab) to /home/claude/arctic (NOT in git: 170 MB). Steps: (1) tools: cut
  each allophone's best example from the labelled sentences (ARCTIC's phone set mapped to TIGER's
  phonemes); (2) the Mozer-style encoder, with WAV previews for the user to judge; (3) the 6809
  player in the Speech Library in place of the formant synthesis; (4) the male/female choice as
  today's voice setting (Settings > Sound). Would answer the speech-memory item as well.
- **The software voice silent after switching sound devices (the user, 2026-11-15, recorded: booted
  with the CoCo's own sound, Say spoke; Settings to the cartridge, Say on it; back to the CoCo's
  own, Say: silence, the Speech Library never ran). Reproduced (tools/xrdev.py "poke" for the
  setting): the pool fragmented: at the third Say 56 pages free, the largest run 49, the Speech
  Library needs 52 in one (38 module + 14 working: 8 sine tables 2K, ring 512, phonemes 512, DP,
  a page of slack). The UI Library loads above the deskTop, Say & Play above it; the deskTop and
  UI let go leave 49 below it. Freeing the Sound Library at an accessory's end did not help.
  Fix (the "speech memory" item): the voice to 48 pages or less (the slack page exact, the ring
  and phoneme buffers sized to use, the tables perhaps 4 levels), or accessories allocated from
  the pool's top (no room today in the memory manager, 9 bytes, nor the Kernal).**
- (0.642: fixed) The Speech/Sound Cartridge's 60 Hz buzz; the user's "no speech" was the cartridge's
  speech under it (the cartridge chosen by "found by TIGER"), not the software voice.

- **The tabs, after OS/2 Warp's notebook (the user's screenshot, 2026-11-14):** slanted,
  overlapping tabs and the arrows done in 0.628. Still to do: inside a tab, more pages than one
  shown as "Page 1 of 2" with a turned-down page corner (a dog-ear) to page through; on the
  CoCo 3, each tab its own colour. (Ideas only, as ever: TIGER's drawing.)
- **The UI Library has no room to grow (found 0.625):** with the tabs in it (4,241 bytes, 17
  pages; 0.624 padded to 4,139 likewise) the 360K and 720K disks with a MOOH draw no window
  frames: the window libraries' pages under $6000 were not free (wl_res 0), so the UI Library
  went to the pool, which has no 17 pages beside the deskTop. As noted before ("keep the UI
  Library no bigger"). So the tabs stay in the Panels module (p_tabs) for now; for the UI API
  (the user: "part of the UI api") either room is made (the deskTop slimmed, item B) or the
  tabs become a small library of their own. (0.626: System Info on the same code, uitabs.inc.)
- **Done in 0.630: the dialog-box bug from a panel, and the port note as a Yes/No box.** The
  cause: DBTXTSTR pointers are offsets from the running program's base (`t_rel`); a library
  (the Panels module) that builds a box at run time passes its text through registers
  (DBVARSTR) instead. Worth a line in the programmer's guide.
- **Done in 0.624: no scroll bar when all shows.** Next, the tabs (the user, 2026-11-14:
  "static pages (like the original pages from GEOS) can be converted to tab pages instead and
  part of the UI api. this don't affect importing geos code since something like geos pages will
  fit inside the tabs"; "the system info and the settings panel can both use tabs"): a UI
  Library call that draws a row of tabs under a window's title bar (count, names, the one in
  front) and one that says which was clicked; the Panels module and System Info on it (their
  page scroll bars go); a program's own GEOS-style pages drawn inside a tab as before.
- **Scroll bars only when needed; pages as tabs (the user, 2026-11-14):** a box whose contents
  fit has no scroll bar (not even an empty one); where a panel's pages stand in for scrolling
  (Settings, System Info), tabs across the top as OS/2's notebooks, the user paging through
  them; scroll bars stay for the windows whose contents are long (the deskTop's, the File
  Selector's, TigerWRITE's). In the UI Library and the Panels module (and with the new look).

- Done in 0.620: the deskTop's file list read a folder's first segment only, and scrolling
  back up started the walk over (now only past the Kernal's 64-entry table).

- Tests: XRoar's input script (clicks, keys) drifts against its traps (pointer, shots) on long runs
  and with the MOOH; click several times over the window where a dialog is expected. A menu click
  about 220 s in works; later ones are often lost, and on a slower disk (the 360K, a full one) the
  menu's item must be clicked some 15 s after the menu. This is what "a program does not start
  when the system disk has 3K or less free" was (looked at 2026-11-11: Disk Copy starts with 6K,
  3K, 2K and 1K free; closed).

- Kernal space (0.568): low part 12 bytes free; high part 1568, the 720K floppy driver 613 (the
  system font moved out to $7D00, the pool's top: 85 pages, in 0.565).
  0.604 (for the sound manager, the user, 2026-11-12: "free Kernal space" first): only sprite 1
  is drawn, so only its picture is kept (the other 7 sprites' 448 bytes were stored and never
  used): the low part has 454 bytes free; the high part is full (3 bytes after the floppy driver).
- (0.687: FIXED, the whole tree, 8 levels) Copying a folder copies one level; folders inside it are skipped.
- **Selection by check boxes (the user, 2026-11-14: "on KDE the icons have a checkbox next to
  them so you can click"):** part of the GUI API (the UI Library's icon lists: the deskTop,
  the File Selector, Disk Utilities, any program's), not the deskTop's alone (the user: "the
  checkbox will have to be part of the GUI api"). As KDE does it, no boxes show until the first
  icon is selected (an ordinary click, as now); then every icon shows a small box at its corner,
  and a click on a box adds or takes away that file or folder without opening it, so several
  are chosen with a one-button mouse or a joystick, no shift key needed; none selected: the
  boxes go. A call to ask which are checked.
  Copy, move, delete and the Trash then act on all checked; a checked folder is copied whole,
  its folders inside it too (the one-level copy below fixed first, as its base).
- **Copying several files at once (the user, 2026-11-13: "the filesystem should allow for multi
  copy when things stabilize"):** select several icons (a drag box or shift-click), then one copy,
  move or delete for them all; with the deskTop and File Copy, when the system is settled.
- (0.700: FIXED, unalloc) File Copy: if a copy stops part way, map sectors already written back keep the sectors taken
  (no file owns them). Rare; Verify Disk would find them.
- Disk Copy with one drive (disk swaps) is untested in XRoar (the script cannot swap disks); two
  drives are tested. A floppy reads about 1.3 sectors a second in XRoar: worth timing on a real CoCo.
- USER/.profile is built but untested.
- Done in 0.615: running from a hard drive, Settings (its panels and Drives) saved TIGER Prefs on
  the hard drive only, but start-up reads the launch disk's: they are now saved on both (the
  launch disk's quietly skipped if it is not in the drive). The registry (item 10) replaces this.
- The FujiNet hard drive (0.560) is tested over the Becker port only: needs a real FujiNet.
- (0.700: found fixed) VM Test on the 720K disk (no swap file) returns to the deskTop without its message (0.560 too).
- VM Test's result box draws "calls" over its second line (0.559): VM Test's own title is too long
  for the box and wraps; not the UI Library.
- **`make tests` all pass again (0.613).** test_disk found a real fault: a read whose sector
  is never found froze the machine on the first try (the floppy driver armed HALT after the
  status read had cleared INTRQ); fixed in the driver. The others were the tests behind the
  system: the Kernal's file is .KERNAL; the calls in File Tools need it on the test disk and
  placed again before each call (the Kernal lets it go after the search path, 0.564); the
  system font is a file read at start-up (0.565); the save-under stack must start empty; the
  pool starts at $2800; GeoWrite and Hello are not on the 156K disk (a loader disk of the
  test's own). test_fdc.bin is made by `make tests`; test_speech added.

## On hold / later

- The Kernal stays one build, its save-under area as it is (3K; a MOOH's one snapshot) (the user,
  2026-11-11). Looked at and left: a small 3K-only Kernal by a build switch (about 300 bytes back
  in the low part; it is also the runtime Kernal of boot-and-drivers.md section 15), several
  full-screen back pages in MOOH blocks (small to medium), in a hard drive's swap (medium to
  hard: the VM Manager called from menu and dialog code). A 6K area in base memory would take 3K
  of the 14K program area.
- Ideas kept (2026-11-11, before TigerWRITE): TigerWRITE in pieces under the two-block budget; an
  edit library shared with Notepad; a light deskTop for 156K disks (a plain list, about 5-6K); a
  build target for a runtime disk (Autostart, no deskTop: in the Kernal since 0.523).

- NX32 (kept for the Dragon build).
- (Taken off hold 2026-11-18: see "The direction" at the top.) Lighter Kernal, OS-9 style (talked over 2026-11-10): a Boot module
  for the run-once start-up code (start.asm, autostart.asm, init parts: ~1.2K), RS-DOS support loaded
  when an RS-DOS disk is used, the rarer files.asm calls into File Tools. On a MOOH or CoCo 3 the disk
  cache brings such modules back from RAM; full mapping of modules comes with TIGER/3.
- References the user gave (2026-11-11; behaviour and formats only, clean-room as ever): the GEOS
  Programmer's Reference Guide and the GEOS 64 v2.0 manual; geoBasic's manual and disk (for
  TIGER's BASIC: read first whether geoBasic had its own editor); geoProgrammer 2.1 (the
  assembler); geoCalc, geoFile, geoPublish manuals; GEOS 128 and its manuals (the 80-column ways,
  for the CoCo 3); the GEOS 2.0, geoWrite and font disks (real documents and fonts to test
  TigerWRITE against, and the font IDs to check).
- Done in 0.622: the printer and the waste basket on one line. (The note: the user, 2026-11-11, with a
  picture of GEOS 64 2.0's deskTop): on GEOS they sit on one line along the bottom of the desk,
  the printer at the left, the basket at the right, each the same distance up from the bottom
  edge. TIGER has them in those corners but the basket a little lower than the printer: to bring
  onto one line when the deskTop is next worked on.
- A null printer (the user, 2026-11-11: "for later"): a printer driver that takes a print job and
  prints nothing (or writes the pages to a file on the disk, to look at): printing can then be
  written and tried without a printer. With file > print (item 12).
- More from the user (2026-11-11): working copies of geoWrite, geoWrite 128, geoPaint and
  geoPaint 128 (zips in the chat's uploads), to run beside TIGER's.
- The user's second geoWrite disk (21f894f6-GEOWrite.d64, 2026-11-11: "some extra programs that
  may be of use"): geoWrite 2.1; Text Grabber 2.3 and its forms (EasyScript, PaperClip,
  SpeedScript, WordWriter, Generic I-III): for TIGER's importer of other word processors' files;
  Text Manager; Change Printer; FontSwap; Combiner; Wrong is Write (a converter); more fonts.
  To run and look at when each of TIGER's own comes up.
- **GEOS runs in the workspace (2026-11-11):** the user sent the disks and VICE's ROMs; VICE is
  installed (`x64sc`, `c1541` for the disk images; the ROMs copied into /usr/share/vice; a new
  workspace needs `apt-get install vice unrar` and the ROM archive unpacked again). GEOS 64 2.0
  boots to its deskTop: `xvfb-run -a x64sc -default -warp -sounddev dummy -autostart GEOS64.D64
  -limitcycles N -exitscreenshot OUT.png`. For looking at the real interface and how geoWrite
  behaves, beside TIGER's. Still to work out: moving its pointer and clicking from a script.
  The geoWrite source the user pointed to (github.com/mist64/geowrite) is not read while
  TigerWRITE is written: Steil's articles and the running program first (clean-room).
- **Two BASICs (the user, 2026-11-14):**
  - **TigerBASIC** (geoBASIC's place): built for TIGER programs and for speed. It takes
    geoBASIC's syntax as its base (from the geoBASIC manual: syntax and behaviour only,
    clean-room as ever) and builds on it "to make it our own", as TIGER does on GEOS: sound,
    speech, sprites, virtual memory, the CoCo 3's colour. No tie to geoBASIC's file format
    (TIGER is not going back into the GEOS ecosystem). All in one, with its own editor: no word
    processor needed. Open to us: named procedures, a compact compiled form run instead of the
    text (the speed).
  - **The compatible interpreter** (a name still to choose): Disk Extended Color BASIC written
    again from the ground up, from Tandy's BASIC manuals only (never the ROM or its published
    disassemblies), relocatable, one program for the stock 64K CoCo 2, the Dragon and the
    CoCo 3. "We're not looking for pure speed": familiarity, and existing listings. Loads .BAS
    files (tokenized and plain text; listings that do not lean on POKE or machine language).
    Stripped: the cassette commands (CLOAD, CSAVE, MOTOR, AUDIO), EXEC, USR, DSKI$/DSKO$, DOS;
    POKE and PEEK gone or kept to a safe scratch area. Underneath: PRINT and INPUT to a window;
    PSET, LINE, CIRCLE, PAINT through the Kernal into a window; PLAY and SOUND through the
    Sound Library (any device); LOAD, SAVE and files on TIGER and RS-DOS disks, hard drives
    too. Added: TIGER's calls as BASIC commands (windows, menus, dialog boxes, buttons; events
    as ON MENU GOSUB, ON CLICK GOSUB; FONT, SAY, sprites, the file selector).
    **The user's program in virtual memory** ("the user code can sit in swap to save even more
    ram"): the text read through a window onto the current piece, a small line index in base
    memory for GOTO and GOSUB, arrays and long strings in VM, plain variables in base memory;
    the program's size then limited by extended memory or swap, not the 14K program area
    (rule 13: small programs stay in base memory on a floppy's swap). In loadable pieces (the
    core, the maths, the editor): a guess of 10-14K, 10-15 sessions, the floating point the
    slow part. After the new look.
  - The two share the editor, the maths and the TIGER commands (one edit library, below).
  - **Plain BASIC runs on TigerBASIC too (the user, 2026-11-14: "basic BASIC"):** the common
    core (line numbers, PRINT, INPUT, LET, IF/THEN, FOR/NEXT, GOTO, GOSUB, DIM, DATA/READ, the
    usual string and number functions) is accepted as it stands, so a simple listing written
    for the interpreter also runs, compiled, on TigerBASIC; the two keep one meaning for that
    core (the shared maths and commands see to it).
  - **Optional: a BASIC09 source importer for TigerBASIC (the user, 2026-11-14):** reads a
    BASIC09 program's source text (not its packed I-code) from an OS-9 disk and turns it into
    TigerBASIC: procedures and parameters, typed variables and records, the structured loops
    (WHILE, REPEAT, LOOP/EXITIF, FOR). What has no place on TIGER (SHELL, SYSCALL, OS-9 paths
    and devices) is left in as marked comments for the programmer. From the BASIC09 manual
    only. A reason to give TigerBASIC named procedures and typed variables from the start.
  - **Where each ships (the user, 2026-11-14):** the compatible interpreter is part of the
    distribution (the release disks, as room allows); TigerBASIC is part of the development
    set (the dev disks, with the assembler and the C kit).
  - **Kept as an option, not planned: the ROM's own BASIC in a window.** The ROM is in the
    machine, so nothing copyrighted ships; BASIC's RAM hooks ($015E on) take console output and
    key input; it is not relocatable, so it gets a memory map of its own (a CoCo 3's MMU or a
    MOOH: one design), its 32 x 16 text screen at $0400 mirrored into a window; PMODE graphics
    full screen; no protection from POKE or EXEC; the Dragon's ROM needs its own table. A stock
    64K CoCo 2 has no mapper: full screen only there. The compatible interpreter makes it
    optional.
- TIGER's assembler (the user, 2026-11-11; geoAssembler's place): the same, its own editor, no
  word processor needed; clean-room. The BASIC's, the assembler's, TigerWRITE's and Notepad's
  editing: one edit library.
- A PC kit for writing TIGER programs (the user, 2026-11-11: KDevelop as the IDE, for C, and for
  the assembler and TIGER's BASIC later): any IDE that runs a Makefile will do; the kit is the
  compiler set-up below, lwasm for assembly, a project template (build, make a disk, run it in
  XRoar), and syntax-colouring files for 6809 assembly and TIGER's BASIC (Kate's and KDevelop's
  share one format).
- C for TIGER (the user asked, 2026-11-11; GEOS never had one). First and cheap: a kit for CMOC,
  the 6809 C cross-compiler, on a PC (headers for TIGER's calls, the start-up code, the module
  wrapper): TIGER programs written in C today. Later, on the machine itself: a small C in
  passes (as Microware's on OS-9), giving out assembly for TIGER's assembler, in the same editor.
- **A Sierra AGI interpreter (the user, 2026-11-14), after the CoCo 3 base runs:** a
  full-screen TIGER program for the CoCo 3 that plays AGI adventure games. Written from the
  published AGI specifications (the fan community's), not from the open-source interpreters'
  code (mostly GPL, in C). The user supplies the games (their own Sierra games, or free
  fan-made ones: those are the test material); nothing of Sierra's ships. The fit: AGI's 160 x
  168, 16-colour picture is the 320 screen's with each pixel two dots; its music is three
  voices and noise (the Tandy 1000's chip, the Games Master Cartridge's), so it plays through
  the Sound Library on any device; files, virtual memory and keys are TIGER's. The cost: the
  picture and priority screens are about 27K together, plus logic and views: extended memory
  (a 128K CoCo 3 at least); games of 360K to 700K and more: a hard drive or SD card; a guess
  of 12-20 sessions (bytecode interpreter, picture drawing with flood fill, animation, the
  parser, saved games). **Maybe the CoCo 2, a stretch:** 160 squeezed to 128 dots, 16 colours
  dithered into 4 as the CGA version did (the 4-colour mode, or PMODE 4's artifact colours on
  NTSC composite only), a MOOH needed, slow at 0.89 MHz.
- TIGER Setup installer (OS, data and dev disks onto a hard drive).
- Multi-Pak slot switching moved into the Multi-Pak driver.
- TigerWRITE editing (opening and saving geoWrite documents).
- Missing accessories: Alarm Clock, Photo Manager, Text Manager.
- The remaining GEOS fonts and BSW 9.
- The Dragon build.
- The CoCo 3 version, TIGER/3.

## Rules to keep

- **After each release, the changelog goes to the documentation chat** (the user, 2026-12-05):
  upload `docs/changelog-0.6-on.md` as `changelog-0.6-on-0NNN.md` to Drive "TIGER exchange/docs".

- **The OS and application sources are split (the user, 2026-11-29):** the OS tar from
  `tools/mksrc.sh NNN` leaves out tools/app-paths.txt's paths; the Applications chat ships those.
  Releases go to Google Drive "TIGER exchange/system" (context/system-chat-status.md).

- **The Applications chat owns the applications (TigerWRITE, TigerBASIC, Zork, the games...).** The
  system chat does not edit their code; what they need goes in a note (claude/NOTE-for-apps-*.md).
  (0.709's one-line TigerWRITE fix for the MOOH blocks was kept by the user's choice, 2026-11-29.)

- **On-screen text says "Color Computer", never "CoCo"** (the user, 2026-11-29; product names such
  as the CoCo SDC keep their own names).

- **The name (the user, 2026-11-18): "Level 1" and "Level 2" are dropped.** It is TIGER; the CoCo
  3 version is **TIGER/3** (the user, 2026-11-18: "Tiger/3 works"). The
  older design notes (TIGER-Design-Document.md, phase2-start-here.md, boot-and-drivers.md) still
  say Level 1 / Level 2 for the CoCo 2 / CoCo 3 builds: read them that way; nothing new uses the terms.

- Every OS change adds 0.001 to TIGER's version; the Kernal's own number when the Kernal changes
  (`include/version.inc`).
- Disks named `tiger-0NNN-...`. **The release set (the user, 2026-11-17: "we no longer have to
  focus on floppy only builds"):** the 156K launch disks (IDE, CoCoSDC, FujiNet/DriveWire,
  Becker) and the hard drive images; the 720K, 360K, 156K stand-alone and Productivity floppies
  and the separate Boot disk retired (the tests disk kept in-house). Before handing over: each
  launch disk booted with its drive, on 64K and the MOOH.
- **Memory is handed out in whole 8K blocks (the user, 2026-11-15)**, whether a MOOH or CoCo 3
  block or a swap file's slot, as OS-9 does: what a piece does not fill is wasted, and that is
  accepted, not worked around. Where two pieces fit in one 8K block (overlays, small libraries),
  they share it; otherwise each takes its own and the rest of the block stays unused.
- No window bigger than the 3K save-under area (svcheck at build, db_fits at run time).
- Coding rule 13 (rewritten, the user, 2026-11-11): memory is used in order of speed, for
  programs and for data: (1) real extra RAM (the MOOH, a CoCo 3's) first; (2) base memory; (3) a
  hard drive's swap, counted as real capacity (programs take turns through it, big data lives in
  it); (4) a floppy's swap last, as overflow, with the reduced limits. A stock CoCo 2 on floppies
  is left with what the rule said before (base memory first, then VM). Always in base memory: the
  Kernal, the screen, the stack, and buffers a disk driver reads into (they must be visible while
  it runs). Programs go through the calls (far calls for code, the VM calls for data): no page is
  trapped as on Linux. One build for every memory setup.
- No swap file on the FujiNet/DriveWire and Becker disks: they use the hard drive's (the user,
  2026-11-10).
- Disk images: build and send them only after a large chunk of work (the user, 2026-11-10).
- Send the user only the disk images (`tiger-0NNN-...`), not the source, bundles or the to-do list
  (the user, 2026-11-09: no bundle at the end of a chat either).
