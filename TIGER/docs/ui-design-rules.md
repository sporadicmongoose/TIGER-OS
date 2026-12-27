# UI design rules: the reference screen and the others

1. **320 x 225 x 16 is the reference for colour, 640 x 225 x 4 for space**, joined in one
   imaginary master (next section). The others are adapted from it:

   | Screen | Its place | Colours |
   |---|---|---|
   | 640 x 225 x 4 | the largest | the reference's, brought down to black, light grey, buff, orange |
   | 320 x 225 x 16 | the reference for colour | all 16 |
   | 256 x 192 x 16 (Color Computer 3) | the smallest | the reference's own |
   | 256 x 192 RG6 (Color Computer 2) | the smallest | black and white, or green; blue and orange only as fills |

2. **Every part must be recognizable on every screen.** The check is
   `art/look_ladder.py`: one deskTop on all of them, side by side. The small screens may
   have narrower letters, shorter wording and fewer parts. Nothing made for a small
   screen is scaled up for a larger one.
   - Black and white uses each icon's 2-colour version, never the 4-colour one with its
     orange turned black.
3. **Each screen has fonts drawn for it** (below).
4. **Programs measure text, never assume its width or height.** The font follows the
   screen, so a layout with fixed text positions breaks when the screen changes.
5. **The look stays the same everywhere:** the same parts, order and accent.

Mock-ups: `art/look_coco3_desk.py`, `art/look_setup3.py` (UI's branch).

## One master, scaled down to every video mode

**The master is 640 x 225 x 16**: the space of 640 x 225 x 4 with the colours of 320 x 225 x 16.
No Color Computer has this mode. It exists only in a patched XRoar
(`art/viewer/imaginary-640x16.patch`): $FF99 = $7F, 320 bytes a row, 72,000 bytes, with the
GIME's own dot clock and line and frame timing. It is for designing only; nothing in TIGER
may use it.

Everything is scaled **down** from the master, never up (`art/anymode.py`):

1. **Places.** 512 and 640 dots across have 2 dots to a place, so the layout is 256 or 320
   places wide and parts keep their shape.
2. **Space.** The drives, Trash and task bar keep to their edges. The window takes what is
   left, and its icons fill as many columns as fit. A smaller screen shows less, not smaller.
3. **Text is never scaled.** Soft fonts: 80 columns at 640 and 320 (PEN640; PEN320S, with
   PEN320 for titles and menus), 60 columns at 256 (PEN256).
4. **Icons.** The masters are 48 x 21 (`art/icons_master.py`), used as they are at 512 and 640.
   At 256 and 320 two dots become one: greys blend, a line wins over a colour, letters come
   from the 320 font.
5. **Colours.** 16: the master's. 4: black, light grey, buff, orange. 2: black and white.
6. **The special case, 256 x 192 in 2 colours:** icons drawn by hand (`art/icons_industrial.py`).
   On a colour TV the same design may have colour fills (below).

Run in XRoar (2026-12-27): the master; 640 x 225 x 4 and x 2; 640 x 200 x 4; 512 x 225 x 4;
512 x 192 x 4; 320 x 225 x 16 and x 4; 320 x 200 x 16; 256 x 225 x 16; 256 x 192 x 16; RG6.

**The smallest screen is RG6 (256 x 192 x 2).** The VDG's lower graphics modes are only for
programs that take the whole screen, never for the desktop or windows. Text modes, the VDG's
and the GIME's, are not supported.

## The pure 2-colour mode

One mode, one set of art, two looks: **white and black, or green and black.** The picture in
memory is the same, bit for bit. On RG6 only the VDG's CSS bit ($FF22 bit 3) differs: 1 white,
0 green. So the look can change at once, with nothing redrawn.

- 2-colour art has only "ink" and "paper". It never knows which look is on.
- No colour fills in this mode: they are a separate option, for white and black on a colour TV.
- A Color Computer 3 in 2 colours (640 x 225 x 2) works the same way with its palette.

## RG6: black and white first, colour only as a fill

RG6 is designed in black and white, by the dot, at the full 256 x 192: thin strokes, the
60-column font, four icons in a row, open space round things. **That design does not change
for a colour TV** (`art/rg6tv.py`).

Red and blue are an option, to fill something in, where the area already holds them:

- A red or blue pixel is 2 dots wide and starts on an even column. A fill covers only the
  whole pixels inside a white area. Nothing is moved, widened or thickened to fit one.
- Good places: a folder's front, the tiger's face, the stripes on the title bar.
- Not lettering, outlines or anything 1 to 3 dots across.

Thin lettering takes a tint on a colour TV; that is accepted. Black and white and the green
screen are the choices for anyone who minds. Tried and dropped (2026-12-27): 2-dot lettering
(about 40 across, three icons in a row) and art on a 128-wide grid. The screen felt cramped.

## The TIGER font: one style, drawn for each screen

Narrow letters after the GEOS screens, with TIGER's own idea: **bowls are cut on the slant of the
title bar's stripes**, round at the top left and bottom right, square at the other two corners.
A one-storey a; a slashed zero where there is room (640, and 320's larger font). Drawn in
`art/tiger_faces.py`, characters 32-126.

| Screen | Titles, menus, text | Icon names, status lines, task bar |
|---|---|---|
| 640 x 225 | PEN640, 88 across | PEN640 |
| 320 x 225 | PEN320, 73 across | PEN320S, 87 across |
| 256 x 192 | PEN256, about 60 across, 1-dot strokes | PEN256 |

- PEN256 has TIGER 8N's exact widths, letter for letter: nothing on a screen moves.
- At 1 dot a stroke, c (and o at 320) stays round on both sides; on the slant they read as r and a.
- The 640 font is approved; the 256 one is a proposal.
- 4-colour screens have a plain light grey desk, without dots.

## Mock-ups are captured from XRoar

A mock-up is a picture in the screen mode's own format, shown by a small viewer program
(`art/viewer/view3.asm` for the Color Computer 3, `view2.asm` for RG6) and captured from
XRoar. `python3 art/viewer/mkview.py OUTDIR [NAME...]` builds, runs and captures them; each
`.BIN` also loads with `LOADM"NAME":EXEC`.

| Mode | $FF99 | Bytes |
|---|---|---|
| 320 x 225 x 16 | $7E | 36,000 |
| 640 x 225 x 4 | $7D | 36,000 |
| 256 x 192 x 16 | $1A | 24,576 |
| 256 x 192 RG6 | (VDG) | 6,144 |
