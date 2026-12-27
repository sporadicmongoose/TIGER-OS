#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""icons_media.py - (2026-12-27) the three media (5 1/4" disk, 3 1/2" disk,
hard disk) from the real things' proportions, in six design styles to choose
from. Each is one drawing in parts; a style gives each part its colour at 16,
4 and 2 colours. No dither.

Usage: icons_media.py [OUTDIR]   (writes media-styles.png, enlarged)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from look_coco3 import Ic, PAL                            # noqa: E402

# parts: b body, e its lit edge, u its dark edge, m the magnetic disk, r the
# hub's ring, p label, a the label's band, t writing, s metal, w metal lit,
# d metal in shade, k a dark opening, c the spindle, x screws, n connector


def m525():
    c = Ic()
    c.fill(0, 0, 20, 20, "b"); c.h(0, 20, 0, "e"); c.v(0, 0, 20, "e")
    c.h(0, 20, 20, "u"); c.v(20, 1, 20, "u")
    c.fill(2, 2, 12, 6, "p"); c.fill(2, 2, 12, 3, "a"); c.h(3, 10, 5, "t")
    c.disc(10, 11, 3, "r"); c.disc(10, 11, 2, "m"); c.disc(10, 11, 1, "h")    # the open hub
    c.px(15, 9, "k")                                      # the index hole
    c.fill(9, 16, 11, 19, "m")                            # the head slot: the disk itself
    c.fill(19, 4, 20, 6, None)                            # the write-protect notch
    c.px(7, 20, None); c.px(13, 20, None)                 # the two notches at the foot
    return c.p


def m35():
    c = Ic()
    c.fill(1, 0, 20, 20, "b"); c.h(1, 20, 0, "e"); c.v(1, 0, 20, "e")
    c.h(1, 20, 20, "u"); c.v(20, 1, 20, "u")
    c.px(20, 0, None); c.px(19, 0, None); c.px(20, 1, None)   # the clipped corner
    c.fill(6, 0, 17, 6, "u")                              # the shutter's track
    c.fill(6, 0, 15, 6, "s"); c.v(6, 0, 6, "w"); c.v(15, 0, 6, "d")
    c.fill(11, 1, 13, 5, "k")                             # its window
    c.px(3, 2, "p")                                       # the arrow
    c.fill(4, 9, 17, 20, "p"); c.fill(4, 9, 17, 11, "a")
    c.h(6, 15, 14, "t"); c.h(6, 15, 16, "t"); c.h(6, 11, 18, "t")
    c.fill(2, 18, 2, 19, None); c.fill(19, 18, 19, 19, None)  # the holes at the foot
    return c.p


def mhd():
    c = Ic()
    c.fill(3, 0, 18, 20, "s"); c.h(3, 18, 0, "w"); c.v(3, 0, 20, "w")
    c.v(18, 1, 20, "d"); c.h(3, 18, 18, "d")
    c.disc(10, 7, 6, "d"); c.disc(10, 7, 5, "w")          # the platter
    c.disc(10, 7, 2, "s"); c.disc(10, 7, 1, "c")          # the spindle
    c.fill(13, 13, 16, 16, "k"); c.px(14, 14, "w")        # the arm's pivot
    c.line(13, 13, 10, 10, "k"); c.line(14, 13, 11, 10, "k")
    for x, y in ((4, 1), (17, 1), (4, 17), (17, 17)):
        c.px(x, y, "x")
    c.fill(5, 14, 10, 16, "p"); c.h(5, 10, 14, "a")       # its label
    c.fill(5, 19, 16, 20, "n")                            # the connector
    for x in range(6, 16, 2):
        c.px(x, 20, "w")
    return c.p


MEDIA = (m525, m35, mhd)


def paint(g, table, k):
    """the parts coloured; the open hub shows the desk (a plain tone of it
    where the desk is woven)"""
    hub = {"h": (None, "L", "K")}
    return [[None if c is None else (table.get(c) or hub[c])[k] for c in r] for r in g]


def outlined(g, line="K"):
    """a line round the outside, and round every opening"""
    o = [[None] * 24 for _ in range(21)]
    for y in range(21):
        for x in range(24):
            if g[y][x] is not None:
                o[y][x] = g[y][x]
                for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if not (0 <= x + i < 24 and 0 <= y + j < 21) or g[y + j][x + i] is None:
                        o[y][x] = line
    return o


def T(**kw):
    """a style's table: part = 'three colours', 16, 4, 2"""
    return kw


# 1 industrial design: the product, lit from the top left
IND = T(b="DKK", e="LLW", u="KKK", m="TOW", r="LLW", p="WWW", a="OOK", t="DKK", s="LLW", w="WWW",
        d="DKK", k="KKK", c="DKK", x="DKK", n="KKK")
IND35 = dict(IND, b="NKK", e="BLW", t="DKK", s="LLW")
# 2 technical drawing: lines on paper, the parts' edges only
# 3 Swiss graphic design: flat black shapes, one accent, no outlines
SWI = T(b="KKK", e="KKK", u="KKK", m="OOW", r="KKK", p="WWW", a="WWW", t="WWW", s="WWW", w="WWW",
        d="WWW", k="KKK", c="KKK", x="KKK", n="KKK")
SWIHD = dict(SWI, s="KKK", d="KKK", w="WWW", k="OOK", x="KKK", p="KKK", a="KKK", c="KKK")
# 4 architecture: a solid seen at an angle (made from the industrial one)
AXO = dict(IND, h=(None, "L", "W"), b="LLW", e="WWW",
           u="LLW", r="WWW", m="TKK", a="OOK", t="DKK", n="DKK")
AXO35 = dict(AXO, s="DKK", w="DKK", d="DKK", k="WWW")
AXOHD = dict(AXO, d="DKK", s="LLW")
# 6 packaging: the maker's colours, the label's bands
PAK = dict(IND, b="KKK", e="KKK", m="TOW", r="WWW", t="KKK")


def industrial(n, k):
    return outlined(paint(MEDIA[n](), (IND, IND35, IND)[n], k))


def technical(n, k):
    g = MEDIA[n]()
    same = {"e": "b", "u": "b", "a": "p", "t": "p", "w": "s", "d": "s", "x": "s", "r": "b"}
    q = [[same.get(c, c) for c in r] for r in g]
    if n == 2:                                            # keep the platter's edge
        for y in range(21):
            for x in range(24):
                if (x - 10) ** 2 + (y - 7) ** 2 <= 42 and g[y][x] in "wdsc":
                    q[y][x] = "plat"
    ink, paper, mark = ("N", "K", "K")[k], "W", ("O", "O", "K")[k]
    o = [[None] * 24 for _ in range(21)]
    for y in range(21):
        for x in range(24):
            if q[y][x] is None:
                continue
            v = paper
            for i, j in ((1, 0), (0, 1)):
                z = q[y + j][x + i] if x + i < 24 and y + j < 21 else None
                if z != q[y][x]:
                    v = ink
            for i, j in ((-1, 0), (0, -1)):
                if x + i < 0 or y + j < 0 or q[y + j][x + i] is None:
                    v = ink
            if q[y][x] == "k":
                v = ink
            o[y][x] = v
    cx, cy = ((10, 11), (10, 14), (10, 7))[n]             # the centre lines
    for d in ((4, 5, 7, 8) if n == 0 else (0,)):
        for x, y in ((cx - d, cy), (cx + d, cy)):
            if o[y][x] == "W":
                o[y][x] = mark
    if n == 2:
        for d in (0, 2, 4):
            for x, y in ((cx - d, cy), (cx + d, cy), (cx, cy - d)):
                o[y][x] = mark
    if n == 1:
        for x in range(5, 17, 2):
            o[15][x] = mark
        for y in (12, 14, 16, 18):
            o[y][10] = mark
    return o


def swiss(n, k):
    g = MEDIA[n]()
    if n == 2:
        g = [["b" if c == "w" and (x == 3 or y == 0) else c for x, c in enumerate(r)] for y, r in enumerate(g)]
    return paint(g, (SWI, dict(SWI, a="OOW"), SWIHD)[n], k)


def solid(n, k):
    """the medium as a slab: its face, then its thickness down and right"""
    face = outlined(paint(MEDIA[n](), (AXO, AXO35, AXOHD)[n], k))
    depth = (1, 2, 4)[n]
    left, drop = ((0, (14,)), (1, (13, 15)), (3, (15, 16, 17, 18)))[n]   # rows given up to the depth
    small = [r[left:] for y, r in enumerate(face) if y not in drop]
    o = [[None] * 24 for _ in range(21)]
    for s in range(depth, 0, -1):
        for y, r in enumerate(small):
            for x, c in enumerate(r):
                if c is not None and x + s < 24 and y + s < 21:
                    o[y + s][x + s] = "K" if s == depth else ("D", "K", "K")[k]
    for y, r in enumerate(small):
        for x, c in enumerate(r):
            if c is not None:
                o[y][x] = c
    return o


def sign(n, k):
    """a sign: one white figure on a solid plate, as little as will do"""
    c = Ic()
    for y in range(21):
        for x in range(22):
            dx, dy = min(x, 21 - x), min(y, 20 - y)
            if dx + dy >= 2:
                c.px(x, y, ("N", "K", "K")[k])
    p = c.p[10][10]
    if n == 0:
        c.fill(4, 3, 17, 16, "W"); c.disc(10, 9, 2, p); c.fill(10, 13, 11, 15, p); c.fill(16, 5, 17, 6, p)
        c.fill(4, 17, 17, 17, "W")
    elif n == 1:
        c.fill(4, 3, 17, 17, "W"); c.px(17, 3, p)
        c.fill(7, 3, 14, 7, p); c.fill(8, 3, 11, 6, "W")
        c.fill(6, 11, 15, 17, p); c.fill(7, 12, 14, 17, "W")
    else:
        c.fill(5, 2, 16, 18, "W"); c.disc(10, 8, 4, p); c.disc(10, 8, 1, "W")
        c.line(14, 15, 11, 11, p); c.line(15, 15, 12, 11, p); c.fill(13, 14, 15, 16, p)
    return c.p


def packaging(n, k):
    g = MEDIA[n]()
    bands = (("R", "O", "Y"), ("O", "O", "L"), ("K", "W", "K"))[k]
    c = Ic(); c.p = paint(g, PAK if n < 2 else IND, k)
    if n == 0:
        c.fill(2, 2, 17, 7, "W")
        for j, b in enumerate(bands):
            c.h(2, 17, 3 + j, b)
        c.px(17, 4, "W"); c.fill(18, 2, 18, 7, "K")
    elif n == 1:
        c.p = paint(g, dict(IND35, b=("B", "L", "W")[k] * 3, e=("S", "W", "W")[k] * 3,
                            u=("N", "K", "K")[k] * 3, a="WWW"), k)
        for j, b in enumerate(bands):
            c.h(4, 17, 10 + j, b)
        c.h(4, 17, 14, "W")
    else:
        c.fill(4, 3, 17, 13, "W")                         # a drive with its cover on
        c.fill(4, 14, 17, 17, ("L", "L", "W")[k])
        for j, b in enumerate(bands):
            c.h(4, 17, 4 + j, b)
        c.h(6, 14, 9, "K"); c.h(6, 14, 11, "K"); c.h(6, 10, 13, "K")
        c.h(4, 17, 14, "K")
        for x in (5, 16):
            c.px(x, 16, "K")
    return outlined(c.p)


STYLES = (("1  Industrial design", industrial), ("2  Technical drawing", technical),
          ("3  Swiss graphic design", swiss), ("4  Architecture (solid)", solid),
          ("5  Signs", sign), ("6  Packaging", packaging))
DESK = ("QQ", "WL", "WK")


def main():
    from PIL import Image, ImageDraw, ImageFont
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    s, cw, rh, cap = 6, 26, 23, 34
    try:
        f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    except OSError:
        f = ImageFont.load_default()
    bw = 3 * cw * s
    im = Image.new("RGB", (3 * bw + 24, 6 * (rh * s + cap)), (20, 20, 22))
    d = ImageDraw.Draw(im)
    for j, (name, draw) in enumerate(STYLES):
        oy = j * (rh * s + cap)
        d.text((8, oy + 5), name, font=f, fill=(243, 243, 239))
        for k in range(3):
            ox = k * (bw + 12)
            cell = [[DESK[k][(x + y) & 1] for x in range(3 * cw)] for y in range(rh)]
            for n in range(3):
                for y, r in enumerate(draw(n, k)):
                    for x, c in enumerate(r):
                        if c:
                            cell[y + 1][n * cw + 2 + x] = c
            for y, r in enumerate(cell):
                for x, c in enumerate(r):
                    px, py = ox + x * s, oy + cap + y * s
                    d.rectangle([px, py, px + s - 1, py + s - 1], fill=PAL[c])
    im.save(os.path.join(out, "media-styles.png"))


if __name__ == "__main__":
    main()
