# TIGER drivers and their settings (2026-11-02; first driver built: CoCo 2 video)

Agreed: the Display and Input panels show only what the loaded driver offers, so no RAM is spent on
settings a platform does not need (the CoCo 2 never carries the CoCo 3's). The keyboard mouse and the pointer engine
stay universal in the Kernal (the rescue path); pointing devices, video and, later, the disk are drivers.

## 1. A driver

An ordinary TIGER module, position independent, kept on the system disk and **loaded on first use** into the free
pool, as the VM Manager is (kernal/modstub.asm: one loader, a descriptor per module: handle, routine count, file
name, routines); EnterDeskTop lets it go. So a driver costs no resident RAM. Its module "entry" is its export
table; the Kernal's jump table stubs call through it. Settings the GUI needs from the start (the screen mode) are
applied by the Kernal from TIGER Prefs at start-up, without the driver.

Each driver class has a fixed block in "TIGER Prefs" for its values (the clock's byte 7 is the first such block):

| Bytes | Owner |
|---|---|
| 0-6 | "T", version, drives (as now) |
| 7 | clock format |
| 8-23 | input driver + keyboard mouse (16) |
| 24-31 | video driver (8; in the Kernal at vidCfg) |
| 32-63 | later: disk/I/O, printer, sound |

## 2. The settings table

One entry per setting, then a 0. Kinds:

| Kind | Shown as | Extra |
|---|---|---|
| 1 ONOFF | a check box | - |
| 2 CHOICE | radio buttons | count, then the choices' names |
| 3 SCALE | a row of levels on the label's line ("Slow ... Fast", GS/OS style) | count (value: the level) |
| 4 KEYS | key boxes: click one, press a key (value: its matrix index) | count, then the keys' names |
| 7 CAPTION | two words over the scales (left as the label, then right) | the right word |
| 5 SWATCH | a box in a pattern, then radio buttons (the user says what it shows) | pattern byte, count, names |
| 6 TILES | a row of pattern tiles, the chosen one framed (value: its place in the row) | count, GEOS pattern numbers |

Table: `fdb` the settings' block in Kernal RAM, `fcb` its place in TIGER Prefs and its size; then per setting
`fcb kind, index` (+$80 on the kind: shown only if setting `fcb i` has value `fcb v`, which follow), the label
(zero-terminated), the kind's extras; `fcb 0` at the end. Built: CHOICE, SWATCH and the condition
(apps/panel.inc), and SCALE, KEYS, CAPTION with the Input panel; ONOFF when a setting needs it. The panel draws the entries top to bottom in the Clock panel's style, writes the value into the
block, and calls `apply`; OK saves the block to TIGER Prefs, Cancel restores the old values (apply again).

The Kernal's own part of a panel uses the same table form (the Input panel's keyboard-mouse keys, key repeat,
pointer speed), so the panel code is one routine for every driver.

## 3. The video driver (decided with 2026-11-02)

**CoCo 2 driver (built, apps/video.asm, file "Video"):**
- **On a Color Computer 3 (2026-12-27)** the 256 x 192 screen is the GIME's own mode, not the VDG's: 2 colours,
  32 bytes a row, VRES $08, the same memory at $0400, so programs see no difference. Video's v_gset sets it at
  start-up, after VidGUI and when a colour desk goes. A first start (the monitor never told) begins in 320 x 225;
  640 x 225 and the 256 x 192 screens are the user's to choose (Settings > Display). Only the 128-wide VDG
  modes still use the Color Computer 2 mode.
- **INIT0 ($FF90) can't be read,** so `gimeNat` ($8ECC, include/memmap.inc) holds it as last written, EOR
  GIME_INIT0. Anything that writes INIT0 changes its own bit there with IRQs held, then writes GIME_INIT0 EOR
  gimeNat: the video drivers bit 7, GIME Sound bit 4.
- **GUI modes (256 x 192, the VDG's RG6; Display calls them "Look": White, Green):** "Black and white", "Green" (the VDG's other colour set, CSS 0: black and
  green, as DeskMate's green screen) or "Color mode" (artifact colour: black, white, orange,
  blue). The phase is not a setting with a "normal" value (2026-11-02: it changes at every power-up and
  reset): in color mode the Display panel shows a box in pattern $55 and asks "This box looks: Blue / Red", and
  the deskTop asks the same once after every power-up or reset (as Cave Walker's "Is the sky blue or red?", the
  user's example); 30 s unanswered: blue. In black and white nothing is asked. Only the mode is kept in TIGER Prefs.
  The phase also belongs to the running program (VidPhase; it carries to the CoCo 3).
  The CoCo 2 has no palette: colour is which pixels are lit. So "swapping" means drawing with the patterns that
  make the right colour for the phase (the Kernal's pattern 10 follows ArtPhase) and redrawing (the report,
  2026-11-02: choosing Red changed nothing, as nothing on screen used phase colour). In color mode the deskTop's
  desk is solid blue (pattern 10); it redraws itself whenever the mode or the phase changes (dt_vseen).
  DeskMate (the screenshots) offers color, green, inverse and color-swapped; inverse: later.
- **Full-screen modes (the VDG's RG2, CG3, RG3 and CG6):** for games and the like only, never under the GUI: the program asks for one,
  the driver switches the VDG and SAM, and nothing of GEOS shows (no menus, no dialogs, no pointer) except a way out
  back to GEOS. All fit the 6K screen buffer; the GUI screen is kept in the back screen and copied back on the way
  out.

**Calls (the same for the CoCo 3's GIME driver later, so a program asks the same way on both):**

| Call | In | Out |
|---|---|---|
| VidModes | | X = the driver's mode list (GUI and full-screen modes it can do) |
| VidFull | A = a full-screen mode | the mode on, the GUI hidden; carry set if this driver has no such mode |
| VidGUI | | back to the GUI: the screen restored, the pointer and menus back |
| VidPhase | A = 0 / 1 | the artifact phase (GUI colour mode) |
| VidPalette | (CoCo 3) | later |

Leaving a full-screen program: the program calls VidGUI; and, whatever the program does, a fixed key always gets
back to GEOS (**CLEAR+BREAK**, decided 2026-11-02; free while full-screen since there are no menus), which calls VidGUI and then
the program's exit (or EnterDeskTop).

**CoCo 3 driver (later):** the same calls; GUI modes at 200 lines and more, CoCo 2 programs letterboxed in
256 x 200 x 4 with their phase, and the GIME's own modes as full-screen modes.

**Two modules (2026-12-20):** "Video" (drivers/video.asm) is what every machine loads: the settings, the mode
list, the VDG modes 0-4 (RG2, CG3, RG3, CG6, RG6), VidGUI and VidPhase, about 4 pages. The Color Computer 3's GIME screens are in
"GIME Video" (drivers/video3.asm): Video loads it when a GIME screen is asked for (a GIME mode, or mode 4 on a
Color Computer 3) and lets it go when the GUI comes back (VidGUI, or a VidFull that could not show the mode). While
it is loaded, Video's VidPalette and Dv* exports go to it; otherwise they return carry set. One descriptor and the
same export numbers for the Display manager either way. (2026-12-20) GIME Video also packs and puts back parts of the screen (DvSave,
DvRestore: run-length rows in the screen's own bytes, in base memory or a VM handle) and draws from a VM
handle (DvBlit, A + $80).

**Three Color Computer 3 modules (2026-12-26):** GIME Video had grown to 6.5K and could not be loaded beside a
program and the Display manager (DM_FULL then answered INSUFF_SPACE for every GIME mode). Two parts left it, each
loaded by Video only for its own calls and let go after:
- "GIME Desk" (drivers/desk3.asm, about 2.1K): the colour desks (Screen: Colour and the GIME's own desks), put on
  or off. While a desk is on, one pool page stays (the marks, the IRQ's entry); the work is in the GIME screen's
  last block, past the picture, and runs mapped at $C000 with IRQs held. 640 x 225 and 320 x 225 use the GIME's
  2-colour modes, all the 1-bit screen needs: 3 and 2 blocks, so they fit a 128K machine.
- "GIME Save" (drivers/save3.asm, about 1.4K): DvSave and DvRestore. It reaches GIME Video's routines and
  variables through their places in it (build/coco2/gvsyms.inc, from GIME Video's listing), linked each time it
  is loaded.

GIME Video itself is now about 3.4K (14 pages at most, tools/test_video3.py checks it). VidMap (export 7) is
back, for the Display manager alone: it draws into a GIME screen through it (apps/iodisp.asm). The Kernal's
descriptor for Video now holds all 17 routines, so the Display manager's md_go reaches VidPalette (6) and
VidMap (7); it held 6, and those two calls jumped through the next descriptor's bytes.
**VidMap never shows its caller the screen** (2026-12-29). It copies up to 32 bytes of the screen into the driver's own buffer,
and back, and the paging window has the screen's block only meanwhile. Until then the block stayed in the window, where the code of
a program in far memory runs, and which "Display Calls" had to put back. Now the Display Manager itself lies in extended RAM on a
Color Computer 3 too, as on a MOOH. VidGUI doesn't touch the window. tools/check_gime24.py tries it with DM Test, whole and divided.

**Sound (2026-12-28).** The computer's own sound is not a music device, on any machine. It makes a tone and a beep, as
OS-9 has it. Voices, songs and speech go through a sound device chosen in Settings > Sound.

| sndCfg | Device | Module | Voices | What it can do |
|---|---|---|---|---|
| 1 | Speech/Sound Cartridge | Sound SSC | 3 | music, noise, speech; it plays by itself |
| 2 | Orchestra-90 | Sound O90 | 3 | music, noise, synth voices, TIGER's voice; the processor makes the sound, so the machine waits |
| 3 | Games Master Cartridge | Sound GMC | 3 | music, noise; it plays by itself |
| 4 | the computer's own | in the Sound Library | 0 | SN_TONE, SN_BEEP |

0 is "found by TIGER": the Speech/Sound Cartridge if it answers, else 4.

- **The note that comes next:** DV_NOTE with A = voice + 8 gives the key that voice sounds next. A driver may ignore it; the Speech/Sound Cartridge's sets the pitch ahead.
- **What a program asks:** SN_OPEN gives the voices and the SNF_ flags, SN_CAPS fills 24 bytes (device, kind, voices,
  flags, lowest and highest key, name). A call the device can't do returns carry set and NO_SOUND_DEV ($70) or
  DEV_NOT_FOUND. include/soundlib.inc has the calls.
- **SN_TONE** (a pitch, a volume, a length) returns when the tone has ended; on the computer's own sound interrupts are off meanwhile
  (the frame's cut a hole in it) and the clock is put right after. **SN_BEEP** and the
  Toolkit's Bell return at once: the frame's interrupt gives 2 ms of each of six frames to the single-bit sound.
- **Settings > Sound is the device's own page** (2026-12-30; docs/driver-standard.md). "Play on:" is the page's (apps/sndset.asm);
  what is under it, the name, picture, status and About come from the device's full part: Sound.SSC, Sound.O90, Sound.GMC or
  Sound.Computer (drivers/sndfull.asm, one source). A new device needs a number in sndCfg, its part there, and a card and a line in
  "Play on:" in sndset.asm. When another device is chosen the page tells the engine to ask again (`include/panels.inc`, the byte
  before the panel's asking routine): any page whose driver can change may use it.
- **The master volume** (SN_VOLUME, 2026-12-30): 0-63 and mute, over everything TIGER plays; Settings > Sound sets and keeps it.
  It lies in the free bits of `sndCfg`'s voice bytes (drivers/sndvol.inc), so TIGER Prefs and the registry have it with no
  change to the Kernal, and an older system's setting reads as full. 16 steps of 2 dB, the same on every device: the Games
  Master's own attenuation, the nearest of the Speech/Sound Cartridge's 3 dB steps (11 are left), the Orchestra-90's wave tables
  made at the volume. Its squares have a second loop for less than full volume, 111 cycles a sample instead of 101. The beep
  and speech know only on and off. A driver's notes ask `mv_step` or `mv_gain`; DV_VOL ($23 in its table) is called when the
  volume changes, so notes already sounding follow. SN_CAPS gives the steps in SC_VOL.
- **A driver's module** (apps/sndssc.asm, sndo90.asm, sndgmc.asm) is its table (DV_, apps/soundlib.asm) and
  drivers/snddrv.inc. The library loads the one in use at SN_OPEN and lets it go at SN_CLOSE. It stays in near memory.
- **The Speech/Sound Cartridge on a Color Computer 3** runs from the computer's clock. The computer stays at
  1.79 MHz; the driver doubles the periods it gives the sound chip, so the notes are at their pitch. 12 bits hold them
  up from key 13, the lowest key SN_CAPS gives there. The speech chip has a clock of its own.
- **DV_RUN** gets the library's tick in X and calls it each 60th until it answers carry set.
- **No device plays a song in the background yet** (SNF_BGSONG): the sound chips' is next, stepped by the frame's
  interrupt. GIME Sound (drivers/sound3.asm), a Color Computer 3's DAC in the background, is off the disks.

**The DvDirty hook (2026-12-20, Kernal 0.2.21).** For a driver that shows the GUI's 1-bit screen another way (the
GIME's 256 x 192 x 4, stage B), the Kernal names every row of the 1-bit screen it writes. `g_dirty` (in ksyms.inc,
aksyms.inc and tksyms.inc) is three bytes: an RTS ($39) until the driver writes a JMP over it ($7E and its routine's
address); it writes the RTS back when it stops. The routine gets A = first row, B = last row, and keeps every
register and CC; it should only mark the rows (a 24-byte bit map, or the lowest and highest row) and leave the
conversion to its 60 Hz work.
- **Where it is called:** m_rb (every row a Kernal routine writes, one row at a time, IRQs held until m_re), the
  row driver's direct chunks (g_dirchk, IRQs held), the pointer's rows when it is drawn or put back, sprite 1's rows
  (the dragged icon) when drawn or put back.
- **Modules:** TigerDraw's grey, the Display manager's 1-bit writes (DM_BLIT, DM_FILL, DM_SCROLL) and the Toolkit's
  row copies call it after writing. A module that writes the screen itself calls `g_dirty` after the write: a row
  marked before it is written may be converted half done.
- **Not covered:** the start-up screen (before any driver; the driver converts the whole screen when it starts) and
  Swap Windows (64K machines only).

**The drawing entries (2026-12-28).** The jump table is in RAM, and everything the GUI draws goes through it: programs,
libraries, and the Kernal itself (menus, boxes, titles, text). So a driver with a screen of its own takes the drawing
over by writing its addresses into these entries, and puts the old ones back when it goes:

- Rectangle, InvertRectangle, HorizontalLine, VerticalLine, InvertLine, DrawPoint, DrawLine, BitmapUp, BitmapClip,
  BitOtherClip, PutChar, RecoverRectangle, RecoverLine, ImprintRectangle, TestPoint, GetScanLine.
- FrameRectangle and SmallPutChar call those, and the inline forms (i_) too, so they follow by themselves.
- Not among them, as they aren't calls: the pointer, sprites, and the save-under area's copies (kernal/mouse.asm,
  kernal/saveunder.asm).
- `scrXMax` and `scrYMax` (kernal/kvars.inc), with `scrWidth` and `scrHeight`, are the screen's size.

**The first such driver: GIME Screen (2026-12-28; `drivers/full3.asm`, `drivers/draw3.asm`).** A Color Computer 3's own
320 x 225 x 16, black and white so far. Screen 5 (`vidCfg`); Start-up puts it on before anything is drawn, and it stays
until the machine starts again, as programs lay themselves out for its size. `make FULL320=1` makes a test disk that
starts on it; nothing offers it yet. Needs 512K for now: without room, the 320 x 225 desk, then black and white.

**The second: GIME Screen 640 (2026-12-30; `drivers/full4.asm`, `drivers/draw4.asm`),** 640 x 225 x 4, Screen 6: the
same source built with `PAIR`, the same calls. **Two of its dots are one place:** `scrWidth` says 320, so everything has
the proportions it has at 320 x 225, and only letters use the single dots. A place is a half byte, two inks side by side
(0 black, 1 cyan, 2 orange, 3 white: the opposite is the other way round, so inverting is one EOR). A color is two such
half bytes, an even row's and an odd one's, by `include/inks4.inc`. What is read back as a color is one with those dots.
A row copied to a row of the other parity keeps its own dots.
- **Its letters** (`drivers/wide640.asm`, `fonts/tiger640p.txt`): 80 columns, each twice as many dots as the system font
  says places. START puts the font with those widths, `fonts/tiger320s.txt`, in the disk's own one's place until the next
  start. A font a program loads is drawn two dots to one.
- It keeps 3 pages of the pool. The letters are in the fonts' block 0, $1800 up, which PutChar has in the window anyway
  (the Font Library keeps off it). "GIME Letters" (`drivers/let640.asm`) brings both, a module by itself, so that a start
  from a hard drive doesn't want everything at once. Start-up hands its handle to START in B.
- `make FULL320=2` starts on it. For both:

**Their colors from the theme (2026-12-30; THEME, low call 13):** Start-up hands the theme's extras (docs/themes.md) to
the screen that is on: GIME Screen takes `XT_PAL16`, GIME Screen 640 `XT_PAL4` (its four inks) and `XT_MIX4` (how each of
the 16 colors is mixed from them), the RGB or the composite half by the monitor set. The colors stay with the driver's
staying page and the copy of its drawing code, so a full-screen program that comes and goes leaves them. X = 0: the
driver's own again. On the 640 screen a color made of one ink throughout is drawn in that ink in lines and letters too;
a mixed one keeps the driver's nearest ink. Light and dark grey (7, 8) are drawn in dots there, unless the theme gives
them an ink other than black. Test: `tools/test_draw4.py`.

- Its variables are at $1D00-$1FFF. There a hard drive's driver is moved otherwise (apps/drivers.asm, `dr_low`): with Screen 5 or more it stays in the pool, at the top (`dr_up`), 3 pages less for programs, and START refuses if one is there (2026-12-30).
- **200 rows (2026-12-30), the user's choice:** Screens 7 (320 x 200 x 16) and 8 (640 x 200 x 4) are 5 and 6 with the GIME's 200 lines. START takes the rows from the setting (X = the settings) and hands them to the drawing part at D3_ROWS; what draws goes by `scrYMax` and `scrHeight`, SCREEN tells the rows. As many blocks as with 225. `tools/test_draw3.py` and `test_draw4.py` run with both.
- The picture is in five 8K blocks, mapped at $C000 for each piece of a row, IRQs held. The paging window isn't used.
- What draws is at $0400, where the 1-bit screen was: **nothing may write at SCREEN while `scrWidth` isn't 256.**
- The Kernal still shapes each character, a bit a dot, in a strip at $1400; the driver puts it on the screen.
- What a menu or a box covers is kept in the save-under area's blocks; what doesn't fit is redrawn by its program.
- One page of the pool stays (640: the first of 3), to bring $0400 back after a full-screen mode.
- It is made to the driver standard (docs/driver-standard.md): its card, and FIND, START, STOP, HIDE, SHOW, COLOURS and SCREEN.

A Kernal routine calls `Rectangle`, never `k_Rectangle`: the same three bytes. `make tests` checks it (tools/drawcheck.py).

**Whole sectors of a hard drive (2026-12-28).** TIGER keeps 256 bytes in each 512-byte sector of an IDE drive or SD
card, the first half. What needs all 512 (a GPT, docs/gpt-standard.md) loads the module "IDE 512" or "MOOH SD 512": the
same driver with the same table, whose DV_RW moves 512 bytes at r4. Call its DV_INIT first, set `dv_alsn` to the
drive's own sector, and let it go after. Never use it on a TIGER volume: its write fills the second half too.

### The row calls: how the Display Manager draws on any screen (2026-12-28)
The Display Manager's calls for programs (DM_BLIT, DM_READ, DM_SCROLL, DM_FILL; `apps/iodisp.asm`) know no screen. They take its size from `scrWidth` and `scrHeight`, or from a full-screen mode's record, and give the screen's driver one piece of a row at a time:

| Call | A | B | X | Y | U |
|---|---|---|---|---|---|
| PUT | row | first group | groups | the dots | which of them to draw |
| GET | row | first group | groups | where they go | |
| COPY | to this row | first group | groups | from this row | |

- A group is 8 dots, a bit a dot, 1 = black: the driver turns it into its own colours. COPY keeps the colours, so scrolling doesn't lose them. In a full-screen mode of a program's a group is a byte as that screen holds it.
- The piece is always inside the screen, 1 group at least. Every register is kept.
- **A driver for a screen that isn't 256 wide** has them at `D3_PUT`, `D3_GET`, `D3_COPY` (`include/draw3.inc`), in the old screen's place. It keeps the pointer off the rows, and what a menu or a box covers stays covered.
- **Colors by number (DM_COLOR, 2026-12-28).** A program names a color, 0-15 (EGA's order; 6 is orange), or a role (selected, its text, unavailable, shadow; `include/displib.inc`), for an area or a line. A 16-color screen's driver draws it (`D3_FILL`: r2-r4, A = the color). For 2 colors the Display Manager has the dots (`dmc_tab`), and a line is solid, every other dot, or white. A picture read back as 1 bit: 0-6 and 8 are black. `apps/coltest.asm` shows them all.
- **Text in a color:** DM_COLOR with B = 2 (`D3_TEXT`): the text's color and what is behind it, or nothing: then only the letters are drawn. With 2 colors it is SET_REVERSE where it is dark behind it. The program puts it back (black on white).
- **The 256 x 192 screen, the VDG's modes and the GIME's** have theirs in `drivers/rows.inc`, assembled into the module "Display Calls", so they take no near memory while no program uses them.
- A program's DM_ calls don't change.
- **A fast way in the GIME's full-screen modes (2026-12-29):** DM_BLIT in mode 0 with no clip box (r5 = 0), its x at a whole byte of the screen and its buffer at $4000 or above, is one call of the driver's DvBlit for all its rows (`dm_quick`, apps/iodisp.asm), about 9 cycles a byte. Everything else goes through the row calls. For movement without flicker, make the picture with what is round it in memory and put it there in one DM_BLIT (`apps/boing3.asm`).
- Test: `tools/test_dispcalls.py`, against a model, at 256, 320 and 640 dots across.

## 4. The input driver

Panels (2026-11-02): **Keyboard Mouse** (the Kernal's: its keys, its own speed, the key repeat) stands
apart from the pointing device's own panel, which the input driver's settings table will fill: the joystick's or
mouse's port, speed (m_min, m_acc, m_max) and the double-click speed, independent of the keyboard mouse.


Classes: joystick (right or left port; hi-res adapter later), CoCo Max, serial mouse (docket). Settings: the port,
and what the device needs. The Kernal part: keyboard-mouse keys (KEYS, 5), key repeat delay and rate (NUMBER),
pointer speed and acceleration (NUMBER).

### Keyboard drivers (0.614; 2026-11-13)

The keyboard is a driver of its own. Each 60th the Kernal calls the routine in `kbDrvV`
(interrupt time, DP = 0, interrupts off): it fills `kb_cur`, eight bytes, one a column, bit r set
while row r's key is down, **in the CoCo's own matrix layout** (the "virtual CoCo keyboard"), and
returns carry clear (carry set: nothing is down now and nothing was last time, skip the rest). The
Kernal does everything after that: SHIFT, CLEAR's shortcuts and function keys, caps lock, the
keyboard mouse's keys, repeat, the buffer. So a driver only translates:

- the CoCo's matrix: built in (`kb_mscan`), the default from the first moment;
- the Dragon's matrix: the same 8 x 7 wires, the keys in other places: read, then each key's bit
  moved to the CoCo's place for it (a 56-entry table);
- an adapter that sends codes (XT, PS/2, serial): each code to the CoCo key it means, set in
  `kb_cur` while held; a key the CoCo has not (F1-F12, PAGE UP) queued as a code of its own
  through the Kernal's queue (`ke_q`: B = the code);
- an adapter that copies the matrix in hardware needs no driver.

`KeyDriver` (TIGER's jump table): X = the scan routine (0: back to the built-in one); returns Y =
`kb_cur` and U = the queue routine. A driver module (class MC_INPUT) calls it when it starts.
Still to do: drivers for real adapters, chosen in Settings or from the boot disk (when one is in
hand to test).

## 5. Fill patterns (decided with 2026-11-02)

GEOS's 1-bit patterns 0-33 (SetPattern; 8 bytes each, 272 in all) stay in the Kernal: they are part of the GEOS
API, and every program's fills read them, so they must always be in memory (a driver loaded on demand cannot hold
them, and a resident one would only move the bytes from the Kernal to the program pool). Extra colour patterns are
the video driver's own, loaded with it: the CoCo 3's colour fills (32 bytes each in 16 colours), and on the CoCo 2
the artifact pair (TIGER's pattern 34 and the phase-dependent 10) may move into the CoCo 2 driver if the Kernal
needs those bytes back.

## 6. Hardware list and the extended desktop (2026-11-03)

- **System Info lists the hardware attached:** the floppy disk controller, a Multi-Pak (and the slot selected), a
  MOOH cartridge; later the printer and every other driver's device. Built 2026-11-03 with three lines; when there
  are more (the printer will be the fourth) the list scrolls (there is room with extra RAM). Multi-Pak: found by
  reading its slot register $FF7F (two 2-bit slot numbers; with nothing there the bus gives $FF or $7F, which have
  other bits set). With a Multi-Pak (2026-11-03) it is its own line and the cartridges are listed under
  it ("  - Slot 4: Floppy controller"): the disk controller's slot is found by choosing each slot for $FF40-$FF5F in
  turn (interrupts off) and writing and reading back the WD1793's track register (put back after), then the
  Multi-Pak's register as it was. A MOOH is listed under it without a slot: it answers whichever slot is chosen, so
  its slot cannot be told. (simboot --mpi models the register and a controller in slot 4.) System Info no longer probes for a CoCo 3 at $FFA7 when a MOOH is present (the MOOH answers
  there, and that register maps the Kernal's top 8K).
- **Memory words:** RAM (the computer's own; a CoCo 3's 128K/512K counts as RAM), Extra RAM (a MOOH or another RAM
  cartridge), Swap (swap files on storage devices).
- **For the future: an extended desktop driver** (a video or Kernal driver, loaded when a MOOH is present or the user
  turns it on in Settings): desk accessories and other windows that can be moved, or minimised to the desktop. An
  additional driver: it never appears on a 64K CoCo.

### System Info's pages (built 2026-11-03, dog-eared pages, the Multi-Pak on a page of its own)

- Page 1, the system (Kernal, computer, CPU, RAM, Extra RAM, swap, drives, screen); page 2, the hardware. A dog-ear
  in the box's bottom-left corner turns the page (above its fold: the next, below: the one before); "1 of 2" under
  the list. The box's text is drawn by the accessory itself (a DB_USR_ROUTINE and a DBOPVEC click routine), so a page
  changes in place.
- Page 2 with a Multi-Pak: "Multi-Pak Interface:", then each slot with what is in it: its ROM ("HDB-DOS 1.1D DW3",
  "SDC-DOS 1.75", "Disk BASIC 1.1", "Disk ROM", "ROM", "empty") and ", floppy" where a floppy controller answers;
  then the MOOH in the Multi-Pak's list as "Slot ?: MOOH memory cartridge, 512K" (2026-11-03: every
  cartridge in a Multi-Pak is listed as one of its slots; the MOOH answers whichever slot is chosen, so its own
  cannot be read). Without a Multi-Pak: "Cartridge: Disk BASIC 1.1, floppy".
- Long lines wrap (2026-11-03: text reaching a box's edge flows onto another line, indented): the Kernal's
  new **PutWrap** (TIGER jump table; r0 string, r11 x, r1H baseline, r12 the continuation's x; wraps at
  rightMargin; r1H out = the last line's baseline). DoDlgBox's DBTXTSTR/DBVARSTR now use it at every box's edge
  (continuations 8 pixels in); System Info's lines too, the rows below moving down.
- The look (2026-11-03): the Display settings have "Look:" Classic GEOS or TIGER (vidCfg+4, uiTheme; 0 Classic,
  the default since 2026-11-07 until TIGER's look is finished, 1 TIGER). The Kernal's menus and dialogs, its new **TitleBar** call and the deskTop follow it.
- The ROMs are read with the SAM in map type 0 for a moment (ROMs in at $8000-$FEFF, the Kernal's part there out):
  interrupts off, the code and its data in the free pool, no Kernal call until map type 1 again; the Multi-Pak's
  CTS bits choose the slot. Named by a scan of $C000-$DFFF for "xxx-DOS" and "BASIC 1.x", "DK" at the start, or 16
  equal bytes (empty).
- simboot.py: --mpi (the slot register, a controller in slot 4), --cart-rom FILE (slot 4's ROM).
- Fixed on the way: the File Selector no longer fit beside the deskTop once the deskTop holds 64 files (64 pages
  of the 76; 12 free, the selector needed 13). Its entries went from 19 to 16 bytes (the folder flag in bit 7 of
  the name's first byte; a folder is entered by FindFile on its name) and it is 12 pages exactly: 2 bytes to spare.
  The deskTop should lose a page or two before either grows.

### Cartridges whose slot cannot be read (2026-11-03, for later)
A cartridge whose slot TIGER cannot detect (the MOOH: it answers in every slot) can be placed by the user into one of
the remaining slots in Settings, and changed later; the choice is kept in TIGER Prefs and System Info shows it in
that slot instead of "Slot ?".
(Done in 0.548: Settings > Multi-Pak, TIGER Prefs 40-41, mpiCfg; the panel shown only with a Multi-Pak and its
file in System. Next: the slot switching itself in a Multi-Pak driver file, the one shared slot routine.)

## A graphics card (TigerGL, first step, 2026-12-30)
Programs draw with the Display manager's calls (`include/displib.inc`) and never name a device. A driver for a card
that does some of them better leaves a page of near memory with a table (`include/tigergl.inc`) and puts its number in
`glPage`. From then on `apps/dispcalls.asm` gives those calls to the card; three 0 bytes in a call's place, or a table
that ends before it, mean "not mine", and TIGER's software does it. No program changes, or is built again.

- **An entry** gets every register as the program gave it, and keeps what the call keeps.
- **The card may have the software do a part:** `glPage` 0, the call, `glPage` back.
- **Cost:** a few instructions for each call without a card, about a dozen more with one.
- **Example:** `apps/cardtest.asm`, "Card Test" on the test disk, a card that isn't there: it counts DM_BLIT and has its
  own DM_PALETTE. It starts Boing Ball 3, whose ball is blue then. `tools/check_card.py` compares both.

**Not in it yet:** the Draw Library's calls (DR_), the Kernal's own drawing (the GUI), a CAPS answer, and trying a new
card's results against the software's at start-up.
