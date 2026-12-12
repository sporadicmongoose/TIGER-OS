# TIGER Phase 2: start here

Short brief for the coding. The long notes (coco-geos-progress.md) are reference only; don't load them whole.

## State
- Source tree /home/claude/cocogeos (LWTOOLS; `make` builds build/coco2/geos.dsk; tools/kcheck.py prints both Kernal parts and fails the build if the low part reaches $BFE0). If lwasm is missing: build it from lwtools-4.13-src.tar.gz (`make CC="gcc -fcommon"`, put lwasm/lwasm on the PATH).
- Tools: sim6809.py (**cycle-exact** per instruction since 2026-10-29: data-sheet counts, indexed extras, taken long branches, PSH/PUL per register, full RTI; old version kept as sim6809_old.py), simboot.py (headless boot: `--png` screen, `--reset-at T`, `--keys "T:text{ENTER}{LEFT}{S-ZERO}{H90:b}"`, `--stick "T:X,Y"` right joystick 0-63, `--click T` press the button for 6 frames, `--joy-at T` hold button, `--poke "T:D4=00,22,05"` write memory (e.g. place the pointer: mouseXPos $D4-$D5, mouseYPos $D6), `--dump D4-EA` memory, **`--profile T0-T1`** cycles per Kernal label and per source file from build/coco2/kernal.lst, **`--time LABEL`** (repeatable) cycles of every call from entry to return), d64.py, rbf.py, decb.py, fontcat.py, gblist.py, gw2txt.py, mkjt.py, mkbsw.py, fontsheet.py, mkptr.py, kcheck.py.
- Simulator timing (cycle-exact): the Kernal starts at about 3.9 s of simulated time; schedule input after 6.5 s. The simulated right joystick drifts the pointer to about (130,100): poke the pointer just before each click. Debug tip: compare front and back screens with `--dump 0400-33FF` (back = front + $1800) to find mirroring bugs.
- Deliver each build with the XRoar launchers (tools/launch/run-tiger.sh and .bat, copied next to geos.dsk; right joystick = kjoy0 keyboard joystick by default, JOY=joy0/mjoy0 to change). The user is on Linux (KDE); VICE (x64) is also installed on the user's computer.
- API reference: ~/refs/geos2/gp/jumptable.txt (157 entries), memorymap.txt, gp/src/geosConstants.txt, geosMacros.txt; ~/refs/geodocs/geotech.txt (call specs). GEOS 2.0 source: ~/ext/geos/kernal (mainloop/, mouse/, process/, menu/, icon/, dlgbox/, conio/ ...).

## Scope and display rules (the user)
- Implement the GEOS API only; anything that reaches C64/C128 hardware directly is out of scope for now.
- Yardstick: if a program can't run on GEOS 128, don't expect it to run on any TIGER version.
- **Reference system: GEOS 128 2.0 (decided by the user, 2026-10-31).** Check GEOS 128's behaviour, source (the bsw128 parts of ~/ext/geos, e.g. softsprites.s for the software pointer) and manuals first. Reasons: it is a superset of C64 GEOS (same jump table, extra calls), and its 80-column mode has the CoCo's situation (no sprites, plain bitmap, software pointer and cursor, 640-wide coordinate doubling, banked memory). Exception: software that exists only for the C64 (much of the C64 GEOS catalogue, e.g. geoCalc, geoFile, geoPublish) is checked against C64 GEOS, which also stays the floor for Level 1's 64K budget. Level 2 mirrors GEOS 128 fully; Level 1 is GEOS 128 minus banking and 80 columns, organised the GEOS 128 way. The CoCo's advantage: screen memory is directly addressable (one STA per byte, page flipping), against the VDC's register round trip per byte.
- Headless VICE (x64sc, x128) built from the GitHub mirror (2026-10-31; ~/ext/vice, packed as vice-headless-build.tar.gz): boots the user's GEOS64.D64 and GEOS128.D64 (40 and 80 columns) for benchmarks; `-warp -limitcycles N -exitscreenshot F` (x128: `-80col`, `-exitscreenshotvicii`).
- geoBASIC sprites/sound later: stage 1 dormant stubs, stage 2 light software version; Speech/Sound Pak and FPGA hardware as optional back ends.
- Level 1 display: **black-and-white PMODE 4 is the default**; artifact colour is an option (orange/blue phase preferred; planned one-pixel-shift setting).
- **The pointer has priority over everything under it, like a hardware sprite**, unless an app hides it on purpose (MouseOff).
- **Open dialogs and submenus have priority over drawing underneath them**: drawing that crosses them goes to the back screen. Tiny remaining bleed-through accepted.
- The user likes how the graphics look ("more pronounced than the original GEOS", praise); menus and dialogs already feel faster than C64 GEOS (user). Optional double-speed POKE 65495 as a Preferences option later (careful with disk timing).

## Memory layout (Level 1)
- Kernal image loaded from $9800 in two parts around the $BFE0-$BFFF bus hole: low part $9800 up to kernal_lo_end (< $BFE0), $FF padding over the hole, high part from $C000 (kernal_hi) to kernal_end (< $FF00). Boot loader checksum and mkdsk.py skip the hole. Now: low ends $B3F5 (3.0K free), high ends $D7A9 (10.1K free); 64 of 108 sectors.
- Low part: jump table, start-up, hw, kbd, text console, graph, font code, mouse, 8x8 console font. High part: BSW 8 data, graph2, mainloop, menu, icon, dlgbox, getstr, test app. New modules go in the high part. Both parts are RAM: variables can live in the code as fcb/fdb/zmb (g_fd/g_fs in graph.asm, dialog and GetString state); hi_init (getstr.asm) resets the high-part ones at every start. The Phase 1 console and 8x8 font (about 1.5K of the low part) can go once the deskTop replaces the test screen.
- Direct page: $70-$7F off limits ($71-$73 = Color BASIC's soft-reset hook). Kernal variables $40-$6F, $80-$AB, $B0-$D3, $D4-$FF. Recently taken: $47 g_d0, $6F g_d1, $4C kb_any, $4D-$4E t_fp, $4F t_nb, $FC t_gw, $FD-$FF t_gm. Direct page is now essentially full.
- $0130-$027F cleared at every start (k_start), extended addressing only: $0130 stamp test box; $0136-$0142 protected rectangle; $0144-$0147 GraphicsString pen; $0160-$016F GEOS vectors (appMain, mouseVector, keyVector, inputVector, mouseFaultVec, otherPressVec, StringFaultVec, keyData, NumTimers); $0170-$018F OV_BUF; $0190-$01CB menu state; $01CC-$01D3 icon state (iconTab, dblClickCount, iconSelFlag); $01D4-$01DF PutChar/driver state (t_rend, t_k, t_o = t_shj, ov_e0/ov_e1, t_net, t_cc = g_dcc, t_fl) - full; $01E0-$01F3 M_SAVE; PROC_TAB $0200-$027F (16 processes). Stack $0280-$03FF. Screen $0400, back screen $1C00, free pool $3400-$97FF.

## Conventions in the code
- Pseudo-registers r0-r15 at $00-$1F, a0-a15 at $20-$3F (include/geosregs.inc): word rN at 2N, high byte first; rNH = 2N, rNL = 2N+1.
- Inline data after a JSR, GraphicsString streams, process tables, menu structures, icon tables and dialog tables are in 6809 byte order (words high byte first), like all memory on TIGER. Open question: PutChar's GOTOX/GOTOXY read the word low byte first (as in C64 strings); decide when geoWrite text comes in.
- Kernal calls take GEOS inputs; GEOS pixel polarity (1 = black); screen bytes inverted only when stored.
- Kernal calls may change A, B, X, Y; they keep U and their input registers. DrawPoint/DrawLine honour the N flag: callers must clear N.
- **Every drawing call starts with g_setbuf** (BitmapUp was missing it until 2026-10-29: icons drawn after a front-only call were not mirrored to the back screen).
- **Screen writes, row by row:** set g_span/g_spn (the bytes about to be written) BEFORE m_rb (B = row), write, m_re. m_rb uses the span to cut protected-box work to the bytes actually touched (skips it when they miss the box); m_re mirrors the span to the back screen and clears g_spn. Sites that only know the span later still work (g_spn = 0 means the whole protected width). One-row routines call m_row (B = row) at entry.
- **Direct chunks (speed):** g_rowdrv runs a row routine over r2L..r2H in chunks of up to 16 rows; g_dirchk holds IRQs and checks the chunk against the pointer's rows and the protected box's rows (chunks are cut at their edges); clear chunks are written directly (no m_rb/m_re, mirroring done by the driver), blocked rows go through the per-row routine. Used by Rectangle, InvertRectangle, VerticalLine, RecoverRectangle, ImprintRectangle. PutChar does the same per character (fast path: no italic/outline; shift ladders, (screen OR mask) EOR ink writes). IRQs are never held longer than one chunk or character.
- ov_set/ov_clear for the protected rectangle (one at a time: the open dialog or the topmost submenu; menu drawing clears it while it draws; ic_click, GetString and the prompt clear it while drawing inside an open dialog).
- MainLoop: mouse button change -> mouseVector (ml_click: on a press, menus first (mn_click), then icons (ic_click), else otherPressVec; releases go to otherPressVec); mn_fault each pass; key -> keyData, keyVector; ExecuteProcesses; sl_run (Sleep wake-ups); pr_tick (prompt blink); appMain. IRQ: kb_scan (quick all-columns check when no key is or was down), m_irq, p_tick, ic_tick, sl_tick.
- New Kernal routines are named k_<GEOS name> (k_i_Rectangle for i_Rectangle); mkjt.py links them into the jump table. Labels unique across modules (gs_* is taken by GraphicsString in graph2.asm too); watch short-branch range errors (use lbsr/lbeq; labelled lines too). Size checks go in kcheck.py.
- 6809 gotchas met: CLR/CLRA clears the carry (use LDA #0); LDD clobbers A (don't count loops in A around LDD); `b,x` is a signed offset (use ABX for buffer indexes).

## Phase 2 progress
1-7. DONE and confirmed in XRoar: bus hole, jump table, drawing core, text with BSW 8, pointer (halo, row priority), keyboard (lowercase, caps lock, repeat), back screen, protected rectangle, Kernal split, inline calls, GraphicsString, TestPoint.
8. DONE and confirmed in XRoar: MainLoop, processes, IsMseInRegion; menus ("faster than C64 GEOS"); icons (DoIcons, flash per iconSelFlag, r0L = icon, r0H = $FF on double click), incl. the fix for icon flashes under a protected box (ov_under).
9. DONE and confirmed in XRoar (also in artifact colour): DoDlgBox / RstrFrmDialogue (kernal/dlgbox.asm, buttons in kernal/dbicons.inc generated from BSW 8, 48x16). Type byte: DEF_DB_POS ($80) = default box x 32-223, y 32-127, else fcb top,bot fdb left,right; low 5 bits = shadow pattern. Commands: OK..DISK (fcb col,row), DBTXTSTR, DBVARSTR, DBGETSTRING, DBSYSOPV, DBGRPHSTR, DBOPVEC, DBUSRICON, DB_USR_ROUTINE; DBGETFILES parsed but skipped. Saves vectors, NumTimers (processes stop), mouseOn, iconTab, dispBufferOn, pattern, font state, iconSelFlag; draws front only; ov_set over box+shadow; nested MainLoop; returns r0L = sysDBData via saved stack. Up to 8 dialog icons. Shadow drawn as two strips (right, below) only.
   Test app: geos > about TIGER (OK dialog), file > yes/no dialog (Yes/No/Cancel), double-click the disk icon (own position, grey shadow, Open/Disk/Cancel + DBSYSOPV); the result number is typed in the console (> = DBSYSOPV). Click on empty space still toggles the old stamp box; file > close stamp.
10. DONE and confirmed in XRoar: kernal/getstr.asm. GetString (r1H = top of the text, as GEOS; keyVector = RETURN routine, called with B = length and keyVector cleared; BACKSPACE = left arrow; buffer kept zero-terminated after every key; full line -> StringFaultVec). Text prompt = software XOR bar (InitTextPrompt, PromptOn/PromptOff, blinks every 30 frames from MainLoop). GetNextChar. Sleep (8 slots). DBGETSTRING in dialogs. 55/157 calls.
   Test app: file > name dialog, file > sleep test.
11. DONE and confirmed in XRoar: italic and outline; real widths as GEOS GetRealSize (bold +1, outline +2); glyph bits are masked before bold (no neighbour leak). Dialog shadow 3 px ("looks great", user).
12. DONE in simulator 2026-10-29: speed pass, measured cycle-exact (same screens pixel for pixel). Submenu open 297 -> 95 ms; menu bar redraw 153 -> 53 ms; About dialog open about 530 -> 360 ms, close 112 -> 63 ms; text about 5,500 -> 2,600 cycles per character; idle keyboard scan about 1,000 -> 50 cycles per frame; drawing under an open submenu/dialog no longer copies the whole protected width per row. Also fixed: BitmapUp now mirrors to the back screen (the disk icon was missing from the back screen, so it came back damaged after a dialog closed over it).
   Remaining big costs: PutChar per-row and per-character overhead (text is about half of a dialog's open time), Rectangle/FrameRectangle per-row driver overhead. Ideas: specialise plain-text rows further, stack-blast (PSHU) fills, a FrameRectangle that draws its verticals in one pass.
13. NEXT: user's choice: more speed, or start on deskTop-shaped work (file system calls, DBGETFILES).

## Wanted when time permits (the user; not required)
- **Benchmark against real C64 GEOS**: time the same operations (PutString of a set text, Rectangle/FrameRectangle of the same box, a menu and a submenu, DoDlgBox with the same table, RecoverRectangle) on C64 GEOS and on TIGER, in milliseconds. VICE (x64) is installed on the user's computer, so the main measurement runs there:
  - A small C64 GEOS benchmark application ("GEOBENCH", built with cc65's geos-cbm target from ~/ext/cc65; cc65 needs building first) that times each call with the CIA timer (exact cycle counts, badline stalls included) and shows the results on screen. The user boots their own GEOS 2.0 disk in x64 and runs it from a second .d64. Delivered with a launcher script like run-tiger.sh.
  - The same test sequence built into TIGER (same calls, same text and boxes), timed with a free-running count (or the simulator's --time) and shown the same way.
  - Cross-check: run C64 GEOS's own Kernal (built from ~/ext/geos) in a cycle-exact 6502 simulator for the same calls.
  - Report side by side, raw ms and per character / per pixel (C64 is 320 wide at 1.023 MHz, TIGER Level 1 is 256 wide at 0.895 MHz).

## Agreed for menus and dialogs (the user's suggestion)
- The full back screen stays (GEOS API). When an app gives up the back screen (as C64 GEOS allowed), TIGER's menus and dialogs switch to a small save-under of just the area they cover, and the app gets the 6K.

## Redesigned UI notes (TIGER's own look; for the mockups and the design pass)
- Order of work (the user): finish the underlying framework, implement the mockups, then a "dial it in" pass for better user flow while keeping the GEOS look. Collect UI tweaks here until then.
- Dialog shadow: GEOS's 8 px was a bit excessive (acceptable in its day); TIGER uses a smaller one, about 2-3 px, also for faster redraws (user's suggestion). The Kernal has it at 3 px now (DB_SHADOW in dlgbox.asm, one constant); settle the final value in the dial-in pass.

## Preferences to build later (agreed with the user)
- Pointer shape: Classic (default), Modern A, Modern B. Pointer style: halo (default) | inverting (XOR).
- Key repeat delay/rate, pointer min/accel/max speed, colour fringe phase, caps lock default, possibly CPU double speed.

## Later (final stretch)
- Tiger-print wallpaper for every video mode, deskTop background only; wallpaper is welcome (GDOS64's aesthetic was the problem); crisp GEOS-style stripes and dither; mock up bold and quiet styles for CoCo 2 B&W, CoCo 2 artifact colour, CoCo 3 320x16, CoCo 3 640x4. On-by-default is the user's choice after the mockups.
- Extra tracks (e.g. 37 tracks) and a drive head "hammer" test.

## Mockups (design canvas)
- CoCo2-2line board approved. Still to bring the CoCo 3 boards in line (printer bottom left, two-line labels, drives A-D). Show the smaller dialog shadow on the boards.

## Rules to keep
- Memory: 6809 high-byte-first; files on disk low-byte-first.
- VSYNC window on CoCo 1/2: about 4,000 cycles after the field-sync interrupt.
- Each step ends with something testable; the user tests in XRoar (launchers) and MAME.
