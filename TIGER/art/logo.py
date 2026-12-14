#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""logo.py - TIGER's logo, a tiger head: 16-colour master (CoCo 3), then
4-colour (CoCo 2 artifact colours / CoCo 3 4-colour modes) and black and
white (PMODE 4), all 32x32. Draws a review sheet at 4:3-correct proportions.

Usage: logo.py OUT.png
"""
import sys
from PIL import Image, ImageDraw

# left half (16 columns); the right half mirrors it
HALF = """
................
..KKK...........
.KOOOK..........
.KOWWOK.........
.KOWWOKKKKKKKKKK
..KOOKOOOOOOKOKO
..KoooOOKOOOKOKK
.KoooOOKOOOOKOOK
.KOKKOOOOOOOOKOO
KOOOOKKOOOOOOOOO
KOKKOOOOWWWWOOOO
KOOOKOOWWWWWOOOO
KKKOOOOWKKKWOOOO
KOOKKOKYYKYKOOOO
KOOOOOOKYKYKOOOW
KKKOOOOOKKKOOOWW
KOOKKOOOOOOOOWWW
KOOOOOOOOOOOWWWW
KWKKOOOOOOOWWWKK
KWWOKOOOOOWWWKPP
.KWWOOOOOOWWWWKP
.KWWKKOOOWWWWWWK
..KWWOOOWWWWWWWK
..KWWWOWWKWWWWKK
...KWWWWWWWKKKWW
...KWWWKWWKWWWWW
....KWWWWWWWWWWW
.....KWWWWWWWWWW
......KKWWWWWWWW
........KKWWWWWW
..........KKKKKK
................
"""
ROWS = [r for r in HALF.strip().split("\n")]
GRID = [r + r[::-1] for r in ROWS]

C16 = {".": None, "K": (16, 16, 16), "O": (230, 120, 20), "o": (250, 170, 60),
       "W": (250, 250, 240), "P": (240, 140, 160), "G": (60, 170, 60),
       "Y": (240, 220, 60)}


def draw(grid, pal, px_w, px_h, bg=(200, 200, 200)):
    h, w = len(grid), len(grid[0])
    im = Image.new("RGB", (w * px_w, h * px_h), bg)
    d = ImageDraw.Draw(im)
    for y, row in enumerate(grid):
        for x, c in enumerate(row):
            col = pal.get(c)
            if col:
                d.rectangle([x * px_w, y * px_h, (x + 1) * px_w - 1, (y + 1) * px_h - 1], col)
    return im


if __name__ == "__main__":
    im = draw(GRID, C16, 10, 10)
    im.save(sys.argv[1])


# ---- reductions --------------------------------------------------------
def to4_coco3(grid):
    """CoCo 3 4-colour modes: full resolution, palette black, white, orange,
    yellow (amber eyes and pink nose fold into them)."""
    m = {"K": "K", "O": "O", "o": "O", "W": "W", "Y": "Y", "G": "Y", "P": "O", ".": "."}
    return ["".join(m[c] for c in row) for row in grid]


# CoCo 2 artifact colours drawn by hand: 16 colour pixels across (left half
# of 8, mirrored), black K, white W, orange O, blue B
HALF2 = """
........
.KK.....
KOOK....
KWWOKKKK
.KOOOOKO
.KOOKOOK
KOOOOKOO
KKOOOOOK
KOOKOOOO
KOOOOWWO
KKOOWWWO
KOOKKKWO
KOOKBKOO
KKOOKOOO
KOOOOOOW
KOKOOOWW
KOOOOWWW
KKOOOWWK
KWOOWWWO
.KWOWWWK
.KWWWWWK
.KWWWWKW
..KWWWWK
..KWKWWW
...KWWWW
...KWWWW
....KWWW
.....KWW
......KK
........
........
........
"""
GRID2 = [r + r[::-1] for r in HALF2.strip().split("\n")]


def to4_coco2_auto(grid):
    """CoCo 2 artifact colours: 16 colour pixels across (each two screen
    pixels), black, white, orange, blue. Each pair of columns becomes the
    colour that matters more (black lines first, then eyes, then fur)."""
    rank = {"K": 5, "Y": 4, "G": 4, "P": 3, "O": 2, "o": 2, "W": 1, ".": 0}
    m = {"K": "K", "Y": "B", "G": "B", "P": "O", "O": "O", "o": "O", "W": "W", ".": "."}
    out = []
    for row in grid:
        out.append("".join(m[max(row[i], row[i + 1], key=lambda c: rank[c])]
                           for i in range(0, len(row), 2)))
    return out


def to2(grid, fur):
    """Black and white (PMODE 4): stripes and outlines black; orange fur
    either white (line art) or a 50% dither."""
    out = []
    for y, row in enumerate(grid):
        s = ""
        for x, c in enumerate(row):
            if c in "K":
                s += "K"
            elif c in "OoP" and fur == "dither":
                s += "K" if (x + y) & 1 else "W"
            elif c in "OoP" and fur == "dots":
                s += "K" if (x % 2 == 0 and y % 2 == 0) else "W"
            elif c == ".":
                s += "."
            elif c in "YG":
                s += "K" if c == "G" else "W"
            else:
                s += "W"
        out.append(s)
    return out


def sheet(out):
    from PIL import ImageFont
    P4 = {".": None, "K": (16, 16, 16), "O": (230, 120, 20), "W": (250, 250, 240),
          "Y": (240, 220, 60), "B": (40, 90, 230)}
    P2 = {".": None, "K": (16, 16, 16), "W": (250, 250, 240)}
    items = [("16 colours (CoCo 3)", draw(GRID, C16, 8, 8)),
             ("4 colours (CoCo 3, full width)", draw(to4_coco3(GRID), P4, 8, 8)),
             ("4 colours (CoCo 2 artifact, by hand)", draw(GRID2, P4, 16, 8)),
             ("2 colours, dotted fur", draw(to2(GRID, "dots"), P2, 8, 8)),
             ("2 colours, dithered fur", draw(to2(GRID, "dither"), P2, 8, 8))]
    W = 20 + sum(i.width + 20 for _, i in items)
    im = Image.new("RGB", (W, 256 + 60), (200, 200, 200))
    d = ImageDraw.Draw(im)
    x = 20
    for label, it in items:
        im.paste(it, (x, 40))
        d.text((x, 12), label, fill=(0, 0, 0))
        x += it.width + 20
    # actual size, 2x (square pixels, as at 256x192)
    im.save(out)


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "sheet":
    sheet(sys.argv[1])
