# TIGER — to-do list

State: TIGER 0.750, Kernal 0.2.15 (2026-12-15). What shipped: `docs/changelog-0.6-on.md`. The
detailed notes behind the items below (designs, estimates, dated decisions): `docs/TODO-notes.md`.
After "In order" come the known issues, the items on hold, and the rules to keep. Finished sections (MIDI,
speech, sprites, the paging window, programs that need less memory, the Programs launcher) are in the notes file.

## In order

### 1. Storage and partitions (now)
Done: device table (0.722) and names (0.727); the I/O Manager as a module (0.726); 24-bit sector numbers
for drivers (0.747); partition tables (0.748); the Partitions tool, stage 1, the view (0.750); RAM0 (0.746).
- Partitions tool, stage 2: New, Delete, Rename and Change type, held in a pending list and applied
  together. Stage 3: Resize and Move. (`docs/partitions.md`)
- Swap partitions (type 82) found by the swap scan.
- The CoCoPSG as a partitioned device (2026-12-14): raw swap plus a RAM disk, split by a Settings choice
  (all swap, half and half, all RAM disk); RAM0:, RAM1: ... the general name for any RAM disk, only on real RAM.
- RBF's sector numbers 24-bit inside the Kernal, so a volume can pass 65,536 sectors (16MB); then
  512-byte sectors.
- Route every disk call through the device table (the rest of the block layer).
- The RAM cache in front of swap (full-screen boxes on a stock 64K with a hard drive).

### 2. The managers (design document, "Managers and scheduling")
The Kernal becomes a small core with managers between it and the drivers; a cooperative scheduler with
four levels (Kernal, GUI, application, background).
Done: I/O Manager, device table, Scheduler (0.733), Task Manager (0.725 to 0.729), error messages (0.745).
Left, in this order:
1. Character devices.
2. The sound manager with loadable drivers (the manager exists; the drivers still live in the library).
3. The file-system layer (2026-12-14; design document, "Two file systems"): RBF kept standard (only a
   rebuildable per-folder icon cache added); RIBF, TIGER's native file system (24+8 zones, VLIR-style typed
   records, the Trash bit, file kinds, ext4-style permissions with Linux groups), after section 1 and before
   accounts; Format's "Type" choice (RIBF, RBF, NitrOS-9, RS-DOS, DragonDOS once its layout is checked); a
   Defragment tool; then FAT12/16 with VFAT, FAT32, exFAT; ext2/ext4 and NTFS reading only, if at all. When
   RIBF is done, publish its specification. Later, optional: a NitrOS-9 RIBF.mn file manager.
4. The font loader (section 3 below).
5. The memory manager.
6. The Kernal laid out as OS-9's (2026-12-14; design document, "Kernal structure"): the I/O side (device
   table, disk file managers, block layer) out of the Kernal into one resident module; display and sound
   beside it.
7. The shell (2026-12-14): the shell a setting (per user with accounts); TigerSHELL, an Amiga-style console
   (in a window, full screen for recovery, over serial later; commands as modules with argument templates,
   assigns, scripts, `System/Startup`, `help` for error numbers); after character devices.
- Task Manager, still to add: End task, Run new task, update speed, the Users, History and Start-up pages,
  a disk graph.
- Floppies are legacy: kept working, no longer a goal for saving memory. Then up to eight volumes known by
  name (2026-12-15: no drive letters at all; `curDrive` and `SetDevice` take a device descriptor's number,
  open files carry theirs, Settings > Drives a list with Add and Remove, floppies fixed; the programs' audit for
  four-entry drive arrays and drive numbers 8-11 asked of the applications chat), Format for a blank hard drive, and the 2MB universal and RESCUE images.

### 3. Fonts and text
- Duo fonts (pages 0 and 1): TIGER's set (symbols 128 to 159, Latin-1 160 to 255), the system font's page 1
  drawn to match.
- The Tandy 1000 font as a selectable PC (CP437) duo font (the licence and credit travel with it); a 4 x 8
  version for the 320 screen's virtual 80 columns.
- UTF-8 text calls with a fallback font; `mkbsw.py` and `geosfonts.py` for the new format.
- Pages from two fonts mixed by one call; an emoji symbol font (a code-point map, one colour).

### 4. Memory, swap and windows
- One set of window calls in the UI Library for every program and accessory (open, move to the front,
  redraw when uncovered, close); an accessory then a small program whose window can be moved.
- Several windows on a hard drive's or SD card's swap, with a switch in Settings; several programs at once
  (a switch swaps a ~14K program out and the other in; to measure).
- The 6K save-under tier beyond the 3K base (a MOOH's or Color Computer 3's block, else a swap slot).
- A lighter Kernal: rarely used calls out to modules loaded when first called; the Kernal's high part and the
  memory manager's area are nearly full, so each new feature needs room made first.
- The 6309: System Info saying which CPU; more TFM loops where measuring shows a gain; native mode last
  (the interrupt frame stacks W, so every place that reads it is checked first). A 6809 fallback always stays.
- The speed poke as a setting ("Faster, may not work on every Color Computer 2"): off by default, with a
  "keep this setting?" box that reverts by itself.
- Programs that need less memory: TigerBASIC and Zork as a resident core plus records (far calls, the sliding
  text, virtual memory for data); separate address spaces, steps 3 to 5 (callbacks, accessories as programs
  with their own maps, widgets: `docs/separate-maps.md` section 9); a flag letting a MOOH-only program past the
  3K window check; the boot drive's driver out of the pool's top.
- Virtual memory: Tora's frames and TigerWRITE on it from the start; System Info through `VMInfo` instead of
  the MMU registers; Tora's and Notepad's data read from extended memory or swap rather than the disk.
- The pointer moving during software sound: on a Color Computer 3, sound from the timer's FIRQ; on a
  Color Computer 2, a sliced sample loop (after native mode).

### 5. Drives and machines
- The MOOH's SD card: start from the card itself through SDBOOT, no floppy at all (the driver is done).
- The Color Computer SDC: try on real hardware (SDC-DOS reading LSN 612); a 720K image (JVC header) in
  drive 1 by sector number is untried; a prep disk that writes STARTUP.CFG or mounts images.
- Dragon 64 (preliminary): printer and serial drivers, System Info naming the Dragon, the MOOH on a Dragon,
  DriveWire by the printer-port adapter (untried), real-hardware tests.
- Real-hardware checks still owed: the Orchestra-90, the Games Master Cartridge, the Color Computer 3's timer
  driver, DriveWire and FujiNet swap, a real 6309.
- Color Computer 3 (TIGER/3) has a plan of its own; items for it move there when its time comes.

### 6. Programs and the interface
- Sound: MIDI as a kind of sound device (a dummy driver first, then a MIDI Pak's 6850 and the serial port's
  bit-banger at 31,250 baud, MIDI in after); the voice's quality (more rules, stress); the Speech Library loaded
  before the first SN_SAY waits for the disk.
- Sprites: a timing test (1, 4 and 8 sprites, 8 x 8 to 32 x 32); a list call that erases in reverse and draws
  again; hit testing by box and by mask; buffers in extended RAM on a MOOH or Color Computer 3, with a box
  saying when a game needs one; frames from swap or disk.
- The Programs launcher: the apps menu showing the recently used programs (kept in TIGER Prefs), the same for
  the geos menu, typing to jump in the list, and the fixed name tables freed.
- Printing: the printing API with real printer drivers (the null printer first), then File > print everywhere.
- Networking: one network API (FujiNet first, then DriveWire 4's channels, a native stack later); the clock
  set from the internet; a terminal program.
- The new look and themes continue (`docs/look`, `docs/themes.md`); then the interface reworked after the
  features, with a ribbon-like strip on the UI Library's tabs.
- Wallpapers: Display's picker lists the wallpaper files by name; a paint program's "save as wallpaper".
- The image standard: the same compaction and records, a header of width, height and bits a pixel (1, 2 or 4),
  a palette record; a 16-colour picture dithered on a Color Computer 2.
- The file menu on one button: press and hold an icon for 3 seconds.
- Games: Solitaire (a full application, the cards bouncing at the end) and Chess; Minesweeper is done.
- TigerWRITE: a keyboard "select", CLEAR+arrow moves, insert/overstrike, the sliding window, show marks and a
  status line, spelling and word count (its own notes).

### 7. Documentation and release
- The manual, help files and release notes keep up with every release.
- When the project goes public, `main` restarts as one fresh commit.

## Known issues to fix along the way

- (0.676: FIXED) WriteLSN errors were lost (xc_rwl's `clr xc_wl` cleared the carry).
- **The lighter Kernal, continued (2026-11-21; the Kernal
  "should be able to pull from the system folder and its subfolders ... like any modern
  system").** Done: 0.675, start-up's second half as the Start-up module (System/Drivers).
  Left, with what stopped them in 0.676:
  - (0.678: DONE the way) RS-DOS reading out of the Kernal altogether: the Kernal opens
    TIGER disks only, as OS-9; RS-DOS Disk (a Disk Utilities tool) reads RS-DOS disks.
    Next for it: copy a file from the RS-DOS disk onto a TIGER disk (its type kept, the RS-DOS
    icons); later writing RS-DOS disks, in the accessory, not the Kernal.
  - **MS-DOS FAT disks in Disk Utilities (2026-11-21):** another reader beside RS-DOS Disk: FAT12 360K/720K floppies
    (and FAT16 on an SD card later), list and copy onto a TIGER disk; nothing in the Kernal.
  - **From the applications' note (2026-11-21):** (0.681: MERGED) LdApplic letting the UI Library
    go before failing; (0.680: the paging window: 55-61 pages) a program on a MOOH got 53 pages
    at most; still open: the apps and geos menus stop at 8 entries.
  - **The sound (2026-11-21).** **0.679: DONE, the synth as the default** (
 instead of DAF's
    wavetable, heard in a mock-up: "that sounds great!", and "can it replace the original 3
    voice sound as the default?"). In the Sound Library's own DAC and Orchestra-90 drivers
    (apps/snd_soft.asm), SN_VOICE ($E1, include/soundlib.inc): each of 3 voices a pulse (width,
    sweep), a sawtooth or a triangle; voice 3 a pitched noise; a volume and an ADSR envelope
    each; 187 cycles a sample on the DAC (4785 Hz), 196 on the Orchestra-90. A program that
    never calls SN_VOICE keeps the old 101-cycle square loop (8860 Hz). tools/test_synth.py
    runs it in sim6809. DAF's wavetable player is not used (its idea of envelopes and the noise
    kept). **Next:**
    - The applications to use SN_VOICE (Music's instruments, Say & Play's tune): a note for it in
      the project.
    - The CoCo 3: the synth on the GIME timer's FIRQ in the background (snd_c3.asm is still the
      square voices); the envelopes and sweeps are already per 60th, so a sample is the loop's
      ~150 cycles: about 8 kHz takes ~70% of a CoCo 3 at double speed - perhaps 4.8 kHz there too.
    - Vibrato and pitch slides per voice (per 60th: cheap); ring modulation and hard sync later.
    - Songs with instruments: DeskMate's .SNG has none; a TIGER song format (or settings in a
      song's header) for the voices' waves and envelopes.
    - Sound cartridges and the LAST PAK as before: songs mapped onto the Speech/Sound Pak's and
      the Games Master Cartridge's chips for background play on a CoCo 2; a timer driver for
      the LAST PAK, which will have a FIRQ. A stock CoCo 2 has
      no usable timer (HSYNC can't be divided), the MOOH none either (XRoar's MOOH: MMU, ROM
      bank, 65SPI/B, Becker). Keep the timer hook separate so the LAST PAK slots in.
    **Three kinds of sound (2026-11-21; from how Dungeons of Daggorath does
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
- **The imported programs (brought in 2026-11-21 by the applications side; its changelog entry "Applications: the imported programs").** Left to
  place: (1) on a MOOH a program gets 61 pages since 0.680 (58 with the disk cache): TigerBASIC
  (66) and Zork (85) still do not start there (the in-memory VLIR records are the way); the
  LdApplic fix (the UI Library let go before failing) is the system's to merge; (2) the apps and geos menus stop at 8 entries (DT_APNM, 9 x 17 bytes); (3) TigerPAINT:
  saves the whole screen with its palette and menu bar, "Save Wallpaper" writes no 64 x 48
  sample (art/wallpapers.py thumb()), its pictures not yet the agreed image standard; Display to
  list wallpaper files by name first; (4) DAF Player is a test bed only, not for the disks (
  2026-11-21): its
  engine (3 wavetable voices + noise, ADSR, 179 cycles, about 5 kHz) weighed as a Sound Library
  driver beside snd_soft's square waves (101 cycles, 8.9 kHz);
  (5) Commander and Zork's saves onto the I/O Library's map calls; (6) Solitaire: done 2026-12-19 (the bouncing
  cards on a win; a black-and-white deck at full resolution, no artifact colour; tested in XRoar, still to try on real input); (7) TigerBASIC: the new core under way (the
  user, 2026-11-21: option 2; docs/tigerbasic-design.md and its stages; stage 1, the numbers,
  done); the first interpreter's editor and TIGER commands carry over; the geoBASIC manual
  asked for each command's exact syntax; sound after the Phase 2 work; (8) where each ships: TigerBASIC on the development disks,
  the games with the Productivity set, each Zork on its own disk (2026-11-21: Zork is
  open source, released by Microsoft, its owner).

- **(0.698: FIXED, the working space in a VM block while it speaks; pool pages per call on 64K)
  (0.646) A MOOH: the software voice does not load beside a desk accessory (since 0.645).** With
  the window reserved for libraries the pool is 56 pages ($2800-$5FFF): the disk cache (3), Say &
  Play (5) and the Speech Library (52 in one run) cannot fit. Fix: on a MOOH or CoCo 3 the voice's
  working space (14 pages: its tables, ring, phonemes) in an 8K block of its own, mapped while it
  speaks (interrupts off, no library called meanwhile), the module alone in the pool (38 pages);
  or the voice made smaller. NEXT after the set order (wallpapers, then 4,1,2,3,5) - or
  first if needed.
- (0.687: FIXED) Display's wallpaper samples are not shifted: with the colour question answered Red their
  colours are swapped (the desk's wallpaper is right since 0.658): shift them too.
- (0.657: FIXED, the painter hides the pointer) the square of tile pattern by the pointer.
- (0.687: DONE, Start-up kc_paper) The wallpaper before the clock at start-up (2026-11-17): the Kernal shows the clock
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
- (Confirmed on 0.644, 2026-11-15.)
- (0.644: the silent voice FIXED without it: LdDeskAcc lets File Tools and the UI Library go first.
  The split stays an idea for more room.) **The Speech Library split in two (2026-11-15; the formant voice is clear,
  only its size failed it):** Of its 38 module pages the English rules are about 5.5K
  (speech_tab.inc rg_*), the synthesis 2.7K of code and 520 bytes of sine; 14 pages of working
  space. Two modules: "Speech Rules" (text to phonemes, all of the text first, then let go) and
  "Speech" (the voice: the phonemes spoken, with its working space): the largest one run about
  26 pages, not 52 (fits the 49 the switching left). Both kept when there is room (a MOOH,
  a CoCo 3). Then perhaps the rules packed and the 8 volume tables 4. Tested against
  sequence (tools/xrdev.py poke).
- (Set aside, 2026-11-15)
- **A recorded allophone voice, Mozer-style (2026-11-15 ... "no canned phrases, using phonetics much like the
  speech/sound pak"):** in place of the formant synthesizer: TIGER's text-to-phoneme rules as now,
  then a set of recorded allophones (as the cartridge's SP0256 has, about 60) joined and played on
  the DAC; each allophone stored with Mozer's compression (clean-room from the expired patent and
  public descriptions: one pitch period repeated, phase made zero so half a period mirrors the
  other, the quiet part of each period dropped, a few bits a sample by delta coding: 90-625 bytes a
  second of speech, as ESS's). A PC-side encoder (Python) from WAV; a small 6809 player. Its
  memory: the player and the set, a few K, against today's 52 pages. The voices (2026-11-15): CMU ARCTIC, bdl (US male) and slt
  (US female), Carnegie Mellon University 2003, "free for use for any purpose (commercial or
  otherwise)": keep CMU's notice, mark the changes, keep the authors' names (a VOICES notice on
  the disks and in the source). Downloaded from festvox.org (the 0.95 releases with their Sphinx
  phone labels: lab/*.lab) to a local folder (NOT in git: 170 MB). Steps: (1) tools: cut
  each allophone's best example from the labelled sentences (ARCTIC's phone set mapped to TIGER's
  phonemes); (2) the Mozer-style encoder, with WAV previews to judge; (3) the 6809
  player in the Speech Library in place of the formant synthesis; (4) the male/female choice as
  today's voice setting (Settings > Sound). Would answer the speech-memory item as well.
- **The software voice silent after switching sound devices (2026-11-15, recorded: booted
  with the CoCo's own sound, Say spoke; Settings to the cartridge, Say on it; back to the CoCo's
  own, Say: silence, the Speech Library never ran). Reproduced (tools/xrdev.py "poke" for the
  setting): the pool fragmented: at the third Say 56 pages free, the largest run 49, the Speech
  Library needs 52 in one (38 module + 14 working: 8 sine tables 2K, ring 512, phonemes 512, DP,
  a page of slack). The UI Library loads above the deskTop, Say & Play above it; the deskTop and
  UI let go leave 49 below it. Freeing the Sound Library at an accessory's end did not help.
  Fix (the "speech memory" item): the voice to 48 pages or less (the slack page exact, the ring
  and phoneme buffers sized to use, the tables perhaps 4 levels), or accessories allocated from
  the pool's top (no room today in the memory manager, 9 bytes, nor the Kernal).**
- (0.642: fixed) The Speech/Sound Cartridge's 60 Hz buzz; the "no speech" report was the cartridge's
  speech under it (the cartridge chosen by "found by TIGER"), not the software voice.

- **The tabs, after OS/2 Warp's notebook (the screenshot, 2026-11-14):** slanted,
  overlapping tabs and the arrows done in 0.628. Still to do: inside a tab, more pages than one
  shown as "Page 1 of 2" with a turned-down page corner (a dog-ear) to page through; on the
  CoCo 3, each tab its own colour. (Ideas only, as ever: TIGER's drawing.)
- **The UI Library has no room to grow (found 0.625):** with the tabs in it (4,241 bytes, 17
  pages; 0.624 padded to 4,139 likewise) the 360K and 720K disks with a MOOH draw no window
  frames: the window libraries' pages under $6000 were not free (wl_res 0), so the UI Library
  went to the pool, which has no 17 pages beside the deskTop. As noted before ("keep the UI
  Library no bigger"). So the tabs stay in the Panels module (p_tabs) for now; for the UI API
 either room is made (the deskTop slimmed, item B) or the
  tabs become a small library of their own. (0.626: System Info on the same code, uitabs.inc.)
- **Done in 0.630: the dialog-box bug from a panel, and the port note as a Yes/No box.** The
  cause: DBTXTSTR pointers are offsets from the running program's base (`t_rel`); a library
  (the Panels module) that builds a box at run time passes its text through registers
  (DBVARSTR) instead. Worth a line in the programmer's guide.
- **Done in 0.624: no scroll bar when all shows.** Next, the tabs (2026-11-14; "the system info and the settings panel can both use tabs"): a UI
  Library call that draws a row of tabs under a window's title bar (count, names, the one in
  front) and one that says which was clicked; the Panels module and System Info on it (their
  page scroll bars go); a program's own GEOS-style pages drawn inside a tab as before.
- **Scroll bars only when needed; pages as tabs (2026-11-14):** a box whose contents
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
  0.604 (for the sound manager, 2026-11-12 first): only sprite 1
  is drawn, so only its picture is kept (the other 7 sprites' 448 bytes were stored and never
  used): the low part has 454 bytes free; the high part is full (3 bytes after the floppy driver).
- (0.687: FIXED, the whole tree, 8 levels) Copying a folder copies one level; folders inside it are skipped.
- **Selection by check boxes (2026-11-14):** part of the GUI API (the UI Library's icon lists: the deskTop,
  the File Selector, Disk Utilities, any program's), not the deskTop's alone
. As KDE does it, no boxes show until the first
  icon is selected (an ordinary click, as now); then every icon shows a small box at its corner,
  and a click on a box adds or takes away that file or folder without opening it, so several
  are chosen with a one-button mouse or a joystick, no shift key needed; none selected: the
  boxes go. A call to ask which are checked.
  Copy, move, delete and the Trash then act on all checked; a checked folder is copied whole,
  its folders inside it too (the one-level copy below fixed first, as its base).
- **Copying several files at once (2026-11-13):** select several icons (a drag box or shift-click), then one copy,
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

- **Commodore 1541/1571 drives on the Color Computer (2026-12-12; for future reference only, no
  D64 support wanted for now).** The 1541 talks IEC serial (ATN, CLK, DATA, RESET; CLK and DATA
  open-collector, both ways), so it needs an interface: one 6821 PIA in a cartridge, port B to the
  IEC lines through a 7406, port A as an 8-bit parallel link in the manner of the XP1541 cable
  (sta.c64.org/xp1541.html: a parallel link beside an X1541-style serial cable, the drive given a
  parallel port, the handshake in software over the serial lines, about three times the speed).
  Software, if it is ever done: a
  1541/1571 driver under the I/O manager (a stock drive: serial with a transfer routine of
  TIGER's own uploaded to the drive; a modified drive: the parallel link when found) and a D64
  file-system plug-in for the file manager. Written from the public protocol descriptions, not
  from OpenCBM's (GPL) code. Needs real hardware to test: no emulator has both ends.

- The Kernal stays one build, its save-under area as it is (3K; a MOOH's one snapshot) (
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
- References gave (2026-11-11; behaviour and formats only, clean-room as ever): the GEOS
  Programmer's Reference Guide and the GEOS 64 v2.0 manual; geoBasic's manual and disk (for
  TIGER's BASIC: read first whether geoBasic had its own editor); geoProgrammer 2.1 (the
  assembler); geoCalc, geoFile, geoPublish manuals; GEOS 128 and its manuals (the 80-column ways,
  for the CoCo 3); the GEOS 2.0, geoWrite and font disks (real documents and fonts to test
  TigerWRITE against, and the font IDs to check).
- Done in 0.622: the printer and the waste basket on one line. (The note: 2026-11-11, with a
  picture of GEOS 64 2.0's deskTop): on GEOS they sit on one line along the bottom of the desk,
  the printer at the left, the basket at the right, each the same distance up from the bottom
  edge. TIGER has them in those corners but the basket a little lower than the printer: to bring
  onto one line when the deskTop is next worked on.
- A null printer (2026-11-11): a printer driver that takes a print job and
  prints nothing (or writes the pages to a file on the disk, to look at): printing can then be
  written and tried without a printer. With file > print (item 12).
- More references (2026-11-11): working copies of geoWrite, geoWrite 128, geoPaint and
  geoPaint 128 (zips in the reference material), to run beside TIGER's.
- The second geoWrite disk (21f894f6-GEOWrite.d64, 2026-11-11): geoWrite 2.1; Text Grabber 2.3 and its forms (EasyScript, PaperClip,
  SpeedScript, WordWriter, Generic I-III): for TIGER's importer of other word processors' files;
  Text Manager; Change Printer; FontSwap; Combiner; Wrong is Write (a converter); more fonts.
  To run and look at when each of TIGER's own comes up.
- **GEOS runs in the workspace (2026-11-11):** sent the disks and VICE's ROMs; VICE is
  installed (`x64sc`, `c1541` for the disk images; the ROMs copied into /usr/share/vice; a new
  workspace needs `apt-get install vice unrar` and the ROM archive unpacked again). GEOS 64 2.0
  boots to its deskTop: `xvfb-run -a x64sc -default -warp -sounddev dummy -autostart GEOS64.D64
  -limitcycles N -exitscreenshot OUT.png`. For looking at the real interface and how geoWrite
  behaves, beside TIGER's. Still to work out: moving its pointer and clicking from a script.
  The geoWrite source (github.com/mist64/geowrite) is not read while
  TigerWRITE is written: Steil's articles and the running program first (clean-room).
- **Two BASICs (2026-11-14):**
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
    **The program in virtual memory** ("user code can sit in swap to save even more
    ram"): the text read through a window onto the current piece, a small line index in base
    memory for GOTO and GOSUB, arrays and long strings in VM, plain variables in base memory;
    the program's size then limited by extended memory or swap, not the 14K program area
    (rule 13: small programs stay in base memory on a floppy's swap). In loadable pieces (the
    core, the maths, the editor): a guess of 10-14K, 10-15 sessions, the floating point the
    slow part. After the new look.
  - The two share the editor, the maths and the TIGER commands (one edit library, below).
  - **Plain BASIC runs on TigerBASIC too (2026-11-14):** the common
    core (line numbers, PRINT, INPUT, LET, IF/THEN, FOR/NEXT, GOTO, GOSUB, DIM, DATA/READ, the
    usual string and number functions) is accepted as it stands, so a simple listing written
    for the interpreter also runs, compiled, on TigerBASIC; the two keep one meaning for that
    core (the shared maths and commands see to it).
  - **Optional: a BASIC09 source importer for TigerBASIC (2026-11-14):** reads a
    BASIC09 program's source text (not its packed I-code) from an OS-9 disk and turns it into
    TigerBASIC: procedures and parameters, typed variables and records, the structured loops
    (WHILE, REPEAT, LOOP/EXITIF, FOR). What has no place on TIGER (SHELL, SYSCALL, OS-9 paths
    and devices) is left in as marked comments for the programmer. From the BASIC09 manual
    only. A reason to give TigerBASIC named procedures and typed variables from the start.
  - **Where each ships (2026-11-14):** the compatible interpreter is part of the
    distribution (the release disks, as room allows); TigerBASIC is part of the development
    set (the dev disks, with the assembler and the C kit).
  - **Kept as an option, not planned: the ROM's own BASIC in a window.** The ROM is in the
    machine, so nothing copyrighted ships; BASIC's RAM hooks ($015E on) take console output and
    key input; it is not relocatable, so it gets a memory map of its own (a CoCo 3's MMU or a
    MOOH: one design), its 32 x 16 text screen at $0400 mirrored into a window; PMODE graphics
    full screen; no protection from POKE or EXEC; the Dragon's ROM needs its own table. A stock
    64K CoCo 2 has no mapper: full screen only there. The compatible interpreter makes it
    optional.
- TIGER's assembler (2026-11-11; geoAssembler's place): the same, its own editor, no
  word processor needed; clean-room. The BASIC's, the assembler's, TigerWRITE's and Notepad's
  editing: one edit library.
- A PC kit for writing TIGER programs (2026-11-11: KDevelop as the IDE, for C, and for
  the assembler and TIGER's BASIC later): any IDE that runs a Makefile will do; the kit is the
  compiler set-up below, lwasm for assembly, a project template (build, make a disk, run it in
  XRoar), and syntax-colouring files for 6809 assembly and TIGER's BASIC (Kate's and KDevelop's
  share one format).
- C for TIGER (asked, 2026-11-11; GEOS never had one). First and cheap: a kit for CMOC,
  the 6809 C cross-compiler, on a PC (headers for TIGER's calls, the start-up code, the module
  wrapper): TIGER programs written in C today. Later, on the machine itself: a small C in
  passes (as Microware's on OS-9), giving out assembly for TIGER's assembler, in the same editor.
- **A Sierra AGI interpreter (2026-11-14), after the CoCo 3 base runs:** a
  full-screen TIGER program for the CoCo 3 that plays AGI adventure games. Written from the
  published AGI specifications (the fan community's), not from the open-source interpreters'
  code (mostly GPL, in C). Players supply the games (their own Sierra games, or free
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

- **On-screen text says "Color Computer", never "CoCo"** (2026-11-29; product names such
  as the CoCo SDC keep their own names).

- **The name (2026-11-18): "Level 1" and "Level 2" are dropped.** It is TIGER; the CoCo
  3 version is **TIGER/3** (2026-11-18). The
  older design notes (TIGER-Design-Document.md, boot-and-drivers.md) still
  say Level 1 / Level 2 for the CoCo 2 / CoCo 3 builds: read them that way; nothing new uses the terms.

- Every OS change adds 0.001 to TIGER's version; the Kernal's own number when the Kernal changes
  (`include/version.inc`).
- Disks named `tiger-0NNN-...`. **The release set (2026-11-17):** the 156K launch disks (IDE, CoCoSDC, FujiNet/DriveWire,
  Becker) and the hard drive images; the 720K, 360K, 156K stand-alone and Productivity floppies
  and the separate Boot disk retired (the tests disk kept in-house). Before a release: each
  launch disk booted with its drive, on 64K and the MOOH.
- **Memory is handed out in whole 8K blocks (2026-11-15)**, whether a MOOH or CoCo 3
  block or a swap file's slot, as OS-9 does: what a piece does not fill is wasted, and that is
  accepted, not worked around. Where two pieces fit in one 8K block (overlays, small libraries),
  they share it; otherwise each takes its own and the rest of the block stays unused.
- No window bigger than the 3K save-under area (svcheck at build, db_fits at run time).
- Coding rule 13 (rewritten, 2026-11-11): memory is used in order of speed, for
  programs and for data: (1) real extra RAM (the MOOH, a CoCo 3's) first; (2) base memory; (3) a
  hard drive's swap, counted as real capacity (programs take turns through it, big data lives in
  it); (4) a floppy's swap last, as overflow, with the reduced limits. A stock CoCo 2 on floppies
  is left with what the rule said before (base memory first, then VM). Always in base memory: the
  Kernal, the screen, the stack, and buffers a disk driver reads into (they must be visible while
  it runs). Programs go through the calls (far calls for code, the VM calls for data): no page is
  trapped as on Linux. One build for every memory setup.
- No swap file on the FujiNet/DriveWire and Becker disks: they use the hard drive's (
  2026-11-10).
