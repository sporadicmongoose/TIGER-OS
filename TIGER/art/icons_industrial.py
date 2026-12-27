#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""icons_industrial.py - (2026-12-27) the deskTop's icons in the industrial
design style (art/icons_media.py, style 1): each a real object, lit from the
top left, dark bodies, metal and paper, an orange accent. One drawing, in
parts; each depth gives a part its colour. No dither.

Usage: icons_industrial.py [OUTDIR]   (writes icons-industrial.png, enlarged)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from look_coco3 import Ic, PAL, ic_gear, ic_tora          # noqa: E402
import icons_media as M                                   # noqa: E402

# parts: K line, W paper or lit, L a light face, s its shade, D a dark body,
# e its lit edge, N a navy body, O the accent, a the accent as a face (white
# in 2 colours), y a face's lit edge, z its shade, i writing, g ruling, q the pen
#            16  4   2
MAP = {"K": "KKK", "W": "WWW", "L": "LLW", "s": "DLW", "D": "DKK", "e": "LLW", "N": "NKK",
       "O": "OOK", "a": "OOW", "y": "YWW", "z": "TKW", "i": "DKK", "g": "DLK", "q": "DKW"}


def page(c, x0=5, y0=0, x1=20, y1=20):
    c.fill(x0, y0, x1, y1, "W")
    c.v(x1 - 1, y0 + 6, y1 - 1, "L"); c.h(x0 + 1, x1 - 1, y1 - 1, "L")
    for k in range(5):                                    # the corner, folded over
        for x in range(x1 - 4 + k, x1 + 1):
            c.px(x, y0 + k, None)
    for k in range(5):
        c.h(x1 - 5, x1 - 5 + k, y0 + k, "L" if k else "K")
        c.px(x1 - 5 + k, y0 + k, "K")
    c.v(x1 - 5, y0, y0 + 5, "K"); c.h(x1 - 5, x1, y0 + 5, "K")


def badge(c, body, glyph):
    """what made the document: a dark plate at its lower left"""
    c.fill(1, 11, 10, 20, "K"); c.fill(2, 12, 9, 19, body)
    c.art(3, 13, glyph, {"#": "W"})


def letter():
    c = Ic(); page(c)
    c.fill(7, 3, 12, 4, "a")
    for y in (8, 10, 12, 14, 16):
        c.h(7, 17 - (3 if y == 16 else 0), y, "i")
    badge(c, "O", ["#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."])
    return c.p


def song():
    c = Ic(); page(c)
    for y in (8, 10, 12, 14):
        c.h(7, 17, y, "g")
    c.fill(12, 13, 13, 14, "K"); c.v(14, 7, 13, "K")       # a note on the staff
    c.fill(16, 12, 17, 13, "K"); c.v(17, 7, 12, "K"); c.fill(14, 7, 17, 8, "K")
    badge(c, "N", ["...##.", "...#.#", "...#..", ".###..", "####..", ".##..."])
    return c.p


def font():
    c = Ic(); page(c)
    c.art(7, 3, ["..#........", ".#.#.......", ".#.#.......", "#...#..##..", "#####....#.", "#...#..###.",
                 "#...#.#..#.", ".......###."], {"#": "K"})
    c.h(12, 17, 13, "i"); c.h(12, 17, 15, "i"); c.h(12, 15, 17, "i")
    badge(c, "D", [".####.", ".#....", ".###..", ".#....", ".#....", ".#...."])
    return c.p


def write():
    c = Ic(); page(c)
    c.fill(7, 3, 12, 4, "a")
    for y in (8, 10, 12, 14, 16):
        c.h(7, 17, y, "i")
    for k in range(13):                                   # a fountain pen across it
        x, y = 4 + k, 18 - k
        for i, p in enumerate("KeqqK"):
            if k >= 3 or 1 <= i <= 3:
                c.px(x + i, y, "W" if k < 3 and p != "K" else ("O" if k == 4 and p in "eq" else p))
        if k < 3:
            c.px(x, y, "K"); c.px(x + 4, y, "K")
    c.px(2, 20, "K"); c.px(3, 20, "K"); c.px(3, 19, "K"); c.px(4, 19, "K"); c.px(5, 19, "K")
    c.fill(17, 5, 20, 5, "K")
    return c.p


def notepad():
    c = Ic(); c.fill(2, 2, 19, 20, "W")
    c.fill(2, 2, 19, 5, "D"); c.h(2, 19, 2, "e")          # the binding
    for x in range(4, 19, 3):
        c.fill(x, 0, x, 4, "W"); c.v(x + 1, 0, 4, "K")
    for y in (8, 10, 12, 14, 16):
        c.h(4, 17, y, "g")
    c.v(6, 6, 18, "O")
    c.h(2, 19, 18, "s"); c.v(18, 6, 18, "L")              # the leaves under it
    return c.p


def calc():
    c = Ic(); c.fill(3, 0, 18, 20, "D")
    c.h(4, 17, 1, "e"); c.v(4, 1, 19, "e")
    c.fill(6, 3, 16, 6, "L"); c.art(12, 3, ["....", "#.##", "#..#", "#.##"], {"#": "K"})   # its display
    for j in range(4):
        for i in range(4):
            c.fill(6 + i * 3, 8 + j * 3, 7 + i * 3, 9 + j * 3, "a" if i == 3 else "W")
    return c.p


def folder():
    c = Ic()
    c.fill(1, 2, 9, 6, "a"); c.h(2, 8, 3, "y")            # the back and its tab
    c.fill(1, 4, 21, 19, "z")
    c.fill(3, 4, 19, 9, "W"); c.h(3, 19, 4, "K"); c.h(5, 15, 6, "i")   # a paper in it
    c.fill(1, 8, 21, 19, "a"); c.h(1, 21, 8, "K"); c.h(2, 20, 9, "y"); c.v(2, 9, 17, "y")
    c.h(2, 20, 18, "z"); c.v(20, 10, 18, "z")
    return c.p


def printer():
    c = Ic()
    c.fill(4, 0, 17, 9, "W")                              # tractor paper
    for y in range(1, 8, 2):
        c.px(5, y, "i"); c.px(16, y, "i")
    c.h(8, 13, 2, "i"); c.h(8, 11, 4, "i")
    c.fill(0, 7, 21, 18, "L"); c.fill(5, 0, 16, 0, "W")
    c.h(1, 20, 8, "W"); c.v(1, 8, 17, "W"); c.fill(1, 16, 20, 17, "s")
    c.h(0, 3, 7, "K"); c.h(18, 21, 7, "K")
    c.fill(3, 7, 18, 10, "K"); c.fill(4, 6, 17, 8, "W")   # the platen's opening
    c.h(5, 16, 7, "L")
    c.fill(22, 9, 22, 12, "D")                            # the platen knob
    c.fill(12, 12, 19, 14, "D"); c.fill(13, 13, 14, 13, "O"); c.px(16, 13, "W"); c.px(18, 13, "W")
    c.h(3, 8, 13, "K")                                    # its name plate
    c.fill(2, 19, 4, 19, "D"); c.fill(17, 19, 19, 19, "D")
    return c.p


def trash():
    c = Ic()
    for y in range(4, 21):
        k = (y - 4) // 6
        for x in range(4 + k, 19 - k):
            c.px(x, y, "W" if x < 7 + k else ("s" if x > 14 - k else "L"))
    for i, x in enumerate((8, 11, 14)):                   # the slots in its side
        c.v(x, 8, 17, "K")
    c.fill(3, 1, 19, 4, "L"); c.h(4, 18, 1, "W"); c.fill(5, 2, 17, 3, "D")   # the rim, the inside
    for x in (3, 19):
        c.px(x, 1, None)
    c.h(3, 19, 5, "K"); c.h(3, 19, 4, "W")
    return c.p


def gear():
    c = Ic(); g = ic_gear()
    for y, r in enumerate(g):
        for x, v in enumerate(r):
            if v:
                c.px(x, y, {"D": "s"}.get(v, v))
    c.disc(11, 10, 4, "K"); c.disc(11, 10, 3, "a"); c.disc(11, 10, 1, "K")
    return c.p


def music():
    c = Ic()
    c.disc(11, 10, 9, "K"); c.disc(11, 10, 8, "D")
    c.disc(11, 10, 5, "K")
    c.disc(11, 10, 3, "a"); c.px(11, 10, "K")
    for a, b in ((5, 5), (6, 4), (7, 3), (6, 5), (17, 15), (16, 16), (15, 17), (16, 15)):
        c.px(a, b, "e")                                   # its shine
    return c.p


def speaker():
    c = Ic(); c.fill(2, 0, 15, 20, "D")
    c.h(3, 14, 1, "e"); c.v(3, 1, 19, "e")
    c.disc(9, 5, 2, "L"); c.disc(9, 5, 1, "K")            # tweeter, woofer
    c.disc(9, 13, 4, "L"); c.disc(9, 13, 3, "K"); c.disc(9, 13, 1, "W")
    c.fill(12, 18, 13, 18, "O")
    for k, x in enumerate((18, 21)):                      # the sound, black then lit
        for y in range(7 - k * 3, 14 + k * 3):
            c.px(x, y, "K"); c.px(x + 1, y, "W")
    return c.p


def tiger():
    c = Ic()
    for y, r in enumerate(ic_tora()):
        for x, v in enumerate(r):
            if v:
                c.px(x, y + 1, {"O": "a", "T": "K", "G": "W", "R": "K"}.get(v, v))
    for x0, y0, x1, y1 in ((10, 5, 11, 8), (7, 5, 7, 7), (14, 5, 14, 7),      # his stripes: the brow,
                           (2, 12, 4, 12), (17, 12, 19, 12), (3, 14, 5, 14), (16, 14, 18, 14)):   # the cheeks
        c.fill(x0, y0, x1, y1, "K")
    return c.p


ICONS = (("5 1/4\" disk", 0), ("3 1/2\" disk", 1), ("Hard disk", 2), ("Printer", printer),
         ("Trash", trash), ("Folder", folder), ("Letter", letter), ("Song", song),
         ("Font", font), ("TigerWRITE", write), ("Notepad", notepad), ("Calculator", calc),
         ("Tora", tiger), ("Settings", gear), ("Music", music), ("Say & Play", speaker))


NAMES = {name: n for n, (name, _) in enumerate(ICONS)}


def icon(n, colours):
    """24 x 21 rows of colour letters (None outside); n a name or a number"""
    n = NAMES.get(n, n)
    k = {16: 0, 4: 1, 2: 2}[colours]
    draw = ICONS[n][1]
    if isinstance(draw, int):
        return M.industrial(draw, k)
    g = [[MAP[c][k] if c else None for c in r] for r in draw()]
    o = M.outlined(g)
    if draw is speaker:                                   # no line round the sound
        o = [r[:16] + q[16:] for r, q in zip(o, g)]
    return o


def main():
    from PIL import Image, ImageDraw, ImageFont
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    s, cw, rh, cap = 6, 27, 23, 30
    try:
        f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    except OSError:
        f = ImageFont.load_default()
    bh = cap + 3 * rh * s
    im = Image.new("RGB", (8 * cw * s, 2 * bh), (20, 20, 22))
    d = ImageDraw.Draw(im)
    for b in range(2):
        for i in range(8):
            d.text((i * cw * s + 12, b * bh + 5), ICONS[b * 8 + i][0], font=f, fill=(243, 243, 239))
        for j, n in enumerate((16, 4, 2)):
            cell = [[M.DESK[j][(x + y) & 1] for x in range(8 * cw)] for y in range(rh)]
            for i in range(8):
                for y, r in enumerate(icon(b * 8 + i, n)):
                    for x, c in enumerate(r):
                        if c:
                            cell[y + 1][i * cw + 2 + x] = c
            for y, r in enumerate(cell):
                for x, c in enumerate(r):
                    px, py = x * s, b * bh + cap + (j * rh + y) * s
                    d.rectangle([px, py, px + s - 1, py + s - 1], fill=PAL[c])
    im.save(os.path.join(out, "icons-industrial.png"))


if __name__ == "__main__":
    main()
