# TIGER: picking up in a new session

## Update 2026-11-29, night (TIGER 0.709): the system in MOOH blocks

On a MOOH the system's segments 1-6 are blocks $38-$3D (MOOH_SYS + n); A programs run there now.
On-screen text says "Color Computer", not "CoCo". xrdev.py takes screenshots with -ccr none (no
artifact colour). Next: A steps 3-5.

## Update 2026-11-29, evening (TIGER 0.708): A step 2, the loader

ARun (apps/maps.asm routine 3), apps/astart.inc, tools/mkaprog.py, "A Test" on the test disk. Works
on a CoCo 3 (XRoar `--machine coco3`). On a MOOH it refuses: the SAM writes motherboard RAM on every
write, so a program's map writes through into the system's own RAM (separate-maps.md section 13).
Next: move the system's task 0 into MOOH blocks; check option B for the same.

## Update 2026-11-29, later (TIGER 0.707): the watchdog

The watchdog (apps/drivers.asm dr_wd, tools/mkwdmap.py). Test it by poking Kernal code from XRoar
(`at 160 poke 0x9C50 0x12`, `-trap seconds=201 -trap-ram F`: on a MOOH the byte is $F5 again).
Pool pages for anything resident: take them with mm_newtop (the top), never mm_alloc after the
Drivers module has run (its own pages leave a hole and VM Test no longer fits). Next: A step 2,
the loader.

## Update 2026-11-29 (TIGER 0.706, Kernal 0.991): A programs, step 1

0.705: the registry in System, protected, kept current by Settings (IO_RSYNC). 0.706: ATask and
the SWI2 dispatcher (apps/vmatask.asm), UpperMap and ATask in the new "Maps" library
(apps/maps.asm). VM Test checks both on a MOOH. Next, the user's order: the watchdog
(separate-maps.md section 10), then A step 2 (the loader). Open from the Applications chat:
claude/NOTE-for-phase2-say-and-play.md (the software voice silent in Say & Play: check on 0.706).
XRoar MOOH VM Test script: /tmp/sdcb-style s30 (apps menu (29,5) with pointer repeats, VM Test
(32,28), OK (191,109)).

## Update 2026-11-28, night (TIGER 0.704, Kernal 0.990): the registry, separate maps stage 1

0.703: the registry (I/O Library IO_RGET/RSET/RDEL/RLIST/RMAKE, apps/iolreg.asm; Start-up makes
it on a hard drive system and copies TIGER Prefs' settings in; tools/test_registry.py,
tools/regdump.py). 0.704: the upper area (UpperMap, the gate in apps/vmupper.asm; VM Test checks
it on a MOOH). Notes for the Applications chat: claude/NOTE-for-apps-registry.md,
claude/NOTE-for-apps-upper-area.md. Next: the panels saving into the registry; the upper area's
leftovers (CoCo 3 TINS, LdApplic with the gate in); the random seed stuck at $D800. XRoar for VM
Test on a MOOH: apps menu (29,5), VM Test (32,28) with pointer repeats, its OK (191,109).
Rebuild tigerlaunch.dsk/tigerhd.vhd by name after Kernal changes (plain make does not).

## Update 2026-11-28, later (TIGER 0.702, Kernal 0.989): the Memory page, separate maps

0.700 File Copy frees a stopped copy; 0.701 SN_AMBIENT (the 60 Hz single-bit pattern). The
separate-maps design is written (docs/separate-maps.md: B, "the upper area", recommended; three
questions for the user in it). 0.702: the Memory page makes a swap file on a disk with none
(swapset.asm p_new) and resizes a hard drive's (the map a sector at a time). Next, as the user
ordered: the registry (to-do item 10's "Settings storage"). XRoar for the Memory page: geos menu
(7,5), Settings (23,39), Memory (100,51), Swap files tab (123,43), C:'s "+" (170,84), OK (209,120).

## Update 2026-11-28 (TIGER 0.699, Kernal 0.988): the user's items 2-5 done

0.696 SN_CLOSE lets the Sound Library go (pool); 0.697 SWPack, SWLoad, WriteRecord from a sliding
text (r7 = $FFFF), the sliding text takes no pool frames; 0.698 the Speech Library's working space
found when it speaks (a VM block on a MOOH, pool pages per call on 64K); 0.699 "TM" accessories
(any window size, MOOH/CoCo 3 only). Item 6 (big-program mode) looked at and left for the user's
go-ahead (to-do "Programs that need less memory" 4). Item 1 (the SDC boot on real hardware) waits
for the user's tester. VM Test's sliding-text test reports a failing step as error = step x 256 +
the error. XRoar: VM Test is the apps menu's row 2 on a tigertest.dsk hard drive (point 32 28);
Say & Play row 5 (32 61), its Say button (32 131); Music row 6 (32 72).

## Update 2026-11-22, later (TIGER 0.695, Kernal 0.985): the .vhd boots on the CoCo SDC

0.695: once started the image is drive C (Drivers dr_hda/dr_hdm, DVF_HDA/DVF_MOVED in the boot
driver's DV_FLAGS); a floppy image in the SDC's drive 1 is D (kind 5). SDC tests: XRDEV=/tmp/xroar-sdcdbg,
SDCHD=image for drive 1.

`tigerhd.vhd` (the release's 15MB image) has a start-up track at LSN 612 (and 1224 for XRoar) and
`.KERNAL` = kernalsdc.img (the Kernal with drivers/sdc.asm -DSDCBOOT as its boot driver: drive A
= the SDC's drive 0). Loader: boot/boot.asm -DSDCBOOT (LSN reads in the SDC's command mode). The
image's TIGER Prefs: one drive. Launch disks keep their own drives, unchanged.

## Update 2026-11-22 (TIGER 0.693, Kernal 0.985): the pool in one piece

Window-library blocks on a MOOH/CoCo 3: A (File Tools, I/O, Font), B (UI Library, File Manager),
C (VM Manager), D (Sound Library, 8K exactly); MD_N bits 7-5 choose them. Desk accessories load at
the pool's top (mm_newtop). Swap Windows' pages held below the drivers. Next on the Kernal list:
item 3 (svcheck's 3K for MOOH-only programs), 4 (Speech's working space in a block), 5, 6, 7;
the Sound Library's driver split was measured (32 -> 27 pages with the DAC alone) and left for the
user. XRoar: `-trap pc=0xADDR -trap-backtrace` works for finding where a call fails.

## Update 2026-11-22, latest (TIGER 0.690, Kernal 0.984): Kernal room

icon.asm moved to the low part: the high part 305 bytes free (was 11), the low 83. The user's
list of Kernal items (2026-11-22, in order offered): 1 room (done), 2 the boot drive's driver
out of the MOOH pool (3 pages back), 3 svcheck's 3K limit for MOOH-only programs, 4 the Speech
Library's working space in a block, 5 the big-program fallback, 6 the sliding text's merge and
save, 7 the small ones (right-port pointer: the user's choice; ambient sound; the registry; File
Copy's partial copy; the Trash footer). 0.691: item 2 done (the hard drive's driver at $1D00 on
a MOOH: programs 64 pages). Next: item 3 (svcheck's 3K for MOOH-only programs) unless the user
says otherwise.

## Update 2026-11-22, later (TIGER 0.689, Kernal 0.983): the sliding text

SWOpen/SWRead/SWInsert/SWDelete in the VM Manager (changelog 0.689, the record's layout in
apps/vmmgr.asm), tested by VM Test on a MOOH (54-page and normal) and a stock 64K. The note for
the Applications chat: claude/NOTE-for-apps-sliding-text.md. Next: the user's choice (to-do
"Programs that need less memory" items 3-5; the fixes list's leftovers; sound).

## Update 2026-11-22 (TIGER 0.688, Kernal 0.982): VLIR beside a big program

The VM Manager is a window library in a block of its own (C) on a MOOH/CoCo 3, far calls are
answered by the Kernal from the VM tables (start.asm fc_blk), md_go calls block libraries
through wl_go and keeps r0-r15 over a module's first load (changelog 0.688). Tested: VM Test
-DBIG (54 pages) on a MOOH, the full VM Test on a MOOH and a stock 64K. **Next: the sliding-
window service in the VM Manager (to-do "Programs that need less memory", item 2)**, the user's
priority. Testing: tigertest.dsk as a hard drive (`mkhdd.py --system build/coco2/tigertest.dsk
--drives 3,0x01,0x33,0`) with the release's IDE launch disk; VM Test is the apps menu's row 2.
XRoar runs exit quietly if a -trap is never reached: check the dump's time.

## Update 2026-11-21, latest (TIGER 0.687, Kernal 0.981): the fixes list

Done (changelog 0.687): ENTER/BREAK/ESC on OK-only boxes and the accessories; the Memory
heading; Notepad's notes found in USER; Display's samples shifted for "Red" and missing
wallpapers passed; the wallpaper behind the start-up Clock; folder copy of a whole tree; an
accessory opened for a document run by the deskTop. Left on the list: the right-port pointer
(the user's choice), checkbox selection / several files (UI Library; deskTop room first), the
64K Trash footer, VM Test's message. Testing notes: the 156K launch disk has only ~8 sectors
free, so copy tests need a 720K launch disk (mkdsk --tracks 80 --sides 2, as 0.687's test);
xrdev `--keep` keeps the images so `-disk-write-back` results can be read with tools/rbf.py.

## Update 2026-11-21, latest (TIGER 0.686): Memory stage 3 done

Choice 1 on the Memory page is now a real disk cache on a stock CoCo 2 with a hard drive: 11
sectors (the save-under area's 8 freed pages + DC_DATA's 3) behind the Kernal's xc_ hook, the
code in Swap Windows' resident part (apps/swapwin.asm rc_*). Also fixed: the deskTop was over
its 52 pages (0.685), and the 156K disk did not build (Programs left off it). Testing note: on
stock 64K with choice 1 the drive window takes ~10 s to open (save-unders to the swap file), so
XRoar scripts need later clicks (menu at 92 s, not 82 s). The pointer's picture never moves
when xrdev pokes mouseXPos (m_moved is not set); clicks still land where poked.
**Next: the fixes list** (docs/TODO.md known issues; the user's order: menu, memory stage 3,
fixes).

## Update 2026-11-21, night (TIGER 0.680, Kernal 0.976)

0.680: the paging window, stage 1: on a MOOH or CoCo 3, $2000-$3FFF is a dedicated 8K window
(hw.inc WIN_; kernal/start.asm mw_init patches the pool's start to $40 and the save-under end to
$2000 before anything is allocated); programs get $4000-$7CFF in one run. The plan's next stages
are in the to-do ("The paging window"). MOOH tests in XRoar take ~95 s to the deskTop: the Clock
OK at 30 s, the colour box's Blue from ~58 s (click a few times), the deskTop by ~90 s.

## Update 2026-11-21, evening (TIGER 0.679, Kernal 0.975)

0.677: the HDD drop-to-Trash fix. 0.678: RS-DOS out of the Kernal (RS-DOS Disk in Disk
Utilities). 0.679: the Sound Library's software sound is a synth by default: 3 voices (pulse
with width and sweep, sawtooth, triangle) + a pitched noise, volume and ADSR each, SN_VOICE
($E1); programs that never call it keep the old square loop (apps/snd_soft.asm's header
explains both loops; tools/test_synth.py tests it). The user's apps are now the Applications
chat's work (the user, 2026-11-21: "you no longer have to worry about the apps"): this chat
does the system (Kernal, libraries, drivers) and leaves notes for that chat in the project
(claude/NOTE-for-apps-synth.md for SN_VOICE). Sound next: ambient on $FF22 in the 60 Hz IRQ,
then effects with interrupts on, then the CoCo 3's synth (to-do, "The sound"). Testing in
XRoar: tiger.dsk (the 720K internal test disk) does not reach the deskTop in xrdev (0.678
neither); use the release's 156K IDE launch disk with IDEHD= its 15MB hard drive.

## Update 2026-11-21, later still (TIGER 0.676, Kernal 0.974)

0.675: start-up's second half is the Start-up module in System/Drivers (read from the hard drive
on a hard drive system); Swap Windows, SDC and MOOH SD filed in System/Drivers too. 0.676: the
WriteLSN error fix. The lighter-Kernal items left are in the to-do list ("The lighter Kernal,
continued"). Next is still Memory stage 3 (the disk cache), then TigerWRITE.

## Update 2026-11-21, later (TIGER 0.674): Memory stage 2 done

Swap Windows (apps/swapwin.asm) makes the Memory page's hard drive choices work: windows past the
save-under area go to the swap file, the area is 1K and its 8 pages go to the program pool
(changelog 0.674). Test it with `tools/setmem.py IMAGE 2` on a hard drive image (TIGER Prefs byte
47), then boot the matching launch disk. **Next: stage 3, the disk cache for choice 1**, then
TigerWRITE. The notes below still hold, with "Next" now meaning stage 3.

## Update 2026-11-21 (TIGER 0.673, Kernal 0.972, TigerWRITE 0.041) — the older notes below are history

**Where things are.** Source: `tiger-0673-source.bundle` (branch `main`, commit 9e1af4b; `git clone
tiger-0673-source.bundle tiger`, the tree is `TIGER-OS/TIGER`). Last release: `tiger-0673-hdd.zip` (the 156K
launch disks plus the hard drive images; no floppy-only builds). The to-do list is `docs/TODO.md` (in the
Project as `claude/TIGER-TODO.md`); what each version did is `docs/changelog-0.6-on.md`, newest first.
The chat "TIGER/GEOS development chat (ORIGINAL/ARCHIVED)" is an archive only; its reference folder is `refs/`.

**What is done (0.666-0.673).**
- 0.666: the MOOH's own SD card (drivers/moohsd.asm, the card image, a launch disk).
- 0.667: speech from the apps menu (Speech Library loaded); USER files copied to the hard drive.
- 0.668: **three-way launch disks**: `DOS` (track 34), `RUN"TIGER"` (TIGER.BAS + BOOT.BIN, an RS-DOS
  directory on track 17), and the Dragon's `BOOT` (track 0, LSN 2-17, at $2600). The separate Boot disk retired.
- 0.669-0.670: **Dragon 64**: the same Kernal byte for byte; `.KERNALD` adds a Dragon driver
  (floppydg/beckerdg/dwdg: the WD2797 at $FF40, latch $FF48, the keyboard turned by `kb_dscan` in
  drivers/dgkbd.inc). IDE, Becker, the DW printer-port route, the SDC slot search, a floppy write tested in
  XRoar. Untested on real hardware: the Dragon DW bit-banger, the SDC on a Dragon, SDSC byte addressing.
- 0.671: "Level 1/2" dropped: TIGER, and TIGER/3 for the CoCo 3; System Info names the Dragon 64.
- 0.672: the **Memory page** in Settings (apps/swapset.asm; tabs This computer / Swap files / Windows,
  Details box); the choice in TIGER Prefs byte 47 (`PF_MEM`: 0 in memory, 1 hard drive + disk cache,
  2 hard drive + more for programs). The choice is saved but does nothing yet.
- 0.673: Display: a pattern or a wallpaper, never both (apps/video.asm `v_apply`); no second deskTop
  redraw after Display (`dt_vseen` keeps three vidCfg words).

**Next: Memory stage 2** (the user: "finish point 1"), designed in `docs/TODO.md` under "The Memory page",
item (b). First concrete step: list every Kernal use of `SV_END` and `FREE_POOL`, and the `sv_push` `sp_big`
and `rr_dir` kind-1 paths, from the Kernal listing into a patch list (as tools/mk6309.py does, every old byte
checked); have the Drivers module read Prefs byte 47 at start-up and patch only with choice 1 or 2 and a swap
file on a hard drive kind. Then: the whole 6K screen to a reserved 24-sector swap slot; with 2, SV_END lowered
(1K kept for menus) and the pool 8 pages lower. Test on IDE, CoCo SDC, DriveWire and the MOOH SD. After it:
stage 3 (the disk cache), then TigerWRITE (sliding window, Find and Replace, status line).

**Fixes for later:** ENTER/BREAK-ESC on every OK/Cancel; the Memory heading to read "GUI Refresh Memory";
Notepad's close box does not save the typing; wallpaper samples vs. the colour answer; speech for an
accessory opened for a document; the right-port pointer choice.

**Standing rules.** Every OS change adds 0.001 (`include/version.inc`; the Kernal and TigerWRITE keep their
own numbers). Disk images `tiger-0NNN-...`. Send the user disk images, screenshots or mock-ups only (source,
bundles, the TODO only when asked). System fixes before applications. Memory in whole 8K blocks. No swap on
FujiNet/DriveWire/Becker or TigerWRITE disks. Test programs only on their own test disk. Clean-room work, but
no copyright caveats about reference material the user shares. Never ship the user's GEOS/DeskMate disks, the
Music & Sound disk, the nine copyrighted songs, or the MAME/XRoar/Dragon ROMs; keep the CMU ARCTIC notice.

**Testing (XRoar).** `tools/xrdev.py DISK SCRIPT`: pointer pokes need repeats at 0.3/0.15/0 s before a click;
`jmove X Y`; `XRTYPE` sets the typed prompt (`|` = ENTER); `DISKROM=disk10`; `XRCART`/`XRCARTROM` for a cartridge
(dragondos, ddos10); SDC tests need `XRDEV=/tmp/xroar-sdcdbg` (the stock xroar-dev's SDC never enters command mode). (0.717) SDC-DOS 1.75 itself: `sdc-dos.rom` in the ROM folder has a 5-byte LOADM header; strip it to `sdcdos175.rom` (bytes 5 to 16388) and use `-cart-rom sdcdos175` / `SDCROM=sdcdos175`. HDB-DOS DriveWire launch: `HDBROM=hdbdw3bck DWMORE="ANY.dsk tigerhd.vhd"` (the hard drive is server drive 2). The hi-res mouse: `--machine coco3 -- -hires-joystick right` (XRoar emulates it on the CoCo 3 only), the Prefs' Input block with inpCfg+13 = 2. (0.694) The 15MB `.vhd` boots on the SDC (drive 0, DOS): test with `tigersdc2.dsk` as the DISK and `-- -cart cocosdc -cart-rom disk11`. Dragon + Multi-Pak: `-cart mpi -mpi-load-cart
2=ide -mpi-load-cart 0=dragondos -mpi-slot 0 -load-hd0 FILE`; Dragon Becker: `dwserve.py` and `-cart-becker`.
TIGER Prefs data starts at the file's third sector.

## Update 2026-11-09, later (TIGER 0.559, Kernal 0.937)

0.559: Tora beside the deskTop (frames from its own file); when a module finds no room the UI
Library goes first, then the deskTop only while a desk accessory runs; Display fixed; two-byte module
stubs. The to-do list (`docs/TODO.md`) has what is next.

## Update 2026-11-09 (TIGER 0.558, Kernal 0.936) — the older notes below are history

- **State:** the deskTop, accessories, panels, UI Library (scroll bars, close boxes), view modes, DOS drive
  letters, the IDE hard drive (running TIGER from it with a launch floppy), DriveWire/Becker (FujiNet confirmed
  working by the tester), System's subfolders (Fonts, Libraries, Drivers; File Tools stays in System and builds the
  Kernal's per-disk search-path table, `sp_get`/`sp_tab`, kernal/files.asm), USER/.profile (untested), Fonts at every
  size on a stock 64K CoCo 2 (a cut-down font of the line's characters when a size does not fit). Change log:
  `changelog-0.6-on.md` (newest first) is the record of what each version did.
- **Kernal space:** high part ~990 bytes "free" per kcheck, but the floppy driver is placed after it
  (`mkkimg` fails if it passes `$FEEE`): in practice only a few bytes. Low part 12, memory manager 4. Make room
  by moving rarely used calls into File Tools (as RenameFile, the three record calls and the path builder).
- **Testing:** XRoar 1.12.1 headless via `tools/xrdev.py DISK SCRIPT` (`at T point/click/dclick/mdown/mup/key/shot`;
  IDEHD=file.vhd for the hard drive; `--mooh`). The deskTop appears ~80 s on the 720K disk. `make tests` for the
  simulator suites (test_disk and test_files fail as before).
- **Rules from the user that apply to every change:** each OS change adds 0.001 (version.inc), the Kernal's own
  number when it changes; disks named tiger-0NNN-...; test the 360K disk with the MOOH; no window bigger than the
  3K save-under area (svcheck, db_fits); coding rule 13: programs assume extended memory and swap (VM calls),
  base memory first, one build for every memory setup.
- **Done since:** 0.557 folder copy (one level; File Copy cannot write to a hard drive: map > 2 sectors);
  0.558 the deskTop comes back in ~14 s (its menus' names kept: DTK_* at $849B). The user's new approach to
  memory: not the C64's (keep the deskTop resident at any cost) but let it go and bring it back fast, and have
  every program check what it needs (rule 13). disk > BOOT removed; the NX32 on hold.
- **The to-do list is `docs/TODO.md`** (the user's, 2026-11-09): the order of work, known issues, what is on
  hold, and the rules. Keep it current as items are done or found.
- **Next, in the user's order (2026-11-09, credit is short: work in small, tested steps):**
  1. Memory: Tora (8.9K, mostly frames) reads its frames from its own file as needed (file-backed, as Fonts reads
     records) so it fits beside the deskTop; then Notepad, the Calculator, the deskTop the same way; remove C64-era
     memory leftovers from the Kernal as found (the 22 module stubs in modstub.asm can shrink ~56 bytes).
  2. Item 9: declarative windows: UI_DWIN (a table: window, title, controls: text, rule, radio, spin, button pair;
     offsets from the table) and UI_DHIT (A = the control's number); keep the UI Library no bigger (Fonts sits on a
     page boundary: check it still shows 18 and 24 pt).
  3. Item 10: the theme table (uilib th_tab) for the parts the Kernal's dialogs and menus draw too.
  4. Item 11: the new look: modernised, not rounded everywhere (small rounded parts read as circles); the Classic
     leftovers removed after.
  5. Item 12: print, last.

## Cloud toolchain (set up 2026-11-09, works end to end)

lwtools.ca and 6809.org.uk are blocked from the cloud workspace, but GitHub is not:
`git clone https://github.com/milliluk/xroar-dev` vendors both. `bash build/build-lwasm.sh` (lwasm 4.25,
patched) and `bash build/build-linux.sh` (headless XRoar 1.12.1; needs `apt-get update && apt-get install
texinfo`). Link `bin/xroar-dev` to `/tmp/xrdev/bin/xroar-dev` (xrdev.py's default) and `bin/lwasm` onto PATH.
ROMs go in `~/.xroar/roms` (xroar-dev's `xroar/roms.tar.gz` has bas13, extbas11, disk11; the user's own folder
matches them byte for byte and adds the rest; HDB-DOS 1.4 Becker `hdbbck2` is still needed for `--hdb`).
The user's `tiger-lwtools.zip` (the earlier cloud sessions' `lwasm-linux-x86_64`, "4.13+", and the
same 4.25 tarball and patches) builds a `tiger.dsk` byte-identical to xroar-dev's 4.25 (md5 a78e96d1... at
0.558), so either assembler will do. A clean build needed `geosvars.inc` listed for the three drivers
(fixed in the Makefile). Build with plain `make`, not `make -j` (svcheck races the modules). With 4.25 the build fits (high part 968
free, floppy driver 13 free). Screenshots get a number appended (`shot x.png` writes `x1.png`). On boot the
Clock dialog waits; OK is at pointer (168, 139); the deskTop is up by ~140 s.

**Disk images are named TIGER, not GEOS** (the user, 2026-11-09; the folder was renamed `TIGER/` on 2026-12-05): the
build makes `tiger.dsk` (720K), `tiger360.dsk`, `tiger156.dsk` (tests), `tigermix.dsk`, `tigeride.dsk`,
`tigerlaunch.dsk`, `tigerdw.dsk`, `tigerbk.dsk`. `make release` writes the set to hand out into
`build/coco2/release/`, named as the user's releases (NNN from `include/version.inc`):
`tiger-0NNN-720k-80track.dsk`, `-360k-40track-swap32k.dsk`, `-156k-35track-ss.dsk` (tiger156),
`-156k-35track-fujinet-drivewire.dsk` (tigerdw), `-156k-35track-becker.dsk` (tigerbk), and `-hdd.zip`
(the launch disk and the 15MB `.vhd`).

**test_toolkit** used to crash at the end on an old session's scratch path (now a temp dir), which hid its
summary. It has nine failures that predate that: MakeSubDir returns 32, so the GetPathname and DeleteDir
checks that follow fail with it, and FdFTypesInDir finds fewer than three desk accessories in System. To be
looked at.

## Kept from the 2026-10-31 notes

- **The design document is the specification** (`TIGER-Design-Document.md`): TIGER is an API-compatible
  GEOS on the 6809, not a port; binary compatibility is for data only.
- **Build with lwasm 4.13** where the user builds (`make LWASM=.../lwtools-4.13/bin/lwasm`): 4.24 makes a Kernal a
  few bytes larger and moves the jump table. The cloud sessions build with the lwasm the Makefile finds.
- **Word order:** structures in memory high byte first; anything in a file keeps GEOS's low byte first. GEOS
  registers: rNH is the first byte (r3H at $06, r3L at $07): `std <r3` puts A in r3H.
- **6809 traps that have bitten:** LDD clobbers A; TFR X,D clobbers B; CLR/CLRA clear the carry; `b,x` is a
  signed offset (use ABX past 127); `cmpa #` sets the carry (clear it before returning success); keep working
  state in named variables rather than offsets into the stack; short branches go out of range as code moves
  (the build stops: make them long). A module must be position-independent: `leax sym,pcr` for its own data,
  `#addr` only for fixed Kernal addresses, never `leax fixed,pcr`.
- **Write decisions down** in the docs and the change log as they are made.
