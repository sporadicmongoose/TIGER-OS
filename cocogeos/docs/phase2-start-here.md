# TIGER Phase 2: start here

Short brief for the coding. The long notes (coco-geos-progress.md) are reference only; don't load them whole.

## State
- Source tree /home/claude/cocogeos (LWTOOLS; `make` builds build/coco2/geos.dsk; tools/kcheck.py prints both Kernal parts and fails the build if the low part reaches $BFE0). If lwasm is missing: build it from lwtools-4.13-src.tar.gz (`make CC="gcc -fcommon"`, put lwasm/lwasm on the PATH).
- Tools: sim6809.py (**cycle-exact** per instruction since 2026-10-29: data-sheet counts, indexed extras, taken long branches, PSH/PUL per register, full RTI; old version kept as sim6809_old.py), simboot.py (headless boot: `--png` screen, `--reset-at T`, `--keys "T:text{ENTER}{LEFT}{S-ZERO}{H90:b}"`, `--stick "T:X,Y"` right joystick 0-63, `--click T` press the button for 6 frames, `--joy-at T` hold button, `--poke "T:D4=00,22,05"` write memory (e.g. place the pointer: mouseXPos $D4-$D5, mouseYPos $D6), `--dump D4-EA` memory, **`--profile T0-T1`** cycles per Kernal label and per source file from build/coco2/kernal.lst, **`--time LABEL`** (repeatable) cycles of every call from entry to return), d64.py, rbf.py, decb.py, fontcat.py, gblist.py, gw2txt.py, mkjt.py, mkbsw.py, fontsheet.py, mkptr.py, kcheck.py, **wd1793.py** (the floppy controller: DSKREG $FF40 and the WD1793 at $FF48-$FF4B, with the HALT line, the 28-cycle double-density byte rate, rotational latency and Lost Data; simboot flags `--fdc-trace`, `--write-protect`, `--disk-out OUT.DSK`, `--fdc-nmi`). Tests: test_sim6809.py, test_util.py, test_fdc.py (+ test_fdc.asm), test_disk.py, all from `make test`.
- Simulator timing (cycle-exact): the Kernal starts at about 3.9 s of simulated time; **the deskTop is ready at about 11 s; schedule clicks after 11.5 s** (no calibration dialog since 2026-11-01; the deskTop module loads from disk at start-up, about 1 s). After a reset allow about 5 s before keys register again. Measured 2026-10-30; re-measure when start-up changes, because a test that types too early still passes while asserting nothing. The simulated right joystick drifts the pointer to about (130,100): poke the pointer just before each click. Debug tip: compare front and back screens with `--dump 0400-33FF` (back = front + $1800) to find mirroring bugs.
- Deliver each build as geos.dsk only: the user has the XRoar launchers saved (2026-10-31; tools/launch/run-tiger.sh and .bat, copied next to geos.dsk; right joystick = kjoy0 keyboard joystick by default, JOY=joy0/mjoy0 to change). The user is on Linux (KDE); VICE (x64) is also installed on the user's computer.
- API reference: ~/refs/geos2/gp/jumptable.txt (157 entries), memorymap.txt, gp/src/geosConstants.txt, geosMacros.txt; ~/refs/geodocs/geotech.txt (call specs). GEOS 2.0 source: ~/ext/geos/kernal (mainloop/, mouse/, process/, menu/, icon/, dlgbox/, conio/ ...).

## Scope and display rules (the user)
- Implement the GEOS API only; anything that reaches C64/C128 hardware directly is out of scope for now.
- Yardstick: if a program can't run on GEOS 128, don't expect it to run on any TIGER version.
- **Reference system: GEOS 128 2.0 (decided by the user, 2026-10-31).** Check GEOS 128's behaviour, source (the bsw128 parts of refs/mist64_geos, e.g. softsprites.s for the software pointer) and manuals first. Reasons: it is a superset of C64 GEOS (same jump table, extra calls), and its 80-column mode has the CoCo's situation (no sprites, plain bitmap, software pointer and cursor, 640-wide coordinate doubling, banked memory). Exception: software that exists only for the C64 (much of the C64 GEOS catalogue, e.g. geoCalc, geoFile, geoPublish) is checked against C64 GEOS, which also stays the floor for Level 1's 64K budget. Level 2 mirrors GEOS 128 fully; Level 1 is GEOS 128 minus banking and 80 columns, organised the GEOS 128 way. The CoCo's advantage: screen memory is directly addressable (one STA per byte, page flipping), against the VDC's register round trip per byte.
- **Headless VICE in the cloud session (2026-10-31):** x64sc and x128 built from the VICE GitHub mirror (needs flex and xa, both built from GitHub; dos2unix stubbed), packed as vice-headless-build.tar.gz. Boots the user's GEOS64.D64 and GEOS128.D64 (40 and 80 columns) for the benchmark: `-warp -limitcycles N -exitscreenshot F` (x128: `-80col`, `-exitscreenshotvicii`). About 4 minutes of C64 time in 34 s.
- geoBASIC sprites/sound later: stage 1 dormant stubs, stage 2 light software version; Speech/Sound Pak and FPGA hardware as optional back ends.
- Level 1 display: **black-and-white PMODE 4 is the default**; artifact colour is an option (orange/blue phase preferred; planned one-pixel-shift setting).
- **The pointer has priority over everything under it, like a hardware sprite**, unless an app hides it on purpose (MouseOff).
- **Open dialogs and submenus have priority over drawing underneath them**: drawing that crosses them goes to the back screen. Tiny remaining bleed-through accepted.
- The user likes how the graphics look ("more pronounced than the original GEOS", praise); menus and dialogs already feel faster than C64 GEOS (user). Optional double-speed POKE 65495 as a Preferences option later (careful with disk timing).

## Memory layout (Level 1)
- Kernal image loaded from $9800 in two parts around the $BFE0-$BFFF bus hole: low part $9800 up to kernal_lo_end (< $BFE0), $FF padding over the hole, high part from $C000 (kernal_hi) to kernal_end (< $FF00). Boot loader checksum and mkdsk.py skip the hole. Now (2026-10-31, deskTop moved out): low ends $B7FE (2017 bytes free), high ends $EDC7 (4408 bytes free); 86 sectors. (The low part took 252 bytes on 2026-10-29 for the $A027 reset landing pad; see the progress notes.)
- Low part: jump table, start-up, hw, kbd, text console, graph, font code, mouse, 8x8 console font. High part: BSW 8 data, graph2, mainloop, menu, icon, dlgbox, getstr, test app. New modules go in the high part. Both parts are RAM: variables can live in the code as fcb/fdb/zmb (g_fd/g_fs in graph.asm, dialog and GetString state); hi_init (getstr.asm) resets the high-part ones at every start. The Phase 1 console and 8x8 font (about 1.5K of the low part) can go once the deskTop replaces the test screen.
- Direct page: $70-$7F off limits ($71-$73 = Color BASIC's soft-reset hook). Kernal variables $40-$6F, $80-$AB, $B0-$D3, $D4-$FF. Recently taken: $47 g_d0, $6F g_d1, $4C kb_any, $4D-$4E t_fp, $4F t_nb, $FC t_gw, $FD-$FF t_gm. Direct page is now essentially full.
- $0130-$027F cleared at every start (k_start), extended addressing only: $0130 stamp test box; $0136-$0142 protected rectangle; $0144-$0147 GraphicsString pen; $0160-$016F GEOS vectors (appMain, mouseVector, keyVector, inputVector, mouseFaultVec, otherPressVec, StringFaultVec, keyData, NumTimers); $0170-$018F OV_BUF; $0190-$01CB menu state; $01CC-$01D3 icon state (iconTab, dblClickCount, iconSelFlag); $01D4-$01DF PutChar/driver state (t_rend, t_k, t_o = t_shj, ov_e0/ov_e1, t_net, t_cc = g_dcc, t_fl) - full; $01E0-$01F3 M_SAVE; PROC_TAB $0200-$027F (16 processes); $0148 curDrive, $0149-$014C driveStatus (disk.asm; $014D-$015F still free). Stack $0280-$03FF. Screen $0400, back screen $1C00, free pool $3400-$97FF.

## Conventions in the code
- Pseudo-registers r0-r15 at $00-$1F, a0-a15 at $20-$3F (include/geosregs.inc): word rN at 2N, high byte first; rNH = 2N, rNL = 2N+1.
- Inline data after a JSR, GraphicsString streams, process tables, menu structures, icon tables and dialog tables are in 6809 byte order (words high byte first), like all memory on TIGER. Settled 2026-10-30 by the design document's "Word order: memory against files" rule: PutChar's GOTOX/GOTOXY words travel inside document text, so they stay low byte first. In-memory structures stay 6809 order.
- Kernal calls take GEOS inputs; GEOS pixel polarity (1 = black); screen bytes inverted only when stored.
- Kernal calls may change A, B, X, Y; they keep U and their input registers. DrawPoint/DrawLine honour the N flag: callers must clear N.
- **Every drawing call starts with g_setbuf** (BitmapUp was missing it until 2026-10-29: icons drawn after a front-only call were not mirrored to the back screen).
- **Screen writes, row by row:** set g_span/g_spn (the bytes about to be written) BEFORE m_rb (B = row), write, m_re. m_rb uses the span to cut protected-box work to the bytes actually touched (skips it when they miss the box); m_re mirrors the span to the back screen and clears g_spn. Sites that only know the span later still work (g_spn = 0 means the whole protected width). One-row routines call m_row (B = row) at entry.
- **Direct chunks (speed):** g_rowdrv runs a row routine over r2L..r2H in chunks of up to 16 rows; g_dirchk holds IRQs and checks the chunk against the pointer's rows and the protected box's rows (chunks are cut at their edges); clear chunks are written directly (no m_rb/m_re, mirroring done by the driver), blocked rows go through the per-row routine. Used by Rectangle, InvertRectangle, VerticalLine, RecoverRectangle, ImprintRectangle. PutChar does the same per character (fast path: no italic/outline; shift ladders, (screen OR mask) EOR ink writes). IRQs are never held longer than one chunk or character.
- ov_set/ov_clear for the protected rectangle (one at a time: the open dialog or the topmost submenu; menu drawing clears it while it draws; ic_click, GetString and the prompt clear it while drawing inside an open dialog).
- MainLoop: mouse button change -> mouseVector (ml_click: on a press, menus first (mn_click), then icons (ic_click), else otherPressVec; releases go to otherPressVec); mn_fault each pass; key -> keyData, keyVector; ExecuteProcesses; sl_run (Sleep wake-ups); pr_tick (prompt blink); appMain. IRQ: kb_scan (quick all-columns check when no key is or was down), m_irq, p_tick, ic_tick, sl_tick.
- New Kernal routines are named k_<GEOS name> (k_i_Rectangle for i_Rectangle); mkjt.py links them into the jump table. Labels unique across modules (gs_* is taken by GraphicsString in graph2.asm too); watch short-branch range errors (use lbsr/lbeq; labelled lines too). Size checks go in kcheck.py.
- 6809 gotchas met: CLR/CLRA clears the carry (use LDA #0); LDD clobbers A - this has now bitten twice, most recently a routine that set A to its return value and then did LDD on the line after (don't hold anything in A across LDD, and load a return value LAST); TFR X,D clobbers B the same way; `b,x` is a signed offset (use ABX for buffer indexes); and offsets into PSHS'd state are a repeat source of bugs (mm_rel decremented the wrong pushed byte, md_is_type compared a value with its own pushed copy) - keep working state in a named variable instead of reaching for `,s`.

## Phase 2 progress
1-7. DONE and confirmed in XRoar: bus hole, jump table, drawing core, text with BSW 8, pointer (halo, row priority), keyboard (lowercase, caps lock, repeat), back screen, protected rectangle, Kernal split, inline calls, GraphicsString, TestPoint.
8. DONE and confirmed in XRoar: MainLoop, processes, IsMseInRegion; menus ("faster than C64 GEOS"); icons (DoIcons, flash per iconSelFlag, r0L = icon, r0H = $FF on double click), incl. the fix for icon flashes under a protected box (ov_under).
9. DONE and confirmed in XRoar (also in artifact colour): DoDlgBox / RstrFrmDialogue (kernal/dlgbox.asm, buttons in kernal/dbicons.inc generated from BSW 8, 48x16). Type byte: DEF_DB_POS ($80) = default box x 32-223, y 32-127, else fcb top,bot fdb left,right; low 5 bits = shadow pattern. Commands: OK..DISK (fcb col,row), DBTXTSTR, DBVARSTR, DBGETSTRING, DBSYSOPV, DBGRPHSTR, DBOPVEC, DBUSRICON, DB_USR_ROUTINE; DBGETFILES parsed but skipped. Saves vectors, NumTimers (processes stop), mouseOn, iconTab, dispBufferOn, pattern, font state, iconSelFlag; draws front only; ov_set over box+shadow; nested MainLoop; returns r0L = sysDBData via saved stack. Up to 8 dialog icons. Shadow drawn as two strips (right, below) only.
   Test app: geos > about TIGER (OK dialog), file > yes/no dialog (Yes/No/Cancel), double-click the disk icon (own position, grey shadow, Open/Disk/Cancel + DBSYSOPV); the result number is typed in the console (> = DBSYSOPV). Click on empty space still toggles the old stamp box; file > close stamp.
10. DONE and confirmed in XRoar: kernal/getstr.asm. GetString (r1H = top of the text, as GEOS; keyVector = RETURN routine, called with B = length and keyVector cleared; BACKSPACE = left arrow; buffer kept zero-terminated after every key; full line -> StringFaultVec). Text prompt = software XOR bar (InitTextPrompt, PromptOn/PromptOff, blinks every 30 frames from MainLoop). GetNextChar. Sleep (8 slots). DBGETSTRING in dialogs. 55/157 calls.
   Test app: file > name dialog, file > sleep test.
11. DONE and confirmed in XRoar: italic and outline; real widths as GEOS GetRealSize (bold +1, outline +2); glyph bits are masked before bold (no neighbour leak). Dialog shadow 3 px ("looks great", user).
12. DONE in simulator 2026-10-29: speed pass, measured cycle-exact (same screens pixel for pixel). Submenu open 297 -> 95 ms; menu bar redraw 153 -> 53 ms; About dialog open about 530 -> 360 ms, close 112 -> 63 ms; text about 5,500 -> 2,600 cycles per character; idle keyboard scan about 1,000 -> 50 cycles per frame; drawing under an open submenu/dialog no longer copies the whole protected width per row. Also fixed: BitmapUp now mirrors to the back screen (the disk icon was missing from the back screen, so it came back damaged after a dialog closed over it).
   Also in that pass (from the step 12 write-up): fills and copies now move 4 bytes at a time, and the dialog shadow draws only its visible strips rather than a full rectangle behind the box. Headline: menus about 3x faster, dialogs about 1.5x.
   Remaining big costs: PutChar per-row and per-character overhead (text is about half of a dialog's open time), Rectangle/FrameRectangle per-row driver overhead. Ideas: specialise plain-text rows further, stack-blast (PSHU) fills, a FrameRectangle that draws its verticals in one pass. The step 12 write-up estimates a second text pass is worth another 20-30%.
13. DONE 2026-10-29 (maintenance, before the next feature step): $A027 reset landing pad placed and guarded in kcheck.py; `make test` repaired - it died on the obsolete Phase 0 boottest.asm (which still referenced the VEC_* equates deleted when Phase 0 disproved RAM vectors at $BFF2), and its input was scheduled at 1.0 s, before the cycle-exact Kernal starts at ~3.9 s, so keys were silently dropped. Input now at 6.5 s+; all three checks assert; `make test` exits 0.
14. DONE in simulator 2026-10-29: kernal/util.asm (high part, 206 bytes) - the GEOS memory and string utility calls the
    file-system work needs: MoveData (overlap-safe, back to front when the destination is above the source), i_MoveData,
    FillRam, i_FillRam, ClearRam, InitRam, CopyString, CopyFString, CmpString, CmpFString. 55 -> 65 of 157 calls.
    Specs from geotech.txt 1-102..1-110; note the reference gives C64 zero-page addresses for r0-r2, which do not apply
    (r0 is at $00 here) - only the register names carry over. Inputs preserved per the house rule: r0/r1/r2 for the
    memory calls, X and Y (and the direct-page pointers they address) for the string calls; Cmp* return the Z flag and
    the closing PULS omits CC so the flag survives. Internal labels use ut* prefixes (fr_loop and md_* were taken).
    tools/test_util.py calls each one through its real jump-table entry and checks 20 cases, the overlap/ripple case and
    the zero-length and pointer-preservation cases among them; it runs from `make test`. Not yet confirmed in XRoar.
15. DONE 2026-10-29 (scouting). The user chose the file system calls. What the scouting found:
    - **Format is RBF, not Commodore.** Settled by the user 2026-10-28 (progress notes, "File system: OS-9 RBF underneath,
      GEOS on top"). The design document still says "native Commodore-style file system" and is stale; the progress notes
      already list rewriting it as an open item. GEOS apps keep asking for track and sector and the Kernal translates to RBF
      logical sector numbers, so the GEOS API is unchanged.
    - **The Kernal has no disk code at all.** The only DSKCON use in the tree is boot/boot.asm. The boot loader borrows Disk
      BASIC's ROM DSKCON while the ROM is still mapped, copying each sector into place with the SAM only briefly in all-RAM
      mode, then switches to all-RAM mode for good and jumps to the Kernal. From that point the ROM is gone, so DSKCON is
      unavailable and the Kernal needs its own WD1793 driver (DSKREG $FF40, FDC_CMD/TRK/SEC/DAT $FF48-$FF4B, already
      equated in include/hw.inc). This is the roadmap's Phase 3 "floppy driver (simple first)".
    - **The simulator cannot test such a driver yet.** tools/simboot.py imitates Disk BASIC's DSKCON at $C100 and only in map
      type 0, read-only (operation 2). It models the PIAs at $FF00-$FF3F; $FF40 and above fall through io_read/io_write to a
      plain dict that returns $FF, so DSKREG and the WD1793 registers do not exist for it.
    - **Therefore the first piece of work was simulator support, not Kernal code** - step 16 - so the driver can be
      written and tested headless, which is how every Phase 2 step was done.
    - Order after that: floppy driver -> RBF layer (sector 0 descriptor, allocation bitmap, directory, segment lists) -> the
      GEOS file calls. tools/rbf.py already exists on the PC side and mkdsk.py currently makes an RS-DOS disk with the Kernal
      at fixed sectors from track 28, which is Phase 1 scaffolding, not a file system.
16. DONE in simulator 2026-10-29: **the simulator can now test a floppy driver.** tools/wd1793.py models DSKREG ($FF40:
    drive select, motor, write precomp, density, HALT enable; write only, so a read gives $FF) and the WD1793 at
    $FF48-$FF4B: Restore, Seek, Step/In/Out with and without the track-register update, Read Sector, Write Sector (single
    and multiple), Read Address, Force Interrupt; the track, sector and data registers; Type I and Type II status; DRQ,
    INTRQ, Busy, Not Ready, Write Protect, Record Not Found, Lost Data. Writes go into the image (simboot `--disk-out`
    saves it). simboot routes $FF40-$FF4B to it instead of letting them fall through to the PIA dict, and `clr DSKREG`
    in hw_init costs nothing (the controller is only armed while DSKREG bit 7 is set, so an ordinary run is as fast as
    before: 4.2 s against a 4.4 s baseline for the 11 s typing test).
    - **Timing is modelled, because the driver's design depends on it.** A CoCo disk is double density, so 250 kbit/s:
      a byte every 32 us = **28 cycles** at 0.895 MHz. `LDA FDC_DAT / STA ,X+` is 11 of them, a DRQ poll about 10 more
      and a loop counter about 8. Rotational latency comes from the sector's position on the track (200 ms a turn,
      9943 cycles a sector slot), step rate from the command's rate bits, head settle from the E flag.
    - **The HALT line is real here.** sim6809 gained `cpu.halt_check` (checked before interrupts, as HALT is: NMI stays
      latched, IRQ/FIRQ are not answered) and the controller asserts it while a Type II command is Busy with no byte
      ready, so the transfer loop is paced by the drive. A host that misses a byte deadline gets the byte skipped and
      Lost Data set, exactly as the chip does - **so a driver that cannot keep up fails here the way it would fail on
      the machine.** Busy stands for the two byte times the CRC takes, which stops a HALT-paced loop running off the
      end of its buffer.
    - **Open hardware question, deliberately not guessed at.** RS-DOS ends its transfer from NMI, which the controller
      raises from INTRQ. That is off by default (`nmi_on_intrq`, simboot `--fdc-nmi`): which DSKREG bit arms it differs
      between controllers, and at the end of a record HALT releases and INTRQ asserts in the same instant, so whether
      the loop gets to store the byte it is holding before NMI is taken is a detail the model cannot settle (it resolves
      it as NMI first, losing that byte). **A driver that pairs HALT with a counted loop and then polls Busy needs none
      of that and is correct either way** - that is what tools/test_fdc.asm does and what the Kernal driver should do
      first. Check the NMI-terminated loop against MAME or the real machine before relying on it.
    - Not modelled: CRC errors, deleted data address marks, Read/Write Track, side select (the disks are single sided),
      Record Not Found at the end of a Read Multiple that runs off the track (it stops cleanly on the last sector here),
      and the controller's NMI latch beyond the gating above.
    - Tests (`make test`, exits 0): tools/test_fdc.py drives the model register by register over a synthetic disk, then
      through simboot's own bus, then runs tools/test_fdc.asm (237 bytes of 6809, HALT paced and counted) over the built
      geos.dsk - reads track 34 sector 5 and checks every byte, repeats it with HALT off and checks Lost Data comes back,
      writes a pattern to track 20 sector 6 and reads it back, and asks for sector 30 to check Record Not Found. 42 checks.
17. DONE and **confirmed in XRoar** 2026-10-29 (in artifact colour; the console typed `4F532014` and the system kept running): **kernal/disk.asm, the Kernal's own floppy driver** (roadmap Phase 3, "floppy driver
    (simple first)"). 65 -> 76 of 157 calls: ReadBlock, WriteBlock, VerWriteBlock, GetBlock, PutBlock, NewDisk,
    EnterTurbo, ExitTurbo, PurgeTurbo, InitForIO, DoneWithIO. High part, 1.4K including the 256-byte diskBlkBuf;
    high part now ends $DD8E (8.5K free), low part unchanged.
    - **Track and sector are PHYSICAL at this level**: track 0-34, sector 1-18, the CoCo's own numbering, the way
      mkdsk.py and rbf.py count them. GEOS's C64 block numbering (track 1-35, sector 0-20, varying sectors per track)
      is deliberately NOT translated here - that belongs to the RBF layer above, which is the next step. An app calling
      ReadBlock itself is doing raw disk access, and on TIGER raw means the CoCo's geometry. **Decide nothing else about
      this without re-reading the header of kernal/disk.asm.**
    - Errors come back in X with the carry set, as k_unimpl does; carry clear and X = 0 on success. New equates in
      geosconst.inc. The controller's status maps to GEOS codes: Not Ready -> DEV_NOT_FOUND, Record Not Found ->
      HDR_NOT_THERE, CRC -> DAT_CHKSUM_ERR, Lost Data -> BYTE_DEC_ERR, Write Protect -> WR_PR_ON, Write Fault ->
      WR_VER_ERR; a bad track -> INV_TRACK, a bad sector -> DBLK_NOT_THERE.
    - **The transfer loop is counted, not NMI-terminated**, and paced by DSKREG bit 7 (HALT): 19 cycles of the 28 a byte
      takes at double density. IRQs are masked for the whole command - the loop's 9 spare cycles are nowhere near the
      60 Hz interrupt, and HALT does not help there because the CPU is *running* when the byte has to be taken. Counting
      instead of ending on NMI is what makes the driver correct whether or not the controller raises NMI from INTRQ
      (the unsettled hardware detail from step 16): INTRQ arrives two byte times after the last data byte, by which
      point that byte is in A and the loop is halted on the STA that stores it, and hw_init's NMI vector is a bare RTI
      which returns to exactly that STA. test_disk.py checks a read and a write with the controller's NMI armed.
    - **Known cost, accepted for "simple first":** HALT also holds the CPU through the head settle and up to a full
      revolution of rotational latency, so the machine stops for up to about 0.2 s a sector (0.8 s for the first one,
      with spin-up and a restore). RS-DOS behaves the same way. The improvement, when it is worth doing: poll the status
      for the first DRQ with interrupts still live and arm HALT only then, which gives the clock those ticks back.
    - Other shortcuts worth revisiting: the motor stops the moment DoneWithIO/ExitTurbo is called (a real driver keeps it
      spinning a second or two to avoid re-spinning), dk_spin is a counted delay rather than a timer, and dk_homed tracks
      only the current drive, so switching drives re-homes.
    - **FIXED 2026-10-29 after the user tested in XRoar: the machine froze on the first `view > read sector`.**
      dk_xfer armed DSKREG bit 7 three instructions before writing the command. The controller's HALT line is a plain
      gate - `HALT ENABLE and not DRQ and not INTRQ`, no term for whether a command is running - so the CPU stopped
      dead and could never reach the instruction that would have started the transfer; only reset (which clears DSKREG)
      recovered it. The simulator had modelled HALT as "only while a Type II command is Busy", a software-level
      abstraction rather than the gate, so it let the bug straight through. **Both are fixed: the driver writes the
      command first and arms HALT after it, and drops HALT before reading the status (that read clears INTRQ, which
      would arm the line again); tools/wd1793.py now uses the plain gate and deadlocks exactly as the hardware did.**
      Putting the old ordering back makes test_disk.py hang, which is the point. tools/test_fdc.asm had the same
      ordering and is fixed too, and test_fdc.py has five explicit checks of the rule.
      The lesson for the rest of Phase 3: **model the gate, not the intent** - where the simulator is more forgiving
      than the circuit, the simulator-first workflow stops being worth anything.
    - **Confirmed end to end in the simulator** (not only unit tests): the test app's new `view > read sector` reads the
      boot track's sector 1 through GetBlock and types the first four bytes in the console. Booting the real geos.dsk and
      clicking it gives `4F532014` - "OS" and the two bytes after it - and the app's buffer holds
      `4F 53 20 14 1C 01 00 46`, matching track 34 sector 1 byte for byte, with 0 lost-data events. tools/test_disk.py adds 42 checks through the real jump table, in `make test`.
18. DONE and **confirmed in XRoar** 2026-10-30 (`view > read sector` typed `4F53201D`, matching the RBF boot loader's `fcc "OS"` + `bra start`). **The user chose to move the boot loader onto RBF as part of this step**, so the boot
    loader finding and reading the Kernal by name is the proof the layer works.
    - **DONE: tools/mkrbf.py**, an RBF formatter. Builds a 35-track, 18-sector volume: identification sector, allocation
      bitmap, root directory FD and data, files added by name, a reserved boot track (34) with the boot image on it and
      DD.BT/DD.BSZ pointing at it. Verified by tools/rbf.py, which stays **read-only on purpose** so it is an independent
      check rather than the same code twice: it reads the sector 0 fields back, lists the root directory, and extracts
      KERNAL byte-identical to kernal.bin. Track 34 still begins "OS " so Disk BASIC's DOS command still boots it.
    - **Two conventions settled, both easy to get wrong silently.** `DD.MAP = ceil(DD.TOT / (8 * DD.BIT))` - every sector
      gets a bit, and bits past the end of the disk are set so nothing can be allocated into sectors that do not exist.
      (Evidence: a 40-track reference disk does exactly this; the one 35-track NitrOS-9 boot disk to hand rounds down and
      leaves six sectors uncovered, which is the outlier.) And **OS-9 names set bit 7 on the LAST character** - it is not
      a terminator, and the rest of the field is zero.
    - **DONE: boot/boot.asm now finds the Kernal by name on the file system.** 460 -> 766 bytes, in a 4608-byte track.
      It reads LSN 0 for DD.SPT and DD.DIR, the root directory's descriptor, that descriptor's first segment for the
      directory data, scans the directory for `KERNAL`, then follows that file's segment list into $9800. No fixed
      track or sector numbers remain. `rdlsn` turns an LSN into DSKCON's track and sector by repeated subtraction of
      DD.SPT (35 turns at worst); `lsn3` refuses an LSN that will not fit 16 bits rather than reading the wrong sector;
      `cmpnam` handles OS-9's bit-7-on-the-last-character names. The descriptor at offset 4 keeps only what the file
      system cannot say: **+4 count, +6 load, +8 entry, +10 checksum**. New failure messages: KERNAL NOT ON DISK,
      DISK TOO LARGE. The name is `f_name` in boot.asm and `KERNAL_NAME` in mkdsk.py - **one must match the other.**
    - **DONE: mkdsk.py builds an RBF volume** through mkrbf.py instead of an RS-DOS disk; the RS-DOS granule/FAT code
      is gone. Track 34 is reserved in the bitmap. FD.SIZ is the Kernal's real length, not the padded one, so an OS-9
      tool extracting KERNAL gets the Kernal.
    - **Verified:** the simulator boots the RBF disk to the test screen, and a trace of its DSKCON calls shows exactly
      the intended walk - LSN 0, then 2 (root FD), 3 (directory), 74 (KERNAL's descriptor), then 4-73 (its 70 data
      sectors): 74 reads, 4 of them metadata. tools/rbf.py, still read-only, reads the built disk and extracts KERNAL
      byte-identical to kernal.bin. `make test` exits 0. simboot needed no change, since its DSKCON reads any sector.
19. DONE 2026-10-30: **In-Kernal RBF volume layer and GEOS file system** (`cocogeos/kernal/rbf.asm`, `cocogeos/kernal/files.asm`, `cocogeos/docs/geos-on-rbf.md`).
    - **Now 123 of 157 GEOS calls implemented!** (33 new jump table vectors connected to native 6809 routines).
    - **Logical block mapping:** GEOS track/sector numbering maps to RBF LSN via `track = (LSN / 256) + 1`, `sector = LSN mod 256`, preserving GEOS track 0 = EOF/null sentinel and supporting up to 65,280 sectors (~16MB). Physical floppy translation: `phys_track = LSN / 18` (0..34), `phys_sector = (LSN % 18) + 1` (1..18).
    - **RBF layer (rbf.asm):** Implements `OpenDisk`, `GetDirHead`, `PutDirHead`, `GetPtrCurDkNm`, `ChkDkGEOS`, `SetGEOSDisk`, `CalcBlksFree`, `FindBAMBit`, `SetNextFree`, `FreeBlock`, `BlkAlloc`, `NxtBlkAlloc`, `SetDevice`, `ChangeDiskDevice`.
    - **GEOS file layer (files.asm):** Implements `FindFile`, `FindFTypes`, `GetFHdrInfo`, `ReadFile`, `WriteFile`, `SaveFile`, `DeleteFile`, `FastDelFile`, `FreeFile`, `RenameFile`, `OpenRecordFile`, `CloseRecordFile`, `NextRecord`, `PreviousRecord`, `PointRecord`, `DeleteRecord`, `InsertRecord`, `AppendRecord`, `ReadRecord`, `WriteRecord`, `UpdateRecordFile`, `GetFile`, `LdFile`, `LdApplic`, `LdDeskAcc`, `RstrAppl`, `StartAppl`, `EnterDeskTop`, `GetFreeDirBlk`, `BldGDirEntry`, `SetGDirEntry`, `FollowChain`, `ReadByte`.
    - **Comprehensive unit test suite (tools/test_files.py):** Integrated into `make test`. Exercises `OpenDisk`, `GetDirHead`, `CalcBlksFree`, `FindFile` (found & not found), `ReadFile`, `GetFHdrInfo`, `FindFTypes`, `OpenRecordFile`, `PointRecord`, `ReadRecord` across multiple records, `CloseRecordFile`, and error handling over real RBF floppy images with simulated WD1793 controller and 6809 CPU.
20. DONE 2026-10-30: **GEOS Math and Utility Routines** (`cocogeos/kernal/util.asm`, `font.asm`, `mouse.asm`, `tools/test_math.py`).
    - **Now 147 of 157 GEOS calls implemented!** (93.6% complete; 24 new jump table vectors connected to native 6809 implementations).
    - **Math routines:** `DShiftLeft` ($C15D), `BBMult` ($C160, native 6809 MUL with odd/even DP address support), `BMult` ($C163), `DMult` ($C166, 16x16 -> 32-bit multiply yielding lower 16 in (X) & r6 and upper 16 in r7), `Ddiv` ($C169, 16/16 unsigned division yielding quotient in (X) and remainder in r8), `DSdiv` ($C16C, signed 16/16 division), `Dabs` ($C16F), `Dnegate` ($C172), `Ddec` ($C175, sets Z flag on zero), `DShiftRight` ($C262, logical right shift).
    - **Utilities & Formatting:** `PutDecimal` ($C184, formatting flags bit 7 right/left justify, bit 6 leading zeroes suppression, bits 0-5 pixel field width), `GetRandom` ($C187, 16-bit Galois/linear-feedback PRNG at $014E), `GetSerialNumber` ($C196, returns $5347 in r0), `CRC` ($C20E, CCITT-16 polynomial $1021), `CallRoutine` ($C1D8, indirect jump via X, D, or r0), `DoInlineReturn` ($C2A4, skips inline parameter bytes), `SmallPutChar` ($C202), `GetRealSize` ($C1B1, returns width in Y/B, height in X, baseline in A), `ClearMouseMode` ($C19C, hides pointer and clears mouseOn).
    - **REU Stubs:** `StashRAM` ($C2C8), `FetchRAM` ($C2CB), `SwapRAM` ($C2CE), `VerifyRAM` ($C2D1), `DoRAMOp` ($C2D4).
    - **Unit test suite (`tools/test_math.py`):** 42 checks exercising all 24 routines under cycle-exact 6809 simulation with edge cases, integrated into `make test`.
21. DONE 2026-10-30: **Interactive File Picker Dialog (`DBGETFILES`)** (`cocogeos/kernal/dlgbox.asm`, `tools/mkrbf.py`, `tools/mkdsk.py`, `tools/test_files.py`, `kernal/gtest.asm`).
    - **`DBGETFILES` (command 16) full implementation:** Handles `fcb DBGETFILES, col, row` in dialog descriptors.
    - **Layout & Rendering:** 124x88 pixel outer box with black border, dividing line at `y2 - 16`, 5 visible filename rows in BSW 8 bold, and up/down scrolling arrow button when > 5 files.
    - **Interactive Selection & Scrolling:** Click hit-testing in `otherPressVec` (`dbgf_click`); row clicks update selection inversion and copy clean null-terminated name to `(r5)`; up/down arrows scroll list; double-click shortcut exits immediately with `r0L = OPEN` (5).
    - **Filesystem & Image Support:** `tools/mkrbf.py` pre-allocates directory sectors (`dir_sectors=2`), preventing directory growth from clobbering files; `tools/mkdsk.py` populates sample GEOS files (`GeoWrite`, `GeoPaint`, `TIGER Guide`, `Calc09`, `Terminal`, `SampleDoc`, `Notes`) onto `geos.dsk`.
    - **Menu Integration:** Hooked to menu item `file > open file...` in `gtest.asm`.
    - **Verification:** 8 new unit tests in `test_files.py` (100% pass) and headless boot simulator screenshot verification (`file_picker.png`).
22. DONE 2026-10-30: **Phase 1 test console removed from the low part** (the brief's planned reclamation, now that the deskTop
    has replaced the test screen). Dropped `kernal/text.asm` (490 bytes) and `font8.inc` (504) from the include list, cut the
    start-up status screen out of `scr_init` (it keeps only the white clear) and its strings, and pointed the TIGER-only
    `JT_CONOUT` slot at $9809 at an RTS so the fixed table keeps its shape. In `desktop.asm`, `app_key` now only stores
    `k_lastkey` - the automated tests read that from RAM at $6A, never from the display, so the echo was not needed - and
    `view > read sector` (`act_disk`) builds its hex into a buffer and shows it through `DoDlgBox`, the deskTop's own idiom,
    instead of printing to the console. Low part free: **654 -> 1658 bytes**; high part 693 -> 769. Pad still at $A027, all
    six test suites pass from clean, and typing no longer bleeds over the deskTop. Not yet confirmed in XRoar.
    Note: `kernal/gtest.asm` is now dead code - it is not in the include list, and `desktop.asm` defines its own `gtest` and
    `app_start`. It can be deleted whenever you want; nothing references it.
23. DONE 2026-10-30: **Kernal audit against the design document's five layers.** Method: each item in "Layers, bottom to
    top" and the boot sequence checked against kernal/*.asm. Present means a real implementation, not a stub.

    | Layer | Item | State |
    | --- | --- | --- |
    | 1 | interrupt handlers, SAM/PIA setup, 60 Hz timer | present (hw.asm, kernal.asm) |
    | 1 | Multi-Pak slot routine | **missing** |
    | 2 | video, keyboard, input, disk | present (graph/kbd/mouse/disk.asm) |
    | 2 | clock | **missing** - the deskTop clock is the literal string "12:00" |
    | 2 | beep | **missing** |
    | 2 | serial, printer, sound | missing, but the design schedules these as "later" |
    | 3 | page allocator | **missing** |
    | 3 | handles (lock/unlock) | **missing** |
    | 3 | swap layer | **missing** |
    | 3 | RAM cache | **missing** |
    | 3 | file system: RBF + GEOS layer, VLIR | present (disk/rbf/files.asm) |
    | 3 | disk cache | **missing** |
    | 3 | Commodore emulation partitions | **missing** |
    | 3 | RS-DOS import/export | **missing** - disk.asm only mentions RS-DOS in comments |
    | 3 | background task scheduler | **missing** |
    | 4 | graphics, text, fonts, menus, icons, dialogs, MainLoop, processes, pointer, desk accessories, panic | present |
    | 5 | jump table | present, 157/157 |

    Cross-cutting, from "Drivers" and "Boot sequence":
    - Drivers are assembled into the Kernal. There are no position-independent driver modules with OS-9-style
      headers, no driver loading at boot, and no Preferences app or preferences file, so boot steps 4, 5 and 6
      (hardware detection, reading preferences and loading the chosen drivers, the clock) do not happen. Step 3
      is partial: k_start sets up hardware but no page allocator.
    - The artifact phase test exists but runs from the deskTop (dt_boot_calibrate, called by app_start), where the
      design has the Kernal run it while loading, before the desktop appears.
    - Reset protection and Shut Down / ToBasic are present.

    **The shape of it:** layers 1, 2, 4 and 5 are largely built; layer 3 is where the hole is. Of its three core
    services, only the file system exists. The whole memory manager - allocator, handles, swap, RAM cache - and the
    background task scheduler are absent, so the 19K free pool at $3400-$7FFF is unmanaged: FREE_POOL is an equate
    no code reads, and LdApplic/StartAppl will load and jump to an application with nothing deciding where it goes.
    About 4.8K at $849B-$97FF belongs to neither the free pool nor any named buffer.
    Also: every full-system simulator run reports 0 sector writes. The write path has unit coverage in
    test_files.py (RenameFile, DeleteFile, FreeFile, CalcBlksFree after deletion) but has never run in the
    integrated system, because the deskTop only lists.

24. DONE 2026-10-31: **memory manager** (`kernal/memory.asm`, `tools/test_memory.py`, 389 bytes). The design document's layer-3
    page allocator and handles: a 256-page bitmap at $8500 (1 = in use, the same polarity as the RBF bitmap), first-fit
    allocation over the free pool, and mm_new/mm_lock/mm_unlock/mm_dispose so apps hold handles rather than addresses -
    which is what lets the swap layer move an unlocked block later. Nothing swaps yet, so locking returns where the block
    already is; the API has to exist first because everything above it is written against it. SYS_TABLES ($0130-$01FF) is
    reserved for these tables in the document but is full of GUI and GEOS state, so they sit at $8500 instead, in the
    region between the GEOS file buffers and the Kernal that belonged to nothing. 26 tests; they caught mm_rel freeing the
    whole pool, because TFR X,D clobbers the page count in B and the loop then decremented the wrong stack byte.

25. DONE 2026-10-31: **OS-9 module header** (`include/module.inc`, `kernal/module.asm`, `tools/test_module.py`). Coding
    rule 9's header, taken from NitrOS-9's own `refs/nitros9/os9.d` rather than reconstructed, so a TIGER module is a
    valid OS-9 module: sync $87CD, the nine-byte common header, M$Exec/M$Mem for program and driver modules, OS-9's type
    codes, and the $800FE3 CRC constant. TIGER's driver class and minimum-Kernal-version bytes go in the type-dependent
    area OS-9 leaves to the module. md_valid checks the sync marker and the header parity (nine bytes EOR to $FF) and
    returns size in D and the entry as an absolute address in Y; md_is_type matches a type nibble, ignoring the language
    nibble as OS-9 does. 12 tests; they caught md_is_type comparing the wanted type against its own pushed copy, so every
    module matched every query. Second stack-offset bug of the session after mm_rel - keep values somewhere stable rather
    than reaching for ,s.

    Tooling, same day: simboot's controller-halt warning only fires now when HALT is asserted with the chip IDLE, which
    is the case that freezes a real machine until reset. HALT with a command still Busy is simply how a sector transfer
    paces the CPU, so a run ending mid-transfer is not a fault - it had been false-alarming on every build whose Kernal
    grew enough to shift the disk timing, and the durations had been re-tuned twice to chase it. Verified both ways
    against the wd1793 model directly: idle and armed fires, busy and armed does not.

26. DONE 2026-10-31: **loader core** - `md_place` in `kernal/module.asm`. Takes a module image anywhere in memory, checks
    its header, asks the memory manager for enough whole pages, copies it there and reports back: A = handle, X = base,
    Y = entry as an address. Placing a PIC module is a copy and nothing else - no relocation, no load-time fixups
    (coding rule 8). The base is what the app will need to turn its menu and icon table offsets into addresses. On a bad
    header or a full pool it fails with carry set having allocated nothing. 11 more tests (23 in test_module.py).
    Three bugs the tests caught, all of which assembled cleanly: md_is_type compared the wanted type with its own pushed
    copy; md_place first returned the base in U, which the calling convention reserves for the app's data pointer and
    requires every routine to preserve, so the `puls u` destroyed the result (it now returns in X and never touches U);
    and md_place loaded the handle into A immediately before an LDD, which clobbers it.

27. NEXT, toward the goal the user set - **the OS can load and run an app of its own, a calculator being the test**:
    - a loader that reads a module, asks the allocator for its pages, places it, and hands the app its base;
    - the Kernal adding that base to the pointers in menu, icon and dialog tables (coding rule 8's other half - this is
      Kernal work, not app work, and it has to land before any app's tables can be offsets);
    - a small PIC app proving load, run and return through EnterDeskTop. Prove the chain on something tiny before
      converting the deskTop, whose 197 position-dependent references are the same work multiplied;
    - then the deskTop out of the Kernal as an ordinary app, which returns 5,396 bytes and lets FREE_POOL_END go back to
      $9800 with the GEOS buffers moving into the Kernal, as the document's memory budget has it.
    Settled along the way: the GEOS Programmer's Reference is the spec, with 6502-specific details substituted and 6809
    capabilities added but never a documented signature changed (design document, "Following the GEOS Programmer's
    Reference"). GUI work waits until an app runs.

28. DONE 2026-10-31 (cloud session): **offset-based tables and the first app** - the chain "load, run, return" works.
    - Coding rule 8's Kernal half: `appBase` (module.asm) is the running app's module base, 0 when none; `t_rel` adds it
      to a table pointer (0 stays 0), `t_unrel` pre-biases a Kernal address for tables the Kernal builds while an app runs.
      Relocated: menu item text and targets (submenu structures and action routines; DYN_SUB_MENU's returned r0 stays an
      address), icon pictures and routines, dialog DBTXTSTR / DBGRPHSTR / DBOPVEC / DBUSRICON (structure; its picture and
      routine stay offsets for DoIcons) / DB_USR_ROUTINE, and InitProcesses routines. DBVARSTR and DBGETSTRING registers
      hold addresses (the app computes them). The dialog's own system icons are stored pre-biased. Panic sets appBase = 0.
      InitProcesses now keeps U.
    - **LdApplic loads modules:** a file whose data starts with $87CD is read into pages from mm_new/mm_lock (wherever
      they are), checked with md_valid, and started at its entry with appBase = its first byte; any other file loads at
      its header address as before. EnterDeskTop disposes the app's pages (app_h) and clears appBase.
    - **apps/hello.asm**, TIGER's first app (142 bytes): PIC OS-9 program module at org 0, a dialog whose strings and user
      routine are offsets. Built by the Makefile (`$(BUILD)/%.mod`: lwasm, then **tools/mkmod.py**, which fills in the
      header parity and OS-9's 24-bit CRC; checked against real OS-9 Level 1 modules, which all give $800FE3). mkdsk
      `--app NAME=FILE` puts it on the disk as a GEOS application whose header has no load address.
    - Seen working in the simulator: deskTop > page > next page > double-click Hello: the dialog shows all three lines
      (the third only appears if the relocated routine ran), appBase = $3400 (first free-pool page), OK returns through
      EnterDeskTop (no "DESK TOP" file yet, so it warm-starts into the Kernal's deskTop) with appBase = 0 and the pages
      freed. test_files.py checks the load: module whole at appBase, a free-pool page, a handle held, PC at the entry.
    - Found and fixed on the way: **ReadFile** read partial last sectors straight to the destination whenever the LSN was
      below 256 (every LSN on a 35-track disk), writing up to 255 bytes past what was asked; **`rmb` emits nothing in raw
      output**, so the code after it loaded 9 bytes off and crashed (kcheck.py now compares the image size with the
      listing and fails the build on a gap - use zmb); the build takes 0.3 s with `--pragma=forwardrefmax` (was 4+ min).
    - Seen in the handoff build (both fixed in step 29): the selected label drawn at the wrong x; the opened icon
      coming back selected.
    - Simulator note: the deskTop's pointer follows the pokes at $D4-$D6 if a click follows within 0.05 s; --stick is
      "push to move" and drags whatever is under the pointer.

29. DONE 2026-10-31 (cloud session): **fixes from the user's XRoar test, then the deskTop out of the Kernal.**
    - XRoar fixes: GeoWrite (a GEOS-style test app made by mkdsk) called DoDlgBox/EnterDeskTop at their C64 addresses
      ($C256/$C22C, data on TIGER) and crashed with stripes on the screen: test apps now use geosapi.inc names.
      Closing a submenu no longer redraws the menu bar (156 -> 29 ms): DoPreviousMenu recovers the submenu, measures the
      parent's limits without drawing (mn_meas) and un-inverts its item; a submenu hanging from the bar shares its bottom
      row, which is redrawn; a submenu overlapping its parent still redraws it. The double-click time starts after the
      ~0.6 s selection redraw. Footer laid out by text width like the mockup ("1 / 2  13 files  [bar]  111K free"; one
      used/free split, the mockup's orange meant nothing - user). **PutDecimal** counted digits in B, which LDD/SUBD
      overwrite (printed ")/"); its digit buffer was in r4-r6, which PutChar uses: both fixed. The selected label landed
      on the next icon (r11 set before the selection box, which uses r11): fixed. Nothing is selected on deskTop entry.
    - **The deskTop is the module "DESK TOP"** (apps/desktop.asm + apps/desktop/desktop.asm, dialogs.asm, dticons.inc,
      5853 bytes). Made position-independent by tools/pic_convert.py (own data ,pcr; #label loads -> LEA; JSR/JMP to own
      code -> LBSR/LBRA; kept for the record) plus hand fixes. It uses only the public API: geosapi.inc, the new
      **geosvars.inc** (tools/mkvars.py: the public GEOS variables from kvars.inc - mouseXPos, currentMode, appMain,
      otherPressVec, sysDBData (moved to $0153) ... and TIGER's k_ticks, k_lastkey), memmap.inc, geosconst.inc (now with
      DBL_CLICK_TIME and DEF_DB_TOP/BOT/LEFT/RIGHT). Apps assemble without undefextern (APPFLAGS), so a name outside the
      API is an error.
    - **TIGER jump table** at TIGER_JT = GEOS_JT+$200 ($9A10, C64 $C300), from tools/tiger_jumptable.txt (append only):
      DupFile (r6 = file, r7 = copy name; was the deskTop's dt_duplicate_file), ArtPhase (A = 0/1 sets the artifact phase
      in the Kernal's patterns, $FF asks; $FF = not set since the Kernal loaded, so calibration runs once per power-on
      and survives warm resets and deskTop reloads). geos_jumptable.txt now has GEOS 128's 13 extra entries ($C2D7-$C2FB,
      names from mist64 jumptab.inc; unimplemented). CalcBlksFree returns the total in r3 (GEOS).
    - **Start-up and return:** k_start opens the boot disk and goes to EnterDeskTop, which GetFile's "DESK TOP"; if that
      fails it shows "Please insert the TIGER system disk", OpenDisk's and retries (GEOS behaviour). LdApplic keeps the
      running app (the deskTop) until a new module has loaded and checked out, so a failed load returns to it; a
      GEOS-style file at a fixed address disposes the running app first and on failure goes back to the deskTop.
    - Verified: simulator screenshots before/after identical except the footer (13 files, 111K) and page 2 (DESK TOP is
      listed, as in GEOS); GeoWrite and Hello run and return without a warm start; a warm reset brings the deskTop back
      without the calibration dialog; make test passes (DupFile and r3 checks added). Loading the deskTop takes 0.87 s.
    - **Kernal space now:** low part ends $B7FE (2017 bytes free), high part ends $EDC7 (4408 bytes free).
    - Known: the deskTop's state (current drive, page) resets when it reloads after an app; a GEOS-style app's fixed
      address is not reserved in the page allocator.

    Drag and drop, OS/2 Warp style (the user, 2026-10-31): document on an app icon -> launch that app with the document
    (GEOS: dataFileName/dataDiskName set, r0L = ST_LOAD_DATA); document on the printer -> print (GEOS: the parent app is
    launched with ST_PR_DATA, as the GEOS deskTop does); file on the trash -> a trash can that can give it back, not a
    shredder. Proposal: each disk gets a hidden Trash directory (RBF), so trashing is a directory move (no data copied);
    "Empty trash" frees the space; files in it can be put back where they came from.
    Trash decided (the user, 2026-10-31): per disk, as Windows does per drive. So it never shrinks the disk: trashed
    files count as free space, and when a write needs room the file manager deletes the oldest trashed files first
    (they are recoverable only until the space is needed). Footer: "123K free (12K in trash)". Settings: trash on/off
    per drive type (e.g. off on floppies if wanted) and an optional cap. Swap/scratch files differ: they do take space,
    so they are made on demand and removed when the app or session that needed them ends.
    Waste basket, DECIDED (the user, 2026-10-31; refined from a one-file basket, which treated a 1K file like an 8K
    one): the basket holds up to a percentage of the disk, set per drive type in Settings (proposed defaults: 10% on
    floppies, about 15K; larger on hard drives and SD, which work like a PC's trash). Trashed files count as used
    space, so the basket's cost is bounded and known. When a file does not fit under the limit: empty the oldest
    files to make room, delete this one directly, or cancel (the user decides on floppies; on HD/SD the oldest go
    automatically). A file bigger than the whole limit: "too big for the basket - delete it for good?"
    Basket modes per drive type in Settings (the user, 2026-10-31): Limited (the percentage above), Open (no limit:
    trashed files stay and keep their space until the user empties the trash, as on the classic Mac), Off (delete
    directly, as Windows does on floppies). Defaults: Open on floppies (the user), Limited on hard drives and SD.
    Context menus (the user, 2026-10-31; a TIGER addition, GEOS has none): the second button where the hardware has one
    (CoCo 3 only: its joystick ports add second-button lines; the CoCo 1/2 ports have one button each, so Level 1 on a
    CoCo 3 can use button 2, Level 1 on a CoCo 1/2 cannot), CLEAR + click everywhere. Considered: a long press (hold the
    button) as a third way for one-button devices; it conflicts with dragging unless the pointer must stay still.
    A file's menu: open, print, duplicate, rename, info, trash; the trash's: open, empty; a drive's: open, rename, format.
    Architecture decided (the user, 2026-10-31; design doc "Kernal and managers"): the Kernal becomes a small core that
    orchestrates; managers: memory, file, storage, hardware I/O (incl. the clock as a replaceable driver: software
    clock or RTC), display, font (added 2026-10-31) - modules loaded at start-up (jump table entries patched
    to point straight into them, no extra cost); drivers under managers, as in OS-9. Level 1/2 differ in their managers.
    Order decided (the user): the memory manager leaves the Kernal first (it owns swap/scratch; the storage manager
    provides the disk space and gives leeway as space permits), then the others one at a time.
    Decisions for the pass (the user, 2026-10-31):
    - **Default CoCo 2 display: 2-colour PMODE 4** (black and white), sharper; artifact colour is an option in Settings
      (useful only on sharp composite monitors). This matches the design doc; the current build does not: it boots in
      artifact colour (pattern 10 blue desk) and the deskTop shows the calibration dialog. Fix: boot in black and white;
      the colour picker (artifact phase, and which way round the colours go) runs only in artifact mode, and **before
      the GUI appears** (the Kernal at start-up, a simple full-screen test, not a deskTop dialog). ArtPhase stays the
      call that records it.
    - **From now on everything is built and tested in 2-colour PMODE 4** (the user, 2026-10-31): deskTop patterns,
      icons, mockups and screenshots in black and white first (simboot --png); artifact colour is checked as an
      option (--artifact-png), not designed for. First job of the deskTop pass: replace the artifact patterns the
      deskTop uses (10 "blue" desk, 34 "red" drive frames) with black-and-white GEOS-style patterns and dithers.
    - **Clock:** match GEOS's 40-column deskTop clock (date and time). If it crowds the bar at 256x192, fall back to time
      only, with a fuller view (date etc.) shown when the clock is clicked.
    - **Selected/colour icons:** follow the mockups' idea: 4-colour icons that reduce to 2 colours (black and white)
      without losing their intent, as OS/2 and Windows did between CGA and EGA/VGA - only if the CPU time and the
      metadata in the file/app allow it. **Chosen: convert while drawing** (the user, 2026-10-31): one 4-colour icon per
      file; in black-and-white mode each byte goes through a 256-entry table (a few cycles per byte) that turns each
      colour pixel into a 2-pixel black/white pair chosen to keep the icon's shapes. On the CoCo 2 the 4 colours are the
      artifact colours (black, white, orange, blue) at 128 colour pixels across, so a 16x20 icon is still 2 bytes x 20
      rows; on the CoCo 3 the GIME shows the same 2-bit icon natively. GEOS 64/128 icons are 2 colours.
      DeskMate's CoCo 2 icons (the user: proof that decent icons fit the platform; not a style guide, it had only 6). ~/refs/deskmate/DESKMATE.DSK is an OS-9 Level 1 RBF disk (Color DeskMate, 1985): `rbf.py ls -r` reads
      it (OS9Boot, CMDS/Desk, DMmenu, DMpaint ...); the icons are likely bitmaps inside CMDS/Desk or DMmenu (`rbf.py
      mods` lists the modules). DeskMate 3 (CoCo 3): ~/refs/deskmate3/DSKMATE1.DSK, DSKMATE2.DSK.
    - **Layout from the display driver:** screen positions (window, drive column, footer, grid) come from the driver's
      width and height, not fixed 256-pixel numbers, so CoCo 3 modes are a layout change (Claude's recommendation, agreed).

    Bugs from the user's XRoar test of the DESK TOP module build (2026-10-31), fix first in step 30:
    - **Trash crash: not reproduced yet** (2026-11-01). The user: tried dragging an icon (not implemented, nothing
      happened), then selected a file and clicked the trash; the screen filled with garbage and reset fell back to
      RS-DOS (Kernal memory overwritten). In the simulator, select + trash + Yes, File > delete, No, nothing selected,
      page 2, a simulated drag first (simboot --click T:FRAMES now holds the button), and --fdc-nmi all work. Suspect
      the user's disk image state (XRoar writes back to geos.dsk, so earlier deletes/renames changed it): get the
      user's geos.dsk and replay. Note: DeleteFile takes ~4 s in the simulator - too slow, look at why.
      After that crash, a soft reset fell to RS-DOS; restarting TIGER (same disk, no power-off) came up with the menu
      bar blank except the geos logo, the geos menu ("about TIGER") already open and the pointer at the top left -
      on the old (artifact) build. Likely the same cause (disk image or memory left damaged); replay with their disk.
    - DONE 2026-11-01: labels centred under icons (dt_slot_x is the slot centre; width from dt_strw, +1 per character
      when bold), selection outline centred, dashed (pattern 2).
    - DONE 2026-11-01: menu click-through (mn_click re-tests a click outside the open submenu against the bar; one
      click switches) and hover switching (mn_fault: a bar submenu open and the pointer on another bar item -> close,
      open that item if it has a submenu; never runs an action; mn_hl_l/r at $0154-$0157 hold the open item's x range).
    - DONE 2026-11-01: black and white by default: desk pattern 2, title bar 9, selected drive frame/logo 1, gauge 2
      (DT_PAT_* in apps/desktop/desktop.asm); no colour question at start-up (options > calibrate remains for
      artifact users; the picker moves before the GUI with Settings).
    - **Menu click-through:** with a menu open, clicking the next item on the bar only closes the open one; a second
      click is needed ("no longer" - the user: check whether the DoPreviousMenu change of step 29 regressed it; in
      mn_click a click outside the open submenu calls GotoFirstMenu and is consumed with C set). Wanted: one click
      switches menus, and, as on modern systems, once a menu is open, moving along the bar opens the next one until
      the pointer leaves the menus.
    - DONE 2026-11-01: selection change redraws only the two slots (dt_upd_slot: label area cleared, outline dashed or
      erased in white, label redrawn), ~0.2 s instead of ~0.6 s.
    - DONE 2026-11-01: **the clock runs.** Kernal: GEOS's year, month, day, hour, minutes, seconds, alarmSetFlag at
      $0158-$015E (+ clk_frac $015F), counted by clk_tick from the VSYNC IRQ, kept through warm resets (k_start saves
      and restores the 8 bytes; cold start sets 1/1/26 12:00), public in geosvars. deskTop: "h:MM AM" centred in the
      clock box (the 40-column date+time does not fit beside the 256-wide menu bar), redrawn by appMain (dt_tick)
      when the minute changes; a click on the clock shows date and time. Still to do: setting the time (Settings),
      making up for frames lost while disk I/O holds the IRQ, the full date at 320/640.
    - DONE 2026-11-01: **the logo replaces "geos" in the menu bar** (the user): character $7F in the system font is
      TIGER's logo (fonts/bsw8.txt; mkbsw.py takes 32-127; t_index allows 127 in the system font only, since GEOS
      fonts stop at 126), so any app can print it. The bar now ends at 183 and the clock box (184-255) shows
      "MM/DD h:MM AM", as GEOS's 40-column deskTop shows date and time; the year is in the box a click opens.
    - DONE 2026-11-01: **compact drive column** (the user: the old one wasted space): only dt_ndrives drives (2 for now;
      Settings will set it), 32 px apart from y 17, icon with the letter inside ("?" while no disk is known), one
      plain centred label (disk name or "Drive X"), reverse for the current drive; no frames or badges
      (dt_draw_drives; dt_draw_drive_borders no longer used). Reference screenshots of GEOS 2.0 (C64), incl.
      Calculator, Alarm Clock, Preference Manager, file views, dialogs: https://guidebookgallery.org/screenshots/geosc64/
      (the images are not reachable from the cloud session; the user can attach them).
30. NEXT: **the full deskTop pass** (the user: the deskTop should be in full working order, now inside the module):
    selection redraws only the icons involved (now the whole window, ~0.6 s), icon highlight, drag and drop (move,
    trash, copy between drives), proper label font and bold/positioning, GEOS-style drive icons (letter inside, disk name
    label), colour icons and the 16x20 Level 1 set, folders. Then the small test apps: the calculator and a
    Minesweeper-style game: small apps that live on the system disk beside the OS and run without being swapped out
    (the user, 2026-10-31). Then a GUI chess game on its own game disk, running in all three modes (256/320/640) on
    Level 1 and Level 2: one binary that lays itself out from the display manager's screen size and loads the piece
    set for the mode (B/W, dithered grey, 4 or 16 colours, VLIR records on its disk); the disk's spare space holds a
    swap/scratch file for Level 1 (opening book, search tables). Own engine (cartridge-era CoCo chess doesn't fit).
    - **Disk window, Apple II layout (done 2026-11-01):** the user: the Apple II look is the foundation; the graphics get
      modernised once the system is finished (as Apple did with OS X). Title bar y 17..27: up-arrow box x 3..15 (parent
      folder; a no-op until folders), "/DISKNAME" centred in a white box on the stripes, close box x 204..216. Info line
      y 29..38: "n files", "nnnK used", the capacity bar, "nnnK free". Icons y 40..125 (rows at 43 and 86). Bottom line
      y 127..137: dog-ear (upper-right half next page, lower-left half previous, wrapping) and "p / n" centred. The
      close box closes the window (dt_win_open); a click on a drive opens it again. dt_rects draws byte tables
      (pattern, y0, y1, x0, x1). Note: r2H is $04 and r2L $05 (big-endian), so never STD <r2 with A = top.
      Reopening takes a few seconds (FindFTypes re-reads the directory and headers): a cache is for later.
    - **1:1 with Apple II GEOS (the user, 2026-11-01):** for now the GUI resembles the Apple II version so the two can be
      compared function by function. Title-bar boxes 16x11 framed (x 6..21 up-arrow, x 198..213 close box with a bar),
      3 px of stripes outside them. Info line "n files" left, "n K bytes free" right, "n K bytes used" centred between
      (the capacity bar is gone; in git history). Icon area y 40..119. Dog-ear 16x16 in the bottom-left corner (x 3..18,
      y 121..136, folded on the diagonal), a rule from it along y 136, the page number alone, centred. Drives: 24x21
      icons drawn in the Apple style (art/drive_icon.py -> apps/desktop/dtdrive.inc: clipped corner, hub, door slot;
      own drawing, not Apple's pixels), the current drive's icon filled black; labels in a box under the icon, white,
      or black with reversed text for the current drive; 34 px a drive. Still to match: the wastebasket, the printer's
      two-line label, the menu set (geos appls file folder view disk options).
    - **Start-up and redraws out of sight (the user, 2026-11-01):** the half-drawn deskTop (no menu) showed while it read
      the disk. New TIGER call ShowPage (A = 0 screen $0400, 1 background buffer $1C00; SAM F2/F3). The deskTop copies
      the desk grey into the buffer (as C64 GEOS shows before its deskTop), shows it, draws with dispBufferOn = $80,
      shows the screen once DoMenu is up.
      dt_redraw_all does the same for later full redraws and calls ReDoMenu: "artifact colors..." redrew the desk
      without the menu bar (bar gone, the old four-square badge left showing as "%"); the badge is removed.
    - **Apple II GEOS's system font (finding, 2026-11-01):** in GEOS.KERNAL at $3C00: BSW 9's metrics (height 9,
      baseline 6) but every vertical stroke 2 px wide (35% wider than C64 BSW 9: 620 vs 458 px for the set). Apple II
      hi-res artifacts exactly as the CoCo 2's PMODE 4 on composite (2 pixels per colour cycle), so Berkeley drew the
      font, icons (2-px verticals) and patterns (horizontal stripes: desk, title bar) to stay white on a colour TV.
      tools/bswwide.py makes fonts/bsw9w.txt (TIGER's BSW 9 widened, not Apple's glyphs); mkbsw.py now takes a
      "height H baseline B" line. At 256 px the wide font overflows the menu bar (with the clock) and the info line:
      **Decided (the user, 2026-11-01): no wide font for the UI for now** (the user's reason: GEOS's UIs use the thin font;
      the redesign/modernisation phase may revisit it). BSW 8 stays the system font; bsw9w and SYSFONT stay as tools.
    - **Icons, Apple II style (the user, 2026-11-01):** art/icons.py draws the deskTop's own icons at GEOS's 24x21 (own
      drawings, Apple II GEOS's manner: applications framed, documents a folded page, vertical strokes 2 px, patterns
      horizontal): doc, write, paint, calc, notepad, term, desk, app, wastebasket (trash), printer. For the 1:1 Apple
      comparison this sets aside the 16x20 Level 1 set for now. Slots at byte columns 2, 9, 16, 23 (centres 28, 84, 140,
      196); labels baseline icon top + 28. Icons are still chosen by name; next is reading each file's header icon.
    - **Header icons (done 2026-11-01):** the deskTop reads each file's icon from its GEOS header (24x21, $BF + 63 bytes)
      as GEOS does; the name-based icons are only a fallback. New TIGER calls Get1stDirEntry / GetNxtDirEntry (GEOS
      2.0's disk-driver calls): the first reads the directory once and keeps each entry's descriptor LSN (up to 32),
      so the walk never returns to the directory track. dt_load_files gets names and icons for every file in one pass
      (cache 15 x 64 bytes): turning pages and selecting need no disk. Start-up costs ~1 s more than names alone (was
      ~5 s with FindFile per file). mkdsk writes the test files' header icons from art/icons.py.
    - **Clock face (the user, 2026-11-01: it looked hand-drawn and oval):** a CoCo pixel on a TV is ~7/6 as tall as
      wide (7.16 MHz dots vs 6.14 MHz square), so the face is an ellipse ry 19, rx 22, rasterised from its equation by
      art/clockface.py (dtclock.inc) and plotted 4 ways; hands from a 0-255 sine table, x scaled by 75/64.
    - **Real XRoar here (2026-11-01):** the user's ROMs (their ~/.xroar/roms) are in this machine's ~/.xroar/roms, not
      in git. XRoar rebuilt with SDL2 (built from GitHub into /opt/sdl2, configure --without-opengl); tools/xrshot.sh
      runs it on Xvfb as a CoCo 2B with cmp-br and photographs the window: real composite artifact colour. First look:
      the desk's checkerboard shows as orange/blue stripes, 1-px text fringes orange/blue, the 2-px icons stay clean.
    - **Drag and drop (2026-11-01):** as GEOS's deskTop: a press on an icon arms a drag; after 3 px with the button
      held, a copy of the icon follows the pointer as sprite 1. Drop on the wastebasket = File > delete (asks first);
      on another drive = "not ready yet" (cross-drive copy to come); elsewhere nothing. Kernal: DrawSprite/PosSprite/
      Enable/DisablSprite now draw sprite 1 in software (save-under 4 x 21, any x, pointer kept on top), the model being
      GEOS 128's kernal/c128/softsprites.s ("VDC soft sprites (VIC-II emulation)": all 7 sprites on the VDC). Sprites
      2-7 still only keep their settings. Caveat: drawing under a shown sprite is undone when it moves. Also fixed: a
      click on an empty slot of page 2 counted as a file (slot compared with the file count, not the file index).
      Moving icons within the window waits for folders/disk layout (GEOS keeps positions in the directory).
    - **Menus, Apple II GEOS's set (the user, 2026-11-01):** geos (TIGER info, deskTop info; "about piracy" left out),
      appls (the disk's applications, built at load time; DESK TOP not listed), file (open Z, duplicate H, rename M,
      delete X, info Q, print P), folder (create U, goto /, browse \), view (by icon G, size S, type T, date Y, name N,
      appls, desk accs), disk (open O, close J, rename K, copy L, verify V, erase E, format F, BOOT), options (select
      printer, interface, input I, clock, aux drv; artifact colors; RESET R). Apple shows verify and folder create
      both as U; TIGER gives verify V. Unbuilt items say "not ready yet". tools/mkmenus.py generates
      apps/desktop/dtmenus.inc from the font's widths. Shortcuts: Apple's open-apple key becomes CLEAR on the CoCo:
      the Kernal sends CLEAR+key as the key's code + $80 (GEOS's Commodore-key convention), CLEAR alone on release as
      before (SHIFT-CLEAR is still HOME); the system font's char 128 is CLEAR's symbol (a crossed box); a TAB in a
      menu item puts the rest against the menu's right edge. simboot: {C-x} types CLEAR+x.
      Revised the same day (the user): options holds the deskTop's own functions only (artifact colors, RESET);
      printer, interface, input, clock and aux drive are system settings and live in Settings, reached by
      geos > Settings... (where GEOS 128 lists its Preference Manager). "Unless it's in the API": the API part is the
      Kernal's variables (PrntFilename, inputDevName: the drivers apps load), which Settings will set and save; no
      menu is part of the API.
    - **Display switch and icon weight (the user, 2026-11-01; later, not now):** a black-and-white / artifact-colour
      switch, free to flip at any time (no restart: the deskTop redraws, as artifact colors... does now). B&W PMODE 4
      stays the default. The 4-colour (artifact) mode works at 256x192 on composite, colours skewing a little (the
      phase). Cosmetic: the Apple-style icons' 2-px strokes look heavy beside the 1-px font and the grey desk in B&W.
      Plan: a 1-px icon set for B&W (the default; GEOS's own header icons are 1-px already) and the 2-px set for
      artifact mode, chosen by the display switch. Experiment (the user, 2026-11-01): also try the 1-px set in
      artifact mode and judge it against the 2-px set on composite (tools/xrshot.sh); if 1-px holds up, ship one
      set only and save the second set's space on the system disk.
    - **Desk accessories and the Calculator (2026-11-01):** LdDeskAcc/RstrAppl are real now: a desk accessory is an
      OS-9 module read into pages of its own (the application stays); LdDeskAcc saves the application's state
      (vectors, font, pointer, icons, dispBufferOn, pattern, processes, appBase), runs the accessory front-screen-only
      through the MainLoop, and RstrAppl gives its pages back, restores all that, recovers the screen from the back,
      redraws the menu bar (drawn front-only) and returns from LdDeskAcc. mkdsk --da adds one (GEOS type DESK_ACC).
      apps/calc.asm: decimal arithmetic (sign + 12 digits, 8.4; 0.1 + 0.2 = 0.3), + - * /, C, CE, +/-, "Error" for
      overflow and /0; mouse buttons (inverted while held), keys (digits . + - * / = ENTER, CLEAR = C, BREAK closes),
      close box. The deskTop lists the disk's desk accessories under geos (up to 4), as GEOS. File limit 24 (3 pages).
      Two-line display (the user, 2026-11-01: the operation could not be seen): above, the sum ("1 + 1 =", the running
      total and the op while typing; the newest end when too long), below the entry or result. x and divide are
      system-font chars 129 and 130. % as most calculators: of the total for + and - (200 + 10% = 220), else a
      hundredth (50 x 10% = 5). Buttons: C CE % / | 7 8 9 x | 4 5 6 - | 1 2 3 + | +/- 0 . =.
      Two modes (the user, 2026-11-01, "take advantage of the CoCo's strengths": idea #1, programmer mode), switched by
      PRG / STD (the value carries across: its whole part, if it fits 16 bits). Standard, 5 x 5: PRG CLR CE +/- div |
      7 8 9 % x | 4 5 6 x^2 - | 1 2 3 1/x + | 0 . root =; root by Newton's method in the decimal arithmetic (sqrt 2 =
      1.4142). Programmer, 5 x 7, 16-bit unsigned (the 6809's word): STD HEX DEC BIN CLR | D E F AND CE | A B C OR XOR |
      7 8 9 NOT MOD | 4 5 6 << >> | 1 2 3 x div | 0 - + =; the base tag at the top left, binary in groups of 4;
      digits not of the base ignored; x keeps the low 16 bits; / and MOD by 0: Error. Keys: a-f, & AND, o OR, x XOR,
      ! NOT, < >, m MOD; BACKSPACE = CE. System font chars 131 (squared) and 132 (root) added. ~5K module; loading
      takes ~2 s from floppy (simboot tests type keys after that).
      Plan (the user, 2026-11-01): outdo GEOS's simple calculator with more advanced functions later; after the
      Calculator and Notepad, the OS utilities (disk copy, format, validate, file copy and the like).
    - **Notepad (desk accessory, the user, 2026-11-01): DONE.** apps/notepad.asm, ~2.2K module plus 4K of pages in its
      M_MEM (LdApplic/LdDeskAcc now allocate M_SIZE + M_MEM; the data starts at mod_end; module.inc M_PRGSIZE 13).
      8 pages x 512 chars (zero-terminated, 13 = new line) in the file "Notepad Notes" (type 9, class "Notepad V1.0",
      4096 data bytes, a welcome text on page 1; mkdsk data may now be several sectors). Open: FindFile + ReadFile,
      fileTrScTab kept; close (BREAK or close box): WriteFile of the changed pages only (2 sectors each). Window
      x 24..231, y 20..179; 14 word-wrapped lines of 9 px, inverted-bar cursor; typing inserts, ENTER new line,
      LEFT/RIGHT move, SHIFT-LEFT deletes, SHIFT-RIGHT tabs (spaces to the next 24-px stop), SHIFT-CLEAR to the top, UP/DOWN or the dog-ear (upper half on, lower back, wraps)
      turn pages, a click places the cursor; a full page refuses more. Speed: PutChar costs ~2.5 ms a character, so a
      keystroke lays out only from the line before the cursor until a line starts where it did (moved by +-1) and
      draws the cursor's line from the change on (a key at a line's end draws one character).
      Kernal fix: WriteFile lost its data pointer (WriteBlock uses Y): every sector after the first was written from
      the wrong memory. Note: keys typed while the disk is busy are lost (interrupts off); the Notepad takes ~5 s to
      open (module + 16 sectors). Later: faster PutChar, DA caching.
    - **Arrow keys (the user, 2026-11-01): the arrows are arrows, SHIFT for editing.** GEOS's own codes: LEFT =
      KEY_LEFT (8, the same code as BACKSPACE, as GEOS), SHIFT-LEFT = KEY_DELETE (29), RIGHT = KEY_RIGHT (30),
      SHIFT-RIGHT = KEY_TAB (9); UP/DOWN unchanged (SHIFT-UP/DOWN free for later). geosconst.inc: KEY_LEFT, KEY_TAB,
      KEY_INSERT 28, KEY_DELETE 29. GetString deletes on both 8 and 29 (as GEOS's); Calculator CE on both; Notepad
      moves left on 8 and deletes on 29.
    - **Drives control panel (the user, 2026-11-01: before the OS utilities; joins one Settings panel later): DONE.**
      apps/drives.asm, ~1.9K desk-accessory module kept as a SYSTEM file (mkdsk --panel, type 4) so it is not in the
      accessory list; geos > Settings... opens it (act_settings: FindFile "Drives" + LdDeskAcc). Count 1-4, and per
      drive three independent choices (the user, 2026-11-01: 40-track 3 1/2" and 80-track 5 1/4" drives existed too):
      Tracks 35/40/80, Sides SS/DS, Size 5.25/3.5. driveType bits (geosconst.inc): DRV_TRACKS bits 0-1 (1 = 35,
      2 = 40, 3 = 80), DRV_DS bit 2, DRV_35IN bit 3; 0 = no drive. TIGER Prefs version 2 (version 1, one number per
      kind, is ignored: defaults). 18 x 256 a track a side. Rule: a double-sided drive's side select is DSKREG
      bit 6, drive D's select line, so with any DS drive 3 drives at most: "4" is dimmed (dotted frame) while a drive
      is DS, and the DS kinds are dimmed with 4 drives; the note says why. OK: Kernal numDrives/driveType (GEOS's
      addresses $848D, $848E-$8491; DRV_* in geosconst.inc) and the 1 sector of "TIGER Prefs" rewritten ("T", version
      1, numDrives, driveType x 4; more settings later in the same file). Cancel/close/BREAK: nothing changes. No Prefs
      file: applied until switched off, and the panel says so.
      Kernal: cf_init (2 x 35 SS) before OpenDisk, cf_load reads TIGER Prefs, cf_valid keeps it possible. Driver:
      dk_lim (tracks by type; type none = INV_TRACK), rbf_mount reads DD.FMT bit 0 (rbf_sides); a DS disk in an SS
      drive = INCOMPATIBLE; lsn_to_dphys: logical track t = cylinder t/2, side t%2 (OS-9 order); dk_on sets bit 6 for
      side 1 without re-spinning. GEOS raw block calls (geos_to_phys) stay side 0. deskTop: dt_ndrives from
      numDrives at start and in dt_tick (redraws the drive column when the panel changed it); "n files" up to 99
      (20 files printed "1:"). Simulator: wd1793.py sides=2 (JVC order, DSKREG bit 6); test_disk.py checks a DS40
      disk read across both sides and the INCOMPATIBLE refusal. Tested: DS on drive B dims "4", 3 drives saved, deskTop
      shows 3 drives, and again after a reboot.
      Note wording DONE: "A single double sided drive added will limit your drive count to three". PENDING: it should
      also pop up (a dialog) whenever a DS option is selected, not only sit in the window. The pop-up has a "don't show this again" check box (the user,
      2026-11-01), kept in TIGER Prefs so it stays off once cleared.
      Double stepping (the user, 2026-11-01: "with ease, just like a PC"): rbf_mount sets rbf_dstep when the drive has
      80 tracks (either size) and the disk holds at most 42 tracks a side (DD.TOT <= 42 x 18 x sides); dk_seek then moves the head to
      2 x track and loads the track register with the disk's own track for the ID compare (dk_trk keeps the head's
      real position). wd1793.py drive_tracks=80 models it; test_disk.py reads a 40-track disk in an 80-track drive
      (head at twice the track) and an 80-track disk in the same drive (single steps).
      Step rate: not a user setting (the user: hidden, a sensible default, as most OSes); stays the driver's own.
      Drive icons by size (the user, 2026-11-01): 5 1/4" (current icon), or a 3 1/2" disk (art/drive_icon.py
      dt_ic_d35, shutter with window, label) when DRV_35IN; the deskTop redraws the column when numDrives or
      driveType change. Planned icons, after the I/O manager groundwork: an 80s RAM chip marked "RAM" (RAM disk), a
      TRS-80-style external hard drive, an SD card (SDC and the like).
    - **Development disk is 720K (the user, 2026-11-01): "develop on a 720K bootable floppy going forward; backport
      to 156K once the system runs". Fallback: 40-track double sided (360K; the user said "320k": a CoCo DS 40-track
      disk of 18 x 256 sectors is 360K), what most CoCo owners have now.** `make` builds three disks:
      build/coco2/geos.dsk (80 tracks, 2 sides, 2880 sectors, 737282 bytes = a 2-byte JVC header "18, 2" + data),
      geos360.dsk (40 x 2), geos156.dsk (35 x 1; the Kernal tests use this one). Boot: Disk BASIC's DOS loads
      cylinder 34 side 0; DSKCON cannot select side 1, so mkdsk puts the Kernal (and its descriptor) wholly on side 0
      (mkrbf add_file_side0: even logical tracks, 6 segments) and boot.asm reads DD.FMT: double sided -> cylinder =
      logical track / 2 (an odd one: "KERNAL ON SIDE 1"). The Kernal is built per disk (-DDRVA = drive A's driveType
      bits: $0F 80 DS 3.5", $06 40 DS 5.25"; none = 35 SS); TIGER Prefs on each disk says the same. DD.FMT bit 2 set
      for 80 tracks. Kernal: the allocation map can now be 2 sectors (720K: 360 bytes): rbf_mapb/rbf_mapw keep one
      map sector in MAPBUF ($8600, from the spare RAM) for CalcBlksFree, SetNextFree, FreeBlock; GEOS ReadBlock /
      WriteBlock block numbers (LSN-coded t/s) go through the disk's geometry (sides, double stepping) and up to
      DD.TOT, not 630. Fix found on the way: ReadLSN/WriteLSN (rbf_read_lsn) did not keep Y/U as documented (the
      transfer loop uses them): a 2-sector map scan looped forever; now kept. simboot reads JVC headers (sides, side 0
      DSKCON reads). Verified: all three disks boot in the simulator (642K / 282K / 80K free), the 720K one in real
      XRoar too; Notepad saves on side 1 of the 720K disk; all Kernal tests pass.
    - **720K only for now (the user, 2026-11-01):** `make` builds geos.dsk (720K) alone; `make tests` builds
      geos156.dsk for the Kernal tests; geos360.dsk on request. 360K returns once the system runs.
    - **No single-sided target (the user, 2026-11-01):** the 156K single-sided disk is dropped as a release target.
      Tandy's FD-500 (the original drive) was 35-track single sided; the FD-502 is a double-sided 40-track drive, so
      targets are the 720K development disk and the 360K (40 x 2) release disk. Anyone wanting the FD-500 can
      downport from the source. (The 35-track image stays only as the Kernal tests' fixture; the driver keeps
      handling single-sided disks.)
    - **Rename Disk, Verify Disk: DONE** (desk accessories kept as SYSTEM files, disk > rename / verify; they act on
      the current drive). Rename: a dialog with the name to edit (DBGETSTRING), written into LSN 0's DD.NAM.
      Verify (GEOS's validate): rebuilds the map from LSN 0, the map, the boot track (DD.BT, a whole track) and every
      descriptor and segment from the root down (subdirectories too, queue of 32), compares: "lost" (marked, unused),
      "free" (used, marked free: the dangerous kind), "twice" (cross-linked or off the disk); Yes writes the rebuilt
      map. Tested: a clean disk "in order"; a disk with 3 lost and 1 free sectors fixed back to the built map byte for
      byte. New memmap bytes: diskChanged ($85A0: a utility changed the disk; the deskTop's dt_tick reopens it) and
      utilCmd ($85A1: Format 0, erase 1). deskTop: the title and drive label are drawn after OpenDisk (a renamed disk
      showed its old name); a disk name too wide for the drive column is cut to fit; drives C and D can be opened.
    - **Format and Erase: DONE** (apps/format.asm, an application kept as a SYSTEM file "Format"; disk > format,
      disk > erase; utilCmd says which). New TIGER call WriteTrack (A = cylinder, B = side, X = raw track, Y = its
      length; HALT-paced like the sector loop; FDC $F4). Format: every track of the drive's kind (Drives panel), 18 x
      256, 2:1 interleave (skew table 1,10,2,11,...: a following read does not wait a turn), template built once and
      the ID fields patched per track. Then (erase does only this, at the disk's own size) the empty RBF volume: LSN 0
      FIRST (so OpenDisk mounts it and WriteLSN knows its sides), the map (system sectors and past-the-end bits in use,
      past the map $FF), root FD ($BF, size 64, 4 sectors), its first sector with . and ..; name asked for (TIGER DATA,
      or the disk's own on erase); a disk holding KERNAL is asked about again. Work in drive A: "Put the TIGER system
      disk in drive A" until DESK TOP is found there, before EnterDeskTop (Disk Copy with one drive does the same).
      Utilities now LOAD FROM DRIVE A and work on the deskTop's drive (memmap utilDrive $85A2; dt_run_sys sets it,
      SetDevice 0 to load, back after); dt_entry selects its own drive again. Simulator: --disk2 (drive B's image);
      wd1793 drives with their own disk geometry and head (add_drive), Write Track parsed into sectors (ID and data
      fields, sector order kept for the rotational wait). Tested: format drive B (35 x 1): 35 tracks, LSN 0 / map / root
      checked byte by byte, the deskTop shows "TIGER DATA", 0 files, 155K free, Verify says in order; erase of a 156K
      system disk in B (asked twice), 7 sectors written, back to the deskTop.
    - **File Copy: DONE** (apps/filecopy.asm, an application kept as a SYSTEM file): drag a file onto another drive's
      icon on the deskTop (dt_drop: utilName, utilDrive, utilDest in memmap $85A3-$85B4). RBF-level: the source's
      descriptor and segments; on the destination its map read, the descriptor and data sectors taken from free space
      (joined into segments, up to 48), the data copied 8 sectors at a time (each drive opened again for its turn), the
      descriptor written with the new segments (attributes, owner, dates kept, link 1), an entry in the root directory
      (first free slot within its sectors; its size grown if needed), the map written last. A file of that name there:
      "Replace it?" (DeleteFile first). Errors: full, too scattered, directory full, unreadable. Tested (simulator, a
      drag with the stick): Notes from the 720K disk onto a 35-track disk in drive B: same 768 bytes, same attributes
      and dates, map = system + FD + 3 data sectors. Disk utilities DONE: copy, rename, verify, erase, format, file copy.
    - **Crash fix (the user, 2026-11-01: "click Notes, change the page, the system freezes"):** double-clicking a
      sample document of type 9 (GEOS PRINTER, a mkdsk mistake) made the deskTop GetFile it, and GetFile on a non-
      program is GEOS's LdFile: the file's data went to its header's load address, over the deskTop's variables (the
      page number stuck, the info line garbled, then the freeze). Now file > open / double-click runs only APPLICATION,
      DESK_ACC and AUTO_EXEC; APPL_DATA opens its creator; anything else: "<name> is not a program or document". Load
      failures say "This could not be opened: too little memory, or unreadable." mkdsk's sample documents are type 7.
    - **Fixes (the user, 2026-11-01, on the utilities disk):** each drive's label now shows ITS disk's name
      (dt_dnames, 4 x 17, kept by dt_keep_name after every OpenDisk in dt_load_files; drive A showed drive B's name
      after B was opened); dt_select_drive reads the disk before drawing labels and title. After Format / Erase the
      deskTop comes back showing the drive worked on (dt_entry: diskChanged set -> dt_cur_drive = utilDrive, reread).
      Format's wording redone: "Formatting drive B" / "Erasing drive B", "Format the disk in drive B?", "Everything on
      it will be lost.", "Erase it anyway?", "The disk is formatted." / "The disk is erased.", "This did not finish:",
      "The drive is not set up (Settings).", "Put the TIGER system disk back in drive A."; the drive letter was
      garbage (SetDevice clobbered A); the name field lined up with "Name:". "1 file", not "1 files".
    - **WordPak2+ (the user, 2026-11-01: FOR FUTURE REFERENCE ONLY, no work now):** a video expansion card for the
      CoCo 1/2/3, a Yamaha V9958 VDP at $FF78 (PORT0). Material kept OUTSIDE git in refs/wordpak2/ (.gitignore): the
      board (WordPak2p.brd), Disk BASIC driver and charset loader (DECB/: wp2p.asm, loadchar.asm, wp2p.dsk), NitrOS-9
      Level 1 3.3.0 disks with the "cowp" console (CoCo 2 40d, CocoSDC; Dragon 64 sets) and the OS-9 sources
      (os9l1_sources/modules: cowp.asm - V9958 console output for VTIO, initwp.asm, term_wp.asm). A possible later
      TIGER display target (more resolution and colour than the VDG).
    - **Folders: DONE (the user, 2026-11-01: Apple II GEOS's method, on RBF directories).** Kernal: each drive has a
      current directory (cd_tab: disk ID + folder FD, so another disk starts at its root); rbf_mount sets rbf_dir and
      FindFile, FindFTypes, Get1stDirEntry/GetNxtDirEntry (folders come back as type FOLDER $FE) and GetFreeDirBlk
      (scans every segment, grows FD.SIZ) work in it. New TIGER calls SetCurDir (D = FD LSN, 0 root, $FFFF parent via
      ".."), GetCurDir (D current, Y root), MakeDir (r0 = name: owner 0, the clock's date, "." and ".."), MoveFile
      (into another folder; a moved folder's ".." fixed). DeleteFile refuses a folder that isn't empty (DIR_NOT_EMPTY
      16; NAME_EXISTS 15). deskTop: folder icon, double-click opens, title "/DISK/Folder" ("/.../" + last when wide),
      folder menu create (U) / top (/) / up (\), the up-arrow box, drag onto a folder (or onto the up-arrow: to the
      parent); "The folder is not empty: move or delete what is in it first." Owner is 0 (OS-9 owners are numbers, so
      not "tiger"). Verified in the simulator: create, open, move in, refuse delete, up. Gaps: FindFile reads only a
      directory's first segment; directory growth past its sectors; showing attributes/owner/dates in file > info
      (next); clock dates on file writes.
    - **Keyboard layers (the user, 2026-11-01): DONE in kbd.asm.** CLEAR+key = the key's code + $80 (lower-case
      letter: the default shortcuts); SHIFT+CLEAR+key = the shifted code + $80 (upper-case letter: a second set);
      CLEAR+1..8 = GEOS KEY_F1..KEY_F8 (1-6, 14, 15), CLEAR+9 = KEY_F9 (12), CLEAR+0 = KEY_F10 (7) (TIGER's own codes;
      the CoCo 3's F1/F2 keys will give the same codes); SHIFT+BREAK = KEY_ESC (27, GEOS 128's); CLEAR alone = CLEAR
      on release, SHIFT+CLEAR alone = HOME on release (a CLEAR that made a shortcut gives nothing on release). Caps
      lock (SHIFT+0) unchanged. simboot: {C-x}, {SC-x} (SHIFT+CLEAR+x), {S-BREAK}. Menus: the CLEAR symbol now sits
      in a fixed column (MN_KSLOT 14 from the right edge: symbol 8 + widest letter 6) with the letter after it, as
      Apple II GEOS lines up its open-apple; mkmenus sizes menus with the same slot. Still open: a symbol for SHIFT in
      menus (for SHIFT+CLEAR shortcuts), keyboard menu navigation, ENTER/BREAK in dialogs, TIGER's standard app
      shortcuts.
    - **Keyboard standard (the user, 2026-11-01: use GEOS 128's / Apple II GEOS's keyboard controls; a standard set
      of shortcuts): docs/keyboard-standard.md.** Done: dialog keys in the Kernal (db_key, installed when the box has
      no text field: ENTER = OK/Open, BREAK or ESC = Cancel/No, Y N O C D = Yes No Open Cancel Disk; ENTER never
      answers Yes); deskTop plain keys as Apple II GEOS (A-D drive, LEFT/RIGHT page, 1-9 page, UP folder above,
      CLEAR+UP top). KEY_* codes moved from kbd.asm to geosconst.inc for apps. Planned: keyboard pointer driver
      (Settings > input, Apple's CLEAR + U I O J L M , . / K), F10 menu bar, SHIFT symbol, ESC in text dialogs.
    - **Keyboard menus and keyboard mouse (the user, 2026-11-02): DONE.** CLEAR+0 = the menu bar from the keys
      (arrows, ENTER, CLEAR+BREAK/ESC leaves; Kernal mn_key before keyVector; mn_fault off meanwhile; a click hands
      the menus back). CLEAR+@ toggles the keyboard mouse (kmsOn $85B5, kmsKeys $85B6-$85BA: up, down, left, right,
      button as matrix indexes; default arrows + SPACE; read in m_read, swallowed in kb_emit). Details in
      docs/keyboard-standard.md. Settings > input to configure the keys (and save them in TIGER Prefs) is to come.
    - **Erase dropped (the user, 2026-11-02):** "in this day and age the two would lead to confusion"; formatting
      is quick enough on the CoCo. disk > erase (CLEAR+E) removed from the menu, act_derase gone, Format no longer
      has an erase mode (utilCmd unused by it). The Makefile now regenerates dtmenus.inc / dticons.inc.
    - **Virtual memory (the user, 2026-11-02): design in docs/virtual-memory.md, for review.** Swap FILES (`.swap`,
      contiguous, hidden by the dot, pooled across drives, 8K steps, emptied at boot), a Linux-style `free`, and an
      EMS-style virtual address space: 8K pages (the CoCo 3 MMU block), windows mapped on request (MMU on the CoCo 3,
      copies on the CoCo 2), tiers RAM / banked RAM / file-backed / swap. The 6809 has no page faults, so programs must
      call VMMap (the user regrets it); unmodified programs still get whole-program swapping, the REU calls, the VLIR
      overlay cache and idle reloading. Order: swap files first.
    - **System Info panel: DONE (the user, 2026-11-02: its own panel, linked from TIGER info).** apps/sysinfo.asm, a
      desk accessory kept as a SYSTEM file ("System Info", chip icon): computer (CoCo 3 if its MMU registers read
      back, $FFA7 low 6 bits; writes are harmless with the MMU off), CPU (6809 / Hitachi 6309: $10 $43 is COMD on a
      6309, COMA on a 6809), speed (a 160000-cycle loop timed in frames: 0.89 / 1.79 MHz), RAM (free pool pages from
      ALLOC_MAP), extended ("none" until swap), drives, screen. TIGER info has a "System Info" button (DBUSRICON;
      art/button.py draws any labelled button in the system icons' style; it answers $20 and the deskTop runs the
      panel). sim6809: a $10 prefix before a page-1 inherent op is ignored, as on a real 6809; simboot: nothing
      answers above $FF40 on the CoCo 2 (no false CoCo 3).
    - **"apps" menu (the user, 2026-11-02):** renamed from GEOS's "appls" (also view > apps). Still lists the
      applications in the open window only. Wanted when time permits: list the applications on every drive's disk
      (and their SYSTEM folders), and run one from whichever drive holds it.
    - **Swap files, step 1 (the user, 2026-11-02): DONE.** Every disk carries `.swap` in its root: one contiguous
      segment, a header sector ("TIGERSWP", version 1, slots as a word), then 8K slots; 0K is the stub (header only).
      mkdsk puts it on every disk (--swap K for a ready-made one); Format writes the stub (root FD.SIZ 96: ., .., .swap;
      first free sector root+1+NDIR+2). Kernal (memory.asm): SwapScan (TIGER call) looks at the current drive's disk
      once per disk (pool entry per drive: drive / $FE none / $FF not looked at, disk ID, first slot LSN, slots; a
      second segment disqualifies), called by the deskTop's dt_load_files after OpenDisk; VMInfo (TIGER call): r0
      free pool pages, r1 pool pages, r2 slots in all, r3 free slots, X the pool table. "." names are hidden
      (Get1stDirEntry already skipped them; the deskTop too). System Info shows "Swap: 32K, A:0K, B:32K".
      **Bug fixed on the way:** FindFile matched a prefix ("." matched ".swap"; "Letter" would match "Letters"):
      f_cmp_name now needs the target name to end where the RBF name ends (or be a full 16 characters).
      Next: Settings > memory to size the swap files (8K steps; contiguous), then step 2 (pages and windows).
    - **Swap Files panel: DONE (step 1 complete, the user 2026-11-02).** apps/swapset.asm, a desk accessory kept as a
      SYSTEM file, geos > Swap Files...: each drive's disk name, its swap size with - / + in 8K steps (up to what its
      free space allows, 255 slots at most), and its free space as it would be. OK resizes the changed ones in one
      piece: the old run freed in a copy of the map, the first free run of 1 + 32 x slots sectors taken, header
      ("TIGERSWP", 1, slots word) written at its start, the descriptor's one segment and FD.SIZ set, the map written
      (2 sectors at most; DD.BIT must be 1: hard disks later), then the pool entry is reset and SwapScan reads it
      again. Nothing is in swap yet (step 2), so contents are not kept. Verified in the simulator: 0 -> 32K (129
      sectors, 4 writes), 16K -> 0K (64 sectors back), System Info shows the new size, Verify Disk finds the disk in
      order. **Bug fixed:** Verify Disk skipped every name beginning with "." (it meant . and ..), so it counted the
      swap file as lost sectors and would have freed them; it now skips only "." and "..".
    - **Empty-drive freeze fixed (the user, 2026-11-02: Swap Files froze; XRoar's drive B is empty).** A sector read
      on a drive with no disk never ends: the WD1793 gives up only after 5 index pulses, an empty drive makes none,
      and the CPU is HALTed meanwhile. Kernal: dk_on marks a drive that just started (dk_chk); before its first
      transfer dk_turns/dk_index waits up to ~0.7 s for the index bit (Type I status, after a Force Interrupt) to
      change; none: DEV_NOT_FOUND at once (no retries). A spinning drive costs nothing. Also before WriteTrack.
      deskTop: clicking a drive opens its disk first; on failure it stays put and says "There is no disk in drive
      B." / "Drive B is not set up for this disk." (INCOMPATIBLE) / "The disk in drive B cannot be read."
      Simulator: wd1793 models an empty drive (no index pulses, Type II commands never finish); simboot --empty2
      (XRoar's default setup) reproduced the freeze before the fix.
    - **System Settings (the user, 2026-11-02: one place for the settings panels):** geos > Settings... opens a box
      with an icon for each panel: Drives, Swap Files, System Info ("Clock, input, display: to come"); the chosen
      one runs after the box closes (DBUSRICON answers $21-$23). The separate Swap Files menu item is gone. Later
      panels (clock, input with the keyboard mouse keys, display/artifact colours, printer) join it.
    - **Drive icons at 1 px and transparent desk icons (the user, 2026-11-02).** art/drive_icon.py: the 5 1/4" disk
      redrawn (label with writing, hub and ring, index hole, head slot, write-protect notch in the right edge); the
      3 1/2" one gains label lines and the write-protect window. Desk icons (printer, trash, drives) are drawn by the
      deskTop's dt_tbmp instead of BitmapUp: per row only the span from the first black pixel to the last is the
      icon's (the mask is made on the fly: smear right from the first set bit, left from the last), so the desk's
      pattern shows round the shape, as on GEOS; white inside a shape stays white. Both screens; the screen's 1 is
      white (GEOS's 1 is black), so the icon is written inverted. No mask data stored.
    - **Virtual memory step 2: DONE (the user, 2026-11-02).** kernal/vm.asm (low part; the Kernal now has ~70 bytes
      low and ~590 high left: the memory manager must move out into its own module next time it grows). TIGER calls
      VMAlloc (A pages -> A handle), VMFree (A), VMMap (A handle, B page -> Y address), VMUnmap (A, B, X 0 clean /
      else changed). Tables at $9028-$91D8 (memmap VM_*): page table 128 x 2 (flags USED/RAM/SWAP/CHG/MAP + location;
      slot numbers 10 bits), slot bitmap, 4 frames of 32 pool pages, 16 handles, an age clock. CoCo 2 windows are the
      frames: a page in RAM maps with no copy; a frame is 8K from the pool (the resident deskTop is evicted for it if
      it is not the running app), else the least recently mapped unmapped frame is emptied: unchanged pages with a swap
      copy are dropped, others written to a slot (32 sectors). Swap I/O switches to the slot's drive, checks the disk
      ID (DEV_NOT_FOUND if the disk was changed: the "put it back" dialog is still to come) and switches back.
      EnterDeskTop frees all VM (vm_reset). VMInfo's r3 now counts slots in use. Test app "VM Test" (apps/vmtest.asm):
      6 pages (48K), pattern written and checked; in the simulator with a 64K swap file: "every byte came back right"
      (192 sector writes). Needs a swap file of 48K+ (Settings > Swap Files). The Kernal clock does not count while
      disk I/O masks interrupts (so timings from k_ticks are short).
      Also: transparent desk icons now honour dispBufferOn (the user saw them before the deskTop was drawn).
    - **File > info as a panel; dates on files (the user, 2026-11-02, item 1): DONE.** apps/finfo.asm "File Info"
      (desk accessory, SYSTEM file; the deskTop puts the name in utilName and runs it; the old in-deskTop info box is
      gone): kind, class, size, made / changed dates, owner, attributes as OS-9's dir shows them (dsewrewr). Kernal:
      f_stamp sets FD.DAT from the clock after WriteFile (f_cur_fd; SaveFile clears it first) and when a changed VLIR
      file is closed; Notepad stamps its file when a page was written. NOTE r1H is the word's FIRST byte: FindFile's
      t/s is lda <r1L / deca / ldb <r1H, never ldd <r1. Root directories made by mkdsk are 8 sectors (4 were full).
    - **Fixes (the user, 2026-11-02):** (1) "Calculator could not be opened" with 4K free: LdDeskAcc now lets the
      resident deskTop go when an accessory does not fit beside it (only when the deskTop is the running app), and
      RstrAppl / a failed load then goes to EnterDeskTop (read again). (2) Ghost pointer after an action: the deskTop
      copied the screen to the back buffer with the pointer on it (dialogs then recovered it); dt_scr2bk and dt_tbmp
      now take the pointer off (MouseOff with the rows, MouseUp after). (3) An application started from a keyboard
      menu left the menus owning the keys (mn_kbd), so ENTER in its dialog drew menu garbage: mn_kbd is cleared
      before a menu action runs.
    - **Memory assessment (the user, 2026-11-02): docs/memory-map.md** - video 12K, Kernal 26K (546 bytes free),
      system/buffers 5.6K, program space 19K (deskTop 13.8K of it), 1.5K unused at $91D9.
    - **Disk cache (the user, 2026-11-02: option 1 for the spare 1.5K; the I/O manager's, off limits to the memory
      manager):** $9200-$97FF, 6 sectors, tags at $91D9 (memmap DC_*). In rbf_read_lsn: LSN 0 always from the disk and
      its DD.DSK compared with the drive's last ID (different: that drive's sectors forgotten); other LSNs from the
      cache when there, else read and kept (least recently used out). Any write through dk_rw, and WriteTrack,
      forgets the drive's sectors. Swap I/O bypasses it (DC_OFF): an 8K page would only flush the useful sectors.
      Boot + page turns: 260 -> 183 sector reads. Kernal now 64 bytes low / 157 high free: the memory manager must
      move out next. Seen while testing: keys typed in the first seconds after the deskTop appears can be lost (the
      known disk-I/O key loss).
    - **1-px icon set: DONE (the user, 2026-11-01: proper resolution and detailed, not double width).** art/icons.py
      now draws on a 24x21 canvas (rect, line, ellipse, a 3x5 digit font): applications in a 1-px frame with a drop
      shadow, documents a page with a folded corner, folder, trash (lid, handle, slats), printer; geoWrite, geoPaint,
      Calculator, Notepad (spiral pad), Terminal, deskTop, generic app; and own icons for the utilities (Drives, Disk
      Copy, Rename Disk, Verify Disk, Format, File Copy; header icons only). dticons.inc carries only the deskTop's
      own (DESK_ICONS): the module stayed 12.8K. The 2-px set is kept in art/icons_2px.py for the artifact-colour
      experiment. Preview: python3 art/icons.py --png out.png S=8. Still 2-px: the drive icons (art/drive_icon.py).
    - **RBF features (the user, 2026-11-01, for the future):** TIGER should use and show what RBF has: owner (user
      number), attributes (r/w/e for owner and public, directory, shareable), dates, link counts.
    - **Notepad crash fix (the user, 2026-11-01: "the whole system crashed accessing the notepad"):** with the deskTop
      grown to 51 pages (Drives support), 25 pages were left and Notepad (module + its 8 pages in memory) needed 26: the
      load failed and the deskTop jumped to GetFile without checking. Now Notepad keeps ONE page in memory (12 pages in
      all): it reads the file's descriptor (FindFile's r1, segment list at $10, the first 2 blocks skipped) for the 16
      data LSNs, ReadLSN's a page's 2 sectors when it is turned to, WriteLSN's them back if changed when it is left or
      closed. The deskTop now checks GetFile/LdDeskAcc/LdApplic and says "There is not enough memory to open <name>
      (or it could not be read)" instead of carrying on. Known: keys typed while the disk works are lost (IRQs off
      for each sector, up to 0.2 s); a key held shorter than that during a page turn can vanish. Later: scan the
      keyboard between sectors, or poll it in the driver's waits.
    - **OS utilities (the user, 2026-11-01): started.** Space: the Kernal has ~4K of RAM left (1.5K low, 2.5K high),
      the disk 80K free (the sample files are placeholders, ~20K), so each utility is its own module loaded from disk,
      none in the Kernal; a second disk (as OS-9 Level 1's) when real apps arrive. New TIGER calls ReadLSN / WriteLSN
      (D = LSN, X = buffer, the geometry OpenDisk found; write verified). Utilities are SYSTEM files (mkdsk --util),
      run by the deskTop's dt_run_sys (FindFile + LdApplic), so they are not in the appls menu.
      **Disk Copy: DONE** (apps/diskcopy.asm, 1.5K + 13K data; disk > copy). Drive A onto B, or with one drive onto
      another disk in A (swaps asked for). Copies only the sectors the source's map marks used, 48 at a time; the
      first load happens before the destination is asked for (one swap less). Checks the destination: readable, same
      DD.TOT and sides; "Replace everything on <name> with a copy?" Yes/No. A progress bar (grey read, black written).
      Tested in the simulator (one image for both drives: A onto B is a copy onto itself): 308 sectors written, "The
      copy is done.", back to the deskTop. Slow in the simulator (~2.5 min): its disks have no sector interleave, so
      each sector waits a revolution; RS-DOS-formatted disks (interleave 4) will be faster. Later: a faster driver
      (track buffering), drag a drive icon onto another to copy (GEOS's way), choose the drives.
      Next utilities: format (needs WD1793 Write Track, and the simulator to model it), verify/validate (rebuild the
      map from the directory), erase, rename disk, file copy between drives.
    - **Resident deskTop (the user, 2026-11-01):** the deskTop is only pushed out of memory when an app needs the room.
      Kernal: LdApplic keeps the deskTop's pages (dt_h) when it starts another module; if mm_new fails, dt_evict frees
      them and tries again (still no room: EnterDeskTop, which must then read it); a GEOS-style (fixed address) app
      evicts it. EnterDeskTop restarts a resident deskTop from memory (md_valid first; damaged: read again). New TIGER
      call DiskStamp: sectors written since start-up. The deskTop keeps its file list (names now in its own dt_names,
      not fileTrScTab, which apps may use) and reuses it on restart when DiskStamp, drive and disk name are unchanged;
      disk > open always rereads. Returning from Hello: 2 sector reads, ~2 s (was ~50 reads plus 46 for the module).
      Order in dt_entry: draw hidden, DoMenu (bar drawn before the copy), ShowPage 0 (all at once), copy screen to
      back; app_start calls DoMenu again after StartMouseMode (menus did not open without it). kbd.asm moved after the
      reset pad ($A027): the code before it was full.
    - **Kernal fixes found on the way:** DrawLine/DrawPoint now honour dispBufferOn (they used whichever screen the last
      call chose) and mirror to the back screen themselves; MainLoop calls vectors with the dialog's protection off
      while a dialog is up (they are the dialog's own: DoDlgBox clears the app's), else a dialog's appMain drawing went
      to the back screen and reappeared when the box closed.
      The user (2026-11-01) prefers the normal font and the inverted selection (smoother than the outline). The boot
      banner reads "TIGER BOOT" (was "GEOS BOOT"). The Kernal's scr_init clears to the desk grey (even rows $55, odd $AA),
      not white, so no white flash before the deskTop (as C64 GEOS).
      Window shadow kept (the user agreed, 2026-11-01): it frees only 2 px, icons are byte-aligned. For label room:
      Done 2026-11-01: dt_wrap splits a name wider than DT_LBL_W (52) at its last space that fits (else where the width
      runs out); a second line still too wide ends in "...". Rows: icons at y 41 and 83, label lines 9 apart; dog-ear
      now 14x14 at y 124..137, page number baseline 133. (C64 GEOS lets a wide name run over its neighbours': the user's
      screenshot.) Test disk adds "MMMMMMMMMMMMMMMM" and "Address Bk 1990"; mkrbf's root directory is 4 sectors.
      Clock (the user, 2026-11-01): two-digit hour as C64 GEOS ("01:05 PM"); the box sits 2 px of desk apart from the
      menu bar. Then (the user, 2026-11-01): the bar shows "MM/DD/YY hh:MM" (the year in, AM/PM out: a 24-hour option
      comes with Settings); a click opens the clock window: weekday, "November 1, 2026", "hh:MM AM/PM" and an analog
      face (60-sided circle, hour ticks, 2-px hands; DrawLine from a 16-entry quarter-sine table, no bitmap). Weekday by
      Sakamoto's method reduced for 2000-2099. Carries to the CoCo 3 (Apple II GEOS has no clock at all).
      Done 2026-11-01 with the header icons: a live second hand while the clock window is open. Plan: the window's DB_USR_ROUTINE hooks appMain; when the Kernal's
      seconds change, erase the old second hand (DrawLine with C clear), draw the new one (1 px, full radius), and
      redraw the minute and hour hands (and the minute hand moves on the minute); unhook when the dialog closes.
    - **Window stretched and font-aware layout (the user, 2026-11-01):** the window starts at x 0 (two pixels more room),
      icon columns evenly 56 apart (byte columns 2, 9, 16, 23: centres 24, 80, 136, 192), labels kept inside x 2..215.
      The deskTop measures instead of assuming BSW 8: dt_layout sizes the menu bar from its titles (the Kernal gives
      each 4 + width + 3) and the clock box takes the rest (date and time if they fit, else the time); the info line
      uses "K bytes used/free" when it fits, else "K used/free"; desk labels (printer, trash, drives) are boxed to their
      text by dt_lbl_at; "Drive B" becomes "B" when too wide. Selection is Apple II GEOS's: the icon inverted and the
      name reversed (no bold, no dashed outline: same width either way). Test build with the 2-pixel font:
      make SYSFONT=fonts/bsw9w.txt BUILD=build/wide (geos-wide.dsk for the user).
    - **Priorities (the user, 2026-10-31):** TIGER itself in working order first. geoWrite, geoPaint and the other large
      apps are on the design doc's "Apps to port" list, not milestones. The GeoWrite/GeoPaint entries on the test disk
      are placeholders made by mkdsk; replace them with the real small apps as those arrive.

31. DONE 2026-11-02: **managers out of the Kernal (step 1 of the user's order).** Disk cache cut to 3 sectors
    ($9200-$94FF; a plain sector buffer, no swap bypass: the user, "the cache shouldn't care about 8k blocks"); the
    memory manager now sits at $9500-$97FF (the Kernal image loads from $9500, entry still $9800); virtual memory's
    calls are the "VM Manager" module (apps/vmmgr.asm) loaded into the free pool on the first VM call by stubs in
    kernal/vmstub.asm and freed by EnterDeskTop; it reaches Kernal internals through build/coco2/ksyms.inc
    (tools/ksyms.py, from the listing). Verified: VM Test with a 64K swap file, "every byte came back right", then
    back to the deskTop. Kernal free: low 1,485, high 164. Still to move: the disk driver (I/O manager), as a separate
    driver section. Next in the user's order: item 5 (Clock, Input, Display panels), swapped-disk prompt, clock
    catch-up during disk I/O, file selector (DBGETFILES), TigerWrite.

## File selector: Apple II GEOS's (the user, 2026-11-02)
The user: use Apple II GEOS's file selector, since it knows subdirectories (ProDOS), as RBF does. From the Apple II
GEOS manual (geoPaint chapter, pages 5-4/5-5):
- **Path line** at the top of the list: a folder icon, the drive letter and the path ("B /WORK"). Clicking the folder
  icon goes up one folder; double-clicking it goes to the top folder.
- **List:** folders (with a small folder icon) and the files that match the program's type/class, in the current
  folder; up to **64** entries; scroll arrows under the list. Click selects; double-click opens (a file) or enters (a
  folder); Open does the same for the selected line.
- **Buttons:** Open, Disk (a new disk in this drive: reread), Drive (next drive), Cancel.
- **Create/Save version:** the same box with "Filename:" under the list; it lists folders only (to choose where the
  file goes) and ENTER makes the file there.
- TIGER additions: the keyboard standard (arrows, ENTER, typing a letter jumps to the first name starting with it,
  SHIFT+BREAK = ESC cancels); laid out for 256 pixels across. Replaces the 2026-10-30 DBGETFILES (5 rows, no folders).
  Where it lives (Kernal or a module loaded on demand) decided when built, by Kernal space.
- **BUILT 2026-11-02** (apps/fsel.asm, the module "File Selector", 2K + 1.2K list; the Kernal's old 5-row picker
  removed: high part 350 -> 1,527 bytes free). The Kernal loads it when a box with DBGETFILES is drawn (modstub
  fs_desc: X = x, A = y, U -> the caller's r5, r7, r10, saved by DoDlgBox since loading overwrites them) and lets it
  go in RstrFrmDialogue; hooks: db_ret (OPEN or OK with a folder selected: into it, the box stays), db_key (its keys
  first), RstrFrmDialogue (Cancel puts the drive and folder back). 124 x 89 pixels, the same place as GEOS's list
  (the deskTop's box: list at 4,4, Open and Cancel at column 17):
  - path line: a drive box ("A:"; click: the next drive, or with one drive the disk read again), a folder icon
    (click: the folder above, with the one we came from selected; double-click: the top folder), the folder's name
    (the disk's name at the top; found by the folder's descriptor in its parent's directory: 3-4 sector reads).
  - list: 6 rows of 12, folders first (with a folder icon), then the files whose GEOS type is r7L (TIGER: $FF = every
    file; NOT_GEOS = plain OS-9 / RS-DOS files only) and whose class starts with r10's string (if r10 is not 0); up
    to 64 (GDE_MAX raised from 32 to 64). Scroll bar: arrows, a grey track (click above/below the thumb: a page),
    the thumb. Selection redraws only the two rows unless it scrolls.
  - keys: UP/DOWN, RIGHT enters a folder, LEFT goes up, a letter or digit selects the next name starting with it
    (the box's O/C/D letter shortcuts give way to this), ENTER = Open, BREAK/SHIFT+BREAK = Cancel.
  - the selected file's name goes into (r5) at once, "" for a folder; double-click on a file ends the box with OPEN.
  - the deskTop's file > open (nothing selected) uses it with r7L = $FF and puts its own drive and folder back
    afterwards, since its window still shows them.
  - test disk: a "Documents" folder (SampleDoc, Notes, and a "Letters" folder inside: To Ann, To the Club);
    tools/mkrbf.py add_dir(name, items) makes folders.
  - Verified in the simulator: list, folders in and out (mouse and keys), letter jump with scrolling, Open of a
    file in a folder (deskTop then looks for its application there), drive B with an RS-DOS disk and with no disk,
    Cancel back to the first folder, the box opened a second time.
  - Known: listing is slow, ~12 s for the 31-entry boot disk in the simulator (two sector reads per entry: the
    descriptor and block 0, each waiting up to a revolution); the deskTop pays the same. The cure is the I/O
    manager (track reads, a larger cache) or keeping the GEOS type in the directory entry. Not yet: the Create/Save
    version ("Filename:", folders only), "No disk" shown for an empty drive.

## Files from outside GEOS (the user, 2026-11-02)
- **deskTop:** files that are not TIGER/GEOS files show as their own system's. DONE 2026-11-02 for OS-9: the Kernal's
  Get1stDirEntry/GetNxtDirEntry now return plain RBF files too (type NOT_GEOS; CBM type $82 and OFF_GSTRUC_TYPE = the
  module's type/language byte when the file starts with an OS-9 module header $87CD, else $81; date from FD.DAT; size
  in blocks); no extra disk read (the Kernal already reads each file's first sector). Icons (art/icons.py): os9file
  (data), os9prog (program module, type $1x), os9mod (any other module: driver, descriptor, subroutine...). KERNAL now
  shows on the boot disk as an OS-9 file (C64 GEOS shows its GEOS / GEOS BOOT files too). Test disk: read.me, dir,
  scdrv; Budget and Photo samples dropped to stay at the 32-file listing cap.
- **File selector:** presents foreign files the way Linux and Windows do with files from outside their own world:
  listed (with a plain file icon), opened only by programs that ask for them.
- **RS-DOS disks: reader DONE 2026-11-02 (read-only).** kernal/rsdos.asm (low part): rbf_mount takes a disk whose
  LSN 0 is not an RBF descriptor (DD.SPT and DD.TKS = 18) as RS-DOS (rs_fs; 35 x 18, one side, double-stepped in an
  80-track drive as RBF disks are); OpenDisk checks the allocation table (track 17 sector 2) and names the disk
  "RS-DOS"; Get1stDirEntry/GetNxtDirEntry/FindFile return the directory (track 17 sectors 3-11) as "NAME.EXT" entries,
  CBM type $83, OFF_GSTRUC_TYPE = the RS-DOS type (+$80 ASCII), size in sectors from the granule chain; CalcBlksFree
  counts free granules. Writes refused (WR_PR_ON: rs_ro in Delete/Rename/Move/MakeDir, and rbf_write_lsn); the deskTop
  says "This disk can only be read: TIGER does not write RS-DOS disks yet." Icons: rsbas, rsdata, rsbin, rstext
  (BAS/DAT/BIN/TXT bands). File Info: kind, binary/ASCII, size, "Date/Timestamp not available" (the user: worded for any file system
  without dates, naming no OS). Test disk: tools/mkrsdos.py
  (simboot --disk2). Still to do: reading RS-DOS files (File Copy to a TIGER disk), writing.
- **options > BASIC (DONE 2026-11-02; GEOS 128's options menu: RESET, then BASIC; the user's screenshot):** RESET
  stays TIGER's warm restart (CLEAR+R); BASIC (no shortcut) asks first ("Leave TIGER for RS-DOS (BASIC)?"), then
  interrupts off, drive motors off, RSTFLG cleared (cold start), SAM back to map type 0 (ROMs), JMP [$FFFE]: Color
  BASIC / Disk BASIC starts cold. Nothing to flush: TIGER's disk cache is write-through. GEOS 128 also has set clock,
  shortcuts and BOOT there (TIGER: clock settings in System Settings, BOOT in the disk menu).
- **Sizes (the user, 2026-11-02):** every file's size in K, MB or GB, the same for GEOS, OS-9 and RS-DOS files (File
  Info: one decimal under 10 of a unit, rounded up: "0.3K", "8.8K", "152K", "4.8MB").
- Kernal space: getstr.asm (text input) moved to the low part, below the bus hole, when the high part filled (the
  user's suggestion). Now low 319 free, high 592 free.
- FindFile on a plain file now sets CBM type $81/$82 and the module type as GetNxtDirEntry does (was $82 always).
- **Convert (like C64 GEOS's "convert" for Commodore disks):** an option to make an OS-9 disk a TIGER disk by adding
  TIGER's metadata (the .swap stub and GEOS headers where wanted), OS-9 files left as they are.
- **Listing cap: 64 everywhere (2026-11-02).** GetNxtDirEntry (GDE_MAX), the file selector and the deskTop hold 64
  entries per folder (8 pages). The user asked whether 32 came from ProDOS or C64 DOS: no, it was TIGER's own memory
  budget (the 1541 directory holds 144, ProDOS's top directory 51 and its folders any number, C64 GEOS's DBGETFILES
  15). The deskTop's icon cache ($8700, 2K) still holds 32 icons: file i uses place i & 31; the first 32 files'
  icons are read with the listing, a later file's when its page is first shown (dt_get_icon, from its header's
  track/sector kept in dt_hdr), taking the place of the file 32 away, which reads its own again when shown (about
  1.5 s for a page of 8). dt_icv: 0 not read, 1 cached, 2 none (built-in icon). The deskTop grew by 850 bytes (names,
  types, header pointers for 64) to 15.7K. Test disk: 40 files (Budget, Photo, Memo 1/2, Shopping List, Recipes,
  Draft, Logo added). Verified: page 5's icons read when shown, page 1's read again after.

## Future (CoCo 3): CoCo 2 256x192 programs (the user, 2026-11-02)
- A full-screen 256x192 program written with TIGER's calls, run on a CoCo 3, must not use the CoCo 3's VDG-compatible
  256x192 mode. The user's idea was to simulate it on 320x192x4 unless the GIME had a native 256-wide 4-colour mode.
- **Decided:** it does (confirmed: the GIME lists 256 wide at 2, 4 or 16 colours, at 192, 200 or 225 lines), and the
  user adopts it for CoCo 2 programs' backward compatibility on the CoCo 3 (the user: "if I was certain of a 256x192
  GIME mode, I would have jumped on the idea"). 256x200x4 with the program's 192 rows centred keeps the 200-line
  rule. The driver turns each 1-bit byte into two 2-bit bytes through a 256-entry
  table: artifact pairs 00/11 black/white, 01/10 blue/orange (by phase), so clean orange and blue with no NTSC
  fringing, on RGB too; the palette matches CoCo 2 shades, or black and white. Screen 6K -> 12K.
- Exact for programs that draw only through TIGER calls. Programs writing screen RAM directly need a hidden 1-bit
  copy translated where it changed (too slow for the whole screen every frame): rule for "clean on both": draw
  through TIGER or report the changed area.
- **Decided (the user, 2026-11-02): Claude's remapping as suggested, letterboxed** (256 inside the frame, borders left
  and right; no stretching).
- **The colour phase belongs to the program (the user):** the red/blue (artifact phase) choice is part of the app's
  state, not only a system setting: a pixel pair that shows blue on the CoCo 2 shows blue on the CoCo 3. The CoCo 3
  driver builds its 1-bit to 2-bit table from the program's phase (01 and 10 swap with it), and a program that
  switches phase while running gets the table rebuilt and the screen retranslated.

## Display panel (the user, 2026-11-02)
- The planned **Display** panel of System Settings (name kept: the user) takes options > artifact colors
  (the options menu then: RESET, BASIC).
- The panel adapts to the machine: on a CoCo 3 it shows the CoCo 3's choices. It does not know the hardware itself:
  it asks the loaded **video driver** (CoCo 2 VDG driver, CoCo 3 GIME driver) for the settings it offers and what
  each needs (CoCo 2: black and white or artifact colour, phase; CoCo 3: mode, palette, monitor RGB/composite, and
  the 256-wide letterbox for CoCo 2 programs), and hands the choices back to the driver.
- Why (the user): no RAM spent on settings a platform does not need; each driver carries only its own.

## Input panel and input drivers (decided with the user, 2026-11-02)
- **The keyboard mouse stays universal, in the Kernal** (about 120 bytes: the check in the keyboard scan, the five keys
  read by the pointer code, the key table). Every CoCo has the same keyboard matrix, so nothing is platform-specific;
  a loadable driver would cost more than the code; and it is the rescue path (CLEAR+@ must work when a mouse or
  joystick is missing or its driver fails to load). The pointer engine (acceleration, drawing) stays universal too.
- **Pointing devices are drivers:** joystick, hi-res joystick adapter, CoCo Max pad, serial mouse (docket), CoCo 3
  options.
- **The Input panel follows the Display pattern:** a fixed part from the Kernal (keyboard-mouse keys, key repeat) and
  a device part supplied by the loaded input driver (only what that device needs: speed, calibration...).

## Order of work (the user, 2026-11-02, latest)
1. Managers out of the Kernal (memory manager and VM: done; the disk driver / I/O manager still to move).
2. System Settings panels: **Clock DONE 2026-11-02** (apps/clock.asm, a SYSTEM desk accessory "Clock", second row of
   the System Settings box). Redrawn the same day after the user found the first layout "busy", from GS/OS's Time
   panel and the Mac's Date & Time (the user's examples; BeOS's up/down arrows): one narrow column, the time in a
   box ("05:42 PM") and the date in a box ("Nov 02 2026", the month by name, in the order chosen), each with
   up/down arrows at its right; a line; radio buttons MM/DD/YY, DD/MM/YY, YY-MM-DD and 12-hour, 24-hour; a line;
   Cancel, OK. Click a number (or LEFT/RIGHT) to choose it, the arrows or UP/DOWN change it (AM/PM flips the hour
   by 12); the day is kept within its month (Feb 29 in years divisible by 4). OK sets the clock only if a number changed (seconds to 0) and saves the format in clkFmt
   ($85D3) and TIGER Prefs byte 7 on drive A (the Kernal's cf_load reads it at start-up; 0 = 12-hour MM/DD/YY). The
   deskTop's bar and clock window follow clkFmt. Then Input and Display with the driver-settings interface.
3. Swapped-disk "put it back" prompt: DONE 2026-11-02. 4. Clock catch-up during disk I/O. 5. File selector (Apple II GEOS's).
6. Stream registers (v0-v1, VM data side).
   **After the selector (the user, 2026-11-02, from the GEOS parity review):** (1) the file selector, (2) stream
   registers and far calls, (3) GEOS font files and a modernised overall look after the original mockups, with
   4-colour icons (black, white, orange, blue) that still read on a 2-colour screen (each colour a texture in black
   and white: one drawing for both), (4) a printer driver. Importing C64 GEOS files: parked for now.
   Parity (2026-11-02): 157/170 jump-table entries (missing: GEOS 128 80-column and colour calls, back-RAM block
   calls, SetMsePic; the RAM-expansion calls are stubs until VM step 4); deskTop lacks print and the view modes;
   no printer drivers, one input driver, system font only; apps: Calculator and Notepad real, the rest placeholders.
   **The modernised look, 2026-11-03 (the user: "the original look as a selectable theme for both the coco 2 and
   3"):** Display has a "Look:" choice, Classic GEOS or TIGER, kept in vidCfg+4 = **uiTheme** ($85DA, TIGER
   Prefs byte 28; **0 Classic, 1 TIGER since 2026-11-07**: the user, "default to the Classic geos theme until the
   modern theme can be finished"; the branches were flipped, so old Prefs files now open Classic too). Both CoCos read the same byte. In TIGER's look: the menu bar has one
   separator, after the first title (geos); submenus have no lines between items and a 2-pixel shadow (RecoverMenu
   restores it); DoDlgBox boxes have rounded corners (db_round; the corner beside the shadow stays square); window
   title bars are plain white with the title white on a black box; the deskTop's window has rounded corners. The
   Kernal's new **TitleBar** call (TIGER jump table; r0 title, r2L/r2H rows, r3/r4 columns; baseline r2H-2) draws a
   title bar in the chosen look, and the Calculator, Notepad, Drives, Clock, Swap Files and the settings panels
   (panel.inc) use it. The deskTop redraws itself when the look changes (dt_vseen+4). Still to do: the button
   shadows and the bold default button from the mockups, the 4-colour icons, the deskTop's footer (the capacity bar
   and "1 / 2" page count from the mockup), rounded corners on the desk accessories' windows.
   **2026-11-03, from the user's testing:** settings panels (panel.inc) that run past the Cancel/OK buttons flow
   onto more pages, turned with a dog-ear in the bottom left corner (the Display panel in color mode: two pages).
   A 40-track double-sided disk for testers: `make build/coco2/geos360.dsk` (kernal360, a 32K swap file).
   **2026-11-03 (the user): programs must run on a stock 64K CoCo, using swap where needed; on a CoCo 3, Level I
   uses only its RAM** (a MOOH-style driver over the GIME's MMU: virtual-memory.md section 13). Level 2 takes the
   CoCo 3's other features. Before this, TIGER mistook a CoCo 3 for a MOOH at start-up and hung after the boot dots.
   **Drive A is the boot disk's kind (2026-11-03, the user's XRoar test):** the 40 x 2 disk showed drive A as
   80-track 3 1/2" and did not read right. cf_boot (util.asm) opens the boot disk as the widest kind (LSN 0 is on
   track 0, side 0 either way), works out its kind from DD.TOT and DD.FMT (a side's sectors: up to 630 35 tracks,
   up to 720 40 tracks, else 80 tracks taken as 3 1/2"), opens it again with that kind, then reads TIGER Prefs,
   which no longer changes drive A's kind. One drive by default (the user): cf_dflt, cf_valid and the TIGER Prefs
   mkdsk writes. The image now covers $FEEE-$FEFF with jumps to the $0100 vectors, as a CoCo 3's BASIC keeps there.
   **CoCo 3 "0 files", fixed 2026-11-03:** found by testing old builds in XRoar's CoCo 3 (the user: an Oct 31
   build listed the files): it began with 933ae50 (Nov 1), whose deskTop opens utilDrive when diskChanged is set.
   Nothing cleared $85A0-$85B5 at start-up; a CoCo 2's RAM happened to start at 0, a CoCo 3's does not, so the
   deskTop opened a garbage drive. cf_boot now clears diskChanged..kmsOn, vidFull and vidQuit. geos156.dsk no longer has room for every module.
   **Disk folders (the user, 2026-11-03):** the root holds System (the deskTop, modules, drivers, panels,
   utilities, TIGER Prefs, fonts, System Info), Storage (drivers kept dormant, turned on from Settings: empty for
   now), Applications (programs and accessories: Calculator, Notepad, Fonts, VM Test; optional) and USER (the
   user's home: Notepad Notes, the Trash folder), plus the hidden .KERNAL (the boot loader's f_name) and .swap. The
   stub files are gone (sample documents, Documents, read.me, dir, Hello, Screen Test); VM Test stays for testers.
   Kernal: FindFile looks in the current folder, then System, USER and Applications in the root (a PATH:
   ff_sub/ff_path/ff_dir in files.asm); FindFTypes adds System and Applications to the current folder (as GEOS's
   looks through the whole disk). Start-up (cf_boot) opens USER as drive A's folder; the deskTop shows it with
   "USER" in its path. The deskTop's appls and geos (accessories) menus come from FindFTypes into DT_APNM/DT_DANM
   ($8B00-$8BDC); its icon cache is 16 icons ($8700-$8AFF). kernal/start.asm (low part) holds cc3_init and
   cf_boot. Still to do: the deskTop's delete moving files into USER/Trash, and Storage's drivers in Settings.
   **CoCo 3 double speed** (the user, 2026-11-03): cc3_init sets SAM R1 ($FFD9), 1.79 MHz; dk_spin waits twice as
   many turns there. System Info: "RAM:" is the machine's (64K, 128K, 512K); "Workspace:" the program space
   (n K free of 19K) on its own line (the user: "64K, 0K free of 19K" did not add up at a glance).
7. **GeoBASIC / TigerBASIC** (the user: "something ambitious and taxing to the system"), replacing TigerWrite as the
   test app: a GEOS-style BASIC (C64 geoBASIC writes GEOS programs with menus, icons and dialogs), able to exchange
   programs with C64 geoBASIC (the project goal). Taxes everything: editor, tokenizer and interpreter, its own
   floating point (the Color BASIC ROM is switched out in all-RAM mode), graphics, menus, dialogs, files, and large
   programs in virtual memory (stream registers, SWI3 far calls).
   **More freedom than C64 geoBASIC (the user, 2026-11-02):** compiled TigerBASIC programs get all of the virtual
   addressing agreed above (segments, far calls, data pages) done for them by the compiler and linker: the user
   writes plain BASIC and never deals with pages.

## Fixes from the user's test, 2026-11-02 (evening)
- **Menus dead after a disk reread (Clock OK, disk > open, any panel that sets diskChanged):** the Kernal's pointer
  flag m_on IS GEOS's mouseOn (SET_MSE_ON, SET_MENUON, SET_ICONSON); MouseUp stored $80 there, clearing the menu and
  icon bits whenever the deskTop drew its drive icons (dt_tbmp: MouseOff/MouseUp). MouseUp/MouseOff/ClearMouseMode/
  StartMouseMode now set or clear bit 7 only.
- **Clock panel:** only the changed number (and what follows from it: hour with AM/PM, the day with the month) is
  redrawn, not both boxes; a full redraw only when the format changes. Interrupts restored with PULS CC (ANDCC #$AF
  had unmasked FIRQ, which TIGER keeps off).
- **Clock window:** a "Set Clock" button (as TIGER info's System Info button) opens the Clock panel; the "Set: geos >
  Settings > Clock" note is gone. Button pictures: dtbutton.inc now holds db_sysinfo and db_setclk.
- **System Info:** labels right-aligned so the colons line up, values in one column ("Kernal: TIGER 0.2, Level 1").
- **Menus are generated:** apps/desktop/dtmenus.inc comes from tools/mkmenus.py; the options menu's BASIC item is now
  in the generator (a hand edit would have been lost).
- **Trash icon redrawn (DONE 2026-11-02; the user: the old one looked like a scribble):** lid with handle and rim,
  a tapered can, four straight ribs, in the 1-pixel set's style. The printer icon stays (the user: "perfect").

## Display panel and the CoCo 2 video driver (DONE 2026-11-02; docs/drivers.md)
- kernal/modstub.asm replaces vmstub.asm: one loader for modules loaded on first use (descriptor: handle, routine
  count, name, routines); the VM Manager and the video driver ("Video", apps/video.asm) use it; EnterDeskTop lets
  them go (md_unload_all, which first brings back the GUI if a program left a full-screen mode on).
- New TIGER calls: VidSettings, VidApply, VidModes, VidFull (A = PMODE 0-3, B = colour set), VidGUI, VidPhase.
  Full screen: nothing of GEOS shows; CLEAR+BREAK always returns (the keyboard sets vidQuit, the frame interrupt
  returns to vid_exit: VidGUI, EnterDeskTop). Test app "Screen Test" (apps/fstest.asm): PMODE 3 bands, any key the
  next PMODE, ENTER VidGUI, CLEAR+BREAK. Verified in the simulator (SAM/VDG modes, back to the deskTop).
- Display panel (apps/display.asm + apps/panel.inc, the table-driven panel): Screen: Black and white / Color mode;
  in color mode only, a swatch "This box looks: Blue / Red". Saved in TIGER Prefs 24-31 (vidCfg). options >
  artifact colors removed (mkmenus.py); act_calib gone; the boot question (dt_boot_calibrate) asks in color mode
  after every power-up or reset (the Kernal forgets the phase at each start), 30 s then blue.
- **StartAppl now pushes MainLoop** before jumping to a program, as GEOS does: a program's start-up ends with RTS
  into MainLoop (it went nowhere before; programs so far ended with EnterDeskTop).
- INV_PARAM (17): TIGER error for a value a call cannot take. Test disk: "MMMMMMMMMMMMMMMM", Letter and Address Bk
  1990 samples dropped (32-entry listing cap).
- Fix (the user's test): choosing Blue/Red changed nothing (the phase only set GEOS patterns 10/34, which nothing
  drew with). Color mode now draws the desk solid blue with pattern 10 and the deskTop redraws on any mode or phase
  change. Added Green (CSS 0), after DeskMate's screen choices (color, green, inverse, color-swapped); inverse later.
- **Background (DONE 2026-11-02, the user: "color tiles that eat very little memory ... wrapped endlessly"):**
  Display shows a row of tiles (GEOS's 8x8 patterns, already in the Kernal: no new memory); the one chosen is the
  desk. Black and white / green: grey, dots, sparse dots, diamonds, grid, bricks, weave, white (vidCfg+2); color
  mode: blue, orange (the phase's), stripes, black, grid, white (vidCfg+3). Panel kind ST_TILES (6); the swatch
  question now sits on its label's line; the panel window is 16..190 high.
- **The keyboard mouse's speed is its own (the user, 2026-11-02):** InpApply sets kmsSpd (inpCfg+10..12), not
  m_min/m_acc/m_max, which stay the joystick's (its driver will set them); the pointer code picks the set by what
  moved it this frame (m_joy). Verified: same keys, kmsSpd raised: the pointer goes further; the joystick's values
  unchanged. Double-click speed left the Keyboard Mouse panel: it goes to the pointing device's panel. The panel
  now holds the keys, "Mouse speed" and the key repeat (speed, delay).
- **Renamed Keyboard Mouse (the user, 2026-11-02):** the keyboard mouse is the Kernal's, so its panel stands apart
  from the joystick / mouse controls, which get their own panel from the input driver later (not a tab). File and
  title "Keyboard Mouse", the icon the four arrow keys, the label in two lines in the Settings box.
- **Input panel (DONE 2026-11-02; apps/input.asm; the user: speed settings as GS/OS and the Mac):** keyboard-mouse
  keys (five boxes: click one, press the new key; BREAK keeps it), then "Slow ... Fast" rows for pointer speed,
  double-click and key repeat, "Long ... Short" for the repeat delay. The Kernal keeps them in inpCfg ($85DE, TIGER
  Prefs 8-23; kmsKeys moved there) and the new call InpApply turns the levels into m_min/m_acc/m_max, kb_delay,
  kb_rate and dblClkTime (the double-click time was a constant in the Kernal and the deskTop). Applied at start-up.
  New panel kinds: SCALE (3), KEYS (4), CAPTION (7). The joystick port and other device settings come with the
  input driver (not yet split out of the Kernal). Test disk: scdrv sample dropped (32-entry cap: raise it soon).
- **Panels redraw only what changed (the user, 2026-11-02: a background click redrew the whole Display panel):**
  each noted control knows its kind; a click redraws only its setting's buttons, frames or key boxes (h_redo); the
  whole panel only when another setting is shown for some value of it (p_dep: Display's Screen). The key-box hint
  sits on a fixed line over the buttons. Rule for later work: redraw the changed area, not the whole window.
- **Naming (the user, 2026-11-02: "we've surpassed original GEOS"):** the system is TIGER (the disk too); the GS-09
  tag is gone: the about box reads "TIGER LEVEL I"; deskTop info and System Info say "TIGER Level I".
- **Swapped-disk prompt (DONE 2026-11-02):** when the VM Manager needs a swap file whose disk is not in its drive
  (another disk's ID, none, unreadable) it asks "Put back the disk from drive B: it holds swapped memory." with OK
  (look again, as often as needed) and Cancel (the call fails: DEV_NOT_FOUND). The pool keeps no disk name, so it
  names the drive. Verified with VM Test: the question, OK after the disk is back (all bytes right), Cancel (error 13).
- **Clock catch-up during disk I/O (DONE 2026-11-02):** measured, not estimated: the wait for the sector (up to a
  revolution) now runs with interrupts on; dk_xfer polls for the first DRQ (24 cycles at most to take the byte),
  masks, and arms HALT within 19 cycles, before the second byte; the ~8 ms transfer is under one frame and the
  PIA holds that frame. While polling (dk_live) the frame interrupt only counts the tick and the clock. A first
  byte lost to the interrupt (a turn is 12 frames, so it would repeat) is retried the old way (dkx_safe) without
  re-homing. Boot: 70 s simulated, clock 12:01:08 (was 12:00:39), 0 lost bytes; VM Test 240 s: 12:03:57, 194
  writes, 7 first-byte misses retried.
- **Compatibility direction (the user, 2026-11-02):** TIGER no longer needs code that could run on a real 6502 GEOS;
  sources from the C64/128/Apple II versions can be taken from, but backporting TIGER is not a goal. The bar: API
  compatible with the GEOS 2.0/2.1 spec (C64/128/Apple II); beyond that, push forward.
- File selector: DONE 2026-11-02 (see "File selector: Apple II GEOS's").
- deskTop 64 files: DONE 2026-11-02. Stream registers v0/v1 (VGetByte, VPutByte, VRead, VWrite, VFlush): DONE
  2026-11-02, see docs/virtual-memory.md section 10. modstub.asm moved to the Kernal's high part (low part was down
  to 55 bytes free; now low 680, high 868).
- MOOH (the user, 2026-11-02: Tormod Volden's 512K cartridge with a CoCo 3-style MMU, emulated in XRoar, "cart mooh"):
  next, as virtual memory's RAM tier, since GeoBASIC may need it for testing. From XRoar's mooh.c: 64 x 8K blocks;
  task registers $FFA0-$FFA7 / $FFA8-$FFAF (6 bits), $FF90 bit 6 MMU on, bit 3 constant RAM ($FE00-$FEFF and
  vectors from block $3F), $FF91 bit 0 task; block $3F in segments 0-6 = the CoCo's own RAM; $E000-$FEFF always
  cartridge RAM with the MMU on; the VDG sees only the CoCo's RAM; 65SPI (SD card) at $FF6C-$FF6F; flash ROM banks
  via $FF64. Detect by writing and reading back $FFA0 (the task registers read back; $FF90/$FF91 do not).
- MOOH: DONE 2026-11-02 as virtual memory's RAM tier (docs/virtual-memory.md section 11): detected at start-up,
  the Kernal's $E000-$FEFF in block $3E, 62 blocks as the first swap slots, copies through a free 8K window
  (mooh_xfer). simboot.py --mooh models it. Test in XRoar: `-cart mooh` (needs a cartridge ROM per XRoar's manual).
- Window registers (VMPage, VMSync) and far calls (SWI3): DONE 2026-11-03 (docs/virtual-memory.md section 12).
- System Info (2026-11-03, the user): MOOH RAM shown as "Extra RAM", swap only for swap files; a "Hardware" list
  (floppy controller, Multi-Pak with its slot, MOOH; the printer later; scrolls when it outgrows three lines).
  Future, recorded in docs/drivers.md section 6: an extended desktop driver (movable and minimisable windows) loaded
  with a MOOH or from Settings, never on a 64K CoCo.
- System Info is a desk accessory of its own (DESK_ACC, in the geos menu after Calculator and Notepad; the user,
  2026-11-03: it grows); TIGER info's button and the Settings icon still open it.
- System Info pages (dog-ear; page 2 the hardware, each Multi-Pak slot's ROM and floppy controller): DONE 2026-11-03
  (docs/drivers.md). File Selector shrunk to fit beside the 64-file deskTop again (2 bytes spare).
- **Fonts (2026-11-03, the user: fonts first; free fonts converted plus an importer; then: GEOS's own fonts recreated
  under their names and IDs, so documents find them).** tools/geosfonts.py makes GEOS font files (VLIR, type FONT,
  record = point size; header $80 ID, $82 (ID << 6) | size, $61 record lengths) from the Cronyx X11 bitmap fonts
  (fonts/cronyx/, with their licence: free to use, modify, distribute and sell, keeping the notice):
  California (ID 2, from Helvetica) and Roma (ID 3, from Times) at 10 12 14 18 24, and TIGER's own Manx (ID 600,
  from Courier) at 12 14 18. Still to recreate: University 1, Dwinelle 4, Cory 5, Tolman 6, Bubble 7, Fontknox 8,
  Harmon 9, Mykonos 10, Boalt 11, Stadium 12, Tilden 13, Evans 14, Durant 15, Telegraph 16, Superb 17, Bowditch 18,
  Ormond 19, Elmwood 20, Hearst 21, Channing 23, Putnam 24, LeConte 25 (drawn, as no free equivalents exist for
  most). `geosfonts.py import IMAGE.d64... OUT.dsk` copies the GEOS fonts on the user's own C64 disks onto a TIGER
  data disk (never part of the build). "Fonts" desk accessory: one page per font file (dog-ear), each size in its
  own face. Font file icon: a page with "Aa".
  Kernal fixes found with it: ReadRecord of a record longer than a sector read the wrong sectors after the first (D
  held the count, not the LSN); PutDecimal printed a zero after the first digit as the next table entry ("600" as
  "610"); PutChar draws glyphs wider than 17 pixels in 16-pixel strips (the cell code writes 24 bits).
  Known: the Fonts page takes ~40 s to draw in the simulator (each record read from disk); 24 pt does not fit on
  the page.
- Then: fonts and the modern look, printer, TigerBASIC.
- (was) Next: the Input panel (ONOFF, NUMBER, KEYS kinds; keyboard-mouse keys, key repeat, pointer speed; the joystick
  driver's part).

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

## File window (the user, 2026-10-31)
- RBF subdirectories show as folder icons, as on modern systems (already in the design notes); double-click opens them, the title shows "disk / folder".
- Paging vs scrolling: keep GEOS's pages as the default (they suit low-memory machines: only one page of icons is held and drawn), and offer a scrolling file window as an option, at least on Level 2 (scroll bar, smooth or row-by-row scrolling of the icon grid). A Preferences choice: "Pages (traditional)" or "Scroll".

## Direction of compatibility (the user, 2026-10-31)
- GEOS code is ported to the CoCo/CoCo 3, never back. TIGER is GEOS-compatible at the base (API, file headers, standard documents) and its own thing above it (RBF, modules, colour icons). Don't spend effort making TIGER-specific things fit a C64/C128; standard documents still exchange both ways. In the design doc's goals.

## Icons (the user, 2026-10-31)
- **Decided, 640 wide:** icons drawn double-width, 48x21 (each pixel of the stored 24x21 doubled across), 8 per row. The user reviewed the test sheets (tools/icongrid.py, GEOS 128 icons at true 4:3 proportions): the GIME's 640 pixels are shaped like the C128 VDC's, and 48x21 looked correct. Design doc updated.
- **Decided, 256x192:** a hand-touched 16x20 icon set for TIGER's own files (keeps the 320 layout, 5 per row, as BSW 8 does for fonts); C64 files without one get their header icon scaled down automatically. TIGER apps' 24x21 header icon only needs to be valid, not polished: nobody is likely to move CoCo software to a C64/C128. Design doc updated.
- Wait and see before deciding icon sizes per mode: render test sheets of the GEOS 24x21 icons (as is, doubled across, and redrawn) in each mode and judge them in XRoar/MAME on a CoCo 2 and a CoCo 3. The VDC's letterboxed look may be what made GEOS 128 stretch its icons; the CoCo 3's 640x200 is closer to EGA/CGA-style narrow pixels (Windows 1.x, GeoWorks), so it may want icons designed for that shape rather than plain doubling.
- Settled so far: the stored icon stays GEOS's 24x21 (file exchange); an optional TIGER record may carry mode-specific icons; the file grid should be worked out from the window width (slot = icon or two-line label + gap), not fixed at 4x2.

- Reference look (the user, 2026-10-31, KDE Dolphin screenshot): icons of different sizes and widths still read as uniform because each sits centred in a fixed slot with its label wrapped below; footer bar with "N folders, N files (size)", a zoom slider (icon scaler) and "N GB free" on the right. A note for the icon/UI pass, not a decision.
- Clock (the user, 2026-10-31; look decided in step 30): make the clock run - a software clock from the 60 Hz VSYNC, as OS-9 Level 1 does on the CoCo (the C64/C128 count with the CIA's time-of-day clock, also lost at power-off); GEOS's date/time variables updated by the Kernal, set by the user (Preferences / at boot), forgotten at power-off. RTC hardware (SmartWatch, CoCo SDC, DriveWire) is a goal, not a requirement. Make up for frames missed while disk I/O masks the IRQ (count the time per sector). Look at GEOS's 40-column clock (date and time) and decide between that and time only at 256x192.
- Kernal audit when time allows (the user): check every jump table entry for real behaviour against the GEOS 128 reference, not just presence (157 of 170 entries have a routine; the 13 GEOS 128 additions have none; some present ones are stubs, e.g. the REU calls).

## Visual reference (the user, 2026-10-31)
- https://lloydalexandre.com/2020/04/20/random-retro-using-geos-in-2020/ - clean GEOS 2.0 screenshots, C64 (VICE) and
  C128 80-column side by side: first boot deskTop (date and time at top right: the clock to match), geos menu, info
  boxes, select printer/input, Preference Manager (both), file info, view by size/date, geoWrite (both), Photo Manager,
  Notes, Configure 2.0. Use for the clock, the deskTop pass and Settings (what GEOS put where).
- https://www.zimmers.net/geos/index.html - long-running GEOS fan site (the user, 2026-10-31): GEOS FAQ, geoProjects
  (third-party apps), a pictures page (screenshots), and geoDeveloper information. Check the pictures and developer
  pages when drawing icons, doing the deskTop pass, and auditing the Kernal.

## Docket: other disk formats (the user, 2026-10-31)
- OS-9 / NitrOS-9 disks: native (same RBF file system; the DeskMate disk already reads). Files can be read and copied,
  not run (OS-9 programs need OS-9's system calls; no compatibility layer). Files without a GEOS header get generic
  icons by kind (module, text, data).
- RS-DOS: a file-system module the file manager loads only when an RS-DOS disk is in a drive (directory on track 17,
  68-byte granule table, 32-byte entries; under 1K of code plus one sector buffer). The storage manager tells the
  formats apart (RBF describes itself in LSN 0; RS-DOS has its directory on track 17). Read and write.
- **Space is always shown in K**, whatever the file system (the user): an RS-DOS granule is 2304 bytes (2.25K), but the
  deskTop footer, file info and the shell report K, never granules.

## Docket: CoCo 2 RAM expansions beyond 64K (the user's Easter egg, 2026-10-31)
- **Undocumented feature** (the user): left out of the user manual and Settings; it simply works when the board is
  there (About and `mem` show the larger RAM). Kept in these internal notes and the source comments so it is maintained.
- Third-party banked RAM boards for the CoCo 1/2 (128K and up). Support them through a bank driver under the memory
  manager, one per board's banking scheme, found by a probe at boot (write/read patterns in each bank, restore after).
- The banks are physical RAM to the system (the user): the memory manager counts them as RAM (About and `mem` show
  e.g. 256K), places objects in them and maps (or copies) an object into the 64K view when it is locked, as the CoCo 3
  MMU pages are used. Order of placement: main RAM, then banked RAM, then swap on disk only when both are full.
  A RAM disk can be carved from them by choice. Code from the banks later if a board allows it.
- To do first: research which boards existed and how they bank (the user's reference folder, CoCo magazines,
  coco3.com / Color Computer archive); MAME/XRoar support for them decides what can be tested.

## Docket: the beep (the user, 2026-10-31)
- Not written yet. A TIGER call Beep (TIGER jump table; GEOS has none - C64 apps poke the SID), in the hardware I/O
  manager's sound driver. Use the single-bit sound output (PIA1 PB1, $FF22 bit 1, with the sound enable $FF23 bit 3):
  the 6-bit DAC is shared with joystick reading (mouse.asm uses it as the comparator threshold), so a beep on the DAC
  would disturb the pointer; the 1-bit output does not. Square wave timed in software (a few hundred Hz, ~0.1 s), or
  driven from the timer interrupt so the pointer keeps moving. Used for errors, refused clicks, dialogs, games.
  Settings > Sound: on/off, pitch, length; later the DAC/Speech-Sound Pak for richer sound.

## Docket: serial mouse driver (the user, 2026-10-31)
- A hardware I/O manager input driver for a standard PC serial mouse (Microsoft protocol, 1200 baud, 7N1; 3-byte packets)
  on the CoCo's built-in serial (bitbanger) port, read in software; only the receive line is needed (plus the mouse's
  power, which PC serial mice draw from RTS/DTR: check what the CoCo port can supply, an adapter may be needed).
  Frees both joystick ports for game controllers; same interface as the other input drivers (absolute/delta mode).
- Also on the RS-232 Pak (the user): its 6551 ACIA is a hardware UART with a DB-25 and full RTS/DTR, so it powers a
  serial mouse properly and receives by interrupt, with no software bit timing; the better of the two when present.
  The Pak needs a Multi-Pak alongside the disk controller (one cartridge slot); slot switching is the Kernal's.
- Not the cassette port (one AC-coupled input bit through an audio comparator). A cassette-port mouse would need a
  microcontroller adapter sending movements as cassette-style tones: a possible hardware project, not planned.

## Disk formatter and runtime disks (the user, 2026-10-31)
- Formatter: in the deskTop's disk menu and a drive's context menu; the work is in the storage manager (the shell and
  apps use the same call). Makes: TIGER data disk (RBF, NitrOS-9 readable), TIGER system disk (boot track, Kernal,
  DESK TOP), RS-DOS disk. Options: drive type from the drive settings (35/40/80 tracks, sides), volume name, swap
  partition none/8/16/24/32K, quick (LSN 0, bitmap, root) or full (write, verify, mark bad sectors). Extra confirm for
  the boot disk; a clear message for write-protected disks. Open: one-drive system-disk copying (swaps).
- **Runtime boot disk** (the user): a disk that boots a stripped-down TIGER straight into one app, no deskTop, so people
  can make self-booting games and utilities independent of the main OS, as CoCo games like Cave Walker and King's
  Quest III shipped on self-booting disks. Contents: boot track, Kernal, only the managers and drivers the app needs, the
  app as auto-start (GEOS's AUTO_EXEC file type). The formatter offers "Make runtime disk" for a chosen app. The
  TIGER runtime must be freely redistributable for this. On quit: restart the app, or ask for a TIGER system disk.
  A game that needs more RAM gets a swap partition on its runtime disk, chosen by the developer (8-32K on a floppy);
  the memory manager is on the disk and uses it as on a system disk, so the game sees the bigger machine.

## TIGER logo (the user, 2026-11-01)
- The logo: a tiger print in a rounded box or a circle (the user's original idea); orange and black work in artifact
  colour and the print still reads in black and white. Candidates in art/logo3.py (A box/vertical, B circle/
  vertical, C box/diagonal, D circle/stripes from the sides), each 16 -> 4 (CoCo 3) -> CoCo 2 artifact -> 2 colours.
  **Picked: B, circle with vertical stripes** (the user, 2026-11-01). In the About box (black and white, from
  `art/logo3.py ... chosen`, which also prints the bitmap); the CoCo 2 artifact version is drawn at its own
  resolution (logo_art) so the stripes stay one colour pixel wide. Hand polish later (stray single pixels).
  **Vector master** (the user, 2026-11-01): cocogeos/art/logo/tiger-logo.svg (colour, orange gradient) and
  tiger-logo-bw.svg, made by art/logo_svg.py, which also rasterizes every screen version from the SVG (Chromium via
  Playwright) into logo_sheet.png and logo_bw.inc. Small rasters straight from the SVG need hand hinting (stray
  edge pixels); the About box keeps the hand-tuned art/logo3.py bitmap until a hinted one replaces it.
- The stylized mask from the early test screen (kernal/gtest.asm logo_tiger; art/logo2.py colours it: orange head,
  black ears and marks, in a white rounded frame) is not the logo: it is the basis for an icon (e.g. the system disk
  or the About/TIGER icon).

## Apple II GEOS reference (the user, 2026-11-01; refs/apple2geos/a2geos-01..11.png)
Apple II GEOS runs at 280x192 (the CoCo 2's 256x192 is close), black and white, so its deskTop is the nearest model:
- File window: title is the folder path ("/GEOS.BOOT/SYSTEM") with an up-arrow box (parent folder) at the left and a
  close box at the right; the info line sits at the TOP under the title: "7 files   130 K bytes used   10 K bytes
  free"; the bottom holds only the page dog-ear (bottom left) and the page number (centred).
- List views (by size/type/date/name): rows "name  33 K  System File" with an up/down scroll box at the bottom: the
  list view scrolls, the icon view pages.
- Folders shown as folder icons (SYSTEM): matches TIGER's RBF folders.
- Drives: right column, small disk icon, disk name below, reverse for the current one - as TIGER's new column.
- Printer bottom left labelled with the printer AND the interface ("Panasonic" / "7 Bit Parallel"); trash bottom
  right drawn as a waste basket.
- Menus: geos, appls (application list), file, folder, view, disk, options, with keyboard shortcuts shown in the
  menus (open, duplicate, rename, delete, info, print; folder create, goto, browse; view by icon/size/type/date/
  name, appls, desk accs; disk open, close, rename, copy, verify, erase, format, BOOT; options select printer,
  interface, input, CLOCK, aux drv, RESET). "select clock" picks a clock driver ("Soft Clock") - the same idea as
  TIGER's software clock / RTC drivers.
- geoWrite (560-wide double hi-res): menu bar geos, appls, file, edit, options, page, font, style.
- Disk images (the user found them, 2026-11-01): https://mirrors.apple2.org.za/ftp.apple.asimov.net/images/masters/other_os/gui/geos/
  - "GEOS Master System.hdv" (982 KB, ProDOS hard-disk image, likely the whole system), geosd1s1-d4s2.dsk (the
  eight 140K system/application sides), the Creativity disks (fonts, international fonts, clip art, geoFile and
  geoCalc), an applications demo, GEOS-FullServicePack (CD-ROM edition, 115 MB). The cloud shell cannot download
  them (allowlist); the user attached the master system, the 8 disk sides and the first Creativity (fonts) disk
  (refs/apple2geos/disks/, not in git). **tools/prodos.py** reads them (.hdv/.po block order and 140K .dsk in DOS
  order; ls / get). Findings: GEOS file types are ProDOS types $80-$8D ($80 system/data, $81 desk
  accessory, $82 application, $83 data, $84 font, $85 printer driver, $86 input driver, $87 aux driver, $8B clock
  driver, $8C interface driver, $8D text grabber), the ProDOS aux field points to the GEOS header block, whose layout
  is C64 GEOS's (icon 3 bytes x 21 at +4 with $BF, class at +$4D, author at +$61): the same 24x21 icons.
  All 34 distinct file icons: refs/apple2geos/a2geos-icons.png. The system font was not found in GEOS.KERNAL as a
  plain font record (probably loaded elsewhere); the Creativity disk has 21 GEOS fonts (type $84, VLIR) to study.
  Also Creativity disk 1 side 2 (international fonts: UK, French, German, Spanish variants of Roma, University ...,
  in folders), disk 2 side 1 (clip art albums: Lg Graphics, Art Gallery, Faces, Symbols, Zodiac; more fonts) and
  disk 2 side 2 (geoCalc and geoFile templates; more fonts): for the font manager, Photo Scraps/albums and the
  geoCalc/geoFile formats later. Folders on a GEOS disk, as TIGER plans.
  Full Service Pack (CD-ROM edition, A.P.P.L.E.), refs/apple2geos/docs/ (not in git): the same 8 disk sides plus
  "Geos User's Manual.pdf" (285 pages, scanned, no text layer: OCR before searching), Read Me 1st/2nd, Box Covers.
  Its note: Apple II GEOS was released as freeware by Breadbox Software in August 2003 (freeware, not public domain;
  the collection may not be reproduced without permission) - fine as a study reference, nothing copied into TIGER.
  Drivers on the master disk mirror TIGER's plan: clock drivers (Soft Clock, ThunderClock, NoSlot ...), input
  (Mouse, Joystick, Keyboard Input), printer + interface split, aux drivers (RAM disks).

## Default icon set (the user, 2026-10-31: TIGER's own, better than GEOS's)
- TIGER ships its own original default set (GEOS's artwork is also Berkeley Softworks' copyright; C64 files keep showing
  their own header icons). Drawn to the decided rules: 4 colours reducing to black and white; 16x20 at 256, 24x21 at 320,
  doubled at 640; one outline weight and light direction. DeskMate is not the style guide (the user: it had only 6
  icons); it only showed that good artifact-colour icons are possible.
- Needed: drives (floppy single/double-sided, hard drive, SD/CoCo SDC, DriveWire, RAM disk), trash empty/full, printer,
  folder, system disk; file types (application, desk accessory, generic document, text, picture, font, printer/input
  driver, system file, OS-9 module, BASIC program, RS-DOS file, Commodore file, unknown); dialog symbols (info, warning,
  error, question).
- Process: Claude drafts sheets at true size per mode for the user to judge, then they go into a TIGER icon file.

## Drives (the user, 2026-10-31)
- **Drive icons as in GEOS:** the drive letter goes inside the icon; the label under it is the disk's name ("DRIVE B" with a "?" icon only when the drive's disk is unknown). The current deskTop labels them "Drive B"; fix in the icon/UI pass.
- **How many drives:** GEOS has the user set the drive count and types in Configure. The CoCo's WD1793 controller has no "drive present" signal either, so TIGER does the same: drive count and types in Configure/Preferences, default one drive. Optional "detect" button: select the drive, motor on, RESTORE; a present drive reports track 0 quickly, an absent one ends in a seek error after 255 steps (about 1.5 s per missing drive), so detection runs only on request, never at every boot. Index pulses tell "disk inserted" but cannot tell an empty drive from a missing one. Double-sided drives use the fourth select line as the side select, so at most three double-sided drives (as OS-9 does).

## Preferences to build later (agreed with the user)
- Pointer shape: Classic (default), Modern A, Modern B. Pointer style: halo (default) | inverting (XOR).
- Key repeat delay/rate, pointer min/accel/max speed, colour fringe phase, caps lock default, possibly CPU double speed.

## OS-9 references (the user, 2026-10-31)
- refs/os9docs/: OS9_L2_Technical_Reference.pdf (+ .txt, searchable), OS9_L1_Tandy.pdf (668 pages) and OS9_L2_Multi-Vue.pdf
  (239 pages); the last two are scans without a text layer (OCR them before searching). Not in git (size).
- Use them for ideas only: TIGER is API-compatible with GEOS, not a Unix-like system like OS-9/NitrOS-9 (the user).
  Ideas worth taking: the module directory and module format (already used for apps), the I/O manager / driver /
  device descriptor split (a model for TIGER's drivers), how Level 2 drives the GIME's MMU registers (mechanics only:
  TIGER's model stays the design doc's EMS-style sliding window over a virtual address space, not OS-9's per-process
  8K maps),
  Multi-Vue's window and mouse handling (Level 2 UI reference).

## Later (final stretch)
- Tiger-print wallpaper for every video mode, deskTop background only; wallpaper is welcome (GDOS64's aesthetic was the problem); crisp GEOS-style stripes and dither; mock up bold and quiet styles for CoCo 2 B&W, CoCo 2 artifact colour, CoCo 3 320x16, CoCo 3 640x4. On-by-default is the user's choice after the mockups.
- Extra tracks (e.g. 37 tracks) and a drive head "hammer" test.
- **A command shell for both levels (the user, 2026-10-31):** a geoShell-style terminal app (C64 GEOS had geoShell), Unix/OS-9 flavoured: ls/dir, cd (RBF subdirectories), cp, mv, rm, mkdir, cat, run apps, format, drive and swap commands, redirection to files, simple scripts. An ordinary TIGER app built on the Kernal API; Level 2 can use the GIME's hardware text mode for a fast 80-column view. Brainstorm 2026-10-31 (the user): a showcase like chess, not a priority; a Unix/Linux/BSD feel (prompt, ls, cd, pwd, cp, mv, rm, cat, mkdir, ps-style listings); for irony's sake the IBM PC font (code page 437 glyphs, box drawing) - use a freely licensed recreation (e.g. the Px437 fonts of the Ultimate Oldschool PC Font Pack, CC BY-SA), not IBM's ROM font. 8x8 cells give 80 columns at 640. On the CoCo 2 (the user): 64 columns (4x8 font) or 40 columns (6x8 cells, 240 of the 256 pixels) instead of 32; the column count is a terminal setting. 6- and 4-pixel cells are not byte-aligned, so text is drawn with shifts (slower than 8x8 but fine for a terminal); both fringe in artifact colour, so the terminal draws in black and white. CP437 box glyphs can be drawn at 6x8; at 4x8 they are rough.

## Mockups (design canvas)
- CoCo2-2line board approved. Still to bring the CoCo 3 boards in line (printer bottom left, two-line labels, drives A-D). Show the smaller dialog shadow on the boards.

## Known issues (from testing)
- **System Info page 2 showed page 1's last line (0.501): FIXED 0.502** (11 lines a page, inside the cleared area).
- **0.501 hung on a CoCo 3 with a 6309: FIXED 0.505.** Reproduced in XRoar (`-machine-cpu 6309`): "Please insert the
  TIGER system disk". Cause: lsn_to_phys took the track with `TFR X,A`; a 6309 moves a 16-bit register's HIGH byte
  into A (the low one into B), a 6809 the low byte into either, so every sector was read from track 0. Now `TFR
  X,D / TFR B,A`. No other mixed-size TFR/EXG in the sources. XRoar CoCo 3 and CoCo 2 with a 6309: boot to the
  deskTop. (Not yet modelled in sim6809.py: a 6309 mode for these transfers would catch it in `make test`.)
- **CoCo 3 with a MOOH (0.6):** TIGER Level I uses the CoCo 3's own RAM (cc3_init: mmuKind 2) and never the MOOH's:
  the MOOH copies the GIME's MMU registers at the same addresses ($FFA0-$FFAF), so on a CoCo 3 its RAM cannot be
  told apart or used alongside (and Level I is to use only the CoCo 3's RAM: the user, 2026-11-03). System Info's
  "Extended RAM" on a CoCo 3 is the CoCo 3's own, marked internal; a MOOH is not counted. Said in the tester notes.
  (XRoar with a Multi-Pak holding a MOOH and RS-DOS did not boot DOS here: not checked further.)

## Future notes (the user, 2026-11-03)
- The RS-DOS disk reader (kernal/rsdos.asm) could move out of the Kernal into a driver module, unless its size
  does not matter.

## Rules to keep
- Memory: 6809 high-byte-first; files on disk low-byte-first.
- VSYNC window on CoCo 1/2: about 4,000 cycles after the field-sync interrupt.
- Each step ends with something testable; the user tests in XRoar (launchers) and MAME.
