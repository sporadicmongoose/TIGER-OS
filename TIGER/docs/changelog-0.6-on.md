# TIGER change log: after 0.6

The changes since the 0.6 release (TIGER 0.516, Kernal 0.910), newest first.

## TigerWRITE 0.043: Find and Replace (no change to the system, 2026-11-22)

- **options > search (CLEAR+F)** (2026-11-15, item 7; DeskMate's model): a text
  found from the cursor on, turning pages, shown selected with the cursor after it (search again
  finds the next); not found: "Not found.", the page and the cursor as they were. Capitals and
  small letters alike; a code (a ruler, a font change, a picture) breaks a match.
- **options > change (CLEAR+R)**: the text to find and the text to put (may be empty) asked; every
  one from the cursor to the document's end changed, page by page, then "Changed: N". The page's
  buffer is made bigger as needed; a page past 7000 bytes stops it there.
- Two new overlays: J (search, 394 bytes) and K (change, 646). Turning a page writes a changed
  one, which brings in overlays H and B; gw_jturn (resident) turns the page and reads the
  calling overlay back; what change keeps is in a frame on the stack.
- Room: the "could not be opened" box moved into overlay I; page > previous and next share
  gw_turn with search and change. TigerWRITE stays 50 pages.
- Checked in XRoar, TigerWRITE 720K disk, a MOOH and a stock 64K: an untitled page ("the" to "a":
  3 changed; "HAT" found and selected; "zebra" not found); Sample Letter: "centred" found on page
  2 from page 1; "it" to "IT" from page 1: 8 changed, page 1 written with them, its rulers and
  fonts intact (read back from the disk).

## TigerWRITE 0.042: its overlays from memory (no change to the system, 2026-11-22)

- **"TW Overlays"** (System; tools/twovl.py): the nine overlays in one VLIR file, a record each
  (its 768 bytes, then a 23-byte position-independent copier). At the start TigerWRITE loads it
  into virtual memory once (VMLoadVLIR, 0.684; the VM Manager's own block on a MOOH, 0.688);
  an overlay is then brought in by a far call into its record's copier (swi3, Y = the overlay
  area): one block switch and a 768-byte copy, no disk. Without virtual memory (a stock 64K on
  floppies) or if the call fails, the "TW Ov A".."I" files are read as before. The handle is
  given back on quit.
- On the 720K and 360K TigerWRITE disks and the system disks; not on the 156K TigerWRITE disk
  (no room: it reads the files). TigerWRITE stays 50 pages (overlay A: 767 of 768 bytes).
- Checked in XRoar, TigerWRITE 720K disk: a MOOH (the overlays in memory, overlay C from its
  record: the disk path never ran) and a stock 64K (from the files): typing, the font and
  style menus, the same on both.

## TigerWRITE 0.004 (TIGER 0.578, no change to the system)

- A page may be geoWrite's full 7000 bytes (the buffer is 7168; it was 4096). It is in base
  memory: a swap file would not help here (asked, 2026-11-11), since a page being worked
  on has to be mapped into base memory anyway. On its own disk there is room; beside the
  deskTop, the deskTop makes way and is read again on quit (checked, the 360K disk, stock).

## TigerWRITE 0.006 (TIGER 0.579, no change to the system)

- **The document's name in a tab right of the menus** (2026-11-11: as geoWrite's); a
  name too long for it ends in two dots.
- **The ruler** in the strip under the menus: a mark every 16 dots, a longer one and a number at
  each inch (80 dots); it moves with the page (LEFT, RIGHT). The page's number at its left.
- **The screen's width is the system's** (`scrWidth`), not 256 written into the program (the
  user, 2026-11-11: one program for the CoCo 2 and a wider CoCo 3 screen).
- Checked in XRoar, the 156K TigerWRITE disk: the sample open, at the page's left and moved right.

## TigerWRITE 0.007 (TIGER 0.579, no change to the system)

- **The name tab has the deskTop's look** (2026-11-11: the same theme, the title white
  on black): it is the UI Library's title bar, with its close box; the close box closes the
  document. A theme changed in the UI Library changes it here too.
- **TIGER 4, a font drawn for TIGER** (2026-11-11: Telewriter-64's 64 characters a row):
  `tools/tiger4.py` writes `fonts/tiger4.txt`, every letter 3 dots and a gap, capitals 6 rows,
  small letters 4, two rows below the line; 584 bytes as a font. For TigerWRITE's 64-column
  draft view and the terminal to come; not on a disk or used by a program yet.

## TigerWRITE 0.008 (TIGER 0.579, no change to the system)

- **The document in a window like the deskTop's** (2026-11-11, from two layouts shown:
  "the second image works"): the UI Library's window, its title bar across the top with rounded
  corners joined to the frame, the name in it white on black, the close box (it closes the
  document). The ruler under it, then the page: 15 lines of text. The other layout, the name in a
  tab right of the menus with 16 lines, stays in the source (`GW_BAR equ 0`).

## TigerWRITE 0.010 (TIGER 0.581, no change to the system)

- **The 64-column view** (2026-11-11: Telewriter-64 had 64 characters a row): options >
  64 columns shows the page in TIGER 4, the 4-dot-wide font drawn for TIGER, across the whole
  screen: 64 characters a line, 18 lines, the text fitted to the screen whatever the ruler's
  margins (tabs: every eighth column); the ruler strip counts the columns in tens. options >
  draft view goes back to the system font within the ruler's margins. The font is inside the
  program (584 bytes; `fonts/tiger4.txt`, `tools/tiger4.py`).
- Checked in XRoar, the 156K TigerWRITE disk: the sample in 64 columns.

## TigerWRITE 0.011 (TIGER 0.581, no change to the system)

- **Tried on a real geoWrite document:** "ReadMe" from the GEOS 2.0 applications disk
  sent (written by geoWrite 2.1, class "Write Image V2.1"), put on a test disk as it is on the
  C64 disk: opens and reads right in the draft view and in 64 columns. `tools/d64geos.py` reads
  GEOS files out of a C64 disk image (lists them; `--dump` a document's records; `--font` a
  font's ID and sizes); mkdsk's test hook `TIGER_TEST_D64="DISK.d64:Name"` puts one in USER. For
  tests only: those disks are their owners' and nothing from them goes on a TIGER disk.
- **The font numbers are right:** the real font files say University 1, California 2, Roma 3,
  Dwinelle 4, Cory 5, as TIGER's (docs/research-geowrite-apple2.md had this to check). The real
  ReadMe names font 128 size 9, which no file on the disk has: shown in the system font, as
  geoWrite does for a font it cannot find.
- **Fix:** the draft view's last line stood on the window's bottom frame; the lines are two rows
  higher.
- **The 156K TigerWRITE disk has 2.75K free** (the program has grown and File Tools is on it):
  too little for documents. The fonts are 58K of it.

## 0.744 (Kernal 0.2.11, TigerWRITE 0.049)

- **Licensing** (2026-12-14, the owner's decision, the documentation chat's note): the tree
  is under GPL-2.0-or-later with the TIGER program exception (any licence for a program that
  runs on TIGER), and the libraries, headers and start-up code under LGPL-2.1-or-later with
  the static-linking exception. `LICENSE` is the overview; the texts are in `LICENSES/`; every
  source file names its licence at the top (SPDX), and `REUSE.toml` covers the files that
  cannot. Copyright: the TIGER contributors.
- **No GEOS material in the tree**: Berkeley's BSW 8, BSW 9 and the 640-wide BSW 9 (kept as
  references for two comparison tools) and the composite-safe font made from BSW 9 are gone;
  TIGER 9, its 640-wide form and the composite-safe font are made from TIGER 8
  (tools/tiger9.py). The fill patterns are TIGER's own (kernal/patterns.inc): the plain ones
  (white, black, greys, lines, diagonals, grids) keep GEOS's numbers, the pictures are new.
  The archive's GEOS disk and its two copies of GEOS's patterns are removed.
- `make tests` builds the disks test_devtab reads (it failed after a clean build).

## 0.743 (Kernal 0.2.10, TigerWRITE 0.049)

- **Room in the Kernal** (2026-12-14; the deskTop split's option C): SwapScan moved to File
  Tools (routine 16), its Kernal entry a 9-byte stub; module.asm moved into the memory
  manager's area that freed. The low part has 165 bytes free (it had 1). Drivers lets go of
  the pool it holds below the drivers while SwapScan runs (File Tools needs the room).
- **System Info's Memory page** names the swap files by device ("Swap: 1024K, HD0:1024K");
  it still said "C:". A drive with no device (the Drives panel's unused fourth) shows "-",
  not a letter (include/sname.inc).

## 0.742 (Kernal 0.2.9, TigerWRITE 0.049)

- **The deskTop split goes on** (2026-12-14): building the apps and desk accessory menus
  (`dt_sysapps`, `dt_mk_appls`, `dt_mk_das`, `dt_ftypes` and their helpers) is now in the File
  Manager (apps/fm/appsmenu.asm, appsdas.asm). The deskTop is 49 pages (it was 52; at 52 the
  File Selector had no room on 64K again).
- **The Kernal lets an idle File Manager go** when a library needs the room (64K): after an
  accessory the File Manager could sit in the pool's middle, and the UI Library could not be
  read back (its drawing was skipped). The File Manager marks itself running (FM_H bit 6) and is
  never taken then; the deskTop reads it again on its next call.
- tools/fmmove.py kept only the label of `leax label+7,pcr` (the menus' items were written 7
  bytes early); tools/fmcut.py refuses a range that ends in the middle of a routine.

## 0.741 (Kernal 0.2.8, TigerWRITE 0.049)

- **The status line after put back** is clear again (the Fixer's fix/trash-window): the
  deskTop clears the line itself, as the UI Library may not be in memory to do it after the
  Trash accessory on 64K.
- **The Look Book theme** (the UI chat's ui/lookbook-theme): `lookbook.thm`, TIGER's values
  with the titles at the left of their box. Built, not on the disks; as `SYSTEM:TIGER Theme`
  it puts the deskTop's and the dialogs' titles at the left.
- `make tests` fails when a test fails or stops on an error (it exited 0 whatever happened),
  and builds the hard drive image test_registry reads.

## 0.740 (Kernal 0.2.8, TigerWRITE 0.049)

- **Devices by name** (2026-12-13; docs/TIGER-Design-Document.md, "Volumes and devices by
  name"): drive letters are GEOS legacy only. The deskTop's window title is the volume's name,
  its path line reads `FD0:/<volume>/<folder>`, and a drive whose disk is not known shows its
  device (`FD1:`). The File Selector's path line and its list of other drives (`FD1:`), the
  deskTop's messages ("There is no disk in FD1:"), the apps menu's programs on another disk
  ("FD1: name"), Format, Disk Utilities, Disk Copy, File Copy, Swap Files, System Info, the
  Drives panel, RS-DOS Disk, Commander and the VM Manager do the same. include/sname.inc:
  `sn_put` (a drive's device name from the device table) and `sn_msg` for any program.
- **file > open with nothing selected works again**: the File Selector came up empty or said
  "Not enough memory for the list" since the open moved into the File Manager. The deskTop now
  shows the picker itself, with the File Manager let go first.
- **The File Selector on a MOOH or Color Computer 3** is a window library in block C, beside
  the VM Manager (the pool was too small beside the deskTop). Its list (40 names; it was 64)
  and what it hands the UI Library are kept in 3 pages of the pool, so they are there while the
  UI Library is mapped. Kernal: clicks reach it through `fs_click` and the window's gate, and
  `fs_call` speaks to it only while its box is open (`fs_on`).
- Start-up's device table and the Task Manager know the virtual hard disk (kind 7, `HD`).
- Commander: the right-hand drive menu was misread (one `fcb` where an `fdb` belonged).

## 0.739 (Kernal 0.2.7, TigerWRITE 0.049)

- **TIGER starts from the virtual hard disk** (2026-12-13): in 0.738 the driver was loaded but
  Drivers did not count its drive as a hard disk, so TIGER never looked for its system there
  and asked for the system disk. It now does, as for IDE, the CoCo SDC and the MOOH's SD card.
  Checked in VCC (its hard disk pak in a Multi-Pak with the FD-502): LNCHVHD.DSK in drive 0,
  TIGERHD.VHD as hard disk 0, DOS, and the deskTop opens from drive C. The same device is on
  the TTGO VGA32 CoCo board (Setup > Cartridges > Hard Disk).
- The emulator's two hard disks: the first drive of the kind is its hard disk 0, the second
  its hard disk 1 (VCC's drive select at $FF86), not the next 16MB of one image as in 0.738.
  "No image" is status 4 in VCC.
- System Info names the kind ("virtual hard disk").

## 0.738 (Kernal 0.2.7, TigerWRITE 0.049)

- **The emulators' virtual hard disk** (2026-12-13): a new driver, "Virtual HD" (drive kind 7),
  for the hard disk that VCC and MAME give a Color Computer at $FF80-$FF85 (the one NitrOS-9
  reaches with its EmuDsk driver). TIGERHD.VHD works as that disk as it is: boot LNCHVHD.DSK
  (in the hdd zip) from floppy drive 0 with TIGERHD.VHD attached as the emulator's hard disk.
  On that disk drive C is the virtual hard disk (drive B stays a floppy). A read-only image gives "write
  protected"; no image gives "device not found". Tested against a model of the interface
  (tools/test_vhd.py); XRoar has no such disk.
- Drivers and the drive settings name the new kind ("Virtual HD", "Virtual hard disk").

## 0.737 (Kernal 0.2.7, TigerWRITE 0.049)

- **The deskTop split goes on** (2026-12-13): the Trash's rarely used code (opening the Trash,
  put back, empty, eject, moving a file to the Trash) is now in the File Manager, loaded only
  when used. The deskTop is 51 of 53 pages (it was full).
- **The Trash opens again**: with a disk whose Trash folder had not been looked at yet, file >
  delete and double-clicking the waste basket did nothing (0.736 and before). Calls between the
  File Manager's own files are now relative (tools/fmmove.py); put back and empty run their
  accessory after the File Manager has returned.
- Known: on a 64K Color Computer 2 the Trash's window is not drawn (its menu is); on a MOOH and
  a Color Computer 3 it is. After put back the status line is garbled, and after empty trash
  the window still lists the old file.

## 0.736 (Kernal 0.2.6, TigerWRITE 0.049)

- **The deskTop's windows on a 64K Color Computer 2 are whole again** (2026-12-13): since 0.733
  the Scheduler's pages left the window library no room, so windows had no frame, title bar or
  path line, and the menu bar no clock. The Scheduler is now loaded only when a program first
  starts a task (Spawn); until then it takes no memory.
- **WD1770/1772 floppy controllers** (2026-12-13): their status bit 7 says "motor on" where the
  WD179x's says "not ready". The floppy driver now finds one on the first Restore (bit 7 set, yet
  the head reached track 0) and ignores that bit from then on. The WD1773 (the FD-502's) already
  worked as a WD1793.

## 0.735 (Kernal 0.2.5, TigerWRITE 0.049)

- **Room in the Kernal** (2026-12-13): three things nothing used any more taken out
  (phys_to_lsn, f_vlir_cnt, orf_tmp; 15 bytes in the high part). The first step of the room
  work: the Kernal measured part by part (tools/kcheck.py); what is left to move is planned in
  the design document ("Memory: the system first").

## 0.734 (Kernal 0.2.4, TigerWRITE 0.049)

- **A Color Computer 3 booting from an IDE hard drive starts again** (2026-12-13): 0.733's
  Scheduler took 4 pages at the pool's top, which left the deskTop one page short ("Please insert
  the TIGER system disk"). The Scheduler is now 2 pages; each task's stack is a page taken when the
  task starts and given back when it ends.
- **The Task Manager's Devices page on a MOOH or Color Computer 3** showed blank or garbled
  volume names: the I/O Library's memory there is a window that is gone once its call returns.
  IO_DEVINFO now also copies the volume's name to U (33 bytes) unless U is 0.

## 0.733 (Kernal 0.2.3, TigerWRITE 0.049)

- **The scheduler** (2026-12-13): background tasks beside the program, in a module of their own
  ("Scheduler") that the Kernal loads at start-up, so the Color Computer 3 can have its own
  with the same calls. The Color Computer 2's is cooperative: a task runs until it yields,
  sleeps or ends; the main loop runs every ready task once a pass. TIGER's new call Sched
  starts, lists and ends tasks (docs/TIGER-Design-Document.md, "The scheduler").
- **The Task Manager** lists the background tasks (Running or Asleep) under Tasks.
- The Kernal loads its manager modules (the I/O Manager, the Scheduler) through one routine.

## 0.732 (Kernal 0.2.2, TigerWRITE 0.049)

- **The title's alignment is the theme's** (2026-12-13): TH_TITLEA (the record's byte 13), 0 the
  title centred in its box (TIGER's theme, as before), 1 at the box's left, just after the close
  box, as the Look Book draws it (`titlealign: left` in tools/mktheme.py). Either way a long title
  is cut at a whole word before the stripes.
- **Device icons** (mouse, keyboard, joystick, serial, clock, screen, network) and **mock-ups** of
  the File Selector's list view and its 3K version (docs/look).

## 0.731 (Kernal 0.2.1, TigerWRITE 0.049)

- **The title's box** (2026-12-13): a title bar's text is centred between 16 dots from the bar's
  left and 28 dots from its right, and never reaches the stripes; a long title is cut at a whole
  word. The theme sets both edges (TH_TITLEL, TH_STRIPW, the record's bytes 5 and 6).
- **The title bar's stripes** (theme script 3) are the Look Book's white ones on every screen.
- **On the Color Computer 2 the interface stays black and white**; artifact colour is for
  programs' own content (docs/ui-design.md).

## 0.730 (Kernal 0.2.0, TigerWRITE 0.049)

- **The screen's flags for themes** (2026-12-12): TigerDraw sets bits 5-7 of a script's flags to
  say which screen it draws on: black and white, or artifact colour with orange on the even or the
  odd dots (from the start-up box's answer). A theme can then draw a picture in orange or blue on
  an NTSC television, and black and white elsewhere: first the title bar's stripes in orange. The
  caller's own flags are bits 0-4 (docs/tigerdraw.md).
- **The Kernal's number** (2026-12-12) is now three parts, MAJOR.MINOR.REVISION: the series
  0.001-0.999 is renamed 0.1.1-0.1.999, and this Kernal is 0.2.0. Each Kernal change adds 1 to the
  revision; TIGER's own number is unchanged.
- **Mock-ups:** the File Selector with device names and places, the Computer view, and alerts
  (docs/look).

## 0.729 (Kernal 0.1.999, TigerWRITE 0.049)

- **SHIFT+CLEAR+BREAK** (2026-12-12), counted over two seconds: once opens the Task Manager over
  whatever runs (the main loop opens it as soon as it is free); twice goes back to the deskTop
  whatever the program does (as before); seven times starts TIGER again (a warm start).
- **The Task Manager in the TIGER menu** (a fixed item, after Settings) and in System as a system
  tool (no longer among the accessories, which the menu lists six of).
- **The CPU graph:** at each 60 Hz tick the Kernal counts where the CPU was: the main loop waiting
  (idle), the Kernal's code, or a program's (kernal.asm k_irq, mainloop.asm cpu_smp; a few cycles a
  tick). The main loop now calls a program's routines rather than jumping to them, so it is idle
  again after each. The Task Manager shows CPU use first among its graphs, its figures (in use,
  the Kernal's part, the processor), and "Show Kernal time": the Kernal's part of each bar in black.
- **The graphs sweep:** the newest sample is drawn at a place that moves across, a gap ahead of it,
  so one column a second is drawn (a scrolling graph redrew all 60 columns whenever the values
  moved, most of a second on a CoCo 2).
- tools/xrdev.py: kdown and kup (keys held together).
- Merged: pull requests #6 and #7 (mock-ups: device and volume names, the Task Manager's Modules
  and Devices pages). Device names confirmed for the rest: KBD0:, MS0:, JOY0:, JOY1:, SND0:, CLK0:,
  SCR0:.
- Checked in XRoar on the 720K pair: SHIFT+CLEAR+BREAK once (the Task Manager) and twice (the
  deskTop), the CPU graph and Kernal time, the TIGER menu's item. make tests: all passed.

## 0.728 (Kernal 0.998, TigerWRITE 0.049)

- **Revision 3 theme values** (2026-12-12; pull request #5): dimmed items are drawn with one dot in
  four made white ($44,$11) in place of the checkerboard, so one-dot text stays readable. The
  theme carries script 3, the title bar (black bar, close box, stripes at its right end), drawn
  once the UI Library calls it. Ten default icons (apps/desktop/dtdefault.inc, not yet used), the
  default-icon table in docs/ui-design.md, and the revision 3 mock-ups (docs/look/, art/look_*.py):
  sign-in, first start, User Manager, Task Manager.
- make tests: all passed.

## 0.727 (Kernal 0.998, TigerWRITE 0.049)

- **The Task Manager by manager** (2026-12-12): its Modules page lists the managers with their
  parts under them, the parts shown only when loaded: the Kernal; the Memory Manager (virtual
  memory); the I/O Manager (its block layer, its calls (the I/O Library), the device table, each
  driver); the UI Manager (its calls (the UI Library), the Font Manager (the Font Library), the
  Toolkit, File Tools); the Sound Manager (its calls). The libraries' files keep their names.
- **Devices as the Amiga's:** the Devices page shows "FD0:", "FD1:" with the volume in each. Design
  (docs/TIGER-Design-Document.md): device names in place of drive letters everywhere the user
  looks; an empty drive by its device name, a disk by its volume name, the path line
  "FD0:/<volume>/<folder>"; names reserved: S0-S255 serial, N0-N255 Ethernet, WF0-WF255 Wi-Fi,
  P0-P255 parallel printers, SP0-SP255 serial printers. Planned for the Task Manager: a Kernal time
  option (sampled at the 60 Hz tick).
- Checked in XRoar on the 720K pair: the Devices and Modules pages. make tests: all passed.

## 0.726 (Kernal 0.998, TigerWRITE 0.049)

- **The block layer's first part out of the Kernal: the "I/O Manager"** (2026-12-12; step 1 of the
  manager plan; drivers/iomgr.asm, 715 bytes, in System/Drivers and on every launch disk). The
  Kernal loads it at every start-up, before the drivers' module, into pages of its own at the
  pool's top. It holds the disk cache, the extended-RAM cache's glue, ReadLSN and WriteLSN through
  them, the check after every written sector, and GEOS's WriteBlock, VerWriteBlock and PutBlock.
  The Kernal reaches them through a table of vectors (bk_vec, disk.asm); its own names stay, so the
  drivers and the jump tables are unchanged. Until the module is loaded (start-up's first reads), or
  on a disk without it, ReadLSN and WriteLSN go straight to the driver.
- **Kernal room:** about 390 bytes freed (86 in the low part, about 300 in the high part); the
  driver area grows by as much (the floppy driver now has 409 bytes free on a 720K Kernal). This is
  the room for the Task Manager's key and the scheduler.
- **SHIFT+CLEAR+BREAK** is the key's name on screen and in the documents from now on (SHIFT is
  pressed first on a CoCo 2).
- Checked in XRoar: the 720K pair (booted; drive B formatted and read back), the IDE hard drive
  launch disk, and a MOOH (the extended-RAM cache: drive B opened). make tests: all passed
  (tools/test_disk.py starts the I/O Manager as the Kernal does). The 156K test disk leaves the
  Disk Cache module off (full).

## 0.725 (Kernal 0.997, TigerWRITE 0.049)

- **The Task Manager, first version** (2026-12-12; apps/taskmgr.asm, in Applications; modelled on
  KDE Task Manager and Windows' own). A desk accessory over whatever runs, the whole screen, its
  pages on the OS's notebook tabs:
  - **Tasks:** the program running (found by its memory) and this accessory, each with its state
    and memory; TIGER's own (the Kernal, the device table, the disk cache when it runs).
  - **Performance:** memory and swap as small live graphs at the left, the one chosen large at the
    right over 60 seconds (a dotted grid, grey bars), its figures under it (in use, free, the
    programs' space, the processor; swap pages in use, swap files, extra RAM blocks). Sampled once
    a second; after the first drawing only the columns and figures that changed are drawn again,
    so clicks are answered at once. CPU and disk graphs come with the scheduler and the block layer.
  - **Devices:** each device by its name and the volume in it, no drive letters ("FD0  TIGER OS
    Floppy", read through IO_DEVINFO; "(no disk)", "(not a TIGER disk)"), its size as set and its
    flags (system, removable, swap).
  - **Modules:** the Kernal, each driver (resident or loaded) and the libraries loaded, with sizes.
- Checked in XRoar on the 720K pair: every page, the tabs, choosing the swap graph, the close box
  (the deskTop draws itself again: a whole-screen window does not fit the save-under area on a
  stock 64K). The 156K test disk leaves it off (full). make tests: all passed.

## 0.724 (Kernal 0.997, TigerWRITE 0.049)

- **One "Floppy Format" module for the CoCo and the Dragon** (2026-12-12): the two track writers in
  one module (180 bytes), the Dragon's code chosen when the boot driver is "Dragon Floppy". Format
  leaves "Dragon " off a driver's name when it looks for its module, so a Dragon build of a driver
  shares the CoCo's. "Dragon Floppy Format" is gone from the disks. Checked in XRoar: drive B
  formatted on the 720K pair, read back as an empty "TIGER DATA" volume; make tests all passed.

## 0.723 (Kernal 0.997, TigerWRITE 0.049)

- **A 360K pair in the release** (2026-12-12): OS360.DSK and APPS360.DSK (`tiger-0723-360k.zip`),
  40 tracks, two sides, for smaller floppy systems and CoCo SDC-type devices; the 720K pair
  split the same way. The 360K TIGER OS disk carries two of the fonts (California, University),
  a 16-page notes file and a 32K swap file; 72 sectors stay free. The old one-disk 360K build had
  not fitted for some time. Checked in XRoar: booted, drive B opened, Solitaire started from it.
- **156K images:** no longer kept up. The 156K disk is the Kernal tests' only (make tests, not
  released); when it is full, modules leave it.
- **The Dragon's floppy driver is "Dragon Floppy"** (was "Floppy Dragon", 0.722) and its format
  module "Dragon Floppy Format".

## 0.722 (Kernal 0.997, TigerWRITE 0.049)

- **The I/O manager's device table** (2026-12-12; step 1 of the manager plan, the descriptors
  in the design document). Start-up makes it at every start, after the drivers are in: one page at
  the pool's top (devTab, $84FE, holds it), a header ("TDEV") and a 32-byte descriptor for each
  drive Settings has set up: its kind, driver, unit, legacy letter, a short name by driver ("FD0",
  "FD1", "HD0", "SD0", "DW0"), flags (removable, system volume, boot device, may carry swap, needs
  the normal speed, set by hand, a disk in it), its swap priority (hard drive and SD first), icon,
  and a floppy's size as set. Format: include/devtab.inc.
- **Three new I/O Library calls** over it (apps/ioldev.asm; include/iolib.inc): `IO_DEVLIST` (the
  devices in use, one by one), `IO_DEVINFO` (a descriptor brought up to date from the disk's first
  sector: file system, disk ID and creation date, size, the volume's name; the current drive left
  as it was) and `IO_DEVFIND` (a device by legacy letter "B:", short name "HD0", volume name "Work:"
  in any case, or disk ID). They move to the resident I/O manager and the jump table when there is
  room; programs call them the same way. New test: tools/test_devtab.py (in make tests).
- **Fix (0.721):** the Dragon's floppy driver has a name of its own, so Format loads the Dragon's
  module there and not the CoCo's (0.723: "Dragon Floppy", "Dragon Floppy Format").
- The 156K system disk: the Becker driver left it for room (a Becker port means an emulator or an
  FPGA machine, which use the bigger disks); Notepad's notes are 8 pages again.
- Checked in XRoar: the 720K pair (FD0, FD1; the boot drive the system volume) and the IDE hard
  drive launch disk (FD0, FD1, HD0: the system volume, its swap file the only one); Solitaire still
  runs from drive B. make tests: all passed.

## 0.721 (Kernal 0.997, TigerWRITE 0.049)

- **The floppy driver's WriteTrack is a module now** (2026-12-12; the first step of the manager
  plan: room in the boot driver). Formatting a track is needed only by Format, so it left the
  resident driver for System/Drivers: "Floppy Format" (CoCo, 133 bytes) and "Floppy Dragon
  Format" (102 bytes), drivers/floppywt.asm. Format loads the one named after the drive's driver
  (its name + " Format") when it starts and lets it go when it quits; it calls the driver's own
  routines (motor, seek, settle, status) at their fixed addresses. A driver that keeps its own
  WriteTrack still works through the Kernal's call. The driver in the Kernal image now has 109
  bytes free on the CoCo (was 10) and 72 on the Dragon.
- The 156K system disk was full: its Notepad notes file has 6 pages (was 8), which makes room for
  "Floppy Format". It has no Dragon module (it is a CoCo disk).
- Tested in XRoar, the 720K pair: drive B (a TIGER disk) formatted from Disk Utilities > Format,
  the new disk read back as an empty volume "TIGER DATA". make tests: all passed.

## 0.720 (Kernal 0.997, TigerWRITE 0.049)

- **The deskTop comes back to the drive a program was started from** (a tester, 2026-12-08: a program
  opened from drive B's window came back to drive A's). The deskTop is read again from the disk after
  every program, and its current drive started at "the system drive" each time. It is now kept outside
  the module, as the open window is (`DT_CURDRV`, $84AF), so the window, folder and drive are as they
  were; a drive no longer set up in Settings falls back to the system drive. Tested in XRoar with the
  720K pair: Solitaire from B:/Applications, quit, back to B:/Applications.

## 0.719 (Kernal 0.997, TigerWRITE 0.049)

- **Full-screen boxes on a stock 64K, borrowed from the pool** (2026-12-07). A dialog box bigger than the 3K save-under area, on a machine with no extended RAM, used
  to open only if the program under it could redraw (recoverVector). Now (kernal/uidraw.asm sv_try,
  called from db_fits in place of that test) it opens when free pages of the program pool can hold
  what the area cannot: a trial taken and given back at once; the box's rows that fit go in the area,
  the rest in the pages (sv_pool, 0.535), which return to the pool when it closes. A whole-screen box
  borrows 13 pages. Pool full: the old rule (recoverVector, else refused). Nothing is kept for good:
  programs keep all 85 pages when no box is open. New test: tools/test_bigbox.py (in make tests).
- **The norm for programs on a 64K without a hard drive** (2026-12-07): big programs split
  into a resident part and overlays, as geoWrite on the Commodore 64, leaving at least 13 pool pages
  free while they wait for the user (docs/CONTRIBUTING.md). TigerWRITE (52 pages resident) is the
  first to be split, by the applications side.
- Kernal: one routine in the high part (31 bytes); the floppy boot driver has 10 bytes free.

## 0.718 (Kernal 0.996, TigerWRITE 0.049)

- **The boot drivers are files of their own** (2026-12-07). `.KERNAL` is the
  Kernal only, the same file for every disk; the disk's boot driver is a file in System/Drivers
  (on a launch disk, which has no Drivers folder, in System): "Floppy", "Floppy Dragon",
  "DriveWire Boot", "DriveWire Boot Dragon", "Becker Boot", "Becker Boot Dragon", "SDC Boot".
  The boot loader (boot/boot.asm) loads `.KERNAL`, then finds System, Drivers (a folder: a launch
  disk's System holds the Drivers module, a file, by that name) and the driver named in its
  descriptor (bytes 12-37: DRV_AREA and the name), and loads it into the driver area, its own
  bytes only (FD.SIZ). One checksum covers the Kernal with the driver in place. "DRIVER NOT ON
  DISK" if it is missing.
- The Dragon's `.KERNALD` (a second 27K Kernal on every three-way disk) is gone: the Dragon's
  loader loads the same `.KERNAL` and its own driver.
- tools/mkdsk.py `--bootdrv NAME=FILE` and `--dbootdrv` (the Dragon's), tools/mkhdd.py
  `--bootdrv`; on a double-sided disk System, Drivers and the boot driver are kept on side 0
  (tools/mkrbf.py side0_names), where Disk BASIC's DSKCON reaches. The 156K test disk's Notepad
  notes went to 8 pages for the driver file's room.
- Checked in XRoar: CoCo 2 and CoCo 3 from the 156K disk; the 720K OS disk with Applications in
  B; the 2MB image on its own on SDC-DOS 1.75; the SDC, IDE and Becker (HDB-DOS) launch disks;
  RUN"TIGER" on Disk BASIC 1.0; the Dragon 64 from DragonDOS; TigerWRITE's 156K disk. make tests
  passes.

## 0.717 (Kernal 0.996, TigerWRITE 0.049)

- **CoCo SDC: sectors read too early** (testers saw parts of the screen load wrongly). After a
  command the SDC's guide asks for 20 us before any of its registers is touched; the SDC driver
  and the SDC boot loader read the status at once, and a stale READY let them take a sector
  before the SDC had it. Both now wait (drivers/sdc.asm sdc_wait, boot/boot.asm sb_rd).
- **The floppy driver polls the status, no HALT** (drivers/floppy.asm), as SDC-DOS 1.75 does: a
  CPU held by HALT lets go of its address and R/W lines, which a CoCo 1 or 2 has no pull-ups on,
  and the SDC's emulated controller can hold it a long time. Reads 26 cycles a byte, writes 25
  (two a round), Write Track (Format) polled too; the direct page is never moved while
  interrupts are on. The first try still waits for the sector with interrupts on.
- **WD1773 and the SDC's controller: a settle after each command** (dk_settle, 34-67 us) before
  the status is read: a 1773 (the FD-502's) or the SDC may not show Busy at once, and a seek
  was taken as done before it began. All three controllers (WD1793, WD1773, the Dragon's WD2797).
- **Preliminary hi-res mouse** (the Tandy Hi-Res Joystick Interface; CoCo Max's is alike): the
  Joystick panel's port has "Right hi-res" and "Left hi-res". From the next start-up the pointer
  follows the stick's position (absolute), X and Y read on alternate frames. The reader is set
  up by Start-up in a page of its own only when chosen (msDrvV $01F4, the Kernal's hook in
  m_read). Not yet: the keyboard mouse while hi-res is on; CoCo 3 sound may click while it times.
- **Release names 8.3** (2026-12-07: the CoCo SDC reads no longer names): the zip's
  files are TIGERHD.VHD, TIGER2MB.DSK (the 2MB image, bootable on its own on the SDC, now a
  release disk: the tester asked), LNCHIDE/LNCHFN/LNCHBK/LNCHSDC/LNCHMSD.DSK, MOOHSD.IMG,
  with README.TXT; the 720K pair TIGEROS.DSK and TGRAPPS.DSK.
- Checked in XRoar: CoCo 2 and CoCo 3 floppy boots, a Prefs write; the 2MB image booted on its
  own with SDC-DOS 1.75 and the SDC launch disk with it in drive 1 (LBA); HDB-DOS 1.4 Becker
  with the .vhd as server drive 2; the 720K OS disk with the Applications disk in B; the Dragon
  64 from DragonDOS; hi-res on a CoCo 3 (XRoar -hires-joystick right). make tests passes.

## 0.716 (Kernal 0.995, TigerWRITE 0.049)

- **TIGER Info no longer says "Level I"** (2026-12-06). The box reads "TIGER 0.716". The
  "Level" names were dropped on 2026-11-18, and this label was missed. The Kernal's built-in test
  box (kernal/gtest.asm) had the same tag and lost it too. Checked in XRoar (geos > TIGER info).

## 0.715 (Kernal 0.995, TigerWRITE 0.049)

- **TigerWRITE 0.047-0.049**, the applications' pull requests #2-#4, merged as they are:
  - **The sliding window:** text flows into the next page and back up on a MOOH, a Color Computer 3
    or with a hard drive's swap.
  - **Repagination fixed:** it no longer stops after a page's first line.
  - **A status bar** at the window's foot (Page, Line, Col).
  - **Repagination split in two:** overlay M is new, and TigerWRITE is back to 54 pages.
  - **No doubled headers.**

  tools/gwdoc.py is now listed as the applications' (tools/app-paths.txt).
- **The 720K set split in two** (2026-12-05). The system side now also makes the
  application disks.
  - **TIGER OS** (`tigeros.dsk`, 720K, it boots): the system, accessories, panels, drivers and
    wallpapers. It comes set for two 720K drives, A and B.
  - **Applications** (`applications.dsk`, 720K, not bootable): TigerWRITE (with its overlays and
    Sample Letter), TigerBASIC, Solitaire, Commander and TigerPAINT. Zork waits for a story file;
    the DAF Player stays a test.
  - The old in-house disk keeps its build name, `tigerapps.dsk`; tiger.dsk is kept for the tests.
- **Checked in XRoar** (a stock 64K Color Computer 2):
  - TIGER OS in drive A, Applications in drive B;
  - the deskTop, then drive B opened;
  - Sample Letter double-clicked: TigerWRITE 0.049 starts from drive B, finds its overlays there
    and shows the letter with its new status bar;
  - `make tests`.

## 0.714 (Kernal 0.995, TigerWRITE 0.046)

TigerDraw gets the commands the UI side asked for,
Agreed). docs/tigerdraw.md has the details.

- **TD_BOX (18): a box in one pass down its rows.** It draws a rounded box with any corner radius
  up to 15 rows; $FF means half the height, so a pill stays a pill. The fill pattern can be lined
  up with the box's top instead of the screen, and the frame takes a line byte. TIGER's box script
  is now two TD_BOX commands, the shadow and the box: 20 bytes instead of 27 rectangles in 118. It
  draws the same picture, pixel for pixel (checked against 0.713's screenshots).
- **TD_INVERT (16):** inverts a rectangle, for selections and the solid default button.
- **TD_BITMAP (17):** an inline 1-bit picture placed from the box's edges, for close buttons, check
  marks, scroll arrows and the slider knob.
- **TD_GREY (13) takes two masks**, the dots made white on even and odd rows. The theme keeps the
  checkerboard until the UI side picks a lighter pattern. This changes the format of a command
  added in 0.713; only the system's own scripts used it.
- **The theme record is version 3.** TH_TITLE and TH_DIM are retired, because the title bar and
  the grey are scripts now; TH_BARH and TH_ITEMH stay. TIGER's theme is 59 bytes, which leaves
  about 200 for the UI side's scripts.
- **Room in the Kernal:** GetDirEntries' 320-byte table and the dialog box's and desk accessory's
  saved vectors, fonts and registers (76 bytes) moved out of the Kernal's code into unused RAM at
  $8D40-$8ECB. The 720K Kernal's floppy driver has 35 bytes free, the Dragon's 64.
- The deskTop's dimmed print item now comes from tools/mkmenus.py, which dims every
  not-yet-there item, so it survives the menus being generated again.
- Checked in XRoar:
  - a stock 64K, a MOOH and a Color Computer 3: the menus and dialog boxes as in 0.713, the
    keys, the dimmed item and the focus outline;
  - a test theme with pill boxes, an inverted OK button, a check-mark picture and a lighter grey;
  - TigerWRITE opening on a stock 64K;
  - the 156K disk booting;
  - `make tests`.

## 0.713 (Kernal 0.994, TigerWRITE 0.046)

M1, first part: the theme, TigerDraw and the CUA rules' system
part.

- **The theme** (TODO item 10; docs/themes.md, include/theme.inc, tools/mktheme.py): the look's
  values in one 256-byte record. Start-up loads it into a pool page at every start and points
  thmPtr ($84B0) at it. TIGER's own theme is built into Start-up, so no disk needs a theme file;
  a "TIGER Theme" file in System, if there is one, replaces it. TigerWRITE still opens on a stock
  64K.
- **TigerDraw** (docs/tigerdraw.md; 2026-12-05): interface parts are drawn from scripts
  in the theme, not from Kernal code. GraphicsString gets five new commands:
  - TD_RECTS: filled rectangles;
  - TD_FRAME: a frame with a line pattern;
  - TD_GREY: a 50% grey over an area;
  - TD_IF: skip unless a flag is set;
  - TD_CALL: run another script.

  Coordinates are measured from the box's edges. The new call TigerDraw (TIGER's jump table)
  takes A = the script, B = its flags and r2-r4 = the box. RoundBox now runs the box script, so
  every window, menu, dialog box and button is drawn from the theme. Until the theme is loaded,
  the Kernal's own scripts draw square boxes.
- **The CUA rules, the system's part**:
  - **CLEAR alone takes the menu bar** (as CLEAR+0 did). In the menus, BREAK, CLEAR, CLEAR+BREAK
    or ESC leaves. SHIFT+CLEAR still clears a text field.
  - **Dimmed menu items:** a type byte with ITEM_DIM ($20, include/geosconst.inc) draws the item
    grey (the theme's grey script), and neither a click nor ENTER chooses it. The deskTop's
    file > print is dimmed until printing comes (M2).
  - **The focus:** a dialog box draws a dotted outline (the theme's focus script) round the
    button ENTER presses (the first OK or Open). ENTER and BREAK on every box: already so since
    0.687.
- **Room in the Kernal** (the GUI Toolset plan,:
  - The menus from the keys moved out of the Kernal into the Text Box module, as its routine 1
    (the Toolset's record 4 in waiting). It is loaded only when CLEAR takes the menus.
  - The dialog box's icon table (76 bytes) moved to $84B2-$84FD.
  - RoundBox's 107-byte table went into the theme.
  - The 720K Kernal's floppy driver now has 110 bytes free (was 7), the Dragon's 139.
- Checked in XRoar on a stock 64K, a MOOH and a Color Computer 3:
  - boxes from the theme;
  - CLEAR, the arrows and ENTER through the menus, onto a dimmed item (not chosen) and out with BREAK;
  - the focus outline in the TIGER info box and TigerWRITE's file box;
  - TigerWRITE opening on a stock 64K;
  - the 156K disk booting;
  - `make tests`.

## 0.712 (Kernal 0.993, TigerWRITE 0.046)

- **System Info's memory sizes** (2026-12-05). It showed moohN, the blocks left for virtual memory, which shrinks as the system takes
  blocks off the top (fonts, the window libraries, the snapshots, the watchdog's copy, and since
  0.709 the system's own six). Now the machine's size, from moohB0: a MOOH "Extended RAM: 512K, NK
  free"; a Color Computer 3 "RAM: 512K" (or 128K) and "Extended RAM: 448K internal, NK free". The
  free part is unchanged (the blocks holding no page).

## 0.711 (Kernal 0.993, TigerWRITE 0.046)

- **TigerWRITE 0.046** (the applications' pull request #1, the first through GitHub):
  options > show marks (a pilcrow at each paragraph's end, a bar for each tab; not saved or
  printed); the 0.045 keys back (CLEAR+arrows, CLEAR+M to select by keys, CLEAR+I for insert or
  overstrike: their table entries were lost in the 0.710 merge); the about box "For the Color
  Computer.".
- **A programs: an interrupt on the dispatcher's first instruction** (vmatask.asm irqh). The SWI2
  stub switches to task 0 and jumps to the dispatcher, which then clears a_in1 ("the program is
  running"); an IRQ between the two saw a_in1 set and a PC above $2000, took it for the program,
  and returned into task 1 at the dispatcher's address: a crash. Since 0.706; seen when 0.046's
  bigger files moved the test disk's layout and so the timing (VM Test's A-program step on a
  MOOH). The handler now treats that one address as task 0.
- Source on GitHub (sporadicmongoose/TIGER-OS), team rules in docs/CONTRIBUTING.md.

## 0.710 (Kernal 0.993, TigerWRITE 0.045)

- **The applications' work merged** (tiger-apps-on-0707-files.tar.gz from Drive): TigerWRITE
  0.045, TigerBASIC's parts (tbfloat, tbmath, tbvar, tbtok, tbexpr and their tests), Solitaire,
  TigerPaint, Commander, the DAF player, the Z-machine start, their tools and docs. 0.709's
  TigerWRITE line (MOOH_SYS+3) kept; its about box keeps "CoCo" for now (the longer "Color
  Computer" puts overlay A 9 bytes over its 768: theirs to fit).
- **VMLoadVLIR lets the VM Manager go when it fails and no handle is held** (a stock 64K without a
  swap file). TigerWRITE 0.045 asks for its overlays at start; the VM Manager (23 pages) then sat in
  the pool, the UI Library was let go for room (TigerWRITE's window drawn without its clock and
  close box) and the File Selector had 6 pages of the 7 it needs. Now: the window whole and
  file > open works.

## 0.709 (Kernal 0.993, TigerWRITE 0.042)

- **The system's memory in MOOH blocks.** At a cold start on a MOOH the Kernal copies its
  segments 2-6 into blocks $39-$3D and maps segments 1-6 to $38-$3D (hw.asm mo_on; include/hw.inc
  MOOH_SYS = $37: segment n in block $37 + n). Segment 0 stays the Color Computer's own RAM (the
  VDG's screen). A program's writes in its own map still reach the motherboard's RAM (the SAM),
  but the system no longer reads it there, so A programs now run on a MOOH as on a Color Computer 3
  (NitrOS-9 Level II for the MOOH works the same way). The places that put "the window's own
  block" back (fontx, mooh_xfer, the VM Manager, the disk cache, TigerWRITE's old window) use
  $37 + the segment; virtual memory has blocks 0-$37 (56, was 62).
- ARun again on any MMU; A Test's box 3 dots narrower; "Color Computer" in place of "CoCo" on
  the screen (A Test's box, Settings > Sound, the Clock's no-Prefs note, TigerWRITE's about box).
- Display's Green was lost on leaving a full-screen mode (v_gui compared with 2, Green is 1).
- tools/xrdev.py: screenshots without artifact colour (-ccr none; XRCCR for the composite look).

## 0.708 (Kernal 0.992)

- **A step 2, the loader (ARun, Maps routine 3).** An A program's file is a small ordinary
  starter (apps/astart.inc) followed by the image, assembled for $2000 (tools/mkaprog.py). The
  starter calls ARun with its own descriptor; ARun takes 7 VM pages (56K), reads the image in a
  sector at a time through the paging window, sets the map (ATask) and runs it until `fdb 0`,
  then gives the pages back. "A Test" (test disk) fills and checks $2400-$FDFF and draws a box by
  swi2: "every byte right" on a CoCo 3.
- **CoCo 3 only for now.** On a CoCo 2 with a MOOH the SAM still writes the CoCo's own RAM on every
  CPU write, whatever block the MOOH maps (XRoar's model, mooh.c/dragon.c), so a program's own map
  writes through to the system's RAM ($2000-$DFFF is the CoCo's own in task 0). ARun says so on a
  MOOH ("This program needs a CoCo 3."). The fix is planned: the system's task 0 in MOOH blocks.

## 0.707 (Kernal 0.991, unchanged)

- **The watchdog** (docs/separate-maps.md section 10; 2026-11-28). The 6809 cannot
  stop a program writing over the Kernal or the MMU's registers, so TIGER notices instead. The
  Drivers module puts it in at the end of every start-up, on every machine, after every patch
  (6309, Swap Windows): 3 pool pages at the pool's top (mm_newtop, below the drivers, so the pool
  stays in one piece), run first in the 60 Hz IRQ.
  - **The Kernal's code:** a 64-byte block is summed each tick, about 7 s for the whole round.
    It covers the 281 of 412 blocks that tools/mkwdmap.py finds are code only in every Kernal
    build (no data, nothing the Kernal writes to, past the jump table): about 18K of the 26K. A
    sum is kept for each four blocks; the first round records them and later rounds compare.
  - **On a MOOH or CoCo 3,** the system map's segments 4-7 (the Kernal's blocks) are checked every
    tick. At start-up the Kernal ($9800-$FEFF) is also copied into 4 blocks taken off the top.
  - **Something changed:** the MMU's registers are put back, then the watched code from the copy
    (a MOOH or CoCo 3), and the program is stopped (back to the deskTop, as CLEAR+BREAK does). On
    a stock 64K there is no copy: the program is stopped and the watchdog goes off.
  - Not while a disk driver waits for a sector (dk_live), so the floppy's timing is kept.
- Checked in XRoar: a byte of Kernal code ($9C50) poked from outside while the deskTop runs. On a
  MOOH it was put back within the round and the deskTop started again. On a stock 64K the deskTop
  started again. VM Test, with its upper-area and A-program tests, passes on a MOOH (twice in a
  session) and a stock 64K; the 720K floppy starts. `make tests` pass.
- Not yet: the box that names the program (the deskTop is simply back); the stock 64K's repair
  (from the .KERNAL file); the check before running (the loader and a build tool).

## 0.706 (Kernal 0.991)

- **Separate maps, option A, step 1: a program with a map of its own** (docs/separate-maps.md
  section 9; 2026-11-28). On a MOOH or CoCo 3 an A program runs in task 1 with only $0000-$1FFF
  shared (the direct page and r0-r15, the stack, the vectors, the screen); $2000-$FEFF, 56K, is
  its own: seven 8K blocks. The Kernal is not in its map at all.
  - **Calling the Kernal:** `swi2` / `fdb call` (the jump-table entry's address), as OS-9
    programs call theirs. The SWI2 and IRQ vectors go to 16 bytes of stubs at A_STUB ($0270, the
    same in every map; the process table is 14 entries now, was 16), which switch to task 0 and
    jump to the dispatcher (apps/vmatask.asm, in 8 pool pages). The dispatcher reads the call from
    the program's memory through the paging window and looks it up in a table. The table says
    which registers are pointers and to what: a string, a fixed size, or a count in an r register.
    The dispatcher copies those through its two 512-byte buffers, in and out. It then makes the
    call with the program's registers and returns CC, A, B, X and Y. Pointers below $2000 are
    used as they are. A call not in the table is refused (carry, X = $FF). `fdb 0` ends the
    program.
  - **Stage 1's calls:** FillRam, ClearRam, MoveData, PutString, FindFile, ReadLSN, WriteLSN,
    Rectangle, FrameRectangle, InvertRectangle, SetPattern, HorizontalLine, VerticalLine,
    PutChar, PutDecimal, UseSystemFont, GetRandom, SetDevice, OpenDisk. More are added as the
    table grows (step 2 with the loader).
  - **Interrupts:** an IRQ in the program runs the Kernal's handler in task 0 and returns to it.
    FIRQs are held while it runs.
  - New call **ATask** (jump table $9ADF): B = 0 set the map (X = the seven blocks), 1 run
    (X = the entry; returns the program's D when it ends), 2 out (also at EnterDeskTop).
- **"Maps", a new library:** UpperMap (0.704) and ATask live there, not in the VM Manager, so a
  stock 64K's VM Manager (in its pool) is smaller than 0.705's (4.6K). EnterDeskTop calls Maps'
  "out" when the B gate or the A stubs are in. To make room for its three stubs in the Kernal's
  high part, the Video, File Selector and Maps module descriptors moved to the low part (9 bytes
  free there now).
- VM Test's A test (MOOH/CoCo 3): seven VM pages as the map, a program copied to $2000 and run.
  It checks FillRam and MoveData on its own memory (including $C100, the Kernal's place in task
  0), the refusal of a call not in the table, interrupts going on (k_ticks), GetRandom, and the
  end. Passed on a MOOH, twice in one session (the stubs and gate out and in again). A stock 64K
  passes VM Test as before (the A and upper tests skipped). `make tests` pass.

## 0.705 (Kernal 0.990, unchanged)

- **The registry finished (first round)** (2026-11-28).
  - **In the System folder** ( to "should be in the System folder as it's very
    critical"): "TIGER Registry" is made in the system drive's System folder (its top folder only
    if it has no System). One made by 0.703-0.704 in the top folder is moved into System the first
    time it is used (its entry moved; the file and its keys stay).
  - **Protected:** its descriptor's owner-write bit is off (attributes $01, as on OS-9).
    DeleteFile, RenameFile and MoveFile (File Tools) refuse such a file with WR_PR_ON, so file >
    delete and the Trash cannot take it. The registry writes its own sectors by LSN.
  - **Kept current by the Settings panels:** IO_RSYNC (the I/O Library's routine 30) puts TIGER
    Prefs' settings, as the Kernal holds them, into the registry by name. It runs after each save
    in the Panels module (Input, Joystick, Display, Sound, Multi-Pak), Drives and Clock, and at
    every start (Start-up). The Memory page sets "Memory/Windows" (TIGER Prefs' byte 47). On a
    floppy system none of this runs (the I/O Library is not even read).
  - TIGER Prefs stays the start-up copy on the hard drive and the launch floppy. A launch floppy
    reads its own before the hard drive is there, so the panels keep writing both.
- tools/test_registry.py: the registry in System and protected, and 0.704's top-folder registry
  moved into System with its keys (with tools/testdata_iolib_0704.mod, the 0.704 library).
  tools/regdump.py finds it in System. XRoar (IDE, stock 64K): made in System, $01, the eight keys
  at start; the Memory page's OK adds Memory/Windows.

## 0.704 (Kernal 0.990)

- **Separate maps, first stage: the upper area** (docs/separate-maps.md, way B;
  2026-11-28). On a MOOH or CoCo 3 a program can now have 16K more
  (63 pages, $C000-$FEFF) in the second MMU map (task 1), where task 0 keeps the Kernal's high
  part. New call **UpperMap** (the VM Manager's 21st; jump table $9ADC): A = a VM handle, B = a
  page -> task 1's $C000-$DFFF is that page and $E000-$FEFF the next; X = the gate's ucall.
  Upper code is entered by `jsr [ucall]` / `fdb routine` and runs in task 1.
- **The gate** (apps/vmupper.asm), put in by the first UpperMap, in 5 pool pages (the same in
  both maps): the jump table's entries ($9810-$9ADE) patched to JSR it, its table of their
  targets; a call from task 0 goes straight on (the stack as before, so inline calls and the
  Toolkit's JSR entries work as ever); from task 1 the caller's return is kept on the gate's
  stack, task 0 for the call, task 1 again after (the CPU's flags kept). UICall and IOCall's
  inline byte is copied to a slot. The IRQ and FIRQ go through it too (task 0 for the handler,
  back to task 1 after). Each switch back to task 1 copies task 0's segments 0-5 (the window).
  Taken out at EnterDeskTop (md_unload_all calls vm_reset when the jump table shows the gate:
  2 bytes made in the high part by moving three module names to the low part).
- Decisions (defaults, to change if needed): the application only, not accessories;
  the gate only while a program uses it; no bad-pointer check. Rules for upper code: what the
  Kernal is given lies below $C000; no i_ calls, no far calls (SWI3); Kernal calls by JSR.
  Not yet: the CoCo 3's timer sound (INIT1's TINS) while the gate runs.
- VM Test's upper-area test (MOOH/CoCo 3): code copied into a VM page through the window, run
  at $C000: a word written and read back there, half a second with interrupts on (k_ticks
  moves), FillRam and IOCall IO_RGET from there. Passed on a MOOH; back to the deskTop cleanly
  after. Stock 64K unchanged (the test skipped). `make tests` pass.
- Found: the Kernal's random seed sticks at $D800 (its step maps $D800 to itself): to fix.
- Makefile: iolib.mod and vmmgr.mod rebuild when the files they include change.

## 0.703 (Kernal 0.989, unchanged)

- **The registry, first part** (2026-11-13; the Kernal list's item
  7). In the I/O Library (apps/iolreg.asm, include/iolib.inc), through IOCall: IO_RGET, IO_RSET,
  IO_RDEL, IO_RLIST, IO_RMAKE. Named keys, "Section/Key" (1-31 characters), values of 0-128
  bytes, in "TIGER Registry" (2K, one run of 8 sectors) in the top folder of a system drive that
  is not a floppy (hard drive, SD card, DriveWire, FujiNet). A floppy system has none (the calls
  say FILE_NOT_FOUND) and keeps TIGER Prefs. The calls read and write the file a sector at a time
  into the library's own buffers, so a program's open record file is never disturbed; the
  current drive is kept. No Kernal bytes: the I/O Library grows to 2.4K, plus 1K of buffers.
- **Start-up makes it and fills it** (apps/startup.asm rg_sync): on a hard drive system, the
  registry is made if missing, and TIGER Prefs' settings as the Kernal read them are copied in by
  name: System/Drives, Clock/Format, Input/Settings, Display/Settings, MultiPak/Slots,
  Sound/Device, Speech/Voice, UI/NoAsk. Until the panels save into the registry themselves
  (next), TIGER Prefs stays where those are set, so they are copied at every start (an unchanged
  key is not written: checked, a second start writes nothing to it).
- tools/test_registry.py (in `make tests`): the calls in sim6809 against the release's hard
  drive image (making it, set, get, the same value not written, another length, delete, list,
  the limits, full, the library read again). tools/regdump.py IMAGE lists a registry's keys.
  Booted in XRoar: IDE on a stock 64K and a MOOH (made, filled, the deskTop and Settings as
  before), the 720K floppy (no registry, nothing read).

## 0.702 (Kernal 0.989, unchanged)

- **The Memory page can make a swap file on a disk that has none** (2026-11-28). A drive with no .swap showed "no swap file" with no spinner, so nothing could be
  done there. Now it shows the spinner at 0K; a size picked and OK makes ".swap" in the disk's
  root (p_new: a descriptor and a header sector, "TIGERSWP" with 0 slots, as mkhdd.py's stub;
  the name in a free folder entry or one past the folder's size, the folder's size then 32
  more) and then sizes it as before.
- **A hard drive's swap file can be resized.** The resizer read the whole allocation map, at most
  512 bytes, so a 15MB hard drive (a 30-sector map) said "this kind of disk is not done yet".
  The map is now read a sector at a time (m_init, bit, m_flush), any disk up to 65535 sectors.
- The error box's first line is shorter ("Drive C: swap file unchanged:"); the longer one ran
  into the second line.
- Checked in XRoar (stock 64K and a MOOH, IDE): a 15MB image with no .swap, C: set to 32K, gives
  a 129-sector .swap, its map bits set, the header right; the 1024K swap on tigerhd.vhd made
  1056K. `make tests` pass.

## 0.701 (Kernal 0.989)

- **Ambient sound** (2026-11-21: the three kinds of sound, after Dungeons of
  Daggorath's heartbeat; the Kernal list item 7). SN_AMBIENT ($E4, the Sound Library): X = up to
  8 counts of 60ths, 0 after the last (X = 0: off). The Kernal keeps the pattern (util.asm
  am_set) and, in the 60 Hz interrupt (k_irq: am_tick after sl_tick), turns the single-bit
  sound ($FF22 bit 1) over each time a count runs out, round and round: each turn a click (a
  heartbeat, a tick, a slow pulse). Under everything on every machine: not the 6-bit DAC, so the
  joystick's reads do not clash (the software music turns interrupts off: it pauses
  meanwhile). The VDG's mode bits in $FF22 are kept. Stopped at EnterDeskTop (tk_unload).
- tools/test_ambient.py (in `make tests`): the turns at the pattern's counts, only bit 1
  changed, off leaves the bit low and no more turns, 8 counts with no 0 after them. Booted in
  XRoar (stock 64K: Music, a song; a MOOH: Say & Play): nothing else changed. Not heard yet: no
  program uses it (the applications', through SN_AMBIENT).

## 0.700 (Kernal 0.988, unchanged)

The Kernal list, item 7 (the small ones), begun.

- **File Copy gives back what it took when a copy stops part way** (the to-do: "map sectors
  already written back keep the sectors taken"). The map is read and written a sector at a
  time; a copy that crossed into the next map sector had written the earlier sector with the
  new file's sectors marked, then stopped (the disk full, a write error): those sectors stayed
  taken with no file. Now unalloc frees the copy's descriptor and its segments' sectors and
  writes the map back, on every error after the first sector is taken. Also: the segment count
  is cleared for each file (a folder's second file saw the first one's count).
- Checked in XRoar: a 720K disk in drive B with only sectors 2045-2050 free (across the map's
  two sectors), BACH.SNG (7 sectors) copied there: "the other disk is full", and the 6 sectors
  free again after (before: 3). A normal copy to the documents disk: the file there, the same
  bytes.
- Looked at and found fixed already: the Trash footer on a stock 64K ("1 file 1K in Trash"),
  and VM Test with no swap file ("No room: needs 48K of swap").

## 0.699 (Kernal 0.988)

- **Desk accessories for a MOOH or CoCo 3 only, any window size** (the Kernal list,
  item 3: svcheck's 3K limit). An accessory that writes "TM" in place of "TW" before its start
  (the same 6 bytes after: bottom, top, left, right) declares its window for a MOOH or CoCo 3:
  tools/svcheck.py reports it but never fails the build for it; LdDeskAcc keeps its window as
  for "TW" (the snapshot blocks keep what it covers, any size); on a stock CoCo 2 LdDeskAcc does
  not start it (INSUFF_SPACE: the deskTop says "too little memory").
- Checked in XRoar with Minesweeper built as "TM" (not shipped that way): a stock 64K says "This
  could not be opened: Minesweeper, too little memory"; a MOOH opens it as before.
- Programs (not accessories) already take the whole screen; one that needs a MOOH or CoCo 3
  can test mmuKind itself.

## 0.698 (Kernal 0.987, unchanged)

- **The software voice loads beside a desk accessory on a MOOH** (to-do: since 0.645 the Speech
  Library needed 52 pool pages in one run, its 38 and its 14 pages of working space). The module
  is now loaded alone (its header asks for no extra memory) and finds its working space when it
  speaks (apps/speech.asm sp_ws, sp_map, sp_unmap):
  - a MOOH or CoCo 3: an 8K page of virtual memory in a block (VMAlloc, VMBlock), kept while
    the module is (the tables made once), mapped into the paging window ($2000) only while it
    speaks, interrupts off, the window put back after;
  - a stock CoCo 2 (or no block): 13 pool pages taken for each SP_SAY and given back after (the
    tables made again each time): on 64K too the voice no longer needs one 52-page run.
- Found on the way: VMBlock's block 0 is a real block (moohB0 is 0 on a MOOH): a flag, not the
  block number, says one is held (the first try drew the voice's tables over the screen).
- tools/test_speech.py gives the module its pool pages (mm_alloc stubbed): the four phrases as
  before, sample for sample. Checked in XRoar on a MOOH: Say & Play opens (Speech loaded beside
  it and the deskTop), Say speaks with the working space in block 0 mapped at $2000, the window
  and the screen as they were after.

## 0.697 (Kernal 0.987)

The sliding text finished (to-do "Programs that need less memory", item 2's leftovers;
2026-11-22).

- **SWPack** (VM Manager export 18, jump table): neighbouring chunks that fit in one 8K page
  merged, the emptied pages back to the text's free ones; the text and the position unchanged.
- **SWLoad** (export 19): the open record file's current record (PointRecord's) put in at the
  position, the position past it, r1 = its length; read a sector at a time into the VM
  Manager's own buffer (sw_ld, 256 bytes more of its data), so a 7,000-byte page record loads
  into a program that has only a small buffer.
- **WriteRecord from a sliding text** (File Tools ww_sw): r7 = $FFFF means the r2 bytes come
  from the sliding text whose record is at r6, from its position on, a sector at a time through
  the program's 256-byte buffer at r5 (SWRead, a nested window-library call on a MOOH). Found on
  the way: SWRead may change r2-r4, and r2 is the record's length in its table: kept over it.
- **The sliding text takes no frames from the pool**: its reads and writes go a 256-byte piece
  at a time (sw_nf, vat_map). On a stock CoCo 2 with a hard drive's swap the text's two 8K
  pages had been copied into the pool as frames (64 pages), and File Tools then had no room
  for WriteRecord (INSUFF_SPACE).
- VM Test's sliding-text test (now run after the other tests' frames are let go): SWPack (2
  chunks for 12,000 bytes, the text the same), SWLoad of "VLIR Test"'s record 2 at the start,
  WriteRecord from the text (record 2 from position 300), loaded again at the end and checked,
  record 2 written back as it was. A failure shows the step (error = step x 256 + the error).
  Passed on a stock 64K CoCo 2 (IDE, swap) and a MOOH.

## 0.696 (Kernal 0.986)

- **SN_CLOSE lets the Sound Library go** (the applications' note, 2026-11-22: after a song
  Music's file box had the library's 32 pages still beside it, 82 of 85 pages on a stock CoCo 2
  with the IDE driver). IOCall $C3 with the library in pool pages runs its close, then frees
  the pages (files.asm ioc_c); the next Sound Library call reads it again. In its own block on a
  MOOH or CoCo 3 it stays (no pool cost there).
- tools/test_sndclose.py (in `make tests`): the close runs with tkIx 3 and A back as it
  returned, MD_H $FF and the 32 pages free after; SN_OPEN keeps it; in a block it is kept.
- Checked in XRoar, stock 64K, IDE: Music from the apps menu, BACH.SNG opened and played, OK:
  the Sound Library's MD_H $FF (let go); Music again: the box, the song read again.
## TigerBASIC: the new core, expressions (no change to the system, 2026-11-22)

- apps/tbexpr.asm: expressions over the stored tokens, QuickBASIC's precedence, numbers,
  strings, arrays, 24 functions; tools/test_tbexpr.py (in `make tests`) against a Python model.
- tbtok: a name's token carries its type in its top two bits. tbvar: st_assign copies (does
  not hand over) a temporary whose string is not in the heap (a literal in the program).

## TigerBASIC: the new core, stage 4 begun: the line store (no change to the system, 2026-11-21)

- apps/tbtok.asm: a typed line checked and stored as tokens, and listed back with one
  spacing; the names table; tools/mktbtok.py makes the keyword table (apps/tbtok_tab.inc).
  tools/test_tbtok.py (in `make tests`) against a Python model.
- tbfloat fixes: fp_val kept an exponent past 99 within 99 only for the first digits
  (1E-542 came out as 1E-30) and the power could wrap; fp_p10 returned its counter, not
  the error, on an overflow.
- The size budget follows the system's paging window (0.680): the resident part kept to
  58 pages, the rest as VLIR code records.

## TigerBASIC: the new core, stage 3 (no change to the system, 2026-11-21)

- **Strings and arrays** (apps/tbvar.asm, 819 bytes): a string heap with back-links and a
  one-pass garbage collector; assignment, join, part, compare; arrays by DIM or on first use,
  bounds checked. tools/test_tbvar.py: hundreds of random string operations in a small heap
  against a Python model, the heap walked after each, and the arrays' addresses and errors.
  tools/tbsim.py (the tests' shared runner) checks that every call keeps U.

## TigerBASIC: the new core, stage 2 (no change to the system, 2026-11-21)

- **The maths functions** (apps/tbmath.asm, 1,566 bytes): SQR, LOG, EXP, SIN, COS, TAN, ATN,
  ^ and RND, tested against mpmath (tools/test_tbmath.py); their polynomials and constants made
  by tools/mktbmath.py. Accuracy and speed in docs/tigerbasic-design.md, stage 2.
- **The design from geoBASIC's manual** (the copy, in the project), command by command,
  and **the editor after QuickBASIC's** (2026-11-21): docs/tigerbasic-design.md,
  "Where it stands against geoBASIC" and section 3a. To confirm: TIGER's own
  screen coordinates, the usual string order, all of a name's letters counting, SUB/FUNCTION.
- fp_neg clears the carry (COM sets it: a caller took it for an error).

## TigerBASIC: the new core, stage 1 (no change to the system, 2026-11-21)

- **The design** (docs/tigerbasic-design.md; 2026-11-21, the agreed core rather
  than growing the integer-only first interpreter): geoBASIC's syntax and the gap list against
  its 128 keywords, Microsoft's 5-byte floating point, typed variables with long names,
  255-character strings, a compiled byte code, PROC procedures, a resident runner with
  overlays to fit a MOOH's 53 pages, the program in virtual memory; seven stages.
- **Stage 1, the numbers:** apps/tbfloat.asm (1,975 bytes): add, subtract, multiply, divide,
  compare, integer conversions, INT, decimal text in and out; tools/test_tbfloat.py checks
  them against exact fractions (about 2,000 checks a run, in `make tests`).

## Applications: the imported programs brought in (no change to the system, 2026-11-21)

- **The imported programs (imported 2026-11-21) in the tree:** apps/tigerbasic.asm,
  solitaire.asm, commander.asm, tigerpaint.asm (was geopaint.asm), zmachine.asm, dafplayer.asm,
  tools/mkdaf.py, tools/gb2tbas.py; an in-house test disk only, `make
  build/coco2/tigerapps.dsk` (not in the release; the Zork story files from stories/, kept out
  of git). Checked in XRoar (CoCo 2, 64K, the 720K set): all six start from the deskTop;
  TigerBASIC LISTs and RUNs its demo; Zork I plays; Commander copies a file (the disk checked
  after: every sector in the map, none twice, the data the same); DAF Player plays.
- Fixes in them: **DAF Player** - its title ran on past its name into the bytes after (the
  module name is high-bit ended; UI_WIN wants a 0); the button labels were read through X after
  FrameRectangle had changed it and drawn as a line of junk across the screen; Space stopped the
  song it started (the engine saw the key still down): it now waits for the key or button to be
  let go. **Zork** - its own MOOH preload is off: it took blocks by lowering moohN behind the
  memory manager (rule 13: through the calls); the Disk Cache keeps the sectors on a MOOH.
  **GeoPaint is TigerPAINT** (TIGER's names, not GEOS's), its menu widened for the name.
- Not fixed (in the to-do list): on a MOOH a program gets 61 pages (0.680), so
  TigerBASIC (66) and Zork (85, the whole 64K pool) do not start there; the apps and geos menus
  stop at 8 entries (DAF Player is not listed beside the others); TigerPAINT saves the whole
  screen (its palette and menu bar too) and "Save Wallpaper" writes no sample, and Display
  cannot list such files yet; DAF Player plays through its own DAC/Orchestra-90 code, not the
  Sound Library, and reads the keyboard matrix itself (a Dragon's differs); Commander and Zork
  copy and save through ReadLSN/WriteLSN and the map themselves, not the I/O Library; Zork reads
  only a story's first 9 segments (its 85 pages leave no room for the whole descriptor).

## 0.695 (Kernal 0.985)

The booted hard drive image is drive C (2026-11-22,
after asking whether floppy images can still be used).

- **Started from the .vhd on the CoCo SDC, the image is drive C**, the hard drive, as when a
  launch floppy starts TIGER: its swap file is the one used, it is the system drive, and the
  Memory page's hard drive choices apply. A and B are floppy letters with no disk (this Kernal
  has no floppy driver).
- **A floppy image in the SDC's drive 1 is drive D** (a drive of kind "CoCo SDC image" in
  Settings > Drives): read by sector number, its swap file (if any) not used.
- How: the SDC boot driver's DV_FLAGS say DVF_HDA (include/drvif.inc); Drivers (dr_hda) makes
  drive A kind 4 (a hard drive image on the boot driver), so the letters put it at C; once the
  drivers are loaded (read from the image while it is still A) it sets DVF_MOVED, and the driver
  serves the kind-4 drive from then on (dk_init clears it at every start). A kind-4 drive in
  TIGER Prefs from an earlier save is the same image: dropped first.
- Checked in XRoar (the SDC build): the deskTop with A, B and C; C opened (USER, 1400K free);
  with a 156K documents image in the SDC's drive 1, D opened (System, USER, 112K free); swOnly
  and sysDrv 2, the swap pool's entry C's (256K), D's 32K swap file not used. The IDE launch disk
  and the SDC launch disk (C the SDC's drive 1) as before. `make tests` pass.

## 0.694 (Kernal 0.985)

The hard drive image boots from the CoCo SDC (2026-11-22).

- **tiger-0NNN-15mb-harddrive.vhd starts TIGER with no floppy**: on the SD card, mounted in the
  SDC's drive 0, then `DOS`. SDC-DOS reads track 34 of drive 0; an image that is not a floppy's
  size is a hard drive to the SDC, its sectors in order (18 a track, one side), so track 34 is
  LSN 612. The start-up track is there, reserved in the bitmap as on a floppy, and the Kernal is
  `.KERNAL` in the root (tools/mkhdd.py --boot --kernal).
- **The loader on that track** (boot/boot.asm -DSDCBOOT, build/bootsdc.bin) reads every other
  sector by its LSN in the SDC's command mode, not through Disk BASIC's DSKCON, so the image's
  size and layout do not matter.
- **The Kernal's boot driver is the SDC's** (drivers/sdc.asm -DSDCBOOT, build/kernalsdc.img):
  drive A is the SDC's drive 0, the image TIGER started from. There is no floppy driver in this
  Kernal, so another drive left on the boot driver has no disk. A second image can still be
  added as a drive of kind "CoCo SDC image" (the SDC's drive 1, the SDC file in System/Drivers).
- **The image's own TIGER Prefs have one drive** (A). Launched from a floppy (IDE, DriveWire,
  the SDC launch disk, the MOOH's SD card), the launch disk's drives are kept as before, so
  those ways are unchanged (checked: the IDE launch disk shows A, B and C).
- The start-up track is also written at LSN 1224 (track 34 of a double-sided image), since
  XRoar's CoCo SDC lays any large .dsk out with two sides; 18 more sectors reserved.
- tools/mkdsk.py: boot_track(), the track and the Kernal's descriptor, shared with mkhdd.py.
- Checked in XRoar (the SDC build, `tigersdc2.dsk`, the 2MB copy, in drive 0 and `DOS`): TIGER
  BOOT, the Clock and colour questions, the deskTop with A: HARD DISK, its USER folder (1400K
  free), Notepad Notes opened. Not yet on a real SDC: SDC-DOS's own DOS command is expected to
  read LSN 612 (OS-9 hard drive images boot from it there).

## 0.693 (Kernal 0.985)

The pool kept in one piece (the applications' note: Music's file box; 2026-11-22).

- **The Sound Library in a block of its own (D) on a MOOH or CoCo 3**: start-up takes a fourth
  window-library block when 10 or more are left (fontx.asm fx_init); sn_desc's MD_N $E1 (bits 6
  and 5: block D). It is exactly 8K with the synth's tables, so block A (with File Tools) never
  held it and it went to the pool (32 of 64 pages). Now no pool pages: Music, its file box and a
  song take 33. Tested: a song played from block D (sn_desc $E3, the block's 8,192 bytes used).
- **Desk accessories at the pool's top** (files.asm mm_newtop, used by LdDeskAcc's lda_new): the
  highest free run, below the drivers; the deskTop stays at the bottom, so what the accessory
  loads (the Sound Library, the File Selector, the UI Library) finds the room between them in one
  piece (Music loaded above the deskTop split it: 10 + 11 free, the UI Library's 15 fitted
  neither).
- **Drivers: Swap Windows' 6 pages held below the drivers, not above** (drivers.asm dr_sx,
  dr_sxr): unused (Memory choice 0) they join the pool; above the IDE driver they were a 6-page
  hole at the top on every stock 64K with a hard drive. With choice 1 or 2 Swap Windows lands in
  them (tested: just below the IDE driver).
- Found: 0.692's File Selector message made it 11 pages (was 10): on a MOOH Music + the Sound
  Library + it came to 65 of 64 pages, and the box was empty with no message (the File Selector
  itself not loaded). Answered by the Sound Library's block.
- Checked in XRoar: stock 64K, the system's Music (SN_OPEN first): the file box lists BACH.SNG
  and the song loads (the pool packed, 2 pages free); the MOOH: the same, a song plays; Say &
  Play on both; Memory choice 2 (Swap Windows); the applications' new Music (tiger-music-
  fix2.dsk's) on stock and MOOH. `make tests`: all passed.

## 0.692 (Kernal 0.984, unchanged)

- **The File Selector says when it has no room for its list** (2026-11-22: Music's
  file box did not work). It draws its path line and list through the UI Library (15 pool
  pages); on a stock 64K with Music (22), the Sound Library (32, SN_OPEN before the box) and the
  File Selector (10) beside the IDE driver, 8 were left, and the box came up empty (Open then
  "not a DeskMate song"). Now "Not enough memory / for the list." in the list's place (fsel.asm
  f_nomem). Music's own fix (the file box before SN_OPEN; SN_CLOSE around a new pick) is the
  applications'. Checked in XRoar on a stock
  64K (the message) and a MOOH (the list, as before).
- The Sound Library measured for loading only its driver: the manager 3,040 bytes, note tables
  336, the DAC synth 1,971 + its 1,519 of tables, the Speech/Sound Cartridge 721, the Games
  Master 305, the CoCo 3's 279: 32 pages now; 27 with the DAC synth alone, about 16 with a
  cartridge alone (no synth tables). Left open (TODO).

## 0.691 (Kernal 0.984, unchanged)

- **A program gets 64 pages on a MOOH or CoCo 3, was 61** (the Kernal list, item 2). The
  hard drive's driver (IDE 520 bytes; the SDC, the MOOH's SD card and DriveWire fit too) no
  longer sits in the pool's top 3 pages: the Drivers module copies the first loaded driver of 3
  pages or less down to $1D00-$1FFF (apps/drivers.asm dr_low, after start-up's drives are set),
  points dv_tab at it there, lets its pool pages go and keeps its descriptor ($FE). The save-
  under area there below the paging window ends at $1D00 instead of $2000 (its three limits
  patched, as mw_init does; Drivers' ksyms: svp_1, svp_2, sv_pool, sv_nbk): only with the four
  snapshot blocks (a MOOH of 128K+ free blocks), which take the larger saves. Drivers are
  position-independent and their table is their entry, so nothing in them changes. A stock 64K:
  unchanged.
- VM Test -DBIG takes its pages from BIGPG (54 by default). Checked in XRoar: VM Test built as a
  63-page program (it would not load with 61) on a MOOH: the VLIR load, far calls, the sliding
  text, every byte right, reading the hard drive through the moved driver; the pool's 64 pages
  free at the deskTop but for it. The MOOH's apps menu and All programs...; a stock 64K (the
  drive window, the geos menu, Say & Play). `make tests`: all passed.

## 0.690 (Kernal 0.984)

- **Room in the Kernal** (2026-11-22): the high part had 11 bytes
  left before the boot floppy driver after 0.688-0.689. icon.asm (DoIcons, 294 bytes) moved down
  to the low part, after autostart.asm. Now: high part 305 bytes free before the floppy driver
  (DriveWire's Kernal 640, Becker's 789, the Dragon's floppy 334), low part 83, the memory
  manager's area still 0 (SwapScan and VMInfo could move to the VM Manager if it needs room).
  Checked: every Kernal image builds; `make tests` all passed; XRoar on a stock 64K (the drive
  window, the geos menu, Say & Play) and on a MOOH (the apps menu, All programs...).

## 0.689 (Kernal 0.983)

**The sliding text: programs that need less memory** (2026-11-22 Sliding" memory windows taken care of so that programs dont need so much ram").

- Four new calls in the VM Manager (exports 14-17, Kernal stubs k_SWOpen..k_SWDelete, TIGER
  jump table SWOpen, SWRead, SWInsert, SWDelete; vm_desc 18 routines): a program's data - a
  document, a BASIC program's text, a story file - kept in a VM handle's 8K pages, the program
  holding only what it reads into a small buffer of its own. The data is chunks, one page each
  (0-8K used), in the order of a table in the program's record; an insert shifts only its
  chunk's bytes (256 at a time through the VM Manager's own buffer), a full chunk split into a
  free page (or a new chunk before it at its start); a delete likewise, an emptied chunk's page
  freed. Positions and the length are 24-bit (up to 64 pages: 512K). On a MOOH or CoCo 3 the
  pages are blocks (the VM Manager in its own block C, 0.688: no pool pages); on a stock 64K,
  swap. The program's stream register v1 is borrowed inside each call and put back.
- The record (X): SW_H 0 the handle, SW_NP 1 pages, SW_NC 2 chunks, SW_POS 3-5 the position,
  SW_LEN 6-8 the length, SW_TAB 9 (3 bytes a page). SWOpen X, A = pages; SWRead X, r0, r1
  (copied out, r1 = what was past the end); SWInsert X, r0, r1; SWDelete X, r1. Carry set, X =
  the error (INSUFF_SPACE: no page free). Notes in apps/vmmgr.asm.
- The VM Manager: 4,258 bytes + 777 of its own memory (5.0K of block C; a stock 64K loads 20
  pool pages when a program uses VM).
- VM Test: the sliding text tested (12,000 bytes appended past a page, 600 put in at 4,000 and
  taken out, 300 at the start and out, all read back and checked each time, the length): every
  byte right on a MOOH (as a 54-page program, and normal) and on a stock 64K (swap).
- The 156K test disk (`make tests`' floppy image, not released; no swap file, so no VM) is
  built without the VM Manager: it no longer fitted. `make tests`: all passed.

## 0.688 (Kernal 0.982)

In-memory VLIR beside a big program (the applications' note: on a MOOH TigerWRITE's 50 pages and the IDE driver's 3 left 8 of 61, and every far call,
VMLoadVLIR and the stream registers needed the VM Manager's 12 pool pages). 2026-11-22 and "give the block library its own 8k block".

- **The VM Manager in a block of its own (C)** on a MOOH or CoCo 3: start-up takes a third
  window-library block when 9 or more are left (kernal/fontx.asm fx_init; wl_used 3 words);
  vm_desc's MD_N is $A0+14 (bit 5: block C; the routine count masks are $1F now). It costs
  programs no pool pages, so it is there beside any program. A stock 64K: unchanged (the pool).
  (Block B was not enough: the UI Library and the deskTop's File Manager stay there until
  EnterDeskTop, 5,989 bytes; block A with File Tools and the Font Library is 52 bytes short.)
- **Far calls answered by the Kernal:** fc_map/fc_unmap (start.asm) look the page up in the VM
  Manager's own tables (VM_OBJ, VM_PT: fixed RAM) first (fc_blk): a page in a MOOH/CoCo 3 block
  needs no VM Manager at all. Anything else (a RAM frame, swap) still goes to VMBlock/VMMap.
- **md_go through the window's gate:** a module with several routines (the VM Manager) in a
  block is called through wl_go with a one-routine stand-in descriptor (md_wd); vm_reset has a
  stub (k_vmrst) in place of the raw vector md_unload_all jumped through.
- **Fix: a module's first call lost the caller's r0-r15** (md_go now keeps them over md_load,
  as the Toolkit's gate does): VMLoadVLIR's r1 (its length table) was overwritten when it was
  the first VM call, and the lengths went astray.
- **VMLoadVLIR copies a record into its block a sector at a time** (vmmgr.asm vl_blk: the
  Kernal's vr_ent/vr_map for its sectors, read into diskBlkBuf, vm_piece_mx into the block),
  never mapping the block over the VM Manager in the window. vm_piece_mx also passes over the
  window segment holding the caller's bytes.
- VM Test with -DBIG (54 pages: 7 left on a MOOH with the IDE driver) runs the VLIR test alone,
  record 2 through the stream registers: every byte right. The full VM Test right on the MOOH
  and on a stock 64K (frames, swap). `make tests`: all passed.

## 0.687 (Kernal 0.981)

The fixes list (2026-11-21).

- **ENTER and BREAK/ESC on OK and Cancel.** Already so in the Kernal's dialog boxes (RETURN:
  OK/Open; BREAK, ESC: Cancel/No), the panels, the Memory page, Clock and Drives. New: a box
  with OK only closes on BREAK or ESC too (kernal/dlgbox.asm dbk_tab: 2 bytes, Kernal 0.981);
  ESC beside BREAK in Calculator, Minesweeper and Drives.
- **The Memory page's Windows heading reads "GUI Refresh Memory"** (swapset.asm s_keep).
- **Notepad's typing kept on close.** Opened with another folder current (the apps menu with no
  USER window), "Notepad Notes" was not found and the text typed was dropped. It is now looked
  for in USER on the same drive, the current folder put back after (notepad.asm n_user).
- **Display's wallpaper samples follow the colour answer:** with "Red" each sample row is
  shifted a dot right, as the desk's wallpaper has been since 0.658 (panel.inc pi_draw).
- **Display's < > pass wallpapers the disk does not carry** (panel.inc pi_has): no more empty
  frames for the 360K's missing pictures.
- **The wallpaper before the start-up clock:** Start-up reads "Wallpaper n" (24 sectors of raw
  screen) straight onto the screen before the Clock panel (startup.asm kc_paper); the colour
  question comes later, so it is drawn unshifted and the deskTop paints it again.
- **Copying a folder copies its whole tree** (filecopy.asm fc_fold): a walk by position, a stack
  of (source folder, destination folder, entry number), 8 levels, no names kept; a folder made
  at the destination and gone into, a file copied with copy1. A destination with no room for a
  folder now says "the other disk is full".
- **An accessory opened for a document** (its class an accessory's: Notepad Notes) on the
  document's drive is run by the deskTop after the File Manager is let go, as one opened itself
  (0.667): the room the Speech Library needs (fm/open.asm ao_fnd).
- Left on the list: the right-port pointer during cartridge sound (the choice: frozen
  and clean, or live with a 60 Hz tick); checkbox selection and copying several files (a UI
  Library feature; the deskTop has 6 bytes spare: room first); the 64K Trash footer
  ("1 files5K", not seen again here); VM Test's missing message on the 720K disk.
- Checked in XRoar (stock 64K, IDE): the wallpaper behind the Clock panel; Notepad from the apps
  menu, typed, closed with BREAK, opened again: the text there; USER/Docs/Old/Older with a file
  at each level dragged onto drive A (a 720K launch disk, written back): the whole tree, the
  files' contents right. MOOH: the apps menu and All programs.... `make tests`: all passed.

## 0.686 (Kernal 0.980, unchanged)

- **Memory stage 3: the disk cache choice** (the Memory page's choice 1, "On the hard drive, and
  use the memory to speed up the disk"; the order of 2026-11-21). On a stock CoCo 2 (no MOOH/CoCo 3 RAM) Swap Windows
  keeps the save-under area's 8 freed pages ($2000-$27FF) instead of giving them to the pool,
  and with the Kernal's own 3-sector cache's room (DC_DATA, unused while this runs) makes an
  **11-sector (2.75K) sector cache** of them, behind the Kernal's xc_ hook as the MOOH's Disk
  Cache is (xc_desc init/get/put/forget, xc_on; rrl_c goes straight to it). Tags: the drive
  and LSN; a full cache drops the oldest (round robin); WriteLSN's sectors kept; another disk
  or WriteTrack: the drive forgotten. Choice 2 is as before (the 8 pages to programs).
  - The cache code lives in Swap Windows' resident part (apps/swapwin.asm rc_*; RC_K, the
    pages it keeps, a build constant: 8): its resident part is 5 pages, so the Drivers
    module's room for it at the top (SWW_PG) is 6 pages.
  - tools/mkswsu.py: K_XCDESC and K_XCON (xc_desc, xc_on) added to the labels it exports.
  - The Memory page's Details: choice 1's disk cache "11 sectors (2.75K)"; program room +8 for
    choice 2 only.
  - What it costs: with choice 1 the deskTop leaves 1 page of the pool free, so a window's or
    the menus' save-under goes to the swap file (a little slower to open than choice 2; seen
    in XRoar: the drive window about 10 s after the double-click on a stock 64K, against a
    few seconds), and closing an accessory restores the window from the swap file.
- **Fix (0.685):** the deskTop was 35 bytes over its 52 pages (53 of 53 when built) on a stock
  64K with a hard drive: its window frames and clock were not drawn and accessories did not
  open. Two unused strings out and the apps menu's tables sized for its 7 programs (the 8th
  item is All programs...): 52 pages, 6 bytes spare.
- **Fix (0.685):** the 156K disk did not build (`make tests` stopped): the Programs launcher
  left no sector for .Trash. Programs is left off the 156K disk (5 sectors free, it needs 6);
  apps > All programs... there says it is not on the disk.
- Checked in XRoar (stock 64K, the IDE launch disk and hard drive, Memory choice 1): the cache
  on (xc_on, its routines in Swap Windows), the 8 pages kept out of the pool, sectors in its
  slots; the geos menu, Say & Play opened and closed, the apps menu, TigerWRITE started.
  Choices 0 and 2 the same as before. MOOH: the apps menu and All programs... as in 0.685.
  `make tests`: all passed.

## 0.685 (Kernal 0.980, unchanged)

- **The Programs launcher: the start menu** (2026-11-21; "the apps menu was a
  precursor to the start menu").
  - **apps > All programs...** (always the last item; the menu keeps the first 7 programs as
    before) runs **Programs** (apps/programs.asm), a SYSTEM accessory: the system drive's
    Applications folder read, its programs and accessories first, then each folder in it
    under its name as a heading (the list's folder mark), as KDE's menu shows categories
    (Applications/Games); each group sorted by name; 160 entries, 16 folders at most; a
    scrolling list in a window within the 3K save-under area (every machine).
  - A click selects, a click on the selected one opens it: its name and kind handed back
    through utilName/daReply, the deskTop runs it when the window closes (dt_run_acc, as
    Disk Utilities' tools); one in a folder: that folder left current, so the deskTop's
    FindFile finds it there.
  - The deskTop: 53 of its 53 pages after this (the next deskTop change needs room first).
- tools/mkdsk.py: TIGER_TEST_APPDIR="Folder:Name,Name" (a test build only) puts those programs
  in a folder of Applications.
- Checked in XRoar (stock 64K, the IDE launch disk and hard drive): the menu's 7 + All
  programs...; the list sorted (Tora, past the menu's 7, in it); Tora and TigerWRITE opened
  from it; with Minesweeper and Tora in Applications/Games: the Games heading, Minesweeper
  opened from it. `make tests`: 14 of 14.

## 0.684 (Kernal 0.980)

- **In-memory VLIR (the paging window, stage 4; 2026-11-21).** Two new VM Manager calls (Kernal stubs after VMPage; jump-table entries at the end
  of TIGER's table, so no older address moves):
  - **VMLoadVLIR**: r0 = a VLIR file, r1 = a table for the records' lengths (2 bytes each, 0:
    none) -> A = a handle, B = its pages; page i holds record i (up to 8K), each read once:
    straight into its block through the paging window on a MOOH or CoCo 3, else through a RAM
    frame into its swap slot (a stock CoCo 2 with a hard drive's swap). Code records are then
    called with the far call (`swi3 / fcb record / fdb offset`, vmCode = the handle), data
    records read through the window or stream registers.
  - **VMBlock**: A = handle, B = page -> A = the block holding it (one given if it had none);
    carry set when it is in a RAM frame or a swap file.
  - **The far calls map a page held in a block straight into the paging window** (fc_map,
    fc_unmap in the Kernal's low part; fc_swi3, fc_ret, fc_back call them): no 8K RAM frame
    needed beside a big program. Code there may call the window libraries (wl_go, the fonts,
    the save-under and mooh_xfer all put the window back as they found it).
- VM Test gains the case: "VLIR Test" (tools/mkvlirt.py, on the test disk only): record 0 far-
  calls record 1 (A 40 -> 45), the lengths 8, 4, 300, record 2's bytes. Passed in XRoar on the
  MOOH (direct) and on a stock 64K with the hard drive's swap (frames). `make tests`: 14 of 14.

## 0.683 (Kernal 0.979)

- **The disk cache and the system font out of the pool (the paging window, stage 3).** On a
  MOOH or CoCo 3 a program now gets **$4000-$7FFF less the boot drive's driver: 61 pages with
  the IDE driver** (0.680: 55; 0.679: 53).
  - **The extended-RAM disk cache** (the Disk Cache module, 606 bytes) is copied, once loaded,
    into the Kernal's own 3-sector cache's room (DC_DATA, $9200-$94FF): it is position-
    independent and never let go; its four routines' addresses move with it, its pool pages go
    back (xc_start). While it runs, sector reads go straight to it (rrl_c), the small cache
    unused. The 0.680 change that loaded it at the pool's top beside the drivers is taken out.
  - **The system font** lives in the fonts' block 0 above the Font Library's fonts (GX_TOP,
    $1D00; that room was kept for the font's copies before 0.680), seen at $3D00 through the
    window: read there by sf_load (block 0 mapped as win3 meanwhile), made current by
    UseSystemFont through fx_load as any font in a block; t_index's check for the system
    font's extra characters (127-132) compares with a variable (sf_ix). Its 3 pages at
    $7D00-$7FFF go to the pool (the memory manager's end constants, labelled mme_1-3, changed
    by sf_inblk from fx_init). A stock CoCo 2, or a MOOH with no font block: as before.
- Checked in XRoar: the MOOH with the IDE launch disk and hard drive (the pool $40-$7F, the
  deskTop $40-$73, the IDE driver $7D-$7F; the desk, the clock, the geos menu, System Info all
  in the system font from its block; the hard drive window read through the moved cache); a
  stock 64K (the font at $7D00, its pages out of the pool; Say & Play). `make tests`: 14 of 14.

## 0.682 (Kernal 0.978)

- **Several back-copies, any size (the paging window, stage 2; 2026-11-21).** On a MOOH or CoCo 3 with 16 or more free blocks, 4 blocks are kept
  for snapshots (one before): a window, box or menu bigger than the 1K area takes the next free
  one (the whole screen copied there through the window), so four can be open one over another,
  each up to the whole screen. They come and go as the save-under stack does: `sv_xon` is how
  many are in use, the next takes block `sv_blk` + `sv_xon`, an entry keeps its block's index
  in its kind byte's bits 2-4 (Swap Windows' disk entries keep 0 there: no format change).
  A fifth falls back as before (pool pages, else redrawn).
- `db_fits`: a dialog box bigger than 3K is allowed whenever a snapshot block is free (the
  build's 3K rule stays for a stock CoCo 2 on floppies, where the program must redraw).
- tools/test_snap.py (in `make tests`): sim6809 with a MOOH: the start-up (mw_init, sv_init: 4
  blocks), four windows pushed over a changing screen (each a snapshot, indices 0-3), a fifth
  (no block: split into the pool), then all put back: each area exactly as it was, none in use
  at the end, the window's register back. tools/mkswsu.py follows sv_drop1's `dec sv_xon`.
- Checked in XRoar: the MOOH (Settings over a hard drive window, then a panel); a stock 64K
  with Swap Windows (choice 2) and without: the geos menu, Say & Play over a hard drive window,
  closed (the deskTop read back in after the accessory, as ever).

## 0.681 (Kernal 0.977)

- **LdApplic lets the UI Library go before giving up** (the applications' fix, merged: the
  user, 2026-11-21). Finding no room for a program, LdApplic
  let only the resident deskTop go; the UI Library (15 pages, loaded high) stayed and split
  the pool, so on a stock 64K TigerBASIC (66 pages) never started and the deskTop came back
  with no message. Now the UI Library goes first, as for a module (it never calls the program;
  it is read again when next used), then the deskTop if need be. 14 bytes in the high part:
  170 bytes left after the 720K floppy driver.
- Checked in XRoar, a stock 64K with the IDE launch disk and a test hard drive carrying the
  applications' TigerBASIC (Makefile TESTAPPS, for one-off test builds of the 720K disk):
  the hard drive's window open (the UI Library in), TigerBASIC from the apps menu starts; on
  0.680 it did not. `make tests`: 13 of 13.

## 0.680 (Kernal 0.976)

- **The paging window (stage 1)** (2026-11-21, "start with the 8k page memory and a 8k buffer before everything"). On a MOOH or a
  CoCo 3, $2000-$3FFF is now a dedicated 8K window (include/hw.inc `WIN_SEG`, `WIN_ADDR`,
  `WIN_TR`), never the pool's: the window libraries, the fonts' blocks, the save-under
  snapshot, the VM Manager's and the disk cache's blocks are all seen through it. The old
  library window at $6000-$7CFF, taken from the pool while libraries were loaded, is gone.
  - **mw_init** (kernal/start.asm, at start-up before the save-under area and the pool are
    set up): the pool starts at $4000 and the save-under area ends at $2000 (1K for menus and
    small boxes; bigger ones to the snapshot block through the window). It changes the
    memory manager's and the save-under code's constants in place (labelled `mmp_1`-`mmp_4`,
    `svp_1`-`svp_3`). A stock CoCo 2: nothing changes.
  - **Programs on a MOOH: $4000-$7CFF, one run of 61 pages** (was 53, split by the window).
    With an IDE driver and the disk cache at its top, 55 for a program, 52 the deskTop.
  - **The window libraries get their whole 8K block** (was 7.25K): no pool pages taken under
    the window, no copy of the system font kept in each block (wl_reserve, wl_font,
    wl_release smaller; the Kernal's high part 74 bytes freer: 184 after the 720K floppy
    driver, was 110).
  - **The disk cache module loads beside the drivers** at the pool's top (apps/drivers.asm
    drm_z), not above Start-up: Start-up's pages left a hole under it and the deskTop (52
    pages) found no run long enough.
  - Swap Windows stands aside on a MOOH or CoCo 3 (the window's blocks keep the pictures, and
    its pages are no longer kept at the pool's top there).
- Checked in XRoar: the MOOH with the IDE launch disk and the 15MB hard drive (the pool from
  $40, the deskTop $40-$73, the IDE driver and the disk cache at the top; the geos menu; Say &
  Play and its tune; a hard drive window with the File Manager in block B and the menu over
  it); the stock 64K (the pool from $28 as before; Say & Play). `make tests`: 13 of 13.

## 0.679 (Kernal 0.975, unchanged)

- **The software sound's new default: three voices and a noise, each its own wave** (
  2026-11-21, in place of the
  DAF wavetable engine; a mock-up heard first: "that sounds great!"). In the Sound Library's
  drivers for the CoCo's DAC and the Orchestra-90 (apps/snd_soft.asm):
  - **SN_VOICE** (IOCall $E1; include/soundlib.inc): A = voice, B = the setting, X = its value:
    the wave (pulse, sawtooth, triangle), the pulse's width (1-255 of 256), its sweep each 60th
    (pulse width modulation, turning back at 16 and 240), the envelope ($ADSR, a nibble each),
    the volume (0-15). Voice 3 is a pitched noise, played with SN_NOTE on voice 3. A device that
    has it says SNF_SYNTH (and SNF_NOISE) in SN_OPEN's B.
  - **The synth loop:** 187 cycles a sample on the DAC (4785 a second on a CoCo 2), 196 on the
    Orchestra-90 (voice 0 left, 1 right, 2 and the noise both). No branch in it: the pulse is
    the borrow of the phase's top byte less its width; the sawtooth and triangle are tables of
    32 steps at 16 levels (made when the device opens); the noise reads random bytes at its
    phase plus an offset changed each 60th. A voice's wave is a 10-byte piece of code copied
    into the loop. The envelopes and sweeps move on every 60th.
  - **Programs that never call SN_VOICE sound exactly as before:** the old 101-cycle square loop
    (8860 a second) is kept and picked for them. SN_OPEN sets every voice back to that square.
  - The loops' state is now in the library's own direct page (the page after the module) and
    its tables after that (the module's data memory: the library, page and tables just fill its
    8K window); the Kernal's direct page is put back while each 60th's work (sm_tick) runs.
  - A CoCo 3's own sound (its background driver) stays the three squares for now.
- **tools/test_synth.py** (in `make tests`): the Sound Library run in sim6809: the square loop
  (101 cycles, its pitch); the synth on the DAC (187) and the Orchestra-90 (196); a sawtooth, a
  triangle and a pulse 64 wide at A3 (pitch within 0.4%, their shapes, the pulse on a quarter
  of the time); the sweep; the noise; an envelope rising, held and released; the phase kept
  across each 60th's pause. `--wav FILE` plays a tune through the library's own code.
- Checked in XRoar (the 156K IDE launch disk and the 15MB hard drive): Say & Play's tune through
  the square loop as before.

## 0.678 (Kernal 0.975)

- **RS-DOS out of the Kernal** (2026-11-21; "OS-9 do not have a RS-DOS driver at all so it
  fits"). The Kernal reads TIGER (RBF) disks only: OpenDisk refuses any other with INCOMPATIBLE,
  leaving the drive set up for RS-DOS's geometry (35 x 18, one side, double step in an 80-track
  drive) and rs_fs set, so a program can still read its sectors. rsdos.asm and every RS-DOS
  branch in FindFile, GetDirEntry, CalcBlksFree, WriteLSN, OpenDisk and File Tools are gone:
  the Kernal's low part has 768 bytes free (was 254).
- **RS-DOS Disk** (apps/rsdos.asm, in System), a desk accessory: reads an RS-DOS disk's
  allocation table and directory with ReadLSN alone, lists its files, and for the one selected
  says its type (BASIC program, data, machine language, text; ASCII or not) and size. A click on
  the drive letter reads the next drive. Read only, as RS-DOS support always was.
- **Disk Utilities has a fifth tool, RS-DOS** (its icon: a floppy and a file list); the box is
  wider for it.
- **The deskTop offers it:** a drive holding an RS-DOS disk, clicked, asks "Drive B holds an
  RS-DOS disk. Show its files (RS-DOS Disk)?"; Yes opens RS-DOS Disk on that drive, and the
  deskTop stays on its own drive.
- The file tests (test_files) run on the 720K system disk, 80 tracks on two sides
; the floppy driver's own
  tests stay on a 156K image (they test the 35-track drive). The 156K test disk leaves RS-DOS
  Disk off, as it does Swap Windows.
- Checked in XRoar: the hard drive system with tools/mkrsdos.py's disk in drive B: the offer,
  the list (HELLO.BAS, LISTING.BAS, SCORES.DAT, GAME.BIN, README.TXT), "BASIC program (ASCII)",
  "Machine language, 9K"; closed back to the deskTop; Disk Utilities' five icons. `make tests`
  all pass.

## 0.677

- **A file dropped on a folder went to the Trash** (2026-11-21 Applications" then it's dropped intact in the trash folder").
  When the File Manager was split off in 0.650, dt_nm_buf2 (a folder's name copied for FindFile)
  moved without its loop: the File Manager's copy ran two lines and fell into act_delete, which
  put the dragged file in the Trash. Any drop on a folder did it, on any disk; the folder's file
  count did not matter. The loop is back with it (apps/fm/move.asm), the stray copy in the
  deskTop gone.
- A file dropped on the window's up-arrow box (the folder above) was not taken: the drop looked
  for the box in the title bar's rows (17-27). Now the folder line's, as the deskTop's own click
  on the box (DT_WT+11..+20, x up to DT_WL+13).
- Checked in XRoar on the hard drive: a file in the root dragged onto Applications (8 files)
  lands there as the 9th, the Trash empty; a file in USER dropped on the up-arrow box moves to
  the root. `make tests` all pass.

## 0.676 (Kernal 0.974)

- **WriteLSN reports a failed write again** (found in 0.674): xc_rwl's `clr xc_wl` came after the
  write and CLR clears the carry, so every write looked done. Now `pshs cc / clr / puls cc`. It
  fits because 0.675 freed room in the Kernal's low part (254 bytes free after it).
- Looked at and left in the Kernal for now: RS-DOS reading (about 330 movable bytes) and the
  MOOH font/library-window code. A load mid-listing would switch to the system drive and back,
  which re-mounts and clears the RS-DOS flag; the MOOH code is part of every character drawn.
  See the to-do list for the way to do them.

## 0.675 (Kernal 0.973)

- **The rest of start-up comes from the system drive** (2026-11-21).
  The Kernal starts the machine, opens the boot disk, reads TIGER Prefs and runs the Drivers
  module (a hard drive becomes the system drive); then it reads **Start-up** (apps/startup.asm)
  from the system drive's System/Drivers, runs it once and lets it go: the disk cache, Display's
  green, the Input settings, Autostart (TigerWRITE's own disk) and, at a cold start, the Clock
  panel, now from the hard drive. Without Start-up TIGER goes straight to the deskTop.
  The Kernal's low part: 258 bytes free (was 1).
- **System/Drivers holds the Kernal's parts**
: Start-up, Swap Windows and the SDC and MOOH SD drivers are filed
  there with the others (the Kernal's search path already looked in System, Libraries, Drivers
  and Fonts). The Drivers module builds the hard drive's search path before it loads Swap Windows
  (the pool it holds below the drivers let go meanwhile, so File Tools has room).
- Checked in XRoar: the IDE launch disk with the hard drive (the Clock panel, the deskTop,
  Swap Windows with choice 2, Notepad open and closed from the swap file); TigerWRITE's 156K
  disk starts straight into TigerWRITE. `make tests` all pass.

## 0.674 (Memory stage 2; the Kernal file unchanged, 0.972)

- **The Memory page's "On the hard drive" choices now work** (2026-11-21). A new module, **Swap Windows** (apps/swapwin.asm, in System), is loaded at
  start-up by the Drivers module when TIGER Prefs byte 47 is 1 or 2 and the swap file is on a
  hard drive (IDE, the CoCo SDC, the MOOH's SD card, a DriveWire hard drive image). It patches
  the Kernal in place, as the 6309's patches are put in (tools/mkswsu.py makes the table from the
  listing; every old byte is checked first, all or none). With "In memory" chosen, or no swap
  file on a hard drive, nothing is loaded and TIGER is as before.
- **What a window covers that does not fit the save-under area goes to the swap file**: the
  screen sectors holding its rows (8 rows a sector), written straight from the screen, up to the
  whole 6K screen; put back a row at a time, one sector buffered (8 rows a read). Up to 6 such
  windows at once, in one or two 8K slots taken off the swap file's end at start-up (System Info
  shows the swap 16K smaller). A MOOH's spare block is still used first when it is free.
- **The memory to programs**: the save-under area ends at $2000 (1K kept for menus and small
  boxes) and its 8 pages join the program pool (from $2000): with Swap Windows' own 4 pages, 4
  pages (1K) more for programs on a stock 64K (System Info: "of 23K"). Both hard drive choices do
  this for now; the disk cache that choice 1 will use instead comes with stage 3 (the Memory
  page's Details says "not yet").
- System Info and the Memory page count the pool from $2000 and take its size from VMInfo.
- Measured in XRoar (IDE): Notepad's 5K window back in about 0.2 s; the geos menu (2.3K, past the
  1K) opens and closes from the swap file with no visible wait.
- Checked in XRoar with choice 2: IDE, the CoCo SDC, DriveWire (the hard drive image over the
  Becker port) and the MOOH SD (the MOOH's block taken first): the geos menu, Notepad open and
  closed, System Info's tabs; with choice 0 the same as 0.673. `make tests` all pass.
- Found, not fixed (the Kernal is full): xc_rwl's `clr xc_wl` clears the carry, so a WriteLSN
  error is not passed back. Noted in the to-do list.

## 0.673

- **The background is a pattern or a picture, not both** (2026-11-21): in Display, choosing a pattern sets the wallpaper to None, and
  choosing a wallpaper leaves no pattern chosen (Page 1 shows none framed; if the picture cannot
  be read, the deskTop falls back to the first pattern). The Video driver's VidApply does it
  (A is the setting's place in vidCfg: 2 the pattern, 5 the wallpaper).
- **No second redraw after Display** (2026-11-21): the
  deskTop's whole-screen redraw now notes what it drew (the screen, the pattern and the
  wallpaper), so its tick does not draw it all again when the panel's close already did; and a
  wallpaper change alone (vidCfg+5, not watched before) is now seen, drawn once.
- Checked in XRoar (IDE, and the MOOH SD): None to Ripples and OK, one redraw; a wallpaper then a
  pattern, the wallpaper back to None; a fresh pattern click as before.

## 0.672

- **The Memory page** (2026-11-18; mock-ups art/memory_mock.py):
  Settings' Swap Files is now Memory, three tabs in the window as drawn:
  - **This computer**: main memory (64K, or a CoCo 3's own), extra memory (a MOOH's), the swap
    file (its size and drive), the room free for programs; a Details... button.
  - **Swap files**: each drive's swap file, in 8K steps with the Clock's up and down arrows, and
    the disk's free space as it would be (Swap Files' work, unchanged: resized on OK).
  - **Windows**: "Keep what is behind a window:" in memory (fastest, best with floppy disks), on
    the hard drive with a faster disk, or on the hard drive with more room for programs
    (recommended); the hard drive choices only with a swap file on a hard drive, SD card,
    DriveWire or FujiNet; the hints in TIGER 4 (now in the module: the font's first use). The
    choice is saved in TIGER Prefs (byte 47; the system drive's and drive A's) on OK.
  - **Details**: the numbers (what windows keep and where, the disk cache, the program room in
    pages and K, extra memory in 8K blocks), in a box.
  - The file keeps its name, "Swap Files" (the Kernal runs it at start-up to size drive A's swap
    file); Settings' icon says "Memory".
  - Not yet in effect: the two hard drive choices (the save-under on the swap file, the memory
    for a disk cache or for programs) come next; until then TIGER keeps windows in memory
    whatever the choice. "Several windows at once" left off the page (multi-window
    later).
- Checked in XRoar (IDE): the page, each tab, the Details box, a choice saved and read back.

## 0.671

- **No "Level I" on screen** (2026-11-18: the Level 1 and Level 2 names dropped): System
  Info says "TIGER 0.671", deskTop info "TIGER 0.671, Kernal ...".
- **System Info names the Dragon 64** ("Computer: Dragon 64"): found by the keyboard driver in use
  (a Dragon's boot driver puts in the Dragon's matrix, at the Kernal's top; the CoCo's is the
  Kernal's own), as the Kernal is the same on both.
- The Memory page: mock-ups agreed (art/memory_mock.py); building.

## 0.670

- **The Dragon's hard drives, both ways (2026-11-18):**
  - **IDE beside DragonDOS** (a Multi-Pak with the Glenside IDE interface and DragonDOS's
    controller): works. 0.669's failure was not XRoar's: the Dragon floppy driver's transfer
    changed U, which the CoCo's keeps, so a file read through it (the Drivers module) failed and no
    driver was loaded. Fixed (dx_go keeps U). Checked in XRoar's Dragon 64: `BOOT` on the IDE
    launch disk, the deskTop from the hard drive, its USER folder opened; a file dragged from the
    hard drive to drive A copied to the launch floppy, byte for byte (the Dragon floppy driver's
    write), the RS-DOS and Dragon areas untouched.
  - **DriveWire through the printer port**, the Dragon's own way (the DriveWire adapter for the
    Dragon: the parallel port's STROBE, BUSY and ACK on the PIA pins the CoCo's bit banger uses,
    STROBE inverted back by the adapter): the FujiNet/DriveWire launch disk's .KERNALD is the
    DriveWire bit banger with the Dragon's keyboard (dwdg.drv). The same code as the CoCo's; XRoar
    has no bit banger to try it on: for a real Dragon and adapter. (The Dragon 64's own 6551 serial
    port is not used by DriveWire.)
  - **The CoCo SDC beside DragonDOS** (as Dragon owners run it, a Multi-Pak): the SDC driver now
    finds the SDC's slot at start-up (the other slots first, then the one selected) and switches
    the Multi-Pak to it for each sector and back after, on the CoCo too (with the SDC as the disk
    cartridge, as before, nothing changes: checked, CoCo SDC launch disk to the deskTop). On the
    Dragon it is found; the images could not be tried: XRoar gives its disk images to one
    controller only (DragonDOS's here).
  - Becker port (0.669) as before, for XRoar.
- **The name** (2026-11-18): "Level 1" and "Level 2" dropped; TIGER, and for the CoCo 3
  "TIGER CC3" or "TIGER/3" (to settle).

## 0.669

- **TIGER starts on a Dragon 64** (2026-11-18;
  "The dragon is in the same situation as the Coco 2. Neither comes with a hard drive interface":
  a launch floppy and a hard drive, as on the CoCo). `BOOT` on a launch disk under DragonDOS:
  - **The Dragon loader** (boot/boot.asm built with DRAGON, in track 0's sectors 3-18 that 0.668
    kept): the CoCo loader's RBF walk, the sectors read from DragonDOS's WD2797 itself (no ROM
    call): each byte by SYNC on the cartridge line (DRQ), the command's end by NMI (INTRQ, the
    latch's bit 5), as DragonDOS reads. It loads .KERNALD, the Dragon's Kernal file.
  - **The Kernal is the CoCo's, byte for byte**; only its boot driver differs (.KERNALD = the
    Kernal + a Dragon driver), so every module and the hard drive's System serve both machines.
    - The floppy driver for DragonDOS's controller (drivers/floppy.asm with DRAGON): the WD2797 at
      $FF40-$FF43 and the latch at $FF48 (drive number, motor, NMI), IBM sector sizes (the 2797's
      bit 3), side 1 by the command; transfers by SYNC and NMI, 23 cycles a byte of the 28.
    - The Becker port's DriveWire driver at the Dragon's place ($FF49/$FF4A, beside the latch).
    - The keyboard (drivers/dgkbd.inc, put in by either driver at start-up): the Dragon's matrix
      is the CoCo's with the rows turned by two (digits first); each column turned back, so the
      Kernal reads the CoCo's layout.
  - Checked in XRoar's Dragon 64 (DragonDOS 1.0, the Becker port, the hard drive image served by
    DriveWire): `BOOT`, the clock, the colour question, the deskTop from the hard drive; Notepad
    typed in (letters, capitals, digits, punctuation: the Dragon's keys right); settings written
    back to the hard drive. With the IDE launch disk the Kernal starts and reads the floppy, then
    asks for the system disk: XRoar's Glenside IDE cannot share the Dragon's cartridge area with
    DragonDOS.
  - Not yet: a floppy write on the Dragon (the code is there, untried), the printer and serial
    ports, System Info naming the Dragon, the FujiNet/DriveWire bit banger and the CoCo SDC and
    MOOH on a Dragon. The Dragon is PAL: no artifact colours (the screen is black and white).

## 0.668

- **Every launch disk starts three ways; the Boot disk is retired** (2026-11-17; 2026-11-18, "start working on the three-way"):
  - `DOS` on Disk BASIC 1.1, as before (track 34).
  - `RUN"TIGER"` (or `LOADM"BOOT":EXEC`) on Disk BASIC 1.0: the launch disk is also an RS-DOS disk,
    its directory on track 17, TIGER.BAS and BOOT.BIN on track 16. BOOT.BIN (boot/bootl.asm, 160
    bytes at $0E00) reads track 34 from BASIC's default drive with DSKCON and runs it, as DOS does.
    Every other RS-DOS granule is marked used: BASIC sees the disk full and cannot write over TIGER.
  - `BOOT` on a Dragon (DragonDOS): track 0, sectors 3-18 (boot/bootdgn.asm). For now it says the
    Dragon 64 version is under way and returns to BASIC; the place is the Dragon loader's.
  - The RBF volume keeps tracks 16, 17 and 34 and LSNs 2-17 out of its map; the root folder follows
    them (LSN 18; the Kernal and the loader read its place from LSN 0, so nothing else changed).
    tools/mkdsk.py `--threeway`, tools/mkrbf.py `hold`. The Boot disk's files are gone (mkbootdisk).
  - Checked in XRoar: IDE launch disk with Disk BASIC 1.0 and `RUN"TIGER"`: the deskTop from the hard
    drive, the same screen as `DOS` on 1.1; the MOOH SD launch disk the same; a Dragon 64 with
    DragonDOS 1.0 and `BOOT`: the message. TIGER's own writes to a launch disk (TIGER Prefs) stay off
    the held sectors (its map).
- tools/xrdev.py: XRTYPE (what is typed at BASIC's prompt), DISKROM (another Disk BASIC ROM),
  XRCART/XRCARTROM (a cartridge by XRoar's name: dragondos, ddos10).
- The introduction file: the disk table is the release set; "Starting TIGER" the three ways.

## 0.667

- **Software speech from the apps menu** (found re-testing the CoCo 3, 2026-11-18): since the apps
  menu lists the accessories (0.659), Say & Play opened from it was silent on the CoCo 2 and the
  CoCo 3 (the Speech Library was never read: no room). The apps menu and a double-click in a window
  open an accessory through the File Manager, which stayed in the pool's middle (0.661 let it go
  only for the geos menu's accessories). Now the File Manager hands a desk accessory back to the
  deskTop, which lets the File Manager go and runs it (fm_call, dt_dapend): every way of opening an
  accessory leaves the pool whole. Checked in XRoar: Say & Play from the apps menu speaks on a
  CoCo 2 and a CoCo 3 (0.666: the Speech Library not in memory, nothing said).
- **The hard drive image has the system disk's samples** (BACH.SNG and Sample Letter in USER;
  only the hard drive's own note was there): Music on a hard drive had no song to open.
- **Checked on the CoCo 3 (2026-11-18):** Music: the pointer moves the whole time the song plays (the CoCo 3's timer
  sound). Speech: the pointer rests while it speaks (about 3 s for the sample sentence) and moves
  again at once after; the voice runs with interrupts off at normal speed, as on the CoCo 2.
- tools/xrdev.py: `jmove X Y`, the joystick itself held at a position (the pointer moved as a
  user moves it, not poked).

## 0.666

- **The MOOH's SD card as a hard drive** (2026-11-18 ... "Let's do it before the boot disk"): a disk driver,
  "MOOH SD" (drivers/moohsd.asm, 619 bytes), a new drive kind in Settings > Drives, Drives and System
  Info. It talks to the MOOH's 65SPI/B ($FF6C-$FF6F): SPI-mode start-up (CMD0, CMD8, ACMD41, CMD58;
  CMD16 on an older SDSC card), then one 512-byte block (CMD17/CMD24) for each 256-byte TIGER sector,
  the second half unused, so sector n is block n and no read-modify-write is needed. SDHC/SDXC cards
  are addressed by block, SDSC by byte.
- **The card's image**: tools/mksdimg.py turns the hard drive image (tigerhd.vhd) into a card image
  (each sector padded to 512 bytes), written to the card with any raw-image writer (dd, Win32 Disk
  Imager, balenaEtcher). The release has it, and a 156K launch disk for it (drive C the MOOH's card).
- Checked in XRoar (MOOH, SDHC card): boots to the deskTop from the card; with a blank card it asks
  for the system disk, so the desk came from the card; the settings written back to the card, and it
  boots again from the written card. An SDSC card's byte addressing is not testable here (XRoar's card
  is SDHC).

## 0.665

- **Minesweeper's face on its own** (2026-11-18): drawn on white, no button
  round it; a press still shows it inverted.

## 0.664 (Kernal 0.972)

- **6309 support, stage 1** (2026-11-18 with the Kernal pass;
  "there are users who are using 6309 upgraded coco2s"). At start-up the Drivers module (run on every
  start-up now) looks for a Hitachi 6309 (COMD: a 6809 complements only A) and, on one, puts patches
  over the Kernal's busiest loops: TFM, the 6309's block move, in place of a byte loop: the save-under
  (a row saved), g_copy (a row put back: the save-under's restore, RecoverRectangle, BitmapUp),
  MoveData forwards, FillRam/ClearRam. The patches are made at build time from the Kernal's listing
  (tools/mk6309.py, build/p6309.inc); every old byte is checked before any is written, so a Kernal
  they were not made for is left alone. **The Kernal keeps no hooks for it: no room was needed.** A
  6809 runs exactly as before. Checked in XRoar (-machine-cpu 6309 and 6809): the patches in place on
  the 6309 only, Minesweeper's window and game alike on both; the save-under's rows take 45% fewer
  cycles on the 6309 (85,112 against 41,682 at XRoar's 14.3 MHz count for the first box). Stage 2,
  native mode, later and on its own.
- **Minesweeper: a drawn face and Help** (2026-11-18). The face is a 16 x 11 picture
  (smiling while playing, sad after a loss, sunglasses on a win). Under the field a Help button (or H
  or ?) shows the rules in the field's place, the clock paused, until the next click or key; beside it
  the hint "Hold: flag". Checked in XRoar: the faces, the rules, a loss.
- **make test rebuilt tiger156.dsk:** test_disk reads that disk, which plain make does not build; a
  stale one (its File Tools made for the old Kernal) had failed the double-sided test.
- **The Kernal's driver start-up:** the Drivers module is run on every start-up (it looks at the
  drives' kinds itself); the Kernal's own test went (15 bytes back in the high part).

## 0.663

- **Minesweeper, a desk accessory** (2026-11-17;
  Minesweeper first, the others to the TODO). apps/mines.asm, 2K: 9 x 9 squares, 10 mines; a click
  opens a square (an empty one opens the ones around it); holding the button half a second puts a
  flag on or takes it off (one button or a joystick is enough); a click on a number whose flags are
  all placed opens the rest around it; the first square is never a mine. The counter (mines less
  flags), the face (a new game; N too) and the seconds above the field; a loss shows the mine hit
  inverted and the others; a win flags them all. On the hard drive and the 720K disk (the geos
  menu), not the 156K launch disks. Checked in XRoar: open, flag, loss, new game, a full win.

## 0.662

- **Two wallpapers from the picture** (2026-11-17): art/photowall.py makes
  any picture into a wallpaper pair, cut to 4:3: artifact colour (128 x 192 pairs in black, white,
  blue and orange, its colours strengthened, then error diffusion) and black and white (256 x 192,
  Atkinson's dither), each with its sample for Display. "Parrot" and "Parrot B&W" are Wallpapers 7
  and 8 (art/photos/parrot.jpg; on the hard drive and the 720K disk). Checked in XRoar's colour
  screenshots (tools/xroar-patches: the headless screenshot now follows -ccr).
- **The colour question on every machine but Green**
: no longer left out on a CoCo 3 or a PAL machine.

## 0.661 (TigerWRITE 0.041)

- **Software speech works again** (2026-11-17; silent since 0.645, found by building each version and recording
  XRoar's audio). The File Manager (a module since 0.645) stayed in the pool's middle; an
  accessory opened from the deskTop was placed above it, and when the deskTop was let go for the
  Speech Library (52 pages in one run) the accessory split the free room (40 + 16 pages). The
  deskTop now lets the File Manager go before it runs an accessory (dt_fmfree: the geos menu's and
  the System accessories'); it is read again on next use. Checked: Say & Play speaks (0.659: silent).
  Not yet: an accessory opened by double-clicking it in a window (the File Manager's own open)
  still leaves it in place.
- **TigerWRITE: file > save and file > save as..**
. Save (CLEAR+S, was "update", CLEAR+U) writes the document under its name; an untitled
  one asks its name. Save as.. asks a new name and makes a new document there: the page on show
  from memory, every other page copied from the document; the document is then the new one (the
  old file keeps its last save). In a new overlay, "TW Ov I"; the page turns moved out of the
  resident part for room. Checked on the hard drive: "one" saved, typed on, saved as "two": the
  title "two", the text there.
- **The colour question after every start-up clock**
: no longer only once per power-on (a reset kept the answer, so it was not
  asked). Green, a CoCo 3 and PAL still have none.
- **Sound Settings: no note about the right joystick port**
. The Joystick panel still asks.

## 0.660

- **No buzz after the Speech/Sound Cartridge's tune** (2026-11-17). Each note turned the speaker's sound on, and the last
  note's end did not turn it off: the DAC's value stayed on the speaker. A voice mask (snd_nv in
  snd_soft.asm, used by the cartridge and GMC drivers): the sound is on while any voice plays and
  off when the last stops; Quiet clears it. Checked by recording XRoar's audio: after the tune
  0.659 left a steady hum (RMS about 1070), 0.660 silence.
- **The pointer keeps moving during cartridge sound with the mouse in the left port**
. The Sound Library's hardware run hid and
  froze the pointer always; on the left port the stick reading does not touch the cartridge's
  sound, so it now does that only for the right port. The right port still freezes (its reading
  puts the DAC on the speaker: live pointer means a 60 Hz tick).

## 0.659

- **The apps menu always lists the hard drive's programs** (2026-11-17). With no window open (the bare desk) the deskTop makes its menus
  from the system drive: read once (dt_sysapps; the names kept in DT_APNM after that). Another
  drive's programs follow, every one listed (a name the hard drive has too: both), each as "B:
  name" (the item's text in dt_aptx; launching uses the name and that drive). The menu is wider
  (tools/mkmenus.py: 134 dots). Checked (IDE launch disk and the hard drive, the TigerWRITE disk in
  drive B): the bare desk's menu lists the hard drive's 7; with B open, the 7 and "B: TigerWRITE".
- **The File Manager is loaded first at the deskTop's entry** (FM_NOP): first-fit placed it
  between free runs when it came later (after the new scan), and the UI Library (17 pages) found
  no run: drive B's window drew without its frame. Now its pages follow the deskTop's.
- **The colour question, the other way round** (2026-11-17, on a real screen: the box
  blue, "Blue" gave reversed colours; "if the color on the box is the same as selected then
  there's nothing to swap"): the wallpapers are drawn for the machine whose box shows blue, so
  the dot's shift is for "Red" (phase 0). Checked in RAM: "Blue" draws the file as it is.

## 0.658

- **The colour question now changes the wallpaper's colours** (2026-11-17). The answer was kept (ArtPhase) and used by the patterns, but
  the wallpaper painter never asked for it: the pictures are drawn for phase 0 (pair 10 red), so on
  a machine whose box shows blue they came out red for blue. The painter (apps/fm/paper.asm) now
  asks ArtPhase and, for blue (1), shifts each row of each sector read one dot to the right before
  it goes on the screen (10 pairs become 01). Checked in XRoar's RAM: with the Blue answer every
  wallpaper row is the Red answer's shifted a dot (the icons, drawn on top, unshifted). Not yet:
  the 64 x 48 samples in Display's wallpaper page (drawn for phase 0).

## 0.657

- **Start-up draws the desk once** (2026-11-17). Seen in screenshots
  every 2 s: the wallpaper half painted, the desk's pattern laid over it, then painted again,
  squares of pattern where the drives and the Trash go, and one by the pointer. Three causes:
  dt_entry painted the desk "alone first" and dt_draw_all painted it again (a wallpaper is 24
  sectors read each time): dt_draw_all now skips the desk once after it (dt_nodesk); dt_drect
  drew the pattern and then the wallpaper over it: with a wallpaper it now paints that alone, the
  pattern only if the paint fails (no file, a disk error; the area's registers kept for it); and
  the painter wrote under the pointer, which then put back what it had kept: it calls
  HideOnlyMouse first. Checked in XRoar (64K, Lake): one paint, top to bottom, no squares; the
  tiles and a drive's window as before.
- (Asked whether painting the wallpaper before the clock would be easier: the clock is
  shown by the Kernal before the deskTop loads, and the painter is in the File Manager; the
  Kernal would need about 20 bytes to load it itself. Kept for when the Kernal has room.)

## 0.656 (Kernal 0.971)

- **TigerWRITE on a MOOH names and saves a new document** (the tester's report on 0.644; the
  64K side was TigerWRITE 0.039). GetString, every text field's typing, is out of the Toolkit
  (12 pages) into a module of its own, **Text Box** (apps/textin.asm, 399 bytes: 2 pages), so it
  loads in the 3 pages a MOOH has beside TigerWRITE. The Toolkit is 2,531 bytes now.
  Kernal 0.971: gs_desc; the module descriptors in files.asm side by side, tk_init setting them
  in one loop (12 bytes back, which pay for gs_desc and its line in tk_unload); the module's name
  in the memory manager's last 9 bytes (0 free there now; the low part 1, the high part as it
  was, the floppy driver's 4). tools/mkdsk.py puts Text Box in System/Libraries.
- Checked: `make test` (test_toolkit loads Text Box as the Kernal would); XRoar with a MOOH:
  TigerWRITE, "hello", CLEAR+U, "abc", RETURN: the title "abc", the file in Applications.

## 0.655

- **The Speech/Sound Cartridge speaks in the background with the mouse on the left port** (a
  tester on 0.644: "the system pauses as if it's running in software mode"). Since 0.642 SN_SAY
  on the cartridge held the pointer and waited for the speech to end, so the right port's
  joystick reads (which put the DAC on the speaker) could not buzz over it. The left port's
  reads keep the cartridge's line (mux 2) or silence (3), so there SN_SAY now hands the text over
  and returns (a long text still waits between its parts: the cartridge's buffer). The right
  port: as before (clean speech, the pointer held) until the Kernal has room for a hold on the
  stick's reads alone (about 25 bytes; it has some 11).
- **Confirmed in VCC itself:** the VCC-DEV (headless agent build) here with the stock
  FD-502 and Disk BASIC 1.1 on a CoCo 3: 0.655's 156K disk boots to the Clock panel; 0.653's
  stops with an unreadable error box (no system font read). tools/vccdev.py drives it.
- **TigerWRITE 0.039: a new document is saved again on a 64K CoCo** (the tester, on 0.644, a 64K
  CoCo 2 on FujiNet: "tigerwrite dont save nor give the user a way to type in a filename").
  Reproduced over DriveWire (XRoar's Becker port, the hard drive served by tools/dwserve.py, as
  a FujiNet serves it): the name box worked (its cursor blinks: easy to miss), but then "The
  document could not be made: the name is in use, or the disk full": File Tools (14 pages) found
  no run of free pages, the Toolkit (12, loaded for the name's field) and the Font Library having
  split them into 4, 3 and 9. The Toolkit is let go once the name is given (tk_desc exported to
  programs): the file is made and saved ("abc" in Applications, the title bar "abc").
- **TigerWRITE 0.040: the views in the options menu say where you are** (2026-11-17). A "*" before page or
  draft view, the one in use; in 63 columns the last item reads "40 columns" and goes back to the
  view marked "*". In overlay A (o_gw_view; ov_arg carries the choice), so the resident part
  stays 50 pages (its code ends exactly at a page's edge: 2 bytes more there cost a page).
  Checked in XRoar: page view, 63 columns ("40 columns" offered, "* page view"), back to page view.
- Found, not yet fixed: **TigerWRITE on a MOOH cannot name a new document** (the tester's "does
  not save nor give a way to type a filename"): GetString is in the Toolkit (out of the Kernal
  since 0.522), which needs 12 pool pages; beside TigerWRITE (50) and the disk cache (3) a MOOH's
  56 leave 3, so the box shows no field and the first key closes it ("could not be saved"). On
  64K it works (checked: "abc" typed into the box).

## 0.654 (Kernal 0.970)

- **Fix: TIGER did not boot in VCC with its FD-502** (2026-11-17; it booted only with
  a controller ported from XRoar). VCC's model of the WD1793 ends a sector read or write only
  when the data register is touched once more after the last byte (Disk BASIC's NMI-ended loop
  does that), and otherwise reports Lost Data a few scan lines later. TIGER's driver counts its
  256 bytes and waits for the chip to finish, as a WD1793 does by itself, so in VCC every
  sector failed five times and the Kernal's first read gave up (error 46). The driver now looks
  at the status once after the 256th byte: a byte still asked for (which a WD1793 never does by
  then: it is checking the CRC) gets one more read, or one more write. 20 bytes, made by
  shortening long branches and sharing dk_seek's error exits with dk_home and dk_status (4 spare).
- **tools/vccfdc.py**: VCC's FD-502 model (FD502/wd1793.cpp) transcribed; **tools/test_vcc.py**
  runs ReadBlock and WriteBlock through the Kernal against it, with and without its NMI (in
  `make test`). The 0.653 driver: every sector Lost Data, error 46; 0.654: all pass. XRoar (a
  WD1793 modelled exactly) and the simulator's own tests still pass.
- (tools/test_disk.py failed at 0.653 only because build/coco2/kernal.img was stale: it is built
  with the launch disks, not by `make`.)

## 0.653

- **The wallpaper page: a sample and its name, < > to step** (2026-11-15: the list
  ran over Cancel and OK, and no sample). A new kind of setting in the Panels engine,
  ST_PICTURE (include/panels.inc): the label, a 64 x 48 picture in a frame with < and > beside
  it (round from the last to None), the name centred under it. The pictures are made with the
  wallpapers (art/wallpapers.py: a quarter the size, colour pairs by the commonest, black and
  white dithered) and kept after the screen in each "Wallpaper n" (byte 6144 on, BitmapUp's
  form, 389 bytes): two sectors read. None: an empty frame. Panels: 4930 bytes.
- Checked in XRoar, 64K and the MOOH: Display, page 2: None, > Ripples, < < Lake; OK puts
  Lake on the desk.

## 0.652 (Kernal 0.969)

- **A bare desk at start-up** (2026-11-15):
  no File Manager window and no file icons until a drive is clicked. The window's open state is
  kept in fixed RAM (DT_WOPEN, $84AE), so coming back from a program it is as it was; a fresh
  start begins closed. (The start-up setting to open one is step 5 of the split.)
- **Fix: the window drawn without its frame, title and white inside on 64K and from a hard
  drive** (a 0.648 screenshot): reading the folder loads File Tools and the File Manager,
  which split the free pool into runs too small for the UI Library; the deskTop then drew its
  plain window. The Kernal's loader (md_load) now lets File Tools go when the UI Library has no
  room (File Tools calls no UI), then tries again. Three bytes; two long branches made short to
  keep the floppy driver under $FEEF.
- A drive click reads the folder before the window is drawn (no empty window while it reads).
- **The deskTop split, stage 1: open.** File > open, a double-click, and opening a document's
  application by its class run in the File Manager (apps/fm/open.asm). A program started from it
  starts as from the deskTop (the window libraries' window is put back by each call). The deskTop
  is 50 pages, the File Manager 2052 bytes.
- Checked in XRoar, 64K and the MOOH, floppy and the IDE hard drive: the bare desk, a drive
  clicked (USER shown, framed), Calculator and a Notepad document opened by double-click.

## 0.652 (Kernal 0.969)

- **A bare desk at start-up** (2026-11-15):
  no File Manager window and no file icons, only the drives, Printer and Trash; a drive's icon
  opens its window. Whether the window is open is kept outside the deskTop (DT_WOPEN, $84AE), so
  it is as it was when a program or desk accessory ends. (The start-up setting to open one is
  step 5.)
- **Fix: the window without its frame, title or white** (0.648 on the hard drive, 64K
  and the MOOH): reading the folder loads File Tools, which with the File Manager split the pool
  into runs too short for the UI Library, so the deskTop drew its plain window. **Kernal 0.969:**
  when the UI Library itself has no room, File Tools goes (read again when next used; it calls no
  UI) and the load is tried again. (Two long branches made short for the 3 bytes: the floppy
  driver after the Kernal had 1 spare.)
- A drive's window is drawn after its folder is read, as at start-up: no empty window meanwhile.
- **The deskTop split, stage 1: file > open** (and a double-click: a folder, a program, a desk
  accessory, a document's application found by its class) runs in the File Manager
  (apps/fm/open.asm). The deskTop is 50 pages, the File Manager 2052 bytes.
- Checked in XRoar, 64K and the MOOH, floppy and hard drive: a bare desk at start-up; the drive
  opens "A: TIGER" / "C: HARD DISK" at /USER, framed; Calculator and Notepad Notes open.

## 0.651

- **The deskTop split, stage 1: delete.** File > delete, a file dropped on the wastebasket, and
  their boxes (throw away?, not empty, read-only disk, nothing selected) run in the File Manager
  (apps/fm/delete.asm); the texts and boxes stay in the deskTop. The deskTop is 52 pages (of 53),
  the File Manager 1571 bytes.
- `tools/fmcut.py` stamps the version from include/version.inc.
- Checked in XRoar, 64K and the MOOH: Calculator dropped on the wastebasket leaves Applications
  (6 files); the Trash then holds it. (64K: the footer's "1 files5K in Trash" is older, 0.650 has
  it too: in the TODO.)

## 0.650

- **The deskTop split, stage 1 begun: moving a file.** The code that moves a file dropped on a
  folder or on the folder line's up-arrow box (the parent), and its error box, is in the File
  Manager (apps/fm/move.asm); the deskTop keeps two two-line entries and the texts. Cut by a new
  tool, `tools/fmcut.py FIRST LAST NAME`: it moves a range's code, keeps its data, writes the
  entries and numbers them after the File Manager's last.
- **Fix (the tool's first cut):** the new routines were numbered from 3, the wallpaper's number, so a
  file dropped on a folder painted the wallpaper instead. Numbered 4 and 5; the tool counts the
  table's first line now.
- Checked in XRoar, 64K and the MOOH: Calculator dragged from Applications to the up-arrow box is
  in the top folder (5 files) and gone from Applications (6).

## 0.649

- **The deskTop split, stage 4 begun: the window's record.** Every variable of the File Manager's
  window - the selection, the counts, the slots, the open window, its title, the rows read, the
  listing and its names, types, icons and headers, the drag, the view and the sort - in one block,
  dt_wrec (488 bytes, WR_SIZE), its groups kept as they were (nothing moved within one). The block
  is what a window will own (several windows: one each) and what the File Manager takes over.
- **The view's sort keys in the icon cache (DT_ICACHE, fixed RAM) when they fit (up to 64 files at
  16 bytes):** the pool was full beside the deskTop on 64K (the File Manager a page bigger since
  the wallpapers) and on a MOOH, so by name, size, type or date fell back to the folder's order.
  The cached icons are read again after a sort. Checked: 64K and the MOOH, view > by name sorts,
  the window whole.

## 0.648

- **Wallpaper 6 is a nature scene, "Lake" (2026-11-15).** A mountain lake in artifact colour: blue
  sky and white clouds, blue-grey peaks with snow, dark pines on an orange autumn shore, the water
  mirroring them with white ripples (art/wallpapers.py). Tora 2 is gone; the sitting Tora stays.

## 0.647

- **Tora 2 redrawn (2026-11-15, a chibi cartoon cat).** TIGER's own drawing in that manner: Tora sitting, facing
  out - a big round head, thick black outlines, flat orange, a white fluffy muzzle with
  outlined scallops, happy closed eyes, a "w" mouth, forehead and cheek stripes, a white chest
  and paws, its tail curled out with a white tip; on blue (art/wallpapers.py: drawn smooth at four
  times the size, then a pair's colour taken at its centre).

## 0.646

- **Wallpapers (2026-11-15: a Background option with full-screen PMODE 4 wallpapers, the
  tiles kept; then "should have added a color picture of TORA", "a more stylized version").**
  Settings > Display's Wallpaper: None, Ripples, Horizon (black and white), Dusk, Stripes, Tora,
  Tora 2 (artifact colour), vidCfg+5. art/wallpapers.py draws them (TIGER's own art; Tora from
  oneko's public-domain cat): "Wallpaper 1".."6" in System, raw 6144-byte screens. The deskTop
  fills the desk's area with its tiles, then (dt_drect, five places) the File Manager paints the
  picture's rows and columns of that area over them (fm/paper.asm: read a sector at a time into
  diskBlkBuf, the edges masked; no memory kept). All six on the 720K and hard-drive disks, Horizon
  and Tora on the 360K (room for its swap file), none on the 156K disks (the tiles). The deskTop's
  limit is 53 pages now (the MOOH's disk cache, 3 pages, loads below it; it must end below $6000).
  Checked: 64K with Dusk and Tora 2, the MOOH with Tora; 64K Say & Play speaks.
  KNOWN (TODO): on a MOOH the software voice cannot load beside a desk accessory since 0.645 (the
  window reserved for libraries leaves a 56-page pool: the disk cache, Say & Play and the voice's
  52 pages do not fit; 0.644's larger deskTop kept the window from being reserved).

## 0.645

- **The deskTop split goes on: the view and its sort are the File Manager's (apps/fm/sort.asm).**
  tools/fmmove.py turns deskTop code into File Manager code (a deskTop label reached absolutely,
  linked at run time); the deskTop keeps two 5-byte stubs (av_set, dt_sort). The deskTop is 53
  pages (55 before). The File Manager is now reached through the Kernal's own library gate
  (tkg_d, given to programs in aksyms.inc): a window library in block B beside the UI Library on
  a MOOH or CoCo 3, the pool on 64K; fm_main gives its handle to FM_H for dt_evict. Fixed on the
  way: the relocation loop lost its distance after the first word (0.643's; untested with no
  relocations), the dispatch lost A; fmsyms.py: an equate made of a label (DT_ORD) is an address.
  Checked: 64K, the listing and view > by name; the MOOH, the listing, the title bar and clock,
  the File Manager in the window (its sort keys find no pool page there: the folder's order, as
  before; TODO).

## 0.644 (Kernal 0.968)

- **The software voice silent after switching sound devices (2026-11-15, recorded:
  booted with the CoCo's own sound, Say spoke; Settings to the cartridge, Say on it; back to the
  CoCo's own: silence).** The Speech Library needs 52 pages in one run; the pool had them, but
  split: a desk accessory loaded above the UI Library and File Tools sat in the pool's middle, so
  when the Kernal let the deskTop and the UI go, the largest run left was 49 (or File Tools, 12
  pages, still held, left 44 in all). LdDeskAcc now lets File Tools and the UI Library go before it
  places an accessory (both read again when next used): it sits low beside the deskTop, the room
  above it whole. Reproduced and checked in XRoar with the set-up and order (tools/xrdev.py
  poke for the setting): all three Says speak; 64K and the MOOH: Say, the deskTop, deskTop info.
  The Kernal's high part now leaves the floppy driver 1 byte (TODO: room to make).

## 0.643

- **The deskTop split: the File Manager linked to the deskTop at run time (docs/desktop-split.md).**
  Code moved from the deskTop to the File Manager keeps naming the deskTop's variables and
  routines as before: tools/fmsyms.py gives the File Manager the deskTop's labels as SHB+offset
  (from lwasm's symbol dump), tools/fmlink.py assembles it at SHB 0 and $1000, and the words that
  differ by $1000 are its relocations (fm_rel, at its end); fm_main puts them right whenever the
  deskTop's address (FM_SB, $84AC, set by fm_call) is not the one they hold. No rewrite of the
  moved code, no Kernal change. Checked: deskTop info through it.

## 0.642

- **The Speech/Sound Cartridge's speech under a 60 Hz buzz (2026-11-15, XRoar with the
  cartridge in a Multi-Pak: "a quick pffft and that's it"; the recording showed the
  cartridge's speech at a tenth of the buzz's level; "HOLY CRAP! you're right it was the Sound
  Pak!!").** With the cartridge in, Settings > Sound's "found by TIGER" chooses it, so Say used
  its speech chip, not TIGER's software voice (that one was never at fault). The cartridge's
  driver had the CoCo's sound on from open to close, and the mouse's joystick reads, which move
  the sound mux onto the DAC's thresholds each 60th, were heard over it. Now (both cartridge
  drivers, the Speech/Sound Cartridge's and the Games Master Cartridge's): the sound is on only
  while a note is set (open, quiet: off), and while the program waits on it (hw_run: notes and
  songs; the cartridge's speech, now waited for until it ends) the joystick is not read
  (MouseOff; a key or the button still stops it). Checked in XRoar with the set-up: Say &
  Play open, silent; Say, the cartridge's speech clean; Tune, the notes clean.

## 0.641

- **The artifact colours' question at start-up (2026-11-15, as the CoCo 2's DeskMate:
  "what color is the box? followed by RED/BLUE buttons").** After the clock's OK (or Cancel) at
  start-up, the Clock panel's window turns to a second page, "Screen colors": "What color is this
  box?", a box in pattern 34, Red and Blue (R and B on the keyboard). The answer goes to the
  Kernal's ArtPhase, kept until power-off. Asked once per power-on, only with Settings > Display's
  Screen on Black and white (the buff set; not Green), not on a CoCo 3 nor a PAL machine. Checked
  in XRoar: the page, Blue (phase 1), Red (phase 0). The colour backgrounds that use it come with
  the deskTop split's stage 6.

## 0.640 (Kernal 0.967)

- **The deskTop split begins (2026-11-15; docs/desktop-split.md), stage 1: the File
  Manager module and its gate.** apps/filemgr.asm, "File Manager" in System: read by the deskTop
  on first use with the Kernal's md_load (its own descriptor), called through fm_call (B = the
  routine) and the module's one export, fm_main, which makes appBase the module's own for the
  call, so its tables (dialog boxes) are offsets from its start as a program's are. Its pages go
  with the deskTop's: the Kernal's dt_evict frees FM_H ($84AB) too (Kernal 0.967; the floppy
  driver 15 bytes free after it). The first routine moved: geos > deskTop info. Checked in XRoar,
  64K and the MOOH: deskTop info from the module; TigerWRITE started (FM_H $FF: freed) and quit;
  deskTop info again (read again). appBase given to programs (aksyms.inc).

## 0.639

- **No speech from the software voice (2026-11-15, XRoar: CoCo 2B NTSC, a Multi-Pak with
  the Speech/Sound Cartridge in slot 1, the IDE hard drive: "the speech was working before you
  removed the delay a few revisions back").** Before 0.636 the sound was switched on before the
  Speech Library was read and made ready, so it had been on a while when the first sample came;
  0.636 switched it on at the first sample. The Speech Library now switches it on, interrupts off
  (no buzz), then waits about 1/10 s before speaking. (Not reproduced here: in this XRoar it spoke
  either way, in the set-up and every voice and speed.)
- Found while looking: with the Speech/Sound Cartridge as the sound device, a 60 Hz buzz while
  Music or Say & Play is open (the cartridge's driver leaves the sound on from open to close; the
  0.617 fix was the software sound's only). To fix next (TODO, known issues).

## 0.638 (Kernal 0.966)

- **The deskTop on a MOOH lost its title bar, path and clock (found testing the 360K disk with the
  MOOH before release).** 0.637's dt_pwd made the deskTop 56 pages, the whole MOOH pool, and the UI
  Library had no room beside it. dt_pwd is gone: the folders' count, drive and the folder they lead
  to are now kept out of the module, at $84A7-$84AA beside their names (DT_PATH, which nothing else
  writes), valid while DTK_V is (cleared at start-up), so a deskTop read again after a program knows
  where it was. A program that went to another folder: the deskTop goes to the top (the path never
  wrong for the files shown). The deskTop 55 pages again; the Makefile's check is 55 now (56 does not
  fit on a MOOH). Checked in XRoar, the MOOH 360K disk and the 64K 720K disk: the start in /USER,
  Applications opened, TigerWRITE started there and quit: "/Applications" and its files.
- **The pointer jittered while a CoCo 3 played music (2026-11-15: the three-voice
  software sound, "some jitter with the cursor when standing still").** The joystick is read
  through the DAC: a threshold set in it, then the comparator read. The CoCo 3's sound driver
  makes its samples in a FIRQ, 8860 a second, into the same DAC; one landing between the two
  steps made the stick compared with the music, so a stick at rest read as pushed now and then.
  m_zone now holds FIRQ off for each set-and-read (some 20 cycles: a sample late by about 11
  microseconds at most, not heard). The CoCo 2's software sound runs with interrupts off and the
  pointer resting, so it was never touched.

## 0.637

- **The deskTop's path after a program (2026-11-15, with a picture: "/USER" over the
  applications' icons).** The folder names in the path bar are the deskTop's own; when it was let
  go for a program started in a folder and read again, it took any folder but the top to be USER
  (or, its names lost, went to the top). Now it makes the names again from the folders (dt_pwd):
  up to the top, each folder's name found in the one above, then the folder again. Checked in
  XRoar: Applications opened, TigerWRITE started from it and quit: the deskTop shows
  "/Applications" and its files. The deskTop is 56 of its 56 pages now.

## 0.636

- **Say & Play: a buzz before speech (2026-11-15, the software driver).** The DAC
  driver switched the CoCo's sound on (PIA1 CB2) before calling the Speech Library, and the
  library may first be read from the disk, interrupts on: the mouse's joystick reads (each 60th,
  the mux on the DAC) were heard as a buzz meanwhile. The Speech Library now switches the sound on
  itself once the interrupts are off and it speaks, and puts it back as it was after. Checked in
  XRoar by recording the audio (-audio-record): speech, no 60 Hz before it, on 64K and the MOOH.
  Not reproduced here: no speech after the buzz (the report): asked.

## 0.635, TigerWRITE 0.038

- **Repagination** (the first of the big TigerWRITE items, 2026-11-15; overlay H,
  apps/tigerwrite/ovh.asm). When a changed page is written (a page turned, update, close), it is
  gone over line by line as it is drawn, not drawing: where a line would end below the page's text
  height (the page's length less the header's and footer's, from the header block) or past 6,900
  bytes, the page is cut before that line, the rest written first as a new page after it (with
  the ruler and font in force at the cut at its start, as a geoWrite page record starts), then
  this page up to the cut, so no text can be lost. The cursor, if it was in what moved, goes to
  the new page. An untitled document stays one page. The pages after are gone over when each is
  next written. Checked in XRoar on 64K, the records read from the disk afterwards: the full page
  with 30 lines added, updated: page 1 cut at 3,944 bytes, the rest a new page 2, the old page 2
  now page 3.
- **File Tools' InsertRecord written again (TIGER 0.635, system level):** it moved only GEOS's
  index in fileHeader, not the record table on the disk (the file's sectors 2 and 3, 4 bytes a
  record), so a record put in was lost; its loop did not end for record 0, and it cleared the
  wrong index entry. Now both are moved; the table's second sector is written first (writing the
  first goes through diskBlkBuf); no buffer of its own (rbf_scratch, free once the sectors are
  found).
- **Typing on a long page on 64K:** the page's buffer grew by allocating a bigger one and copying,
  which needs both at once: never there for a long page. It now grows in place when the pages
  after it are free (gb_grow), and typing that finds no room lets the fonts and the idle Font
  Library go first (they come back as the page is drawn). Then repaginates, then gives up. The
  full page takes typing again.
- **Writing a long page on 64K:** File Tools found no room beside a long page: a page's write
  (and repagination's) lets the idle Font Library and UI Library go too. Update on the full page
  works.
- **Fix:** the measuring for repagination reads fonts, which closes the document's record file
  without gw_vl being cleared: noted (rp_vl), so gw_reopen opens it again.
- Known: CLEAR+- (previous page) did not reach TigerWRITE in the test harness (CLEAR+U did); to
  look at with the keyboard.

## TigerWRITE 0.037 (on TIGER 0.634)

- **The ruler's marks, and changing them** (item 5, 2026-11-15; the boxes
  for alignment and spacing were done in 0.028). The ruler shows the cursor's paragraph's left
  and right margins (top rows), its indent (a bar) and its tab stops (the foot), and is drawn
  again when the cursor goes into a paragraph with another ruler (the line table's ruler, kept
  as the cursor is found: gw_crul). Pressing near a mark and letting go elsewhere moves it; a
  press on the foot where there is no tab puts one there (8 at most, kept in order); a tab let
  go off the ruler is taken away (geoWrite's unused value, 479). The change goes to the
  paragraph's own ruler, put in if it has none (overlay E, with the boxes). Checked in XRoar on
  64K by the ruler's bytes: a tab put in at 146, moved to 196, taken away. (The margins and the
  indent go the same way; the test harness does not reach the ruler's first dots.)
- **Fix:** 0.037's first try read which mark was moved after clearing it, and wrote a tab's
  place into the text: caught by the test.
- TigerWRITE is 12,663 bytes, 50 pages: tested on the MOOH from the 360K deskTop (fonts, clock,
  no key lost). The limit is above 49 (55 was too many); kept small.

## TigerWRITE 0.036 (on TIGER 0.634)

- **The font and style menus** (item 4, 2026-11-15). The font menu is built
  as it opens (a dynamic submenu): "system", then the fonts on the disk (FN_LIST); pointing at
  one opens its point sizes, read from its file (FN_SIZES). The style menu and CLEAR+T, 1-4:
  plain, bold, italic, outline, underline. With a selection, it is changed (its font changes
  too) and stays selected, so styles add up (bold, then italic); with none, a font change goes
  in at the cursor for what is typed next, the one in force put back after it. Two overlays: F
  (the font menu, its names and sizes) and G (applying); the resident part stays 49 pages.
  Checked in XRoar on 64K: CLEAR+1 bold and CLEAR+2 italic on a selection, CLEAR+4 underline
  at the cursor then typing, the font menu listing California, Roma, University, Roma's sizes
  10-24, "system" and a size applied to a selection.
- **Fixes:** CLEAR+1..4 are the Kernal's function keys F1..F4, so the style shortcuts never
  reached the shortcut table: F1..F4 are looked up there now. A press outside the text (the
  title bar, a menu's) was taken as a click in it, taking the selection off and moving the
  cursor: only the text area is now. The menu generator (tools/twmenus.py) has edit > cut, copy,
  paste (0.034 had set them in its output only). Reading a font's sizes closes the document's
  record file: noted, as tw_fpre does. A font chosen in the menu is applied from the main loop,
  out of the menu code (overlay G is read over F, where the menus are).

## TigerWRITE 0.035 (on TIGER 0.634)

- **Overlays: TigerWRITE fits beside the MOOH's window again.** 0.034 had grown to 55 pages; on
  a MOOH it, the Disk Cache and the Font Library must share the 56 pages below the window
  (whose block holds the page). The code not needed all the time is now five overlays read into
  one 704-byte area at the module's end (apps/tigerwrite/twov.asm): A start, new, about, "not
  ready"; B save, save as, update, "save changes?"; C the selection; D cut, copy, paste; E the
  row of boxes. Each is a file in System, "TW Ov A".."TW Ov E", made by tools/twov.py from the
  module assembled once an overlay (OVL=1..5; the bytes before the area checked the same). The
  module carries A. The resident part is 12,301 bytes, 49 pages (0.032: 49). An overlay never
  calls another expecting to come back (the other is read over it); a last jump is fine.
- **Hooks for add-ons**:
  events (a word ended, before a page is written, a document opened, its Tools entry chosen)
  and a service table; nothing runs until add-ons are loaded. docs/tigerwrite-addons.md; the
  loader, the Tools menu and a Tools tab on the ribbon come with the interface rework.
- Checked in XRoar: on the MOOH from the 360K deskTop, the Sample Letter with its fonts and
  clock, fast typing with no key lost; on 64K and the MOOH, select, copy, paste, a selection
  over paragraphs deleted; a box clicked (RIGHT); quit asks to save. The MOOH's File > open now
  has the document's fonts too (the room was the cause).

## TigerWRITE 0.034 (on TIGER 0.634)

- **Selection, cut, copy and paste** (item 3, 2026-11-15; apps/tigerwrite/
  twsel.asm). Drag in the text (press at one place, let go at another) to select; it is shown
  inverted, across lines and fonts. Typing replaces it, the delete key takes it out (a font
  change inside it is kept for the text after it; paragraphs joined take the first one's ruler,
  as geoWrite), an arrow or a click takes it off. Edit > cut, copy, paste and CLEAR+X, C, V.
  The clipboard is in memory (pool pages), in geoWrite's text scrap form: the font in force at
  the start, then the text; a selection with a picture is not copied. A paste puts the font in
  force at the cursor back after the pasted text. Checked in XRoar on 64K (the Sample Letter:
  copy and paste in Roma, a selection over three paragraphs deleted; the full page: select,
  delete) and on the MOOH.
- **A plain window when the UI Library has no room** (a full page on a 64K CoCo 2: TigerWRITE
  is 1.5K bigger): white, framed, the name reversed in a black bar; the close box works the
  same. Before, there was no title bar at all.
- On a MOOH the fonts are not let go before the window is drawn (they are not in the pool).
- Known: on 64K a full page has no room for a paste (as for typing); the drag does not scroll
  the window; no SHIFT+arrow selection yet; after deleting a selection that ran to the page's
  end, on the MOOH, a second cursor bar is left beside the cursor; on the MOOH a document opened
  through File > open shows in the system font (opened from the deskTop it has its fonts: older
  than 0.034, to find).
- **Not for release: on a MOOH TigerWRITE no longer fits** (55 pages; with the Disk Cache and
  the Font Library over the 56 below the window). See TODO: the overlay split comes first.

## TigerWRITE 0.033 (on TIGER 0.634)

- **The full-page tests (item 2, 2026-11-15)**, on the 6,900-byte page on
  64K: 30 lines down and back up, the cursor taken across a line, the draft and 63-column
  views down and up, paragraphs joined by delete: all as a full redraw draws them.
- **Fix: moving across emptied the window for seconds.** When the cursor went past the window's
  side (a join, the arrows, the page box dragged, a view chosen), the whole window was drawn
  again, frame and all; on 64K that let the fonts go and read the UI Library back from the disk.
  Now only the ruler and the text are drawn (gw_hmove).
- **Moving across draws the page once:** the window's new place across is worked out before
  drawing, not after a first draw at the old place (a join at a line's end on the full page:
  about half the time). The cursor now shows after such a move (it did not).

## TigerWRITE 0.032 (with TIGER 0.634)

- **Speed: a line table and scrolling by rows.** Each line drawn is recorded (its start, ruler,
  font, style and row); every 8th line is also kept as a checkpoint, so a draw starts from the
  nearest checkpoint, not the top of the page. A click finds its line in the table; up and down
  inside the window move the cursor by one line (2.5 s before, under 0.13 s now). Past the
  window's edge, the screen moves up or down by one line's height and only the new line is drawn:
  0.5 to 0.9 s, where it was over 5 s. Checked against a full redraw, at the top and deep in a
  full page and in a new mixed page ("Mixed Page", tools/gwdoc.py mixed(), a test hook only), on
  64K and the MOOH.
- **TigerWRITE's code in two parts:** the page and editing code ("TW Code", in System) is let go
  while the File Selector is up and read back after, so on the MOOH the File Selector has room
  again.
- **On the MOOH the page is held in a block of its own** (28 pages at $6000, the window's room
  while TigerWRITE runs; the system font is copied in), not the 2 pages the pool had left, which
  cut long pages off. A document's fonts are loaded before it is drawn.
- **Fix:** a click in the text could close the document (also in 0.031): the close box is now
  tested by TigerWRITE itself.
- **Fix (64K):** after a document was opened, the title bar was missing and keys typed after it
  were lost: the idle Font Library lay in the middle of the room the UI Library needed. It is
  let go before the title is drawn.
- Still to do: on 64K, the menu-bar clock is not drawn while large fonts are held (the UI
  Library is let go for them).

## 0.634

- **Fonts on 64K:** the Font Library builds its list of fonts before File Tools is let go (the
  list is read with File Tools' FindFTypes; fonts were missing on the 156K disk); when the pool
  is short it lets the UI Library and File Tools go and, if still short, takes a smaller buffer.
  New call FN_HAVE (does the library hold this font?).
- The Kernal's symbols for programs add ft_desc, fn_desc, mm_pg_test, mm_pg_use and wl_reserve;
  wl_reserve keeps the MOOH window's pages out of the pool while a program uses them.
- mkdsk: `--file SYSTEM:NAME=PATH` puts a file in System.

## 0.633

- **The port question reworded, as wrote it** (2026-11-14
; "Don't show this again" kept): its buttons Settings (a button of its own,
  art/button.py, answering YES: the Joystick panel opened from Sound, kept open from Joystick)
  and Cancel. The box now fits the smaller default size; the tick box one column in.

## 0.632

- **The windows' bottom corners round again** (2026-11-14): UI_STCLR, the status
  line's clear (the deskTop's window and Notepad), whitened the line from one side of the frame
  to the other down to its last row, wiping RoundBox's curve pixels at both bottom corners; it
  now clears from 3 pixels in on each side (the text starts 4 in). Same size: the UI Library is
  still 3839 bytes (15 pages).

## 0.631

- **The port question in the words, with "Don't show this again"** (
  2026-11-14): asked on OK in Sound (a cartridge
  newly chosen, the joystick on the Right) and Joystick (the Right port chosen, cartridge sound).
  Yes from Sound: its setting saved, then the Joystick panel opened (as Settings opens a panel:
  utilName, daReply); Yes from Joystick: the panel stays open to swap; No: saved as chosen. The
  tick box (a user icon, filled when ticked) is kept in uiNoAsk ($91FF, bit 0) and TIGER Prefs
  byte 46, read at start-up (cf_load), saved with the panel. `apps/portask.inc`, drawn from the
  panel itself so its table's pointers resolve (they count from the running program's base).
  The Panels module: a note routine returns C set to keep the panel open, U another block to
  save, Y a panel to run after. `iconTab` public to programs (tools/mkvars.py). Not on a CoCo 3.
  Tried: the box, the tick, Yes into Joystick, the tick saved and honoured after a restart.

## 0.630

- **The dialog-box bug from a Settings panel found and fixed** (found 0.623;
  2026-11-14): a panel's dialog box gave DBTXTSTR the text's address, but the Kernal
  reads DBTXTSTR's pointer as an offset from the running program's base (`t_rel`), so the box
  drew whatever was there, sized itself from it, and the deskTop came back with its labels
  blanked. The Panels module now hands its text through registers (DBVARSTR, a2/a3), which are
  read as they are. Tried: the box's text right, the deskTop's labels whole after No and Yes.
- **The port note is a Yes/No box** (2026-11-14): Joystick (the Right port chosen with cartridge sound) and Sound (a cartridge
  chosen while the joystick is on the Right) ask "Right port: cartridge sound ticks. / Use the
  Left port for the joystick?" on OK. Yes moves the joystick to the Left port; from Sound, the
  joystick's block is saved in TIGER Prefs as well (the panel's note routine called with A = 1
  returns U = another block to save). No keeps the choice. CoCo 3: not asked (its ports are
  quiet).
- The Makefile rebuilds the Panels module, Sound and System Info when `apps/panel.inc` or
  `apps/uitabs.inc` change (they were left stale).

## 0.629

- **System Info's box larger** (2026-11-14): 224 pixels wide,
  centred (was 192), so a drive's line ("A: 3.5" floppy, 80 tracks, 2 sides (system)") no longer
  wraps; 4 rows more below the last line; the values' column 10 pixels further right, clear of
  "Extended RAM:"; the height capped at 102 rows, so the box with its shadow is at most
  104 x 29 = 3016 bytes, within the save-under area's 3030. Tried on the 720K disk and the
  360K MOOH disk.

## 0.628

- **Tabs after OS/2 Warp's notebook** (2026-11-14, with a picture of Warp: "ok
  integrate it"; ideas only, TIGER's own drawing): each tab has slanted sides and overlaps the
  next; those behind are drawn right to left, each covering the one on its right, and the front
  one last, on top, open at its foot. When the tabs do not all fit, two arrows at the row's right
  end turn to the tab before or after, and the row starts far enough along that the front one
  shows (tried with long names in System Info). Up to 8 tabs. `apps/uitabs.inc`.

## 0.627

- **The tabs behind closed at their foot** (2026-11-14): each tab behind the
  front one has its foot line drawn again after its name (the name's rows cleared it), and the
  row is a pixel taller, the line a pixel lower, clear of the letters' tails ("y" in System).

## 0.626

- **System Info pages by tabs** (2026-11-14): System, Memory, Drives, Devices across under the title bar ("System
  Info" alone now); no scroll bar; the text the box's full width. The tabs' code is shared
  with the Panels module (apps/uitabs.inc), until the UI Library has room for it.
- Checked in XRoar: each of the four tabs clicked and shown; Sound's tabs; the 360K disk with
  the MOOH.

## 0.625

- **Settings panels: pages as tabs** (2026-11-14, as OS/2's notebooks). A panel whose settings take two or more pages is laid
  out again under a row of tabs ("Page 1", "Page 2", ...) under its title bar: the one in front
  white and open at its foot, a click on another shows its page; no scroll bar. One page: no
  tabs, no bar (0.624).
- The tabs are drawn by the Panels module for now (p_tabs, p_tabhit). In the UI Library, as the
  user asked, they broke the deskTop on a MOOH: 17 pages for the library did not fit the pool
  beside the deskTop there (TODO). Checked in XRoar: Sound's three tabs, a click on
  "Page 2"; the 360K disk with the MOOH draws its deskTop window.

## 0.624

- **No scroll bar when everything shows** (2026-11-14).
  UI_PAGER with one page (B = 0) clears its strip, line and all, and UI_PGHIT then answers
  "nothing" ($FF): every user of it at once (the Settings panels, System Info, Fonts, Notepad,
  the deskTop's window). Checked in XRoar: the Joystick panel (one page) has no bar; Sound (two
  pages) keeps it. Next: pages as tabs (
; "the system info and the settings panel can both use tabs").

## 0.623

- **A note about the joystick port and cartridge sound** (2026-11-14). On a CoCo 2, choosing a
  cartridge for sound (Speech/Sound, Orchestra-90, Games Master) while the joystick is in the right
  port, or moving the joystick to the right port with such sound chosen, shows "Cartridge sound:
  use the Left port" on the line over the buttons; the next OK goes on as chosen. Not on a CoCo 3
  (its ports are quiet: the user). Panels can now carry such a note: a fifth field in each
  panel's block (pn_note, 0 for none), asked on OK before the settings are saved.
- Found: a dialog box (DoDlgBox) opened by a Settings panel, before or after its save, leaves
  the deskTop's drive and Trash labels blank when the deskTop comes back (TODO). So the note is
  a line in the panel for now; the Yes/No question asked for ("ask the user do they
  want to change it or leave it") comes with that fix.

## 0.622

- **BACH.SNG plays** (looked at, 2026-11-14): Music was never refusing it; the test clicked the
  file selector before its list was drawn, so Open went with no file. Found on the way: Music cut
  a long title off mid-word ("Two Part Invention in F Ma"); a title or composer longer than 26
  characters now ends in "..." ("Two Part Invention in F...").
- **The printer and the Trash on one line**, as GEOS sets them along the desk's foot (
  2026-11-11): the printer icon 11 rows lower, y 157 and its label at 186, the Trash's.
- Tried and left out: the sound switched off ($FF23 bit 3) while the mouse reads a stick in the
  right port. Recorded with the Speech/Sound Cartridge, the tick only changed shape (a clean
  0.3 ms gap each frame in place of the comparator's steps), so it is no answer; the left port
  stays the way to a clean cartridge sound (tester notes).

## TigerWRITE 0.031

- **A line down or up past the window's edge draws the window once.** The window's new place
  is found by passes that draw nothing (gw_nd), then the page is drawn there once; before, the
  window was drawn in full at each place tried. About twice as fast on a full page; still slow
  (TODO: the line table and scrolling come next). A test hook for it: TIGER_TEST_GWFULL=1 puts a
  6,900-byte "Full Page" document on a TigerWRITE disk (tools/gwdoc.py full()).

## TigerWRITE 0.030 (with TIGER 0.621)

- **No key lost to a long draw** (2026-11-12: RETURN in 18-point text). Each
  line drawn moves the keys waiting in the Kernal's 16-key buffer into TigerWRITE's own queue
  of 64 (while it handles a key); they are used first, in the order typed, before it gives the
  machine back. Checked in XRoar: 54 keys typed fast (14 a second) at the top of a page, ENTER
  every third key: TigerWRITE 0.029 lost 14 of them, 0.030 none.
- tools/xrdev.py: `ftype`, fast typing (0.07 s a key, `|` for ENTER).

## 0.621

- **The Boot disk** (2026-11-13; 2026-11-14): tiger-0621-156k-35track-boot.dsk, a 35-track disk that is an
  RS-DOS disk and a DragonDOS disk at once (each file system's own tracks marked used in the
  other's map; tools/mkbootdisk.py, boot/bootdisk.asm, bootstub.asm, bootdgn.asm).
  - **Disk BASIC 1.0** (no `DOS`): `RUN"TIGER"` (TIGER.BAS: `LOADM"BOOT":EXEC`). The loader,
    at $0E00, asks for the System disk, reads its track 34 to $2600 with DSKCON, checks "OS" and
    runs it, as `DOS` does. It knows the Boot disk itself and asks again.
  - **Disk BASIC 1.1:** `DOS` on the Boot disk works too (track 34: a stub copies the loader).
  - **The Dragon:** DragonDOS's `BOOT` (track 0, sectors 3-18) shows that TIGER does not run
    there yet (its drivers are to come) and goes back to BASIC; DragonDOS's `DIR` reads the disk
    (an empty directory, its primary and backup tracks).
- **The introduction file:** a "Starting TIGER" section (Disk BASIC 1.1, 1.0 with the Boot disk
  or a type-in starter, the Dragon, hard drives and the CoCo SDC); the disk menu as it is now
  (open, close, eject, utilities); the Boot disk and the shared hard-drive image in the list.
- Checked in XRoar: Disk BASIC 1.0, the Boot disk in drive 1 (`DRIVE 1:RUN"TIGER"`), the System
  disk in drive 0: TIGER started (the Clock panel); the type-in starter likewise; Disk BASIC 1.1
  `DOS` on the Boot disk, `DIR` (BOOT BIN, TIGER BAS); DragonDOS 1.0 and 1.2 on a Dragon 64:
  `DIR` (133632 bytes free), `BOOT`, the message, a key, back to BASIC.

## 0.620 (Kernal 0.965)

- **The deskTop's file list, both known faults fixed** (Known issues since 0.572-0.573):
  - **A big folder is read whole.** Only a folder's first segment on the disk was read, so a
    folder whose directory had grown in pieces lost its later files. The walk now goes on to
    the next segment from the folder's descriptor (DirSeek, Get1stDirEntry, GetNxtDirEntry).
  - **Scrolling back up no longer reads the folder again from its start.** An entry still in
    the Kernal's table (64 entries) is reached at once, backwards too; only a folder bigger than
    that, scrolled back past the table, starts over.
- Checked in XRoar: USER with 103 files, its directory split into three pieces on the disk: all
  103 counted and shown to the last (G100), and scrolled back to the first; 43 files in two
  pieces likewise.

## 0.619

- **Speech ready before the first word** (2026-11-14). A new Sound Library call, SN_PREP ($DE): on a device
  that speaks in TIGER's own voice it has the Speech Library read and its tables made now
  (UICall $E1, SP_PREP); on the Speech/Sound Cartridge it does nothing. Say & Play calls it as
  it opens, so the 2-3 s wait comes while its box appears and Say starts at once. Checked in
  XRoar: the voice began the moment Say was clicked (it was about 3 s later before).

## 0.618 (Kernal 0.964)

- **The Joystick panel's port takes effect on OK** (2026-11-14). Choosing Left or Right moved the pointer to the other
  stick at once, so the stick in hand could no longer reach OK. The Kernal now reads the port
  in use from its own byte (joyPort, $8495), which InpApply sets; the Joystick panel keeps it
  until OK (the Panels module calls a panel's apply routine with A = $FF on OK), and Cancel
  leaves it as it was. The pointer and double-click speeds still change at once. Checked in
  XRoar: Left chosen, the setting 1 and the port in use still 0; after OK both 1.

## 0.617

- **No more buzz while Music or Say & Play is open** (2026-11-14). The CoCo's own sound and the
  Orchestra-90 drivers switched the sound on when the device was opened and left it on until it
  was closed; meanwhile the mouse's joystick reads, 60 a second, set the DAC and were heard as a
  60 Hz buzz. The sound ($FF23 bit 3) is now on only while a note, a song or speech plays (the
  CoCo 3's timer driver too). Checked in XRoar: Music open with a song, idle before and after
  it: silent (it was a steady buzz); the song the same as before; Say & Play speaks.

## 0.616 (Kernal 0.963)

- **CoCo SDC support** (2026-11-14). A new driver, SDC (drivers/sdc.asm, in System, loaded at
  start-up like IDE), reads and writes an SD card image's sectors by number through the SDC's
  command mode ($FF40 = $43, the LSN at $FF49-$FF4B, $80+n read / $A0+n write at $FF48, the
  data two bytes at a time at $FF4A-$FF4B). It waits on the busy and ready bits as real hardware
  needs. Settings > Drives offers "CoCo SDC image" as a drive kind; the first such drive is the
  SDC's drive 1, a second its drive 0. It is a hard drive like IDE: TIGER can run from it and its
  swap file is the one used. The floppy side of the SDC (drive 0, a TIGER boot disk) is read by
  the floppy driver as any floppy; the floppy driver's DSKREG copy is now shared (dskReg, $8494)
  so the SDC driver puts the latch back when it leaves command mode.
- At start the driver checks that an SDC is there (in command mode $FF4A reads back its
  response, a floppy controller's sector register reads back what was written); without one the
  drive reports "not found", and no command reaches a plain floppy controller.
- New disk: tiger-0616-156k-launch-cocosdc (boots from the SDC's drive 0, drive C the SDC's
  drive 1). **One hard drive image for every interface** (2026-11-14): the 15MB
  tiger-0616-15mb-harddrive.vhd serves IDE, DriveWire/FujiNet and the SDC as it is (the drive
  kinds come from the launch disk; the SDC mounts a .VHD of 256-byte sectors, as NitrOS-9's own
  SDC images are). A 2MB copy is for XRoar only (its CoCo SDC reads an image as a floppy: at
  most 256 tracks of two sides, 2.3MB, by a .dsk name).
- Checked in XRoar (the CoCo SDC cartridge, the 2MB image): TIGER started from drive C, an image made for IDE used as it is, a file
  dragged to the Trash there (the image changed, read back with tools/rbf.py); a machine with
  no SDC and the drive set to SDC still starts.

## 0.615

- **Settings made while running from a hard drive now hold at the next start** (the TODO's
  "hard-drive start-up drives fix"). Settings' panels and Drives saved TIGER Prefs on the system
  drive (the hard drive), but start-up reads it from the launch disk in drive A, so the hard
  drive's copy was never used. They now save it on both; if the launch disk is not in drive A,
  that copy is skipped without a word (the hard drive keeps them). Checked in XRoar: the launch
  disk and the 15MB hard drive, Settings > Sound set to the female voice, both copies changed.

## 0.614 (Kernal 0.962)

- **The keyboard is a driver** (2026-11-13). Each 60th the Kernal asks the keyboard
  driver for the keys down, in the CoCo's own matrix layout (a "virtual CoCo keyboard"); the
  Kernal does the rest as before (SHIFT, CLEAR's shortcuts, repeat, the keyboard mouse). The
  CoCo's matrix is built in and is the default; a driver for the Dragon's keyboard or an XT/PS/2
  adapter is put in with the new TIGER call KeyDriver, and can also hand in keys the CoCo does
  not have. docs/drivers.md; tools/test_kbd.py (in `make tests`).
- **VM Test and Font Test are on a test disk of their own** (2026-11-14): -720k-80track-tests in the release.

## 0.613 (Kernal 0.961)

- **The self-tests all pass again** (`make tests`; 2026-11-14).
- **A floppy read that never finds its sector no longer freezes the computer.** On the first
  try the driver waited for the chip, and if the command ended without a byte (a sector not
  found, a bad disk) it still armed HALT; the status read had already cleared INTRQ, so HALT
  was never let go. It now goes straight to the error, and the retries and the "sector not
  found" box follow as they should. Found by test_disk.
- The tests brought up to date with the system (the Kernal's file .KERNAL, File Tools' calls,
  the system font as a file, the pool at $2800); test_fdc.bin made by `make tests`.

## 0.612 (Kernal 0.960)

- **TIGER speaks on every sound device** (2026-11-13;
  2026-11-14). A new as-needed library, the Speech
  Library (`apps/speech.asm`, 9.6K, the file "Speech" in System), is TIGER's own voice: SN_SAY
  now speaks on the CoCo's own sound, the Orchestra-90 and a CoCo 3's sound as well as on the
  Speech/Sound Cartridge (which keeps its own voice). Only the Games Master Cartridge has none.
  - Text to sounds by TIGER's own spelling rules (`speech/rules.txt`, 627 rules: the most used
    of 1115 written; 92% of common words come out right), short words with no vowel spelled out
    (TV, CD), digits said, commas and full stops as pauses.
  - The sound by formant synthesis: three sine oscillators at a sound's three formants, reset at
    each pitch period (a buzz) or at random moments (a hiss), through loudness tables, summed into
    the DAC 11,775 times a second; the sounds glide into each other over 10 ms frames. Nothing
    from the SP0256's ROM or from any commercial speech program.
  - `tools/mkspeech.py` makes its tables and is its model; `tools/test_speech.py` runs the
    library in the 6809 simulator and checks it against the model sample for sample (in
    `make tests`). An offline speech recogniser was used to tune it.
  - Interrupts are off while it speaks (the pointer rests); the clock is put right after. A key
    or a button stops it. A CoCo 3 is slowed to the CoCo 2's speed meanwhile. Nothing is said
    for a moment the first time (the library is read from the disk).
- **Settings > Sound: TIGER's voice** (male or female) **and its speed** (normal, slower,
  faster), shown for the devices that use it (2026-11-14: not the Speech/Sound
  Cartridge, whose voice is fixed). The Games Master's slot is shown only when the Games Master
  is chosen. Kept in TIGER Prefs 44-45; `sndCfg` moved to $84A1-$84A4 to make room.
- **Say & Play's text made bigger** (2026-11-13): the box is wider and the text is typed
  straight into a three-line area, the words wrapped, up to 120 characters; ENTER says it, LEFT
  takes a character back, CLEAR empties it.
- The Kernal: UICall $E0 up is the Speech Library (the library let go with the others); the
  Toolkit's stub and Autostart moved within the Kernal to make room in its low part.
- Checked in XRoar (the xroar-dev, recorded): the 720K disk on the CoCo's own sound (male
  and female), the Orchestra-90, a CoCo 3, the Speech/Sound Cartridge (its own voice), and the
  360K disk with the MOOH.

## 0.611

- **The Games Master Cartridge no longer stops the computer** (2026-11-13). The GMC's chip is at $FF41, which in the floppy
  controller's Multi-Pak slot is the controller's own latch: with the GMC's slot left at "no
  Multi-Pak" (or set to the floppy's slot), the first byte for the chip turned on the
  controller's HALT and the computer stopped as Music opened. The GMC driver now looks first
  (its find): if the floppy controller answers in the slot chosen (its WD1793's track register
  written and read back), the GMC is not used and the Sound Library goes on to the next device
  (the CoCo's own sound).
- Checked in XRoar (the xroar-dev with the Speech/Sound Pak firmware): the GMC in Multi-Pak
  slot 2, Settings > Sound set to it and slot 2: BACH played on it to the end. Left at "no
  Multi-Pak": before, the deskTop stopped as Music opened; now BACH plays on the CoCo's own sound.

## 0.610

- **The drive icons redrawn as floppy disks** (2026-11-13; drives drawn from
  mock-ups were tried first, then: "can you just make them a 3 1/2 and 5 1/4 floppy disks?"):
  each disk now has its own shape. The 5 1/4" disk is square, with its label at the top left,
  the hub hole and its ring, the index hole, the head slot and the write-protect notch in its
  right edge (it had the 3 1/2" disk's clipped corner before). The 3 1/2" disk has the clipped
  corner, the metal shutter with the disk showing through its window, and the label. The
  current drive is drawn filled, as the hard drive's is. (art/drive_icon.py)
- **The drive icons' shadows are dithered** (2026-11-13): two
  dots deep, every other dot, so the black (current) drive stands apart from its shadow. The
  three shapes are a dot smaller to leave it room in the 24 x 21 icon.
- Checked in XRoar: the 156K disk with two drives (both 5 1/4", the current one filled) and the
  720K disk (3 1/2").

## 0.609

Disks (2026-11-12):

- **The Calculator is back on the 156K OS disk** (it was on the Productivity disk in 0.607); the
  OS disk has 11K free. The Productivity disk keeps Tora, Music, Say & Play, Sprites, the Sound
  Library and BACH.SNG.
- **A Music and Sound disk, for in-house use only** (156K, drive B, not bootable; never in the release
  set): Music, Say & Play, the Sound Library and 13 DeskMate songs, Tandy's arrangements from the
  user's Personal DeskMate 2: Bach's Minuet (BACH.SNG), Alla Turca, Jesu Joy, Canon in D, Minuet
  in G, Sonatina in D, Polonaise Op. 53, The Entertainer, Maple Leaf Rag, Original Rags,
  Praeludium and Allegro, Happy Birthday and a Christmas medley. None of the 9 copyrighted songs.
  101K free.
- Checked in XRoar, two drives: the Calculator from the OS disk; the Music and Sound disk opened in
  drive B, its 13 songs listed, Music and Say & Play in the apps menu, Alla Turca played (the
  Sound Library found on drive B).

## TigerWRITE 0.029 (TIGER 0.608, no change to the system)

- **Justified text (FULL)**: each line of the paragraph but its last is drawn from margin to
  margin, the room left shared among its spaces (a dot more for the first ones when it does not
  divide evenly); spaces at a line's end are not widened. Clicking and the cursor follow the
  wider spaces. Tabs are not yet taken into account (geoWrite justifies only after a line's last
  tab).
- Checked in XRoar, the 156K TigerWRITE disk: a two-line paragraph set FULL, its first line
  reaching the right margin, its last set left.

## TigerWRITE 0.028 (TIGER 0.608, no change to the system)

- **The boxes under the ruler can be clicked** (the TODO, as geoWrite's): LEFT, CENTER,
  RIGHT, FULL and the spacing 1, 1.5 and 2 set the cursor's paragraph. A paragraph's settings
  are a ruler at its start, and one ruler holds until the next; a paragraph without its own gets
  a copy of the ruler in force with the change, and the paragraph after it, if it has none, a
  copy of the old one, so only the cursor's paragraph changes (as geoWrite's documents have it).
  FULL is still drawn as LEFT.
- **Line spacing is drawn**: 1.5 leaves half a line more under each line of the paragraph, 2 a
  whole line (not in the 63-column view, which shows the text as a terminal would).
- **The boxes show the cursor's paragraph** (they showed the first paragraph on show), and change
  as the cursor moves.
- Checked in XRoar, the 156K TigerWRITE disk: four paragraphs typed; CENTER, RIGHT, 2 and 1.5 each
  changed only the paragraph clicked; the boxes followed the cursor down and up; DOWN and UP
  step over a double-spaced paragraph's extra rows.

## TigerWRITE 0.027 (TIGER 0.608, no change to the system)

- **The page box's mark can be dragged** (the TODO item, from geoWrite 64): press on the
  box right of the menus, and the mark follows the pointer; let go, and the window moves to where
  the mark is on the page. A click on the box moves it there at once. Across only: the box's
  rows show the first 64 lines, and the window's top is still moved with UP and DOWN. In the
  63-column view (the page's whole width) the box does nothing.
- Checked in XRoar, the 156K TigerWRITE disk: the mark dragged right (the ruler then at 3 to 5
  inches), and a click at the box's left brought the page back.

## TigerWRITE 0.026 (TIGER 0.608, no change to the system)

- **"Save the changes to <name>?"** (2026-11-12) before quit, close, a new document and
  open, when the document has changed since it was last saved: Yes saves it (an untitled one
  asks its name first; cancelling that box cancels the quit), No throws the changes away, Cancel
  goes back to the document as it was. A page written to the pool marks the document changed.
- Checked in XRoar, the 156K TigerWRITE disk: the box shown; Cancel kept the document; Yes asked
  the name and the file was on the disk afterwards.

Looked at, nothing to do (the item 2, 2026-11-12: Format and Verify onto the I/O Library):
Format and Verify already call the Kernal's ReadLSN and WriteLSN themselves; what they would share
through the library is about 100 bytes, less than the calls to it would cost. They stay as they are.

## 0.608 (Kernal 0.959)

Memory (2026-11-12: the TODO's memory items first):

- **A desk accessory takes File Tools' and the UI Library's room before the deskTop's**
  (kernal.asm lda_new): on a 64K CoCo 2 the deskTop, File Tools and the UI Library left 4 pages,
  so Settings and every panel sent the deskTop away and read it back (seconds each, and until
  0.606 the panel chosen was lost). The two libraries go first now and are read again when next
  called; Settings and a panel open over the deskTop as before 0.600.
- **The deskTop's size is checked at build** ("deskTop: 55 of 56 pages"): on a MOOH the program
  area is $2800-$5FFF, 56 pages, under the library window; a page more and it no longer fits
  beside the window. It is 55 now (the 16.6K of the plan went with the file list's rework in
  0.572), so the icons and the trash code stay where they are.
- Looked at, nothing to do: **Tora's frames in VM**: on a MOOH or a CoCo 3 the Disk Cache keeps
  every sector read once in extended RAM, Tora's frames too, so a frame is read from the floppy
  once only already. **The library window from swap on a stock 64K CoCo 2**: the window is 8K
  and the libraries it would hold are 6.5K, so it would cost room, not save it. **System Info
  through VMInfo**: VMInfo counts the swap files' slots with the RAM blocks, and System Info
  shows them apart; it stays as it is.
- tools/test_mooh.py brought up to 0.600 (segment 3 goes back to what the library window shows).

## 0.607 (Kernal 0.958)

**The Productivity disk** (2026-11-12): a 156K, 35-track, single-sided disk named Productivity, for drive B. It
holds Calculator, Tora, Music and Say & Play (in Applications), the Sound Library and Sprites
(in System) and BACH.SNG (in USER); 116K is free for songs and documents. It has no Kernal
(the boot track is there, but there is nothing for it to start), no TIGER Prefs, no fonts.

- The 156K OS disk no longer carries Calculator, Tora or Sprites: 16K free (it was full). It
  keeps Notepad (its notes file is on the system disk) and gains the Sound panel (Settings
  looks for panels on the system drive).
- **The Kernal finds a library on a program's own drive** (kernal.asm mdl_find): a library
  not on the system drive is looked for on the drive that was current when it was called, so
  Music on drive B uses the Sound Library beside it, and Tora its Sprites.
- tools/mkdsk.py: a disk with no Kernal still gets its folders (it got none).
- Checked in XRoar: the 156K OS disk in drive A, Productivity in drive B; Music opened BACH.SNG
  from B and played it on the Speech/Sound Cartridge; Tora ran; the 360K disk with the MOOH
  unchanged.

## 0.606 (Kernal 0.957)

The sound drivers (2026-11-12; "The Coco 3 will have to have its own software driver"). Every song and
note now plays on whichever device there is:

- **The CoCo's own sound** (apps/snd_soft.asm): three square voices made in software on the 6-bit
  DAC, 8860 samples a second, a loop of exactly 101 cycles with no branch in it. Interrupts are off
  while it plays (the pointer rests); the loop watches the VSYNC flag and between two samples calls
  the manager's tick (the keys, the buttons, the song), then moves the phases on by the samples
  that pause cost, so the notes stay in tune (measured within 0.02 of a semitone). The 60ths that
  went by are given back to the Kernal afterwards (the new AddTicks call): the clock keeps time.
- **The Orchestra-90/CC** (the same engine): its two 8-bit DACs, voice 0 left, 1 right, 2 both.
- **The Games Master Cartridge** (apps/snd_gmc.asm): its SN76489 at $FF41, its Multi-Pak slot
  selected for each write; notes below its 122 Hz floor an octave up.
- **A CoCo 3's own sound** (apps/snd_c3.asm): the same three voices, made by a FIRQ from the GIME's
  timer (3.58 MHz, every 404 counts), so they play in the background: interrupts stay on, the
  mouse moves while a song plays.
- **Settings > Sound** (apps/sndset.asm, a new panel and icon): "found by TIGER" (the Speech/Sound
  Cartridge if it answers, else the computer's own sound), or the Speech/Sound Cartridge, the
  Orchestra-90, the Games Master Cartridge (with its Multi-Pak slot) or the CoCo's own sound: the
  last three cannot be detected. Kept in TIGER Prefs (42-43) and in the Kernal (sndCfg, $8494).
  The Settings box keeps two rows of four: System Info (also in the geos menu) gave its place.
- Checked in XRoar: the Minuet in G on the DAC, an emulated Orchestra-90 and Games Master
  Cartridge, and a CoCo 3, each against a reference made from the same rules (in time and in tune
  to the end); the clock after a song on the DAC matches the cartridge's to the second.
- **Fix (since 0.600):** a settings panel chosen in Settings did not open on a 64K CoCo (nor with
  the MOOH). Settings no longer fits beside the deskTop, File Tools and the UI Library, so the
  deskTop was let go for it, and read again when it closed, which forgot the panel chosen. The
  deskTop now runs the panel when it starts again (the answer, daReply, cleared at start-up).

## 0.605

The sound manager (2026-11-12). The Sound Library (apps/soundlib.asm, include/soundlib.inc) is now the one
way to sound: SN_OPEN tells the voices and what the device can do; SN_NOTE plays a piano key on a
voice; SN_RUN sounds the notes for a time; SN_SONG and SN_PLAY read and play a DeskMate song. A
driver is a table of routines; the Speech/Sound Cartridge's is the first (apps/snd_ssc.asm).

- **Songs play as written:** repeats, first and second endings, tempo changes. The score's own
  section gives each bar's length (in 96ths of a whole note), which places every mark in time; a
  plan of segments is made from them, and a repeat goes back to a snapshot (no search from the
  start). The odd length codes are settled: triplets and double dots (docs/deskmate-sng.md).
- Music and Say & Play use it: Music's Slower / Faster scale every tempo in the song; a click or
  a key stops a song (a press already held when it starts does not).
- Checked in XRoar against a reference made from the same rules: the Minuet in G and the
  Entertainer keep time to within a 20th of a second to their ends.

## 0.604 (Kernal 0.956)

Kernal space for the sound manager: only sprite 1 is drawn, so only its picture is kept (the other
seven sprites' 448 bytes were stored and never used). The low part has 454 bytes free.

## 0.603

Music plays DeskMate's songs properly (apps/music.asm; the Personal DeskMate 2 songs, checked
against all 22; docs/deskmate-sng.md rewritten):

- Every note: a length byte with bit 7 set, its length in bits 0-4 (bits 5-7 are the score's
  beaming). 0.601 played only the plain ones and skipped the beamed.
- The pitch from bits 0-5 (bits 6-7 are the accidental the score shows), plus 12: DeskMate's
  numbering is an octave below the piano's. The Sonatina's bass was down at 55 Hz, a buzz.
- The file's tempo ($11nn), to the nearest of 17 tempos (40-230); none: 120.
- Songs up to 4.25K (the Sonatina is 4.1K).

Not yet: repeats, tempo changes later in a song, the odd (triplet) lengths exactly.

## 0.602 (Kernal 0.955)

The mouse driver keeps the sound's source (Kernal 0.955). On the CoCo, PIA0's CA2 and CB2 choose
both the joystick axis that is read and the sound mux's source; the mouse read them every frame
and left them on a joystick axis, so the Speech/Sound Cartridge (the mux's cartridge input) was
never heard: Music and Say & Play were silent on real hardware too. `m_read` now puts them back
after reading the axes (kernal/mouse.asm; room from `m_zone` shifting its mux bits out, and the
keyboard mouse's calls to `kms_held` through a near `m_kh`).

Found with the patched XRoar's Speech/Sound Cartridge rewritten from Tandy's Service Manual (an
AY-3-8913 now, and its status bits as the manual gives them): Music's Bach recorded in the right
key (F3 at 174.5 Hz). A 60 Hz tick stays: the mux is on the DAC for the read's few microseconds.

## 0.601

Music, a desk accessory that plays Tandy DeskMate songs (.SNG) on the Speech/Sound Cartridge
(apps/music.asm; 2026-11-12, with BACH.SNG from PC DeskMate). The format, decoded from
that file, in docs/deskmate-sng.md.

- A song is a plain file picked in the File Selector, read whole (up to 4K). Its title and
  composer are shown; each voice plays on one of the cartridge's three tones.
- Play, Slower and Faster (60-200 quarter notes a minute; 120 to start), Open, OK. A click or a
  key stops it. Without the cartridge it says so and closes.
- A register already holding a value is not sent again (each byte waits on the cartridge).
- mkdsk.py `--file USER:NAME=PATH` puts a plain file in USER as it is: BACH.SNG on the 720K and
  360K system disks (songs/BACH.SNG).

Not heard here: the patched XRoar's Speech/Sound Cartridge has no sound generator. Timing checked
with the register writes stubbed: the voices stay together and the piece ends on time (51 s at 120).

## 0.600 (Kernal 0.954)

The library window (TODO item B, its second part; 2026-11-12). With a MOOH or a CoCo 3 and 8 or more free blocks, two more 8K blocks
hold libraries, run from the window $6000-$7FFF (kernal/fontx.asm `wl_load`, `wl_go`):

- Group A (one block): File Tools, the I/O Library, the Font Library, the Sound Library.
  Group B (the other): the UI Library. A library is read into its block the first time it is
  called, as before, and the gate maps the block in for the call and puts back what the window
  showed (`win3`), so a library may call another in the other block. Libraries that call back
  into a program (Toolkit, File Selector, the panels, the VM Manager) stay in the pool.
- The pool's pages $6000-$7CFF are taken for the window only while window libraries are loaded
  (not a fixed program limit), and given back at EnterDeskTop. Without the blocks, or with no
  room, a library loads into the pool as ever.
- The system font is copied into each block at $7D00, and again when "System Font" is read at
  start-up (File Tools takes the window first: the Clock's title and buttons were blank).
- The disk cache, the VM Manager and the save-under put back `win3`, not the CoCo's own RAM.
- The gate keeps the caller's carry (a `CMPA` lost it: the save-as dialog never opened).
- To fit the Kernal: FindFTypes, BldGDirEntry and GetFreeDirBlk moved into File Tools
  (routines 11, 14, 15). The Font Library's FN_LIST copies into the caller's buffers.

Tested with and without the MOOH: start-up (the Clock), Empty Trash (720K and 360K), Duplicate,
Fonts, Say & Play with the Speech/Sound Pak, TigerWRITE save-as on 156K, 360K and 720K.

## 0.599 (Kernal 0.953)

**Tandy's Speech/Sound Cartridge** (2026-11-12).
- **The Sound Library** (apps/soundlib.asm, include/soundlib.inc; 491 bytes): an as-needed
  library, IOCall $C0 up (Kernal 0.953: $80-$BF the Font Library's, $C0 up this one's).
  SN_OPEN finds the cartridge (reset, then it must answer within half a second; with none the
  bus floats and it never does) and switches the CoCo's sound to it; SN_SAY speaks a text (cut
  at spaces into the cartridge's 60-character parts); SN_REG sets a sound generator register
  ($AF, register/value pairs, $FF); SN_QUIET, SN_STAT, SN_CLOSE (all quiet, the sound as it
  was). From the cartridge's User Guide. EnterDeskTop quietens it before letting it go.
- **Say & Play** (apps/sayplay.asm), a desk accessory: type a line and Say it (or RETURN); click
  the eight keys (C to C) to play notes; Tune plays the start of Beethoven's "Ode to Joy". With
  no cartridge it says so. On the 720K and 360K system disks (not the 156K: full).
- tools/xrdev.py `--ssc`: the cartridge in Multi-Pak slot 1 (the patched XRoar).
- Tested in XRoar: the cartridge found, and not found without it; every byte sent checked
  (a key: $AF, tone A's period, mixer, amplitude 15, then 0; Say: $FF, the text, RETURN; Tune:
  the 15 notes; OK: amplitudes 0, $FF, $00). Not heard: the patched XRoar fakes the speech (a
  buzz) and has no sound generator. Not tried on a real cartridge.

## 0.598 (Kernal 0.952)

**Fonts in extended RAM: the library window, its first part** (2026-11-12; TODO item B). Kernal 0.952, kernal/fontx.asm.
- **With a MOOH (or a CoCo 3's extra RAM) the Font Library keeps its fonts in two 8K blocks of
  extended RAM, not in the pool.** A font there is read through the window $6000-$7FFF: the
  Kernal maps its block in only while it draws or measures a character, interrupts held, and
  puts the CoCo's own RAM back at once. So a program may still lie under the window. TigerWRITE
  on a MOOH no longer gives the fonts 6-16 pages of the pool; a font is read through pool pages
  only for the moment it takes. Up to 8 fonts are kept (was 4); when the blocks are full the
  one used longest ago is emptied. Without extended RAM nothing changes.
- New Kernal variable t_fblk (direct page $BF: the current font's block), kept by dialogs, desk
  accessories and the Toolkit's font save with the other font variables (they copy 16 bytes
  now, was 15). New calls for the library: fx_load, fx_put (fx_n, fx_b0: its blocks; taken at
  start-up before the disk cache and virtual memory count theirs).
- **DeleteFile, FastDelFile and FreeFile moved into File Tools** (routines 9, 10) to make the
  Kernal room; the deskTop's Empty Trash, File Copy and the Toolkit call them as before.
- Fixed in passing: the library set ReadRecord's address before opening the file (it held only
  by luck).
- Tested with and without the MOOH: Font Test (all eight fonts, the blocks filled and emptied),
  TigerWRITE typing, the File Selector over a document and typing after, a document opened from
  the deskTop, quit and opened again; Empty Trash (the 8 sectors given back). Identical pictures
  either way. Not tested: a CoCo 3.
- Still to do for item B: libraries' code run from the window (the bigger part).

## 0.597

The Font Library, second step (1168 bytes, 5 pool pages).
- **Fixed: a font numbered above 255 was never found** (Manx, 600: its text showed in the system
  font, in TigerWRITE too since 0.012). The library kept each file's number in a byte; it keeps
  the whole ID word now (ten bits of number), taken from the file's own size table.
- **FN_SIZES** (new): D = a font's ID word, X = 16 bytes: the point sizes its file holds. For
  the font menu.
- **FN_LIST** gives ID words (size 0), not number bytes; **FN_FIND** as before.
- **Fixed: the module's last three bytes** (the CRC's place) were the end of its names table;
  three bytes of their own now.
- include/fontlib.inc says it: a call that reads the disk does not keep r0-r15.
- **Font Test** (apps/fntest.asm; `make build/coco2/fntest.dsk`: the 720K disk and it): every
  font on the disk by FN_LIST, its ID word by FN_FIND from its name, its sizes by FN_SIZES, a
  line in its first size by FN_USE. All eight show as they should.
- The Fonts accessory stays as it is: it shows each size once and gives its room back at once,
  beside the deskTop, where the library's kept fonts (6 pages at least, and its own 5) do not
  fit - what 0.554 took out of it.
- Not done: the fonts in extended RAM. Through virtual memory as it stands, a CoCo 2 needs an
  8K frame of the pool (32 pages) and the VM Manager (11) to see one page - more than the fonts
  take now (16). It needs the library window (TODO item B): the MOOH's memory mapped, not copied.

## 0.596 (Kernal 0.951)

**The Font Library** (2026-11-12; system-level work goes before an application's).
TigerWRITE's own font manager is now a library of the system's, apps/fontlib.asm ("Font Library",
1075 bytes), beside the UI and I/O libraries; it answers to the Kernal and works beside the
display driver, not under it.
- **Calls** (include/fontlib.inc; `FONT FN_USE` = JSR IOCall / FCB $80+n): FN_USE (D = a font's
  ID word, number x 64 + point size: made current, read from its GEOS font file the first time,
  kept in pool pages with the others, the one unused longest dropped for room; carry set and the
  system font if it cannot be had), FN_DROP (the fonts held given back), FN_FIND (r0 = a name:
  its ID word), FN_LIST (the disk's fonts: names and numbers).
- **Kernal 0.951:** IOCall numbers $80 and up go to the Font Library (fn_desc); the fonts' pages
  are the Kernal's to know (fn_buf, fn_pg) so tk_unload (EnterDeskTop) gives them back with the
  library. 63 bytes.
- **TigerWRITE 0.025** calls it (pl_font, gf_drop): 8154 bytes, was 9087: 32 pool pages, was 36;
  the library takes 5 when loaded.
- Tested: the TigerWRITE boot disk (typing, RETURN, delete, save, next page: the same pictures
  as 0.595), the 720K disk (document opened from the deskTop, quit, opened again), the 360K disk
  with the MOOH. FN_FIND and FN_LIST are not called by anything yet: untested.
- On the disks: the 720K and 360K system disks, TigerWRITE's three; not the 156K system disk
  (no fonts on it).

## 0.595

TigerWRITE 0.024: a key's redraw stops where the page below is unchanged. TigerWRITE keeps
where each line on show starts and its row (gl_tab, 24 lines); every character put in or
taken out moves the places after it (gl_adj). A redraw after a key goes from the cursor's
line down and stops at the first line below it that starts where it did, on the row it
did: that line and all under it are as they stand. So a word wrapping in one paragraph no
longer redraws the paragraphs under it (and no longer the page box and the boxes row when
the cursor is in the window's first two lines). RETURN, and a delete that joins two
paragraphs, still draw to the window's bottom (the lines below move), as geoWrite 64.
Checked against a full redraw: the same picture.

## 0.594

TigerWRITE 0.023, after geoWrite 64 was run in VICE and its redraws measured (
2026-11-11):

- What geoWrite 64 does (frames taken 20 ms apart, compared with the screen before the key):
  a letter at a line's end: only the letter's cell and the cursor; a letter or DEL inside a
  line: that line from the edit to its end, blanked then drawn left to right, nothing to its
  left; the cursor moved: only its mark; RETURN inside a paragraph: from the cursor's line to
  the window's bottom, a line at a time - each cleared and drawn, the lines below left as
  they were until their turn - nothing above.
- TigerWRITE did the first three so since 0.022. Now the fourth too: the window is no longer
  blanked before a draw; each line's rows are cleared as that line is drawn, and what is left
  under the last line at the end (gr_clr). The same for a whole-page draw.
- tools/vicegeos.py: the script that drives GEOS 64 in VICE (pointer and clicks through the
  remote monitor, keys through xdotool, screenshots).

## 0.593

TigerWRITE 0.022 (2026-11-11: the flicker - "mask off the updates up to 2 or 3
characters if it's a small edit, but a larger one... the area of the screen that only needs
the edit and not the whole thing", as Tora, the deskTop and some boxes do):

- A key within a line draws that line only from the character before the edit to its end
  (ed_from: what stands before is left on the screen; it was the whole line cleared and
  drawn). A centred or right-set line is still drawn whole: all of it moves.
- The cursor moved (arrows, a click) draws no text but the end of the line it left, to take
  its mark off: the new place is found with nothing drawn (gw_nd) and the mark put there. It
  was the whole window, three times over for a click or UP and DOWN. The window is drawn only
  if it has to move.
- When a line's break moves (a word wraps, ENTER, a paragraph joined) the window is drawn from
  the line before the cursor's down (gw_rfrom), not from its top; the ruler's boxes and the
  page box are left alone.
- Seen working: typing, deleting and moving at the start of a line, in a paragraph and after a
  tab; UP and DOWN; ENTER in a paragraph, then the two halves joined again by deleting.
- FIXED, in the disks sent as 0.591 and 0.592: a document that was OPENED was still taken for
  the untitled one (gw_unt left set), so saving it asked "Save the document as:" and page >
  next did nothing. (Found when quitting after an edit showed the name box.)
- FIXED: started from the deskTop, TigerWRITE had no room for a document's fonts and showed
  the system font (since 0.592's growth): the deskTop stays in memory behind a program it
  starts, with the modules it loaded. TigerWRITE now takes that room at start (dt_evict,
  tk_unload); the deskTop is read again when it quits.

## 0.592 (Kernal 0.950)

(2026-11-11: TigerWRITE is not for the 156K system disk; "a trimmed down self
booting 156k disk simply called Tigerwrite. only the essentials... no Tora, notepad. not even
desktop. maybe a 24k swap but that's it".)

- TigerWRITE's 156K disk (tigerwrite156.dsk) is named "TigerWRITE" and carries only what
  TigerWRITE and the start-up need: TigerWRITE, Clock and Panels (the clock's box at start),
  Toolkit (the boxes' text field), File Tools (saving), File Selector, UI Library, I/O
  Library, Video, the three fonts and the sample. Off it: VM Manager, Swap Files, Disk Cache.
  No swap file: nothing on the disk swaps (TigerWRITE does not use virtual memory yet), and
  24K would leave 17K for documents where there is 41K.
- tools/mkdsk.py: --swap -1, no swap file at all (0 still makes the one-sector stub). The 156K
  system disk is made so and builds again (it was a sector short).
- Kernal 0.950: dataFileName cleared at start-up. A program started by Autostart (no deskTop
  to clear it) found whatever was in memory there: TigerWRITE 0.021, which opens the document
  named in it, said "This document could not be opened" at once on its own disk.

## 0.591

From the first test of the 720K disk (2026-11-11):

- The File Selector (apps/fsel.asm) lists ".." first in any folder but the top one - open it
  (double-click, Open, or RIGHT) for the folder above - and, in the top folder, the other
  drives ("B: drive"), to go to them: "like on modern systems". (It could already go up by a
  click on the path line's folder and change drive by its drive box, which nothing showed:
  TigerWRITE started from the Applications folder listed no documents and offered no way
  out.) The drives are those set in Settings (one, unless set otherwise).
- TigerWRITE 0.021: a document opened on the deskTop starts TigerWRITE with it. TigerWRITE's
  class is its documents' ("Write Image V2.1": tools/mkdsk.py, APP_CLASS), which is how the
  deskTop finds a document's program; TigerWRITE opens the name the deskTop leaves in
  dataFileName. (It said "Application not found for this document".)
- Known: the 156K system disk (tiger156.dsk) does not build: "no room for .swap" by a sector;
  File Tools and the File Selector grew. To be settled.
- Known: the deskTop looks at 4 files of the class at most for the program (ao_find), so a
  folder search that meets 4 documents first does not find it.

## 0.590

TigerWRITE 0.020 (2026-11-11: with no document open TigerWRITE looked frozen - no
cursor, no page box, keys ignored - and file > new was not built):

- TigerWRITE starts with an empty document, "Untitled", to type on at once; so do file > new
  and file > close (and an open that fails). It is one page in memory, a ruler and the system
  font, not yet a file.
- Saved the first time (file > update, or when it is closed changed) it asks "Save the
  document as:" and makes the file: a geoWrite document (class "Write Image V2.1"), then
  writes the page into it. No name given: not saved.
- File Tools, routine 8 (tk_newrec): a new, empty record file in the current folder - TIGER's
  block of the name and type, a header block filled from the caller's list, the record table
  - the first file a TIGER program makes of its own. MakeDir's descriptor code is shared.
  (Called through the Kernal's gate, ftg_ix, as the Kernal's own entries do: no new Kernal
  entry; the Kernal is unchanged.)
- Seen working: start, type, file > update, the name typed, the title changed; the disk booted
  again: the new document in the File Selector's list, opened, its text there.
- Known: an untitled document has one page (page > next does nothing until it is saved); a
  page cannot yet overflow into a new one.

## 0.589

TigerWRITE 0.019 (2026-11-11):

- The page is in pool pages, not in the module: as many as the page needs and 768 bytes or
  more to type in; 4 pages more when typing fills them (new pages, the page copied, the old
  ones given back; the fonts' buffer given up if there is no other room), 28 pages (7000
  bytes) at most. The fonts have the rest: the sample's two fonts are both held now, and a
  whole-page draw is about 8 seconds where it was 24 (no font read from the disk).
- The keys waiting when a character is typed are put in with it and the page drawn once for
  all of them (the Kernal's buffer holds 16): of 300 characters typed at 5 a second into an
  18-point paragraph, 258 arrived (it was about 70). Those lost: more than 16 came during one
  draw of the page.
- Seen working besides: a page that grew past its blocks saved (File Tools' WriteRecord, a new
  run: its first test) and the disk booted again shows the page as typed; page > next.

## 0.588

TigerWRITE 0.018:

- Typing draws the cursor's line alone (ed_quick) when the key leaves the line ending where it
  did: gw_render keeps how that line starts (ed_snap); the line is measured again and drawn if
  it ends at the same place moved by the key, is as tall, and holds the cursor. Anything else
  (a line break moved, ENTER, the cursor on another line) draws the page.
- Seen working: characters typed at the page's start and in a paragraph, a space, SHIFT-LEFT,
  a click in the text, RIGHT, DOWN, file > update (the typed character found on the disk).
  Not yet seen: UP, the window following the cursor, typing past a line's end and a page's
  bottom, the draft and 63-column views, a page reopened after a save.
- Found: THE FONTS DO NOT FIT. With the typing code TigerWRITE is 7.3K and its page 7K: 14
  pages of the pool are free on a 64K machine, 11 for fonts (3 kept for menus and boxes), and
  the sample's two fonts (Roma 18: 2328 bytes, California 12: 1362) need 15. So each time the
  page is drawn whole both are read from the disk again, 5 to 12 seconds each. (It was so
  before typing too: the first draw of a page showed it.) The page buffer is 7002 bytes (was
  7168) so that Roma 18 fits at all.

## 0.587

TigerWRITE 0.017 (2026-11-11):

- The row of boxes is above the ruler now, a line between them; the ruler's marks stand on the
  line over the text. (The ruler is 9 rows with its line.)
- Typing, a first cut (apps/tigerwrite/twedit.asm): a cursor; characters, ENTER and TAB put in
  at it; SHIFT-LEFT takes out the character before it (a paragraph's end: the two paragraphs
  join); the arrows move it, a click in the text puts it there; the window follows it. The
  changed page is written when it is left or by file > update. NOT YET FIT FOR USE: the whole
  window is drawn again after each key, which takes seconds in the page view (keys typed
  meanwhile are lost). Next: only the lines from the cursor's down drawn again.
- tools/xrdev.py: "skey NAME", a key with SHIFT held.

## 0.586

TigerWRITE 0.016 (2026-11-11):

- The text starts a row lower, clear of the line under the row of boxes, and ends a row higher,
  clear of the window's bottom frame (every view; checked with a full page in the three views).
- The page box's mark fills the box only in the 63-column view; the draft view scrolls sideways
  as the page view does, so its mark is the window's width.

## 0.585

TigerWRITE 0.015 (2026-11-11):

- The TIGER 4 view keeps the window's outline and the line under the row of boxes, as the other
  two views: its text is 63 columns inside the outline on a 256-dot screen (it was 64 with the
  side lines gone); the options menu's item is "63 columns". The right-hand spacing box is no
  longer cut.
- (The build: "make" alone did not rebuild the TigerWRITE disks; they are made by name.)

## 0.584

TigerWRITE 0.014 (2026-11-11, with a close-up of geoWrite 64's):

- The page box is the whole page, as geoWrite's: the small mark in it is the window on the page.
  It is as wide as the window is on the page's 480 dots (the whole box's width in the draft and
  64-column views, which show the page's whole width; wider on a wider screen), it moves anywhere
  in the box with the scrolling, and the page's number stands under it.

## 0.583

TigerWRITE 0.013 (2026-11-11, from geoWrite 64's screen):

- The ruler is 8 rows high, as geoWrite's (it was 14); its numbers are in TIGER 4.
- Under it, a row of boxes in TIGER 4 (so that it fits 256 dots): LEFT, CENTER, RIGHT, FULL and
  SPACING 1, 1.5, 2. The box in force is filled: the alignment and the line spacing of the first
  paragraph on show (the spacing is now read from the ruler escape, bits 2-3 of byte 23; it is
  not yet used to draw). Clicking the boxes comes with editing.
- The page box, right of the style menu: the page's number, and a small mark that shows where
  the window is on the page (it moves with the sideways scroll and with the lines).
- The clock in TigerWRITE's menu bar shows the time only (the page box took the date's room).

## 0.582 (Kernal 0.949)

- **TigerWRITE 0.012: the page view, the document's own fonts and styles** (options > page view;
  now the view it starts in). A page is drawn a line at a time, each line measured first (where
  it breaks, its tallest font, its width) and then drawn on its baseline, as geoWrite measures a
  line: the ruler's margins and the paragraph's first-line margin, tabs, centred and right-set
  paragraphs (justified: as left, for now), bold, italic, outline, underline, reverse (the
  Kernal's styles). `apps/tigerwrite/twpage.asm`.
- **Its fonts, geoWrite's way:** the disk's font files and their numbers are found once; a size
  is read from its file into a buffer of pool pages (up to 4K, what the pool can spare), several
  fonts back to back, the one unused longest thrown out for room; a font or size that is not on
  the disk, or too big: the system font, quietly. A font file and the document are both record
  files and one is open at a time: the document is closed to read a font and opened again when a
  page is read or written. The buffer is given back before the File Selector or a save needs the
  room.
- The draft view and the 64-column view are drawn by the same code (one font, the same line
  breaking).
- **Kernal: no swap file made on a program's own disk** (2026-11-11). At start-up on a
  machine without extended RAM the boot disk's swap file is made as big as its kind allows (the
  rule of 2026-11-08); on TigerWRITE's disk, once it had room, that took 32K of it. A runtime
  disk (Autostart, no deskTop) is left as it is.
- `tools/gwdoc.py`: a ruler's first-line margin is its left margin unless given (the sample's
  table was at the page's edge).
- Checked in XRoar, the 156K TigerWRITE disk (California, Roma, University): the sample's page 1
  (Roma 18 bold, California 12 with italic, the system font's table at its margin and tab,
  underline) and page 2 (centred, bold); the 64-column view; update after fonts were read: the
  page's sectors written, the file as before; a boot changes nothing but the clock's two sectors;
  with the MOOH and the documents disk in drive B: page 1 the same. The real ReadMe (GEOS 2.0
  disk): its font, number 128, is on no disk: in the system font.
- **Not yet:** justified paragraphs; line spacing (1.5, 2); super- and subscript; pictures; the
  fonts in extended RAM (they are in base memory on every machine); decimal tabs.

## 0.581

- **Fix: the clock's text is on the same line as the menu titles** (2026-11-11): it sat
  two rows lower (row 9; the menu bar writes at its top + 2 + the font's baseline, row 7). In the
  UI Library, so on the deskTop and in TigerWRITE alike.

## 0.580

- **The menu bar's clock is the UI Library's** (UI_CLOCK: D = the column its room starts at; the
  user, 2026-11-11): the date and time centred in the room right
  of the menus, the time alone if both do not fit, in the Clock panel's format. It was the
  deskTop's own code; any program has it now, and a theme will change it everywhere. The deskTop
  is 13,515 bytes (from 13,781); the UI Library 3,797.
- **TigerWRITE 0.009:** the clock right of its menus, as on the deskTop (the room there was
  empty: the user); the menu bar's row white to the screen's edge.
- **GEOS references (2026-11-11), for behaviour and formats only:** the GEOS 64
  v2.0 User's Manual, the Official GEOS Programmer's Reference Guide, the geoBasic manual and
  disk, geoProgrammer 2.1, geoCalc's, geoFile's and geoPublish's manuals, GEOS 128 and its
  manuals, the GEOS 2.0, geoWrite and font disks (in the reference material; none of it goes into
  TIGER).
- Checked in XRoar: TigerWRITE's clock (156K disk); the deskTop's clock as before, stock and MOOH.

## 0.579 (Kernal 0.948)

- **Record files can be written** (the Kernal's ReadRecord, WriteRecord, OpenRecordFile and
  UpdateRecordFile, written for TIGER's layout, docs/geos-on-rbf.md). Until now they were only
  read; the write calls were from an early design and would have overwritten the record table
  with the wrong thing. Now:
  - **WriteRecord** (File Tools' routine 7): the record written where it is when it takes no more
    sectors than it has; else in a new run of sectors added at the file's end (a new segment, or
    the last one made longer), the table's entry pointed there. r2 = 0 empties the record. The
    table sector is written with each record.
  - **ReadRecord** reads the record's own length (or r2 if less), not r2 rounded up into whatever
    followed; r7 comes back past the last byte, as GEOS's.
  - **OpenRecordFile** finds blocks through the file's segments (a file that has grown is not one
    run of sectors) and indexes all 127 records (it stopped at 64: a geoWrite document's pictures
    are 64-126).
- **TigerWRITE 0.005: file > update** writes the page on show; a changed page is also written when
  another is turned to and when the document is closed or the program quit (nothing changes a
  page yet).
- Checked in XRoar, the 156K TigerWRITE disk: the sample opened, update on both pages: the file's
  bytes and every record as before; that the sectors really are written was shown by marking the
  unused end of each page's last sector first (the save cleared it). With the MOOH and the
  documents disk in drive B: page 1 the same (the test's later clicks were lost). Fonts (which
  reads records): as before, stock and MOOH. `make tests` as before.
- **Not checked yet:** a record that grows (nothing can lengthen a page until there is typing).
  **Left:** the sectors a grown record leaves behind stay in the file, unused; a file takes 48
  segments at most; the size in the file's own first block is not brought up to date; File
  Tools' DeleteRecord, InsertRecord and AppendRecord still only change the index in memory.

## 0.578 (Kernal 0.947)

- **TigerWRITE on the 360K and 720K system disks** (2026-11-11: there is room), in
  Applications, with "Sample Letter" in USER. Started from the deskTop's apps menu, file > quit
  goes back to the deskTop; on its own disk, to Disk BASIC (both checked).
- **Fix, Kernal: a program starts with a clean state** (StartAppl, as GEOS's): the hooks, timers,
  menus and icons of the program before it are off. The deskTop, still in memory, kept running
  its clock and drive-icon code over a program started from it (seen with TigerWRITE: a strip of
  the deskTop's drive icons drawn over its page).
- TigerWRITE clears the menu bar's row when it starts.
- Checked in XRoar, the 360K disk, stock and MOOH: TigerWRITE from the apps menu, quit back to the
  deskTop; Disk Copy and Verify from Disk Utilities, System's listing: as before. `make tests` as
  before.

## 0.577 (Kernal 0.946)

- **TigerWRITE 0.003: file > open** (2026-11-11: open and save first). A geoWrite document
  is picked in the File Selector (APPL_DATA files of class "Write Image"); its settings come from
  the header block; page 1 is read and shown. One page is in memory at a time, as it is on the
  disk (4K for now; geoWrite's own limit is 7000 bytes). page > previous and next turn pages;
  file > close. The text is in the system font for now: lines broken at words within the ruler's
  margins, tabs to the ruler's stops; font changes and pictures are passed over. The page is 480
  dots wide, the window 248: LEFT and RIGHT move across it, UP and DOWN by four lines.
- **Fix, File Selector:** a name clicked once and then opened with the Open button came back
  empty (the code that copies the name was never reached; a double-click and the keys were fine).
- **Fix, Kernal: FindFile** looks in the disk's top folder last, after the search path.
- **TigerWRITE's disks carry File Tools:** it builds the search path. Without it, once the disk
  had a USER folder (the sample document), "TigerWRITE" in Applications was not found and the disk
  went to Disk BASIC after the clock box.
- Checked in XRoar, the 156K TigerWRITE disk: the sample opened, both pages, across the page;
  with the MOOH and the documents disk (a 32K swap file) in drive B: opened the same.

## 0.576

- **Fix: Verify Disk said "The disk could not be read, or is not a TIGER disk"** on a disk with a
  folder of more than about 30 files (the 720K system disk: its System folder). Every entry of a
  folder waited in a list of 32 before it was looked at. Now a file is marked as its entry is
  read, and only folders wait. An old fault (0.569 has it), found while trying Disk Utilities.
- Checked in XRoar: the 720K disk, and the same with 151 files in USER: "The disk is in order".

## 0.575

- **Disk Utilities** (2026-11-11: the disk menu's tools fold into one program): disk >
  utilities (the D key) opens one box with an icon each for Rename, Copy, Verify and Format, for the
  disk in the deskTop's drive. Each tool is still its own file in System, read when chosen, so a
  64K machine holds one at a time.
- **The disk menu** is open, close, eject, utilities; rename, copy, verify and format and their
  keys (K, L, V, F) are gone from it. The deskTop is 13,781 bytes (from 13,888).
- New: `apps/diskutil.asm` ("Disk Utilities" in System, 667 bytes), its icons in `art/icons.py`.
- Checked in XRoar, the 720K disk: the menu, the box, each icon starting its tool.

## 0.574 (Kernal 0.945)

- **System Info's "Swap:" line** (2026-11-11): with no swap file there is no line; with
  one, its real size. It said "Swap: 0K" on a MOOH machine whose disk had a 32K swap file,
  because with extended RAM the Kernal did not look at swap files at all.
- **Kernal: SwapScan looks at swap files with extended RAM too** (coding rule 13: extended RAM
  first, a swap file the overflow past it; the VM Manager already numbers the MOOH's blocks first
  and the swap files' slots after them).
- Checked in XRoar: the 156K disk (no swap file): no line; the 360K disk with the MOOH: "Swap: 32K,
  A:32K"; the 720K disk, stock: "Swap: 64K, A:64K".

## 0.573 (Kernal 0.944)

- **Scrolling a big folder on a floppy:** the Kernal's walk of a folder carries on from where it was
  when the deskTop asks for a file further on (DirSeek, A = 2: to entry B), instead of starting at
  the folder's first sector for every row. It starts over only for a file before the walk's place,
  another folder, another disk (its ID is checked) or after any sector was written.
- Checked in XRoar, 151 files: by icon scrolled 25 rows, by name to "Item 061", stock and MOOH.

## 0.572 (Kernal 0.943)

The deskTop reads a folder a few files at a time (2026-11-11: as GEOS's deskTop on the
Commodore, on every machine; a hard drive or the MOOH's disk cache makes it instant anyway).

- **The deskTop keeps 16 files, not 64:** four rows of four, the two on show and the two it showed
  before. Opening a folder counts its files and reads the 8 on show; scrolling a row reads 4. No
  VM, no swap file, the same on a stock 64K machine, a MOOH and a hard drive.
- **Up to 255 files a folder** (was 64); the footer counts to 255.
- **The views:** by icon reads nothing more. By size, type, date and name, and apps / desk accs
  only, walk the folder once (as opening it did before 0.572), make a key a file (16 bytes in pool
  pages taken for the sort and given back; 8 when room is short, so names alike in their first
  7 letters may not be in order among themselves; no room at all: the folder's order), and a
  Shell sort; a page's files are then read in one walk of the folder.
- **Kernal: DirSeek** (TIGER's jump table): A = 0 from the folder's start, else from where the
  walk is; B = entries to pass over without reading their descriptors; B back = those passed.
  Get1stDirEntry is DirSeek(0,0) and GetNxtDirEntry.
- The deskTop is 13,888 bytes (was 14,462) and its tables after it 256 (was 512): 57 pages
  with its stack, from 60.
- Checked in XRoar, the 720K disk with 151 files in USER: the count, scrolling 25 rows down
  (past the old 64), every view, by name scrolled to "Item 061" stock and with the MOOH; the
  normal disk: USER, the top folder, System opened, apps only. `make tests` as before.
- The `wip-dtvm` branch (the list in VM) is not needed and stays unmerged.

## 0.571

- **File Copy uses the I/O Library** for its turns' memory and sectors (IO_GETMEM, IO_RDSEC,
  IO_WRSEC, IO_FREEMEM): 2230 -> 1938 bytes; its own getmem, freemem, bufptr and vmpos gone. The
  one copy of that code is now the library's (coding rule 13 in one place).
- Checked in XRoar, the two-drive 156K boot disk, Notepad Notes dragged from A's window onto
  drive B: stock and with the MOOH, 4608 bytes, the same on both disks; a 66-sector Notepad Notes
  with the MOOH (past the 48 pages of base memory: through VM), 16896 bytes, the same.

## 0.570 (Kernal 0.942)

The I/O Library, first part (2026-11-11: the disk programs' shared work in one module).

- **`I/O Library`** (apps/iolib.asm, 532 bytes, in System; include/iolib.inc): a module loaded on
  demand like the UI Library, called with `IO  IO_xxx` (JSR IOCall / FCB n; the Kernal's `IOCall`
  and `io_desc`, kernal/files.asm), let go at EnterDeskTop. Its calls so far:
  `IO_GETMEM` (a copy's pass memory: VM asked for first, then base memory, rule 13 in one place;
  the MOOH's blocks count, a floppy's swap file does not, a swap file on one of the two drives
  named: no swap file at all), `IO_FREEMEM`, `IO_RDSEC` / `IO_WRSEC` (a sector of the open disk
  to or from a slot of the pass, base memory or VM alike), `IO_OPEN` (a drive selected and opened).
- **Disk Copy uses it** (1931 -> 1636 bytes; its own getmem, freemem, bufptr and vmpos gone).
- `IO_GETMEM` lets the waiting deskTop go when base memory is short of what is asked, and sees
  the UI Library is in before it measures. (The smaller Disk Copy fits beside the deskTop, where
  the 0.567 one did not and so made the loader let it go: with no room left for its passes it
  stopped with "not enough memory"; and with the UI Library pushed out, every progress call read
  it from disk again.)
- Programs' Kernal symbols (aksyms): dt_h, app_h, da_h, da_evdt, dt_evict, md_load, mdl_d added.
- Checked in XRoar, a two-drive 156K boot disk, A onto B: stock (its 16K swap file on A, so base
  memory only), 610 used sectors, every one the same; with the MOOH, 482 used sectors, every one
  the same. `make tests` as before.

## 0.569 (Kernal 0.941)

- **Folders of 52 files or more list correctly** (Kernal: Get1stDirEntry / GetNxtDirEntry). The
  entry table (GDE_MAX, 64 x 5 bytes) was indexed with ABX after a MUL, which adds only the product's
  low byte: from the 52nd entry (5 x 52 = 260) they wrapped onto the first ones, so a big folder showed
  wrong names, folders that were files, and fewer files. Now LEAX D,X.
- **No limit on a folder's entries in those calls:** past 64 the table is filled again from where the
  scan stopped (gde_more, gde_ry, gde_sl, gde_sn; no longer FindFile's f_scan_lsn / f_scan_left), so
  a program can walk any folder. The deskTop still keeps 64 (its file list in VM is step 5, under way).
- `tools/mkdsk.py`: `TIGER_TEST_NFILES=n` puts n small files in USER (a test of big folders).
- Kernal space: high part 1511 bytes free; the 720K floppy driver 556.
- Checked in XRoar: USER with 60 files (Notepad Notes and Item 001-060): "61 files", every name in
  order, page turns right; the 0.568 Kernal showed "59 files" and names from file data.

## 0.568 (Kernal 0.940)

VM compliance, step 5, first part: the big-window rule (2026-11-10).

- **A window bigger than the 3K save-under area is allowed over a program that can redraw what it
  covers** (one with a recoverVector: the deskTop). Small windows still use the 3K area. A bigger one
  lets the deskTop go when it must; it is read again when the window closes (`db_fits`, kernal.asm).
- **Notepad is big again:** nearly the screen (30 byte columns x 163 rows), 15 lines and 512
  characters a page, two sectors each, so its file holds half as many pages (32 on the 720K disk,
  16 on the 360K). Notes saved before 0.568 (a page a sector) still read: the second sector's text
  joins the first's. Its line erases stop short of the scroll bar.
- **Save-under pool pages are given back when a program starts** (`sv_rst_h`, util.asm). A split
  entry's pages were left taken when the deskTop was read again after a big window, so the UI
  Library no longer fitted and the deskTop came back without its window frames.
- A desk accessory's recoverVector is cleared when the deskTop is let go (`dt_evict`): its box would
  have called into freed pages.
- `tools/svcheck.py` reports big windows instead of failing on them.
- Kernal space: low part 12 bytes free; high part 1568; the 720K floppy driver 613.
- Checked in XRoar: Notepad on the 720K disk (stock): opens big, typing wraps, pages turn with the
  arrow keys, the scroll bar stays whole, the text is kept, the deskTop comes back complete; the 360K
  disk with the MOOH, the same; a notes file written in the old format (four one-sector pages) reads
  as two pages, each joined. `make tests` as before.

## 0.567 (Kernal 0.939)

VM compliance, step 4: Disk Copy and File Copy.

- **Disk Copy:** a pass holds base memory first, taken at run time (what the pool has free less a
  6-page margin, up to 56 sectors: 48 before), then, with a MOOH or a swap file on a drive that is
  not being copied, a VM handle of up to 64 pages (2048 sectors) through stream v0, a sector at a time
  (piece mode: no frame needed). A swap file on a drive being copied is never used (its disk is
  swapped out); then only the MOOH's blocks, which the VM Manager uses first. The pass no longer keeps
  a list: save walks the map again from the pass's first sector. The module goes from 59 pages to 13.
  With the hard drive's swap file, a 720K disk's 933 used sectors fit in one pass (35 base + 2048).
- **File Copy:** the same, up to 48 base sectors (8 before) and VM from the MOOH or swap files on
  drives that are not floppies (no disks are swapped, but a floppy's swap file is no faster than the
  drives): fewer changes of drive. 2K less data.
- **VM Manager: a swap file on a drive that is not a floppy no longer mounts either drive again at
  every access** (there and back). Going back re-read the floppy's LSN 0, a seek to track 0 at each
  sector: Disk Copy ran at half speed through the stream; now as fast as from base memory.
- The 156K full disk leaves the Fonts accessory off (it has no fonts to show; Disk Copy grew).
- Checked in XRoar: Disk Copy A to B, the launch disk (175 used sectors) with the hard drive's swap:
  one pass, every used sector the same; two drives with no swap (a 156K disk, 619 used): 13 passes of
  47, every used sector the same. File Copy: the hard drive's Notepad Notes (66 sectors) to drive B,
  31 through base memory and 35 through the stream, byte for byte, the map checked.

## 0.566 (Kernal 0.939)

- **File Copy's "That drive already has" check looks only in the folder the copy goes to** (its own
  directory walk, `exists`). FindFile looked along the search path as well: a file copied to a hard
  drive's top folder was "already there" when Applications had it, and Yes deleted that one. The
  replace still deletes through FindFile, with the target folder current, so it finds that one first.
- **A file or a folder dropped on a drive goes into its top folder** (was: folders into the drive's
  current folder, files into its top). The drive's current folder is put back when File Copy ends.
- Checked in XRoar (tigeride + .vhd): Tora onto the hard drive, whose Applications has a Tora: copied
  to the top without asking; again: asked, Yes replaced the top folder's, Applications' kept, both byte
  for byte; an empty folder made in the top folder; the hard drive's window stayed on /USER; the map
  checked against every file.

## 0.565 (Kernal 0.939)

- **The system font is out of the Kernal** (2026-11-10: a new font then needs no new
  Kernal). It is the file "System Font" in System (700 bytes, `tools/mkbsw.py`'s tiger8.bin), read at
  start-up right after TIGER Prefs (`sf_load`, util.asm; the launch disks have it too) into a fixed
  place at the top of the pool, $7D00-$7FFF (`SYSFONT`, memmap.inc). The pool now ends at $7D00:
  85 pages, not 88 (kcheck's budget: 85 pages). A fixed place, not an allocated one: GEOS-style
  programs load at their own address in the pool's bottom, and the VM Manager's windows and frames
  are allocated pool pages, so nothing else ever lands there.
- The floppy Kernals had 0 bytes left after their driver (0.564); now 661. Low part: 7 free.
- Checked in XRoar: 720K and 360K disks on a stock 64K CoCo 2: menus and dialogs (the TIGER logo
  character too), and Tora, Fonts and Notepad each beside the deskTop on both; the hard drive from
  its IDE launch disk. `make tests`: as before (`test_math` loads the font into $7D00 now).

## 0.564 (Kernal 0.938)

VM compliance, step 4, first part: File Copy writes to a hard drive.

- **File Copy holds one sector of the destination's allocation map at a time** (was the whole map,
  two sectors at most, so it refused every hard drive: the 15MB image's map is 30 sectors). The sector
  is read as the free-sector search reaches it and written back when it changed, before the next one
  and at the end. 256 bytes less data.
- **Kernal: a module load inside a module load.** Loading File Tools (or the Toolkit) on a drive whose
  search path is not built yet builds it first, and that is a File Tools call of its own: it overwrote
  the outer call's module, routine number, drive and folder, and the outer call jumped through a stale
  address. File Copy's MakeSubDir on the hard drive crashed this way. `sp_get` now keeps them across
  the build. (12 bytes found for it: an unused `ff_nf`, and `ff_nfx` uses `ff_nf2`; the floppy
  Kernals, 720K, 360K and 156K alike, have 0 bytes left after the driver.)
- Checked in XRoar (tigeride + .vhd): Tora copied from the floppy to the hard drive's root, byte for byte;
  on an image filled to sector 6120 the copy went to 6120-6161, across map sectors 3 and 4; an empty
  folder made on the hard drive; the map checked against every file's segments (none shared, none
  unmarked). 360K disk with the MOOH: Notepad as in 0.563. `make tests`: as before.

## 0.563 (Kernal 0.937)

VM compliance, step 3: Notepad.

- **Notepad has as many pages as its notes file holds, up to 64** (was a fixed 16): 64 on the 720K disk
  and the hard drive, 32 on the 360K disk, 16 on the 156K disks (`mkdsk.py --notes N`). It still reads
  one page (a sector) at a time, so it stays beside the deskTop on a stock 64K CoCo 2. Turning back
  from page 1 goes to the last page.
- **Why not virtual memory beside the deskTop:** the VM Manager module is 12 pages, and the deskTop (60),
  Notepad (11), the UI Library (14) and it would need 97 of the pool's 88, so using VM would push the
  deskTop out. The file already is Notepad's backing store; a VM cache of its pages comes with the big
  Notepad window, which (the rule) lets the deskTop go anyway.
- The 156K full disk leaves VM Test off: with no swap file it cannot run there, and the disk was full
  (the VM Manager grew in 0.561).
- Checked in XRoar, the 720K disk: "Page 1 of 64", back from page 1 to page 64, text typed on page 64
  kept after turning away and back.

## 0.562 (Kernal 0.937)

VM compliance, step 2: Fonts.

- **Fix: Fonts on a machine with a MOOH** showed "not enough memory free" for every size (since at
  least 0.558). There the Disk Cache module stays resident (3 pages), and Fonts' memory for a size,
  borrowed from the pool only while it is drawn, could not be had. When the pool is short, Fonts now
  lets the UI Library go and asks again, as a module load does since 0.559; the UI Library is read
  again when next used. It installs no vectors (checked), so nothing calls into it while it is gone.
- Fonts draws from real memory (`LoadCharSet` needs an address), so virtual memory cannot hold its
  records; making room is what VM compliance means for it.
- Desk accessories' Kernal symbols (`aksyms.inc`) add `md_free` and `ui_desc`.
- Checked in XRoar: Fonts on the 360K disk with the MOOH (every size to 24 point, two fonts, the close
  box; the deskTop stays) and on the 720K disk.

## 0.561 (Kernal 0.937)

2026-11-10: every program, and TIGER itself, VM and swap compliant. Step 1, the foundation.

- **The stream registers work with no frame free.** `VGetByte`, `VPutByte`, `VRead` and `VWrite` mapped
  each page into an 8K frame, and beside the deskTop on a CoCo 2 there is never 8K free, so desk
  accessories could not use virtual memory at all. Now, when `VMMap` finds no frame, the stream holds one
  256-byte piece of the page in its own buffer instead: read from the page's MOOH block (through a
  window segment clear of the VM Manager, the CoCo's own bytes kept as `mooh_xfer` keeps them) or from
  its swap-file sector, zeros if the page was never written. The piece is written back when the stream
  moves to another piece or on `VFlush`; a page written for the first time gets a slot, its other 31
  pieces zeros. Nothing changes for programs: the same calls, a little slower without a frame.
- The VM Manager is 2,528 bytes plus 520 of data (the two piece buffers); the Kernal is unchanged.
- **VM Test** runs its stream test a second time with every frame held, as beside the deskTop, on a new
  handle (new slots) and checks that bytes never written read zero.
- Checked in XRoar: VM Test on the 360K disk with the MOOH (the piece path ran about 70 reads, 35
  write-backs and 190 MOOH transfers) and from the IDE hard drive's 1MB swap file (74 reads, 37
  write-backs). Simulator tests as before.
- Found, older than this (0.560 too): on the 720K disk (no swap file) VM Test returns to the deskTop
  without its message.

## 0.560 (Kernal 0.937)

2026-11-10: a FujiNet tester found the FujiNet disk worked, but the hard drive did not, and
Tora did not run from the FujiNet disks. Asked for a FujiNet boot disk for the hard drive, using the
IDE image itself (no second copy).

- **The hard drive over DriveWire (FujiNet):** a new drive kind, `DRK_HD` (4), is a hard-drive image on
  the boot disk's own driver, with the server's drive numbered by its letter. The new launch disk
  `tigerfnlaunch.dsk` (the bit banger; `tigerbklaunch.dsk` for the Becker port) sets drive C to it:
  mount the launch disk as DriveWire drive 0 and the IDE `.vhd`, unchanged, as drive 2. TIGER then runs
  from the hard drive as it does over IDE. `.vhd` sectors are flat 256 bytes, which is what a DriveWire
  server serves.
- **The drives are the launch disk's:** once TIGER runs from a hard drive, its TIGER Prefs give every
  setting except the drives, which stay as the launch disk set them. The launch disk knows the machine
  (IDE or FujiNet). The hard drive's own say "C is IDE". Drive changes made in Settings > Drives while
  running from a hard drive are saved on the hard drive, so they are not used at the next start: to
  look at (a later step could save the drives to the launch disk).
- **Tora and Sprites on the 156K FujiNet and Becker disks** (they were not in the slim set); 19K
  is still free.
- The deskTop shows the hard-drive icon for either kind, and System Info names it.
- The hdd zip holds the one `.vhd` and three launch disks: IDE, FujiNet (DriveWire) and Becker.
- Checked in XRoar: the Becker launch disk with the `.vhd` as drive 2 on `tools/dwserve.py` (C: HARD
  DISK, 14,130K free; Tora runs); the same `.vhd` from the IDE launch disk; Tora from the 156K Becker
  disk; Tora on the 720K disk. The bit-banger build is the same code with the FujiNet's line timing
  (its timing has its own test, `test_dw.py`) and wants a real FujiNet to confirm.

## 0.559 (Kernal 0.937)

2026-11-09: Tora beside the deskTop instead of letting it go (to-do list item 1, memory).

- **Tora reads its frames from its own file:** the 32 frames (7K) follow the module in the same file,
  a sector each (`art/tora.py`, `tools/moddata.py`), and Tora reads the two it is using with `ReadLSN`
  into slots in its data memory. Tora is 9 pages instead of 35, so it opens beside the deskTop, and
  the deskTop stays loaded through it and after it. If the Sprites module cannot be loaded, Tora ends
  instead of asking for it again at every step.
- **When a module finds no room, the UI Library goes first** : it is read again
  when next used. Only if that is not enough, and a desk accessory is running, does the deskTop go,
  read again when the accessory ends (as LdDeskAcc already did). On the 360K disk with the MOOH, where
  the Disk Cache module takes 3 pages, Tora now runs with the deskTop loaded.
- **Fix: Settings > Display opens on a stock 64K CoCo 2.** Beside the deskTop there was no room for the
  Panels library after Display and Video, and the panel closed without a word. It now opens whole.
- **Kernal room:** the 18 VM Manager and Video call stubs are one BSR each (2 bytes instead of 6),
  which find the call from where they return. The jump table is unchanged; the Kernal's high part is
  11 bytes smaller with both changes above (the floppy driver: 24 bytes free).
- Checked in XRoar 1.12.1: Tora on the 720K disk and on the 360K disk with the MOOH, with the deskTop
  loaded throughout; VM Test on the MOOH (every byte back, through extended memory); Display.
- Found, not fixed: VM Test's result box draws its first line's last word ("calls") over the second.

## 0.558 (Kernal 0.936)

2026-11-09: a new approach to memory, not the C64's ("we've since gone past that"): the deskTop is not
kept resident at any cost; it is let go when room is wanted and comes back quickly.

- **The deskTop comes back in about 14 s instead of 30-40** (the 720K disk, after Tora, which needs its room):
  what it found by looking through the folders, the accessories' and applications' names (DT_DANM, DT_APNM,
  already outside its module), is kept with the disk and drive it is of (DTK_ID, DTK_DRV, DTK_NDA, DTK_V at
  $849B, cleared at a cold start), so a deskTop read again from the disk makes its menus from them and does not
  read every program's descriptor again. Another disk or drive, or a program come or gone, looks again as before.
- Checked in XRoar: Tora opened and closed, the deskTop back with its geos and apps menus whole.

## 0.557 (Kernal 0.935)

- **7. A folder dragged onto another drive is copied** (the GUI list): File Copy makes the folder there (or
  uses the one already there) and copies each file in it into it, one level (folders inside it are not copied).
  Checked in XRoar: Applications (5 files) from the 720K disk onto a blank 156K disk in drive B.
- **Found, not fixed:** File Copy cannot write to a hard drive (its allocation map is more than the two sectors File
  Copy holds); copying onto a floppy works. To fix: the map a sector at a time.

## 0.556 (Kernal 0.935)

- **Fonts shows every size on a stock 64K CoCo 2** (2026-11-09): a size
  that does not fit the pool whole is drawn from a font of just the characters its line shows, made from the record
  a sector at a time (the index from the first sector; each row of dots, only those characters' columns copied).
  Only as much of the line as the box shows, and the size's own digits: a 24-point line needs about 1K instead of
  3.8K. One page for the sector, the cut-down font's pages, both given back once it is drawn; the deskTop stays.
- Checked in XRoar 1.12.1, stock 64K, the 720K disk: California and Roma at 10, 12, 14, 18 and 24 points.

## 0.555 (Kernal 0.935)

- **disk > BOOT removed** (2026-11-09); options > RESET restarts TIGER as it did. List item 13 is closed.

## 0.554 (Kernal 0.935)

2026-11-09: GUI items 1-8 of the list. (Also: the tester reports the FujiNet disks work.)

- **1. Fonts beside the deskTop:** its 4.3K record buffer is gone; each size's record borrows pool pages
  (mm_alloc) only while it is drawn, so Fonts opens and closes without the deskTop being read again. On a stock
  64K CoCo 2 the pool beside the deskTop holds the sizes up to about 12 points; a larger one says "not enough
  memory free" (the deskTop would have to go for it).
- **2. Close boxes:** System Info and Settings have the title bar and close box (UI_TITLE) and no OK, as Fonts;
  their boxes are shorter by the OK row.
- **3. The hard drive's name on its icon:** a name cut with "..." went on into "Drive X"; fixed ("HARD ...").
- **4. 3 1/2" drives:** they have their own icon already (a diskette; the 5 1/4" one a drive with its hub),
  chosen by the drive's Size in Settings > Drives. The hard-drive set's floppies are set as 5 1/4".
- **5. System's subfolders and USER/.profile** (docs/boot-and-drivers.md): System/Fonts, System/Libraries (UI
  Library, Panels, Toolkit, File Selector, Sprites), System/Drivers (Video, Disk Cache, VM Manager, Drivers,
  DriveWire, Becker, IDE); System keeps the deskTop, TIGER Prefs, the panels and File Tools. The Kernal's
  FindFile and FindFTypes go through a table of the path's folders found once a disk (sp_tab: System, Libraries,
  Drivers, Fonts, USER, Applications, USER/Applications, then up to three folders USER/.profile names, one a line
  from the top, on the system drive), built by File Tools' routine 3 (the Kernal had no room: File Tools also
  took DeleteRecord, InsertRecord and AppendRecord). A folder on the path is passed over (System/Fonts is not
  the Fonts accessory). A disk without File Tools (the launch disk) keeps everything in System and is searched
  there. The deskTop now appears about 6 s sooner on the 720K disk.
- **6. Settings > Drives chooses the kinds:** a press on a row after the floppies turns it DriveWire, DriveWire
  (Becker), IDE, and the last one off; the first empty row adds one (after A and B, as DOS letters them). Their
  drivers load at the next start-up (said on OK).
- **7. Copying a folder between drives:** not done yet (File Copy copies one file; a folder needs it to make the
  folder and walk it).
- **8. The file picker** lists up to 64 entries (it already did: the list in the last screenshot was System's
  end, scrolled).
- Checked in XRoar 1.12.1, stock 64K: the 720K disk (Fonts, System Info, Settings, Drives, the subfolders), the
  360K disk with the MOOH, the launch disk with the hard drive (USER on C, Notes opening Notepad, the label).

## 0.553 (Kernal 0.934)

- **Fonts: the close box, no OK** (2026-11-09): the title bar and close box
  drawn by the UI Library (UI_TITLE) on the dialog box, a press on it ends the box (RstrFrmDialogue, CANCEL); the
  samples use the OK row. Its header cache (0.551, 48 bytes a font) is down to a flag per font: the header is read
  again for each page shown, as before 0.551.
- **Found, not fixed (as in 0.550):** Fonts does not fit in the workspace beside the deskTop on a stock 64K CoCo 2
  (about 5.8K with its 4.3K font record buffer, the UI Library loaded too), so LdDeskAcc lets the deskTop go and it
  is read from the disk again when Fonts closes: about 40 s (emulated) of bare desk on the 720K disk. To fix: a
  smaller record buffer, or the buffer from the pool only while a page is drawn.

## 0.552 (Kernal 0.934)

- **The drive label on the path line** ("A:" in the file picker) has no outline (2026-11-09): 10 rows high, the small rounded box came out a circle, and
  the label sat on its bottom edge. The deskTop's up-arrow button keeps its box. To keep in mind for the new look:
  the rounded parts read as circles at that size.

## 0.551 (Kernal 0.934)

2026-11-09: the GUI work, as a stepping stone for the CoCo 3: scroll bars in place of "< n/m >" (the file
picker too), smooth where the machine allows, the System Info leftover text, Fonts quicker, and the rest of the list.

- **Scroll bars (UI Library, UI_PAGER/UI_PGHIT):** one control down the right of every window or box with pages:
  the deskTop's file window, Notepad, Fonts, System Info, the settings panels. Arrows step one, a press on the track
  steps UR_PGD's step, the thumb is held (inverted) and let go where wanted; its size is the view's share. The file
  picker's list box (it had a bar) gets the thumb drag too. The record's UR_PGX became UR_PGT (the bar's top) and
  UR_PGD (step, bit 7 held). Fixed on the way: VerticalLine's rows (r3H is the first byte) in the list box's bar.
- **deskTop:** scrolls a row of four icons per arrow (two per track press or page key: no wrap); columns at x 16,
  64, 112, 160 and names up to 46 wide to clear the bar. **View** works: by icon (the folder's order), size
  (largest first), type, date (newest first), name (A-Z), apps only, desk accessories only, through an order table
  (DT_ORD, after the module); the status line counts what is in view. mkdsk and geosfonts write real sizes (blocks,
  high byte first, as the Kernal keeps them).
- **Opening documents:** one FindFTypes for any file of the document's class, then the first application or desk
  accessory among them (Notepad Notes opens Notepad), then the same on the system drive (a document on a data disk
  or hard drive). **Kernal: FindFTypes' class check** read the header over the directory sector being scanned and
  moved Y, its place in it, so files after a non-matching one were passed over; now into fileHeader through U.
- **System Info:** each page clears down to OK's row (page 4's last line was left on page 3).
- **Fonts:** opened in about 10 s instead of 18 on the 720K disk: System made the current folder while it is open
  (FindFile finds the fonts first), each font's header read only when its page is first shown and kept (its
  further pages made then), so turning pages reads no header.
- **Notepad:** "Page 2 of 16" in its status line; the text 186 wide. Settings panels: tiles 18 apart, key boxes 30.
- Checked in XRoar 1.12.1, stock 64K: the 720K disk (scroll bars, drags, views, Notes, Fonts, System Info, panels,
  the file picker); the 360K disk with the MOOH; the launch disk with the hard drive (Notes on C opened Notepad,
  Fonts from C). Simulator tests as before (test_disk and test_files still fail as they did).
- **Not yet (next):** disk > BOOT (the hand-over to a Disk BASIC with its state set up needs more work); Settings >
  Drives choosing kinds; declarative windows and the theme table; the new drawing; print. From 2026-11-09:
  the hard drive's name is not on its drive icon (the title bar has it), and 5 1/4" and 3 1/2" drives share an icon.
  The menu closing early could not be made to happen on the 720K disk (the first click after the deskTop appears,
  within about a second, is lost while it starts).

## 0.550 (Kernal 0.933)

2026-11-09: no box or anything the GUI makes may be bigger than the 3K back buffer; "refuse" one that is,
for every program (the API is intact: whoever has the source fixes it).

- **DoDlgBox refuses a box bigger than the save-under area** (db_fits: byte columns x rows with the shadow, at most
  3,030 bytes): not drawn, DoDlgBox returning at once with r0L = CANCEL. A box over another may borrow pool pages for
  what does not fit beside it (the Kernal's sv_size shared by both). The rule: docs/ui-design.md, "The 3K rule".
- **tools/svcheck.py** (make svcheck, part of `make`): every desk accessory's "TW" window within the area, or the build
  fails.
- **The windows that were bigger, made to fit:**
  - the settings panels' window (Display, Keyboard Mouse, Joystick, Multi-Pak): 23 x 131 (was 23 x 176), the Panels
    engine paging what does not fit;
  - Drives: 27 x 112 (was 27 x 158), the rows closer, the note on double-sided drives gone ("4" dims), "no TIGER
    Prefs" said in a box;
  - Swap Files: 27 x 112 (was 28 x 134);
  - Notepad: 27 x 112 (was 27 x 161): **16 pages of 256 characters** (was 8 of 512), a sector a page, in the same
    4096-byte "Notepad Notes";
  - Fonts: 29 x 104 (was 29 x 177): each font's sizes on as many pages as they need ("< 1/18 >"; it reads every font's
    header on opening, a few seconds from a floppy);
  - System Info: 6 lines at most on its hardware page.
- Checked in XRoar 1.12.1, stock 64K: Notepad (page 1 of 16), Fonts, Settings and Drives, the panels on the hard
  drive's system (Joystick), the 720K and 360K (MOOH) disks; simulator tests pass.
- Noted: a menu opened while the deskTop is still finishing its start-up work (about 10 s after it shows) closes when
  the deskTop rebuilds its menus.

## 0.549 (Kernal 0.932)

2026-11-09: System Info's box should be the size of what is in it; and the screen redrew several times when
closing the Settings box or System Info.

- **No more redraws when a box closes.** A desk accessory without a "TW" window had the Kernal keep the whole screen
  for it (6K): on a 64K CoCo that does not fit the save-under area, so when it closed the deskTop redrew everything; a
  dialog box too big for the area (System Info's, Settings') was a second full redraw. The accessories that are only
  dialog boxes (System Info, Settings, TIGER Info, Clock Info, Fonts, Rename Disk, Verify Disk, File Name, Trash) now
  carry the one-byte "TW" (nothing kept for them but their boxes' own), and the boxes fit the area: closing System
  Info is instant; Settings > a panel opens in about a second (6 s with the hard drive's system before).
- **System Info's box is as tall as its pages need** (5 lines on most machines, more with more drives or
  cartridges), lower on the screen, each page's name in its title ("System Info: Memory", "...: Drives",
  "Hardware: Multi-Pak Interface"), the heading lines gone from the drives' and hardware pages.
- **The Settings box** is 18 rows shorter (the icons and words closer), so it fits the save-under area.
- Checked in XRoar 1.12.1: System Info closed with no redraw (12 frames after OK: the deskTop as it was); its four
  pages on the hard-drive system; Settings > Joystick; the 720K and 360K (MOOH) disks.

## 0.548 (Kernal 0.932)

2026-11-09: the cartridge TIGER cannot find a slot for is put in its slot by the user (agreed 2026-11-03);
through the Multi-Pak's own driver file and setting, a setting there only while its driver is; and the Drives panel
did not list the hard drive, and fewer floppies took it away.

- **Settings > Multi-Pak** (apps/mpiset.asm, the file "Multi-Pak" in System; its icon drawn in art/icons.py): the
  MOOH's slot (or "not here") and the IDE interface's (or "found by TIGER"). Kept in TIGER Prefs (40-41; the Kernal
  reads them into mpiCfg at start-up). The Settings box shows the icon only with a Multi-Pak there (its register reads
  back) and the file in System: take the file away and the setting goes with it.
- The IDE driver uses the slot gave before the one it found by trying. System Info lists a placed cartridge
  in its slot ("Slot 3: IDE hard drive interface"; the MOOH no longer "Slot ?" once placed).
- **The Drives panel** sets the floppies only ("Floppy drives:"), and lists the other drives after them as they are
  ("Drive C: Hard drive (IDE)"): no longer lost when a floppy is taken away. With other drives there, A and B are
  floppies (1 dimmed) and the letters run out at D. Choosing 3 floppies moves the hard drive to D: saved, and said to
  take effect when TIGER starts again (its driver, the system drive and the swap file follow the letter then).
  Checked: three floppies, the hard drive at D, TIGER run from D.
- **The drivers at the pool's top.** The Drivers module holds the pool but the drivers' pages while it loads them, so
  they sit at the top and its own pages, freed after, join the rest: no 3-page hole below the deskTop.
- Fixed: a press on a paged panel's OK (or anything right of its "< 1/2 >") turned the page (the UI Library's pager
  had no right end). The dialog box takes 9 icons (8 was full: Settings has 8 panels and OK).
- Seen, not changed: with the hard drive's system on a 64K CoCo the Settings box does not fit the save-under area, so
  closing it redraws the deskTop (about 6 s) before the panel opens.

## 0.547 (Kernal 0.931)

2026-11-09: System Info still cut its text off; the drives on a page of their own, the Multi-Pak on another.

- **System Info has four pages:** the system (TIGER, Kernal, computer, CPU, screen), memory (RAM, workspace, extended
  RAM, swap, free), the drives, the hardware. Page 1 had grown past the box, and its last line was drawn under the
  pager and left behind on page 2.
- **The drives' page:** a line a drive: its letter and what it is (5.25" or 3.5" floppy with its tracks and sides,
  hard drive (IDE), DriveWire, or the boot driver's name on a DriveWire boot), and "(system)" on the system drive.
- **The hardware page** also says when an IDE interface answers at $FF50 (tried in a slot without the floppy
  controller).
- The CPU named as its part: MC6809 or HD6309 (the line no longer wraps).
- Checked in XRoar 1.12.1: all four pages with the launch disk and the hard drive (Multi-Pak, IDE found).

## 0.546 (Kernal 0.931)

2026-11-09: TIGER should run entirely from the hard drive (System and all), the floppy only a launch disk;
the drive letters as in MS-DOS and Windows, the hard drive at C unless floppies hold C and D; and a hard-drive icon.

- **The system drive (sysDrv).** Where System, the deskTop, the modules, TIGER Prefs and the swap file are read: drive
  A as before, or a hard drive. The Kernal's module loader and EnterDeskTop read from it; the deskTop starts on it,
  lists its applications in the apps menu and runs the utilities from it; Clock, the settings panels and Drives save
  TIGER Prefs there; Format and Disk Copy ask for the system disk back only when they used its drive.
- **The floppy as a launch disk.** At start-up the Drivers module, after loading the drivers, looks on the first hard
  drive for System's DESK TOP. If it is there the hard drive becomes the system drive: its TIGER Prefs are read (drive
  A's kind kept as the launch disk's), the drives are lettered and given their drivers again, and the deskTop opens
  its USER folder. Drive A is then a floppy like any other. With no hard drive, or none with System, nothing changes.
  A launch disk (geoslaunch.dsk, 156K) holds only the Kernal, TIGER Prefs, Drivers and IDE; with the hard drive the
  deskTop is up at about 55 s (87 s from the 720K floppy).
- **Drive letters as DOS has them.** Floppies first, in their order; then the others (a hard drive, DriveWire) from
  C, or from the first letter after the floppies (three floppies: the hard drive at D). A letter left between is a
  standard floppy drive (DOS's B). Four letters in all: a floppy past them is left out while the hard drive is there.
- **A DriveWire driver file** now asks the server for its drive by the drives of its kind before it (the first
  DriveWire letter is the server's drive 0, the next drive 1), as the IDE driver counts its 16MB parts; the boot
  driver keeps the letter (A = drive 0).
- **A hard-drive icon** in the deskTop's drive column for a drive whose kind is IDE (art/drive_icon.py): a drive case
  with its slot, vents and busy light; filled when it is the current drive.
- **The hard-drive image** (tools/mkhdd.py --system): System and Applications copied from the 720K disk (an install,
  as Settings will do), its TIGER Prefs naming drive C the hard drive.
- Kernal room: long branches that reach no further than a short one now short (about 60 bytes); sysDrv is $85BA
  (cleared at start-up), swOnly moved to $8489.
- Checked in XRoar 1.12.1, stock 64K: the launch disk with the hard drive (the deskTop from C:, USER open, the apps
  menu from the hard drive, the Calculator run from it; the swap pool only C's file); the 720K disk with drive C the
  hard drive; geosmix with DriveWire as C and D (D read from server drive 1); the 720K and 360K (MOOH) disks; the
  Becker disk booted by HDB-DOS. The simulator tests pass (test_disk and test_files still fail as before).
- **Not yet:** an install from Settings; Settings > Drives choosing a drive's kind; Notepad Notes double-clicked says
  "Application not found" (the deskTop looks for an application, and Notepad is a desk accessory: older, not the
  hard drive's).

## 0.545 (Kernal 0.930)

2026-11-09, and "how much trouble to add HDD support
(IDE/SCSI)". Step 4 of the driver work: an IDE hard drive, its driver a file in System.

- **IDE hard drives** (drivers/ide.asm, the file "IDE" in System, 507 bytes): the interface at $FF50 that Glenside's IDE,
  Cloud-9's SuperIDE and their compact-flash adapters use (XRoar's "ide" cartridge). A drive whose kind is IDE (in
  TIGER Prefs; Settings > Drives does not offer it yet) gets this driver at start-up. One 256-byte sector is kept in
  each 512-byte IDE sector (the way HDB-DOS and NitrOS-9 keep CoCo disks on hard drives and CF cards). An LSN is 16
  bits in the Kernal, so a TIGER volume is up to 16MB: the first IDE drive is the hard drive's first 16MB, a second
  IDE drive letter its next 16MB.
- **The Multi-Pak.** The interface's registers sit where the floppy controller answers too ($FF50 mirrors $FF40, and
  a write there can halt the CPU). The driver finds the interface's slot at start-up and selects it (SCS) for each
  sector, then puts the floppy's back.
- **A 15MB hard-drive image** (tools/mkhdd.py, build/coco2/tigerhd.vhd; XRoar: `-load-hd0 tigerhd.vhd`): a TIGER volume
  named HARD DISK with Applications, USER (a Notepad page) and a 1MB swap file. A test disk, geoside.dsk: the 720K disk
  with drive B a floppy and drive C the hard drive.
- **Swap: with a hard drive, its swap file only** (2026-11-09). The Drivers module names the first IDE drive (swOnly) and puts its swap file in the pool at start-up,
  before the drive is ever opened; the floppies' swap files are then not used (the 720K disk is not grown to 64K of
  swap). With extended RAM there is still no swap.
- **Fixed on the way:**
  - Drives C and D had no disk-name buffers: their names were written over dataFileName (GEOS 2 keeps C's and D's
    apart; now $8465 and $8477).
  - OpenDisk set its name length only for an RS-DOS disk: an RBF disk's name was padded by whatever was in B. With the
    hard drive's name, 200 bytes of the GEOS variables became spaces and numDrives 160 (drive icons down the screen).
  - CalcBlksFree counts a map byte at once when it is all free or all used: opening the hard drive took 13 s
    counting 61,434 sectors one by one, now about 2 s.
- tools/piccheck.py builds each driver file at two addresses and fails if the bytes differ (0.544's Becker bug would
  have been caught). tools/xrdev.py: IDEHD, a hard-drive image on the IDE cartridge beside the floppy controller.
- Checked in XRoar 1.12.1, stock 64K: the 720K disk with the hard drive as C: C opened (2 files, 14,315K free), USER
  opened, Notepad Notes duplicated on the hard drive (304 bytes changed in the image, read back with tools/rbf.py),
  the swap pool holding only C's file (128 slots). The 720K and 360K (MOOH) disks as before.
- **Not yet:** a document on the hard drive does not open by double-click ("Application not found"): the deskTop looks
  for the application on the document's drive only, and the programs are on drive A. Settings > Drives does not offer
  the kinds yet (TIGER Prefs from a test disk sets them). Booting from the hard drive (HDB-DOS for IDE) is later.

## 0.544 (Kernal 0.929)

Step 2 and 3 of the driver work: a driver for each drive, and DriveWire as a file.

- **A driver per drive.** The Kernal keeps a driver for each of the drives A-D (dv_tab), all the boot disk's driver
  at start-up; a drive's kind (driveType bits 4-6: 1 DriveWire, 2 Becker, 3 IDE) names another. If any drive has one,
  the Kernal runs "Drivers" (apps/drivers.asm, 239 bytes, in System) once at start-up: it loads each driver named
  from System into memory of its own (once for all the drives it serves), starts it and gives it the drives.
- **DriveWire and Becker as files** ("DriveWire", "Becker" in System; position-independent OS-9 modules made from
  drivers/dw.asm): a floppy-booted TIGER can use a DriveWire server's drives beside the floppies. The separate
  DriveWire Kernal was retired in 0.543.
- RenameFile moved to File Tools (routine 2) to make room for the dispatch in the Kernal.
- tools/mkdsk.py --drives N,B,C,D sets TIGER Prefs' drives (numDrives and B-D's types and kinds) for test disks; a test
  disk geosmix.dsk: the 720K disk with drive B a DriveWire server's drive 1 by the Becker port.
- Fixed: the driver files called the Kernal's dk_stx and xc_wdk by LBSR, which is relative: from a module loaded
  elsewhere the Becker driver's NewDisk ran into the dialog code. They call by JSR now.
- Checked in XRoar 1.12.1: geosmix.dsk drive B opened from the server (300 sectors read), its four folders shown.

## 0.543 (Kernal 0.928)

2026-11-09: drivers out of the Kernal, loaded as needed (as agreed in boot-and-drivers.md sections 4 and
13), the disk driver first: step 1 of four (then the floppy driver as a file in System/Drivers beside others, DriveWire
as a file, IDE and a hard-drive image).

- **The disk driver is no longer part of the Kernal.** The Kernal ends with a driver area (DRV_AREA, its free space
  before the vectors); the disk's own driver is put there in the boot image (tools/mkkimg.py) and the boot loader
  loads both in one piece, as before. The Kernal calls the driver through a small table at its start
  (include/drvif.inc: init, on, off, tracks, read/write a sector, NewDisk, WriteTrack; a "waiting" byte, flags, a
  name); the block calls, the disk cache, RBF and everything above are the same for every driver.
  - drivers/floppy.asm: the CoCo's controller (the first half of kernal/disk.asm until now), 955 bytes.
  - drivers/dw.asm: DriveWire, the bit banger (FujiNet, a cable; 561 bytes) or the Becker port (412 bytes).
- **One Kernal for every disk.** The DriveWire disks no longer have a Kernal of their own: the same Kernal with the
  DriveWire driver in its driver area. Only the driver differs between a floppy disk and a FujiNet one.
- Tests run on the boot images (the Kernal with its driver); tools/test_dw.py on the Kernal and drivers/dw.asm.
- Checked in XRoar 1.12.1: the 720K floppy disk (stock 64K: a folder created and thrown away), the 360K disk with the
  MOOH (the file selector in System), the Becker disk booted by HDB-DOS from a DriveWire server to the deskTop (681
  sectors read, 2 written); the bit banger in the simulator (all tests pass).
- **Next (step 1, continued):** drivers for the other drives loaded at start-up from System/Drivers into memory of
  their own (the drivers made position-independent), each drive A-D naming its driver, so a floppy and a hard drive
  or DriveWire can be used together.

## 0.542 (Kernal 0.927)

The UI Library's list, continued (2026-11-09).

- **The path line is one part (UI_PATH)**, shared by the deskTop's window and the file selector: a small rounded box at
  the left (the up button, or the drive "A:"), the folder glyph, then the path, clipped at the right. The deskTop's
  path now sits after the folder glyph at the left (it was centred), as the selector's does: one look. The deskTop
  13,600 to 13,553 bytes, the file selector 1,520 to 1,356.
- **The theme table** (ui-design.md "Themes"): the UI Library draws every window, button, list and small part
  through one table of the look's parts, a row per theme, uiTheme choosing (0, TIGER's, the only row so far). The
  CoCo 3's colour themes add rows there; nothing else changes. (The Kernal's own dialog boxes and menus follow later,
  when the Kernal has room for the table's lookup.)
- The UI Library: 2,877 bytes.
- Checked in XRoar 1.12.1, stock 64K: the deskTop's window and the file selector's path lines (the top, into System,
  scrolling and choosing as before), the Calculator drawn through the theme table.

## 0.541 (Kernal 0.927)

2026-11-09: work through the UI Library's list (option groups, the path line, spinners and round buttons,
the icon view, declarative windows, the theme table), and a sprite library beside it, so that a CoCo 3 build can
expand on it and stay compatible.

- **Panels: the settings panels' engine is one shared module.** Display, Keyboard Mouse and Joystick each carried the
  whole table-driven panel engine (apps/panel.inc, about 2.6K); they are now only their table, their window and one
  call (include/panels.inc: X = the table, U = a block naming the routine, title and messages; `JSR UICall / FCB
  PE_RUN`). The "Panels" module (apps/panels.asm, in System) draws and runs them. Sizes: Display 2,808 to 118 bytes,
  Keyboard Mouse 2,912 to 216, Joystick 2,840 to 144; Panels 2,786. About 5.3K less on disk.
- **The UI Library's new parts:** UI_RADIO (a radio button), UI_SPIN (a spinner's arrows), UI_LBTN (a small labelled
  button, chosen or not to be had). The panels' radio buttons, the Clock's radio buttons and spinners, Drives' track,
  side and size choices and Swap Files' - and + use them.
- **Sprites, a library of its own** (apps/sprites.asm, 961 bytes, in System): moving pictures drawn flicker-free over
  the screen, what they cover kept and put back. Made from Tora's own drawing; Tora now uses it (9,211 to 8,379
  bytes, most of Tora being its pictures). A program keeps a record per sprite (include/sprites.inc) and calls
  SP_DRAW (x, y, the frame) and SP_ERASE. Frames are format 0, the CoCo 2's (32 x 32, a mask and lines); a CoCo 3
  build adds formats (colour, wider) under other numbers, and format 0 stays, so CoCo 2 programs run unchanged.
- **The Kernal's one entry, UICall, reaches all three:** numbers below $80 the UI Library, $80-$BF Panels, $C0 and up
  Sprites. Each module is loaded the first time it is called and let go by EnterDeskTop; the Kernal holds only their
  names (about 60 bytes).
- **Planned for the next update** (docs/boot-and-drivers.md section 6, ui-design.md): disk > BOOT (boot any drive's
  disk as DOS does); System's subfolders (Fonts, Libraries, Drivers) with the search list kept in TIGER Prefs (the
  user, 2026-11-09) and a Folders page in Settings.
- **Fixed: the deskTop drew itself twice at start-up** (there since at least 0.535): its first
  clock tick compared the display settings with a stale copy, took them as changed and drew everything again. The
  copy is now taken before the first draw.
- **The modules only an accessory loads (Panels, Sprites) are let go when it ends** (RstrAppl), so the next one has
  room without the deskTop being sent away. (With a MOOH, Tora still sends the deskTop away and it is read again
  after: the Disk Cache's memory leaves less room; seen, not changed yet.)
- Checked in XRoar 1.12.1, stock 64K: Display (green chosen, then Cancel: back to black and white, the deskTop put
  back), Keyboard Mouse (shown, OK), the Clock's spinners and radio buttons (DD/MM/YY chosen: the date redrawn so),
  Drives' and Swap Files' buttons, Tora running about and sent away (nothing lost, no redraw).

## 0.540 (Kernal 0.926)

- **Tora no longer makes the deskTop redraw when the cat goes away** (2026-11-09). Tora keeps and puts
  back what the cat covers itself (its own 160-byte buffers, not the 3K area: a sprite moving 12 times a second is
  not a popup), but it gave TIGER no window, so its full-screen push was lost on a stock CoCo 2 and the deskTop was
  redrawn on the click. It now gives a one-byte window ("TW"), as File Info does since 0.539. Checked in XRoar,
  stock 64K: Tora run and sent away, nothing lost, no redraw.

## 0.539 (Kernal 0.926)

2026-11-09 (a screenshot of File Info): the wasted space under its lines; "as long as it fits in the 3K
window it's good". It did not: 192 x 152 and the shadow are about 3.8K.

- **File Info compacted:** its lines 12 apart, OK 10 below them, the box 6 below OK, centred (rows 36-154): 119 rows and
  the shadow, 3,000 bytes, inside the 3K save-under area. The file's name is in the title bar.
- **The deskTop is put back, not redrawn, when File Info closes** (stock 64K): File Info gives TIGER its window ("TW")
  as the accessories do, and since it draws nothing outside its dialog box, that window is a single byte; the box
  keeps what is under it. Before, its full-screen push was lost and the deskTop redrawn (the selection lost too).
- **A DBVARSTR at y 12 or above is the title too** (kernal/dlgbox.asm), as DBTXTSTR's since 0.530.
- Checked in XRoar 1.12.1, stock 64K: file > info on Notepad Notes, then OK: no lost area (no redraw), the icon still
  selected.

## 0.538 (Kernal 0.925)

2026-11-09 (for the FujiNet tester).

- **The file selector's list is the UI Library's list box.** The library now has a list: a rounded frame, rows of
  names (with the folder glyph for folders), the scroll bar with its arrows, grey track and rounded thumb. It draws,
  scrolls (arrows, a page on the track), selects (keeping the selected row in view) and reports clicks. A program
  keeps a 14-byte list record (where, how many rows, the entries, which is selected) and calls UI_LIST, UI_LROWS,
  UI_LROW, UI_LSEL, UI_LHIT and UI_LSCROLL (the UIL macro, include/uilib.inc).
- The file selector keeps only its own parts (the drive box, the path line, reading folders, keys, double-clicks):
  2,026 bytes to 1,520. The library grew to 2.3K, the list box being the part any program can use now.
- **The FujiNet's whole path checked in XRoar** (sent HDB-DOS 1.4 BECKER COCO 2, 2026-11-09; kept outside git as
  hdbbck2.rom, tools/xrdev.py's default for --hdb): HDB-DOS booted the Becker disk from tools/dwserve.py with DOS,
  TIGER's own driver then read the rest (674 sectors) and wrote the preferences, and the deskTop came up. The ROM
  named hdbdw3bck.rom before was the CoCo 3 bit-banger build, which is why it had never reached the server.
- Checked in XRoar 1.12.1, stock 64K: the selector from file > open; up to the disk's top (the folder we came from
  selected), into System (36 entries), the down arrow, a page down on the track, a row selected by a click, then
  moved with the down key.

## 0.537 (Kernal 0.925)

2026-11-09: a tester booted TIGER on a FujiNet (HDB-DOS) and reached "insert the TIGER system disk"; "start
the driver now ... that way we have a headstart on drivewire".

- **A DriveWire driver** (kernal/dwdisk.asm), built into the Kernal in place of the floppy driver (`-DDW`). Drives A-D
  are the server's drives 0-3 (a FujiNet's slots 0-3). Everything above the sector (RBF, the disk cache, the block
  calls) is unchanged; the sector number goes to the server as it is, so any image size works once booted.
  - **DW=1, the bit banger:** 57,600 bps on the serial I/O port, timed in CPU cycles for the CoCo 2's 0.89 MHz. This
    is what FujiNet for the CoCo uses (its DIP switches set to CoCo 2 at 57,600) and what a DriveWire cable uses.
  - **DW=2, the Becker port:** for XRoar's `-becker` and FPGA CoCos, and for testing.
  - The DriveWire 3/4 protocol: READEX/REREADEX and WRITE/REWRITE with the 16-bit checksum, retried on a checksum
    error. Interrupts are off for each sector (about 60 ms on the bit banger).
  - WriteTrack (Format) answers "incompatible" on a server; VerWriteBlock trusts the server's checksum.
- **Two disks** (35 tracks, 157K, a FujiNet slot's size), with the 156K set: no Tora, VM Test, Swap Files, VM
  Manager, Disk Cache or Format.
  - geosdw.dsk: the bit banger, for a FujiNet or a DriveWire cable; booted by HDB-DOS's DOS command from drive 0.
  - geosbk.dsk: the Becker port, for XRoar and a DriveWire server.
- **Tests:**
  - tools/test_dw.py runs the bit banger in the simulator against a model of the line, cycle by cycle: reads and
    writes with the server's clock off by up to 1.5%, pauses between its bytes, checksum errors retried. All pass.
  - tools/dwserve.py, a small DriveWire server; tools/xrdev.py --dw serves the disk on XRoar's Becker port.
  - In XRoar 1.12.1, the Becker Kernal reached the deskTop with every sector from the server, opened Notepad and
    System Info, and wrote to the disk.
- **Not tested here:** the bit banger on a real CoCo with a FujiNet or a DriveWire cable (XRoar has no bit-banger
  DriveWire), and HDB-DOS booting it in the emulator (the HDB-DOS ROM at hand is the CoCo 3 build).

## 0.536 (Kernal 0.924)

2026-11-09

- **The UI Library:** TIGER's window parts are now one shared module, "UI Library" (about 1.2K, in the System
  folder), not code copied into every program. The Kernal holds only one call, UICall, and its loader (about 40
  bytes). The library keeps no state between calls (each program has a 20-byte record), so the deskTop, an accessory
  and a dialog can share it, in the OS-9 way. Details: ui-design.md, "The UI Library".
- **Programs moved onto it**, with their size on disk before and after:
  - Calculator 5,546 to 4,817; Clock 3,116 to 2,393; Notepad 2,888 to 2,176; Drives 2,307 to 1,589; Swap Files
    2,892 to 2,169; System Info 3,335 to 2,602; Fonts 1,527 to 794; Display 3,520 to 2,808; Keyboard Mouse 3,624 to
    2,912; Joystick 3,552 to 2,840.
  - The deskTop's window (frame, title bar, close box, status line, pages): 13,746 to 13,600.
  - Disk Copy, File Copy and Format share the library's progress box and bar: 1,577 to 1,483, 1,555 to 1,415,
    1,855 to 1,802.
  - About 8K saved on disk in all, for the 1.2K library. Tora has no window or buttons to move (it draws only its cat);
    the dialog-box programs already use the Kernal's dialogs.
- **TIGER 8, the system font, finished:** renamed from "BSW 8" (fonts/tiger8.txt), and a few letters given TIGER's own
  look (A, C, D, G, M, W, g, y, |). Every width is unchanged, so menus and dialogs lay out as before.
- **Fixed: a closed deskTop window opened again empty** ("0 files", also in 0.535): the kept list had lost its count.
  It is now read again.
- **FujiNet / HDB-DOS** (a tester): TIGER boots from HDB-DOS (the boot loader reads through the ROM), then asks for
  the system disk, because the Kernal drives the floppy controller itself and FujiNet takes its place in the
  cartridge port. A FujiNet (DriveWire) driver is next.
- Checked in XRoar 1.12.1 (xroar-dev), stock 64K: the deskTop (open, root, pages, close and open again), Notepad,
  Calculator, System Info, Fonts, Drives, Clock, Display, Keyboard Mouse, Joystick, Swap Files, a new folder thrown
  away, Format's progress bar. With the MOOH (360K): Notepad and Calculator open and closed. The 156K disk boots.

## 0.535 (Kernal 0.923)

The next part of the UI's list (2026-11-08).

- **The file selector in the new look:**
  - Its list is rounded. The rows are cleared and inverted inside the corners, so the rounding stays when a file is chosen.
  - The scroll bar's thumb is rounded.
- **Notepad and the panels close without a redraw on a stock 64K CoCo 2.**
  - Notepad, Drives, Swap Files, Display, Keyboard Mouse and Joystick give TIGER their window ("TW", as Calculator and Clock). TIGER then keeps only that area.
  - The area is too big for the 3K save-under area, so the rows that fit go there and the rest into pages of the program pool, while it is open. A new kind of entry (split) does this; it is given back when the window closes.
  - Only an accessory's own window may use the pool. A full-screen push, or a big dialog box, still goes to extended RAM or is redrawn, so the pool stays free for the Toolkit and the other modules.
- **Dialog boxes with a text field or a program's own icons are shrink-wrapped too**, as 0.533's plain ones: Rename, the new folder's name, Format's question.
- **Room in the Kernal** (for the theme table to come):
  - MakeDir and MoveFile moved out into a small module, "File Tools", loaded the first time either is used. They work as before; the Toolkit, which GetString needs, keeps its size.
  - Kernal free space: about 200 bytes high, 22 low.
- **Tests:** tools/xrdev.py copies the disk first, so every run starts the same, and types key by key (TIGER reads the keyboard itself). tools/test_toolkit.py loads File Tools beside the Toolkit.
- Checked in XRoar 1.12.1 (xroar-dev) on a stock 64K CoCo 2:
  - Notepad and Drives open and close with the deskTop put back, not redrawn;
  - a folder created and thrown away;
  - Rename shrink-wrapped with its field;
  - with the MOOH: the Clock, then Notepad open and closed.

## 0.534 (Kernal 0.922)

- **TIGER's own system icon** (2026-11-08): a gear in TIGER's rounded frame, for the system modules (Toolkit, VM Manager, Disk Cache, File Selector, Video, File Info, Trash). Before, they had the generic program icon. "OS9" stays for genuine OS-9 files.
- **The Trash (empty and full), the printer and the drive icons in the new look** (they had not been redesigned): rounded where they have corners, and TIGER's 1-pixel shadow, made from each icon's own outline (art/icons.py drop_shadow). The floppies are one pixel smaller to make room for it. The selected drive is now filled by its outline's shape, so the rounded corners stay.
- **Testing in XRoar 1.12.1 with xroar-dev** (2026-11-08): tools/xrdev.py drives milliluk's xroar-dev (XRoar 1.12.1 plus patches for automation) headless. It puts the pointer exactly where wanted, clicks, presses keys and takes screenshots at set emulated times, with or without the MOOH. 85 emulated seconds take about 6 real ones. The binary is built outside the repository (/tmp/xrdev) and its ROMs are never kept in git.
- **Opening a folder no longer blanks the window** (seen while checking the icons): the window and its title stay as they are until the folder has been read, then the new contents are drawn.

## 0.533 (Kernal 0.922)

- **Dialog boxes are shrink-wrapped** (2026-11-08: the Leave-for-BASIC box "has a lot of wasted space ... this is what we really need to avoid on TIGER for the CoCo 2"). A default box that fits 160 wide now:
  - moves its system buttons up to 10 pixels below its last line of text;
  - ends 6 pixels below them (or below the text, if it has no buttons);
  - is centred on the screen.
  
  The Leave-for-BASIC box is 66 pixels tall instead of 96. A box with anything else in it (a text field, its own icons, a graphics string, a file list, a routine of its own) keeps the program's layout.
- **The rest of the icons in the new look:** documents (geoWrite, font, OS-9, RS-DOS files) have TIGER's 1-pixel shadow, and the folder has rounded corners and the shadow. The Trash, the printer and the drive icons keep their shapes.
- **To make room in the Kernal:** four checks for drawing on the back screen are gone (font, pointer, protected box, direct drawing). There is only the screen now.

## 0.532 (Kernal 0.921)

The rest of the UI's to-do list (docs/ui-design.md; 2026-11-08, CoCo 3 work kept for the CoCo 3).

- **OK is drawn the same as Cancel**: no heavier border on the default button, in dialog boxes and in programs. The Kernal keeps one button picture instead of two.
- **The UI places the buttons**:
  - **Dialog boxes:** the Kernal places every system button (OK, Cancel, Yes, No, Open, Disk) itself, at positions for 256 x 192. One meant for the left goes 1 column in, one meant for the right as far in from the right edge, and one in the middle is centred. Which one was meant comes from where the program put it in the box it was laid out for (GEOS's 192 for a default box). The row stays the program's, and a program's own icons are left where it put them.
  - **Windows:** a new shared call, uw_pair, draws a Cancel/OK pair by the same rule, and uw_pairhit says which one was clicked. Clock, Drives, Swap Files, Display, Keyboard Mouse and Joystick use it.
- **TIGER's dialogs fit the 160-wide box:** six deskTop and Trash messages were too wide and fell back to 192. Their text now starts 8 in instead of 16, and four lines are reworded shorter ("could not be moved: the name / is in use, or the disk is full.", "Drive A's disk does not have", "This disk cannot be written: / it is write-protected or RS-DOS."). The Throw-away question is set up before the box opens, so it can be fitted too. Clock Info keeps the 192 box for its clock face.
- **Icons:** the application frame is TIGER's window shape, rounded corners and a 1-pixel shadow, instead of a square frame (art/icons.py; every program and Settings icon).
- **File selector:** its drive box is rounded.
- **An accessory can keep only its window** (the proposal in docs/ui-design.md): "TW" and the window's rows and x just before its start (bottom, top, left, right, the shadow included) tell TIGER to keep only that area instead of the whole screen. Calculator and Clock do this. Their areas fit in the 3K save-under area, so they now close without a redraw even on a stock 64K CoCo 2. Checked in the simulator: the Calculator closed with no redraw.
- **System Info:** the labels start 3 pixels further in ("Extended RAM:" touched the box's edge).
- **Clean-up:** the menus' and text input's switching of dispBufferOn, and the back screen's mirror flag, are gone. The Look byte in the video settings is kept as the theme byte for later.
- The default dialog box's 160-wide layout and the window parts are in include/uiwin.inc and kernal/dlgbox.asm (db_place).
- Checked in XRoar 1.12.1 (the version) with the MOOH: the 360K disk boots through the Clock panel to the deskTop.

## 0.531 (Kernal 0.920)

- **Buttons the same everywhere** (OK and Cancel were not centred in Clock, Display, Joystick and others, and Fonts' OK pressed against the box's edge): the accessories and panels now draw the Kernal's own dialog button (the same picture, from tools/mkdbbtn.py --app) with the label centred the way the Kernal centres it.
- The buttons sit on byte columns, as in a dialog box, and each pair is centred in its window (Clock, Drives, Swap Files, Display, Keyboard Mouse, Joystick).
- Fonts' OK is 16 pixels in from the right edge, as System Info's.

## 0.530 (Kernal 0.920)

Every accessory and panel in the new look (docs/ui-design.md; 2026-11-08).

- **One window style everywhere:** Calculator, Notepad, Clock, Drives, Swap Files, Display, Keyboard Mouse and Joystick have the deskTop's window: rounded corners, a 1-pixel shadow, the black title bar and the close box (an X) at the right. In the panels the close box is Cancel. The parts are shared code (include/uiwin.inc).
- **Buttons:** rounded with the 1-pixel shadow, OK with the default's 2-pixel border, as in the Kernal's dialog boxes. The Calculator's keys are rounded too, and a pressed key is inverted inside its corners. The Clock's time and date boxes and the Calculator's display are rounded.
- **Paging as the deskTop's "< 1/2 >"** (the dog-ears elsewhere should match): Notepad ("< 1/8 >" at the bottom right of a status line), System Info and Fonts (at the bottom left, beside OK), and the panels when a driver's settings take more than one page (between Cancel and OK). A click on the left half turns back, on the right half forward. The dog-ears are gone.
- **Titles:** System Info and Fonts have the black title bar. In the Kernal, a dialog box's text placed at y 12 or above is its title, drawn as a black bar across the top (System Settings, deskTop info).
- **Progress boxes** (Format, Disk Copy, File Copy, Verify) are rounded with the 1-pixel shadow.
- **The Clock at start-up** is offered on the light dot desk, the default, as the deskTop's (it still used the 50% grey).
- Notepad's welcome page explains the new paging.

## 0.529 (Kernal 0.919)

- **No licence claim for now** (2026-11-08): deskTop info says "GEOS-compatible", without "public domain". TIGER's licence will be decided near 1.0.

## 0.528 (Kernal 0.919)

- **No partial drawing at start**: the deskTop shows the plain desk until it has read the disk, then draws the window, the icons and the menus at once.
- **Program buttons in the new style** (the buttons were mixed): System Info (in TIGER info) and Set Clock (in Clock Info) are rounded with a 1-pixel shadow, like OK and Cancel.

## 0.527 (Kernal 0.919)

The deskTop in the new look (docs/ui-design.md).

- **The window** (212 x 110, rounded, 1-pixel shadow):
  - **Title bar:** "A: TIGER", the drive and the disk, reversed on black, with the close box (an X) at the right.
  - **Folder line:** the up button at the left, then the path within the disk ("/USER/Letters"), cut from the left a whole folder at a time with "...".
  - **8 icons:** names on one line, cut with "..." (as Apple II GEOS).
  - **Status line at the bottom:** "1 file 442K free", and the pages "< 1/2 >" at the right in place of the dog-ear. A click on its left half turns back, on its right half forward.
- **The top line:** white across the screen with one line under it; the clock has no box.
- **Labels:** one style everywhere: Printer and Trash are plain; reversed means selected (the current drive). Drive names that do not fit end in "...".
- **The desk:** the light dot pattern is the default background (Display still offers the others).
- **The Classic look is gone:** the Display panel no longer has a Look setting.


The new look in the Kernal (docs/ui-design.md).

- **Dialog boxes:**
  - Rounded corners and a 1-pixel shadow (RoundBox, a new TIGER call).
  - The default box is 160 x 96, centred, and a GEOS program's x positions are scaled by 4/5 to fit it (a Cancel button at 136 lands at 108).
  - **Fit check:** the Kernal first measures the box's texts in the system font. A box whose text would not fit, or that draws for itself (a graphics string, a file list, a routine of its own: they draw where GEOS's box was), gets GEOS's 192 x 96 instead, unscaled, in the new style. TIGER's own dialogs will be laid out for 160 one by one.
- **Menus:** the bar is white with a line under it and no lines between titles. Pull-down menus are rounded with a 1-pixel shadow, no lines between items, and the chosen item is a reversed bar inside the corners.
- **TitleBar:** a solid black bar with the title reversed.
- **The Classic GEOS look is gone from the Kernal** (the deskTop and the accessories follow next).
- **Fix:** a pull-down menu could close as the pointer moved into it. The pointer moves in the frame interrupt, and a move between two of the menu's checks looked like leaving it. The checks are now made with interrupts off (seen in the simulator, about 1 time in 3).


The first step of the new UI (docs/ui-design.md; 2026-11-08).

- **No more back screen: programs get 22K instead of 19K**, on every machine.
  - The 6K back screen ($1C00-$33FF) is replaced by a **3K save-under area** ($1C00-$27FF, kernal/saveunder.asm). It keeps what each open submenu, dialog box and desk accessory covers, and puts it back when they close.
  - **Anything bigger than 3K** (a desk accessory, which keeps the whole screen, or full-screen video):
    - With extended RAM (a MOOH, a CoCo 3), the screen goes to one 8K block reserved there.
    - Without it, the program redraws: GEOS's recoverVector, which the deskTop now sets.
  - **The back-screen bit of dispBufferOn is ignored:** everything is drawn on the screen.
    - RecoverRectangle puts back from the newest kept area that holds it; ImprintRectangle keeps an area.
    - ShowPage always shows the screen.
  - The Toolkit's screen calls and the deskTop work on the one screen.
- **Room in the Kernal for it:**
  - **The pointer's images:** the 8 pre-shifted pointer images are made at start-up into RAM ($8C00) from one arrow.
  - **Dialog buttons:** they are one rounded picture with their words drawn over it, the first piece of the new look (the default button, OK or Open, has a double border).
- Checked in the simulator on a stock 64K CoCo 2: menus and dialog boxes open and close with the screen put back, and the Calculator closes with the deskTop redrawn. Checked in XRoar 1.11 with the MOOH: the Clock panel at start-up (the extended-RAM path), then the deskTop.

## 0.524 (Kernal 0.917)

- **The apps menu keeps drive A's programs** (opening the TigerWRITE disk in drive B left only TigerWRITE). Another drive's programs follow drive A's, names already listed are skipped, and a program on the other drive is started from its own drive.

## 0.523 (Kernal 0.916)

- **The geoWrite runtime disk** (2026-11-08): a bootable disk with geoWrite as its only program.
  - It has no deskTop and no desk accessories. It carries the Kernal, the parts programs call through the API (Clock panel, Toolkit, Disk Cache, VM Manager, File Selector, Video, Swap Files), the fonts and geoWrite.
  - It boots as TIGER does: the Clock panel first, then geoWrite.
  - Quitting geoWrite (CLEAR+Q, or quit in the geos menu) goes back to Disk BASIC with a cold start, at its OK prompt.
  - Built by `make build/coco2/geowrite720.dsk` and `geowrite360.dsk`.
- **Autostart:** a plain file named "Autostart" in the top folder names, on its first line, a program to start at boot instead of the deskTop. If the disk has no DESK TOP, leaving that program returns to BASIC. tools/mkdsk.py writes it with `--autostart NAME`, and `--runtime` leaves the deskTop off the disk.
- **geoWrite, step 0:** written from scratch to geoWrite's document format, so documents can move between the C64, C128, Apple II and the CoCo. This build has the menus (geos, file, edit, options, page, font, style, with their CLEAR+key shortcuts), the ruler strip and the page, the About box, and quit. Editing, opening and saving come next; the menu items for them say "not ready yet".

## 0.522 (Kernal 0.915)

- **Virtual memory's page-outs to a MOOH are safe on a CoCo 2.** The Kernal's mooh_xfer writes 8 bytes at a time and puts back the CoCo's own bytes under the window, as the disk cache does since 0.521. An 8K page takes 0.6 s on a CoCo 2; a CoCo 3 keeps the quick way (0.16 s). tools/test_mooh.py checks it against a MOOH that, like the SAM, writes the CoCo's own RAM too.
- **GEOS 128's calls**, so 164 of the 170 jump-table entries now work:
  - **HideOnlyMouse** takes the pointer off the screen until the main loop is idle.
  - **SetMsePic:** r0 = 0 or 1 gives the arrow. Otherwise r0 points to a picture of 10 rows, each a halo word and a picture word, at most 9 pixels wide, with the hot spot at its pixel (1, 1).
  - **MoveBData, SwapBData, VerifyBData, DoBOp:** the C128's back RAM (bank 0) is 64K of virtual memory, taken the first time it is used. Bank 1 is ordinary memory.
  - Still not done: the C128's 80-column and colour calls, and AccessCache, which are for the CoCo 3.
- **The Clock panel by keyboard:**
  - Type the numbers: two digits each, then it moves on to the next field.
  - Tab (SHIFT+RIGHT) or the arrows move between fields.
  - A or P sets AM or PM.
  - ENTER is OK.
- **To make room in the Kernal:** GetString moved into the Toolkit. It is GEOS's call, and programs use it as before.

## 0.521 (Kernal 0.914)

- **Fix: the disk cache froze a CoCo 2 with a MOOH** (in XRoar 1.11).
  - **Cause:** on a CoCo 1 or 2, the SAM writes the CoCo's own RAM even when the MOOH supplies the byte. So writing a sector into the MOOH through the cache's window also overwrote the program under the window; here it was the deskTop's code.
  - **Fix:** the cache now writes 8 bytes at a time, keeping the CoCo's own bytes under each piece and putting them back. A CoCo 3's MMU really does redirect writes, which is why it worked there.
  - The module is now 596 bytes, which takes 3 pages: on these machines programs get 18.25K.
- **Still to fix:** virtual memory's page-outs to a MOOH on a CoCo 2 have the same flaw (the Kernal's mooh_xfer).

## 0.520 (Kernal 0.914)

- **Swap files follow the hardware** (2026-11-08):
  - **With extended RAM** (a MOOH or a CoCo 3), the swap file is not used: virtual memory works in the extended RAM alone.
  - **Without it**, a cold start makes the boot disk's swap file as large as its kind allows: 32K on a 360K disk or smaller, 64K on a larger one. It does this only if the disk has room and is not write-protected, and it never makes a swap file smaller.
  - Hard disks will be exempt, when support for them comes.
- The Swap Files panel has a mode for this that shows nothing.

## 0.519 (Kernal 0.913)

- **A disk cache in extended RAM** (MOOH cartridge or CoCo 3). With a MOOH, TIGER kept reading the floppy and reloading the deskTop.
  - Every sector read from a disk is kept in the extended RAM, and reading it again comes from there.
  - A sector written through WriteLSN goes to both the disk and the cache.
  - A write any other way (WriteBlock, WriteTrack, Format) clears that drive's cached sectors.
  - Sector 0 is still read from the disk each time, since it is how TIGER notices that a disk was changed.
  - The cache is the "Disk Cache" module in System, loaded at start-up. It keeps 488 bytes (2 pages) of the program pool (chosen), so programs get 18.5K instead of 19K on these machines only. A stock 64K CoCo 2 is unchanged.
  - **Sizes:** with 48 or more 8K blocks of extended RAM, 256K of sectors (a MOOH or a 512K CoCo 3). With 24 or more, 128K. On a 128K CoCo 3, 32K.
  - Virtual memory keeps the rest of the extended RAM.

## 0.518 (Kernal 0.912)

- **University:**
  - A number of glyphs sat one row above the baseline (e, s, v, w, B, D, H, K, N, R, U, V, W, Y and others, in both sizes); they are on it now.
  - f, l, h, k and p lost a column of space.
- **Tora no longer flickers.** Each step is put together off the screen, and every screen byte is written once, with no moment when the cat has been erased.
- **The apps menu lists everything in the Applications folders** (the top one and USER's), including the desk accessories kept there. The geos menu still lists every accessory, as GEOS does.
- **The clock comes first.** At a cold start the Clock panel is offered on the empty grey desk, before the deskTop loads.
- **DupFile** moved from the Kernal into the Toolkit, to make room for the disk cache. It works as before.

## 0.517 (Kernal 0.911)

- **Apple II GEOS's calls** (docs/toolkit.md): 19 calls, with the parameters Apple II GEOS uses.
  - **Fonts:** SaveFontData, RestoreFontData, EraseCharacter.
  - **Patterns and sound:** GetPattern, SetUserPattern, Bell.
  - **The screen:** CopyLine, CopyScreenBlock, CopyFullScreen, GetScreenLine, PutScreenLine.
  - **Folders:** GetPathname, DownDirectory, UpDirectory, GoDirectory, MakeSubDir, DeleteDir, FdFTypesInDir, FndFilinDir.
  - All but MakeSubDir live in the "Toolkit" module, loaded the first time a program uses one.
- **The font IDs checked** against the GEOS font files themselves: University 1, California 2, Roma 3, Dwinelle 4, Cory 5, Tolman 6, Bubble 7. TIGER's are right.
- **Fix:** FindFile returned a wrong error code (the name's address instead of FILE_NOT_FOUND) when it had looked along its search path.
- **Clock and serial-port drivers:** their interfaces are designed (docs/boot-and-drivers.md, section 16a), on Apple II GEOS's.

# TigerWRITE change log

TigerWRITE, the word processor, has its own version number (2026-11-08). It is independent of TIGER's, and its disks carry it: `tigerwrite-0002-360k-40track-swap32k.dsk`.

## 0.002 (on TIGER 0.523)

- **Named TigerWRITE** (2026-11-08): it is not GEOS's geoWrite, just as TIGER is not GEOS. The program, its disk (TIGERWRITE), its Autostart entry and its build targets (`make build/coco2/tigerwrite720.dsk`, `tigerwrite360.dsk`) carry the name. It still reads and writes geoWrite's document format.
- Its info box shows both numbers: TigerWRITE's and TIGER's.

## 0.001 (on TIGER 0.523)

- The first build: the menus with their shortcuts, the ruler strip, the page, the info box, and quit to Disk BASIC. It shipped as geowrite-0523.
