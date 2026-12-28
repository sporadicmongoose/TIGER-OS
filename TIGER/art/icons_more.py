#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""icons_more.py - (2026-12-28) more programs in the industrial style, each a real
object: TigerBASIC a manual, Solitaire cards, Chess a knight, Commander a filing
cabinet, Minesweeper a sea mine, TigerPAINT a tin and brush, TigerSHELL a
terminal, Disk Utilities a disk and screwdriver, Install TIGER a box.
Shapes as in icons_master.py (places, 24 x 21). One drawing gives:
  master(name, colours)   48 x 21, for 512 and 640 dots across
  icon(name, colours)     24 x 21; 2 colours is drawn on its own 24 dots, the
                          rest scaled down from the master
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import icons_master as IM                                 # noqa: E402
from tiger_faces import PEN320, PEN640                    # noqa: E402


class M24(IM.M):
    """the same shapes on 24 dots, for 2 colours"""
    small = True

    def __init__(s):
        super().__init__(); s.p = [[None] * 24 for _ in range(21)]

    def each(s, f, c):
        for j in range(21):
            for i in range(24):
                if f(i + .5, j + .5):
                    s.p[j][i] = c


IM.M.small = False


def basic(c):
    """a spiral manual: 10, as every program starts"""
    c.rrect(3, 0, 21, 21, 1, "O"); c.rect(19.5, 1, 21, 20, "z"); c.rect(5, 0, 19.5, 1, "y")
    c.rect(3, 0, 6, 21, "D")
    for y in range(2, 20, 3):
        c.rect(1, y, 5, y + 1, "W")
    c.rect(8, 3, 19, 12, "W")
    c.glyph(9 if not c.small else 9, 4, "1", "K"); c.glyph(13.5 if not c.small else 14, 4, "0", "K")
    k = "W" if c.small else "K"
    c.rect(8, 14, 19, 15, k); c.rect(8, 17, 15, 18, k)


def suit(c, x, y, r, col):
    c.poly([(x, y - r * 1.25), (x + r, y), (x, y + r * 1.25), (x - r, y)], col)


def cards(c):
    c.poly([(1, 4), (12, 0), (17, 14), (6, 18)], "K")
    c.poly([(2.3, 4.8), (11.4, 1.4), (15.6, 13.2), (6.6, 16.6)], "O" if not c.small else "W")
    if c.small:
        c.each(lambda x, y: c.p[int(y)][int(x)] == "W" and (int(x) + int(y)) % 3 == 0, "K")
    else:                                                 # the back: a white line inside its edge
        c.poly([(3.6, 5.8), (10.8, 3), (14.2, 12.6), (7.2, 15.2)], "W")
        c.poly([(4.8, 6.7), (10.2, 4.6), (12.9, 12), (7.8, 13.9)], "O")
    c.rrect(9, 4, 23, 21, 1, "K"); c.rrect(10, 5, 22, 20, .6, "W")
    c.glyph(11, 6, "A", "K")
    suit(c, 17.4, 14.6, 3.6, "O")


def knight(c):
    c.poly([(7, 5), (10, 2), (10.4, 0), (12.2, 1.8), (16, 3.4), (18.6, 7.4), (19, 15), (7.4, 15), (9.6, 11.6),
            (11.6, 9.4), (8.6, 10), (6, 11.6), (3.6, 10), (4, 8.4)], "D")
    c.poly([(12.4, 3), (15.4, 4.4), (17.4, 8), (17.8, 14), (16.4, 14), (15.8, 8.6), (14, 5.4)], "e")
    c.rect(8.6, 5, 10, 6, "W")
    c.rrect(6, 14, 20, 17, .6, "K"); c.rect(7, 15, 19, 16, "O")
    c.rrect(4, 17, 22, 21, .8, "D"); c.rect(5, 18, 21, 19, "e")


def cabinet(c):
    c.rect(2, 0, 22, 21, "L"); c.rect(2, 0, 22, 1, "W"); c.rect(21, 1, 22, 21, "s")
    for i, x in enumerate((3, 13)):
        for j in range(3):
            w = 8 if not c.small else 8
            y = 2 + j * 6
            on = (i, j) == (1, 1)
            c.rect(x, y, x + w, y + 6, "K")
            c.rect(x + 1, y + 1, x + w - 1, y + 5, "O" if on else "W")
            if on:
                c.rect(x + 1, y + 1, x + w - 1, y + 5, "a")
            c.rect(x + 2.5 if not c.small else x + 2, y + 2, x + w - 2.5 if not c.small else x + 6, y + 3, "K")


def mine(c):
    for x0, y0, x1, y1 in ((12, 0, 12, 21), (1, 10.5, 23, 10.5), (4, 3, 20, 18), (20, 3, 4, 18)):
        c.seg(x0, y0, x1, y1, 1.8, "K")
    c.ell(12, 10.5, 8, 7.8, "D")
    c.each(lambda x, y: ((x - 12) / 8) ** 2 + ((y - 10.5) / 7.8) ** 2 <= 1
           and ((x - 10.6) / 7.6) ** 2 + ((y - 9.2) / 7.4) ** 2 > 1, "K")
    c.ell(8.8, 7.4, 2.4, 1.9, "W")
    c.ell(14.6, 13, 1.7, 1.6, "O")


def paint(c):
    """a tin, its paint run over the edge, and a brush resting across it"""
    c.rect(2, 7, 18, 21, "L"); c.rect(3, 8, 5, 20, "W"); c.rect(16, 8, 18, 21, "s")
    c.rect(2, 18, 18, 19, "K")
    c.ell(10, 7, 8, 3.4, "K"); c.ell(10, 7, 6.6, 2.2, "a")
    k = "a"
    for x0, x1, y in ((5, 8, 14), (8, 10, 11.4), (10, 13, 16.4)):          # the runs
        c.rrect(x0 - 1, 8, x1 + 1, y + 1, 1, "K")
    for x0, x1, y in ((5, 8, 14), (8, 10, 11.4), (10, 13, 16.4)):
        c.rrect(x0, 7, x1, y, 1, k)
    c.seg(22, 1.2, 12, 6.4, 3, "K"); c.seg(22, 1.2, 15.4, 4.6, 1.3, "W" if c.small else "z")
    c.seg(14.6, 5, 12.4, 6.2, 1.6, "D")


def terminal(c):
    c.rrect(1, 0, 23, 16, 1.4, "L"); c.rect(2, 1, 22, 2, "W"); c.rect(21, 3, 22, 15, "s")
    c.rrect(3, 2, 20, 14, 1, "K")
    c.poly([(5, 4), (7, 4), (10, 7.5), (7, 11), (5, 11), (8, 7.5)], "W")
    c.rect(11, 10, 17, 12, "O" if not c.small else "W")
    c.rect(8, 16, 16, 18, "s"); c.rrect(4, 18, 20, 21, .6, "L"); c.rect(5, 19, 19, 20, "K" if c.small else "D")


def tools(c):
    IM.disk35(c)
    c.seg(22, 1.5, 9, 17.5, 4.2, "K")
    c.seg(22, 1.5, 17, 7.6, 3.2 if not c.small else 2.6, "O" if not c.small else "W")
    c.seg(16, 8.8, 9.4, 17, 1.4, "W")


def box(c):
    c.poly([(1, 10), (5, 6), (19, 6), (23, 10), (23, 11), (1, 11)], "z" if not c.small else "W")
    c.rect(5, 7, 19, 10, "K")
    c.rect(2, 10, 22, 21, "L"); c.rect(2, 10, 22, 11, "K"); c.rect(20, 11, 22, 21, "s")
    c.rect(10, 11, 14, 15, "W"); c.rect(10, 15, 14, 16, "K")
    c.rect(4, 17, 9, 18, "i")
    c.poly([(9, 0), (15, 0), (15, 4), (19, 4), (12, 10), (5, 4), (9, 4)], "K")
    c.poly([(10.2, 0), (13.8, 0), (13.8, 5), (16.4, 5), (12, 8.8), (7.6, 5), (10.2, 5)], "O" if not c.small else "W")


DRAW = {"TigerBASIC": basic, "Solitaire": cards, "Chess": knight, "Commander": cabinet, "Minesweeper": mine,
        "TigerPAINT": paint, "TigerSHELL": terminal, "Disk Utilities": tools, "Install TIGER": box}
NONE = ("Solitaire", "Minesweeper")                       # they carry their own line


def stamp(o, g, x, y, c, k):
    for j, r in enumerate(g):
        for i, b in enumerate(r):
            if b == "#" and 0 <= x + i < len(o[0]) and 0 <= y + j < 21:
                o[y + j][x + i] = IM.PARTS[c][k]


def master(name, colours=16, letters=True):
    c = IM.M(); DRAW[name](c)
    p, o = c.p, [r[:] for r in c.p]
    for j in range(21):
        for i in range(48):
            if p[j][i] is None and any(0 <= i + a < 48 and 0 <= j + b < 21 and p[j + b][i + a] is not None
                                       for a, b in ((-1, 0), (-2, 0), (1, 0), (2, 0), (0, -1), (0, 1))):
                o[j][i] = "K"
            elif p[j][i] is not None and (j in (0, 20) or i in (0, 1, 46, 47)):
                o[j][i] = "K"
    k = (16, 4, 2).index(colours)
    o = [[IM.PARTS[v][k] if v else None for v in r] for r in o]
    if letters:
        for x, y, ch, t, top in c.glyphs:
            stamp(o, PEN640[ord(ch)][top:7], round(x * 2), y, t, k)
    return o


def icon(name, colours):
    if colours > 2:
        o = IM.half(master(name, colours, False), "KDLW" if colours == 16 else "KLW")
        c = IM.M(); DRAW[name](c); k = (16, 4).index(colours)
    else:
        c = M24(); DRAW[name](c); k = 2
        o = [r[:] for r in c.p]
        for j in range(21):
            for i in range(24):
                if c.p[j][i] is None and any(0 <= i + a < 24 and 0 <= j + b < 21 and c.p[j + b][i + a] is not None
                                             for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                    o[j][i] = "K"
                elif c.p[j][i] is not None and (j in (0, 20) or i in (0, 23)):
                    o[j][i] = "K"
        o = [[IM.PARTS[v][2] if v else None for v in r] for r in o]
    for x, y, ch, t, top in c.glyphs:
        stamp(o, PEN320[ord(ch)][top:7], round(x + .01), y, t, k)
    return o


def main():
    """a sheet: the master in 16 and 4 colours, then 24 across in 16 and in 2"""
    from PIL import Image, ImageDraw
    from look_coco3 import PAL
    im = Image.new("RGB", (len(DRAW) * 156, 4 * 134 + 16), PAL["L"]); d = ImageDraw.Draw(im)
    for n, name in enumerate(DRAW):
        d.text((n * 156 + 6, 1), name, fill=(0, 0, 0))
        for k, (g, w) in enumerate(((master(name), 3), (master(name, 4), 3), (icon(name, 16), 6), (icon(name, 2), 6))):
            for y, r in enumerate(g):
                for x, c in enumerate(r):
                    if c:
                        im.paste(PAL[c], (n * 156 + 6 + x * w, k * 134 + 18 + y * 6,
                                          n * 156 + 6 + x * w + w, k * 134 + 24 + y * 6))
    im.save(sys.argv[1])


if __name__ == "__main__":
    main()
