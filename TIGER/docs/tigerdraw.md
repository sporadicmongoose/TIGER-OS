# TigerDraw (0.713)

TigerDraw draws TIGER's interface parts from **scripts**, not from code.
A script is a GEOS GraphicsString with TIGER's own commands added. The
scripts live in the theme record (docs/themes.md), so the look is data: the
UI chat changes it in `tools/mktheme.py` and `tools/mkroundbox.py`, not in
the Kernal.

Code: `kernal/uidraw.asm` (the engine), `kernal/graph2.asm` (GraphicsString,
which runs the commands), `include/theme.inc` (the numbers).

## The call

`TigerDraw` (TIGER's jump table):

| In | Meaning |
|---|---|
| A | the script (TDS_BOX, TDS_GREY, TDS_FOCUS) |
| B | its flags: what its TD_IF commands test |
| r2L, r2H | the box's top and bottom rows |
| r3, r4 | the box's left and right columns |

r0, r2-r4 and the pattern come back as they went in. RoundBox is now
`TigerDraw` with script TDS_BOX and flags = RoundBox's A (bit 0: the shadow).

## The scripts

| Number | Name | Drawn by | Its box |
|---|---|---|---|
| 0 | TDS_BOX | RoundBox: every window, dialog box, menu and button | the box |
| 1 | TDS_GREY | a dimmed menu item (ITEM_DIM) | the item's row, the menu's width |
| 2 | TDS_FOCUS | the focus (the button ENTER presses) | the control |

A theme may hold up to 8 (TD_NS); 3-7 are free for the UI chat's next parts.
Script n is found through the theme's table at TH_SCR (16): one byte each,
the script's offset in the record, 0 = none (the Kernal's own is used).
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
| 13 | TD_GREY | a rectangle | every other pixel in it made white: a 50% grey over what is there |
| 14 | TD_IF | mask, skip | skips the next `skip` bytes unless a flag in `mask` is set |
| 15 | TD_CALL | n | runs script n, then goes on |
| 0 | | | the script's end |

## TIGER's own scripts (tools/mkroundbox.py)

- **Box:** pattern 0, the fill (1 rectangle); pattern 1, the frame (4 lines
  and 12 corner dots: 3-pixel rounded corners); TD_IF 1, the shadow (2 lines
  and 7 dots). 118 bytes.
- **Grey:** TD_GREY 1 inside the item's row. 6 bytes.
- **Focus:** TD_FRAME 2 outside the control, $AA (dotted; the theme's
  TH_FOCUS). 7 bytes.

## Coming

Planned and not built yet (claude/TIGER-toolset-plan.md):
- a one-pass box command, drawing the fill, frame, corners and shadow in a single pass down the box;
- a number stack, parameters, text and loops;
- more scripts: title bars, check marks, scroll bars and the controls.

The UI chat says what it needs; the command list grows by appending codes,
never by changing one.
