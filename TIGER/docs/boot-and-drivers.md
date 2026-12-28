# TIGER boot, init and drivers: the thin core design

Status: design, agreed 2026-11-07 (sections 9-23 added the same day). Nothing here is built yet. Current state (Level I 0.501, Kernal
0.901): one resident Kernal of about 23K, loaded by the track 34 bootstrap from the hidden root file `.KERNAL`.

**Points of reference (2026-11-07):** GEOS 128 and Apple II GEOS come first, before the C64 version:
their deskTops and hardware are closer to the CoCo's (GEOS 128: 128K in two banks, the 80-column screen, INPUT_128,
Configure 128 with RAM expansions; Apple II GEOS: ProDOS folders, 128K with the auxiliary 64K switched in, mouse or
joystick without custom chips). Where this doc describes the C64 version (section 13), the C128 or Apple II way
wins once checked, against the reference material rather than memory. That material is copyrighted:
reference only, never in git or on the disks.

## 1. Goals (the words, 2026-11-07)

- "a very-thin kernel just for 64k use with the bare minimum in terms of features and loads drivers as it needs it."
- "on a machine with more physical ram (extended ram, not swap) programs can afford to stay in memory."
- The CoCo 3's MMU and double-speed poke are not a "CoCo 3 mode"; they belong in a module, not the core.
- A boot stage that "loads, marks what known hardware the coco has, looks at the modules/drivers folder then hands
  the modules to the kernal before removing itself", called **init**, as in OS-9 and Unix.
- Swap stays for storage media only; extended RAM (MOOH, a CoCo 3's own) is RAM.

## 2. Boot order

1. **Bootstrap** (track 34, Disk BASIC's DOS command loads it at $2600). Today 813 bytes of the 4,608-byte track.
   It finds the Kernal by path, `/System/KERNAL` (one directory lookup per path step), checks its checksum, loads it
   at $9500 and jumps to it. The Kernal leaves the root: no more `.KERNAL`. Later, the bootstrap may choose a
   Kernal build for the machine (a 64K core, an enhanced one), the same API either way.
2. **Kernal core** starts only as far as reading the disk needs, then loads `System/Init` into the workspace
   ($3400-$7FFF; free at boot) and runs it.
3. **Init**:
   - probes the hardware and writes the **hardware table** (section 5) into fixed Kernal memory;
   - sets up what the hardware needs once: the CoCo 3's GIME init, task map and double speed; the MOOH's MMU and the
     copy of the Kernal's top part into its block $3E; RAM sizing;
   - reads TIGER Prefs (drive kinds, the look, the manual Multi-Pak slot choices) and the boot disk's kind
     (today's cf_boot);
   - reads `System/Drivers`, matches each driver's header against the hardware table, loads the resident ones into
     the **driver area** and records the on-demand ones in the **driver table**;
   - exits. Its memory goes back to the workspace; the deskTop loads.
4. **deskTop**.

Init uses the Kernal's own file routines (FindFile, ReadFile), so only the bootstrap carries its own directory reader.

**Safe mode:** SHIFT held at boot makes init load only the drivers the core cannot run without, so a bad driver
cannot stop TIGER from booting.

## 3. The thin core (resident)

What GEOS programs call constantly and expect at once, at the fixed jump table addresses:

- the jump table itself (fixed; moved routines get stubs, section 4);
- graphics, the system font, text drawing (PutString, PutWrap, TitleBar);
- menus, dialogs (DoDlgBox), the pointer;
- the file system (RBF, FindFile, VLIR) and the floppy disk driver;
- the memory manager and the module loader;
- the hardware table and driver table;
- the theme (uiTheme).

Estimate: 14-15K, against about 23K now.

## 4. Drivers and the driver area

**Moved out of the core** (sizes from the 0.901 build):

| Part | Size | Loaded |
|---|---|---|
| Start-up: detection, GIME/MOOH set-up, settings, boot-disk kind (start.asm, parts of kernal.asm, hw.asm) | ~800 | never resident: init does it |
| Input drivers: joystick, keyboard mouse, mouse | ~1.6K | the selected one only (~1K back) |
| RS-DOS reader (rsdos.asm) | ~450 | when an RS-DOS disk is mounted |
| MMU driver: extended-RAM transfers and far calls (mooh_xfer, fc_swi3) | ~200 | only with a MOOH or a CoCo 3 |
| File duplicate (filedup.asm) | ~330 | on demand (the deskTop's copy) |
| GetString (getstr.asm) | ~630 | possible; used often, so maybe kept |
| File Selector, VM Manager | modules already | on demand |
| Later: printer, extended window driver, other disk controllers, CoCo 3 video (Level 2) | | by hardware or Settings |

**The driver area** is the Kernal-region memory the thin core frees (8-9K), not the 19K workspace. Loading drivers
into the workspace would just move the cost; in their own area the workspace stays whole, and can later grow if the
memory manager takes freed pages as a second pool. A driver not in use can be dropped to make room (it reloads from
`System/Drivers`). Drivers using the MMU must sit in the driver area, which the MMU never remaps (the workspace
windows are what get switched).

**Stubs:** a routine that moved keeps its jump table entry; the entry points to a stub that loads the driver on the
first call, then jumps on (the mechanism vm_desc and fs_desc use today, in modstub.asm).

**Driver file header** (first bytes of the module, after the module header):
- the hardware it serves (IDs from the hardware table; "any" for software drivers such as RS-DOS);
- resident or on demand;
- the Kernal calls or vectors it supplies;
- the lowest Kernal revision it works with (the 0.001 revisions: an old driver never loads into a newer core by
  mistake);
- its size and memory needs.

### Disk drivers as built (0.543-0.545)

- **The boot driver** sits in the driver area at the Kernal's end (DRV_AREA), put there in the boot image by
  tools/mkkimg.py: the floppy driver (drivers/floppy.asm; absolute, its timing loops need it) or DriveWire
  (drivers/dw.asm). Every drive starts on it.
- **Other drives' drivers** are files in System, loaded at start-up by the "Drivers" module when a drive's kind names
  one (driveType bits 4-6, TIGER Prefs): 1 "DriveWire" (bit banger), 2 "Becker", 3 "IDE". Each is an OS-9 module,
  position-independent (tools/piccheck.py: built at two addresses, the same bytes), loaded once for all the drives it
  serves into pages of its own. The Kernal keeps a driver per drive (dv_tab) and calls through it.
- **The interface** (include/drvif.inc): init, on, off, tracks, read/write one sector (dv_lsn: the LSN), NewDisk,
  WriteTrack, then a flags byte and a name. A driver calls the Kernal by JSR (never LBSR: it is relative).
- **IDE** (0.545): the $FF50 interface (Glenside, SuperIDE, CF adapters); 256 bytes used in each 512-byte sector; a
  volume is 16MB at most (16-bit LSNs), so each IDE drive letter is the next 16MB of the hard drive. In a Multi-Pak
  the driver selects the interface's slot (SCS) for each sector and the floppy's after: $FF50-$FF5F is the floppy
  controller's too.
- **24-bit sectors** (0.747): the Kernal's dk_rw hands every driver dv_alsn, 3 bytes: the drive's partition start
  (dv_part, 3 bytes for each of the four drives) + the volume's LSN (dv_lsn). IDE, the MOOH's SD card, the CoCo
  SDC, DriveWire, the virtual hard disk and PSG RAM send all 24 bits to their hardware (16M sectors, 4GB). Drivers
  (apps/drivers.asm dr_parts) sets dv_part at every start-up; until the partition table it keeps the old layout:
  the IDE drives are the hard drive's 16MB slices in order, every other drive starts at 0. A volume is still
  65,536 sectors at most until RBF's LSNs in the Kernal are 24 bits (the next step). Tested by tools/test_part.py.
- **Swap with a hard drive** (0.545): swOnly names the first IDE drive; only its swap file is used, at any size.
- **RAM0, the CoCoPSG's RAM disk** (0.746; drivers/psgram.asm, "PSG RAM", kind 8). driveType's kind is 4 bits
  from 0.746 (bits 4-7); kinds 8-15 are RAM disks, bit 7 set as GEOS marks a RAM drive. A RAM disk is only ever on
  real RAM (here the PSG's static RAM, never its flash, never memory that could be swapped out).
  - The PSG's 512K is 64 banks of 8K seen at $C000-$DFFF (bank register $FF5A, bit 7 the RAM; control $FF5D, bit 3
    writes allowed). The window is the cartridge ROM's, so it is seen only in ROM mode, where the Kernal at
    $9500-$FEEE is hidden. A 9-byte stub on the system stack moves one byte per call (ROM mode on, the byte, ROM mode
    off), with interrupts off; the buffer may be anywhere.
  - A '783 SAM selects the cartridge for writes to $C000-$FEFF in all-RAM mode too, so the PSG's writes are allowed
    only while a sector is copied; otherwise the Kernal's own writes there would reach the bank in the window.
  - With a Multi-Pak the PSG's slot is selected (SCS and CTS) for each sector and the old selection put back. The
    slot is found at start-up by its RAM: the bank register must read back, then a byte of LSN 0 is turned over and
    read back (a ROM does not change). In a slot that is not the PSG's, $FF5A and $FF5D are put back: they are the
    floppy controller's sector and track registers there.
  - The volume: 113 tracks of 18 (2,034 sectors), named RAM0, with a 256K swap file; the deskTop makes .Trash when
    it is needed. At start-up, if LSN 0 is not this volume, the empty one is written from tools/mkpsgvol.py's
    template. The RAM keeps it over a reset, not over power-off. RAM0 is the swap drive (swOnly), ahead of any hard
    drive: it is the fastest swap there is.
  - The driver is 3 pages (Drivers keeps no more for it on a 64K Color Computer). Tested by tools/test_psg.py and
    in XRoar with tools/xroar-patches/0002 (-cart cocopsg; xrdev.py --psg puts it in slot 2).
    Its flash can be erased and written there too (as a 39SF040's), and the file PSGFLASH
    names keeps it over a power-off; tools/check_romstart.py tries both, and a cartridge
    that starts an installed hard drive at power-on.
- **The system drive** (0.546): sysDrv, A or a hard drive with System on it, found by the Drivers module at start-up;
  the floppy is then only the launch disk (Kernal, TIGER Prefs, Drivers, the drive's driver). The letters as DOS has
  them: floppies first, the others from C (or after the floppies).
- **Drivers that outlive a version** (2026-12-23): the Kernal's own drivers are assembled with its addresses
  (dvsyms.inc) and belong to it. A driver made with the SDK gets them at start-up: DV_INIT's Y points to a table
  (include/drvif.inc, DA_: the 24-bit sector, the write flag, the cache's call, DV_LIVE), made by apps/drivers.asm, so
  it costs the Kernal nothing. sdk/include/diskdrv.inc is the shared part, sdk/tools/drvtest.py the test. Such a
  driver takes the file name of a kind that exists; a kind of its own is still to do.
- **Still to do:** the floppy driver as a file (it must be made position-independent); Settings > Drives offering
  the kinds; booting from a hard drive; SCSI and the CoCo SDC.

## 5. The hardware table

Written by init, read by everything else: the Kernal, drivers, System Info (which stops probing itself: its ROM scan
and Multi-Pak code go away), Settings.

- computer: CoCo 1/2 or CoCo 3; CPU speed (0.89 or 1.79 MHz);
- RAM: base 64K; extended RAM kind (none, MOOH, CoCo 3's own), size, first block (mmuKind, moohN, moohB0 today);
- Multi-Pak: present, the selected slot, each slot's cartridge (ROM ID, disk controller kind), the manual slot
  assignments from TIGER Prefs;
- disk: controller kind, drives and their kinds (the boot disk's for drive A);
- input devices found; later the printer, a real-time clock, hard disk controllers.

Probes must be ones that cannot hang (the palette read-back for a GIME, the MMU read-back for a MOOH, as now).

## 6. Folders

- `System`: the Kernal, Init, the deskTop, TIGER Prefs, fonts, panels, utilities.
- `System/Drivers`: the drivers init matches and loads.
- `Storage`: dormant drivers. Settings turns one on by moving it into `System/Drivers` (or a flag); it loads on the
  next boot.
- `Applications` (root or USER), `USER` (home, Trash): as built in 0.501.

- **Next update (agreed 2026-11-09): System's subfolders and a Paths file.** System/Fonts, System/Libraries (UI
  Library, Panels, Toolkit, File Tools, File Selector, Sprites), System/Drivers (Video, Disk Cache, VM Manager, later
  printer and DriveWire); System keeps DESK TOP, TIGER Prefs and the panels. The system's search order is fixed and built in (
  2026-11-09: no reason to edit it): System, its Libraries, Drivers and Fonts. The exception is the own path,
  as OS-9's or a .bashrc: a profile file in USER (USER/.profile, hidden as "." names are), read once at start-up
  into a small table searched after the system folders, so a user adds folders without the Kernal or the system
  settings being touched; if it is missing or
  damaged, the Kernal falls back to System alone, so a bad edit cannot stop the disk booting. Frequently used folders
  first, the list short (each folder searched is a sector read or two on a floppy); on the 157K disks perhaps Fonts
  and Libraries only (a folder costs about 1K). Also found (2026-11-09): after the deskTop loads, about 30 s (emulated) pass with only the desk
  showing while it reads about 300 sectors, the header of every file in System, fonts included, to build the apps
  and accessories menus; System/Fonts takes most of that away, and the scan should read only what it needs.

## 7. Machines with extended RAM

With a MOOH or a CoCo 3, things stay in memory instead of being reloaded from disk:

- a program left keeps its memory in extended RAM; switching back is instant;
- the deskTop stays resident: returning from a program needs no disk load and no directory re-read;
- desk accessories reopen without the disk; loaded drivers are never dropped for space.

The workspace's $4000-$5FFF and $6000-$7FFF are exactly two 8K MMU blocks, so 16K of the 19K changes hands by
remapping (microseconds); $3400-$3FFF shares its block with system memory and is copied. When extended RAM fills,
the least recently used program is dropped (dozens fit in a 512K CoCo 3 first). What extended RAM is not holding
programs serves virtual memory, ahead of the swap file. A minimised window (the extended window driver, noted
2026-11-03) is a program keeping its blocks.

A stock 64K machine reloads from disk as now.

## 8. CoCo 3 and MOOH

- Init does the one-time work: detection, GIME INIT0 ($CC), task 0 map ($38-$3F), RAM sizing, double speed ($FFD9);
  for the MOOH, its MMU and the Kernal's top 8K copied into block $3E (its segment 7 always shows the cartridge).
- The MMU driver (transfers, far calls) loads only when extended RAM was found. A stock CoCo 2 carries no CoCo 3 or
  MOOH code.
- What stays in the core: the hardware table's entries and the double-speed check in the disk spin-up wait.
- A MOOH warm reset (the reset button) must restore its mapping: either a small reset routine in the MMU driver or
  init's set-up run again. To decide when built.
- Level 2 adds the CoCo 3's video and other features as drivers on the same core.

**The CoCo 3 version (2026-11-07): fully windowed, thanks to its RAM, with a more capable Kernal.**
Where the 64K core keeps one tool open at a time, the CoCo 3's build (the enhanced Kernal the bootstrap picks,
section 2) makes windows standard: deskTop folders, accessories, tools and programs in movable, minimisable windows
(the extended window driver, noted 2026-11-03, becomes part of that build), kept resident in its RAM (section 7),
with the context menu and the second button (section 11) and double speed. The same GEOS API underneath; Level 2
adds the GIME's video on top.

**CoCo 2 programs on the CoCo 3 (2026-11-07).** The CoCo 2 being black and white only means a CoCo 2 program's screen is plain 1-bit pixels, never
relying on artifact colours (which a CoCo 3 on RGB cannot show): only size differs.

1. **Through the API, scaled, in a window:** a program drawing only through Kernal calls has its 256x192
   coordinates mapped onto the CoCo 3's screen; in a 640x192 mode, doubled horizontally to 512x192 (whole pixels;
   about the same shape on the monitor, the 640-mode pixels being half as wide), in a window beside native programs.
   GEOS 128's precedent: 40-column programs in 80-column mode set `DOUBLE_W` (and `ADD1_W`) on x coordinates and the
   Kernal doubles them; TIGER's CoCo 3 Kernal applies the doubling automatically to programs marked as CoCo 2
   programs.
2. **Full screen in the CoCo 2's mode,** for programs that write to the screen directly (no API can scale those):
   the GIME shows the CoCo 2's 256x192 mode natively; TIGER switches to it while such a program runs (the layout it
   expects, at double speed, fully compatible, not in a window).

**The screen-size rule: TIGER programs work as geoWrite 128 does (2026-11-07).** geoWrite 128 is one
program that checks which screen it is on (GEOS 128's `graphMode`: 40 or 80 columns) and lays itself out for it.
TIGER's word processor, and every TIGER program from the CoCo 2 version on, does the same: the Kernal reports the
screen's width and height (two values); programs read them and never assume 256x192. One program file: on a CoCo 2
it lays out for 256x192, on a CoCo 3 for 640x225 (a wider page view, more lines, unscaled). The CoCo 3 version
supplies fonts drawn for its pixels, chosen by the API, so the program does not change: the system font plan of
2026-10-28/31 (the design document's font manager): BSW 8 built into the CoCo 2 Kernal; on the
CoCo 3, BSW 9 at 320 wide (BSW 8 alongside) and a 640-wide BSW variant at 640, as GEOS 128's 80-column Kernal has
(its "BSW/9 variant for screens with a 640px width"); the font manager picks by screen mode. Documents keep their
own font and size on every machine. Programs that ignore the rule run through
the scaled window (1 above) or full screen (2).

**In reverse: a CoCo 3 program on a CoCo 2 (2026-11-07).** It runs if it keeps to what both share:

1. it reads 256x192 and lays out for it, with a layout that works that small (menus within 256 pixels, windows
   and dialogs no larger than the screen): geoWrite 128 had to work on the 40-column screen too;
2. only calls both Kernals have; a CoCo 3-only call (resizable windows, the CoCo 3's video modes) is avoided or
   checked first: on a CoCo 2 it returns "not supported" (as GEOS 128-only calls do on TIGER now);
3. it fits the CoCo 2's workspace (19K; 25K with the back screen off), with overlays as geoWrite;
4. it times things through the API, not delay loops (it runs at half the CoCo 3's speed: slower, still right);
5. colour calls (if the CoCo 3 version adds them) fall back to black and white on a CoCo 2.

Fonts and icons: the API picks the CoCo 2 versions. **The program's file header states** the lowest machine it runs
on ("CoCo 2 or later"), the memory it needs, and whether it requires CoCo 3-only features. The Kernal checks them
when the program is opened and says why it cannot run ("This program needs a CoCo 3", "needs more memory") instead
of failing halfway. A program written to the shared rules is simply a TIGER program for both machines, as a GEOS
128 program written for both modes runs in 40 or 80 columns.

A flag in the program's file header says it draws only through the API (the GEOS rule): such programs get the
window, others full screen; a setting can force full screen for one that misbehaves in a window.

## 9. Memory priority: RAM, extended RAM, swap (discussed 2026-11-07)

Where a page of memory lives, fastest first: the workspace (where code runs), extended RAM (a remap or a quick
copy), the swap file (a disk write and read), the original file on disk.

- **Only changed data goes to swap.** Code, the deskTop, drivers and fonts exist on disk already: when room is
  needed they are dropped and reloaded from their own files, never written to swap. Swap holds data a program has
  changed (virtual-memory pages, a document in editing). The planned swap slot table makes unchanged pages droppable
  instead of rewritten each time they leave memory.
- **Inside extended RAM:** the running program's data comes first; kept programs (section 7) are dropped oldest
  first when it needs room, since they reload from disk. Swap is touched only when extended RAM holds nothing but
  live data.
- **Several swap files:** a hard disk before a floppy; a drive the program is not reading from before one it is;
  the Swap Files panel can set the order.
- Open: a minimum of extended RAM reserved for kept programs (so a hungry program cannot push the
  deskTop out); whether swap is used at all once extended RAM is full, or the program is told it is out of memory;
  whether the deskTop is always kept resident with extended RAM.

**Swap on a hard drive or SD card (discussed 2026-11-07).** Question: can a swap file there substitute for RAM on
a CoCo 2? In capacity yes; in speed and transparency only partly.

- **Capacity:** a swap file of megabytes instead of a floppy's 32K, for programs that use virtual memory (handles,
  windows onto data, overlays): long documents, large spreadsheets, big overlay sets. The MOOH's idea, slower.
- **Speed** (estimates, an 8K page): extended RAM remapped, microseconds; ordinary RAM copied, ~0.07 s; SD card or
  hard drive (CoCo SDC, IDE interfaces), ~0.15-0.3 s (the 6809 moves each byte through the port, ~10-15 cycles a
  byte); DriveWire over the serial port (57,600 baud on a CoCo 2), ~1.5 s; floppy, ~1-2 s. Fine for programs that
  work on one page of data at a time; a stall for those that jump about.
- **Not transparent:** the CoCo 2's 6809 has no MMU and cannot trap a memory access, so a page cannot be swapped in
  when touched; only programs asking through the virtual-memory calls benefit, and code only as overlays the program
  loads. GEOS works the same way on the C64.
- **Flash wear:** the swap slot table (unchanged pages dropped, not written back) matters more on an SD card.
- Needs hard drive drivers first (the driver API, section 16).

**The deskTop reloads from its file** (
 Yes; writing it to swap would be a 16K write plus a 16K read against a 16K read). Leaving, it saves its
place in a few bytes of Kernal memory: the folder path, the icon page, the selection. Reloaded, it picks up there
instead of starting over in USER. Only the directory and the visible page's icons are read again. If the system
disk is not in the drive, TIGER asks for it, as now.

## 10. The Trash (discussed 2026-11-07)

- **One hidden `.Trash` in each disk's root** (not a folder in USER, not one per folder). Hidden as `.swap` is.
- **Delete moves**, it does not copy: the file's directory entry goes into its own disk's `.Trash`, at once, any
  size. No limit but the disk's free space. Files never move between disks by being trashed.
- `.Trash` keeps a small hidden record of each file's original folder, for Put Back (to USER if that folder is
  gone). Same names from different folders get a suffix in the Trash ("Memo 2"); Put Back restores the real name.
- **The waste basket window:** one page per disk in a drive, headed "A: TIGER, 6 files, 40K", turned with the
  dog-ear; a page with more icons than fit scrolls or pages within that disk. Put Back and Delete act on the page
  shown; Empty Trash asks: this disk, or every disk in a drive.
- **Free space** shows what the Trash holds ("120K free, 40K in Trash"); a save or copy that runs out of room offers
  to empty the Trash.
- **With a hard disk or SSD: a master list** on it of trashed files on every disk seen (disk ID and name, file
  name, size, original folder). Disks not in a drive show as pages marked "not inserted"; Put Back or Delete there
  asks for the disk by name. The disk is the authority, the list only an index: on each insertion TIGER compares the
  disk's `.Trash` (with a change counter kept in it) against the list and corrects the list. Floppy-only systems
  have no master list and show the disks in the drives; nothing changes when hard disk drivers arrive.
- **GEOS compatibility:** programs calling DeleteFile still delete for real; only the deskTop trashes. (C64 GEOS's
  waste basket held only the last file deleted, for undo.)
- **Built in 0.6 (0.504):** apps/desktop/trash.asm (the deskTop's part) and apps/trash.asm (the Trash accessory: Put
  Back, Empty Trash). The origin folder is kept in the Trash entry's spare bytes ($1B-$1C, stamped by MoveFile: GEOS
  names end by byte 16), and checked to be that folder still (a directory whose "." points at itself) before Put
  Back uses it; else USER, else the top. A name already in the Trash: "name 2" to "name 9" (kept on Put Back).
  /.Trash is made on first use on disks without one. The full/empty icon is scanned when the disk changes.

## 11. The deskTop's menus by context (discussed 2026-11-07)

Programs already bring their own menu bar (GEOS). The deskTop's menus change with the window in front, like the Mac
OS menu bar:

- a folder window: `geos  apps  file  folder  view  disk  options`;
- the waste basket window: `geos  apps  file  trash  view` (trash: Put Back, Delete, Empty Trash);
- no window, or drive icons only: `geos  apps  disk  options`.

The memory is in the code behind the menus, not the tables (a few dozen bytes each). Code reached from one menu only
is a module loaded on first use and dropped when memory is short: the deskTop split, organised by menu. The **file**
menu stays resident (no second mouse button for a context menu; Open, Duplicate, Rename, Info and Delete are used
constantly); the disk menu is mostly launchers for the utility modules already. Rules: the **geos** menu stays first
and unchanged, as in every GEOS program, and **apps** is in every context (section 12); menus change only when the window in front changes, never under the
pointer. With extended RAM the menu modules stay loaded. On a stock 64K machine this is where most of the deskTop's
5K saving comes from.

**First part built in 0.6 (0.503):** TIGER Info, Clock Info and the Settings box became SYSTEM accessories (the
deskTop: 15701 -> 13334 bytes), which made room for Display and its Video driver beside it on a 64K machine. A
button inside one of them (System Info, Set Clock, a panel) answers through daReply ($85FF) with the panel's name in
utilName, and the deskTop runs it once the box has closed (dt_run_acc). The Trash window's bar (geos apps file trash)
is the first menu context. Still to do: the folder/view/disk menus' code as modules loaded on first use.

**Windowed tools add a menu (2026-11-07):** the deskTop's menus stay while you are on the deskTop; a
windowed tool (the disk utility, an accessory, a settings panel) adds its own title to the bar while it is open,
e.g. `geos  apps  file  folder  view  disk  options  utility`, gone when it closes. Full-screen applications such as
geoWrite replace the bar with their own, as GEOS programs always have. The added menu's table and code belong to the
tool's module (in memory only while the tool is). DoMenu takes one table, so the deskTop keeps a spare title slot at
the end of its bar and redraws the bar with the tool's menu, then without. A GEOS accessory that does not know the
new call behaves as on the C64 (it takes the screen; the menus wait). With the extended window driver (MOOH, CoCo 3)
the added title is the front window's; on a stock 64K machine one tool is open at a time.

**Future, for the CoCo 3: a context menu (2026-11-07).** A click with CLEAR held (CLEAR is TIGER's command
key; CLEAR+0 opens the geos menu), or the second button where the hardware has one (the CoCo 3's ports read two
buttons per joystick; two-button mice; reported by the input driver), shows a vertical menu at the pointer, its items
by what is under it:

- a file (or the selection): Open, Duplicate, Rename, Info, Delete;
- empty space in a folder window: New Folder, view options;
- a drive icon: Open, Rename Disk, Verify, Format;
- the waste basket or a Trash page: Put Back, Delete, Empty Trash.

The file menu stays: the context menu is a shortcut, not a replacement. It reuses the file menu's commands (a few
hundred bytes of tables and choosing logic). A new Kernal call, a pop-up menu (DoMenu replaces the current menu, so
the call restores the bar after), would let programs offer context menus too. Keyboard mouse: CLEAR plus its click
key.

## 12. The apps menu (discussed 2026-11-07)

TIGER's own: the C64 and C128 deskTops have no apps menu (programs are found by opening disk windows), so its design
is free. It lists the programs (GEOS type APPLICATION) in the **Applications folder of every drive with a disk in
it** (the root's, and USER's own), grouped under a heading per drive:

```
apps
  A: TIGER
    VM Test
  B: Work Disk
    geoWrite
    geoPaint
  System  >        (a submenu: System's programs)
```

- A drive with no disk or no Applications folder does not appear. The current folder's programs are not listed
  (the window shows them).
- **System's programs** go in a **System submenu** at the end, so the main list is the own
  programs. The deskTop itself is never listed.
- Choosing one switches to its drive and runs it from there, so it finds its own settings beside it (section 14).
- The same program on two drives is listed under each; the heading says which copy.
- **Scanned only when a disk changes:** the Kernal tracks each disk's ID (the disk cache); the deskTop keeps a list
  per drive and rescans a drive only when its disk has changed, not when the menu opens. Only the Applications
  folders are read (one directory per drive), never whole disks.
- Names only, 17 bytes each: about 20 programs across four drives is about 340 bytes, next to the icon cache.
- With extended RAM, lists for disks seen before stay cached, so a floppy swapped back in needs no rescan.
- A list longer than the screen becomes a submenu per drive (`apps > A: TIGER > ...`).

## 13. Choosing, swapping and installing drivers (discussed 2026-11-07)

How GEOS did it. The chosen names
live in Kernal variables in every version: `PrntFileName` (C64/C128 $8465, Apple II $08AC), `PrntDiskName` (C64/C128
$8476: the disk the printer driver is on), `inputDevName` (C64/C128 $88CB, Apple II $08CC); the input driver at a fixed
address (InitMouse $FE80 C64/C128, $F000 Apple II), the printer driver's entries fixed too ($7900; Apple II $6000).
Which system file kept them between boots is still to confirm from reference material.

- each kind of driver is a GEOS file type: INPUT_DEVICE (10; INPUT_128 on the C128), PRINTER (9), DISK_DEVICE (11),
  AUTO_EXEC (14: run at boot, e.g. clock drivers);
- one fixed place in memory per kind (MOUSE_BASE for input, PRINTBASE for a printer), so swapping is loading another
  file into that place;
- the deskTop's geos menu "Select Input" and "Select Printer" listed the files of that type on the disk; the choice
  was remembered by name; a printer driver was loaded only to print;
- disk drivers came with CONFIGURE (drive types set there; kept in a RAM expansion and swapped in by SetDevice);
- **installing was copying the file onto the disk**: found by its type, no registration. Deleting it removed it.

TIGER:

- the same GEOS file types for drivers, so a driver's role is plain from its type;
- one slot per kind in the driver area (an input driver, a printer, ...): a swap loads the new file into its slot,
  no reboot (the GEOS way);
- the same Kernal variables by name (`PrntFileName`, `PrntDiskName`, `inputDevName`), so GEOS programs find them;
- Settings panels do the choosing (Input, Printer, Drives); the choice is saved by name in TIGER Prefs; init loads
  it at boot; if the file is gone, init falls back to the default and Settings says so;
- printer drivers load only to print;
- the system disk's own disk driver cannot be swapped live: a change there takes effect at the next boot;
- **installing is copying**: into `System/Drivers` (load if the hardware is there or it is chosen) or `Storage`
  (available, not used). Init and Settings find drivers by type: no list to keep in step. Settings lists both
  folders, Storage's marked;
- double-clicking a driver file anywhere asks "Install this driver?" and moves it into `System/Drivers` (or Storage
  if its hardware is not present);
- removing is moving it to Storage or deleting it;
- the driver header (hardware served, lowest Kernal revision) lets init refuse a driver that does not fit, with the
  reason, instead of loading it.

## 14. Settings: TIGER Prefs, no registry (decided 2026-11-07)

A Windows 95-style registry was considered and set aside: on a floppy system programs and their disks move about,
so a registry on the boot disk would hold a word processor's settings while the program sits on another disk. GEOS
programs always carried their own settings.

- **System settings stay in TIGER Prefs** on the boot disk (`System`): hardware overrides, driver choices, the look
  and screen, drive kinds, swap order, the deskTop's saved place. Later: a backup copy, a checksum and a fall back
  to defaults if both are bad.
- **Program settings travel with the program:** in its own file or a settings file beside it on its disk; in USER
  on the boot disk only if its own disk is write-protected.
- **Folders are the record of what exists** (active drivers in `System/Drivers`, the Trash): no second list to go
  stale.

## 15. Self-booting applications: TIGER runtime disks (discussed 2026-11-07)


- **A runtime disk** holds the track 34 bootstrap, a runtime Kernal, the application and its own files (fonts,
  documents). No deskTop, no System folder of tools. It boots straight into the application, as an OS-9 game disk
  boots a thin OS9Boot with only the modules it needs.
- **The runtime Kernal** is built from the same sources (one code base: a Kernal fix reaches the runtimes):
  - the full jump table at the same addresses, so the application is the same file that runs under full TIGER;
    calls left out point to a "not supported" stub (as GEOS 128-only calls do now);
  - the core every application needs: graphics, fonts, text, menus, dialogs, the pointer, the file system, the
    disk driver;
  - left out unless the application needs them: the deskTop's support, on-demand module loading, virtual memory,
    MOOH and CoCo 3 support, RS-DOS, accessory loading;
  - the input driver baked in, chosen when the disk is built, instead of found by init.
- **Choosing the parts:** a build profile per application (a list of Kernal parts, by conditional assembly).
  Later: the build tool reads the application's jump-table calls and includes only the parts behind them.
- **What it gains:** no 16K deskTop and a smaller Kernal: the application gets the whole workspace, plus what the
  Kernal frees handed over as a second pool (section 4).
- To decide:
  1. settings: a small TIGER Prefs on the runtime disk (drive kinds, look, input device), or fixed defaults chosen
     when the disk is built;
  2. desk accessories in a runtime (geoWrite opening Calculator) or not, per profile;
  3. quitting: restart the application or return to BASIC;
  4. a runtime disk carries TIGER's Kernal, so its version and licence, as the system disk does.

**Decided (2026-11-08), for the first runtime disk, geoWrite's:**
1. **Settings: TIGER's defaults.** As on OS-9, the only things that carry over are the clock and the APIs. The clock is still offered after the Kernal loads, as now. The disk carries a small TIGER Prefs, for the clock's time and format. Later it should be marked hidden, since it is an important file.
   Later, when the development kit exists (TigerBASIC, TigerAssembler, perhaps TigerC), the developer chooses how a disk boots and its defaults: TIGER's own, or a disktools utility that builds the disk with the drivers it needs.
2. **Quitting** the program goes back to Disk BASIC (DOS), or to DragonDOS on a Dragon later.
3. **No desk accessories.** The geoWrite disk is geoWrite's alone.
4. **geoWrite is the only program on the disk,** and it uses all the memory the machine has (extended RAM, a CoCo 3's, swap), since it is a big project in itself.

### Autostart (discussed 2026-11-07)

The Kernal is never built for one program. As OS-9's
Init names the first program, and as MS-DOS (AUTOEXEC.BAT) and Windows (the Startup group) start programs at boot:

- an **`Autostart` file** (in System; in the root on a runtime disk) names the program to load after start-up, and
  optionally a document to open with it;
- no `Autostart`, or one naming the deskTop: the deskTop loads, as now;
- **with a deskTop present, Autostart wins at boot**; the deskTop stays on the disk; quitting the program
  (EnterDeskTop) goes to the deskTop;
- **without a deskTop** (a runtime disk), quitting restarts the program, or returns to BASIC if `Autostart` says so;
- the named program missing: the deskTop loads and says why; on a runtime disk the Kernal says it cannot be found
  and returns to BASIC;
- the program must be on the boot disk (booting must not depend on which floppy is in drive B);
- **SHIFT held at boot** (safe mode) skips Autostart and starts the deskTop: a program that crashes at start cannot
  lock the user out;
- Settings offers "Start with: deskTop / a program", writing or removing `Autostart`; no hand-editing;
- making a runtime disk is copying the runtime Kernal, the program and an `Autostart` naming it: no rebuild per
  program;
- not GEOS's AUTO_EXEC: those run at boot before the deskTop (installers, clock drivers) and stay that (init and
  `System/Drivers`); `Autostart` replaces the deskTop as where you land.

## 16. The driver API: custom drivers (discussed 2026-11-07)

So that anyone can write a driver. Five parts:

1. **The driver file:** a GEOS file of the driver's type (INPUT_DEVICE, PRINTER, DISK_DEVICE as GEOS; a TIGER type
   for other classes: real-time clock, sound, serial, later network). Its header: the class; the hardware IDs it
   serves; the lowest Kernal and driver-API versions it needs; resident or on demand; memory needed; name, version
   and author (shown in Settings). An optional **probe** routine lets init detect hardware the Kernal does not know
   (a new Multi-Pak cartridge's driver finds its own card).
2. **Fixed entry points per class,** GEOS's where GEOS defined them (the GEOS documentation applies):
   - input: InitMouse, SlowMouse, UpdateMouse (inputData, the mouse variables);
   - printer: InitForPrint, StartPrint, PrintBuffer, StopPrint, StartASCII, PrintASCII and the rest;
   - disk: read and write a sector, format, geometry, status, motor;
   - clock and TIGER's other classes: a small set per class (e.g. get and set the time);
   - every class: Init and Exit (load, swap, unload cleanly; Exit releases the hardware and interrupts).
3. **Services for drivers,** beyond the GEOS Kernal API: the hardware table; select a Multi-Pak slot and restore
   the previous one; hook and unhook the 60 Hz interrupt chain; speed-aware delays (0.89 or 1.79 MHz); memory in the
   driver area; extended RAM through the MMU driver; reporting an error for init or Settings to show.
4. **Rules:** position-independent code (a driver lands anywhere in the driver area; easy on the 6809, as TIGER's
   modules already are); a reserved driver area of direct page only; short interrupt handlers; the registers the
   Kernal expects preserved; no screen writes except printer and display drivers through the API.
5. **A driver kit:** an include file with macros for the header and entry tables, a template source per class,
   packaging with the module tool, testing in the simulator, documentation.

**The driver API has its own version number,** apart from the Kernal's revision: the Kernal changes with every fix,
the driver API rarely. A driver for driver-API 1 keeps working through many Kernal revisions; init refuses a driver
only if it needs a newer driver API than the Kernal has.

**Writing drivers on TIGER itself (2026-11-07):** "there will come a time the user might write the driver
directly on TIGER itself instead of lwasm." C64 GEOS had geoProgrammer (geoAssembler, geoLinker, geoDebugger) for
writing GEOS programs on GEOS. So the kit must not depend on lwasm-only features: its include files are plain
text a TIGER editor can open; its macros and syntax stay within what a TIGER-native assembler can take; the header
can be written without macros if need be. A TIGER-native assembler (and editor) is a future application in its own
right.

### 16a. The clock and port driver classes (0.517, modelled on Apple II GEOS's)

Apple II GEOS already had real-time clock drivers and communications card drivers, each a file of its own type
loaded at a fixed address with a fixed table of entries (docs/research-geowrite-apple2.md, section 3). TIGER's two
classes keep those entries and their order, so the GEOS documentation for them applies, and add the Init/Exit
every TIGER driver has. Parameters below are TIGER's: Apple II GEOS's own register use is not documented and was
not checked for these (the Toolkit's calls were; see docs/toolkit.md).

**Clock driver** (TIGER type: real-time clock). Today the Kernal keeps a software clock (`clk_tick`, 60 or 50
ticks a second, set at start-up). A clock driver replaces where the time comes from, not the GEOS
variables: `year`, `month`, `day`, `hour`, `minutes`, `seconds` stay the Kernal's, and every program keeps
reading them.

| Entry | Apple II GEOS | TIGER |
|---|---|---|
| 0 | ReadClock | the hardware's time into the GEOS variables; carry set if the clock does not answer |
| 1 | ClockInt | called once a second by the Kernal's tick (not every 60th): a driver that cannot be read quickly keeps the software clock and corrects it here |
| 2 | SetTimeDate | the GEOS variables into the hardware (the Clock panel's OK) |
| 3 | SetAlarm | `alarmSetFlag`'s alarm into the hardware, for clocks that have one; else the Kernal checks the alarm itself |
| 4 | ResetAlarm | the alarm off |
| 5, 6 | (TIGER) Init, Exit | find the hardware (probe), take or give back the tick hook |

With a clock driver, start-up reads the time from it instead of offering the Clock panel. CoCo clocks to write
drivers for first: the Disto/CRC "Super Controller" clock, Burke & Burke's, the SmartWatch (No-Slot Clock, the
same Dallas chip Apple II GEOS's "NoSlot Clock" driver used), and DriveWire's time (from the server, over the
serial port).

**Port driver** (TIGER type: serial port; docs section 17). The same entries as Apple II GEOS's communications
card driver:

| Entry | Apple II GEOS | TIGER |
|---|---|---|
| 0 | InitCard | find and reset the port; A = speed, B = format (data bits, parity, stop bits) |
| 1 | OpenCard | take the port for this program (the port lock: carry set, X = the owner's ID if it is held) |
| 2 | OutputByte | A = a byte out; waits while the other end is busy (handshake), carry set on a time-out |
| 3 | InputByte | A = the next byte in, carry set if none waiting (the RS-232 Pak's interrupt buffer; the bit-banger only while its program waits for it) |
| 4 | CloseCard | let the port go (also done by the Kernal when the program ends) |
| 5 | InfoCard | X -> the port's name and what it can do (speeds, handshakes, receives in the background or not) |
| 6 | StatusCard | A = the lines: carrier, busy/ready, receive buffer not empty, overrun |
| 7 | ClearCard | the receive buffer emptied |
| 8, 9 | (TIGER) Init, Exit | as every driver |

Printer drivers send through OutputByte, so any printer works on any port; a terminal program uses the same
entries. Apple II GEOS's "No Interface" driver becomes TIGER's print-to-file port.

## 17. The printer subsystem (discussed 2026-11-07)

CoCo printers hang off the built-in serial port (the "bit-banger", shared with communications), an RS-232 Pak, or a
parallel interface. Two layers, as OS-9 and Unix separate them:

- **Printer drivers: the printer's language.** Tandy's DMP series, the TP-10 thermal printer, the CGP-115 plotter;
  Epson ESC/P (most third-party printers); more through the driver API. They keep the GEOS printer interface
  (InitForPrint, StartPrint, PrintBuffer, StopPrint, StartASCII, PrintASCII, ...), so programs print as on GEOS.
  They turn GEOS's graphics rows into the printer's graphics codes, or send plain text in draft (ASCII) mode.
- **Port drivers: how the bytes get out.** The bit-banger (the CPU times each bit; the CD line as the printer's
  busy signal); the RS-232 Pak (a 6551, hardware-timed, with interrupts; often in a Multi-Pak slot); parallel
  interfaces (cartridge adapters; serial-to-parallel boxes look like serial). A printer driver only calls the port:
  open, send a byte, busy?, close. Any printer on any port.
- **Sharing with communications:** the same port drivers serve a terminal program; a port has one user at a time
  (a lock), so a print job never lands in a modem session; printing waits or asks.
- **Settings:** a Printer panel chooses the model, the port, the port's speed and handshake; saved in TIGER Prefs;
  drivers in `System/Drivers`; printer drivers loaded only while printing (as GEOS).
- **Printing on a stock 64K machine:** direct, with a progress box and Cancel; the program waits.
  **With extended RAM:** spooled there and printed in the background (the RS-232 Pak's interrupts suit this; the
  bit-banger times bits with interrupts off, so only small pieces between other work).
- The bit-banger's timing follows the CPU speed: speed-aware delays from the driver API (0.89 or 1.79 MHz).
- **Print to file:** a "port" writing the printer's output to a file, for printing later and for testing (XRoar can
  capture printer output too).

**Port sharing: a modem and a printer on one port (discussed 2026-11-07).** The bit-banger is one connector, so
both devices on it means a switch box; the rest is two programs wanting one port.

- **Ports are owned, one owner at a time:** programs open a port through its port driver, which records the owner
  until it is closed (for every serial use, not only printing).
- **Named devices,** as OS-9's: Printer, Modem and so on each point at a physical port in Settings (Printer on the
  bit-banger, Modem on the RS-232 Pak). The lock is per physical port, so two names on one port never collide
  unnoticed.
- **Busy port:** printing while the modem holds it spools the job, says "The serial port is in use by the modem.
  Your document will print when it's free" with Cancel, and prints when the port is closed. The terminal asking
  while a job prints is told so and offered wait or cancel.
- **Never in the middle:** a print job stops only between pages; a connected modem session is never interrupted.
  The holder finishes first unless the user cancels.
- **Spooling on 64K:** to a hidden spool file on disk; with no background printing, it prints when the holder
  exits (the deskTop checks for waiting jobs whenever it returns). With extended RAM: spooled there, in the
  background.
- **A switch box:** Settings records that two devices share the bit-banger; when the owner changes, TIGER asks "Set
  the switch to Printer, then press OK" first.
- **A program that crashes or quits without closing its port:** the Kernal releases every port it owned when it
  exits, as it frees its memory.
- **Settings advises:** the bit-banger times bits with interrupts off and cannot receive while anything else runs,
  so with both present: the RS-232 Pak for the modem, the bit-banger for the printer.

**What the bit-banger can do in the background (discussed 2026-11-07).** It has no serial chip: the CPU sets
and samples each bit itself, with no hardware buffer and no interrupt when data arrives.

- **Sending (printing): yes, with a buffer.** Timing must be exact only within a byte (start, 8 data, stop); between
  bytes the line idles, and the printer's busy line says when to pause. A print buffer (extended RAM or the spool
  file) is fed a few bytes at a time from the 60 Hz tick or the deskTop's idle time. Each byte is sent with
  interrupts off: about 1 ms at 9600 baud, 4 ms at 2400, 17 ms (a whole screen frame: the pointer stutters) at 600.
  Background printing on the bit-banger needs 2400 baud or faster; slower, print in the foreground.
- **Receiving (modem): not alongside other work.** The CPU must already be watching when the start bit arrives;
  the mouse interrupt, drawing, and above all disk access (the CPU is halted while sectors move) lose bytes.
  XON/XOFF does not save it (the far end keeps sending a moment after; XMODEM is binary). A bit-banger modem is a
  foreground job: the terminal has the CPU to itself while connected (300 to 1200 baud, the classic range).
- **Background communications: the RS-232 Pak.** Its 6551 receives each byte itself, holds it and interrupts; TIGER
  moves it into a ring buffer while the user works. One byte of chip buffering is tight while the disk is busy at
  higher speeds: the Pak's hardware flow control pauses the modem during disk access.

**Compared with OS-9 (asked: can TIGER print and use a modem as OS-9 does, being graphical?).** Yes, with
the same limits on the same hardware; the graphics do not decide it. Drawing is not time-critical: a serial
interrupt stops it for a moment and it carries on. What decides it is whether the hardware tells the CPU a byte has
come, the same question for both systems.

| | OS-9 | TIGER |
|---|---|---|
| Printing to the bit-banger | the printing program sends byte by byte; other tasks run between | the same: a background print buffer fed between other work |
| Modem on the RS-232 Pak | interrupt-driven driver, in the background | the same: the interrupt fills a ring buffer |
| Modem on the bit-banger | foreground only in practice; OS-9 users moved modems to the Pak | the same limit |

The difference is multitasking: OS-9 switches programs on a timer; TIGER, as GEOS, runs one main program plus GEOS
"processes" (small timed routines) and interrupts. For serial work that is enough: the port drivers handle bytes in
interrupts as OS-9's do, and a print spooler or a terminal's background receiver runs as a process emptying the
buffer each time round the main loop. Heavy drawing slows the emptying, not the receiving; with the Pak's flow
control nothing is lost, and extended RAM allows large buffers.

**Close to OS-9 (2026-11-07):** very nearly.
TIGER's port drivers are OS-9's device drivers (OS-9's ACIAPAK for the RS-232 Pak, its bit-banger printer driver);
the port settings in TIGER Prefs are OS-9's device descriptors (/P, /T1 with their baud and parity); init loading
from `System/Drivers` is OS-9's boot file of modules. The differences: TIGER adds GEOS's printer-language layer above
the port (OS-9 programs send the printer's codes themselves), and TIGER loads drivers on demand where OS-9 Level 1
takes them from the boot file.

## 18. 32-bit pseudo-registers and a math API (discussed 2026-11-07)

Can the 6809 handle 32-bit pseudo-registers the way the 6502 handles GEOS's 16-bit ones? Yes.

- GEOS keeps r0-r15 in the 6502's zero page because its registers are 8 bits and zero page gives short, fast
  instructions and its only pointers. The 6809's direct page is the same (short, fast instructions over 256 bytes)
  and can be placed on any page with the DP register; with 16-bit D, X, Y, U, 16-bit pseudo-registers are easy
  (TIGER's r0-r15).
- **32-bit pseudo-registers:** 4 bytes each in the direct page, worked in 16-bit halves. An add is seven
  instructions (`ldd a+2 / addd b+2 / std r+2 / ldd a / adcb b+1 / adca b / std r`: there is ADDD but no 16-bit
  add-with-carry, so the high half carries byte by byte); a shift is four read-modify-writes in place
  (`lsl r+3 / rol r+2 / rol r+1 / rol r`); compares, increments, negation alike. Multiply costs most: MUL is 8x8,
  so 32-bit products come from partial products.
- **For data, not addresses** (the address space is 64K; pointers stay 16 bits): file sizes and positions, times
  and dates, large integers (TigerBASIC, spreadsheet-style programs).
- **Already used:** the virtual-memory registers v0 and v1 ($74-$7B) are 4-byte cells (a handle and a 24-bit
  position), big-endian as the 6809 is.
- **Limits:** the direct page is shared with GEOS's registers (r0-r15, a0-a15), v0/v1 and the Kernal's busiest
  variables; Color BASIC keeps only its 3-byte reset hook there, $71-$73 (2026-12-14: corrected). Room for a
  handful of 32-bit registers, not dozens. A program may point DP at its own page (the 6502 cannot), restoring the system's
  before calling the Kernal. Values in files shared with C64 GEOS are little-endian there and byte-swapped on the
  way in and out, as 16-bit values already are.
- **A future math API** in the Kernal: 32-bit add, subtract, multiply, divide, compare and decimal conversion on
  32-bit pseudo-registers, for TigerBASIC and such programs, so each program does not carry its own.

## 19. Redrawing only what changed (agreed 2026-11-07)

Can redraws draw only what is affected on screen? Past fixes did it by hand: closing a submenu
un-highlights instead of redrawing the bar (156 -> 29 ms, Oct 31); a selection change redraws only the two icons
involved (0.6 -> 0.2 s, Nov 1); the Clock panel and the settings panels redraw only what changed (Nov 2). Three
layers, the first two for the CoCo 2 (with the deskTop split, 0.6), the third for the CoCo 3's windowed version:

1. **Restore instead of redraw** for what covers the screen briefly: the back screen (RecoverRectangle), as menus
   and dialogs already do; extended to page turns (the dog-ear changes only the page area; frame and buttons stay).
2. **Redraw by object** in the deskTop and the panels: each icon and label, the title, the file count, the scroll
   arrows redrawn only when their state changed. A page of icons redraws the icon area only; the title only when the
   folder changes; the count only when the count changes; a copy or delete only the icons involved and the count; a
   panel's page turn only its settings area. Little memory.
3. **A Kernal dirty-rectangle system** (CoCo 3, windowed): programs mark changed areas and drawing is clipped to
   them, so a program reruns its drawing and only the marked parts are touched; needed when windows overlap and
   move. Clipping inside every drawing routine costs Kernal space and speed on every draw: not for a 64K machine
   with one window at a time.

**Measure first:** much that feels like slow redrawing is disk reads (icons from file headers, the directory re-read
on returning to the deskTop); clearing the 6K screen takes about 30 ms. The simulator times each redraw; each slow
one gets its fix (object redraw, back-screen restore, or caching instead of re-reading).

## 20. Sprites (discussed 2026-11-07)

The CoCo has no hardware sprites; TIGER draws the pointer and GEOS's sprite 1 (the deskTop's dragged icon) in
software. Sprites 2-7 keep their settings but are not drawn.
That stays the policy (2026-11-07): hardly any C64 GEOS programs or games use sprites beyond the system's
own. **Correction (2026-11-07):** GEOS 128's 80-column mode does emulate sprites in software, all eight: Berkeley's
GEOS 128 notes say sprite 0, the pointer, "is treated differently than any other sprite" and "for the other 7
sprites, all the capabilities have been emulated except for color and collision detection" (they also list a bug:
80-column sprites "go haywire" if location $1300 is zero). So undrawn sprites 2-7 are TIGER's choice, not GEOS
128's; if a program needing them matters, TIGER emulates them as GEOS 128 does (no colour, no collision), at a
reduced rate when several move.

**Decided (2026-11-07): GEOS 128's method as an on-demand sprite driver.** The core keeps only the
system's two sprites: the pointer (sprite 0) and the dragged icon (sprite 1), flicker-free and fast. The text cursor
is not a sprite in TIGER: a blinking bar drawn by inverting a thin rectangle in place (inverting twice restores it,
so no save-under; GEOS 64 used sprite 1 for it). A **sprite driver** in `System/Drivers` gives sprites 2-7 GEOS
128's way (all capabilities but colour and collision; drawn only when they move; a reduced rate when several move):
loaded the first time a program enables one of them, unloaded when it quits. Programs that use none (nearly all)
cost nothing. On the CoCo 3 the same driver runs twice as fast, and in the windowed version may stay resident. The system's own uses (the pointer, the dragged
icon, the text cursor GEOS 64 draws as a sprite) are drawn in software.

**The drag flicker (0.501):** each move puts back the screen under the pointer and the icon, then draws the icon and
the pointer; between, the icon is off the screen, and a frame scanned then shows none. Fixes:
- **no gap:** build the new appearance in a small off-screen buffer (background, icon, pointer) and copy it to the
  screen in one pass (the main fix; also handles overlapping sprites, which must otherwise be erased in reverse
  order);
- **in the vertical blank** (about 70 lines, ~4,000 cycles on an NTSC CoCo 2: the pointer plus one sprite fit);
- **pre-shifted images** (eight copies, ~1.3K while dragging, freed after);
- **one update per frame** (only the last mouse position drawn).

**The arithmetic (estimates from cycle counts):** 0.895 MHz at 60 frames a second is ~14,900 cycles a frame; TIGER's
own per-frame work ~2,000; ~12,900 left. A 24x21 sprite at any x touches 84 screen bytes: put back ~840 cycles, save
and draw masked in one pass ~2,500: **~3,400 cycles per moving sprite per frame**.

| Updates a second | All the spare CPU | Half of it (the program keeps the rest) |
|---|---|---|
| 60 | ~3.8 sprites | ~2 |
| 30 | ~7 | ~4 |
| 20 | ~11 | ~6 |

Memory: ~1.4K per sprite (eight pre-shifted image and mask copies, save-under); seven would take ~10K of the 19K
workspace. A sprite not moving costs nothing a frame. **Efficient on a CoCo 2: the pointer plus 2 moving at 60 Hz,
or about 4 at 30 Hz.** A CoCo 3 at double speed: ~29,800 cycles a frame, 7-8 at 60 Hz with all the spare CPU, 4 with
half, and its RAM lifts the memory limit. When more move than fit: a lower rate (taking turns between frames), the
pointer and the dragged icon always first.

**Sizes (agreed 2026-11-07):**
TIGER's icons are 24x21, GEOS's icon and sprite size (so the deskTop drags an icon as sprite 1). Cost grows with
the screen bytes touched:

| Sprite | Bytes a frame | Cost | Moving at 60 Hz, half the CPU |
|---|---|---|---|
| 24x21 at any x | 84 | 1x | ~2 |
| 24x21 in 8-pixel steps | 63 | ~0.6x (no shifting) | ~3 |
| 16x16 at any x | 48 | ~0.55x | ~3-4 |
| 8x8 at any x | 16 | ~0.2x | ~10 |

- **Trim to the image's real box:** a 24x21 sprite handed to TIGER is saved, drawn and restored only over the box its
  black pixels occupy (GEOS's format unchanged; often a quarter to a third less work).
- **Drag in 8-pixel steps** horizontally where precision does not matter (the deskTop's drag): no shifting, ~130
  bytes a sprite instead of ~1.4K; vertical movement stays smooth.
- **8x8 and 16x16 sprites, TIGER's own,** through a TIGER extension to the sprite calls (bullets, cursors, game
  pieces). GEOS's calls keep the fixed 24x21.
- **No double-size sprites** (the C64's 48x42 expand: four times the cost): declined, or drawn at normal size.

## 21. The workspace budget: room for a geoWrite-class word processor (agreed 2026-11-07)

With all the feature creep, can geoWrite still work on the CoCo 2? Yes:

- a running application gets the whole workspace: the deskTop and its modules leave memory; the additions in this
  doc are Kernal-side, deskTop-side, or drivers loaded only when used;
- the Kernal sits above the workspace ($9500 up); the thin core frees Kernal pages that can become extra workspace;
- geoWrite was built for the squeeze: C64 applications get about 23K ($0400-$5FFF; 31K without the back screen);
  geoWrite is a VLIR application (a small resident core plus overlays loaded from disk) and keeps one page of the
  document in memory (a record per page).

TIGER's 19K ($3400-$7FFF) is tighter than the C64's 23K, so TIGER's word processor uses the same overlay design a
little finer: a resident core for typing and drawing text; spelling, page setup, search, printing and photo scraps
as overlays; one page in memory, virtual memory or swap for overflow.

The risk is what stays resident while an application runs: Kernal buffers and variables below $9500, fonts (a few
sizes of a few faces: several K), resident drivers. **The rule:**

- **the workspace is never less than 19K;** the thin core's **target is 24K or more** (the second pool, section 4);
- every build checks it: `tools/kcheck.py` reads FREE_POOL and FREE_POOL_END from the Kernal's listing and fails
  the build under 19K (added 2026-11-07; it also reports the Kernal's free room below the CoCo 3 vectors at $FEEE);
- a feature that would cut into application space loads on demand or is not resident at all.

**Where workspace can be taken back (discussed 2026-11-07),** from the current memory map:

1. **The back screen, 6K, next to the workspace** ($1C00-$33FF, directly below $3400): a program that turns it off
   gets the workspace from $1C00, **25K** in one piece. GEOS defines it: the program clears the back-screen bit in
   `dispBufferOn`; menus and dialogs then call its `RecoverVector` to redraw what they covered instead of copying
   from the back screen (C64 programs short of memory do this). With it on, 19K as now. A word processor is the ideal
   case (it can always redraw its page). Needs: the `RecoverVector` path fully working in TIGER; the memory manager
   handing out $1C00-$33FF only while the back screen is off. **First to do:** 6K, contiguous, defined by GEOS.
2. **The deskTop's caches and idle system tables, ~3K, while a program runs:** $8700-$9027 (~2.3K: icon cache, menu
   names, title, path; only used while the deskTop runs, and it rebuilds them on reloading) and $9028-$91D8 (433
   bytes: the virtual-memory tables, idle unless the program uses virtual memory). Lent as a second, separate pool
   (buffers, fonts, overlays; not part of the main block).
3. **The thin core, 8-9K, later:** freed Kernal space as a second pool too (section 4).
4. Smaller: the disk cache ($9200-$94FF, three sectors) down to one while a program runs (512 bytes); the
   allocation-map buffer ($8600, 256) shared.

| For a program on a stock 64K CoCo 2 | Main block | Second pool |
|---|---|---|
| Now | 19K | none |
| With the back screen off | 25K | none |
| Plus the deskTop and VM area lent | 25K | ~3K |
| Plus the thin core | 25K | ~11-12K |

## 22. The screen: black and white first; PAL and NTSC (agreed 2026-11-07)

Considering PAL and NTSC differ, work only in PMODE 4 black and white or green on black, no artifact
colours? Agreed with one keep:

- **Everything is designed in 1-bit black and white:** every icon, pattern and part of the interface, both looks.
  Colour never carries meaning. (PAL CoCos give no artifact colours; neither do CoCo 3 RGB monitors; on NTSC the
  colours swap with the machine's phase, hence "This box looks: Blue / Red". GEOS is designed in black and white.)
- **Black and white is the default** on every machine; green on black stays (PMODE 4's other colour set: the same
  everywhere).
- **Artifact colour is removed (2026-11-07, for the next rebuild).** Display's Screen choices: Black and white (CSS 1, buff on black) and Green (CSS 0).
  Gone with it: "Color mode", the "This box looks: Blue / Red" phase question, the colour desk backgrounds. Both
  choices are the same PMODE 4 mode (the colour-set bit only); green survives composite video better (a smaller
  brightness step: less fringing), so it suits composite and RF screens; black and white stays the default.
- **The 4-colour icons are dropped** from the modernised look (roadmap "wanted"): they would work on half the NTSC
  machines at most.
- **PAL or NTSC detected by init:** CPU cycles between two vertical sync interrupts (50 a second PAL, 60 NTSC),
  recorded in the hardware table.
- **The tick rate comes from the hardware table, not a fixed 60:** the clock, key repeat, double-click timing, the
  sprite budget. To check: the current clock assumes 60 ticks a second? On PAL it would run slow (to test
  in XRoar on PAL).
- **Cost:** detection in init (thrown away after boot); one byte in the hardware table; the timing code compares
  against it instead of a constant (a few bytes); removing colour mode shrinks the Display panel and the video
  module. No new driver;
  dropping the 4-colour icons removes planned bloat.

## 23. The Dragon 32/64: a secondary platform, later (agreed 2026-11-07)

After the CoCo 2 version is out, alongside the init and driver work (which makes it cheap). It keeps TIGER honest:
anything assuming a CoCo, NTSC ticks or CoCo key positions shows at once.

- **The same:** 6809, SAM, VDG (PMODE 4: the screen and all drawing carry over), 64K with the all-RAM mode, the
  analogue joystick ports. XRoar began as a Dragon emulator.
- **Different, and where it goes:**

| Difference | In TIGER |
|---|---|
| Keyboard: the same keys at other matrix positions | the same scanning code, a Dragon key table (data, chosen by init) |
| Disk: DragonDOS's WD2797 at other registers, drive select and motor wired differently | the same disk driver (the WD2797 takes the WD1793's commands); addresses and wiring from the hardware table |
| Booting: DragonDOS's BOOT loads track 0 and checks a signature (the CoCo: DOS, track 34) | a Dragon bootstrap on track 0 (Dragon-only) |
| DragonDOS's own disk format | a DragonDOS reader beside the RS-DOS one (Dragon-only) |
| Its ROM: other BASIC entry points and vectors | init detects the Dragon by its ROM; the hardware table records it |
| PAL in practice | the PAL/NTSC detection (section 22) |

- **The Dragon 64's serial port is a 6551** at $FF04: the same chip as the CoCo's RS-232 Pak ($FF68). **One driver**
  for both, its address from the hardware table (as OS-9's driver plus a device descriptor): writing it for one
  machine gives it to the other.
- **The Dragon's parallel printer port** (all Dragons): one more port driver behind the port interface (section
  17); every printer driver works on it; no CoCo equivalent, so nothing duplicated.
- **Telling the machines apart** (no probe that can hang): the Dragon 32/64 by Dragon Data's copyright text in its
  BASIC ROM (the CoCo's has Microsoft and Tandy's "COLOR BASIC"); the Dragon 64 also by its 6551 answering at $FF04;
  the CoCo 3 by the GIME's palette registers reading back (as now); the CoCo 1/2 by the Tandy ROM and no GIME; PAL or
  NTSC by CPU cycles between vertical syncs. The ROM check runs while the ROM is visible, before all-RAM mode: in the
  bootstrap, which hands the result to init. The machine is known before any key is read (the Dragon's keyboard is
  wired differently): init picks the key table, then checks SHIFT for safe mode. Removing artifact colour (section
  22) leaves nothing about the screen to special-case on the Dragon (PAL: it never had them).
- **References** (2026-11-07): The Dragon Archive, worldofdragon.org (wiki) and its file archive,
  https://archive.worldofdragon.org/browse/?dir=downloads/Software/Dragon (the Dragon's counterpart to the Color
  Computer Archive, colorcomputerarchive.com): Dragon ROMs' details, DragonDOS, the RACE cage's documentation.
  Scanned manuals for Dragon hardware and software: https://archive.worldofdragon.org/browse/?downloads/Books
- **The RACE Computer Expansion Cage** (RACE Electronics; built primarily for the Dragon, 2026-11-07):
  a four-slot expander; a write to $FEFF selects the slot (bits 0-1), a read of $FEFF selects slot 2. A Dragon
  driver: declared in Settings (a write-only register cannot be probed), and $FEFF kept holding the wanted slot and
  never read (TIGER's image and the CoCo 3 vector block cover $FEFF today). Details in roadmap-1.0.md.
- **Builds (2026-11-09):** the source tree builds the base OS per platform, chosen at build time, as it
  already does for the CoCo 2 and 3 (TARGET); the Dragon joins that list once things settle (a Dragon Kernal and a
  Dragon boot disk; its boot track on track 0, laid out beside the OS-9 structures as Dragon OS-9 disks do). The
  programs (modules) are the same on every platform: only the base OS is built for each. A tester's DragonDOS BOOT of
  a CoCo TIGER disk stops with "BT" (no Dragon boot track), as expected until then. Later, with the drivers out of
  the Kernal (sections 4 and 13), the platform builds may merge into one Kernal that picks its drivers at boot.
- **Dragon-only work:** the bootstrap, the DragonDOS reader, the parallel port driver, the key table, a few
  hardware-table entries. The rest is shared, and the shared 6551 and disk drivers improve for both machines.

## 24. Order of work

1. Bootstrap: load the Kernal from `/System/KERNAL`; init as a program the core runs, taking over start-up
   (start.asm, the detection in hw.asm, cf_boot) and writing the hardware table.
2. The driver area and general stubs (from modstub's descriptors); `System/Drivers`; the driver header.
3. Drivers out, one at a time with testing between: input, RS-DOS, MMU, file duplicate.
4. System Info and Settings read the hardware table; Storage turned on from Settings.
5. The deskTop split by menu (section 11), its saved place (section 9), the Trash (section 10), redrawing by object
   (section 19, layers 1 and 2; measured first): about 5K of
   workspace back on 64K.
6. Extended RAM: programs, the deskTop and accessories kept resident; memory priority (section 9).
7. The Trash's master list, with the hard disk drivers.

Each step bumps the revision (TIGER's by 0.001, the Kernal's when it changes).

## 25. Open questions

- The driver area's exact place and size once the core is measured; whether the memory manager uses its spare pages
  as a second pool.
- GetString: driver or core.
- The MOOH warm reset (section 8).
- How Settings shows and moves drivers between `Storage` and `System/Drivers`.
- Which program to drop when extended RAM fills (least recently used proposed).
- The three memory-priority questions in section 9.

## 26. DriveWire and FujiNet (built 2026-11-09, TIGER 0.537)

A tester's FujiNet (cartridge port, HDB-DOS ROM, DriveWire over the serial port at 57,600 on a CoCo 2) booted TIGER
through HDB-DOS's DSKCON, then stopped: the Kernal drives the floppy controller itself, and there is none. The
DriveWire driver (kernal/dwdisk.asm) replaces the floppy driver in a Kernal built for it: DW=1 the bit banger (FujiNet,
a DriveWire cable), DW=2 the Becker port (emulators, FPGA CoCos). Drives A-D are the server's 0-3. The boot is
unchanged (DOS from drive 0, the boot loader through the ROM). Later, as section 4 plans: one Kernal with the driver
chosen at boot (the floppy controller probed, DriveWire otherwise), and the driver in the driver area rather than
built in; the CoCo SDC and the hard-drive interfaces the same way.

### The driver area (built 2026-11-09, TIGER 0.543)

The disk driver left the Kernal: the Kernal ends with a driver area (its free space before the vectors, DRV_AREA)
and the boot image (tools/mkkimg.py) puts the disk's own driver there, so the boot loader still loads one piece. The
Kernal reaches it through include/drvif.inc's table. drivers/floppy.asm and drivers/dw.asm (bit banger, Becker) are
the first; every disk carries the same Kernal. The swap rule decided the same day: a hard drive present,
its swap file alone is used (floppy swap files ignored, any size); floppy-only machines pool their floppies' swap files
as now; extended RAM present, no swap. Next: drivers for the other drives from System/Drivers at start-up,
position-independent, in memory of their own, a driver per drive; then IDE.

## The drivers first (2026-12-28)
What starts TIGER, in order. Nothing is seen on the screen before its driver is in.

1. **The boot track:** the disk's driver, and HyFS or RBF. Without them nothing else can be read.
2. **The Kernal** finds the machine and its memory, opens the system drive and reads TIGER Prefs. On a Color Computer 3
   it turns every palette register black first (kernal/hw_blank.asm), so the VDG screen it works in is never seen.
3. **Start-up** makes the device table and the disk cache (it takes the top of extended RAM without looking, so it comes
   before any driver that needs blocks), then loads **the screen's driver** (VidApply): the mode and its colours. If it can't be loaded, the plain 256 x 192 screen is lit.
4. **The mouse, joystick and keyboard:** the Input settings, a hi-res interface's reader.
5. **The system:** the theme, Autostart, the registry, the first boxes, the deskTop.

The Kernal still draws in 256 x 192 and one bit a dot; a GIME desk shows that. Drawing straight into the GIME's screen
is the next step: the screen's size as variables, then a table of drawing entries the driver takes over.
