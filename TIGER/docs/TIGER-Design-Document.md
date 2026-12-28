
# TIGER Design Document
2026-10-27, updated 2026-12-07
TIGER brings a GEOS-compatible desktop to the Tandy Color Computer 2 and 3, built as a native 6809 reimplementation of the GEOS API rather than a port of the 6502 code.

## Overview and goals
The C64 GEOS binaries are 6502 machine code and cannot run on the 6809, and emulating a 6502 at 0.89 MHz would be far too slow. Compatibility therefore means two things: CoCo apps that behave like their GEOS counterparts, and documents that move freely between the CoCo and Commodore machines.

**Direction of compatibility (2026-10-31).** Code and apps are assumed to move one way: GEOS software is ported to the CoCo 2 and CoCo 3, not back. TIGER stays compatible with GEOS at the base level (the API, file headers and standard document formats), and above that base it is free to become its own thing: RBF file system and folders, OS-9 modules, multi-colour and per-mode icons, wider screens. Nothing TIGER-specific has to be shaped so it can return to a C64 or C128 (anyone porting an app back would use that platform's own plentiful icons); standard documents (geoWrite, scraps, fonts, standard geoPaint) still exchange both ways.
**Goals**
- A responsive point-and-click GEOS desktop on a 64K CoCo 2.
- A fuller CoCo 3 version, related to the CoCo 2 version the way GEOS 128 relates to GEOS 64.
- geoWrite documents, Text and Photo Scraps and fonts readable and writable on both CoCo and Commodore machines.
- Pointer control by joystick, mouse or the Tandy Hi-Res Joystick Interface.
- Apps: small test apps first (a calculator, a Minesweeper-style game) to prove the API; the large apps (geoWrite, geoPaint, a 6809 geoAssembler, a geoBASIC-compatible interpreter) are on a list of apps to port once TIGER itself is in working order (2026-10-31).
- Bundled apps matching the GEOS core set: the deskTop, geoWrite, geoPaint and the desk accessories (Alarm Clock, Calculator, Note Pad, Photo Manager, Preference Manager, Text Manager). GEOS 2.0-level extras follow: geoSpell, geoMerge and a Text Grabber that imports files from CoCo word processors (plain ASCII text first, then DeskMate and Telewriter-64, then others such as Color Scripsit and VIP Writer, each format verified before its module is written; Max-10 import on the CoCo 3, since its graphical documents map well onto geoWrite's fonts and styles), with optional import of Commodore word processor formats (such as Paperclip and SpeedScript) on the CoCo 3, for files brought over through the PC converter. A terminal program is also bundled, as DeskMate bundled its Telecom program on both CoCos: it works through the serial driver with a modem or a modern WiFi modem for telnet BBSes, offers XMODEM file transfer, shows 80 columns at 640 wide on the CoCo 3 and 64×24 on the CoCo 2 with a 4×8-pixel font, as some CoCo 2 terminal programs did; that font fringes badly in artifact colour, so the terminal window draws in monochrome or warns the user.
- Self-hosting: TIGER can create and run its own programs, using the geoWrite editor with geoAssembler, geoLinker and later geoC and geoDebugger, plus geoBASIC for simpler programs. New apps carry a GEOS header, so the desktop launches them like any other app. The final milestone is TIGER rebuilding itself, Kernal included, from the same source tree used for PC cross-development, which requires the native assembler to stay compatible with LWTOOLS syntax and a boot-disk maker to write the result: the boot track for the DOS command, plus the loader file for Disk BASIC 1.0 machines, which lack DOS.

**Non-goals**
- Running Commodore GEOS binaries on the CoCo.
- Making TIGER apps, icons or other TIGER-specific features usable on a C64 or C128.
- Requiring users to install or learn OS-9.

Development and testing happen in MAME and XRoar; no physical CoCo hardware is currently available.

## Architecture
GEOS 128 is the single API specification: the CoCo 2 implements a slimmed-down subset and the CoCo 3 the full version, running on bare metal like the original GEOS, with NitrOS-9 kept as a possible alternative.
**One specification, two cousins**
- The CoCo 2 version relates to the CoCo 3 version as GEOS 64 relates to GEOS 128, and as OS-9 Level 1 relates to Level 2.
- GEOS 128 is largely a superset of GEOS 64, so the CoCo 2 loses nothing by starting there.
- CoCo 2 apps run unchanged on the CoCo 3. CoCo 3 apps may use banked memory, wider screens, more colours and FAT, and are not expected to run on a CoCo 2.
- A subset table records, for every GEOS 128 routine, whether the CoCo 2 implements it fully, as a stub, or not at all.
- System flags tell apps which machine and screen mode they run on, as GEOS 128 does, so apps check for features rather than assume them.

Alternative: **NitrOS-9 underneath**
- NitrOS-9 Level 1 on the CoCo 2, Level 2 on the CoCo 3, trimmed to a custom boot file.
- It supplies the disk drivers, the RBF file system, position-independent module loading and the Level 1/Level 2 split.
- Precedent: Tandy's graphical DeskMate ran on OS-9 Level 1 on the CoCo 2, and the CoCo 3 DeskMate grew from it. Commercial titles such as the Disney games also shipped on minimal OS-9 boots.
- OS-9 points DP at each process's data area, a natural home for the GEOS r0–r15 pseudo-registers.
- A thin platform-services layer (memory, file I/O, input, video, timers) sits between the GEOS code and the OS, keeping a standalone Kernal possible if the memory test fails.

**Chosen****: bare-metal GEOS Kernal**
- A standalone 6809 Kernal owns the machine, as GEOS does on the C64 and C128, and boots from Disk BASIC.
- Pros: the most free memory on a 64K CoCo 2, full control of interrupts and pointer timing, and no OS overhead.
- Cons: floppy, DriveWire and CoCoSDC drivers, the file layer and a module loader must all be written from scratch.
- Files use TIGER's native file system, which is OS-9 RBF with the GEOS layer on top (see Files and data exchange); an OS-9-style module header still applies to loadable code.

Both options share everything else in this document: the GEOS 128 specification, the drivers above the hardware, the coding rules and the file formats.
**Boot and distribution**
1. The user inserts the disk and types DOS in Disk Extended Color BASIC.
2. The TIGER Kernal boots from the boot track.
3. The GEOS desktop starts.

Everything ships on one disk, an RBF volume (see Files and data exchange). Disk BASIC 1.0 machines, which lack the DOS command, boot from a small separate RS-DOS helper disk holding a loader file, since an RBF volume has no RS-DOS directory for one to live in.
**Responsiveness**
The pointer always comes first; app work waits.
- The pointer moves and redraws in the 60 Hz interrupt, so it stays smooth while apps work.
- Clicked items highlight before their action runs. Slow I/O such as printing, serial transfers, sound and disk flushes runs as background driver tasks, so it no longer holds up the GUI.
- Apps run in short chunks through MainLoop, which is cooperative, as on the C64 and C128.
- Disk access freezes the pointer briefly; a busy pointer, cached directory and header blocks, and multi-sector reads soften it.
- CPU speed: the CoCo 3 runs at its official 1.79 MHz by default. On the CoCo 2, full double speed breaks the display and is never used; the address-dependent speed-up (POKE 65495,0) is fast for ROM only, so it gains TIGER, which runs in all-RAM mode, next to nothing (2026-12-27); it is not used. Disk transfers always drop back to normal speed.

Priority order, on both machines:
1. Time-critical driver interrupts that would lose data if delayed: serial receive, and a sector transfer in progress.
2. The pointer, in the vertical-sync interrupt.
3. Screen redraws and visual feedback: menus, dialogs, background-buffer restores, and window scrolling.
4. App work, in MainLoop.
5. Deferrable background tasks (print spooling, delayed-write flushes, read-ahead), which pause while a redraw is pending.

## Drivers
All hardware access goes through swappable drivers, part of the bare-metal Kernal; nothing above them touches the 6847, GIME, SAM or PIAs.
**CoCo 2 video driver design**
The Kernal's GEOS graphics routines (HorizontalLine, Rectangle, BitmapUp, PutChar, ImprintRectangle, RecoverRectangle and the rest) are thin wrappers over a small set of fast driver primitives, so the GEOS API is unchanged. The CoCo 2 driver supports PMODE 4 only, in black and white or artifact colour; PMODE 3 is left out to avoid complexity.

| Group | Entry points |
| --- | --- |
| Setup | Initialise, shut down, get device info (width, height, bytes per row, colours, pixel shape), set logical colour table |
| Lines and areas | Horizontal, vertical and diagonal lines; fill, frame and invert rectangle |
| Bitmaps and text | Draw compacted bitmap with clipping; draw font glyph with style (bold, italic, underline, outline, reverse) |
| Buffers | Copy rectangle between screen and background buffer; scroll a rectangle |
| Pixels | Draw point, test point |
| Pointer and sprites | Show, hide, move, set image; software sprites |
| Display | Select display page (page flipping); wait for vertical sync |

- Draw targets follow GEOS's display-buffer flag: screen, background buffer, or both.
- Colours are patterns: in a 1-bit mode each logical colour becomes an 8×8 pattern for the current mode (dithers in black and white, pixel-pair patterns in artifact colour, with the orange/blue phase applied). GEOS's 32 fill patterns use the same fill routine.
- Clipping to a Kernal-set rectangle, with 16-bit X coordinates.
- In artifact mode, text is always drawn in plain black and white.
- Speed (about 3K of code and tables): a 192-entry row-address table (384 bytes); edge-mask tables for span ends with whole bytes written by STD or PSHU; the pattern row computed once per line; glyphs shifted with rotate instructions, with a pre-shifted system-font cache as a later option.
- Diagonal lines plot pixel by pixel, as in GEOS's DrawLine; not optimised early.
- Pointer: an 8×12 arrow with mask, drawn in the vertical-sync interrupt with a 36-byte save-under; drawing calls hide and redraw it only when they overlap it.
- Page flipping is optional, using a second 6K screen.

**Text and fonts**
Font handling is split as in GEOS, with the pixel work handed to the video driver. Apps call the GEOS text routines through the Kernal, exactly as on a C64.
- The Kernal: loads a point size from a font's VLIR record (LoadCharSet); keeps the current font, size and style; includes the system font; measures characters and strings; lays text out along a line and breaks lines in dialogs; and provides PutChar, PutString, GetCharWidth and GetString with keyboard input for text fields.
- The font in use is locked in the free pool so it is never swapped while drawing; other sizes load on demand and can be cached.
- The video driver: takes one character's bitmap from the font strip, shifts it into position and draws it, applying bold, italic, underline, outline and reverse as it goes. Styles live in the driver, unlike C64 GEOS, so they stay on the fastest path and each mode can handle them properly; artifact mode always draws text in plain black and white.
- The font format stays GEOS's own: a header with height, baseline and an offset table, plus one long bitmap strip. C64 fonts therefore work unchanged, and the open-source recreations match it.

**Icons in the driver**
- GEOS icon tables give each icon's horizontal position in bytes, so icons are always byte-aligned and always take the driver's fastest path. TIGER keeps the format exactly.
- Icons use GEOS's compacted bitmap format, drawn by the same routine as BitmapUp.
- A clicked icon inverts briefly, as in GEOS; the deskTop's selection box is drawn on top.
- Every GEOS file header keeps its 24×21 monochrome icon for C64 compatibility. TIGER apps add a 16×20 CoCo 2 icon, and colour icons for the CoCo 3, in a record of the file. Files from a C64 without them get their header icon scaled down automatically until a TIGER version exists. TIGER apps' own 24×21 header icon only has to be valid, not carefully drawn: CoCo software is unlikely ever to be moved to a C64 or C128, so matching artwork in that direction would be wasted effort (2026-10-31).
- In black-and-white mode the driver draws a halo from the icon's mask as it draws, so icon files need no separate version. The halo colour contrasts with what lies underneath: before drawing, the driver counts the black pixels in the area under the icon (a 16-byte nibble table makes this quick) and draws a white halo over mostly dark backgrounds and a black halo over mostly light ones. Inverting each pixel individually was rejected because on a 50% dither the inverted halo is still a 50% dither and disappears. In four-colour modes the same test uses brightness. The test runs every time an icon is drawn, so it works on any background, including a user's own dithered wallpaper. For busy wallpapers the choice can be made per 8×8 cell instead of per icon, so each part of the halo contrasts with what is directly beneath it. A wallpaper costs no extra memory on the deskTop: it is drawn into the background buffer only, while icons and the file window go to the screen only, so moved icons and closed windows are restored by copying from the background buffer. After a menu or dialog restores its area, the deskTop redraws the icons beneath from its icon cache. Other apps use the background buffer for themselves, so the wallpaper is reloaded from disk or swap on returning to the deskTop. XOR drawing is used for things that move temporarily (the outline of an icon being dragged, selection rubber-bands, the text cursor), since drawing them twice restores the wallpaper exactly with no stored copy; it is not used for icons or windows themselves, which would look inverted against a busy wallpaper.
- The deskTop keeps decoded icons in the RAM cache, so redrawing a disk window does not re-read the disk.

**Video driver interface**
- Device info: width, height, bytes per row, colour depth. Apps lay out from these values and never assume a screen size.
- Primitives at line, rectangle and glyph level: lines, pattern fills, bitmap copies, font glyphs, screen-to-buffer copies. No per-pixel calls, which would be too slow at 0.89 MHz.
- Mode setup and teardown.

**Video modes**

| Machine | Mode | Resolution | Colours | Screen size | Role |
| --- | --- | --- | --- | --- | --- |
| CoCo 2 | PMODE 4 | 256×192 | 2 | 6K | Default: black and white |
| CoCo 2 | PMODE 4 artifact | 256×192 (colour areas 128 wide) | 4 on NTSC | 6K | Option, as in CoCo 2 DeskMate |
| CoCo 3 | GIME | 320×200 | 4 | 16K | Default on 128K machines; C64 width |
| CoCo 3 | GIME | 320×200 | 16 | 32K | Default on 512K machines; matches C64 and GEOS 128's 40-column mode |
| CoCo 3 | GIME | 640×200 | 4 | 32K | High resolution, like GEOS 128 80-column |

CoCo 3 modes may also run at 192 or 225 lines; 225 is optional because some monitors crop it. Artifact colour needs a orange/blue phase toggle, shows only black and white on PAL machines, and leaves text at full resolution.
**Display settings**
The user tells TIGER what display they have, because the computer cannot detect it.

| Machine | Setting | Why |
| --- | --- | --- |
| CoCo 2 | Artifact phase: orange/blue normal or swapped | The phase can change at power-up |
| CoCo 2 | Monochrome | PAL machines, monochrome monitors, or no colour fringing |
| CoCo 3 | Composite (TV) or RGB monitor | The same GIME palette values give different colours on each, so the driver keeps a palette table for each |
| CoCo 3 | Monochrome | Monochrome monitors |

- CoCo 2: a test image at every boot is mandatory, since the artifact phase can change at each power-up. The Kernal runs it while loading, before the desktop appears: it shows a coloured box and the user presses one key for orange or blue. Software cannot sense the phase, so a key press is needed; after a few seconds with no key, the Kernal uses the previous answer. The test is skipped in black-and-white mode, the default. CoCo 3: no test screen; on first boot a simple text-mode prompt asks only for the monitor type, composite or RGB. The default mode depends on memory, which TIGER detects at boot by probing the MMU pages: 512K or more defaults to 320×200 in 16 colours, matching the C64 screen and GEOS 128's 40-column default; 128K defaults to 320×200 in 4 colours, since a 16-colour screen and its background buffer would take about 64K. Users on any configuration can switch video modes in preferences. RGB users can switch to 640 wide; on composite, 640 stays selectable with a warning, since 640-wide text is hard to read on a TV or composite monitor. Composite or RGB is a preferences setting saved to the boot disk, since the display is consistent once set. The GIME produces both outputs but cannot tell which monitor is connected, so the setting chooses which palette table the driver loads, as Super Extended BASIC's PALETTE CMP and PALETTE RGB commands do.
- A key held during boot resets the display to a safe monochrome setting, in case the saved setting makes the screen unreadable.
- The setting can be changed at any time in preferences.

**Speed techniques (CoCo 2)**
- STD writes 16 pixels at once; PSHU/PULU block moves for fills and buffer restores.
- A 192-entry row-address table, plus precomputed masks and shift tables for unaligned edges.
- Byte-aligned fast paths, with menus and icons aligned on purpose.
- Dirty-rectangle redraws.

**Pointer**
A software sprite of about 16×8 pixels with save-under, drawn in the vertical-sync interrupt and hidden only when drawing overlaps it. GEOS 128's 80-column mode, which also lacks sprites, is the reference. The same approach carries to the CoCo 3.
**Input drivers**
Every input driver reports pointer X/Y and buttons; apps never know which device is attached.

| Driver | Method | Status |
| --- | --- | --- |
| Standard joystick | Snap to menus, icons and dialogs; velocity mode with smoothing and acceleration over documents | First to build |
| Joystick oversampling | Averages repeated reads to exploit pot jitter for finer steps | Optional; needs real hardware to validate |
| Hi-Res Joystick Interface | Timing-based absolute position | Later; check emulator support |
| Mouse and other hardware | Device-specific | Later |

The joystick driver reads one axis per frame, alternating X and Y, and checks buttons every frame. Snap mode takes its targets from the Kernal's menu and icon tables, so every app gets it automatically; a button or key toggles it off.
**Analog joystick refinement**
C64 GEOS drives the pointer from a digital joystick: eight directions, with speed ramping up the longer a direction is held. The CoCo's analog stick allows finer control:
- Pointer speed is proportional to how far the stick is pushed, so a gentle push gives slow, precise movement and a full push crosses the screen quickly.
- Movement follows the stick's actual angle, not just eight directions.
- A dead zone around centre stops drift, and a calibration step in preferences records each stick's centre and range, since worn potentiometers vary. Calibration takes a few seconds: the user spins the stick around its full circle, which records the range of each axis, then lets go, and the Kernal samples the resting position and its jitter to set the centre and the size of the dead zone. The centre is taken as the midpoint of the measured range rather than a fixed 32, since worn sticks rarely span exactly 0–63. If the resting position is far from that midpoint, the stick is not self-centring (as some Tandy joysticks are not), and the Kernal offers absolute mode, where the stick position maps to the pointer position with smoothing, instead of velocity mode.
- 64-step resolution is ample for this velocity mode, since the stick sets speed rather than position. 
    - The default is C64-style velocity mode, as in Commodore GEOS: push to move, gathering speed the longer the stick is held. The original one-button Tandy joysticks do not self-centre, but users instinctively pull the stick back to centre when the pointer keeps moving, so velocity stays the default for them too, with no prompt. For these sticks calibration sets a slightly wider dead zone, so the pointer stops reliably near centre; absolute mode remains available in the settings. With only 64 positions per axis, absolute mode relies on snap mode over menus and icons, arrow-key nudging, zoom in geoPaint, and optional oversampling for fine placement. Velocity mode applies to self-centring sticks.
- Delta mode, inspired by the CoCo game Double Back: the pointer moves by how much the stick moved since the last reading, multiplied by a gain that grows with the speed of the movement, like mouse acceleration. No calibration is needed, since only changes matter, and it works with non-centring sticks. Fast sweeps cover the screen; slow movements give fine, sub-step precision; when the stick reaches the edge of its travel, the user moves it back slowly, which barely moves the pointer, like lifting a mouse. A strong candidate for the default with the original joysticks, to be tested against absolute mode.
- Virtual positioning underlies every mode: the Kernal keeps the pointer position as a fixed-point value with a fractional part (for example 16-bit whole pixels plus 8 bits of fraction), and every input mode updates that virtual position; the screen pointer is its whole-pixel part. Small movements accumulate as fractions, so a slight push on a self-centring stick moves the pointer one pixel every few frames instead of not at all or in jumps, and delta mode gets sub-step precision. Because the virtual position is independent of the screen, it is rescaled cleanly when the video mode changes width.

**Pointer settings**
A pointer settings panel in Preferences offers every option, starting from the C64-style velocity default:
- Mode: velocity (default), absolute or delta.
- Speed and acceleration (velocity and delta); smoothing (absolute).
- Snap to menus, icons and dialog buttons, on or off.
- Calibrate: spin the stick, then release.
- Button options on the CoCo 3, such as the second button's role (for example toggling modes).
- Pointer appearance, such as size.

The input driver provides: initialise and shut down; poll, called from the vertical-sync interrupt (one axis per frame, alternating X and Y; buttons every frame; updates the virtual position); calibrate (records range, centre and dead zone, and detects self-centring); set mode and get capabilities (buttons, supported modes, resolution); and set snap targets (menu, icon and dialog rectangles from the Kernal). Mouse and Hi-Res Interface drivers use the same interface, offering absolute mode only.
**Buttons**
- One button is the baseline on every machine, matching CoCo 1 and 2 joysticks and GEOS's own one-button design. Every function works with one button plus the keyboard.
- The CoCo 3 reads a second button per port. TIGER uses it as an optional shortcut, never as the only way to do something: for example, toggling snap mode or acting as a double-click.
- Apps check the system flags to learn how many buttons are available.

**Keyboard**
The keyboard driver translates CoCo keys into GEOS-standard key codes, so apps behave the same on both machines. The CoCo 3 adds CTRL, ALT, F1 and F2, which the CoCo 1 and 2 lack; both lack the Commodore key that GEOS uses for menu shortcuts.

| GEOS needs | CoCo 3 | CoCo 2 |
| --- | --- | --- |
| Menu shortcut modifier (Commodore key) | ALT + letter | CLEAR + letter |
| Control key | CTRL | CLEAR, as in NitrOS-9 Level 1 |
| Cancel or escape | BREAK | BREAK |
| Backspace | Left arrow | Left arrow |
| Tab (geoWrite) | CTRL + I (the ASCII tab convention); SHIFT + right arrow as an alternative | CLEAR + I; SHIFT + right arrow as an alternative |
| Pointer nudge | Arrow keys in pointer mode | Arrow keys in pointer mode |
| Boot-time display reset | Hold SHIFT during boot | Hold SHIFT during boot |
| Extras | F1 and F2 as optional shortcuts, such as toggling snap mode | Not available |

- Everything works on the CoCo 2 keyboard; CTRL, ALT and the function keys are conveniences, never the only way to do something.
- The arrow keys move the text cursor in documents and nudge the pointer otherwise; a modifier or mode switch chooses.
- Shortcuts use at most two keys, since the CoCo keyboard matrix can misread some three-key combinations.
- Boot reset: early in boot, a prompt in the standard 32-column text mode (readable on any monitor) says to hold SHIFT for a safe display. Safe display is black-and-white PMODE 4 on a CoCo 2, and on a CoCo 3 320×200 with the composite palette and default GUI colours; the user then fixes settings in preferences. BREAK is avoided because Disk BASIC uses it; that Disk BASIC's DOS command ignores SHIFT while loading the boot track is to be confirmed in the emulators.

**Disk drivers**
TIGER provides its own floppy, DriveWire and CoCoSDC drivers, using NitrOS-9's drivers as reference code. The file-system layer works the same over all three.
Hard drives (SCSI or IDE interfaces) are ordinary disk drivers and make good swap volumes. Each disk driver declares whether it stalls the CPU with HALT; controllers that don't, such as CoCoSDC, can transfer whole chunks at once instead of one track per operation.
**Further driver classes**

| Class | Hardware | Purpose |
| --- | --- | --- |
| Sound | Speech/Sound Pak | Optional; apps check for it through system flags |
| Serial | RS-232 Pak, built-in bitbanger port | Modems, faster serial links, printers |
| Printer | Via the serial drivers | GEOS printer drivers; see Out-of-the-box hardware |

Cartridge-based devices are reached through the shared Multi-Pak slot routine.
**Out-of-the-box hardware**
The stock hardware of the period works with no extra drivers to find or install.

| Hardware | Driver | Notes |
| --- | --- | --- |
| Tandy joysticks | Standard joystick | Snap mode and velocity mode |
| Tandy Color Mouse | Mouse | Absolute position through the joystick port |
| Built-in serial (bitbanger) port | Serial | Software-timed; interrupts are masked while bits are sent |
| Tandy DMP-series dot-matrix printers | Tandy graphics-mode printer | Via the serial port |
| Epson-compatible printers | Epson ESC/P printer | Covers most parallel printers of the era |
| Floppy controller and drives | Disk | DriveWire also supported |

The CoCo has no parallel port, so parallel printers connect through a serial-to-parallel converter on the bitbanger port; TIGER treats them as serial printers.
**Printing**
- TIGER implements the standard GEOS printer driver interface, so geoWrite, geoPaint and other apps print through any driver without knowing the printer.
- Output goes in small batches with interrupts re-enabled between them, like the one-track rule for disks, so the pointer keeps moving.
- A progress dialog with a cancel button shows during printing.
- Higher baud rates are offered when the printer supports them.

Open point: which Tandy printer models share command sets, and whether any need their own driver.
**Background driver tasks**
Apps stay single-tasking, as in GEOS, but drivers run in the background as small interrupt-driven tasks, using the 6809's strengths.
- The 6809 offers three interrupt levels (NMI, IRQ, and the fast FIRQ), automatic saving of all registers on interrupt with RTI to restore them, two stack pointers (S and U) and reentrant code, so switching between small tasks costs only a few dozen cycles.
- A tiny scheduler runs driver tasks only. Each has a small stack and runs from the timer interrupt or its device's interrupt.

| Task | What it does |
| --- | --- |
| Serial receive | Buffers each character as it arrives, so the terminal never drops data |
| Print spooler | Prints in small chunks while the user keeps working, which C64 GEOS could not do |
| System beep | Generates the GEOS beep from an interrupt instead of a CPU loop, so the GUI keeps running during it; uses the single-bit sound output so it never disturbs the DAC that joystick reads rely on |
| Sound playback | Plays music on the Speech/Sound Pak or built-in sound while an app runs |
| Disk housekeeping | Delayed-write flushes and read-ahead when idle; truly in the background on CoCoSDC and hard drives, per-track pauses on HALT-based floppy controllers |
| Timers and alarms | Alarm Clock desk accessory and app timers |

Safety rules: driver tasks call only Kernal routines marked interrupt-safe, and shared data such as the disk cache is protected by briefly masking interrupts during updates.
Open point: interrupt routing differs by machine. On the CoCo 2, timing interrupts come from the PIAs and cartridges use FIRQ; on the CoCo 3, the GIME adds its own timer and routing options. Check against hardware documentation when designing the scheduler.

## Animation, sprites and scrolling
GEOS 128's 80-column mode is the basis: the VDC has no sprites, so GEOS 128 draws the pointer in software, and full app sprite support exists only in its 40-column mode. TIGER follows the same pattern, adding CoCo 3 extras on top. GEOS 128's 80-column mode emulates all eight sprites in software except colour and collision (Berkeley's GEOS 128 notes; verified 2026-11-07).
**Sprites**
- The software pointer is always provided.
- The base system draws the pointer, the dragged icon (sprite 1) and the text cursor in software; sprites 2-7 keep their settings but are not drawn (a TIGER choice: few GEOS programs use them). Correction 2026-11-07: GEOS 128's 80-column mode does emulate all eight sprites in software, "all the capabilities ... except for color and collision detection" (Berkeley's GEOS 128 notes); TIGER can do the same later if a program needs it. Icons are ordinary byte-aligned bitmaps, as in all GEOS versions. Software emulation of app sprites (GEOS sprites 1–7) may be added later as an optional extension.
- Drawing uses save-under. A C64-size 24×21 monochrome sprite is 63 bytes; with masking and shifting it costs an estimated few milliseconds per frame on a CoCo 2, so seven moving sprites would not fit a 16.7 ms frame.
- Speed-ups: pre-shifted images (eight copies per sprite), redrawing only sprites that moved, and 30 Hz updates in busy frames.
- CoCo 2: sprite images, pre-shifted copies and save-under buffers stay resident in RAM and are never swapped, for speed, unless a faster route is found.
- If sprite emulation is added later, realistic limits are the pointer plus two or three moving sprites at full rate on a CoCo 2 (each pre-shifted sprite with mask takes about 1.3K), more on a CoCo 3 at double speed.
- Collisions: a software bounding-box check replaces the C64's hardware collision detection.

**Animation**
- Page flipping: draw the next frame off-screen and switch the display at vertical sync. On the CoCo 3 the GIME changes the screen start address cheaply; on the CoCo 2 the SAM can do the same at the cost of a second 6K screen, so it is optional there.
- Animation ticks come from the vertical-sync interrupt via the background task scheduler, so speed is steady on both machines and CPU speeds.

**Scrolling**
- Inside windows (geoWrite pages, the geoPaint canvas): copy the window contents with PSHU/PULU block moves and draw only the newly exposed strip. Works on both machines.
- CoCo 2 full-screen: the SAM moves the screen start only in 512-byte steps (16 lines in PMODE 4), too coarse for smooth scrolling.
- CoCo 3 full-screen: the GIME's vertical offset allows smooth per-line vertical scrolling, and its horizontal offset feature allows sideways scrolling over a wider virtual screen. To verify against hardware documentation.

**Structure**
1. GEOS sprite API compatibility on both machines, software-emulated, with documented limits.
2. An extended animation API on the CoCo 3, in the GEOS 128 tradition: page flipping, hardware scrolling, and more and larger sprites, possibly in colour.
3. Optional page flipping on the CoCo 2 for apps willing to spend 6K.

**Games and runtime disks (2026-10-31)**
- Sprites and animation are an optional module of the display manager, loaded only by apps that use them, so the deskTop and ordinary apps pay nothing for them and a runtime game disk carries the module only if the game needs it.
- A runtime game disk boots without the deskTop, so its RAM goes to the game: on a CoCo 2 that is room for the second 6K screen (page flipping) and for resident sprite images, pre-shifted copies and save-under buffers.
- The swap partition on a game disk holds what can wait for the disk (levels, maps, music, title screens); sprites and the screens stay resident, as above. The memory manager decides, the game just locks objects.

Sprite timings are to be measured in MAME and XRoar.

## Screen layout
The CoCo 2 desktop is the C64 deskTop scaled to 256×192: 80% horizontally (256/320) and 96% vertically (192/200), icons and fonts included, so it keeps the C64's arrangement and 8 icons per page.
**Scaling approach**
- Layout positions are the C64 deskTop's, scaled by 0.8 across and 0.96 down.
- Icons: a 24-pixel C64 icon scales to about 19 pixels, which is not byte-aligned and draws slowly. The CoCo 2 icon set is therefore 16 pixels wide (2 bytes) by about 20 tall, converted once from the C64 artwork and touched up by hand, since automatic scaling of 1-bit art drops detail unevenly. This keeps the 320×200 layout (5 per row), as BSW 8 keeps BSW 9's proportions. Confirmed from the icon test sheets (2026-10-31): auto-scaled 16×20 loses fine detail ("128", "2.0"), and the full 24×21 would fit only 4 per row, larger than at 320. No scaling happens at run time.
- Fonts: text does not scale with coordinates, so the CoCo 2 uses a smaller system font, keeping labels and menus in proportion. A scaled layout with full-size text would not fit.
- Icon artwork avoids single-pixel vertical details, which fringe in four-colour mode.

**Regions (CoCo 2, approximate)**

| Region | Contents |
| --- | --- |
| Menu bar | Full width at the top, in the smaller system font |
| File window | 4×2 icons per page (8, as on the C64), page-turn corner, disk name |
| Drive icons | Up to four, since the CoCo supports four drives |
| Printer and trash | As on the C64 deskTop |
| Border strip | Parked files, as on the C64 deskTop |

A list view (names in rows with small icons) is an option for seeing more files per page. Dialogs are centred by the Kernal using the driver's screen size, not fixed C64 coordinates.
**CoCo 3**
- At 320×200 the C64 layout and full-size icons are used unchanged.
- At 640 wide (4 colours at most on the GIME), a wider file window shows 8 icons across, 16 per page in two rows with room for a third at 225 lines, in a smaller font. Because 640-wide pixels are half as wide as they are tall, icons are drawn double-width (48×21, the stored 24×21 icon with each pixel doubled across) so they keep their shape, as GEOS 128 did in 80-column mode. Confirmed from the icon test sheets (tools/icongrid.py, 2026-10-31): the GIME's 640-wide pixels have the same shape as the C128 VDC's, and 48×21 looked correct where plain 24×21 came out half-width.
- In 256×192 mode (for backward compatibility with CoCo 2 layouts) it uses the CoCo 2 icon set and font. The CoCo 3 version holds both icon sets in separate VLIR records and loads the one for the current mode.
- **CoCo 2 apps on the CoCo 3 (2026-10-31):** an app written to the API with no CoCo 2 tricks scales to 320 or 640 by itself (it lays out from the reported screen size). An app that is hardwired to 256×192 is shown inside a 320- or 640-wide mode instead: a 256×192 area centred in 320×200 (pixel for pixel, with a border), or in 640 wide with each pixel doubled across (512×192), its four artifact colours shown as real orange and blue from the GIME palette. The CoCo 3's own 256×192 artifact mode is the last resort only: on an RGB monitor it shows no artifact colour at all, so it is next to useless there. How a hardwired app is shown is a user option: **1:1 centred** (resolution-accurate, every app pixel one screen pixel, centred in 320 or 640 wide and in 200 or 225 lines, with a border), **doubled** (each pixel twice across at 640), or **scaled in steps** to fill more of the screen. Scaling is done by the video driver when it copies the app's 256×192 drawing to the screen, for the changed area only (not the whole screen each time), so the CoCo 3 keeps up; integer steps keep pixels even, other steps are offered where they look acceptable.

**Resolution-aware layout (decided 2026-12-19)**
The interface adjusts to the resolution without changing its look, as Windows 3.1 does from 640×480 to 1024×768. Nothing is enlarged: icons, fonts, buttons and window frames stay the same size, and a bigger screen gives more desk. 256×192 is the minimum and the only size on the Color Computer 1 and 2.
- **The size:** `scrWidth` ($85FB, a word) and `scrHeight` ($85FD) hold the screen's size. The Kernal sets them to 256×192 at start-up, and a video driver that changes mode sets them too. Programs read them and never assume a size.
- **The system lays itself out from them:**
  - **deskTop (0.764):** the drives' column and the Trash sit at the right edge, the Printer and the Trash at the bottom, and the clock at the top right. The menu bar runs to the clock (`dt_layout`).
  - **Later stages:** the disk window opening larger with more icons per row; dialogs centred on the real screen (Kernal, `DEF_DB_POS`); the File Selector; the Settings window.
- **Older programs** written for 256×192 keep a 256×192 area, as above (1:1 centred, doubled, or scaled in steps). A program that reads the size may use the whole screen.
- **Pixel shape:** at 256 and 320 wide the GIME's pixels are about the shape of the CoCo 2's, so the look carries over unchanged. At 512 and 640 wide they are half as wide, so bitmaps and text are drawn double-width (as above) to keep the look, while lines and frames may use the finer pixels.

**No direct screen access (decided 2026-12-19)**
Programs never read or write screen memory, on any machine. The **Display manager** owns the screen and stands between programs and the hardware, as DirectX does on Windows. Programs draw only through its calls, and the Display manager drives the video driver underneath. A program never calls the driver for drawing.
- **Layers:** program → Display manager (drawing, surfaces, the GUI's screen) → video driver (the hardware: "Video", drivers/video.asm, on every machine, and on a Color Computer 3 "GIME Video", drivers/video3.asm, loaded by it for a GIME screen) → VDG or GIME. The driver is the only code that knows where the screen is, how it is packed and how many colours it has; the Display manager asks it and does the rest.
- **The Display manager's calls** cover:
  - the Kernal's graphics routines as today (rectangles, patterns, lines, BitmapUp, text, the pointer);
  - modes (full screen and back to the GUI) and the palette;
  - copying a program's off-screen picture to the screen or a part of it (a blit), filling, scrolling and page flipping.
  - Screen addresses and block numbers are never handed to a program, so VidMap is not exported.
- **A whole picture or game screen:** a program builds it in its own memory and hands it to the Display manager.
- **Full-screen graphics (2026-12-19):** a program may take the whole screen in any mode the machine has (PMODE 0-4; the GIME's modes on a Color Computer 3), through the Display manager only: DM_FULL (the mode's record, no addresses), DM_GUI (back), DM_PALETTE, DM_FLIP (two screens) and DM_MODES. While it is on, DM_BLIT, DM_FILL, DM_SCROLL and DM_READ draw in that mode. CLEAR+BREAK always returns to the GUI. VidFull and VidGUI are the driver's, called only by the Display manager.
- **TigerDraw is the Display manager's shape layer (decided 2026-12-20).** The Display manager becomes one resident module built from TigerDraw: TigerDraw's engine (boxes, menus, focus, grey, the vector chrome) and the Display manager's calls (DM_BLIT, DM_FILL, DM_SCROLL, DM_READ, DM_FULL, DM_GUI, DM_PALETTE, DM_FLIP, DM_MODES, DM_VSYNC, moved out of the I/O Library) together. It stays loaded (a block of its own on a MOOH or Color Computer 3, the pool on 64K) and draws through the video driver, so the interface and programs follow one chain: program → Display manager (TigerDraw) → video driver → VDG or GIME. The Kernal keeps RoundBox and the stubs that reach it.
- **Why:** the same program then runs unchanged on the Color Computer 2's VDG, the GIME's modes and later hardware. The system can move the screen (out of the 64K map on a Color Computer 3), change its size (resolution-aware layout, above) and convert artifact colour, without programs knowing.
- **Moving over:** existing code that touches `SCREEN` directly moves to the Display manager's calls, each part by its owner.
  - System modules: Sprites, Toolkit, Swap Windows, Start-up, the deskTop's wallpaper, the panels' engine.
  - Applications: TigerPaint, TigerBASIC, TigerWRITE, Solitaire, the Infocom player, the DAF player.
  - Test programs (fstest, gimetest) may keep it, since they never go on distributed disks.

**The back screen packed (decided 2026-12-19)**
What lies under menus, dialog boxes and windows is kept packed, not as a plain copy. GUI screens pack well: the desk pattern repeats the same byte along a row, and window interiors are mostly white.
- **The packing:** a row-by-row run-length code. Each row is either "the same as the row above" or a list of runs and literal bytes. It is simple enough to pack as the area is saved and unpack as it is put back.
  - Expected sizes: a menu or dialog over the desk usually takes a quarter to a tenth of its plain size.
  - Times: a 2K area takes about 0.03 s each way on a Color Computer 2. On a Color Computer 3 at double speed, a menu over the 640 x 225 x 4 screen takes a few hundredths of a second.
- **Pictures pack badly** (photo wallpapers, a TigerPaint canvas). When a packed area would not fit, the existing fallbacks apply, in order: extended RAM, pool pages, then the owner's recoverVector (GEOS's way: the program redraws the area).
- **Color Computer 2:** the save-under stack (3K at $1C00) holds packed entries, so far more menus and dialogs fit before the fallbacks are needed. This is a Kernal change (saveunder.asm), so it waits for Kernal room to be freed.
- **Color Computer 3, stage C (640 x 225 x 4, 320 x 225 x 16):** there is no full plain back copy, on 128K as on 512K. The driver saves and restores packed rectangles in the screen's own format, into VM blocks, as primitives for the Display manager (DvSave, DvRestore). This keeps the screen's 5 blocks affordable on a 128K machine.

**Moveable windows and the CUA buttons (decided 2026-12-20)**
- **With more than 64K to work with** (a swap file or partition, a MOOH, a Color Computer 3), program
  and desk accessory windows can be moved anywhere on the screen. What lies under a window is kept,
  through the Memory manager (packed), so moving one only redraws what it uncovers.
- **On a stock 64K with no swap** there is no room for that. Windows stay where they open, as today.
- **Every window carries the CUA controls** (IBM's Common User Access, as Windows, OS/2 and KDE do):
  minimize, full (maximize, and back) and close.
  - Which ones a window shows, where they sit (left or right of the title, the order) and their look
    are the theme's choice.
  - A program can leave out the ones it can't honour (a fixed-size dialog has no full button).
- **Programs see events, not mouse clicks on the frame:** moved (nothing to do: the system redraws), resized
  (lay out again from the new size), minimized (stop drawing until restored), closed (as quitting).
  - A program that doesn't handle resizing simply doesn't show the full button.
- **Minimized windows** go to the desk as an icon, or to a task bar if the theme has one. Restoring
  brings the window back where it was.
- **Menu bars with enough memory:** the system may override the theme's TH_MENUS, or allow both
  styles at once: the top bar for the program in front, and each window's own bar.

**Moveable icons (decided 2026-12-20)**
- **Icons can be dragged and left where they are dropped:** on the desk (the drives, the Printer, the Trash,
  minimized windows, files and folders kept on the desk) and in a folder window's icon view.
- **Dropping an icon on another** still does what it does today (on a folder or a drive: move or copy into
  it; on the Trash: trash it; on the Printer: print it). Dropped on an empty spot it just moves.
- **Positions are kept:** a folder's icon positions in its `VIEW` record on HyFS, and in the folder's
  rebuildable cache file on RBF; the desk's in the user's registry. An icon with no saved place gets the
  next free spot.
- **Arranging:** "Clean up" (snap every icon to the grid) and "Arrange by name, kind, size or date" in the
  view menu; an optional "snap to grid" setting keeps dropped icons aligned.
- **On a 64K machine without swap** icons move too (it needs no extra memory), but only within the desk
  and the window they are in.
- **With the keyboard:** an icon can be chosen with the arrow keys and moved with a key command, so no
  mouse is needed.

**Menu bars: a theme's choice (decided 2026-12-20)**
- **Two styles:**
  - **One bar across the top** of the screen, which the running program fills: Apple's and GEOS's
    way, and today's.
  - **Each program window has its own menu bar** under its title: Windows', KDE's and OS/2's way.
- **The choice is the theme's** (`TH_MENUS`, byte 15 of the theme record; 0 the top bar).
- **The clock** is its own object either way (0.770). With per-window menus it stays on the desk's
  top line, with the TIGER menu.
- **"If memory permits":** a window's own bar needs its menu drawn, and kept under, inside the window,
  and its pull-downs saved and restored there. A machine short of memory (a stock 64K with a large
  program) falls back to the top bar on its own, so the choice never stops a program from running.
- **Programs don't change.** They hand the same menu table to DoMenu. The menu code places the bar at
  the top of the screen or inside the program's window, by the theme, and moves the pull-downs with it.
- **With enough memory** the system may override the theme's choice, or show both at once (see "Moveable windows").
- **What's needed:** the Kernal's menu placement takes an origin (the window's top-left), and the
  deskTop and UI Library draw the window's bar line. This comes after the Kernal-room work, since the
  menu code is in the Kernal.

## Visual design
**Decided 2026-10-31:** the menu-bar clock matches GEOS's 40-column deskTop (date and time), falling back to time only with a fuller view on a click if the bar is too crowded at 256×192. Icons are designed in four colours and reduce to black and white without losing their intent, as OS/2 and Windows icons did between CGA and EGA/VGA. The reduction happens while drawing: in black-and-white mode each icon byte passes through a 256-entry table that maps each colour pixel to a black-and-white pixel pair, a few cycles per byte, so a file needs only its one 4-colour icon. On the CoCo 2 the four colours are the artifact colours, so the 16×20 icon takes the same 40 bytes as a monochrome one. Screen layouts take their positions from the display driver's width and height rather than fixed 256-pixel numbers.

TIGER keeps GEOS's design language, meaning where things are placed and how they behave: the menu box at top left and clock at top right, the notepad-style file window with its title bar and page-turn corner, drive icons, printer and trash down the right side, the border area for parked files, and dialog placement. The appearance is modernised to what each machine and mode can show, consistently on both machines and in every video mode.
**Refinements, all cheap to draw on a CoCo 2**
- A one-pixel shadow on windows, menus and dialogs, as GEOS dialogs already have.
- Softened corners: one pixel removed at each window corner.
- Menus keep GEOS's placement (menu box at top left, clock at top right) with a separator after the geos menu, and separators and greyed-out items inside menus.
- A disk-usage bar in the file window's info line, and a page indicator beside the page-turn corner.
- Selection shown by an inverted label and a dashed outline around the icon, so colour icons stay recognisable.
- An 8-pixel spacing grid, keeping drawing byte-aligned.
- A custom bitmap system font designed for the CoCo screens, with a true bold.
- One icon style throughout: one outline weight, one light direction, with two-tone shading in 16-colour modes. Icons are drawn independently of the slots around them, so wider modes add space around icons rather than stretching them.
- Optional bevelled buttons in 16-colour mode only; other modes keep flat buttons.

The goal is the leap from Windows 95 to Windows 7: same placement and behaviour, a clearly more modern look. Richer artwork costs nothing on screen, since every mode's screen memory is the same size whatever is drawn in it, only some disk space and drawing time. Further refinements in that spirit:
- Dithered gradients for the desktop (title bars stay one uniform colour or dither, never a gradient), using ordered dithering between palette colours.
- Soft two-step shadows (a solid edge plus a dithered outer edge) and two-pixel stepped rounded corners.
- Detailed icons with a consistent light source: highlights, shading and a one-pixel drop shadow.
- Selection as a lightly filled, outlined box behind the icon and label.
- Desktop labels as white text with a one-pixel black shadow instead of boxes, where the background allows.
- Glossy, bevelled buttons, with a highlighted outline on the default button.
- Sunken panels for status and usage bars.
- A small multicoloured GEOS mark in the menu bar and a clock glyph beside the time.

In black-and-white modes, icons on the desktop get a one-pixel white halo around their outline, separating them from the dithered background.
**Logical system colours**
As in Windows 3.1, apps and the Kernal draw with logical system colours, and the video driver maps them to whatever the current mode can show. The look stays consistent whether the mode has 2, 4 or 16 colours.

| Logical colour | CoCo 3, 16 colours | CoCo 3, 4 colours | CoCo 2, artifact colour | 2 colours |
| --- | --- | --- | --- | --- |
| Desktop | Blue and cyan dither | Black-to-white grey dithered gradient | Blue | Black and white checker |
| Window and menu face | White | White | White | White |
| Text and outlines | Black | Black | Black | Black |
| Title bar stripes | Blue | Black | Black | Black |
| Selection | Blue, white text | Dark grey outline, light grey fill | Orange outline | Black, white text |
| Accent (progress and usage bars) | Blue | Dark grey | Blue | Checker |
| Shadow | Black | Black | Black | Black |

- The colour choices in preferences set the logical colours; the driver still does the mapping.
- Black and white stay reserved for the GUI in every mode.
- The composite and RGB palette tables translate the same logical colours for each monitor type.

**Windows 3.1 colour methods**
The driver follows the approach of GeoWorks Ensemble (PC/GEOS, from the same company as GEOS), which adapted one consistent look from Hercules and CGA monochrome up to EGA and VGA, together with Windows 3.1's methods, so the interface looks consistent whether a mode has 2, 4 or 16 colours, including the CoCo 2's black-and-white and artifact-colour modes:
- Logical colours a mode lacks become dither patterns, never a missing element. Areas with text always use a solid colour; dithers are used only for shadows, desktops and fills.
- 3D elements use three logical colours: face, highlight and shadow. In 16 colours: light grey face, white highlight, dark grey shadow. In 2 and 4 colours and on the CoCo 2: white face with a black shadow edge, so buttons still read as raised.
- The default button has an extra outline, as in Windows 3.1, so it is identifiable without colour.
- Dialog shadows: dark grey in 16 colours, a black-and-white dither in 2 and 4 colours, solid black in CoCo 2 artifact mode.
- In artifact-colour mode, dithers must be two pixels wide, since a one-pixel pattern itself turns into colour on an NTSC display.

The mockup shows a GEOS-style confirmation dialog on every screen to demonstrate this.
**Default palettes (CoCo 3)**
The GIME and EGA both use 6-bit RGB (two bits each of red, green and blue, 64 colours), so the EGA standard palettes map onto the GIME exactly and are the defaults:
- 16 colours: the standard EGA 16 (black, blue, green, cyan, red, magenta, brown, light grey, dark grey, light blue, light green, light cyan, light red, light magenta, yellow, white).
- 4 colours: black, dark grey, light grey and white, a neutral palette that fits the face, highlight and shadow model and avoids the CGA look; users may swap colours into the two grey entries.

Users can change palette entries other than the two GUI colours.
**Screen heights**
At 225 lines the CoCo 3 file window grows by 25 lines, enough for a third row of icons (12 per page instead of 8). Layouts read the height from the video driver, as with widths.
The mockup canvas shows the CoCo 2 (black and white, or artifact colour) and the CoCo 3 at 320×200 in 4 and 16 colours and at 320×225. Its icon artwork, font and exact positions are placeholders.

## Settings (decided 2026-10-31)
GEOS (Configure, Preference Manager, Pad Color Manager), DeskMate and the Amiga (a drawer of Prefs programs plus startup files) all scattered their settings. TIGER has **one Settings app**, modelled on the Apple IIGS Control Panel under GS/OS, whose hardware situation is closest to the CoCo's.
- **Panels as modules, loaded on demand** (like the IIGS's CDevs): Settings shows a list of panels with icons and loads only the one being viewed, so it fits in little RAM. Each manager or driver supplies its own panel module (the display manager the Display panel, the storage manager the Drives panel; an RTC or printer driver adds its panel when installed). Settings lists the panels it finds.
- **Reachable from anywhere:** Settings is also a desk accessory in the geos menu, like the IIGS Control Panel in the Apple menu, so a setting can change without leaving the app.
- **Changes apply at once**, no reboot, with Revert. A risky change (a screen mode the monitor may not show) switches back after 15 seconds unless confirmed.
- **Detect, then confirm:** CoCo 2 or 3, memory, drives on request; the user confirms rather than types.
- **First-run setup:** monitor, artifact phase, input device, drives, date and time.
- **Safe start:** a key held at boot starts with defaults, so a bad setting can never lock the user out.
- **One settings file** on the system disk (the CoCo has no battery RAM like the IIGS), written only by Settings; drivers and managers read their part at start-up.
- **Panels:** Display (mode, palette, monitor type, artifact phase, wallpaper, how 256×192 apps are shown); Pointer and input (device, speed and acceleration, snap, pointer shape and style, double-click speed, context-menu gesture, long press); Keyboard (repeat, caps lock); Date and time (clock, format, RTC driver); Drives and storage (count and types, double-sided, hard drive and SD, RAM disk, swap); Printer; Sound; deskTop (pages or scrolling, trash, icon view); System (CoCo 2 double speed with its disk-timing caveat, RAM cache size, start-up options).

## Multi-Pak Interface
TIGER supports the Multi-Pak Interface (MPI) on both machines, on either base layer, so a disk controller can share the system with other cartridges.
Typical companions in the four slots: an RS-232 Pak, a hard drive or CoCoSDC interface, a speech or sound pak, or an 80-column card such as the Word-Pak.
**Design**
- **One shared slot routine.** Drivers select their slot through the MPI control register ($FF7F) and restore the previous setting afterwards, always through this routine, so drivers never conflict.
- **Device discovery at boot.** The Kernal probes the slots and builds a table of what is present. The table feeds drive roles and the swap layer, so a second controller or a fast SD volume can be offered as swap space automatically.
- **Video upgrade cards** in a slot, such as the Word-Pak, are reached by their video driver through the same routine.
- **Disk transfers** keep the controller's slot selected for the whole operation; its NMI and HALT signals pass through the MPI. The swap layer's one-track-per-operation rule still applies.

**Base-layer impact**
- NitrOS-9: its drivers already handle MPI slot selection; TIGER drivers follow the same convention.
- Bare metal: the Kernal implements the slot routine and slot probing itself.

The design is the same either way: drivers call the shared slot routine, and only its implementation differs.
**User note**
As far as known, older MPIs need an updated PAL chip to work reliably with a CoCo 3; without it, the machine may lock up. This belongs in the user documentation, since software cannot fix it.

## Files and data exchange
GEOS files keep their VLIR structure and GEOS header on every machine, so a geoWrite document moves between the C64, C128, CoCo 2 and CoCo 3 unchanged.
**File system**
- Under NitrOS-9, files live on the RBF file system, which allocates by sector, allows 29-character names and has no 72-file limit. It suits VLIR better than RS-DOS's 2.25K granules.
- Each GEOS file keeps its header block: icon, file type, class string and the full 16-character GEOS name. Long names come from the header, not from VFAT-style directory tricks.
- The file-system layer is pluggable, so the GEOS layer never knows what is underneath.
- CoCo 3 only: an optional FAT module, loaded into its own MMU bank. FAT16 on SD and DriveWire volumes lets a PC open disk images directly. FAT12 on real PC 360K or 720K floppies may also be possible.
- On bare metal, files live on RBF with the GEOS layer on top (see Native file system below).

**Native file system: OS-9 RBF underneath, GEOS on top**
Settled on 2026-10-28, replacing an earlier plan for a Commodore-style format modelled on the 1541, 1571 and 1581. The reason for the change: a C64's 1541 or 1571 cannot physically read a CoCo floppy at all (GCR against MFM, different sector sizes), so a Commodore on-disk layout bought no floppy exchange; C64 exchange happens through files either way. RBF, in return, is what every existing CoCo tool already speaks.

TIGER disks are therefore RBF volumes, not RS-DOS disks. As with OS-9 disks, Disk BASIC's DIR shows garbage on a TIGER disk, which is normal; DOS still boots one, since it only reads track 34.
- From RBF: logical sector numbers, an allocation bitmap, files stored as runs of consecutive sectors (fast random access, full 256-byte sectors), subdirectories, and volumes large enough for hard drives and SD cards (about 4GB).
- From GEOS: every file keeps its header block (icon, class, author, info text), its GEOS file type and its VLIR records. VLIR sits on RBF files, so no container layer is needed.
- **GEOS apps still ask for a track and a sector; the Kernal translates to RBF logical sector numbers, so the GEOS API is unchanged.** The floppy driver below it works in the CoCo's own physical geometry (track 0-34, sector 1-18).
- Names come in two forms: the RBF name (about 29 characters in a 32-byte directory entry, OS-9-safe characters) that NitrOS-9 and OS-9 tools see, made automatically from the long name; and the long name (up to 255 characters) that the deskTop and new apps show, kept in the file's own GEOS metadata so OS-9 tools never see an unexpected entry.
- Track 34 and the Kernal's system tracks are marked used in the RBF allocation bitmap. This is how OS-9 does it: on the Cave Walker reference disk all 18 sectors of track 34 are marked used.
- Aim: NitrOS-9 and the existing CoCo tools (DriveWire, CoCoSDC images, OS-9 utilities) can read the file area of our disks, and we can read theirs.
- Swap is a file, `.swap` in the volume's root: one contiguous run of sectors with a "TIGERSWP" header sector, made by the build and resized by Settings' Memory page. The file system finds it once at start-up; the memory manager then reads and writes its sectors directly through the storage layer. (The swap partitions beyond the RBF volume of the 2026-10-31 plan were never built.)

The Commodore file system is kept as legacy compatibility, not as the native format: 1541, 1571 and 1581 emulation partitions laid out exactly like the real thing, so a .D64 image maps straight onto one, plus .D64 and .CVT import and export. RS-DOS remains as a secondary file-system driver for reading and writing ordinary CoCo disks, so users can import and export files.
**RS-DOS container format**
Superseded by the native file system; kept for reference in case GEOS files ever need storing on RS-DOS disks. Each GEOS file is one RS-DOS file that keeps all of GEOS's own metadata byte for byte, so nothing is lost moving to and from a C64. GEOS conventions are kept wherever possible, as with the API, so compatibility is not broken.
- RS-DOS entry: file type 1 (data), binary, extension `.GEO`. The 8.3 name is derived from the GEOS name (uppercase, invalid characters dropped, trimmed, with a number added on collisions, such as `GEOWRI~1.GEO`); the full 16-character name lives inside the file.
- Non-GEOS RS-DOS files appear on the desktop with a generic icon, as C64 GEOS showed ordinary Commodore files.

| Block (256 bytes) | Contents |
| --- | --- |
| 0 | Container header: signature `GEO` plus a version byte, flags (VLIR or sequential), and the original 30-byte GEOS directory entry kept byte for byte (file type, structure, date, size, full name) |
| 1 | GEOS file header exactly as on the C64: icon, class string, author, description |
| 2–3 | Record table (VLIR only): 127 entries of start block and length in bytes, with GEOS's "no record" and "empty record" markers |
| 4 onward | Records, each starting on a block boundary; sequential files put their data from block 2 |

- All values are low byte first, as decided for files.
- Records are read directly through the table, with no scanning.
- Each record ends on a block boundary, so small edits usually fit without moving later records.
- The layout holds the same parts as the CVT format used to exchange GEOS files on PCs, so the PC converter mostly repacks between the two.
- Overhead: about 1K per VLIR file and 512 bytes per sequential file, plus RS-DOS's 2.25K granule rounding.

**Document compatibility**

| Item | Approach |
| --- | --- |
| geoWrite documents | Target version 2.1; read 1.x if possible |
| Text | GEOS ASCII with embedded escape codes for fonts, styles and rulers |
| Fonts | Referenced by ID and point size; share the bitmap font files, with a substitution table for missing fonts |
| Page layout | Measured in page units, not screen pixels; smaller screens scroll sideways, as C64 geoWrite already does |
| Embedded pictures | Compacted monochrome bitmaps in VLIR records |
| Text and Photo Scraps | Same formats as GEOS 64 and 128 |

**Fonts**
GEOS fonts are pure bitmap data in VLIR files, one record per point size, with no machine code, so C64 fonts work on the CoCo and CoCo-made fonts work on the C64 and C128.
- TIGER reads and writes the standard GEOS font format, including GEOS 2.0's larger mega fonts.
- New CoCo fonts need font IDs that don't clash with existing Commodore fonts.
- Pixel shape differs by mode: CoCo 3 at 320×200 matches the C64 exactly; on the CoCo 2's 256-wide screen text looks about 25% wider; at 640 wide it looks narrower, as in GEOS 128's 80-column mode. Documents are measured in page units, so printing is unaffected.
- A geoFont-style editor for creating and editing fonts on the CoCo is a later addition.

**Moving files between machines**
- CoCo and Commodore drives cannot read each other's disks: the CoCo writes standard MFM, the 1541 uses GCR. A PC is the bridge.
- CoCo side: ToolShed or MAME's imgtool for RBF and DSK images; DriveWire or CoCoSDC for live access.
- Commodore side: D64 images through ZoomFloppy, SD2IEC, Pi1541 or a flux device.
- A PC-side converter moves documents between D64 and CoCo disk images.
- In emulation, MAME and XRoar use disk images directly, so the round trip can be tested with no physical media.

## Kernal structure and driver installation
The CoCo 2 Kernal is built in layers, boots from the boot track into a fixed area, and installs drivers as position-independent modules selected in preferences, with built-in defaults so the system always starts.
**Kernal and managers (decided 2026-10-31)**
As in OS-9, where the kernel orchestrates and managers (IOMan, RBF, SCF) do the work, TIGER's Kernal stays a small core and the services are managers: separate position-independent modules with a fixed entry table, loaded at start-up.
- The Kernal keeps: interrupts, start-up and reset, the module directory, the jump tables, MainLoop and dispatch, and loading managers and drivers.
- The managers (named by 2026-10-31):
  - **Memory manager:** pages, handles, objects, the window, swap and RAM cache.
  - **File manager:** files and directories - RBF, the GEOS file layer (headers, VLIR), Commodore and RS-DOS import/export.
  - **Storage manager:** the block devices under the file manager - floppy drives, hard drives and SD (CoCo SDC, DriveWire), RAM disk, the swap device; caching and drive configuration.
  - **Hardware I/O manager:** keyboard, joystick and mouse, serial, printer, sound, and the clock. Like OS-9's Clock module, the clock is a replaceable driver: the software clock (60 Hz count) by default, an RTC driver (SmartWatch, CoCo SDC, DriveWire) when one is present.
  - **Display manager (the UI Manager to the user, 2026-12-12):** drawing, text, the pointer and screen modes over the video driver (kept apart from hardware I/O because it is the largest and most speed-critical part). Unlike GEOS 128, where the user switches between 40 and 80 columns by hand for apps that support only one, apps here lay themselves out from the screen size the display manager reports; an app that needs one particular size says so in its file header (as GEOS 128's 40/80-column header flag does), and the display manager switches mode by itself when it starts and back when it ends (2026-10-31).
  - **Font manager** (added by 2026-10-31): finds fonts on every disk and gives apps a ready font list; loads and caches font records in RAM as memory-manager objects (several point sizes per font, swapped out when memory is tight); picks the system font for the mode (TIGER 8 at 256, BSW 9 at 320, the 640-wide variant at 640); substitutes the nearest font when a document's font is missing, and says so; GEOS font files from the C64 work unchanged. It uses the file and memory managers and hands fonts to the display manager, which stays focused on drawing. LoadCharSet and UseSystemFont keep working for GEOS apps.
  - **Audio manager (future, low priority; 2026-10-31):** may or may not come after TIGER itself is done. Until then the beep and simple sound stay in the hardware I/O manager. If built: sound effects and music over the DAC, the Speech/Sound Pak and other sound hardware, and MIDI (a MIDI Pak or interface over serial), since the CoCo has a lot of MIDI software (Lyra under OS-9, for example); timed so it does not disturb joystick reading, which shares the DAC.
  Drivers sit under their manager, as in OS-9. Apps move in and out of memory the same way: the deskTop is already an ordinary app module.
- Apps see no difference: the GEOS and TIGER jump tables stay in the Kernal at fixed addresses. When a manager loads, the Kernal points that call's jump table entry straight into the manager, so a call costs nothing extra; it is not a second hop.
- Level 1 and Level 2 differ mainly in their managers: the CoCo 2 memory manager copies objects into place, the CoCo 3 one maps MMU pages, behind the same calls. The Kernal is the same.
- Where they live: on the CoCo 2 the managers that are always needed (memory, file, storage, display) are resident and load into free RAM at start-up, so the Kernal image shrinks but total memory use does not; occasional ones (printing, serial) load when used and can be swapped. On the CoCo 3 managers live in their own MMU pages, outside the app's 64K.
- The memory manager is the only code that touches the allocation tables and the MMU; everything else, the Kernal included, asks it.
- **Swap is split between the two (2026-10-31):** the memory manager owns swap and scratch memory - what goes out to disk, what comes back, which 8K blocks are where, the swap partition and swap files as memory. The storage manager provides the space: it reserves the partition, grows or shrinks swap files as the disk allows, and does the reads and writes. The memory manager asks; the storage manager gives leeway as space permits (on a floppy, a swap file can grow while there is room and shrink when files need it back).
- **Order of moving out (2026-10-31):** the memory manager leaves the Kernal first, then the others one at a time, as the deskTop was moved.

**Laid out as OS-9's (2026-12-14).** The Kernal and managers follow OS-9's rings, top to bottom: programs (the deskTop as the shell, the tools as OS-9's commands, the applications); the jump tables (GEOS programs call fixed addresses, where OS-9 programs use SWI2); the Kernal (interrupts, the module directory, MainLoop and the scheduler, the memory manager: OS-9's kernel); the managers; the drivers; the hardware.

| OS-9 | TIGER |
| --- | --- |
| Kernel (multitasking, memory, linking modules) | The Kernal core (interrupts, modules, MainLoop and the scheduler, the memory manager) |
| IOMan | The I/O manager: the device table, device and volume names, opening and routing |
| RBF (disk file manager) | Disk files: RBF and HyFS, then RS-DOS and FAT |
| SCF (character file manager) | Characters: serial ports, printers, the keyboard and mouse as devices |
| PipeMan | Pipes (later: the Color Computer 3's tasks and text sessions) |
| Device drivers and descriptors | Drivers, and the device table's entries (include/devtab.inc) as descriptors |
| Shell | The deskTop (and TigerSHELL, below) |
| Commands | Desk accessories, system tools, TigerSHELL's commands |
| Applications and languages | GEOS applications, TigerWRITE, TigerBASIC |

Two differences, both on purpose: the display and sound managers sit beside the I/O manager, not under the character manager as NitrOS-9's windowing does (TIGER is graphical first, as GEOS is, and the display core stays resident in the fast upper 32K); and the jump tables stay above the Kernal, each entry pointing straight into its manager. The next structural step: the I/O side (the device table, the disk file managers and the block layer, today in disk.asm, files.asm and rbf.asm) out of the Kernal into one resident module, the Kernal keeping only the small sector reader that loads it.

**The shell (2026-12-14).** Which program starts as the shell is a registry setting, the deskTop by default; with accounts, each user's entry has a shell field (as /etc/passwd's): the deskTop, a launcher (large icons, no file management, for a basic machine or a kiosk), TigerSHELL or one program. If the shell named fails to load, TIGER starts TigerSHELL instead, which is also the whole interface of the recovery disk (error numbers shown first there). Shared shell services in a small library, so a replacement shell need not redo them: "open with" by GEOS class and type, recent documents and favourite folders per user, and "run" by name or path (the deskTop's Run box, TigerSHELL, the Task Manager).

**TigerSHELL (2026-12-14), a console shell on the Amiga's model.** As the Amiga Shell beside Workbench: a console window on the deskTop drawn in TIGER's fonts (several at once; a narrow console font gives 42 to 51 columns on a CoCo 2, 80 on a CoCo 3), full screen on the recovery disk, and over serial or DriveWire later; one program in all three. Device and volume names as the deskTop's (`HD0:Work/Letter`, `Work:Letter`); assigns (`SYS:`, `C:` for System/Commands, `HOME:` and `~`); `*` and `?` wildcards, TAB completion, history. Commands are modules in System/Commands, loaded when typed, each declaring an argument template (as AmigaDOS's ReadArgs) so the shell checks arguments and `copy ?` shows the usage; the commonest are built in (cd, dir, copy, delete, rename, type) and `resident` keeps chosen ones in memory. Scripts with parameters, `if`/`else`/`skip`/`quit` on error codes; System/Startup runs before the deskTop (SHIFT skips it). From OS-9: `help 216` gives an error's text; `>`, `<` and `>>` to files and devices; `&` for background tasks through the scheduler; `|` with the pipe manager. With the GUI: `open` opens a document in its program, `run` starts one, a file dragged into the window types its path, and the deskTop has a "New Shell" item (also opening one in a folder). On a CoCo 2 one command runs at a time and long commands work a sector at a time and yield, so the GUI stays responsive; truly parallel shells come with the CoCo 3's preemption. About 3-4K, loaded only while a console is open. Written fresh, with the Amiga Shell as its model (from its published descriptions, no code taken); not modelled on geoSHELL (2026-12-15). It comes after the character devices.

**Layers, bottom to top**
1. Platform services: interrupt handlers, SAM and PIA setup, timer, Multi-Pak slot routine.
2. Drivers: video, keyboard, input, disk, clock, beep; later serial, printer and sound.
3. Core services: memory manager (page allocator, handles, swap layer, RAM cache), file system (RBF with the GEOS layer on top, VLIR, disk cache; Commodore emulation partitions and RS-DOS for import and export), background task scheduler.
4. GEOS API: graphics and text, fonts, menus, icons, dialogs, MainLoop and processes, pointer handling, desk accessory support, error handling and panic.
5. Jump table, the only entry point apps use.

The deskTop is an ordinary app, not part of the Kernal.
**Boot sequence**
1. Boot follows NitrOS-9's approach: Disk BASIC 1.1's DOS command loads the boot track (track 34, 18 sectors, about 4.5K) into memory and runs it (load address `$2600` to verify). As NitrOS-9 puts its bootstrap on that track, TIGER puts a small boot loader there with just enough disk code to find and read the Kernal file. TIGER disks are RBF volumes, so track 34 is marked used in the RBF allocation bitmap and Disk BASIC's DIR shows garbage, as with OS-9 disks. Disk BASIC 1.0 machines, which lack DOS, boot from a small RS-DOS helper disk holding a loader file.
2. The boot loader switches the SAM to all-RAM mode, sets up a stack, and reads the Kernal file into `$9800–$FEFF`, including the interrupt vectors.
3. The Kernal sets up hardware: PIAs, the PMODE 4 screen at `$0400`, interrupts and the page allocator.
4. It detects hardware: Multi-Pak slots, drives, a CoCoSDC or other interfaces, and confirms 64K of RAM.
5. It reads the preferences file and loads the chosen drivers.
6. If four-colour mode is set, it runs the artifact phase test; it then reads a clock driver or asks for the date and time.
7. It loads the deskTop.

**Drivers**
- Each driver is a position-independent module with an OS-9-style header: signature, size, name, driver class (video, input, disk, printer and so on), version, minimum Kernal version, entry-point table and CRC.
- Each class has a fixed set of entry points (initialise, shut down, then class-specific calls). The Kernal keeps a vector table and calls drivers only through it.
- Driver files use GEOS's own file types for input, printer and disk drivers, so the deskTop shows them as drivers and GEOS conventions are kept.
- Built-in defaults live inside the Kernal: PMODE 4 video, keyboard, joystick and floppy. The system boots even with no driver files present.
- Add-on drivers (a mouse, Hi-Res Interface, DriveWire, CoCoSDC, hard drives) load at boot into locked pages from the free pool and are never swapped. Printer, serial and sound drivers load only when needed and are released afterwards.
- Drivers that need background work register tasks with the scheduler.
- A Preferences app, like GEOS's Configure and Preference Manager, chooses drivers and settings and saves them to the preferences file; it also suggests drivers for detected hardware.
- Input and printer drivers can be changed without rebooting, as in GEOS; disk drivers are set per drive.
- The CoCo 3 build follows the same model, with drivers placed in MMU pages.

## Calling convention and jump table
Apps reach the Kernal through a fixed jump table, with arguments in 6809 registers for simple calls and in GEOS-style pseudo-registers for structures.
**Following the GEOS Programmer's Reference**
The Programmer's Reference Guide is the specification for every Kernal routine. Where it describes GEOS, TIGER follows it exactly; where it describes the 6502, TIGER substitutes the 6809 equivalent; where the 6809 offers something the 6502 could not, TIGER adds it without changing a signature the Guide defines. The pseudo-registers are part of the TIGER specification for the same reason they were part of GEOS: because the API is defined in named memory rather than in CPU registers, every call signature is already CPU-neutral, which is what lets the whole interface cross to the 6809 unchanged.
- **Followed exactly:** call names and their order in the jump table; which pseudo-register carries which parameter; return values and the carry-plus-error-code convention; each routine's behaviour and its edge cases (MoveData copying back to front when the blocks overlap; CmpFString treating a count of zero as "up to and including the zero byte"); and the layout and meaning of the structures apps build — menu, icon and dialog tables, the GraphicsString command stream, and the GEOS file header.
- **Substituted:** addresses (the jump table at `$9810` rather than `$C100`; the pseudo-registers in the direct page at `$00` rather than zero page `$02`; the GEOS variables wherever the memory map puts them); registers, where GEOS splits a 16-bit value across two 8-bit registers because the 6502 must and TIGER uses D instead; the hardware (GIME, SAM and the PIAs in place of the VIC, SID and CIA); and word order in memory, since little byte first is a 6502 trait.
- **Added:** U as the app's data pointer, never touched by the Kernal; position-independent code; the second stack pointer and FIRQ for background driver tasks; the memory manager and swap layer. An addition never changes a documented signature.

**TIGER's own calls and the public variables (2026-10-31).** Calls GEOS does not have go in a second jump table, TIGER's own, at `$9A10` (where `$C300` would fall), so the GEOS table keeps exactly GEOS 128's entries: the GEOS 64 list plus GEOS 128's thirteen additions (TempHideMouse through ColorRectangle). TIGER entries are only ever appended; the first are DupFile (copy a file, for the deskTop) and ArtPhase (the CoCo 2's artifact colour phase, kept in the Kernal so the user is asked once per power-on). The GEOS variables apps use (mouseXPos, currentMode, appMain, otherPressVec, sysDBData ...) sit at fixed addresses and are published to app sources as an include generated from the Kernal's own variable map, so an app never reaches into the Kernal's private state.

**The deskTop is an application.** It is the module "DESK TOP" on the system disk, built only against the public jump tables and variables like any other app. The Kernal loads it at start-up and on EnterDeskTop; if it is missing, the Kernal asks for the system disk and tries again, as GEOS does. While the deskTop launches an app, it stays in memory until the new app has loaded and checked out, so a failed launch returns to it.

GEOS itself already mixes the two kinds of parameter — GetCharWidth takes its character in A, CopyFString takes A, X and Y — so using a real register where one does the job is the existing convention, not a departure. TIGER does not move a parameter the Guide puts in a pseudo-register into a 6809 register: that would cost a per-call signature map for anyone porting a GEOS source, and gain only the few microseconds a direct-page read takes. The 6809's advantage is spent inside the routines, where 16-bit arithmetic happens in D instead of in memory.
**Word order: memory against files**
In-memory structures use 6809 order, high byte first. Anything written to a file, or embedded in a document, keeps GEOS's low byte first order, because documents must move between the CoCo and the Commodore machines. That boundary settles the cases that look ambiguous: PutChar's GOTOX and GOTOXY words travel inside document text, so they stay low byte first.
**Direct page**

| Address | Contents |
| --- | --- |
| `$00–$1F` | r0–r15: GEOS's sixteen 16-bit pseudo-registers, same names and roles per call |
| `$20–$3F` | a0–a15: scratch registers for the app |
| `$40–$FF` | Kernal working variables |

- Pseudo-registers are stored high byte first, the 6809's native order, so LDD and STD work directly. They never leave memory, so GEOS file compatibility is unaffected; low byte first is kept only for data written to files.
- Since DP can point at any page, the task switcher can give each app its own copy by changing one register.

**Registers**
- Simple calls take up to three 16-bit arguments in D, X and Y. Calls with structures (rectangles, strings, tables) use the pseudo-registers.
- Errors: carry flag set, error code in B, using GEOS error numbers where they exist.
- Preserved across every call: U (the app's data pointer, OS-9 style, never touched by the Kernal), DP and S. D, X and Y may change unless a routine says otherwise.

**Jump table**
- Fixed at the start of the Kernal area: about 170 three-byte entries.
- Entries follow GEOS's order and names, with spare slots reserved for GEOS 128 additions and TIGER extensions.
- Entries are relative branches (LBRA), so the Kernal behind the table can move, which helps CoCo 3 banking.
- Callbacks handed to the Kernal (menu and icon actions) are offsets from the app's module start.

## Coding rules
These rules keep the CoCo 2 code base ready to become the CoCo 3 version without a rewrite.
1. **16-bit X coordinates everywhere.** 256 fits in a byte, but 320 and 640 do not. The 6809's D register makes this cheap (ADDD, SUBD, CMPD).
2. **All hardware access in drivers.** Nothing above the video, input and disk drivers touches the hardware.
3. **Symbols, not fixed addresses.** The memory map lives in one equates file.
4. **GEOS 128 bank routines exist on the CoCo 2 as stubs** that copy within the single 64K bank.
5. **One source tree, two targets.** LWTOOLS conditional assembly selects CoCo 2 or CoCo 3; CoCo 3 code is never assembled into the CoCo 2 build. NitrOS-9's single-tree Level 1/Level 2 build is the model.
6. **No timing loops.** Time with the 60 Hz interrupt, since the CoCo 3 runs at double speed.
7. **Position-independent code** for all apps, desk accessories and drivers, using PC-relative addressing. Kernal calls go through its fixed jump table.
8. **Offset-based tables.** Menu and icon tables store offsets from the module start; the Kernal adds the module base, as OS-9 does. No load-time fixups.
9. **An OS-9-style module header** on loadable code: sync marker, size, name, type, entry offset and CRC.
10. **Short app handlers.** Return to MainLoop often so input and feedback stay live.
11. **One application base for both machines.** Each app is a single program that runs on the CoCo 2 and CoCo 3 and scales to the CoCo 3's graphics. CoCo 3-only extras live where they cost the CoCo 2 nothing: extra artwork, palettes and fonts in separate VLIR records loaded only on a CoCo 3, and CoCo 3-only code in overlay modules loaded only there. Major apps such as geoWrite and geoPaint may instead have a dedicated CoCo 3 version, as Commodore did with geoWrite 128 and geoPaint 128. Both versions ship on the same disk, ideally inside one VLIR file with a CoCo 2 main module and a CoCo 3 main module, so the user sees one icon and the Kernal's loader starts the right one for the machine. Both versions use the same document formats. The loader reads only the module for the current machine, so the combined file costs the CoCo 2 no memory, only disk space. To save floppy space, copying an app to a work disk can strip the other machine's module, and distribution offers a CoCo 2 disk with only CoCo 2 modules alongside the combined version for hard drives, SD cards and DriveWire volumes. Separate builds are kept for the Kernal and drivers. Each app's GEOS header declares which machines and modes it supports, following GEOS 128's 40/80-column header marker (details to confirm in the reconstructed source), so the desktop can warn before launching an unsuitable app.
12. **Apps lay out from the driver's reported screen size** and check system flags for features.
13. **Programs assume extended memory and swap are there** (2026-11-09): every program is written
    against the virtual-memory calls (VMAlloc, VMMap; docs/virtual-memory.md), so the same program, run on a CoCo 3
    under TIGER Level 2, uses the CoCo 3's RAM without being changed. What fits in the 64K stays there; only what
    does not goes to pages, and on a plain 64K CoCo 2 with no MOOH and no swap file the memory manager keeps the
    pages in RAM while there is room and says so (the call fails, the program carries on with less) when there is
    not. The memory manager, not the program, decides where a page lives. One build of each program serves a
    bare 64K CoCo 2, one with a MOOH or swap file, and a CoCo 3: no separate builds for each.

## Managers and scheduling (decided 2026-12-12)
This brings the 2026-10-31 manager plan up to date. The Kernal becomes a small core; each system service is a manager that sits between the Kernal and its drivers. Programs see no change: the GEOS and TIGER jump tables stay at fixed addresses and point straight into the managers, with no extra step per call. Drivers talk only to their own manager.

**The managers**

| Manager | Takes over | Drivers under it |
|---|---|---|
| Memory | the pool, save-under pages, the VM Manager, swap, the disk cache, the RAM cache in front of swap | - |
| I/O (as OS-9's IOMan) | every input and output operation: the device table and descriptors, device and volume names, attaching drivers, opening and routing each request to the layer and driver that serves it. Two parts under it: **storage and files** (two layers: the file systems on top, RBF with the GEOS layer plus RS-DOS and FAT as further file systems; the block layer below, with volumes, partitions, caching, retries, block to track/side/sector, track limits, double stepping, WriteTrack loaded on demand) and **character devices** (keyboard, joystick and mouse, the clock, serial, printer; input arrives as events for the GUI) | floppy, CoCo SDC, IDE, DriveWire, Becker, MOOH SD; keyboard, joystick/mouse, clock, printer, serial |
| Display | split in three: the display core (drawing, patterns, icons, letters, the pointer); the GUI (menus, dialogs, text input, TigerDraw, the theme, the UI Library); fonts (finding, loading, caching) | the video drivers (6847, and the GIME for TIGER/3) |
| Sound | the Sound Library and Speech | DAC, Speech/Sound Cartridge, Orchestra-90, Games Master |

**No speed-up on the CoCo 2 (2026-12-27; it replaces the plan of 2026-12-12).** The address-dependent rate (`POKE 65495,0`, `$FFD7`) is fast for ROM only. In all-RAM mode the upper 32K is RAM too and stays at 0.89 MHz, so the Kernal would gain next to nothing (from XRoar's SAM and a register summary; not tried on a real machine). The full double rate (`$FFD9`) makes RAM fast but loses the display and the refresh. So there is no "Faster" setting.

An experiment, not a promise: the full double rate only loses the picture while the screen is drawn. Inside the vertical blank, a few milliseconds a frame, the Kernal could run background work (decompressing, mixing) at the full rate. How the SAM keeps memory refreshed in that mode is to be checked in XRoar, then on a real machine, before it is used.

**The sound manager's API (2026-12-12).** Designed to stretch from a three-voice chip to a Gravis Ultrasound-class device (32 voices, sample memory of its own, per-voice pitch, volume ramps, panning and loop points), the GUS used as the reference for the top end. Today's `SN_` calls stay as the simplest case; no program has to change.
- **Capabilities:** `SN_STAT` grows into a record: voices, what a voice plays (synth waves and/or samples), sample memory (on the device, or TIGER's for software mixing), panning, hardware envelopes and ramps, speech.
- **Virtual voices:** programs ask for the voices they want, each with a priority; the manager maps them onto the real ones and drops or steals the lowest when there are fewer.
- **Instruments:** synth (wave, pulse width, sweep, envelope: today's `SN_VOICE`) or sample (data, pitch, loop start and end, envelope, as a GUS patch). `SN_LOAD` uploads a sample instrument to the device's memory or keeps it in TIGER's (paged through swap when large). A device that cannot play an instrument plays the nearest synth wave instead.
- **Per-voice control while playing:** note on and off, pitch with slides, volume with ramps, pan, sample position. Hardware does these where it can; elsewhere the background level steps them at 60 Hz, and pan is ignored on mono devices.
- **On top:** songs in a tracker-style format (MOD and S3M as public models), `SN_QUEUE` for background effects, a "sound finished" event, system sounds over a program's music, a master volume, and the MIDI mapping (channel and program to instrument).
- **Each device a driver under the manager:** the CoCo's DAC (software synth), the Speech/Sound Cartridge, the Orchestra-90, the Games Master Cartridge, the Color Computer 3's sound; speech is part of the manager. Background playback uses a general timer/FIRQ hook where the hardware has one. On a stock CoCo 2 with only the DAC, software music plays only while a program asks for it and sample playback is short effects or one voice (graphics first).

**One system, drivers for each machine (2026-12-12).** The Color Computer 2 is expected to do less than the Color Computer 3; that is the point of the managers. Both run the same Kernal core, managers and API; what differs is the drivers under them. The CoCo 2's are fitted to the 6847, the DAC, the 60 Hz tick and polled floppies; the CoCo 3's use the GIME's modes and palette, the MMU, the timer and FIRQ, and faster disk access. Programs ask the managers what the machine can do (capabilities records, as the sound manager's) and adapt, so one program runs on both and does more on the CoCo 3. The managers and their interfaces are shared; the CoCo 3's drivers are TIGER/3's own work, swapped in under the same managers.

**The roles, with NitrOS-9 as the template (2026-12-12).** The managers follow NitrOS-9's division of work, kept GUI-centred as GEOS is.

| NitrOS-9 | TIGER |
|---|---|
| Kernel (Krn, KrnP2) | the Kernal core: jump tables, interrupts, module loader, MainLoop, scheduler |
| Init | TIGER Prefs and the registry |
| IOMan | the I/O manager: every input and output operation, the device table, descriptors and routing |
| RBF | the I/O manager's storage and files part, file-system layer (RBF and the GEOS layer); RS-DOS and FAT beside it |
| SCF | the I/O manager's character devices (keyboard, mouse, serial, printer) |
| PipeMan | later, if wanted: Text and Photo Scraps as the GUI way of passing data |
| device drivers | TIGER's drivers |
| device descriptors | TIGER's own descriptors (below) |
| Clock module | the clock driver |
| VTIO/CoGrf, WindInt | the display manager, at the centre |
| Shell | the deskTop |
| (none) | the sound manager |

What stays GEOS: the window system is not under the character manager but a manager of its own with the first claim on the CPU; programs are event-driven from MainLoop, not path-driven; the API is GEOS's jump table plus TIGER's own calls, not `F$`/`I$` calls; the deskTop is the shell. Modules are found by name in System/Drivers.

**Device descriptors, TIGER's own (2026-12-12).** Neither OS-9's (a module file per device) nor GEOS's (a type byte per drive), but made for TIGER:
- **In the registry**, read at start-up into one resident table of 32-byte entries: one 256-byte page, a 32-byte header ("TDEV", format, count) and seven descriptors. Built since 0.722 (include/devtab.inc; made by Start-up, apps/sudev.asm, from Settings' drives; read through the I/O Library's IO_DEVLIST, IO_DEVINFO, IO_DEVFIND until the resident I/O manager and jump-table room come; tools/test_devtab.py). Short names by driver: FD (floppy), HD (IDE or a hard drive image), SD (CoCo SDC, MOOH), DW (DriveWire), numbered from 0.
- **Detected, then confirmed:** start-up finds what it can (the boot interface, SDC, IDE, DriveWire, a MOOH) and writes the descriptors; Settings and the drive manager show each device with its icon, name and letter, and change it through a dialog.
- **One format for every kind of device:** a header (kind: disk, character, sound, video, input; name and icon; driver name; unit; flags: removable, read-only, boot device, swap allowed, needs normal speed, detected or set by hand), then fields for the kind. Disk: slot (and the legacy letter, if any), tracks, sides, sectors per track, step rate, partition start and size, file system (RBF, RS-DOS, FAT, or found from the disk). Character: baud and format, printer type. Sound, video, input: device or port, and a pointer to the driver's capabilities record.
- **No drive letters (2026-12-15).** 6502 GEOS programs cannot run on a Color Computer; every TIGER program is written or ported from source, so the API does not keep GEOS's four drives. `curDrive` and `SetDevice`'s device number are a device descriptor's number (0-255), not a slot; `OpenDisk`, `GetDirHead`, the block and file calls work on whichever volume it names. An open file carries its volume's descriptor, so files on several volumes are open at once. `driveType`, the disk names and the partition offsets are read from the descriptor (a call), not from four-entry arrays; `numDrives` becomes the count of disk descriptors. A ported GEOS program finds a volume by name (IO_DEVFIND), by the File Selector or from the device list (IO_DEVLIST) instead of `SetDevice 8-11`. The device table grows a page (7 descriptors) at a time; the limit is memory.

**Swap between the memory and I/O managers (2026-12-12).** The memory manager owns what is in swap (which pages are out, where each one is, the RAM cache); the I/O manager owns where swap lives and moves the bytes.
- **One interface: an extent** (volume, first sector, length). At start-up, after the I/O manager is up, it finds every swap area and hands each to the memory manager as an extent; the memory manager then reads and writes pages by sector straight through the block layer, with no file-system work per page.
- **Three kinds of swap area, all handed over the same way:** a swap file (`.swap` in a volume, contiguous: today's), a swap partition (part of a hard drive or SD card, marked swap in its descriptor, no file system on it), and a whole swap volume (an SD image or a second drive given over to swap). Partitions and volumes need no change on the memory side when they come.
- **Several swap areas are used fastest first,** by a priority in each descriptor (a hard drive or SD partition before a file on a floppy), as Linux does.
- **"Swap in use":** the I/O manager allows no delete, move or resize of an area in use (Settings' Memory page resizes through the I/O manager, which first has the memory manager empty it); the general disk cache skips swap sectors (the RAM cache already holds them); a removable volume carrying swap cannot be taken away while it is in use, and only volumes whose descriptor allows swap may carry it; if a swap volume goes away or fails, the I/O manager tells the memory manager, which falls back to RAM only.
- **Start-up order:** the memory manager's pool first, then the I/O manager, then swap attaches.
- **Making one:** Settings' Memory page asks the I/O manager to make or resize a swap file, or to mark a partition or volume as swap; Format or the partition tool prepares it; it is attached at the next start-up.

**Finding devices (2026-12-12).** As on Windows and Linux, a drive's kind comes from configuration and a disk's format from the disk itself. The CoCo SDC, IDE drives (which report their size), DriveWire (whose server lists its drives) and the MOOH's SD card identify themselves, so on a hard drive or SD system everything appears on its own. Floppies: start-up selects each drive and sends a Restore; a drive that is there reaches track 0 within a few steps even with no disk in it, while an empty connector never does (to be checked on real drives: some report track 0 or ready with nothing attached). A floppy drive's size (40 or 80 tracks, one or two sides) cannot be found without a disk, so it is a setting in its descriptor, set once in Settings or guessed from the first disk read. Every disk is recognised when read (its first sector gives size and format, as the boot drive is today; the file manager recognises RS-DOS and FAT the same way). There is no disk-change line, so the block layer checks a disk's first sector at sensible moments, not on every read.

**Volumes and devices by name; letters are legacy (2026-12-12).** As on Windows and macOS, a disk is known by its name and identity, not a drive letter.
- **Identity:** every volume has a name (its label), an icon and a stable ID from the disk itself (RBF's disk ID and creation date). Documents, shortcuts and settings remember the volume's ID and name, so a disk is found wherever it is attached today.
- **Paths start from the volume:** `Work:/USER/Letter`.
- **A "Computer" view:** a deskTop window lists every volume and device by name and icon (hard drive partitions, SD images, floppies, the printer, serial devices); the drive icons on the desk stay as shortcuts.
- **Volumes in folders (later):** a partition or SD image can be attached inside another volume (`System:/Games`).
- **Letters are gone (2026-12-15; earlier they were kept as a legacy alias):** no A-D, no `A:` in paths, no letters in Settings. Everything the user sees uses device and volume names. **Settings > Drives** is a list as long as the system allows: Add (a type from the drivers in System/Drivers, then the unit and partition), Remove (refused for the system drive and the active swap's), each partition of a partitioned disk added on its own. **Floppies are fixed:** the controller decides them (FD0-FD3 with single-sided drives, FD0-FD2 when any is double-sided, the fourth select being the side), listed but not added or removed; a disk's tracks and sides are read from its LSN 0, and only Format uses a drive's capability (40 or 80 tracks, one or two sides; 40 and two by default).
- **Programs** use device numbers through `DevFind`, `DevInfo` and `DevList`, which take a volume name, an ID, a device name or a legacy letter. The I/O manager keeps the table of which volume is in which slot.
- **Devices by name, as the Amiga's (2026-12-12).** Drive letters are GEOS's legacy; what the user sees is the device's name with a colon, as the Amiga's `DF0:`: `FD0:` a floppy drive, `HD0:` a hard drive or its image, `SD0:` an SD card, `DW0:` DriveWire. An empty drive shows its device name (`FD0:`, as the Amiga shows an empty `DF0:`); a drive with a disk shows the volume's name on its icon and as the window's title, and the window's path line gives both: `FD0:/<volume>/<folder>/<folder>`. Names reserved for the devices to come, each numbered 0-255: `S0:`-`S255:` serial ports (`S0:` the machine's own: the bit banger on a CoCo, the ACIA on a Dragon 64), `N0:`-`N255:` Ethernet, `WF0:`-`WF255:` Wi-Fi, `P0:`-`P255:` parallel printers, `SP0:`-`SP255:` serial printers. (A short name is at most five characters: `SP255`.) The rest (2026-12-12): `KBD0:` the keyboard, `MS0:` the mouse, `JOY0:` and `JOY1:` the joystick ports, `SND0:` sound, `CLK0:` the clock, `SCR0:` the screen. As on the Amiga, a device is opened by its name the same way whatever it is (a disk, a port, a printer), through the I/O manager.

**The managers' names, and today's libraries (2026-12-12).** What the user sees (the Task Manager, System Info, the documents for users) names the managers, with their parts under them, not the libraries they grew from: the **Memory Manager** (virtual memory: the VM Manager), the **I/O Manager** (its block layer, 0.726; its calls, today's I/O Library; the device table; the drivers), the **UI Manager** (the display manager: its calls, today's UI Library; the **Font Manager**, today's Font Library; the Toolkit; File Tools) and the **Sound Manager** (its calls, today's Sound Library; speech). The libraries' files keep their names until each moves into its manager (the programs' calls, UICall, IOCall, do not change); the Task Manager's Modules page shows them so since 0.727.

**Character set and font pages (2026-12-12; the display manager's font loader, step 6).**
- **A font is one or two pages of 128 glyphs, a "duo" font when two.** Page 0 holds codes 0-127, page 1 codes 128-255: together one complete 256-character font, nothing stored twice. Page 0 is GEOS's table as it is (codes 32-127), so C64 GEOS fonts and programs work unchanged; such a font has page 0 only. Each page is loaded only when text needs it (about 1K for an 8-pixel page); the Kernal keeps drawing page 0 as now, the font loader adds page 1 and the rest.
- **Each font says which character set its pages follow.** TIGER's: page 1 is TIGER's symbols at 128-159 (the logo, the CLEAR key, arrows, check marks) and Latin-1 at 160-255, so it matches Unicode's first 256 characters and UTF-8 names and text map straight onto it. PC (code page 437): the whole VGA/PC set split over the two pages, box and double lines, blocks, shades and the 0-31 symbols included; the Tandy 1000 font (fonts/tandy1k, CC BY-SA, credited) is this font.
- **The system font is a duo font in TIGER's set,** page 1 drawn to match it: accented letters built from its own letters with accents added, not taken from the Tandy font, so the Kernal's font stays entirely TIGER's own.
- **Text:** GEOS calls and single-byte text take codes 32-127 from page 0 and 128-255 from page 1 (codes 0-31 stay GEOS's controls: bold, underline and the rest). TIGER's own text calls and file names are UTF-8, mapped by a small table to a font and page. A character the current font lacks is taken from a fallback font that has it (box drawing from the PC font, for example), else shown as a placeholder; no glyph is kept twice. More character sets (Greek, Cyrillic, symbols) are more fonts or pages later, nothing else changed.
- **Mixing pages (2026-12-12):** a program may pair one font's page 0 with another font's page 1 (the system font's letters with the PC font's box drawing, say), by a TIGER call naming the two; the pages are drawn on a shared baseline, so fonts of different heights line up. Nothing is copied: each page stays where it was loaded.
- **Emoji (2026-12-12): a symbol font of their own,** found through the same UTF-8 table, with a map of code points to glyphs in place of pages (emoji are spread over many Unicode ranges, far more than 128). One-colour glyphs at the font's height, drawn for TIGER (or redrawn from an openly licensed set, credited); a chosen set first (faces, hands, hearts, common objects and signs), more later. Sequences (skin tones, combined emoji) show their first emoji. Loaded only when text has one, and used as the fallback for any font.
- **The font format:** GEOS's record for page 0, extended with a page-1 table and the character set's number; tools/mkbsw.py and tools/geosfonts.py grow to make them.

**Multiuser, as OS-9 has it (2026-12-12).** As OS-9 and NitrOS-9 Level 1 and 2 do without memory protection, TIGER has users for keeping people's work apart, not as a lock against a deliberate program (the 6809 has no supervisor mode; on the CoCo 3 and the MOOH, separate maps keep programs apart as well as Level 2 does).
- **Home folders, Unix-style:** the system volume's USER folder holds one folder per user, `USER/<name>`, as Unix's `/home/<name>`: the user's own files and settings. A new user gets Documents, Pictures and Downloads in it, and a registry of their own there (their settings: theme, wallpaper, input, the deskTop's layout, programs' preferences). The System folder's registry keeps the machine's settings (drives, drivers, the users table). The USER folder is for homes only (2026-12-12). No old disks are brought up to date: TIGER is still being built and testers start fresh.
- **A fresh system, as macOS (2026-12-20):** user 0, root, exists but is disabled: no one signs in as it and it has no password. At every start TIGER looks for a user account; none there (a fresh system, or the users table lost), a box makes the first one (name, an optional password, a picture), makes its home and signs it in. **The first account is an admin** (a member of group 0, "admin"); every account made after it is a standard user, and an admin can switch any account between standard and admin in the User Manager (at least one admin always stays). An admin can enable root (giving it a password) and disable it again; disabled is the default. Everyday files go in a user's home. A new home is copied from System's `New User` folder (as Unix's `/etc/skel`): Documents, Pictures, Downloads, an empty registry, and the sample files the release disks carry (the notes, the sample song), so each user starts with them. **Sign-in:** with one account and no password TIGER starts straight to the deskTop as that user; the sign-in box appears only once a second account exists or the account has a password.
- **Paths follow the user:** `~` (and `Home:`) in a path is the signed-in user's home, `~/Documents/Letter` as on Unix; the deskTop opens there; the File Selector opens and saves in Documents (pictures in Pictures, anything fetched in Downloads) unless a program asks otherwise, and remembers each user's last folder. The search path for fonts, libraries and programs checks the user's own first (`~/Fonts`, `~/Programs`, as Unix's `~/.local`), then the system's (System, Libraries, Drivers, Fonts); each user's list is in their registry. Shortcuts and documents that remember a file store it relative to `~` when it is in the home, so they work for the user wherever the home lives.
- **The users table** (in the machine's registry): name, number, a picture, the home folder, the primary group. **The groups table** beside it (2026-12-14, as Linux's /etc/group): each group's name, number and members; group 0 is "admin". Both are in the registry's protected part, changed only through the User Manager after an admin's password, so a user cannot make themselves an admin by editing a settings file. **Passwords in a shadow file** of their own, System's `Shadow` (as Unix's `/etc/shadow`), owned by user 0 and not readable by others: each user's number, a random 8-byte salt and a salted SHA-256 hash kept as its first 128 bits (16 bytes; shortening a SHA-2 hash is standard practice and keeps it sound), repeated to take about a second on a CoCo 2 so guessing is slow. (NitrOS-9 keeps its passwords as plain text in SYS/password; TIGER can read that file to bring OS-9 users across, and never writes a password back into it.) Not a lock against someone with the disk in hand (nothing is, without encryption), as on NitrOS-9, but no password is ever stored or readable as itself. The current user's number is two bytes in memory; their registry is read at sign-in.
- **Admin (2026-12-20):** an admin is any account in group 0; the first account is one. User 0 (root) passes every check when it is enabled, as Unix's root and OS-9's superuser, but is disabled by default (as macOS). Admin-only work (drivers and drives in Settings, formatting the system volume, the users table, other users' files) asks for an admin's password first, as sudo does; an admin confirms their own.
- **Defaults (2026-12-12):** homes private (owner only), Documents, Pictures and Downloads in them; new files owner read and write, group read, public none (as Unix's umask 027); `USER/Shared` for passing files, anyone may add, sticky; System folders read and run for users, written by admins after confirming; the Kernal, Shadow and drivers immutable, Shadow unreadable by users. A user sets their own theme, wallpaper, input, sound, password and picture, installs programs and fonts in `~/Programs` and `~/Fonts`, and formats removable disks and disks of their own; an admin does the same and, after confirming their password, installs system-wide, changes drives, drivers, users and the machine's settings and formats the system volume. Admins are ordinary users until they confirm, and do not pass a home's privacy without confirming. **Themes per user (2026-12-12):** each user's registry names their theme, loaded by Start-up at sign-in (and when a session is switched back); a user's own themes live in `~/Themes`. The system theme belongs to the system: it lives in System, it is what the sign-in box and the first-start boxes use (no one is signed in), it is the theme of a user who has chosen none, and only an admin changes it. One theme is loaded at a time, so nothing more in memory. Programs keep to their own icons: changing the system's icons (the theme's set for everyone) is admin work (docs/ui-design.md, "Programs' own icons and the system's"). Groups: everyone in "users", admins also in "admin", more made in the User Manager. Automatic sign-in is allowed for anyone, with a warning when the user is an admin.
- **User Manager (2026-12-12):** a system tool for the admin and users flagged admin (anyone else is asked for an admin's password first, as sudo does). It lists the users with their pictures and lets an admin add a user (their home made from New User), remove one (their home kept, moved aside or deleted, as asked), rename one, set or clear a password, add a user to or remove them from groups, admin included (user 0 always stays in it), make and remove groups, change the picture, and choose who signs in automatically. Every user may change their own password and picture from their own settings without it. Its changes go to the registry's users table (names, pictures, homes) and the Shadow file (passwords, admin flags) through the I/O manager.
- **Signing in:** at a cold start, the box that asks the date and time (the Clock panel) also asks who is signing in and their password, in one box. Automatic sign-in (a setting: which user) skips the user and password and leaves the date and time as now; a single-user system signs in on its own. "Switch user" saves the session to swap and brings another back. The Start-up module does all this (no Kernal room needed).
- **Files:** RBF's owner number (two bytes, as OS-9's group and user) and owner and public read and write bits, on TIGER's RBF volumes as on NitrOS-9 disks, so owner numbers mean the same on both, and kept in HyFS, which adds group bits and the flags listed there. Each home folder is its user's, readable by others unless made private. RBF keeps no admin flag on the disk, only each file's owner and its bits; who may pass them is decided when a file is opened, as OS-9's RBF does for its superuser. TIGER's check: user 0 passes always; a user flagged admin passes only after confirming their password for that piece of work (as sudo), otherwise they are an ordinary user; everyone else by the owner and public bits. Admin is membership of group 0 (2026-12-14; the groups table in the registry, read at sign-in and kept in memory for the file checks), so on a NitrOS-9 system the same disk's admins are ordinary users and only user 0 is special.
- **Several at once, later:** text sessions over serial or DriveWire beside the desktop, as OS-9's terminals, when the CoCo 3's preemptive scheduling comes; the managers already keep no hidden state between calls for it.
- **The Task Manager** gets its Users page: who is signed in, their tasks and use.

**Graphics first on the Color Computer 2.** TIGER is a graphical system, so on the CoCo 2 CPU time and Kernal room go to the graphics first, then to the program. The display core and the GUI stay resident in the Kernal at fixed addresses and are called directly; only the fonts' loading and caching side becomes a loadable module. Room freed by the other managers goes to faster drawing first (pre-shifted fonts, unrolled fills and copies). On a MOOH or Color Computer 3, where switching blocks costs almost nothing, each manager can have its own 8K block, the GUI and fonts included; the display core and the pointer stay always reachable (the pointer is drawn in the 60 Hz interrupt).

**Where managers live.** Managers in constant use (display, GUI, I/O with its block layer, RBF and character devices) are resident; occasional parts (sound, speech, printing, the RS-DOS and FAT file systems, the font loader) load when needed and may be swapped out. Managers are modules in System/Drivers, loaded by the Start-up module.

**Scheduling: cooperative, by priority.** No preemptive threads on the CoCo 2 (each would need its own stack, switches cost cycles, and the GEOS API runs one thing at a time). Each pass of MainLoop runs the highest level with work waiting:
1. **Kernal:** interrupts. The 60 Hz tick draws the pointer, scans the keyboard and keeps the clock; kept short.
2. **GUI:** input events, menus, dialogs, drawing waiting to be done.
3. **Application:** the running program's event handlers.
4. **Background:** disk-cache writes, swap read-ahead, printing, sound sequencing, idle reloading.

Rules: when the GUI has nothing to do, its time goes to the program, then to the background. Background work comes in small steps (a sector or a buffer at a time) so a click is answered within a frame. The background is guaranteed a small slice every few frames, so it is slowed but never stopped (a long window drag does not hold up disk writes for ever). Sound's sample-by-sample timing runs on the FIRQ, above everything; working out the next notes stays in the background. A floppy sector stops the CPU for about 8 ms, so transfers stay one sector at a time between frames. On the Color Computer 3 real task switching may come later (separate memory maps for each task); the priority order stays the same. **Cooperative now, preemption kept possible (2026-12-12):** the GEOS API passes everything through r0-r15 in the direct page and other globals, so preempting a call midway would need the whole direct page saved per switch, too costly on a CoCo 2; a misbehaving program is handled by the watchdog and SHIFT+CLEAR+BREAK. So that preemption between programs and background tasks can come on the CoCo 3 (each task its own direct page and map by MMU, nothing copied), managers keep no hidden state between calls beyond what the caller passes in, and protect their shared tables with short sections that block interrupts.

**The Task Manager (2026-12-12; a system tool, not an application).** A desk accessory that opens over whatever is running, refreshes once a second and draws only what changed. Its numbers come from small statistics calls every manager provides, built in from the start.
- **Pages:** Tasks (the program, open accessories, background work; running, waiting or not responding), CPU (each scheduler level's share over the last few seconds), Memory (pool pages, MOOH or CoCo 3 blocks, swap areas and how full, how often the RAM cache saves a disk read), Managers and drivers (resident, loaded or swapped out, and their sizes), Devices (each volume and device and its activity).
- **Actions:** end a program that is not responding (through the watchdog), unload idle modules, flush the caches to disk.
- **Layout (2026-12-12), modelled on KDE Task Manager (a Windows 11-style task manager for Plasma) and Windows' own:** a full-screen window, its pages on the OS's own notebook tabs (apps/uitabs.inc, as System Info and Swap Files). Tasks: grouped (programs, background work, TIGER's own: managers and drivers), each with its status (running, waiting, not responding) and its share of CPU, memory, swap and disk, the totals as percentages at the head of each column; End task (a warning first for TIGER's own); Run new task (a program by name). Performance: a list of small live graphs on the left (CPU, memory, each disk, swap; DriveWire and serial later), the one chosen large on the right over 60 seconds with a grid, under it the big figures (CPU: use, speed, up time, tasks; memory: in use, free, cached, swapped out, with a composition bar in patterns; disk: active time and transfer rate, capacity, file system, system volume, swap on it, kind) and the fixed facts (the CPU, 6809 or 6309, its speed; the machine); a summary view of the graph alone. Devices and Modules: the device table, and the managers, drivers and libraries (resident, loaded, swapped out, their sizes). Later: History (each program's CPU and disk use since start-up) and Start-up (the Start-up module's items, Autostart). Update speed in its options: normal (1 s), low (2 s), paused. **Kernal time (2026-12-12),** an option as Windows' "Show kernel times": the CPU graph shows the Kernal's share as a darker part of each bar. Measured by sampling, not timing: at each 60 Hz tick the interrupt looks at where the CPU was interrupted (the Kernal's addresses, a program's, or the main loop waiting: idle), a few cycles a tick, so it costs next to nothing; the same sampling gives the CPU graph itself before the scheduler does. The graphs stay one colour (patterns), on a CoCo 3 too. Its pages and layout followed, drawn for TIGER's screen in 6809 code of its own.
- **SHIFT+CLEAR+BREAK**, checked by the Kernal in the 60 Hz interrupt so it works however stuck MainLoop is: once, the Task Manager opens; twice quickly, straight back to the deskTop (the key's old meaning, for when even the Task Manager cannot open); seven times within two seconds, TIGER restarts (as systemd's Ctrl+Alt+Del burst): unsaved disk-cache data is written first if it can be, within a short time limit, then the Kernal and system are reloaded from the system volume by the reset button's recovery path, and the deskTop comes back. No confirmation: it is for when nothing else answers.
- **When:** a first version (tasks, CPU, memory) right after step 1 of the order; it grows as each manager arrives.

**Order of the work** (each a release, programs untouched, every boot path tested on a stock 64K, a MOOH, a Color Computer 3 and a Dragon):
1. The I/O manager: the device table and descriptors, routing, and the block layer of storage and files (also gives the floppy driver room; the base for volumes by name).
2. The RAM cache in front of the swap file (moved up 2026-12-12): free pool pages keep the most recent swap pages and the screen saved behind a box, written to the hard drive in background steps, so a full-screen box on a stock 64K with a hard drive appears at once. It becomes part of the memory manager in step 7.
3. The I/O manager's character devices (keyboard, mouse, clock, serial, printer).
4. Sound.
5. The file-system layer of storage and files (RBF and the GEOS layer moved out of the Kernal; RS-DOS, then FAT).
6. The font loader.
7. Memory, last (everything else is loaded through it).

**File systems and big drives (2026-12-12).**
- **The block layer addresses sectors with 32 bits** from the start (the I/O manager, step 1), and handles 512-byte sectors and partition tables (MBR first, GPT possibly) below the file systems; RBF keeps its 256-byte view on top. A large SD card can then hold several volumes, wherever they lie on it.
- **Two file systems: RBF kept standard, and HyFS (2026-12-14; this replaces the earlier plan of two RBF layouts).** RBF stays exactly as OS-9 defines it and is never extended: 3-byte sector numbers, 256-byte sectors, volumes up to 4GB (the allocation map's 2-byte size forces 8K clusters at that size), files limited by their 48 segments to about 805MB (less when fragmented), 29-character names; NitrOS-9 reads and writes it. It is the format for floppies, the boot volume, small images and exchange with OS-9; GEOS files on it keep the single-file layout of docs/geos-on-rbf.md (a version 2 of that layout also keeps record type tags). The only thing TIGER adds on RBF is a rebuildable cache: a hidden file in each folder with its files' GEOS types and icons, each entry keyed by the file's descriptor sector and modified date, so a folder opens without reading every file; stale entries are rebuilt, and nothing is lost if the cache is deleted. TIGER's own writes to RBF use the best-fit, contiguous allocation rules below. **HyFS** (Hybrid File System; named RIBF, Record-Indexed Block File, until 2026-12-21: VLIR's indexed records on RBF's block file, a hybrid of both) is TIGER's native file system for hard drive and SD partitions (partition type $54), a module of its own; NitrOS-9 does not read it unless someone writes a driver from its open specification. The boot volume stays RBF while the Kernal's resident file-system code is RBF's; booting from HyFS can come later through the Start-up module. RBF volumes TIGER makes are partition type $4F with the partition table's "created by TIGER" flag, which is what lets the Partitions tool resize and move them.
- **HyFS addresses: 24+8 zones (2026-12-14).** The volume is divided into up to 256 zones of up to 2^24 clusters. A file lives in one zone: its descriptor holds the zone byte once, and its extents hold 24-bit cluster numbers (6 bytes an extent), so all the busy arithmetic is 24-bit and shares the Kernal's routines with RBF (6309 versions patched in at start-up, as tools/mk6309.py does); the zone byte is joined on only when a cluster becomes a device sector. Directory entries hold a file's full 4-byte descriptor address, so a folder may hold files from any zone. Clusters of 256 bytes to 32K are chosen at format time: one zone is 4GB with 256-byte clusters and 32GB with 2K; 256 zones reach 1TB to 128TB. While the drivers' sector numbers are 3 bytes only zone 0 exists (4GB a device); widening the block layer by one byte opens the rest (1TB with 256-byte sectors, 2TB with 512-byte). File sizes and positions are 4 bytes (files up to 4GB). A format version byte in the volume header. Its own structures big-endian; GEOS file contents little-endian, as now.
- **HyFS files: VLIR and RBF merged (2026-12-14).** Every file is a set of numbered records, each with its own extents (a few in the descriptor, an overflow block only when fragmented): as VLIR a record grows, shrinks, is inserted, replaced or deleted without moving the others, and a deleted record frees its clusters at once; as RBF each record is byte-addressable and up to 4GB. A plain file is record 0 alone; a file of up to about 100 bytes keeps its data in the descriptor. A changed record is written to new clusters and then switched in the descriptor with one write, so a power cut leaves the old record or the new one. GEOS programs see records 0-126 through OpenRecordFile, PointRecord and ReadRecord; TIGER's own programs may use more. **Typed records:** each record may carry a 4-character type tag (`TEXT`, `PICT`, `ICON`, `THMB`, `SND `, `FONT` ...), and a TIGER call finds a file's record by type, so other programs can use a file's text, picture or thumbnail without knowing its format (GEOS scrap formats for text and pictures). **System records** above the GEOS range, made only when used: the GEOS header block, the icon, the Info box comment, a thumbnail. Copying to RBF packs a file into the `GEO` single-file layout; copying back unpacks it. Permissions cover the whole file, not each record; no record is shared between files.
- **HyFS descriptors and directories (2026-12-14).** One 256-byte descriptor holds a file's owner and group, permissions, kind, times, GEOS type and class and its record table. A directory entry (variable length) holds its length, the name's length and 16-bit hash (on the case-folded name), the descriptor address, kind, flags, GEOS type and size, then the name, so a list view reads no descriptor and an icon view reads only those on screen. A folder is a file of kind folder: a small one keeps its entries in its descriptor; its parent is in its descriptor (`..` is supplied, not stored); its entry count is kept; above about eight sectors of entries it gains a rebuildable hash index record (name hash to sector); a `VIEW` record keeps its view mode, sort order, window and icon positions. No nesting limit beyond the path length; a move checks a folder is not put inside itself; moving a folder within a volume is one entry out, one in and the parent pointer. System, USER and each home carry a system-folder flag (not trashed or renamed without an admin). The root folder's descriptor is fixed in the volume header.
- **HyFS file kinds (2026-12-14).** A kind byte in each descriptor: normal, folder; swap (one contiguous extent made at creation, never moved, bypasses the cache, never trashed or copied, listed in the volume header so SwapScan finds it without searching); temporary (deleted at the next start-up: scratch and spool files); system (protected and hidden; changed only by an admin). **The Trash is a bit:** trashing sets a trashed bit in the directory entry and records who and when in the descriptor; nothing moves; Put Back clears it; Empty (after a confirmation) frees the clusters. Folder windows skip trashed entries; trashed names do not count in name clashes (a returning file gets " (2)" if needed); trashing a folder sets the bit on the folder alone. A per-user list of trashed descriptors is the index the Trash view opens from (rebuilt from the bits if damaged). Trashed space is reclaimable: when space runs low the oldest trashed files are freed first. On RBF the Trash works as today.
- **HyFS names (2026-12-12, 2026-12-14):** as in "Names" below: up to 255 bytes of UTF-8, case-preserving and matched without case for ASCII and Latin-1 (full Unicode folding is too large), any byte but NUL and `/`. Copying to RBF shortens a name past 29 characters with a `~1` ending, and TIGER says so first.
- **HyFS times (2026-12-14).** Created, modified (contents) and changed (name, permissions, owner, trash state); no access time (it would turn every read into a write). Stored as fields, not a count of seconds: a 2-byte year, month, day, hour, minute, second (7 bytes), shown and compared with no division. The modified time is written once, at close or when the cache flushes. While the clock is not set, files get a "time unknown" mark (shown as "-"), never a made-up date. Copies keep created and modified times (seconds are lost on RBF). Local time, as RBF, FAT and the Clock panel; the volume header records the zone offset in use. **The clock without a battery:** once set or confirmed, the time is saved in the registry at shut-down, when the disk cache flushes and at least every 15 minutes (at shut-down only on a floppy-only machine). At start-up the clock begins at the later of the saved time and the newest "last mounted" time of the volumes attached (kept in each HyFS header), so it never goes backwards; the date-and-time box (with sign-in) shows it filled in, and if it is skipped the time is used marked estimated. A real clock (a DriveWire server's time, a clock cartridge) is used instead when found.
- **HyFS speed and fragmentation (2026-12-14).** Allocation groups inside each zone, with a small table of each group's free count and longest free run, plus a free-cluster count and a next-free hint in the header, so the allocation map is almost never scanned. A file's descriptor and data go in its folder's group, a VLIR file's records together, a new folder in the emptiest group. Delayed allocation (clusters chosen when the cache writes); a growing file reserves a contiguous run ahead (larger for files that keep growing; the rest freed at close); best fit from the summaries; an extent that grows into the next free run is lengthened. About 5% of the volume is held back for allocation (the Trash emptied first). Reserved runs are marked "not yet written" in the extent's length field's top bit, so preallocation and new swap files need no zeros written. A Defragment tool in Disk Utilities shows how fragmented a volume is and rewrites files of many extents, worst first, each copied to a new run, switched with one write, then the old clusters freed; it can also gather free space; later it runs in small steps at the scheduler's background level. It works on RBF volumes too (the result is standard RBF), where it matters for the 48-segment limit.
- **HyFS safety (2026-12-14):** metadata written in order (data, then descriptor, then directory entry); a "dirty" flag and a quick check at mount when set (a small metadata journal later only if needed); CRC-16 on the volume header, descriptors and directory blocks; a copy of the header at the volume's end. Left out: compression, encryption, snapshots, deduplication, access lists (the permission flags instead), setuid (a program needing admin rights asks for the password), a full data journal, sparse files, hard links, extended attributes (typed records instead). Its 4-byte values reach programs through the 32-bit pseudo-registers and the math API (boot-and-drivers.md section 18), added with it.
- **HyFS compression (2026-12-21), as NTFS's and ZFS's:** per file, folder and volume, "good enough": LZSA2's block format (the tightest that still unpacks in real time on a 6809; TIGER's own code) in fixed units (2K, 4K or 8K) so random access unpacks one unit; units that don't shrink stored as they are; the 6309's TFM used when present. Usable on a 64K Color Computer 2 with a hard drive (2K units; the packer loaded only to save; buffers from virtual memory, the swap, when the pool is short). Swap files are never compressed. The state is shown as Windows shows it: a folder entry's "compressed" flag, reported by the file-system information call, marked on the deskTop by the theme and set in the Info box. Version 2 of the layout; docs/hyfs.md, "Planned: compression". It follows HyFS writes.
- **HyFS permissions and users (2026-12-14), as ext4's:** the owner is RBF's owner word (a group byte and a user byte: up to 255 of each), so ownership survives copies between RBF and HyFS; read, write and execute for owner, group and public; on a folder, read lists it, write creates, renames and deletes in it, execute enters it; sticky (only a file's owner or an admin deletes or renames it: `USER/Shared`); inherit group; immutable; append-only; with hidden, system, protected, archive and contiguous. Optional per-user quotas: a table in the header of each user's clusters. **Groups work as Linux's (2026-12-14):** groups and their members are listed in a groups table in the registry (as /etc/group; anyone may read it, only an admin changes it); a user has one primary group (new files take it unless the folder inherits its own) and may belong to others; **admin is membership of group 0, "admin"** (as Linux's sudo group), user 0 always a member, and admins still confirm their password before admin work. System/Shadow keeps only the salted password hashes (as /etc/shadow) and, on HyFS, is of the system kind, owner-only and immutable. RBF volumes keep OS-9's owner and public bits only.
- **Names (2026-12-12), as ext4's:** files and volumes up to 255 bytes of UTF-8; any byte but NUL and `/` (volume names not `:` either, which ends one in a path: `Work:/USER/Letter`); variable-length directory entries; paths up to about 1024 bytes. Case-preserving and not case-sensitive, as Windows and macOS (`letter` finds `Letter`); two names that differ only in case, copied in from Linux, need one renamed. GEOS programs see a 16-character short form (as Windows' `LONGFI~1`), the long name kept. Characters a font lacks show as a placeholder; the bytes are kept exactly.
- **Each file system a module** under the file-system layer, one interface (mount, find, read, write, list a folder, make an empty volume), loaded when a volume of its kind is attached and swappable; volumes by name, the Computer view and the device table work the same for every one. How far each can go on a CoCo (code, RAM and speed decide, not disk size): RBF, HyFS, RS-DOS and DragonDOS fully; FAT12/16 with VFAT long names and FAT32 fully (FAT32 the one most useful for SD cards shared with a PC); exFAT from its published specification, reading first; ext2 possibly, ext4 reading its simpler features at most; NTFS reading at most, a stretch.
- **Long names:** GEOS names are 16 characters; VFAT, exFAT and NTFS keep long Unicode names. TIGER shortens them where it must (as Windows did with 8.3 names) and shows them in full where there is room; the characters mapped to TIGER's set.
- **One Format for every disk type.** Formatting is two steps: the tracks (one track writer for the CoCo and the Dragon, choosing by machine; every type here has 256-byte sectors, 18 a track, and differs in tracks and sides) and an empty volume, written by the file system's own module. Format gets a "Type" choice of the kinds the drive can make: TIGER (HyFS), TIGER on RBF (NitrOS-9 compatible), NitrOS-9 (RBF without TIGER's folders and swap file), RS-DOS (directory and allocation table on track 17), DragonDOS (its layout to be checked against real disks first). The one track writer comes with the next release; the types with step 5.

Floppies and floppy-only machines are legacy (2026-12-12): they keep working, but the work is aimed at hard drive and SD systems, and memory savings for floppy-only machines are no longer a goal.
The cooperative scheduler is built alongside step 1, so the managers follow it from the start. Drawing speed on a stock CoCo 2 is measured before and after every step.

## Hard-drive centric (decided 2026-12-07)
Floppy disks are now rare and costly, and most users run a CoCo SDC, an IDE or SCSI drive or DriveWire, as NitrOS-9 EOU does. TIGER follows suit; see also CONTRIBUTING.md.
- **Boot disks are 2MB images.** One universal image (TIGER2MB, 8.3 names) boots on every interface: the loader reads it through the ROM's DSKCON, detects the interface and loads its driver from System/Drivers. It carries a 256K swap file. RESCUE.DSK is a 2MB repair image with 128K of swap. A floppy remains a fallback for testing and emergency repairs.
- **The 0.719 overlay norm for a 64K machine without a hard drive is withdrawn.** The 6K + 6K rule no longer applies.
- **The one memory rule left:** the code running at any moment must fit the pool; everything else lives in virtual memory. A program that runs within the 2MB minimum need not otherwise worry about RAM.
- **RAM cache:** free pool pages act as a cache in front of the swap file and the disk, so a stock 64K uses its spare RAM as a swap buffer.
- **The whole screen behind every box is kept.** A MOOH or a Color Computer 3 keeps it in extended RAM. A stock 64K keeps it in the swap file: Swap Windows (TIGER Prefs byte 47) is on by default whenever the swap file is on a hard drive. With no swap file, the 3K save-under area and pages borrowed from the pool are used (0.719).
- **Themes:** the full-size layouts are the normal records on every machine; the 3K layouts are the fallback for a machine with no swap file, checked through the `fit=3k` / `fit=redraws` marks (see themes.md and the theme plan).
- **Overlay linker (planned):** the linker splits a program into VLIR records automatically and turns calls between records into far calls, so developers do not manage overlays by hand.
- **Two tiers (planned):** Full (hard drive, SD, MOOH or Color Computer 3) gives the deskTop free rein; Basic (a 64K booted from a floppy) locks the deskTop to its fixed layout.
- **deskTop as a full icon system (planned), in four stages:** desk icons anywhere and remembered, with Clean up; files placed freely inside a window; files and folders on the desk; several windows at once with dragging between them.
- **Also planned:** as many drives as memory allows, known by name (2026-12-15; was up to 8, A-H), and Format for an unformatted hard drive or image.

## Memory and swapping
The Kernal, drivers, pointer, screen and the current app's main module stay resident; everything else swaps in fixed 8K chunks, on both bare metal and NitrOS-9.
This follows C64 GEOS, which loads VLIR overlay modules on demand and writes the app to a swap file while a desk accessory runs. CoCoMax and Color Max used disk swapping, including on a separate floppy, so the approach is proven on the CoCo.
**CoCo 2 memory budget (draft)**
In the SAM's all-RAM mode a 64K CoCo 2 has 65,280 bytes of RAM (`$0000–$FEFF`); `$FF00–$FFFF` is I/O. The draft below leaves a free pool of about 25K for the running app, its overlays and the RAM cache, slightly more than the roughly 23K that C64 GEOS gives applications (`$0400–$5FFF`).

| Address | Size (bytes) | Contents |
| --- | --- | --- |
| `$0000–$00FF` | 256 | Direct page: pseudo-registers r0–r15, hot Kernal variables |
| `$0100–$01FF` | 256 | System tables: page-allocator bitmap, handle and swap tables, secondary interrupt vectors |
| `$0200–$03FF` | 512 | Stack |
| `$0400–$1BFF` | 6,144 | Screen (PMODE 4, on a 512-byte boundary for the SAM) |
| `$1C00–$33FF` | 6,144 | Background buffer |
| `$3400–$97FF` | 25,600 | Free pool: app, overlays, data, RAM cache |
| `$9800–$FEFF` | 26,368 | Kernal, drivers, system font, jump table at a fixed address |

Kernal budget within `$9800–$FEFF` (targets, to be checked as code is written):

| Component | Target size |
| --- | --- |
| Core: MainLoop, menus, icons, dialogs, processes, graphics and text API, memory manager and swap layer | 13K |
| File system: RBF with the GEOS layer on top, VLIR, disk cache (Commodore emulation and RS-DOS drivers loaded only for import and export) | 3K |
| Video driver: primitives, pointer, row and mask tables | 3K |
| Disk driver: floppy with time-sliced transfers (DriveWire or CoCoSDC driver loaded instead when used) | 2.5K |
| Keyboard and input drivers | 1.5K |
| Background task scheduler, beep, clock | 0.75K |
| System font | 1.5K |
| Jump table (about 170 entries) | 0.5K |
| Total | 25.75K |

- Printer drivers and other rarely used parts load on demand from disk and do not stay resident.
- To verify against hardware documentation: in all-RAM mode the SAM redirects the 6809's interrupt vectors (`$FFF2–$FFFF`) to RAM at `$BFF2–$BFFF`, which therefore sits inside the Kernal area and must hold its vectors.
- If memory runs short: move rarely used Kernal routines (file selector, font loading) into overlays; let apps that can redraw themselves skip the background buffer (6K); or swap the background buffer out while an app is idle.

**Memory model**
RAM and swap form one continuous pool in the eyes of apps; only the Kernal tells them apart.
- **Fixed anchors only:** I/O and interrupt vectors at `$FF00–$FFFF`; the Kernal jump table at a known address; the screen on a 512-byte boundary for the SAM, allocated at boot with the background buffer. Everything else is position-independent and placed dynamically.
- **Page allocator:** memory is handed out in 256-byte pages tracked by a bitmap (32 bytes for 64K), as in OS-9. The direct page can sit on any page, so each app's pseudo-registers can too.
- **Fragmentation:** large, long-lived blocks (screen, background buffer, resident drivers) are allocated first at boot; swap uses whole 8K runs.
- **Handles:** apps allocate blocks and receive handles, not fixed addresses. Before use an app locks a block, and the Kernal brings it into RAM and returns its address; after use it unlocks it, so the Kernal may swap it out. The CoCo has no hardware page faults (no MMU on the CoCo 2; the GIME MMU remaps but cannot trap), so this replaces Linux-style invisible swapping. On the CoCo 3, locking a block held in a spare MMU page is just a remap.
- **Memory status:** a desk accessory or the desktop's information window shows RAM used and free and swap used and free, like Linux's free command, plus the total. Each swap disk adds to that total: a 35-track swap disk holds about 17 slots, or 136K, so a CoCo 2 with one swap disk sees its free RAM plus 136K as one pool, and each extra swap drive adds more. Only blocks locked at the same moment must fit in real RAM.

**Disk cache**
Free RAM is never idle: like Linux's page cache, unused pages hold a disk cache, and the allocator reclaims them first whenever an app needs memory.
- Caches whole tracks read with the read-as-it-arrives technique, plus directory and GEOS header blocks, so browsing and reopening files rarely touch the disk.
- Write-through by default, so data reaches the disk immediately and nothing is lost if the power goes off or a disk is removed. An optional delayed-write mode flushes when idle and before any disk change.
- CoCo drives have no disk-change signal, so the cache is invalidated whenever GEOS asks for a disk to be inserted, and a quick check of the disk's directory sector confirms it is the expected disk before cached data is trusted.

Disks are removed like an SD card on a modern computer: an Eject command on the desktop (and in disk dialogs) finishes any pending writes, shows a "Please wait" message while it does, then says the disk can be removed. With write-through caching the wait is only for a write already in progress; with delayed writes it includes the flush.
**Shutdown**
A Shut Down command on the desktop, alongside a Quit to BASIC option like C64 GEOS's, leaves every disk safe for RS-DOS:
1. Ask the running app to save or discard unsaved documents.
2. Flush any delayed writes from the disk cache and write each disk's RBF allocation bitmap and directory sectors.
3. Close the swap areas, marking their session as ended so their contents are never mistaken for valid data.
4. Stop the drive motors.
5. Restore the machine for Disk BASIC: interrupt vectors, text video mode, ROM mapping on the CoCo 2, and MMU, GIME and CPU speed settings on the CoCo 3.
6. Either show that it is safe to turn the computer off, or return to Disk BASIC.

If power is lost without a shutdown, write-through caching means document data is already on disk, and the session ID marks any swap contents as stale on the next boot.
**Swap partition and swap file (decided 2026-10-31; as built, swap is the `.swap` file only: see the file system section)**
- On a standard single-sided floppy (35 tracks, about 157K), a **swap partition** is at most **32K** and at least **8K**, in 8K steps to match the 8K swap blocks; the user picks the size. Below 8K a partition makes no sense: use a swap file instead.
- A **swap file** is the flexible alternative: almost any size, on any disk with room, and it can be deleted later to get the space back. Apps' scratch files (the chess disk's, for example) are swap files made on demand.
- Larger media (double-sided drives, hard drives, SD) can hold larger partitions; the floppy limit keeps the base system disk usable.
- Partitions on floppies are the storage manager's own feature (as far as known, NitrOS-9 has none on floppies; its partitions are hard-drive offsets in device descriptors). The swap partition is a run of sectors marked in use in the RBF allocation bitmap and recorded by TIGER, so the disk stays a valid RBF disk that NitrOS-9 can read, simply with less free space - the same way the boot track is kept.

**RAM cache for virtual memory**
The same rules apply on every machine and memory size, CoCo 2 and CoCo 3 alike; only the amount of RAM differs.
- Unlocking a block does not evict it; blocks leave RAM only when another block needs the space.
- The least recently used block is evicted first.
- Clean blocks (unchanged since loaded, such as code overlays) are dropped with no write; only modified blocks are written to swap.
- Bookkeeping is a few bytes per 8K block, well under 256 bytes even with several swap disks. Handles let the Kernal place blocks anywhere without copying.
- On the CoCo 3, cached blocks sit in spare MMU pages; on a 512K machine most swapping never reaches the disk.

Rough CoCo 2 budget, to be refined in the memory budget task:

| Item | Approximate size |
| --- | --- |
| I/O page | 0.25K |
| Screen (PMODE 4) | 6K |
| Background buffer | 6K |
| Kernal, including system font | 16–20K |
| Drivers (video, input, disk, serial) | 4–6K |
| Direct page, Kernal variables, allocator and swap tables | 1–2K |
| Resident total | about 33–40K |
| Free pool | about 24–31K |

After a typical 8–10K app main module, about 16–20K remains: room for about two cached 8K blocks. Reloading an 8K block from floppy takes roughly 0.5–1 second; from the cache it is instant.
**Hard drive swap**
A hard drive or SD volume can hold a large swap area that joins the same pool, on the CoCo 3 or the CoCo 2.
- The user sets its size in preferences, for example 4MB on an 80MB drive, and can grow or shrink it.
- 4MB is 512 blocks of 8K; at a few bytes per block the table is a couple of kilobytes, kept in its own MMU page on the CoCo 3.
- Hard drive and SD interfaces are far faster than floppies and need not stall the CPU, so swapping is much more comfortable.
- The 6809 still sees only 64K at a time (eight 8K MMU pages on the CoCo 3), so apps work through many blocks, locking a few at once, as GEOS apps already do with VLIR records and modules.
- Best suited to large documents, many apps parked by the task switcher, and the development tools' symbol tables.

**Principle: apps rely on the OS for memory (2026-10-31).** An app should not have to manage memory; the Kernal does. In practice: each app gets the address space it needs, mapped by the Kernal; big data lives in files and VLIR records, which the Kernal keeps in its RAM cache or fetches from disk as it decides (the GEOS way, so ported GEOS code already works like this); code larger than the window is split into modules that the Kernal maps in on far calls generated by the linker; and geoC and geoBASIC place far data automatically. The GIME cannot trap an access outside the mapped window, so instead **the OS guarantees that whatever an app works on fits in the window** : data is kept as objects (records, blocks); when an app locks an object, the Kernal maps all of it, in consecutive slots, and returns a plain pointer, so no app code ever slides a window or sees an 8K boundary. To guarantee this the Kernal spends memory: an object is placed in whole 8K pages of its own when it is larger than a page (a 9K object takes 16K), while objects that fit in one page share pages. The single limit is the window's size (the app's address space less the common area, about 32K): one object cannot be bigger, so larger data is split into objects, as GEOS apps already split documents into VLIR records. The same lock-and-get-a-pointer call works on the CoCo 2, where the Kernal copies the object into place instead of mapping it, so apps are written once for both levels. This sits on top of the EMS-style design below, it does not replace it: every object still lives in the one large virtual address space (up to the whole swap area), and locking an object is the Kernal placing the sliding window over that object's range for the app. The guarantee only governs where objects are placed in the virtual space (large ones page-aligned, so one placement shows all of them). **Apps never move the window themselves** (2026-10-31: app-controlled mapping is dangerous even with one program running): every mapping goes through Kernal calls that name an object by its handle and check the request against it, so an app cannot map memory that is not its own, or the Kernal's. Data bigger than one object is reached through the Kernal too (records, or a handle plus an offset), and geoC and geoBASIC do this for the programmer.

**Sliding window (CoCo 3)**
On the CoCo 3 the Kernal keeps the swap pool as one continuous virtual address space and shows parts of it through a sliding window of MMU slots, much as EMS expanded memory worked on MS-DOS PCs, except that only the Kernal moves the window (see the principle above).
- The window is 2–4 consecutive 8K MMU slots (16K–32K) in the app's address space.
- Behind it is a continuous virtual address space up to the full swap size, for example 4MB on a hard drive.
- When an app locks an object (or asks for a part of a large one by handle and offset), the Kernal places the window over it and maps the matching 8K pages into consecutive slots, so data crossing an 8K boundary looks continuous within the window.
- Sliding to pages already in RAM costs only a few MMU register writes; pages on disk are swapped in first under the normal cache and eviction rules.
- The GIME cannot trap accesses outside the window, so the window moves only on Kernal calls, never on its own; the Kernal checks every request against the object's handle. It is for data, not code, and contiguity is limited to the window size.
- geoC's far pointers and huge arrays, and geoBASIC's large arrays, compile to those Kernal calls; geoAssembler offers the same calls through library macros.

The CoCo 2 has no MMU, so a window would mean copying 8K blocks; it keeps the handle-based approach instead.
**Virtual address space**
TIGER keeps a virtual address space larger than the 6809's 64K, for both data and code, while the CPU sees a 64K window at any moment.
*Data*
- Data in the virtual space is reached through the sliding window (CoCo 3) or handles (CoCo 2).
- It cannot slide automatically for raw machine code, since nothing traps out-of-window accesses, and emulating every instruction would be far too slow.
- It is automatic at the language level. geoC emits a check before each far-pointer access: about 10 cycles when the data is already mapped (about 5.6 microseconds at 1.79 MHz), about 50–100 cycles for the Kernal call that maps it when the page is in RAM, a disk read otherwise. The geoBASIC interpreter places large arrays and strings in far memory the same way. Assembly programmers lock objects or call the same Kernal routine through a library macro.

*Code*
- A program's total size can exceed 64K. It is split into position-independent modules, each fitting a code window of one or two 8K slots.
- Because modules are PIC, the Kernal maps any module into any free slot without relocation.
- Calls between modules go through a Kernal far-call trampoline that maps the target module, jumps to it, and restores the caller's mapping on return.
- A common area stays mapped at all times: the Kernal, stack, direct page, I/O and shared data.
- On the CoCo 3 a far call costs a few MMU register writes; modules page in from RAM or, with a hard drive, from swap. On the CoCo 2 a far call to a non-resident module loads it into the overlay area, as GEOS VLIR overlays already do.
- Rules: a routine cannot run past its module unless pages are mapped consecutively; pointers passed between modules point into the common area or are far pointers. geoLinker and geoC generate the trampolines automatically.

Precedent: OS-9 Level 2 gives each process its own 64K map drawn from up to 2MB; the C128 and MS-DOS ran oversized programs through banked or overlaid code.
**How swapping works**
- The unit is 8K, matching the CoCo 3's MMU page size, so one swap API covers both machines.
- Code overlays are never written out; they are re-read from the app's own VLIR file. Only modified data goes to swap.
- Modules are grouped so common actions such as typing and scrolling never swap; printing, setup and dialogs make good overlays.
- Apps call swap-out and swap-in only. The Kernal's swap layer decides where data goes.

**Where swap lives**
The swap layer looks in this order:
1. Free MMU pages (CoCo 3 only): an instant bank switch. A 512K machine rarely goes further; a 128K machine in 640-wide mode may, since its screen and background buffer take about 64K.
2. A drive or volume assigned to swap in preferences.
3. The app's own disk, in its reserved swap area.
4. None available: a dialog asks for a scratch disk or free space. It never fails silently.

Preferences assign each drive a role: system or app, documents, or swap and scratch. The CoCo controller supports up to four drives; several swap drives form one pool, or each app or desk accessory gets its own. A chunk is never split across drives. DriveWire and CoCoSDC volumes take the same roles.
Apps such as geoWrite and geoBASIC can ship on their own floppies with a reserved swap area. The Kernal stays resident, so the boot disk can be removed after startup. geoBASIC may need a larger swap area than geoWrite.
**Swap disk specification**

| Item | Specification |
| --- | --- |
| Chunk | 8K of data |
| Slot | 2 tracks = 36 sectors = 9K: 32 data sectors + 4 metadata sectors |
| RS-DOS fit | 1 slot = 4 granules (a granule is half a track) |
| RBF fit | Swap file allocated as one contiguous run when the disk is prepared |
| Dedicated swap disk | Header on the first track; about 17 slots on a 35-track disk |
| App disk | Swap area preallocated and contiguous; never grown during a session |
| Header | Signature (e.g. GSWP), version, chunk size, slot count |
| Slot metadata | Owning app or desk accessory, dirty flag, session ID; swap from an earlier session is treated as stale |

**Transfer efficiency**
On Tandy controllers the CPU is held on HALT during sector transfers and interrupts are masked, so the aim is few, large, predictable transfers.
- Read sectors as they arrive under the head; each has a known destination, so a track takes about one revolution (about 200 ms at 300 RPM).
- Format swap disks with an interleave tuned for HALT-driven reads.
- Keep the motor running a few seconds after a swap to avoid spin-up delays.
- Use the drive's fastest step rate, as a setting.
- Write only dirty chunks.
- Read-after-write verification of swap data is optional (a setting); the controller already checks the CRC.
- One track per operation: interrupts are re-enabled between tracks so the busy pointer moves and input is noticed.
- CoCoSDC transfers blocks without HALT stalls and needs no special tuning. DriveWire also blocks the CPU and follows the one-track rule.

**Time-sliced transfers on HALT controllers**
HALT-based controllers are common, so the Kernal time-slices floppy access at sector granularity, giving the appearance of background disk activity. This is the primary approach on those controllers; one track per operation is the fallback. Together with read-as-it-arrives and tuned interleave, it is TIGER's counterpart to GEOS's diskTurbo for the 1541. diskTurbo ran custom code on the 1541's own processor; the CoCo controller has no processor, so the same kind of speed-up lives in the Kernal's disk driver.

| Event | Time |
| --- | --- |
| One byte arrives | 32 µs (about 28 CPU cycles on a CoCo 2) |
| One sector's data (256 bytes at 250 kbit/s) | about 8 ms |
| Sector spacing (18 sectors at 300 RPM) | about 11 ms |
| One revolution | 200 ms |
| One 60 Hz frame | about 16.7 ms |

A sector's transfer must be atomic, but the CPU need not be halted while waiting for the right sector, which can take up to 200 ms.
1. Seek in the background; the controller signals when the head arrives.
2. Read one sector ID, then predict each sector's arrival by timing from it.
3. Engage HALT only just before the wanted sector, read it in about 8 ms, then release the CPU.
4. Run the pointer, input and driver tasks in the gaps between sectors.
5. Format swap and scratch disks with a gapped interleave (for example every other sector), so free CPU time always falls between wanted sectors.

Trade-off: a gapped interleave roughly halves throughput (about two revolutions per track instead of one) but keeps the pointer moving at nearly full frame rate. A setting chooses smooth or fast.
Caveats: it depends on exact controller behaviour (HALT, NMI and command-completion signals), and timing prediction must tolerate small drive-speed variations. Emulators may not model the timing precisely, so real hardware is the final test.
To verify before the spec is final: the exact HALT and NMI behaviour of the Tandy controllers, checked against controller documentation and NitrOS-9's floppy driver.

## geoPaint
C64 geoPaint is the reference: the CoCo 2 version follows its look, tools and behaviour, and the CoCo 3 version adds what its graphics modes allow. Pictures within C64 colour rules save as standard geoPaint documents that open on a C64; the CoCo 3 adds an extended format for pictures that use its full colour.
**Document format**
A geoPaint document is a full 640×720-pixel page, stored as a 45-record VLIR file. Each record holds a 16-pixel strip of compacted bitmap plus C64 colour data (one foreground and background colour per 8×8 cell). The page is about 57K of bitmap plus 7K of cell colours. These details are from memory and must be verified against the Programmer's Reference Guide.
**Memory**
- CoCo 2: only the strips in view stay resident; the rest swap, with VLIR records as the swap unit. C64 geoPaint works the same way.
- CoCo 3 with 128K: some strips resident, the rest swapped.
- CoCo 3 with 512K: the whole page in RAM, so scrolling is instant.

**Versions by machine and mode**

| Machine | Mode | Canvas | Colour handling | Reference |
| --- | --- | --- | --- | --- |
| CoCo 2 | PMODE 4, 256×192 | Small window | Edits monochrome; artifact colour as a display option; C64 colours preserved on save | C64 geoPaint |
| CoCo 3 | 320×200, 16 colours | C64-width window | Full display and editing of C64 cell colours | C64 geoPaint |
| CoCo 3 | 320×200, 4 colours | C64-width window | Limited colour display; full colour data preserved | C64 geoPaint |
| CoCo 3 | 640×200, 4 colours | Larger window | Edits monochrome; colour data preserved | geoPaint 128 (80-column), if confirmed |

**CoCo 3 version**
The CoCo 3 version follows geoPaint 128 rather than the 64K original: it uses the extra memory and wider screens instead of staying within C64 limits.
- More of the page on screen at once, and the whole page in RAM on 512K machines.
- Colour: the GIME shows 16 colours chosen from 64, like EGA, but a geoPaint file holds only two C64 colours per 8×8 cell. Two file formats. Standard geoPaint is fully compatible with the C64, C128 and CoCo 2. An extended CoCo 3 geoPaint format keeps everything the GIME can do: any colour on any pixel, the 64-colour palette and wider modes. It uses the same VLIR structure with extra colour records and a different class string in the header, so older versions don't misread it.
- geoPaint picks the format automatically: a picture using only C64-compatible colour (a palette approximating the C64's 16 colours, two colours per 8×8 cell) saves as standard geoPaint; one using CoCo 3 colour saves in the extended format. "Save as standard geoPaint" remains as an explicit export, reducing each cell to its two most-used colours mapped to the nearest C64 colours. The Deluxe Paint-style program still goes further, with brushes and other tools geoPaint lacks.
- Palette approximations exist in composite and RGB versions.

**GUI palette rule (CoCo 3, all apps)**
Two palette entries, black and white by default, are reserved for the GUI, so menus, dialogs and the pointer stay readable whatever an app does with colour. In C64-compatible mode these are the C64's own black and white, so pictures still use all 16 colours. In palette-editing modes, users edit the remaining 14. The pointer is drawn only in these two GUI colours, a black outline with a white fill, so it stays visible over any picture. The CoCo 2 has no palette to protect: its four artifact colours (black, white, orange, blue) are fixed, so in four-colour mode the GUI, the pointer and apps may use any of them, and the user can choose the pointer's colour. The boot test fixes the orange/blue phase, so a requested colour appears as intended. The pointer's lines are two pixels wide so each colour shows solidly rather than as fringes.
As in C64 GEOS's Preference Manager, users choose the GUI colours (screen, pointer and background pattern) in preferences, on both machines. Apps never change the two reserved entries, so a picture's palette can't hide the GUI. Preferences refuse a choice that makes the two GUI colours too similar to read, and the boot-time key still resets the display to a safe setting.
**Display and speed**
- The canvas window takes its size from the video driver.
- Scrolling moves in 8-pixel steps so redraws stay byte-aligned.
- Tools draw into the page buffer; only changed areas are copied to the screen.

**Precise drawing**
- Snap mode is off over the canvas; velocity mode with smoothing applies.
- Arrow keys nudge the pointer one pixel at a time.
- A zoom mode for pixel editing, as in C64 geoPaint.
- The Hi-Res Joystick Interface driver gives the best freehand drawing.

**Tools**
Pencil, line, rectangle, oval, fill, eraser, the GEOS 8×8 patterns, text in GEOS fonts, and copy to Photo Scrap. Flood fill is a scanline fill with a small, bounded stack. One-level undo keeps a copy of the window area, swapped to disk on the CoCo 2 if needed.
**Build order**
1. A viewer that loads, displays and scrolls geoPaint files, proving the format handling.
2. Saving, round-trip tested against C64 geoPaint in the VICE emulator.
3. Basic tools, then fill, text, zoom and undo.
4. CoCo 3 colour editing and the 640-wide layout.

## Development kit and IDE
A unified IDE is the front end for assembly, C and BASIC, and matters most for bare-metal TIGER, where no other native tools exist.
- One code editor with line numbers, a fixed-width font and jump-to-error, reading and writing geoWrite-format source for compatibility.
- One build-and-run command; the IDE picks the right tool for each file's language.
- One debugger for assembly and C, and the run environment for BASIC.
- Projects: source files, settings and the CoCo 2 or CoCo 3 target.
- The IDE core stays resident; each language is a VLIR overlay module loaded on demand: assembler first, C later, and a BASIC interpreter module. New languages can be added as modules.
- On the CoCo 3, a 640-wide layout can show editor, build output and debugger together.
- The language tools also work on their own, for batch builds and the classic separate-tool workflow.

Under NitrOS-9, existing OS-9 tools (Microware C, assemblers, Basic09) already run natively. They still need GEOS headers, libraries and a linker that builds GEOS apps, and the IDE could act as a front end for them.

## geoAssembler
A 6809 version of geoAssembler lets TIGER apps be written on TIGER itself, keeping the original's workflow while targeting the 6809.
**Kept from the original**
- Source is written in geoWrite documents, so the editor doubles as the programming editor.
- The assemble-then-link workflow, with a 6809 geoLinker that builds GEOS apps, desk accessories and VLIR overlay modules.
- geoAssembler's directive style where it fits, for familiarity.

**New for the 6809**
- Standard Motorola 6809 mnemonics and addressing modes, including indexed postbytes, PC-relative addressing and the direct page. LWTOOLS syntax is the reference, so code moves easily between the two.
- Automatic choice of short or long branches over multiple passes.
- Output that follows the coding rules: position-independent code, offset-based menu and icon tables, and the module header.
- Conditional assembly for CoCo 2 and CoCo 3 targets.

**Memory**
On the CoCo 2 the symbol table and source are the main costs; they swap through the swap layer, and large programs split into modules linked together. A CoCo 3 with 512K holds much larger programs in RAM.
**Later**
A 6809 geoDebugger, following the original geoDebugger.

## Roadmap
The CoCo 2 version is built first, phase by phase, each ending at a gate that proves it works; the CoCo 3 version follows on the same source tree.

| Phase | Work | Gate |
| --- | --- | --- |
| 0. Setup | LWTOOLS, MAME, XRoar, VICE and image tools; one source tree with CoCo 2 and CoCo 3 build flags; the facts-to-verify checklist; reference disk images | A test boot track loads and runs in both emulators |
| 1. Boot and bare metal | Boot-track loader, all-RAM mode, interrupt vectors, Kernal loading, 60 Hz interrupt, keyboard, reset hook | Boots to a PMODE 4 screen, echoes key presses, and recovers from reset |
| 2. Graphics core | Video driver primitives, patterns and logical colours, pointer in the vertical-sync interrupt, joystick driver (velocity mode), system font and PutString | The pointer moves smoothly over a drawn test screen with text |
| 3. Disk and file system | Floppy driver (simple first), RBF file system with directory, allocation bitmap, sequential and VLIR files, disk cache; PC converter | A VLIR file written on the CoCo opens on a C64 in VICE after conversion |
| 4. GEOS layer | MainLoop and processes, menus, icons, dialogs, memory manager and handles, jump table, error handling, reset recovery | A test app with menus, icons and a dialog runs, and survives a forced crash |
| 5. deskTop | File window, drive icons, trash, launching apps, desk accessories, Preferences (pointer, colours, display), shutdown | Browse a disk, run an app and a desk accessory, shut down safely |
| 6. Small apps and the API | Calculator and a Minesweeper-style game (small apps that live on the system disk beside the OS and run without swapping), the desk accessories, then a GUI chess game on its own game disk that runs in all three modes (256, 320 and 640 wide) on Level 1 and Level 2, loading the piece set that suits the mode (black and white, dithered grey, 4 colours or 16 colours) from records on its disk and using the disk's spare space for a swap/scratch file on Level 1; all written against the public API; Kernal checked call by call against GEOS 128; printer driver | The small apps run, quit and relaunch cleanly on a CoCo 2; the same chess binary runs in every mode |
| 7. Swap and polish | Swap layer, RAM cache, scratch disks, time-sliced transfers, background tasks (print spooler), artifact colour, wallpaper, icon halo | An app works on data larger than free RAM |
| 8. CoCo 2 release | The core system complete and stable, with the small apps and terminal | CoCo 2 release 1.0 |
| 9. CoCo 3 | Banked memory map and MMU, GIME video driver, 4- and 16-colour and 640-wide modes, CoCo 3 extras | CoCo 2 apps run unchanged on a CoCo 3, and the CoCo 3 modes work |

**Apps to port** (a list, not phases; taken on once TIGER is in working order, 2026-10-31): geoWrite (with document exchange with the C64: Photo Scraps, fonts, rulers, printing), geoPaint, geoSpell, geoMerge, Text Grabber, geoBASIC, geoAssembler.

After the CoCo 3 version: the development suite (IDE, geoAssembler, geoC, self-hosting), the task switcher, the font project, games and the other future ideas.
Phases 1 to 3 can overlap once the boot works, since the graphics core and file system are largely independent. Cross-development on a PC with LWTOOLS continues throughout, until the native suite takes over.

## Open questions and next steps
The base layer is decided: bare metal. The CoCo 2 memory map and calling convention come next.
**Bare metal or NitrOS-9**

| Criterion | Bare-metal Kernal | GEOS on NitrOS-9 |
| --- | --- | --- |
| Free memory on a CoCo 2 | Most of 64K | Less; the OS takes a share |
| Pointer responsiveness | Full control | Needs a custom driver in the clock interrupt |
| Drivers and file system | Written from scratch | Already exist |
| Multi-Pak slot handling | Written from scratch | Already handled by NitrOS-9 drivers |
| CoCo 2 / CoCo 3 split | Built by us | Level 1 / Level 2 provide it |
| Booting | Straight from Disk BASIC | DOS command boots a trimmed NitrOS-9 |
| Amount of new code | Large | Much smaller |

The bare-metal route may prove more feasible, mainly because GEOS needs a background screen buffer that DeskMate may not have needed, and every byte of a 64K CoCo 2 counts.
Decision: bare metal, on 2026-10-27. It stays in the spirit of the original, since GEOS on the C64 and C128 ran directly on the hardware with no OS beneath it, and it gives the most free memory on a 64K CoCo 2. The thin platform-services layer is kept so a NitrOS-9 build remains possible later.
**Next steps**
- Memory budget: list what the bare-metal CoCo 2 must hold resident (Kernal, drivers, screen, background buffer, swap layer, current app) and how much is left.
- Pointer test: a software pointer with save-under in the 60 Hz interrupt on bare metal, checked for smoothness in MAME and XRoar.
- DeskMate research: how the CoCo 2 version used OS-9 Level 1, handled its screen and input, and budgeted memory.
- Later: decide whether a NitrOS-9 build is worth adding.
- Draft the CoCo 2 memory map and the calling convention (GEOS r0–r15 in the direct page).
- Write the GEOS 128 subset table for the CoCo 2.
- Confirm the RBF boot disk works in MAME and XRoar: DOS reads track 34, and the bitmap marks track 34 and the system tracks used.
- Check emulator support for the Hi-Res Joystick Interface and the GIME 225-line mode.

**Facts to verify**
To check against ROM listings, hardware documentation and the emulators before the relevant code is written:
- Where Disk BASIC 1.1's DOS command loads the boot track (believed `$2600`) and how it starts it.
- The SAM fetching interrupt vectors from RAM at `$BFF2–$BFFF` in all-RAM mode.
- Color BASIC's reset hook at `$0071–$0073` (flag `$55`, NOP-led routine), on CoCo 2 and CoCo 3 ROMs.
- The Tandy floppy controller's HALT, NMI and command-completion behaviour, which time-sliced transfers depend on.
- The CoCo 2 double-speed POKE behaviour in all-RAM mode.
- Hi-Res Joystick Interface emulation in MAME and XRoar.
- GIME smooth vertical scrolling, horizontal offset and the 225-line mode, in the emulators.
- Multi-Pak slot register (`$FF7F`) behaviour and the older-MPI CoCo 3 PAL issue.
- GEOS 128 details in the reconstructed source: 80-column sprite behaviour and the 40/80-column header marker.
- geoPaint and geoWrite 2.1 file formats against the Programmer's Reference Guide.

**Other open questions**
- Can a CoCo 3 with a double-sided drive read and write PC 360K or 720K floppies reliably?
- Can the reconstructed GEOS source build the GEOS 128 variant as an API reference?
- How should undocumented CoCo 2 video upgrades be identified and supported?

**Further decisions**
- **Byte order:** 16-bit values in files and in data structures shared with them (file headers, VLIR indexes, fonts, documents) stay low byte first, exactly as in GEOS. The 6809 is big-endian, so Kernal load and store helpers swap bytes where needed; values in registers use the 6809's native order.
- **Clock:** neither the C64 nor the C128 had a real-time clock, and GEOS handled it the same way. As in OS-9, the date and time are asked for at boot and kept by the 60 Hz interrupt, unless a clock driver supplies them: a Disto RTC, a SmartWatch, a CoCoSDC or a DriveWire server.
- **Disk geometry:** 35-, 40- and 80-track drives, single- and double-sided, are all supported.

**Error handling**
Original GEOS returned error codes and showed dialogs for ordinary errors, but a crash reached its panic routine ("System error near" an address) and usually meant a reboot. TIGER aims closer to OS-9, where a crash only ends the program.
- Ordinary errors keep the GEOS style: Kernal routines return error codes, and the app or deskTop shows a dialog.
- A crash shows a panic dialog with the address and a "Return to deskTop" button. The Kernal flushes delayed disk writes, discards the crashed app's position-independent modules and reloads the deskTop. A reboot is needed only if the Kernal itself is damaged.
- A force-quit key (BREAK held with CLEAR) closes a hung app and returns to the deskTop. A plain BREAK is Cancel in dialogs.
- A watchdog in the timer interrupt notices when an app has not returned to MainLoop for several seconds and offers force quit. An app that disables interrupts cannot be caught this way.

**Reset protection**
The reset button never drops the user into Disk BASIC; like many RS-DOS games, TIGER traps it and turns it into a recovery method.
- Reset restarts the CPU and returns the SAM to ROM mode, but RAM survives. Color BASIC's reset routine checks a flag at `$0071` (set to `$55`) and an address at `$0072–$0073` pointing to a routine that begins with a NOP; if both are valid it jumps there instead of cold-starting. The CoCo 3 ROM honours the same convention. The Kernal sets these at boot, and they are reserved in the direct page. (To verify against the ROM listings.)
- The reset handler returns to all-RAM mode, re-initialises the PIAs, screen and interrupts, flushes delayed disk writes, and checks the Kernal's checksum.
- It then shows a recovery screen with: Return to deskTop (discarding the running app, since the CPU state is lost), Shut down safely (the full shutdown sequence, then safe to switch off), and Quit to BASIC.
- In CoCo 2 artifact-colour mode, the recovery screen also shows the colour test. Pressing reset again re-rolls the orange/blue phase, as RS-DOS games told players to do, until the colours are right.
- If the Kernal's checksum fails, the recovery screen offers only a clean restart of TIGER from disk.
- A reset during a disk write can leave a half-written sector; write-through caching keeps that window small, and the file system checks for it at the next boot.

**Program isolation (possibility)**
The aim: a crashing program never takes the system with it, as under OS-9.
- CoCo 3: the GIME has two MMU task maps, which OS-9 Level 2 uses to separate the system from user processes. TIGER could run each app in its own map, with only the common area (Kernal jump table, stack, direct page, I/O) mapped in. Memory the app cannot see, it cannot overwrite. The GIME has no write protection, so the common area itself stays exposed.
- CoCo 2: there is no MMU, so isolation can only be partial and in software: restoring interrupt vectors on panic, a checksum of the Kernal to detect damage, and stack-limit checks.
- To be weighed against its cost in speed and complexity before deciding.

**Pending**
- Licensing and naming: GEOS's name, code and fonts belong to their owners. Name: TIGER. Development code name: GS-09 (Graphical System 6809); TIGER-OS stands for TRS-80 Interactive Graphical Environment and Research Operating System (2026-12-17; earlier "Environment Reimagined"); its orange and black echo the CoCo 2's artifact colours. Earlier candidates, kept for reference: SAGE (Standalone Graphical Environment), with SAGE-09 as the fuller form where the plain name is ambiguous; and GENIE (Graphical ENvironment, Independent Edition, or Graphical ENvironment, No Intermediate Executive), noting that GEnie was also GE's 1980s online service. Before release, check for existing projects named TIGER. Like Haiku (BeOS), OpenIndiana (Solaris) and ReactOS (Windows), the project takes its own name and describes itself as GEOS-compatible rather than using the GEOS name; licence: to be decided near 1.0 (2026-11-08; TIGER makes no licence claim until then); GEOS itself, its code and its fonts stay under their owners' terms. TIGER contains no GEOS code; the BSW fonts in fonts/ (and the BSW 8 derived from BSW 9) are GEOS material, so before a release they are replaced by the planned open recreations or cleared with their owners. (2026-11-07: BSW is first in the font project: TIGER's BSW 8 began as an automatic squeeze of Berkeley's BSW 9, tools/bsw8draft.py, then hand-edited; it is redrawn from a freely licensed font or from scratch keeping only BSW's metrics (widths, height, baseline), as California and Roma came from the Cronyx fonts; then BSW 9 and the 640-wide variant for the CoCo 3.) (2026-11-09, TIGER 0.536: done for the CoCo 2. The system font is TIGER 8, fonts/tiger8.txt: drawn from scratch for TIGER in 0.511 (tools/tiger8.py) and given its own letter shapes in 0.536, BSW 8's metrics kept; the squeeze is gone. (2026-12-14: fonts/bsw8.bin, bsw9.bin, bsw9_640.bin and bsw9w.txt are gone from the tree, which is under the GPL; TIGER 9, its 640-wide form and the composite-safe tiger9w.txt are made from TIGER 8 by tools/tiger9.py.) Fonts become one deferred font project, started once the system works: open-source recreations of the GEOS fonts with matching metrics and the same font ID numbers, so existing documents keep their layout; a new UI system font for the refreshed design; and the artifact-friendly font for CoCo 2 four-colour mode.
- Program isolation: decide how far to take it (see Error handling).
- A test plan: reference disk images and round-trip tests against C64 GEOS in VICE, with MAME and XRoar for the CoCo side.
- A roadmap of milestones from the first pointer on screen to a working desktop and geoWrite.

**Future ideas**
- A CoCo 3 music program for the Speech/Sound Pak, whose AY sound chip is close to the Tandy 1000's three-voice chip. It is an original GEOS design with new graphics and its own GEOS song format. Tandy 1000 DeskMate's music program, which used a similar sound chip, is the inspiration. Reading and writing DeskMate songs would be a nice optional extra, not a requirement; it would first need that format documented by studying the original program.
- MIDI import and export for the music program, as the main way to exchange songs with other computers. Start with Type 0 Standard MIDI Files (one track, simplest to parse on the 6809); Type 1 can follow. Import reduces up to 16 channels to the AY chip's three tone voices, by letting the user pick channels or keeping the highest-priority notes. Export maps the three voices to three MIDI channels. Instruments, velocity and controllers are ignored or approximated on import and written as simple defaults on export.
- A Deluxe Paint-style paint program for both machines, built after geoPaint and alongside it. It adds custom brushes, symmetry and stencils on both machines, plus per-pixel colour and palette editing on the CoCo 3 (16 colours from the GIME's 64). It needs its own native file format, since geoPaint stores colour per 8×8 cell; export to geoPaint and Photo Scraps reduces colour to cells. IFF ILBM import and export would allow exchange with Amiga and PC tools. It needs an original name and interface, since Deluxe Paint is an Electronic Arts trademark.
- Cassette backup, as a backup device only: a utility that backs up files from floppy or hard drive through the cassette port, like a server tape backup. At roughly 150–200 bytes per second it suits documents and selected files (a full 156K floppy takes 15–20 minutes); whole hard drives are impractical. Incremental backups copy only changed files. It uses the standard CoCo cassette block format with per-block checksums, optionally writing each block twice, and the cassette relay starts and stops the recorder. It runs as a modal utility because cassette timing masks interrupts. The cassette output can also be recorded on a PC sound card or a phone and converted with existing tools, giving a backup path to modern storage with no extra hardware.
- A task switcher, like gateWay and MegaPatch 3 on the C64 and C128, scheduled as a later phase: CoCo 3 first, then the CoCo 2 with fast storage. A switch saves the app's memory through the swap layer, its screen and background buffer (GEOS apps generally can't redraw on demand), and its GEOS state: direct-page pseudo-registers, menu and icon tables, Kernal vectors. Apps parked in spare MMU pages switch almost instantly on a 512K CoCo 3; a 128K CoCo 3 is fast for one or two apps; a CoCo 2 takes a few seconds with CoCoSDC or a hard drive and roughly 5–10 seconds on floppy. Apps that follow the coding rules are switchable automatically. On bare metal the switcher is built on the swap layer; under NitrOS-9 each app can be a separate process, which also opens the way to background work.
- geoC, a C compiler that runs natively on TIGER, as part of the development kit with geoAssembler. It targets a practical C subset (K&R or C89-style) and runs as separate passes (preprocessor, compiler, optional optimiser), passing intermediate files through disk or the swap layer so it fits a 64K CoCo 2; Microware's OS-9 C compiler worked this way on the CoCo. It compiles to geoAssembler source, which the 6809 geoAssembler and geoLinker build into GEOS apps following the coding rules. A GEOS library and headers expose the Kernal API. Source lives in geoWrite documents. The modern CMOC cross-compiler for the 6809 is a reference for code generation and a way to build on a PC.
- Solitaire and Minesweeper, as small games built for the GUI, possibly as desk accessories so they can be opened over any app. Solitaire (Klondike) fits seven columns of roughly 32-pixel-wide cards on the CoCo 2's 256-pixel screen, with red suits shown in artifact orange in four-colour mode and full colour on the CoCo 3. Minesweeper uses the second button to place flags on the CoCo 3; with one button, a key held while clicking places a flag. Each game is one application for both machines, following the one-application-base rule: artwork for each video mode (CoCo 2 256 wide; CoCo 3 320 and 640 wide, 4 or 16 colours) sits in separate VLIR records, and CoCo 3 features such as colour and second-button flagging sit in an overlay module loaded only on a CoCo 3.
- An artifact-friendly system font for CoCo 2 four-colour mode, drawn with two-pixel-wide vertical strokes so text shows solid colour instead of fringing. Deferred until the system is working. Artifact colour itself stays a first-class option, as part of the CoCo 2's identity.

**References**
- *The Official GEOS Programmer's Reference Guide*, including its GEOS 128 sections.
- Michael Steil's reconstructed GEOS source (mist64/geos on GitHub).
- NitrOS-9 source: CoCo graphics, joystick and disk drivers, and the Level 1/Level 2 build.
- GEOS 128 80-column mode: software pointer reference.
- Tandy DeskMate for the CoCo 2 and CoCo 3: GUI-on-OS-9 precedent.
- Tools: LWTOOLS, ToolShed, MAME (imgtool), XRoar.
- Color Computer Archive: manuals and disk images.

## The scheduler (0.733)

The scheduler is a module ("Scheduler") the Kernal loads, into pages of its own at the pool's
top, the first time a program starts a task (Spawn; kernal/disk.asm sc_load, ld_res; 0.736:
until then it takes no memory, as the system's own parts come first). The Kernal
keeps only two vectors and one call, so each machine can have a scheduler of its own without a
change to the Kernal: the Color Computer 2's and the Dragon's is cooperative
(drivers/sched.asm); the Color Computer 3's stops a task when the frame ends (drivers/sched3.asm),
with the same calls. Without the module, Sched returns carry set and no task
runs (a launch disk, a rescue disk).

- **sc_vec**: Sched's functions. **sc_lpv**: the main loop's pass over the tasks, once a pass.
- **Sched** (TIGER's jump table), A = the function: 0 Spawn (X the entry, Y the name, B the
  level: B = the task's number), 1 Yield, 2 Exit, 3 Sleep (B ticks), 4 List (X the table, B its
  entries, A an entry's size), 5 Kill (B a task's number). Yield, Exit and Sleep from the
  program return at once. A task that returns from its entry ends.
- **A task's entry**, the part every scheduler shares (the Task Manager reads it): TR_STATE (0
  free, 1 ready, 2 asleep), TR_LEVEL (0 system, 1 manager, 2 program), TR_NAME, TR_CPU (ticks
  run). The rest of an entry is the scheduler's own.
- **The Color Computer 2's**: 4 tasks, each with a page of the pool's top as its stack while it
  runs (the module itself is 3 pages, 2 until 2026-12-28); a task runs until it gives the processor
  back; the program's r0-r15 are saved and put back around each pass (a task's own are not kept
  across a Yield); tasks do not run inside a task's own dialog box. Its time counts as busy in
  the Task Manager's CPU graph. tools/test_sched.py tests it. Since 2026-12-28 its tasks can be
  in a program in banks (docs/virtual-memory.md, 16).
- **The Color Computer 3's (2026-12-27: on the frame's IRQ)**: 6 tasks. Each frame the program and the
  GUI come first (one pass of the main loop); the tasks have what is left of it, and the one running
  when it ends gives way, whether it wants to or not. The next pass starts with the one after it. A
  task that yields or sleeps hands the rest of the frame on. After a frame that stopped a task, a
  program whose own pass takes two frames or more gets up to three passes before the tasks run again.
  - A task is never stopped inside a Kernal or library call, nor in its own routine called back from
    one: it goes when that call returns. Calls with their data after the JSR (i_Rectangle and the
    like) are not caught at their return, so a task made of nothing else should yield.
  - A task's code may be in far memory (2026-12-28; docs/virtual-memory.md, section 16): each task has
    its own running piece (fc_cur, fc_base), and is stopped in it by the same rules. The Far Calls module
    and the VM Manager count as the Kernal does.
  - Each task keeps its r0-r15, its paging window and, on a 6309, W. The interrupts run on the main
    loop's stack, so a task's own 160 bytes are its own but for an interrupt's 12 (and GIME Sound's).
  - Spawn with bit 7 of B set: never stopped. Function 6 (Caps): A bit 0 set if tasks are stopped, B
    the slice in frames (1).
  - drivers/ctxsw.inc has the rules; tools/test_sched3.py tests them; Task Test (the test disk) shows
    them: on 320 x 225, two tasks that never yield and no frame late.

## Memory: the system first (2026-12-13)

When memory is short, the system's needs come first and programs get what is left, so that
programs work as they are meant to on a system that is whole.

- The always-present parts (the Kernal, the I/O Manager, the Scheduler, the drivers, the device
  table) and the system's own programs (the deskTop, the File Selector, the Task Manager,
  Settings) are given their memory first, at start-up, before any program.
- A program that does not fit in what is left is refused with "not enough memory" (or, on a
  MOOH or Color Computer 3, may run in a map of its own); the system is never cut down to make
  room for it.
- The system still keeps its share as small as it can: parts that need not be present all the
  time go to extended RAM or are loaded when used, and on a MOOH or Color Computer 3 the
  always-present parts move out of the programs' area where they can.

