# TigerDraw (0.713; 0.714: the UI side's commands)

TigerDraw draws TIGER's interface parts from **scripts**, not from code.
A script is a GEOS GraphicsString with TIGER's own commands added. The
scripts live in the theme record (docs/themes.md), so the look is data: the
UI side changes it in `tools/mktheme.py` and `tools/mkroundbox.py`, not in
the Kernal.

Code: `apps/tdraw.asm`, the "TigerDraw" module (the engine and its commands
from 11; out of the Kernal since 0.774), `kernal/uidraw.asm` (RoundBox and
the Kernal's stub), `kernal/graph2.asm` (GraphicsString's commands 1-10,
which the module calls), `include/theme.inc` (the numbers).

The stub loads the module on the first box drawn. (2026-12-23) On a MOOH
with enough RAM (11 spare blocks) it is a window library in a block of its
own, E, loaded once and kept, so it takes no pool pages from programs or the
resident deskTop. Elsewhere (64K, Color Computer 3, a small MOOH) it is in
the pool and stays until room is wanted for a program (it is let go after
the resident deskTop), then comes back at the next box.
If it cannot be loaded, RoundBox draws a plain box (white, a black frame)
and the other scripts draw nothing.

## The call

`TigerDraw` (TIGER's jump table):

| In | Meaning |
|---|---|
| A | the script (TDS_BOX, TDS_GREY, TDS_FOCUS) |
| B | its flags, bits 0-4: what its TD_IF commands test (bits 5-7 are the screen's, below) |
| r2L, r2H | the box's top and bottom rows |
| r3, r4 | the box's left and right columns |

r0, r2-r4 and the pattern come back as they went in. RoundBox is now
`TigerDraw` with script TDS_BOX and flags = RoundBox's A (bit 0: the shadow).

### The screen's flags (0.730)

TigerDraw sets bits 5-7 of the flags itself, exactly one of them, so a script can carry a picture
for each screen and pick one with TD_IF:

| Bit | Name | Set when |
|---|---|---|
| 7 ($80) | TDF_BW | black and white: Settings > Display's Green screen, or the start-up box ("What color is this box?") not answered |
| 6 ($40) | TDF_ORA | artifact colour, the box answered Red: the $AA dots (even columns, from 0) show orange, the $55 dots blue |
| 5 ($20) | TDF_ORB | artifact colour, the box answered Blue: the $55 dots (odd columns) show orange, the $AA dots blue |

A dot pattern keeps its colour down a picture only if each row's lit dots stay on the same column
phase: a stripe that slants two dots a row, every other dot lit, is one colour; one that slants one
dot a row changes colour every row. A caller's flags above bit 4 are ignored.

## The scripts

| Number | Name | Drawn by | Its box |
|---|---|---|---|
| 0 | TDS_BOX | RoundBox: every window, dialog box, menu and button | the box |
| 1 | TDS_GREY | a dimmed menu item (ITEM_DIM) | the item's row, the menu's width |
| 2 | TDS_FOCUS | the focus (the button ENTER presses) | the control |

| 3 | TDS_TITLE | the title bar | the bar, 11 rows |
| 4 | TDS_BUTTON | a push button; flag 1: the default (filled black, its label white) | the button, 11 rows; the caller draws the label (TD_MEASURE sizes it) |
| 5 | TDS_CHECK | flag 1: a check box, 2: a radio button; 4: checked, 8: chosen | the 9 x 9 control |
| 6 | TDS_VSCROLL | a vertical scroll bar: arrow buttons 8 high at each end, the thumb from P0 rows below the bar's top to P1 rows above its bottom | the bar, 8 wide |

| 7 | TDS_HSCROLL | a horizontal scroll bar: arrow buttons 8 wide at each end, the thumb from P0 columns right of the bar's left to P1 columns left of its right | the bar, 8 high |
| 8 | TDS_SLIDER | a slider: a 4-row track filled black up to the knob; the knob 9 wide, its left P0 columns from the box's left (P1, P2 used inside) | the slider, 12 rows |
| 9 | TDS_TAB | a tab, a pill; flag 1: the chosen one, filled black | the tab, 12 rows |
| 10 | TDS_GRIP | the resize grip: three diagonal lines in the box's bottom right | the window's corner, 8 x 8 |
| 11 | TDS_POPUP | a pop-up: a rounded box with a triangle pointing down at its right; the caller draws the item's text | the pop-up, 13 rows |

A theme may hold up to 16 (TD_NS; 8 before version 4, 2026-12-22), 12-15 free. TIGER's
theme with all twelve is 392 of its 512 bytes.
Script n is found through the theme's table at TH_SCR (16): one word each from
version 4 (a byte in version 3), the script's offset in the record, 0 = none (the Kernal's own is used).
Until Start-up loads the theme the Kernal's own scripts draw: square boxes,
the same grey and focus.

## Coordinates

Every rectangle is 4 bytes, x0, y0, x1, y1, each measured **from an edge
of the box**: bit 7 clear = from the left (x) or top (y), set = from the
right or bottom; bits 0-6 a signed offset (-64..63). So `$01,$01,$FF,$FF`
is "1 inside every edge", whatever the box's size. A rectangle whose right
or bottom falls past the screen is not drawn.

## The commands

GEOS's 1-10 work as ever (MOVEPENTO, LINETO, RECTANGLETO, NEWPATTERN,
ESC_PUTSTRING, FRAME_RECTO, the pen deltas), in screen coordinates. TIGER's:

| Code | Name | Then | Does |
|---|---|---|---|
| 11 | TD_RECTS | n, n rectangles | fills each with the pattern (NEWPATTERN) |
| 12 | TD_FRAME | a rectangle, a line byte | its frame, the line byte's dots ($FF solid, $AA dotted) |
| 13 | TD_GREY | a rectangle, 2 masks | (0.714: the masks added) the dots of each mask's 1 bits made white, the first mask on even screen rows, the second on odd: a grey over what is there. $55,$AA is a checkerboard |
| 14 | TD_IF | mask, skip | skips the next `skip` bytes unless a flag in `mask` is set |
| 15 | TD_CALL | n | runs script n, then goes on |
| 16 | TD_INVERT | a rectangle | (0.714) inverted: a selection, a solid default button |
| 17 | TD_BITMAP | x, y, w, h, w x h bytes | (0.714) a 1-bit picture: its top left at x, y (each from an edge of the box, as above), w bytes wide, h rows; a 1 bit black, a 0 bit left as it is |
| 18 | TD_BOX | a rectangle, radius, fill, frame | (0.714) a box in one pass down its rows: corners of that radius in rows ($FF: half the height, a pill; at most 15, and at most half the height); the fill a pattern number ($FF none; bit 7: the pattern's rows counted from the box's top, not the screen's; across, the screen's 8-dot columns); the frame a line byte for its edges (0 none). A shadow is a TD_BOX one down and right, filled black (pattern 1), frame 0, drawn first |
| 19 | TD_LINE | x0, y0, x1, y1, ink | (vector chrome, 2026-12-20) a line (the Kernal's DrawLine). Ink: 0 white, else black |
| 20 | TD_PSET | x, y, ink | a dot |
| 21 | TD_POLY | n, ink, n points (x, y) | lines joining the points in turn: a tick is 3 points; repeat the first to close a shape. Points must be on the screen |
| 22 | TD_CIRCLE | x, y, d, fill, frame | a circle d dots across (at most 31), its top left at x, y; fill and frame as TD_BOX's. A radio button: d 9, fill 0, frame $FF; its dot: d 5, fill 1 |
| 23 | TD_TRI | x, y, s, dir, ink | a filled triangle s rows deep and 2s-1 across, its bounding box's top left at x, y; dir 0 up, 1 down, 2 left, 3 right. Scroll arrows: s 4; a pop-up's: s 3, dir 1 |
| 24 | TD_TEXT | x0, y, x1, mode, string, 0 | text in the current font, its baseline on row y. Mode bits 0-1: 0 from x0, 1 centred between x0 and x1, 2 ending at x1; bit 7 bold, bit 6 reversed (white on black). The width is measured first, so a button's label is centred whatever its length |
| 25 | TD_MEASURE | n, pad, string, 0 | (0.779) Pn = the string's width in the current font + 2 x pad (pad bit 7: bold, as TD_TEXT measures it); at most 255. A button's width from its label |
| 26 | TD_PARAM | n, value | (0.779) Pn = value: a default inside a script |
| 27 | TD_PADD | n, m | (0.779) Pn = Pn + Pm, at most 255: a scroll bar's thumb, top + length |
| 28 | TD_IFP | n, skip | (0.779) skips the next `skip` bytes unless Pn is not 0: a check that is on, a pressed button, a chosen row |
| 29 | TD_ASSET | n, x, y, ink | (2026-12-30) the theme's picture n (docs/themes.md, the extras), its top left at x, y; ink $FF black, 0 white. No extras or no such picture: nothing |
| 0 | | | the script's end |

## Parameters (0.779)

P0-P3 are four bytes (0-255) that the caller passes in **r5L, r5H, r6L
and r6H** when it calls TigerDraw; TD_PARAM, TD_PADD and TD_MEASURE can
change them inside a script. In a rectangle's coordinate (and TD_BITMAP's
x, y), bits 0-6 = $40-$43 (TD_P0-TD_P3) mean "Pn from this edge": Pn in
from the left or top with bit 7 clear, Pn in from the right or bottom with
bit 7 set. Plain offsets are therefore -60..63. Example, a button as wide
as its label: `TD_MEASURE 0, 4, "Cancel", 0` then `TD_BOX 0, 0, TD_P0, $FF, ...`.

## TIGER's own scripts (tools/mkroundbox.py)

- **Box** (0.714): TD_IF 1, then the shadow (TD_BOX one down and right,
  radius 3, filled black); then TD_BOX, radius 3, filled white, framed solid.
  20 bytes (it was 118 as 27 rectangles; the picture is the same, pixel for
  pixel). A pill: radius $FF.
- **Grey:** TD_GREY 1 inside the item's row, masks $55,$AA (the theme's
  `grey`: the UI side's choice to come). 8 bytes.
- **Focus:** TD_FRAME 2 outside the control, $AA (dotted; the theme's
  TH_FOCUS). 7 bytes.

## Coming

Planned and not built yet:
- loops (a list's rows, a scroll bar's ticks);
- the UI Library calling scripts 4-11 for its controls;
- a faster TD_BOX: today each row is up to three HorizontalLine calls, and a
  shadow means a second pass under the box.

The UI side says what it needs; the command list grows by appending codes,
never by changing one.
