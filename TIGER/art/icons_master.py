#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""icons_master.py - (2026-12-27) the industrial icons drawn once at the most
detail TIGER can have: 48 x 21 dots, 16 colours, for the master screen of
640 x 225 x 16 (art/master.py). No Color Computer has that screen; the real
ones are scaled down from it, never up.
Shapes are in places (24 x 21), each place 2 dots across, so curves and slants
move by half places. Parts and their colours at 16, 4 and 2: icons_industrial.MAP.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from icons_industrial import MAP                          # noqa: E402
from tiger_gime import F320, F640                               # noqa: E402


class M:
    def __init__(s):
        s.p = [[None] * 48 for _ in range(21)]
        s.glyphs = []                                     # letters: never scaled, each size has its own

    def each(s, f, c):
        for j in range(21):
            for i in range(48):
                if f((i + .5) / 2, j + .5):
                    s.p[j][i] = c

    def rect(s, x0, y0, x1, y1, c):
        s.each(lambda x, y: x0 <= x < x1 and y0 <= y < y1, c)

    def rrect(s, x0, y0, x1, y1, r, c):
        def f(x, y):
            dx, dy = max(x0 + r - x, x - x1 + r, 0), max(y0 + r - y, y - y1 + r, 0)
            return x0 <= x < x1 and y0 <= y < y1 and dx * dx + dy * dy <= r * r
        s.each(f, c)

    def ell(s, cx, cy, rx, ry, c):
        s.each(lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1, c)

    def poly(s, pts, c):
        def f(x, y):
            n = False
            for (a, b), (d, e) in zip(pts, pts[1:] + pts[:1]):
                if (b > y) != (e > y) and x < (d - a) * (y - b) / (e - b) + a:
                    n = not n
            return n
        s.each(f, c)

    def seg(s, x0, y0, x1, y1, w, c):
        def f(x, y):
            dx, dy = x1 - x0, y1 - y0
            t = max(0, min(1, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
            return math.hypot(x - x0 - t * dx, y - y0 - t * dy) <= w / 2
        s.each(f, c)

    def dots(s, i, j, rows, c):
        for y, r in enumerate(rows):
            for x, b in enumerate(r):
                if b == "#" and 0 <= i + x < 48 and 0 <= j + y < 21:
                    s.p[j + y][i + x] = c


    def glyph(s, x, y, ch, c, top=0):
        """a letter, x and y in places: from the 640 font here, the 320 one at 24 across"""
        s.glyphs.append((x, y, ch, c, top))


def page(c):
    c.poly([(5, 0), (16, 0), (21, 5), (21, 21), (5, 21)], "W")
    c.rect(20, 6, 21, 21, "L"); c.rect(6, 20, 21, 21, "L")
    c.poly([(16, 0), (21, 5), (16, 5)], "L")
    c.rect(15, 0, 16, 5, "K"); c.rect(15, 5, 21, 6, "K")


def lines(c, ys, x0=7, x1=18, t="i"):
    for y in ys:
        c.rect(x0, y, x1, y + 1, t)


def badge(c, body, ch):
    c.rrect(0, 10, 11, 21, 1, "K"); c.rect(1, 11, 10, 20, body)
    c.glyph(5.5 - (len(F640[ord(ch)][0]) - 2) / 4, 12, ch, "W")


def letter(c):
    page(c); c.rect(7, 3, 13, 5, "a"); lines(c, (8, 10, 12, 14, 16)); badge(c, "O", "W")


def font(c):
    page(c)
    c.glyph(6.5, 2, "A", "K"); c.glyph(12, 6, "a", "K", 2)
    lines(c, (13, 15), 12); lines(c, (17,), 12, 16); badge(c, "D", "F")


def song(c):
    page(c); lines(c, (8, 10, 12, 14), t="g")
    c.ell(12.8, 14, 1.5, 1.2, "K"); c.ell(16.8, 13, 1.5, 1.2, "K")
    c.rect(13.5, 7, 14.5, 14, "K"); c.rect(17.5, 7, 18.5, 13, "K"); c.rect(13.5, 7, 18.5, 9, "K")
    badge(c, "N", "M")


def write(c):
    page(c); c.rect(7, 3, 13, 5, "a"); lines(c, (8, 10, 12, 14, 16))
    c.seg(18.5, 6, 7.5, 16.5, 4.2, "K"); c.seg(18.5, 6, 8, 16, 2.4, "q"); c.seg(18, 5.6, 8, 15.2, .9, "e")
    c.seg(9.6, 14.6, 8.4, 15.8, 2.4, "O")                 # its band
    c.poly([(5.5, 16), (8.5, 18.6), (2, 21)], "K"); c.poly([(6, 17), (7.5, 18.2), (4, 19.8)], "W")


def notepad(c):
    c.rect(2, 2, 20, 21, "W"); c.rect(2, 2, 20, 6, "D"); c.rect(2, 2, 20, 3, "e")
    for x in range(4, 19, 3):
        c.rrect(x - .5, 0, x + 1.5, 5, 1, "K"); c.rect(x, 1, x + 1, 4, "W")
    lines(c, (8, 10, 12, 14, 16), 4, 18, "g"); c.rect(6, 6, 7, 19, "O")
    c.rect(2, 19, 20, 20, "s"); c.rect(19, 6, 20, 19, "L")


def calc(c):
    c.rrect(3, 0, 19, 21, 1.4, "D"); c.rect(4, 1, 18, 2, "e"); c.rect(4, 2, 4.5, 20, "e")
    c.rect(5.5, 2, 17, 8, "L")
    c.dots(22, 3, ["..##..####..", "####....##..", "..##..####..", "..##....##..", "..##..####.."], "K")
    for j in range(4):
        for i in range(4):
            c.rrect(5.5 + i * 3, 9 + j * 3, 8 + i * 3, 11 + j * 3, .4, "a" if i == 3 else "W")


def folder(c):
    c.poly([(1, 3), (2, 2), (8.5, 2), (10.5, 5), (1, 5)], "a"); c.rect(2, 3, 8.5, 4, "y")
    c.rect(1, 4, 22, 20, "z"); c.rect(3, 4, 20, 10, "W"); c.rect(3, 4, 20, 5, "K"); lines(c, (6,), 5, 16)
    c.rrect(1, 8, 22, 20, 1, "a"); c.rect(1, 8, 22, 9, "K"); c.rect(1.5, 9, 21.5, 10, "y"); c.rect(1.5, 9, 2.5, 18, "y")
    c.rect(2, 19, 21, 20, "z"); c.rect(21, 11, 22, 19, "z")


def printer(c):
    c.rect(4, 0, 18, 10, "W")
    for y in range(1, 7, 2):
        c.rect(4.5, y, 5, y + 1, "i"); c.rect(17, y, 17.5, y + 1, "i")
    c.rect(8, 2, 14, 3, "i"); c.rect(8, 4, 12, 5, "i")
    c.poly([(1.5, 7), (20.5, 7), (22, 10), (22, 18), (21, 19), (1, 19), (0, 18), (0, 10)], "L")
    c.rect(1, 8, 21, 9, "W"); c.rect(.5, 9, 1.5, 17, "W"); c.rect(.5, 17, 21.5, 19, "s")
    c.rrect(3, 7, 19, 11, 1, "K"); c.rect(4, 5, 18, 9, "W"); c.rect(5, 8, 17, 9, "L")
    c.rect(22, 9.6, 23.5, 13, "D")
    c.rrect(12, 12, 20, 15, .8, "D"); c.rect(13, 13, 14.5, 14, "O"); c.ell(16.2, 13.5, .6, .6, "W"); c.ell(18.2, 13.5, .6, .6, "W")
    c.rect(3, 13, 9, 14, "K")
    c.rect(2, 19, 5, 20, "D"); c.rect(17, 19, 20, 20, "D")


def trash(c):
    c.poly([(4, 4), (19, 4), (17, 21), (6, 21)], "L")
    c.poly([(4, 4), (7, 4), (8.4, 21), (6, 21)], "W"); c.poly([(16, 4), (19, 4), (17, 21), (14.8, 21)], "s")
    for x, k in ((8.2, .1), (11, 0), (13.8, -.1)):
        c.poly([(x, 8), (x + 1, 8), (x + 1 + k * 5, 18), (x + k * 5, 18)], "K")
    c.rrect(3, 1, 20, 6, 1.6, "K"); c.rrect(3, 1, 20, 5, 1.6, "L"); c.rect(4.5, 1, 18.5, 2, "W")
    c.rrect(5, 2, 18, 4, .8, "D"); c.rect(3.5, 4, 19.5, 5, "W")


def gear(c):
    def tone(x, y):
        return "W" if (x - 11.5) + (y - 10.5) < -4 else "s" if (x - 11.5) + (y - 10.5) > 5 else "L"
    for j in range(21):
        for i in range(48):
            x, y = (i + .5) / 2, j + .5
            r, a = math.hypot(x - 11.5, y - 10.5), math.atan2(y - 10.5, x - 11.5)
            q = math.cos(a * 8)
            if r <= 6.9 + 2.5 * max(0, min(1, (q + .15) * 3)):
                c.p[j][i] = tone(x, y)
    c.ell(11.5, 10.5, 4.6, 4.6, "K"); c.ell(11.5, 10.5, 3.6, 3.6, "a"); c.ell(11.5, 10.5, 1.5, 1.5, "K")


def music(c):
    c.ell(11.5, 10.5, 9.5, 9.5, "D")
    for a in (205, 25):                                   # its shine
        p = [(11.5 + 8.6 * math.cos(math.radians(a + d)), 10.5 + 8.6 * math.sin(math.radians(a + d))) for d in (0, 34)]
        c.poly([(11.5, 10.5)] + p, "e")
    c.each(lambda x, y: abs(math.hypot(x - 11.5, y - 10.5) - 7.2) < .3, "K")
    c.ell(11.5, 10.5, 4.6, 4.6, "K"); c.ell(11.5, 10.5, 3.6, 3.6, "a"); c.ell(11.5, 10.5, .8, .8, "K")


def speaker(c):
    c.rrect(2, 0, 16, 21, 1, "D"); c.rect(3, 1, 15, 2, "e"); c.rect(3, 2, 3.5, 20, "e")
    c.ell(9.25, 5.5, 2.6, 2.6, "L"); c.ell(9.25, 5.5, 1.6, 1.6, "K")
    c.ell(9.25, 13.5, 4.6, 4.6, "L"); c.ell(9.25, 13.5, 3.6, 3.6, "K"); c.ell(9.25, 13.5, 1.6, 1.6, "W")
    c.rect(12, 18.5, 14.5, 19.5, "O")


def sound(c):
    """its sound: no line round it"""
    for r, d in ((4, 24), (6.6, 34)):
        c.each(lambda x, y: x > 17 and abs(math.hypot(x - 13.8, y - 10.5) - r - .8) < .5
               and abs(math.degrees(math.atan2(y - 10.5, x - 13.8))) < d + 14, "K")


def tiger(c):
    for d in (-1, 1):                                     # ears
        X = lambda v: 11.25 + d * v                       # noqa: E731
        c.poly([(X(9.4), 9), (X(8.8), 1.6), (X(7.6), 1), (X(3.4), 4.4), (X(4), 9)], "a")
        c.poly([(X(8), 6.6), (X(7.8), 3.2), (X(5.4), 5)], "W")
    c.ell(11.25, 11.4, 9.6, 8, "a")
    c.ell(8.7, 15.6, 3.2, 2.9, "W"); c.ell(13.8, 15.6, 3.2, 2.9, "W"); c.ell(11.25, 17.4, 3, 2, "W")
    for d in (-1, 1):
        X = lambda v: 11.25 + d * v                       # noqa: E731
        c.poly([(X(2.8), 3), (X(4), 3.6), (X(3), 7.6)], "K")       # brow stripes
        for y, w in ((11.2, 3), (13.6, 2.6), (15.8, 1.8)):         # cheeks
            e = 9.6 * math.sqrt(1 - ((y - 11.4) / 8) ** 2)             # from the edge of his face
            c.poly([(X(e), y - .7), (X(e), y + .8), (X(e - w), y + .3)], "K")
        c.ell(X(4.3), 10.6, 1.9, 1.4, "K"); c.ell(X(4.5), 10.4, .8, .7, "W")
    c.poly([(10.5, 3), (12, 3), (11.6, 8), (10.9, 8)], "K")
    c.poly([(9.8, 13), (12.7, 13), (11.6, 15), (10.9, 15)], "K")
    c.seg(11.25, 15, 9.7, 17, .7, "K"); c.seg(11.25, 15, 12.8, 17, .7, "K")


def disk5(c):
    c.poly([(1, 1), (20, 1), (20, 4), (18.5, 4), (18.5, 7), (20, 7), (20, 20), (1, 20)], "D")
    c.rect(1, 1, 20, 2, "e"); c.rect(1, 2, 1.5, 20, "e")
    c.rect(3, 3, 14, 8, "W"); c.rect(3, 3, 14, 5, "a"); lines(c, (6,), 4, 12)
    c.ell(10.5, 11.5, 3.6, 3.2, "L"); c.ell(10.5, 11.5, 2.4, 2.1, "K"); c.ell(10.5, 11.5, 1.8, 1.5, "Q")
    c.rrect(9.4, 15, 11.6, 20, 1, "z")


def disk35(c):
    c.poly([(1, 1), (19, 1), (20.5, 2.6), (20.5, 20), (1, 20)], "N")
    c.rect(6, 1, 16, 7, "L"); c.rect(6, 1, 16, 2, "W"); c.rect(15, 2, 16, 7, "s"); c.rect(12, 2, 14, 6, "D")
    c.rect(3.5, 10, 18, 20, "W"); c.rect(3.5, 10, 18, 13, "a"); lines(c, (15, 17), 5.5, 16)
    c.rect(2, 2, 3, 3, "K"); c.rect(18.5, 17, 19.5, 18, "W")


def hard(c):
    c.rrect(3, 0, 19, 21, 1, "s"); c.rect(3.5, 1, 18, 2, "L"); c.rect(3.5, 2, 4.5, 20, "L")
    c.ell(11, 7.8, 6.6, 6.6, "K"); c.ell(11, 7.8, 6, 5.9, "W")
    c.poly([(11, 7.8), (16, 4.4), (16.8, 7.8), (16, 10.4)], "L"); c.poly([(11, 7.8), (6, 5), (5.2, 7.8), (6, 10.6)], "L")
    c.ell(11, 7.8, 2.3, 2.3, "D"); c.ell(11, 7.8, .9, .9, "W")
    c.seg(16, 15.4, 12.6, 10, 1.1, "K"); c.rrect(14, 13.6, 18, 17.6, 1, "K"); c.ell(16, 15.6, .8, .8, "L")
    c.rect(5, 16, 12.5, 19, "W"); c.rect(5, 16, 12.5, 17, "a"); lines(c, (18,), 6, 11)


DRAW = {"5 1/4\" disk": disk5, "3 1/2\" disk": disk35, "Hard disk": hard, "Printer": printer, "Trash": trash,
        "Folder": folder, "Letter": letter, "Song": song, "Font": font, "TigerWRITE": write,
        "Notepad": notepad, "Calculator": calc, "Tora": tiger, "Settings": gear, "Music": music,
        "Say & Play": speaker}
PARTS = dict(MAP, Q=("Q", "L", "W"))


def master(name, colours=16, small=False):
    """48 x 21 letters; its outline is 2 dots at the sides, 1 row above and below"""
    c = M(); DRAW[name](c)
    for x, y, ch, t, top in c.glyphs:
        if not small:
            c.dots(round(x * 2), y, F640[ord(ch)][top:7], t)
    p = c.p
    o = [r[:] for r in p]
    for j in range(21):
        for i in range(48):
            if p[j][i] is None:
                for a, b in ((-1, 0), (-2, 0), (1, 0), (2, 0), (0, -1), (0, 1), (-1, 1), (1, 1), (-1, -1), (1, -1)):
                    if 0 <= i + a < 48 and 0 <= j + b < 21 and p[j + b][i + a] is not None:
                        o[j][i] = "K"
    for j in range(21):                                   # and where it meets the edge of its box
        for i in range(48):
            if o[j][i] and (j in (0, 20) or i in (0, 1, 46, 47)):
                o[j][i] = "K"
    if name == "Say & Play":
        c.p = o; sound(c)
    k = (16, 4, 2).index(colours)
    return [[PARTS[v][k] if v else None for v in r] for r in o]


GREY = {"K": 0, "D": 85, "L": 170, "W": 255}


def half(rows, greys="KDLW"):
    """a master scaled down to 24 across: two dots into one. Greys blend, which
    keeps curves smooth; a line wins over a colour"""
    out = []
    for r in rows:
        q = []
        for a, b in zip(r[::2], r[1::2]):
            if a == b or b is None:
                q.append(a)
            elif a is None:
                q.append(b)
            elif a in GREY and b in GREY:
                m = (GREY[a] + GREY[b]) / 2
                q.append(min(greys, key=lambda c: (abs(GREY[c] - m), GREY[c])))
            else:
                q.append("K" if "K" in (a, b) else a if a not in GREY else b)
        out.append(q)
    return out


def icon(name, colours):
    """24 x 21, scaled down from the master; its letters from the 320 font"""
    o = half(master(name, colours, True), "KDLW" if colours == 16 else "KLW")
    c = M(); DRAW[name](c)
    for x, y, ch, t, top in c.glyphs:
        g = F320[ord(ch)][top:7]
        x = round(x + (len(F640[ord(ch)][0]) - 2) / 4 - (len(g[0]) - 1) / 2)
        for j, r in enumerate(g):
            for i, b in enumerate(r):
                if b == "#":
                    o[y + j][x + i] = PARTS[t][(16, 4, 2).index(colours)]
    return o


def main():
    """a sheet: the master, scaled down to 24 across, and the 24-dot drawing by hand"""
    from PIL import Image
    from icons_industrial import icon as hand
    from look_coco3 import PAL
    im = Image.new("RGB", (8 * 156, 6 * 138), PAL["L"])
    for n, name in enumerate(DRAW):
        m = master(name)
        for k, (g, w) in enumerate(((m, 3), (icon(name, 16), 6), (hand(name, 16), 6))):
            for y, r in enumerate(g):
                for x, c in enumerate(r):
                    if c:
                        im.paste(PAL[c], (n % 8 * 156 + 6 + x * w, (n // 8 * 3 + k) * 138 + 6 + y * 6,
                                          n % 8 * 156 + 6 + x * w + w, (n // 8 * 3 + k) * 138 + 12 + y * 6))
    im.save(sys.argv[1])


if __name__ == "__main__":
    main()
