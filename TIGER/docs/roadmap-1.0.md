# TIGER 1.0: what it takes, and where it stands

Version numbers (the user, 2026-11-03): **1.0 = GEOS 2.0 parity on the CoCo 2** (TIGER Level I). The Kernal and
the system as a whole carry their own numbers, worked out from the table below and stamped in System Info, the
deskTop's info box and the TIGER info box.

**Now: TIGER Level I 0.5, Kernal 0.9** (2026-11-03).

| Part | Weight | Done | Missing for 1.0 |
|---|---|---|---|
| Kernal API | 25% | ~95% | 159 of 172 GEOS jump-table calls; **TempHideMouse in 0.6 (done, 0.502); SetMsePic deferred** (the user, 2026-11-07: "leave setmscpic for now. if room can be found then add it later"); GEOS 128's 11 remain (SetNewMode, NormalizeX, HideOnlyMouse: CoCo 3; MoveBData, SwapBData, VerifyBData, DoBOp, AccessCache: back RAM on extended RAM, with the MMU driver; SetColorMode, ColorCard, ColorRectangle: CoCo 3); BootGEOS and ResetHandle are C64 entry points, not applicable |
| Files, disk, drivers | 15% | ~75% | the disk driver as an I/O manager (track reads, larger cache: directory listings are slow), RS-DOS file reading/copying and writing, OS-9 disk "convert" |
| deskTop | 20% | ~70% | print, view modes (by name, size, type, date), copying files between drives (drag shows "not yet"), Eject |
| Desk accessories | 10% | ~50% | have Calculator, Notepad, System Info, Fonts, Clock; missing Alarm Clock, Photo Manager, Text Manager (and photo/text scraps) |
| Applications | 20% | ~5% | geoWrite and geoPaint equivalents (exchanging documents with C64 GEOS) |
| Printer and input drivers | 5% | ~30% | a printer driver; the joystick/mouse input driver and its panel (keyboard mouse and joystick work now) |
| Fonts | 5% | ~15% | California and Roma recreated; **BSW 8 redrawn from scratch** (0.511: tools/tiger8.py, only BSW 8's widths, height and baseline kept; the old squeeze of Berkeley's BSW 9 and its tool gone); BSW 9 and the 640-wide variant for the CoCo 3 next; University, Dwinelle, Cory, Tolman, Bubble and the rest still to draw |

Weighted: about 57% of 1.0, stamped as 0.5. The Kernal alone is about 95% of its part: 0.9.

How the numbers move: the Kernal reaches 1.0 when its API part is complete (the CoCo 2's share of it) and the I/O
manager is in; the system reaches 1.0 when every row is done. Each finished row raises the system's number by its
weight (a 0.1 step per ~10%). Also wanted before 1.0 but not counted: the modernised look (the 4-colour icons dropped 2026-11-07: black and
white first, docs/boot-and-drivers.md section 22), the extended desktop driver for a MOOH, TigerBASIC (GeoBASIC), the Multi-Pak slot settings.

## Added to 0.6 (the user, 2026-11-07)

**0.6 progress (2026-11-07/08; TIGER 0.502-0.513, Kernal 0.902-0.910):**
- Artifact colour removed (green and buff only); Classic GEOS the default look; PAL/NTSC tick rate measured at start
  (tickRate, 50/60); screen size from the Kernal (scrWidth, scrHeight); TempHideMouse. SetMsePic deferred.
- **Stock 64K check, 720K (no swap) and 360K (32K swap): every program opens.** Found and fixed: Display could not
  load its Video driver (the workspace full: the deskTop split below); FindFile matched "Clock" for "Clock Info" and
  the Notepad program for "Notepad Notes" (a space taken for padding); VM Test's message ("needs 48K of swap").
- **deskTop split, first part:** TIGER Info, Clock Info (the analog clock) and the Settings box are SYSTEM accessories;
  a button in them answers through daReply ($85FF) with a panel's name in utilName (dt_run_acc). deskTop 15701 ->
  13334 bytes before the Trash and Eject went in (14388 now).
- **Faster listings:** the apps/geos menus (FindFTypes over System and Applications, ~100 sectors twice) rebuilt only
  for another disk (its ID) or drive, or when a program may have come or gone; opening the disk's top: 207 reads -> 24.
- **The Trash** (section 10 of boot-and-drivers.md): built 0.504. Delete moves to /.Trash (made if missing; "name 2"
  for a name already there); the waste basket full/empty and, clicked, the Trash window with its own bar (geos apps
  file trash: put back, delete for good, empty trash); Put Back and Empty Trash in the Trash accessory. MoveFile
  stamps the folder a file came from in the entry ($1B-$1C). Not yet: the "K in Trash" figure, pages per disk, the
  hard-disk master list.
- **6309 hang fixed** (TFR X,A). **CLEAR+SHIFT+BREAK** back to the deskTop from anything stuck. **Write-protected
  disks** no longer freeze the machine (the write loop armed HALT after the controller had already given up) and
  are named as such. **Clock offered at a cold start** from the time last set (TIGER Prefs 32-36). **disk > eject**
  (CLEAR+E), refused while memory pages are in the disk's swap file. **Drag flicker:** 8-pixel steps, the redraw
  just after the field starts. **Joystick panel** (port, speed, double-click).
- **BSW 8 redrawn from scratch (0.511, Kernal 0.910):** tools/tiger8.py writes fonts/bsw8.txt; every character drawn
  for TIGER with BSW 8's widths kept, so layouts are unchanged. About half the glyphs came out the same as the old
  squeeze (at 4-5 pixels wide there are few ways to draw a B or an o); none were copied.
- **0.6 delivered (2026-11-08, TIGER 0.513):** both disks and docs/tester-notes-0.6.md (sent as a PDF).
  - **deskTop split, part 2:** rename, duplicate and new folder in the File Name accessory (utilCmd 1-3, the folder in
    trashLsn); the unused read-sector code out. deskTop 14.4K -> 13.3K.
  - **K in Trash:** the Trash window's info line, from the files' descriptors (dt_trash_k).
  - **Document fonts** (the user: "they look fine for now"): University 1, Dwinelle 4, Cory 5, Tolman 6, Bubble 7,
    drawn by tools/ttf2txt.py from SIL OFL fonts (fonts/ofl) into fonts/doc/*.txt, fitted to GEOS heights (24 pt in
    22-24 rows, every record under 4.3K); Fonts shows records up to 4352 bytes. System/Font Licences on the disks.
    To touch up later: Cory 12's symbols. The user's map of GEOS fonts to the Mac's: Dwinelle = London, Tolman = Los
    Angeles, LeConte = Chicago, Hearst = Geneva, Putnam = Palo Alto, Telegraph = San Francisco, Wheeler = Toronto,
    North Gate = Athens, Ashby = Cairo.
  - **Neko** (the user, 2026-11-08: "try it out and see if it will fit on the 0.6 disk", then oneko's own
    graphics, public domain as Debian ships them): a desk accessory, 8.4K (apps/neko.asm; the cat from
    art/oneko/, 32 frames of 32 x 32 with masks, through art/neko.py). 8 directions, sit, wash, scratch, yawn,
    sleep, wake, clawing at the screen's edges. Fits beside the deskTop on 64K (no reload on exit). oneko's other
    characters (Sakura, Tomoyo, the BSD daemon) left out. The geos menu lists 6 accessories. TIGER 0.514.
    0.515: oneko's striped "tora" cat instead (the user: "perfect and fit with the theme"), same masks and size.
    0.516: renamed Tora (the user), apps/tora.asm, art/tora.py; its icon the tora cat's head.
    Later, on the CoCo 3: the tora cat orange with black stripes in the colour modes.
  - The 156K Kernal-test disk carries no fonts (no room). test_disk and test_files were already failing before 0.6's
    changes (checked at 8e68ac8): to look at.
- **PAL checked in XRoar (coco2b):** 50 Hz detected at start; the clock moved 12:00 -> 12:05 in 300 seconds.
- Kernal room: the low part 164 bytes free, the high part 5. The next Kernal change needs room made first (the thin
  core's moves).
- **Tester notes as a PDF:** what's new, what to try, known issues (the 6309 hang, the CoCo 3 + MOOH tally, the PAL
  clock), sent with the disks.
- **When things go wrong:** a key combination back to the deskTop from a locked program; clear messages for disk
  errors (write-protected, full, removed while writing) instead of hangs.
  The user recovered a frozen deskTop with a soft reset (the reset button; TIGER's warm start): that path to be
  tested on a real machine too, not only in XRoar.
- **The clock offered at start-up:** no built-in clock on the CoCo, so TIGER offers the Clock panel at boot
  (remembering the last time set as its starting point); clock-cartridge drivers later.
- **Targets: the NTSC CoCo first, the PAL CoCo second (the user, 2026-11-07).** NTSC is the primary platform:
  designed, timed and tested there first (XRoar NTSC the main test machine); PAL fully supported (frame rate detected
  at boot, timings from it; tested in XRoar PAL before each release). If detection is ever unsure, TIGER assumes
  NTSC (60 Hz).
- Real hardware: 0.501 is with testers; waiting on reports.
- **The Classic GEOS look is the default (the user, 2026-11-07: "default to the Classic geos theme until the modern
  theme can be finished"):** uiTheme 0 is now Classic, 1 TIGER's; TIGER's stays selectable in Display. Done, 0.502.
- **The Trash shows empty or full (the user, 2026-11-07):** the empty can as now; the full one the same size, no
  lid, crumpled paper heaped out of the top where the lid was (the user's correction, same day). Icon drawn and wired (dt_trfull), 0.502; set by the Trash
  work (/.Trash not empty).
- **Clean-room fonts, matching GEOS 128's set (the user, 2026-11-07):** BSW 8 (TIGER's system font) redrawn first,
  then BSW 9 and the 640-wide BSW variant, then the document fonts GEOS 128 shipped beside California and Roma
  (believed: Cory, Dwinelle, University; the exact list to confirm from the user's GEOS 128 disks). Each drawn from
  a freely licensed font or from scratch, keeping only GEOS's metrics (widths, height, baseline) and font IDs.

## Hardware to support: the RACE Computer Expansion Cage (the user, 2026-11-07; a Dragon device)
RACE Electronics' four-slot cartridge expander, Multi-Pak-like, from the Dragon world. Per the Dragon Archive: a
write to **$FEFF** selects one of the 4 slots (bits 0-1; the rest ignored), and **reading $FEFF selects slot 2**.
It gets a driver (the Multi-Pak's slot listing and selection, through the hardware table). Care needed:
- TIGER's Kernal image covers $FEFF (its last sector, the CoCo 3 vector block): loading it writes $09 there, which
  would select slot 1 behind a disk controller in another slot; on a CoCo 3 an NMI runs the jump at $FEFD-$FEFF and
  reads $FEFF (slot 2). With a cage present, $FEFF must hold the wanted slot and be read never.
- A write-only register cannot be probed safely: the cage is declared by the user in Settings (as the manual
  Multi-Pak slot assignment), not detected.
- Built primarily for the Dragon (the user): treated as Dragon hardware, part of the Dragon platform (design doc
  section 23), not the CoCo 2 version. To confirm from its documentation: how it decodes $FEFF.

## TIGER Setup: installing on a hard drive (the user, 2026-11-09; for discussion)

A separate installer disk: TIGER Setup, booting like any TIGER disk but running the installer instead of the deskTop
(the runtime-disk / Autostart mechanism). It finds the hard drive (the IDE driver, the Multi-Pak slot), prepares it (an
RBF volume per 16MB part, its name, the swap file's size), then copies in the disks it is given, each asked for by name:
the **OS disk** (System, Applications), and optional **data** and **dev** disks into chosen folders (USER,
Applications, a Dev folder); writes TIGER Prefs on the hard drive (the drives' kinds, the system drive) and makes the
**launch floppy** (boot track, Kernal, TIGER Prefs, Drivers and the drive's driver) on a blank disk. Each disk of a set
carries a small manifest (what goes where, its version), so Setup knows what it has been handed and can later update
an installation (System replaced; USER and TIGER Prefs kept). Later still: booting from the hard drive itself
(HDB-DOS for IDE, an IDE boot ROM), the launch floppy then optional. The user: with the system on a hard drive there
is room for more drivers (video, hardware) and more hardware options.

## The final optimisation pass, before 1.0 (the user, 2026-11-07)

Once every row above is done, and before stamping 1.0: a pass for size, speed and memory, with features frozen
(fixes only), each change measured and tested:

- **Size:** dead code out (the Phase 1 text console and its 8x8 font, ~1.5K of the low part, kept since Phase 1);
  duplicated routines merged; tables instead of code where shorter; the Kernal, deskTop and modules each measured
  against the last release.
- **Speed:** the hot paths timed in the simulator first (drawing, text, the pointer's interrupt, disk reads and
  directory listings, menu and dialog redraws) and tuned with 6809 idioms (the D register, LEAX/LEAU, PSHS/PULS of
  several registers, unrolled inner loops where they pay).
- **Memory:** the workspace budget checked (at least 19K; 25K with the back screen off; the thin core's target);
  what stays resident while a program runs reviewed.
- **Tested on every set-up before 1.0:** XRoar CoCo 2 NTSC and PAL, CoCo 3 (128K and 512K), with a MOOH, with a
  Multi-Pak; the 360K and 720K disks; the stock 64K check of every program.

## Revisions (the user, 2026-11-03)
Every change to any part of the OS adds 0.001: TIGER's number always, the Kernal's when the Kernal changes
(include/version.inc holds both; System Info, TIGER info and deskTop info show them). 2026-11-03: TIGER Level I
0.501, Kernal 0.901 (disk folders, CoCo 3 RAM and double speed, drive A from the boot disk, the modern look).


## After 0.6 (0.517-0.519, 2026-11-08)

- 0.517: Apple II GEOS's calls (the Toolkit, docs/toolkit.md); font IDs checked; FindFile error fix.
- 0.518: fixes from the user's testing: University's baseline, Tora's flicker, the apps menu showing Applications' accessories, the clock offered before the deskTop.
- 0.519: the disk cache in extended RAM (MOOH, CoCo 3): kernal/xcstub.asm, apps/xcache.asm.
- Next: geoWrite, from scratch. Possible: read sector 0 less often (it is read on every disk call to see a changed disk; 63 of 335 reads in a test session).
- Requested (the user, 2026-11-08), for a later build: the Clock panel works from the keyboard as well as the mouse; the arrow keys move between its settings (hour, minute, AM/PM, month, day, year, the date format and 12/24-hour), and the keys change the one chosen.
- Requested (2026-11-08): a Dragon version later (DragonDOS BOOT sector on track 0, the Dragon's disk controller and key map as drivers).
- Done in 0.522 (the user, 2026-11-08): the Clock panel by keyboard as well as mouse. Type the time and date straight in, and move between the fields (hour, minutes, AM/PM, month, day, year) with Tab or the arrow keys; ENTER confirms (OK).
- 0.522: virtual memory's MOOH writes made safe on a CoCo 2; HideOnlyMouse, SetMsePic, the C128 back-RAM calls; the Clock panel by keyboard.
- Done in TIGER 0.523 (the user, 2026-11-08): TigerWRITE (its own version, 0.002) (geoWrite-format word processor, written from scratch) on its own bootable runtime disk, as the C64 and C128 geoWrite came; Autostart; quit to Disk BASIC. Next: TigerWRITE editing, opening and saving geoWrite documents.
