# TIGER's user interface (decided 2026-11-08)

2026-11-08: TIGER gets a new look, designed for the CoCo 2's 256 x 192 screen, and it replaces the
Classic GEOS look for good. It is the default UI, and every existing program and accessory follows it. Programs
still call the GEOS API (DoMenu, DoDlgBox, DoIcons, ...) exactly as before; only how the Kernal draws changes.
TigerWRITE is paused while this is built.

Mockups: `archive/mockups/tiger-ui-2026-11-08.png` (the deskTop, a menu, an alert, the file selector) and
`archive/mockups/tiger-ui-calculator-2026-11-08.png`, drawn with TIGER's own system font, icons and buttons by
`tools/mockup/ui_mockup.py` and `calc_mockup.py`.

## Why

- **Memory:** the 6K back screen is replaced by a 3K save-under area (kernal/saveunder.asm), so programs get 22K
  instead of 19K on every machine. Nothing that pops up may need more than 3K (3,072 bytes: 96 full-width rows,
  or about 152 x 152 pixels).
- **Scale:** GEOS's boxes were sized for the C64's 320 x 200. The default dialog box, 192 x 96, filled 60% of a C64's
  width but 75% of the CoCo's.
- **Apple II GEOS and GEOS 128 (80 columns)** had the CoCo's situation, a wide or dense screen with no hardware
  sprites. Berkeley gave them a small software pointer with an outline, icons doubled across, and names on one line
  cut with "...". TIGER follows the last of these; the pointer and icons stay as they are for now.

## The look

| Part | Design |
|---|---|
| Desk | A light dot pattern (25%) instead of the 50% checkerboard |
| Menu bar | White, one line under it, no boxes between titles; the open title reversed; the clock short ("12:02 PM") at the right, the date in Clock Info |
| Menus | 1-pixel frame, rounded bottom corners (they hang from the bar), 1-pixel shadow; the chosen item a reversed bar inset from the edges; CLEAR shortcuts aligned right |
| Windows | Rounded corners (3-pixel curve), 1-pixel frame and shadow; a solid black title bar with the title reversed; the close box at the right, a white box with an X (as Windows and OS/2) |
| Dialog boxes | Rounded corners, 1-pixel shadow; a titled dialog gets the same black title bar as a window |
| Buttons | 44 x 13, rounded ends (2-pixel curve), drawn inside GEOS's 48 x 16 icon spaces so clicks land where programs expect; the default button has a double border |
| Labels | One rule everywhere: plain black text on a small white strip, one line, centred, cut with "..." if too long. Reversed (white on black) means selected |
| Icons on the desk | Drawn masked: the desk shows through outside the icon's outline; inside, the icon stays white |

Shadows are 1 pixel (2026-11-08: reduced from 2) and every box has rounded corners.

## Rules for buttons (2026-11-08)

- **OK is drawn the same as Cancel** (done in 0.532). The default button gets no heavier border.
- **Placement follows the theme, or the UI/API decides it**, at positions corrected for 256 x 192 (at least on the
  CoCo 2): programs do not choose their own. Since 0.532:
  - In a dialog box, the Kernal places each system button (db_place). A button the program meant for the left goes
    1 column (8 pixels) in, the right one as far in from the right edge, a middle one is centred. "Meant" is
    where its centre falls in the box the program laid out for (GEOS's 24 columns for a default box). The row is the
    program's; a program's own icons (DBUSRICON) are left as they are.
  - In a window, UI_PAIR (the UI Library, since 0.536) draws a Cancel/OK pair by the same rule and UI_PAIRHIT reports the
    click.

## The deskTop window

212 x 110, ending at x 216 so the drive icons have room (they were pressed against it). From the top:

1. **Title bar:** the drive and the disk, "B: TIGERWRITE", and the close box (X) at the right.
2. **Folder line:** an up-arrow button at the left (to the folder above; greyed at the top), then the path within the
   disk, "/USER/Letters". A long path is cut from the left a whole folder at a time ("…/Letters/2026/Birthdays/Grandma"),
   so the current folder always shows.
3. **8 icons**, 4 across and 2 rows, names on one line cut with "..." (as Apple II GEOS: "Applicatio...").
4. **Status line** at the bottom: "8 files 523K free" at the left, the pages "< 1/2 >" at the right (it replaces the
   folded page corner).

The deskTop redraws this window itself, so it is not kept in the save-under area.

Drive icons: TIGER's own (3½" and 5¼"), labelled with the disk's name, cut to fit the screen ("TIGERW..."); the full
name is in the window's title. The open window's drive is shown selected (filled icon, reversed label). Printer and
Trash use the same plain labels.

## Dialog boxes and GEOS programs

- **The default box is 160 x 96** (was 192 x 96), centred. (The mockups used 90; GEOS programs put buttons at row 72-74, which needs 96.)
- **GEOS programs' positions are scaled to it:** x positions inside a default box are multiplied by 4/5 (a C64
  program's Cancel button at 136 lands at 104 and still fits); y positions are unchanged. Icons and buttons keep their
  size.
- **A dialog that gives its own position is left as it is.**
- **Fit check (0.526):** before drawing a default box, the Kernal measures its texts at the scaled positions. If one would not fit, or the box draws for itself (DBGRPHSTR, DBGETFILES, DB_USR_ROUTINE: they draw at GEOS's fixed positions), it gets GEOS's 192 x 96, unscaled, in the new style.
- **Shrink-wrapped (0.533; no wasted space on the CoCo 2):** a default box that fits 160 wide moves its
  system buttons up to 10 below its last text and ends 6 below them, centred on the screen (kernal/saveunder.asm's
  db_shrink). A box with a text field, its own icons, a graphics string, a file list or a routine keeps its layout.

| Popup | Size | Save-under bytes (of 3,072) |
|---|---|---|
| A menu (file) | 68 x 70 | 639 |
| Alert (default dialog) | 160 x 90 | 1,911 |
| File selector | 192 x 102 | 2,575 |
| Calculator | 118 x 114 | 1,840 |

## The 3K rule: no box bigger than the save-under area (2026-11-09)

Every box or window the GUI makes keeps what it covers in the save-under area (the 3K back buffer at $1C00) and puts
it back when it closes: nothing is redrawn. So none may be bigger than that area: **byte columns x rows, the shadow
included, at most 3,030 bytes** (SV_FIT: the area less an entry's head and an accessory's one-byte "TW"). For a box
192 pixels wide (25 byte columns with its shadow) that is 121 rows; 176 wide (23), 131 rows; 208 wide (27), 112.

- **DoDlgBox refuses a bigger box** (the Kernal's db_fits, 0.550): it is not drawn and DoDlgBox returns at once with
  r0L = CANCEL, as if Cancel had been pressed. The program, fixed, makes its box smaller or pages its contents. This
  holds for every program, TIGER's and GEOS's: the API is where the rule lives.
- **Desk accessories' windows** ("TW") are checked when TIGER is built (tools/svcheck.py, `make svcheck`): a window
  over the limit fails the build.
- **An accessory that is only dialog boxes** gives the one-byte "TW" (fcb 191,191 / fdb 0,7): nothing of the screen is
  kept for it but its boxes' own.
- **A box over another** (a message over a panel): each fits alone; together they may not, so a dialog box may borrow
  pages of the program pool for what does not fit beside the one below it.
- Content that does not fit a box is **paged** ("< 1/4 >"), not made taller: System Info, Fonts (a page holds the sizes
  that fit), the settings panels (the Panels engine pages its settings), Notepad (16 pages of 256 characters).

## Desk accessories

They use the same window as the deskTop's (black title bar, X close box) and the same buttons. The Calculator mockup
is 118 x 114 (today 128 x 143): an inset display with the number bold and right-aligned and the mode at the left;
rounded keys with the 1-pixel shadow; "=" with the default button's double border.

**Done in 0.530:** every accessory and panel uses the shared window parts (window, close box, buttons, status
line, "< 1/2 >" pages): first include/uiwin.inc, assembled into each; since 0.536 the UI Library module. A dialog box's text at y 12 or above is its title, in a black bar.
Still in the old shape: the icons (to be redesigned), and the Calculator's layout (the mockup's smaller 118 x 114).

**Done in 0.532:** a desk accessory can give its window: the 8 bytes before its start are "TW", the bottom and top
rows, then the left and right x (words), the 1-pixel shadow included. TIGER then keeps only that area. Calculator and
Clock do this and close without a redraw even on a stock CoCo 2. Notepad (210 x 165) and the panels are too big for
the 3K area: since 0.535 they give their window too, and what does not fit in the 3K area goes into pages of the program
pool while they are open (a split entry). Only an accessory's own window may use the pool. GEOS-format accessories are
unaffected.

## The UI Library (0.536)

Decided with 2026-11-09: the OS draws the UI and programs only describe it, as OS-9 shares one re-entrant
BASIC09 among its users. Programs are smaller, and every program follows the look (and later a theme) without being
rebuilt.

- **Where:** a module of its own, "UI Library" (apps/uilib.asm, about 1.2K), in the System folder, not in the Kernal.
  The Kernal keeps only one jump-table entry, **UICall**, and its loader (about 40 bytes, kernal/files.asm). The first
  call loads the module into the program pool; EnterDeskTop lets it go, as the Toolkit.
- **Calling it:** `UI UI_WIN` (include/uilib.inc's macro: `LEAU ui_rec,PCR / JSR UICall / FCB n`). U is the program's
  own record (UR_SIZE = 20 bytes: the window, the pager, the button pair). Other registers and r0-r15 go in as each
  routine wants; results come back in A and the carry.
- **Re-entrant:** the library keeps nothing between calls. A call copies the caller's record in, runs, and copies it
  back, so the deskTop, an accessory and a dialog can each have a window at once.
- **Routines:** UI_WIN, UI_FRAME, UI_TITLE (window, frame alone, title bar and close box), UI_INCLOSE, UI_INRECT, UI_BUTTON,
  UI_PAIR, UI_PAIRHIT (the Cancel/OK pair placed by the button rule), UI_BTN, UI_INV, UI_STATUS, UI_STCLR, UI_PAGER,
  UI_PGHIT ("< 1/2 >"), UI_PBOX and UI_PBAR (the standard progress box and its bar, placed by the UI); since 0.538
  the list box: UI_LIST, UI_LROWS, UI_LROW, UI_LSEL, UI_LHIT, UI_LSCROLL, on a list record of its own (UL_SIZE = 14:
  where, rows, the entries, which is selected; folders marked by bit 7 of an entry's first byte).
- **Programs on it:** the deskTop's window (frame, title bar, close box, status line, pages); Calculator, Clock,
  Notepad, Drives, Swap Files, Display, Keyboard Mouse, Joystick, System Info, Fonts; Disk Copy, File Copy and Format
  (the progress box); the file selector's list (0.538). Together about 8.5K smaller on disk; the library is 2.3K.
- **Not on it, and why:** Tora draws only its cat (no window or buttons); the dialog-box programs (Rename, File Info,
  File Name, Trash, Verify, Settings, TIGER Info, Clock Info) already use the Kernal's DoDlgBox; TigerWRITE is
  paused.
- **Memory:** the record is 20 bytes per program; the library is loaded once, in the pool, beside the Toolkit. On a
  stock 64K CoCo 2 it is about even in RAM (one program at a time saves 600-800 bytes, the library takes 1.2K while
  loaded) and clearly smaller on disk and quicker to load; with a MOOH or on a CoCo 3 it can stay in extended RAM.
- **0.541:** UI_RADIO, UI_SPIN, UI_LBTN; the settings panels' engine became the Panels module (UICall $80-$BF), the
  panels only their tables; the Sprites module (UICall $C0 and up), apart from the UI Library since only some
  programs move things (Tora first); its frame formats leave room for a CoCo 3's.
- **Next:** declarative windows (a table of controls the library draws and hit-tests, as DoDlgBox does for dialogs);
  the theme table, which then lives in one place.

## Still to do

- **Themes:** the theme byte (uiTheme) is kept; a table of the look's parts in the Kernal waits for room there (the
  file code moving to a module).
- **Icons (done, 0.532-0.534):** programs have the rounded frame (a frame means "a program you run", as in GEOS);
  documents, the folder, the Trash, the printer and the drives have no frame, only rounded corners where they have
  corners and the 1-pixel shadow. TIGER's own system modules have a gear in the frame; "OS9" marks genuine OS-9
  files.
- **System font (done, 0.536):** TIGER 8 (fonts/tiger8.txt, tools/tiger8.py), drawn for TIGER, BSW 8's metrics
  kept so layouts do not move. 0.536 gave a few letters TIGER's own look (a pointed A, C and G with terminals, an
  angled D, M and W with longer middle strokes, flat-tailed g and y, a full-height |). The other GEOS fonts follow in
  the font project.
- **CoCo 3:** colour themes and the wider screens, with the CoCo 3 work (reserved for it).

- **Scroll bars instead of "< n/m >" (agreed 2026-11-09; done in 0.551):** one UI Library control down
  the right side of every window or box with more than fits: the deskTop's file window, the file selector (file
  picker), Notepad, Fonts, System Info, the settings panels. The arrows and a click above or below the thumb turn a
  page; the thumb's size and place show how much there is and where; dragging it snaps to pages and redraws on
  release. Smooth scrolling (a line per arrow click: the window's bytes moved, one new line drawn, clipped with
  windowTop/windowBottom) where the machine allows it: with a MOOH or on a CoCo 3 (whose video scrolls by itself);
  page steps on a stock 64K CoCo 2. A Display setting may turn it on or off. Until then the rule: the page control
  at the lower right, as the deskTop's (Fonts and System Info had it at the lower left, clear of OK).
- **The GUI list (2026-11-09; 0.551 did the scroll bars, System Info, Fonts, Notes, the view; left: BOOT, Drives kinds, declarative windows, the new drawing, print, the hard drive's label on its icon, a 3 1/2" drive icon):** System Info
  leaving page 4's last line on page 3 (clear the whole text area per page; check the other paged windows); a menu
  opened in the deskTop's first seconds closing by itself; documents double-clicked on the hard drive and Notepad's
  Notes ("Application not found"); copying files between drives by dragging; view by name, size, type and date;
  file > print and Eject; disk > BOOT; Settings > Drives choosing a drive's kind; declarative windows and the theme
  table; the new drawing for menus, windows and dialog boxes, masked icons, then the Classic code removed; Fonts
  opening faster.
- **disk > BOOT: removed (0.555; 2026-11-09: the CoCo does not need it, unlike the C64 and C128).**

- **The new look (item 11), 2026-11-09:** "not everything needs to be rounded, just modernized." Small
  rounded parts read as circles at 10 rows (the drive label's box, 0.552); round only where it helps.

## Themes later

The look is a small set of parts: the desk pattern, the frame, the shadow width, the corner curve, the title-bar
style, the button style and the label style. Since 0.542 the UI Library draws through one table of them (apps/
uilib.asm th_tab: a row per theme, uiTheme choosing; the shadows of windows, buttons and small parts so far), so a
theme is a row of data. The CoCo 3's colour themes add rows and columns (colours) there; the Kernal's dialog boxes and
menus join when the Kernal has room for the lookup.

## Default icons (2026-12-12)

A file with no icon in its GEOS header gets a default one, chosen in this order: by GEOS file type, then (for a
file with no GEOS type) by its name's extension, then "unknown". The drawings are `art/look_defaults.py`, in the
Look Book's style, so one drawing gives the 16-colour, 4-colour and one-bit icons; `apps/desktop/dtdefault.inc` is
the one-bit set, generated. Until the deskTop chooses this way it guesses from the name's first letter.

**Programs' own icons and the system's (2026-12-12).** A program's private icons (in its GEOS header, and on
the documents it makes) are its own: shown for its files only, and it may change them freely. A program cannot
change the system's icons (the theme's: drives, folders, the default icons, TIGER's own programs) or the icons of
other programs' files. Changing the system's icons, by a program or by installing a theme for everyone, needs an
admin's approval (user 0, or a user flagged admin after confirming the password, as for any admin work); a user's
own theme changes the icons for that user only.

| GEOS type (include/geosconst.inc) | Icon |
|---|---|
| APPLICATION (6) | `app` (the existing one) |
| DESK_ACC (5) | `deskacc`: a small window of its own |
| APPL_DATA (7), DATA (3) | `doc` (the existing one) |
| FONT (8) | `font` (the existing one) |
| PRINTER (9) | `prndrv`: a page with a printer badge |
| INPUT_DEVICE (10) | `inpdrv`: a page with a mouse badge |
| SYSTEM (4), SYSTEM_BOOT (12), DISK_DEVICE (11) | `sysfile`: a page with a gear badge |
| AUTO_EXEC (14) | `autoexec`: a page with a lightning badge |
| BASIC (1) | `rsbas` (the existing one) |
| ASSEMBLY (2) | `rsbin` (the existing one) |
| FOLDER | `folder` (the existing one) |

| No GEOS type: the extension | Icon |
|---|---|
| .TXT .ASC .DOC .MD | `rstext` |
| .BAS | `rsbas` |
| .BIN .CMD .EXE | `rsbin` |
| .PIC .MGP .PNG .GIF .BMP .VEF | `picture`: a framed landscape |
| .SNG .DAF .MUS .MID .WAV | `music`: notes on a page |
| .ZIP .AR .ARC .LZH .TGZ | `archive`: a page with a zip |
| .DSK .VHD .OS9 .D64 | `diskimg`: a page with a disk badge |
| .DAT | `rsdata` |
| anything else | `unknown`: a page with a "?" |

OS-9 files keep `os9file`, `os9prog` and `os9mod`, chosen by their module kind as now.

## Order of work

1. The 3K save-under area (done, 0.550: the 3K rule, DoDlgBox refuses a bigger box; tools/svcheck.py at build).
2. Room in the Kernal: the Classic look's code goes; rarely used file code (MakeDir, MoveFile, formatting) moves to a
   module, as the Toolkit was done.
3. The new drawing: menus, windows, dialog boxes (160 x 90 and scaled positions), buttons, labels, masked icons.
4. The deskTop window, the drive labels and the accessories.
5. The old look's leftover pieces (the Classic drawing code, dog-ears, old button art) are removed once every element, the icons included, is in the new style (2026-11-08).
6. Test on the 360K disk with the MOOH, then commit, the change log, and disks.

## Colour on the Color Computer 2 (2026-12-13)

On the Color Computer 2 (and the Dragon) the interface is drawn in black and white; artifact colour
is for programs' own content. Menus, windows, title bars, icons and dialog boxes stay black and
white whatever the start-up box's answer; a program may draw in artifact colour inside its own
window, using TigerDraw's TDF_ORA/TDF_ORB flags or the Kernal's ArtPhase to know which dots show
orange. The Color Computer 3's interface may use its palette.

## The title's box (0.731)

A title bar's text is drawn in a box: from TH_TITLEL dots after the bar's left edge (16) to
TH_STRIPW dots short of its right (28, the stripes). It is centred in the box, or at its left when the theme's TH_TITLEA is 1 (0.732); a title
too long for it is cut at a whole word (at a letter if one word is too long). The theme sets both.

