#!/usr/bin/env python3
"""TIGER's own look on the CoCo 3 (mock-ups, 2026-11-13; the user: "more
screens both 320x225 and 640x225 (along with the 4/16 color sprites. Use the
default RGB colors from the color computer"). The design is the 256 x 192
second draft (art/look_mock.py): rounded shapes, solid and dither in equal
parts, the tiger stripes; here in colour.

The colours are the CoCo 3's RGB defaults (BASIC's PALETTE RGB): green $12,
yellow $36, blue $09, red $24, buff $3F, cyan $1B, magenta $2D, orange $26,
black $00. A palette byte is R1 G1 B1 R0 G0 B0: each gun 0-3.
  320 x 225, 16 colours: all of them.
  640 x 225, 4 colours: buff, black, orange, blue. Its pixels are half as
  wide, so lines up and down are 2 dots wide, icons are drawn twice as wide,
  and the text keeps the font's own dots (80-column text: more fits).
Writes docs/look/coco3-*.png (shown at the screen's shape). Not shipped."""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "docs", "look")


def rgb(code):
    r = ((code >> 5) & 1) * 2 + ((code >> 2) & 1)
    g = ((code >> 4) & 1) * 2 + ((code >> 1) & 1)
    b = ((code >> 3) & 1) * 2 + (code & 1)
    return (r * 85, g * 85, b * 85)


# 0.2 (the user, 2026-11-13: "the color computer has 16 colors not just 9"):
# BASIC's RGB defaults give 9 different colours (registers 8-15 repeat
# 0-7's), so TIGER sets its own 16 from the 64: 8 of them (teal for the
# bright cyan), plus two greys, navy, brown, dark green, purple and sky blue.
# The 640 screen's 4: black, buff, light grey, orange.
CODES = {"K": 0x00, "W": 0x3F, "O": 0x26, "R": 0x24, "Y": 0x36, "G": 0x12, "Q": 0x18, "B": 0x09,
         "M": 0x2D, "D": 0x07, "L": 0x38, "N": 0x01, "T": 0x22, "E": 0x02, "P": 0x28, "S": 0x1D}
PAL = {k: rgb(v) for k, v in CODES.items()}


def load_font(p):
    L = open(p).read().split("\n"); g = {}; i = 0
    while i < len(L):
        if L[i].startswith("char"):
            c = int(L[i].split()[1]); r = []; i += 1
            while i < len(L) and L[i] and not L[i].startswith("char"):
                r.append(L[i]); i += 1
            g[c] = r
        else:
            i += 1
    return g


F8 = load_font(os.path.join(HERE, "..", "fonts", "tiger8.txt"))
F4 = load_font(os.path.join(HERE, "..", "fonts", "tiger4.txt"))
CUT = {0: [], 1: [1], 2: [2, 1], 3: [3, 1, 1], 4: [4, 2, 1, 1]}


SOLID = [False]          # (the 16-colour set: solid colours where the 4 dither)


def mix(a, b):
    """a part's two-tone fill: dithered with 4 colours; with 16, solid a
    (the user, 2026-11-13: 16 colours need not rely on dither: it is kept for
    backgrounds and shadows)"""
    return a if SOLID[0] else (lambda x, y: a if (x + y) & 1 else b)


def dith(a, b, xs=1):
    return lambda x, y: a if ((x // xs) + y) & 1 else b


def dots(a, b, xs=1):
    """b with a sparse grid of a"""
    return lambda x, y: a if ((x // xs) % 4 == 0 and y % 4 == 0) or ((x // xs) % 4 == 2 and y % 4 == 2) else b


class Cv:
    """a screen (or an icon): colour letters; xs = how many dots wide a pixel of the design is"""
    def __init__(s, w, h, xs=1, bg=None):
        s.w, s.h, s.xs = w, h, xs
        s.p = [[bg] * w for _ in range(h)]

    def px(s, x, y, c):
        if c is not None and 0 <= x < s.w and 0 <= y < s.h:
            s.p[y][x] = c

    def fill(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.px(x, y, c(x, y) if callable(c) else c)

    def hl(s, x0, x1, y, c):
        s.fill(x0, y, x1, y, c)

    def vl(s, x, y0, y1, c):
        s.fill(x, y0, x + s.xs - 1, y1, c)

    def rr(s, x0, y0, x1, y1, r, fill, line):
        cut = [k * s.xs for k in CUT[r]]
        def inside(x, y):
            if not (x0 <= x <= x1 and y0 <= y <= y1): return False
            for k, c in enumerate(cut):
                if (y == y0 + k or y == y1 - k) and (x < x0 + c or x > x1 - c): return False
            return True
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if inside(x, y):
                    edge = not (inside(x, y - 1) and inside(x, y + 1) and
                                all(inside(x + d, y) and inside(x - d, y) for d in range(1, s.xs + 1)))
                    if edge and line is not None:
                        s.px(x, y, line)
                    elif fill is not None:
                        s.px(x, y, fill(x, y) if callable(fill) else fill)
        return inside

    solid_shadow = None      # (3rd draft: a solid shadow, as OS/2 and Windows; None: dithered)

    def shadow(s, inside, x0, y0, x1, y1, d=2, c="K"):
        if s.solid_shadow: c = s.solid_shadow
        dx = d * s.xs
        for y in range(y0, y1 + d + 1):
            for x in range(x0, x1 + dx + 1):
                if not inside(x, y) and any(inside(x - k * s.xs, y - k) for k in range(1, d + 1)):
                    if s.solid_shadow or ((x // s.xs) + y) & 1:
                        s.px(x, y, c)

    def text(s, x, y, t, c, f=F8, bold=False):
        """y = the baseline. On the 640 screen the font keeps its own dots,
        each stroke 1 dot (80-column text)"""
        top = y - 5
        wide = 0
        for ch in t:
            g = f.get(ord(ch), f[32])
            for j, r in enumerate(g):
                for i, b in enumerate(r):
                    if b == "#":
                        for k in range(1 + wide + (1 if bold else 0)):
                            s.px(x + i + k, top + j, c)
            x += len(g[0]) + wide + (1 if bold else 0)
        return x

    def tw(s, t, f=F8, bold=False):
        wide = 0
        return sum(len(f.get(ord(c), f[32])[0]) + wide + (1 if bold else 0) for c in t)

    def blit(s, x, y, ic, shadow=True, sel=None):
        """an icon (24 x 21 design pixels, None outside), each pixel xs dots wide,
        its 2-pixel dithered shadow; sel: colours swapped (chosen)"""
        h, w = len(ic), len(ic[0])
        ins = lambda i, j: 0 <= i < w and 0 <= j < h and ic[j][i] is not None
        # the halo (the user, 2026-11-13: "black on black or white on white
        # don't work. there should be an inverted halo"): wherever the icon's
        # edge would meet the same colour, a 1-pixel ring of the opposite
        halo = []
        for j in range(-1, h + 1):
            for i in range(-1, w + 1):
                if ins(i, j): continue
                for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    if ins(i + di, j + dj):
                        e = ic[j + dj][i + di]
                        if sel: e = sel.get(e, e)
                        bx, by = x + i * s.xs, y + j
                        bg = s.p[by][bx] if 0 <= bx < s.w and 0 <= by < s.h else None
                        if bg == e and e in ("K", "W"):
                            halo.append((i, j, "W" if e == "K" else "K"))
                        break
        for i, j, hc in halo:
            for k in range(s.xs):
                s.px(x + i * s.xs + k, y + j, hc)
        if shadow:
            for j in range(h + 2):
                for i in range(w + 2):
                    if not ins(i, j) and (ins(i - 1, j - 1) or ins(i - 2, j - 2)) and (s.solid_shadow or (i + j + x // s.xs + y) & 1):
                        for k in range(s.xs):
                            s.px(x + i * s.xs + k, y + j, s.solid_shadow or "K")
        for j in range(h):
            for i in range(w):
                if ins(i, j):
                    c = ic[j][i]
                    if sel: c = sel.get(c, c)
                    for k in range(s.xs):
                        s.px(x + i * s.xs + k, y + j, c)

    def art(s, x, y, rows, c, c2=None):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    for k in range(s.xs): s.px(x + i * s.xs + k, y + j, c)
                elif ch == "o" and c2:
                    for k in range(s.xs): s.px(x + i * s.xs + k, y + j, c2)

    def save(s, name, sx, sy, limit):
        used = {c for r in s.p for c in r if c is not None}
        assert len(used) <= limit, (name, used)
        im = Image.new("RGB", (s.w, s.h))
        for y in range(s.h):
            for x in range(s.w):
                im.putpixel((x, y), PAL[s.p[y][x] or "K"])
        im = im.resize((s.w * sx, s.h * sy), Image.NEAREST)
        im.save(os.path.join(OUT, name))
        return sorted(used)


# ----------------------------------------------------------------- icons
# Each is a 24 x 21 grid of colour letters (None: outside), drawn with the
# same shapes as the 256 x 192 set; T = the theme's colours for it.
def ic_canvas():
    return Cv(24, 21)


def rows(c):
    return [r[:] for r in c.p]


PEN = [".........##.", "........####", ".......####.", "......####..", ".....####...",
       "....####....", "...####.....", "..####......", ".#o#........", "##.........."]
CALC = ["#########", "##.....##", "#########", "#.#.#.#.#", "#########", "#.#.#.#.#", "#########",
        "#.#.#.#.#", "#########"]
NOTE = [".#.#.#.#.", "#########", "#.......#", "#.#####.#", "#.......#", "#.####..#", "#.......#",
        "#.#####.#", "#########"]
CAT = ["#.........#", "##.......##", "###.....###", "###########", "##..###..##", "###########",
       "#####.#####", ".####.####.", "..#######..", "....###...."]
GEAR = ["....#....", ".#.###.#.", "..#####..", ".##...##.", "###...###", ".##...##.", "..#####..",
        ".#.###.#.", "....#...."]
NOTES = ["....##", "...###", "...#.#", "...#..", "...#..", ".###..", "####..", ".##..."]
LINES = ["#########", ".........", "#######..", ".........", "########.", ".........", "#####...."]
AA = ["..#.......", ".###......", ".#.#..###.", "##.##...##", "#####.####", "##.##.#.##", "##.##.####"]
SPEAK = ["..#####..", ".#.....#.", "#..#.#..#", "#.......#", "#..###..#", ".#.....#.", "..##.##..",
         "...#....."]


def tile(glyph, face, glyph_c, foot):
    """an application: a rounded tile in its colour, a white glyph, a dithered foot"""
    c = ic_canvas()
    c.rr(1, 0, 21, 18, 3, fill=lambda x, y: face if y <= 13 else (foot if SOLID[0] else (face if (x + y) & 1 else foot)), line="K")
    c.hl(2, 20, 14, "K")
    c.art(11 - len(glyph[0]) // 2, 7 - len(glyph) // 2, glyph, glyph_c)
    return rows(c)


def page(badge, badge_c, fold, foot):
    """a document: a buff page, its folded corner in its colour, a badge, a dithered foot"""
    c = ic_canvas()
    c.rr(4, 0, 19, 19, 2, fill="W", line="K")
    for y in range(0, 6):
        for x in range(14, 20):
            c.px(x, y, (fold if x - 14 < y else "K") if x - 14 <= y else None)
    c.fill(5, 16, 18, 18, mix(foot, "W"))
    c.hl(5, 18, 15, "K")
    c.art(11 - len(badge[0]) // 2, 9 - len(badge) // 2, badge, badge_c)
    return rows(c)


def folder(tab, body):
    c = ic_canvas()
    c.rr(1, 1, 10, 6, 2, fill=tab, line="K")
    c.rr(1, 7, 22, 18, 2, fill=mix(body if not SOLID[0] else tab, tab), line="K")
    c.rr(1, 4, 22, 9, 1, fill=tab, line="K")
    return rows(c)


def trash(lid, body, rib):
    c = ic_canvas()
    c.rr(8, 0, 15, 3, 1, fill=None, line="K")
    c.rr(2, 2, 21, 5, 1, fill=lid, line="K")
    def inb(x, y):
        return 6 <= y <= 19 and 3 + (y - 6) // 6 <= x <= 20 - (y - 6) // 6
    for y in range(6, 20):
        for x in range(2, 22):
            if inb(x, y):
                edge = not (inb(x - 1, y) and inb(x + 1, y) and inb(x, y + 1) and y > 6)
                c.px(x, y, "K" if edge else (body if SOLID[0] or (x + y) & 1 else rib))
    for x in (7, 11, 15):
        c.fill(x, 8, x, 17, rib)
    return rows(c)


def printer(body, paper, tray):
    c = ic_canvas()
    c.rr(6, 0, 17, 7, 1, fill=paper, line="K")
    c.hl(8, 15, 2, "K"); c.hl(8, 13, 4, "K")
    c.rr(1, 6, 22, 15, 2, fill=body, line="K")
    c.hl(3, 20, 9, "K")
    c.px(19, 12, "O"); c.px(17, 12, "G" if body != "K" else "O")
    c.rr(4, 13, 19, 19, 1, fill=mix(tray, "W"), line="K")
    return rows(c)


def hdd(body, led):
    c = ic_canvas()
    c.rr(0, 5, 21, 16, 3, fill=body, line="K")
    c.fill(2, 11, 19, 14, mix("K", body))
    c.hl(3, 13, 8, "W")
    c.hl(17, 18, 8, led)
    return rows(c)


def disk525(jacket, label, hub):
    c = ic_canvas()
    c.rr(0, 1, 21, 19, 3, fill=mix(jacket, "K"), line="K")
    c.rr(2, 3, 12, 8, 1, fill=label, line="K")
    c.hl(4, 9, 5, "K")
    c.rr(8, 8, 14, 14, 2, fill="W", line="K")
    c.fill(10, 10, 12, 12, hub)
    c.rr(10, 15, 12, 19, 1, fill="K", line="K")
    return rows(c)


def disk35(body, shutter, label):
    c = ic_canvas()
    c.rr(0, 0, 21, 19, 2, fill=body, line="K")
    for k in range(3):
        for x in range(19 + k, 22): c.px(x, k, None)
        c.px(19 + k, k, "K")
    c.fill(5, 0, 15, 7, shutter)
    c.fill(10, 2, 12, 5, "K")
    c.rr(3, 10, 18, 19, 1, fill=mix(label, "W"), line="K")
    c.fill(5, 12, 15, 13, "W")
    return rows(c)


# ---- the third draft's icons (the user, 2026-11-13: the tiles "a bit
# cartoony"; "OS/2 Warp and even windows did it this way"): objects drawn as
# themselves, lit from the top left (a light edge, a dark edge), thin dark
# outlines, real colours; no tiles, no dither inside.
class Ic:
    def __init__(s):
        s.p = [[None] * 24 for _ in range(21)]

    def px(s, x, y, c):
        if 0 <= x < 24 and 0 <= y < 21: s.p[y][x] = c

    def fill(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): s.px(x, y, c)

    def h(s, x0, x1, y, c):
        s.fill(x0, y, x1, y, c)

    def v(s, x, y0, y1, c):
        s.fill(x, y0, x, y1, c)

    def box(s, x0, y0, x1, y1, face, lite, dark, line="K"):
        """a lit box: its face, a light top and left, a dark bottom and right, an outline"""
        s.fill(x0, y0, x1, y1, line)
        s.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, face)
        if lite:
            s.h(x0 + 1, x1 - 1, y0 + 1, lite); s.v(x0 + 1, y0 + 1, y1 - 1, lite)
        if dark:
            s.h(x0 + 1, x1 - 1, y1 - 1, dark); s.v(x1 - 1, y0 + 1, y1 - 1, dark)

    def line(s, x0, y0, x1, y1, c):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        e = dx + dy
        while True:
            s.px(x0, y0, c)
            if x0 == x1 and y0 == y1: break
            e2 = 2 * e
            if e2 >= dy: e += dy; x0 += sx
            if e2 <= dx: e += dx; y0 += sy

    def disc(s, cx, cy, r, c):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r: s.px(x, y, c)

    def art(s, x, y, rows, cmap):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in cmap: s.px(x + i, y + j, cmap[ch])


def sheet_page(c, x0=4, y0=0, x1=18, y1=20, lines=True):
    """a sheet of paper, its top right corner folded"""
    c.fill(x0, y0, x1, y1, "K")
    c.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, "W")
    c.v(x1 - 1, y0 + 5, y1 - 1, "L"); c.h(x0 + 1, x1 - 1, y1 - 1, "L")
    for k in range(5):                                   # the fold
        for x in range(x1 - 4 + k, x1 + 1): c.px(x, y0 + k, None)
        c.px(x1 - 4 + k, y0 + k, "K")
    c.fill(x1 - 4, y0 + 1, x1 - 4, y0 + 4, "K"); c.h(x1 - 4, x1 - 1, y0 + 4, "K")
    for k in range(3):
        c.h(x1 - 3, x1 - 3 + k, y0 + 1 + k, "L")
    if lines:
        for y in range(y0 + 7, y1 - 2, 2):
            c.h(x0 + 3, x1 - 3 - (4 if y % 4 == 1 else 0), y, "D")


def badge(c, x, y, face, lite, dark, glyph, gc):
    """a small square badge at a document's lower left: what made it"""
    c.box(x, y, x + 8, y + 8, face, lite, dark)
    c.art(x + 2, y + 2, glyph, {"#": gc})


def ic_letter():
    c = Ic(); sheet_page(c)
    badge(c, 1, 12, "O", "Y", "T", ["#...#", "#...#", "#.#.#", "##.##", "#...#"], "K")   # TigerWRITE's W
    return c.p


def ic_song():
    c = Ic(); sheet_page(c, lines=False)
    for y in (5, 8, 11):                                 # a staff
        c.h(6, 16, y, "D")
    c.fill(8, 9, 9, 10, "K"); c.v(10, 4, 9, "K")          # two notes, beamed
    c.fill(13, 8, 14, 9, "K"); c.v(15, 3, 8, "K"); c.h(10, 15, 3, "K"); c.h(10, 15, 4, "K")
    badge(c, 1, 12, "E", "G", "K", [".##..", ".#.#.", ".#...", "##...", "##..."], "W")
    return c.p


def ic_font():
    c = Ic(); sheet_page(c, lines=False)
    c.art(7, 4, ["..##.....", ".#..#....", ".####.##.", ".#..#...#", ".#..#.###", "......#.#",
                 "......###"], {"#": "K"})
    c.h(7, 15, 13, "D"); c.h(7, 13, 15, "D")
    badge(c, 1, 12, "P", "M", "K", ["####.", "#....", "###..", "#....", "#...."], "W")
    return c.p


def ic_tigerwrite():
    c = Ic(); sheet_page(c, 6, 1, 19, 20)
    for k in range(13):                                  # the pen across it
        x, y = 3 + k, 17 - k
        c.px(x, y, "K"); c.px(x + 1, y, "O"); c.px(x + 2, y, "Y" if k > 2 else "O"); c.px(x + 3, y, "K")
        c.px(x + 1, y - 1, "K") if k == 12 else None
    c.px(2, 18, "K"); c.px(3, 18, "D"); c.px(2, 19, "K")   # the nib
    c.fill(15, 3, 18, 6, "D"); c.px(16, 4, "L")            # the cap's end
    return c.p


def ic_notepad():
    c = Ic()
    c.box(3, 2, 20, 20, "Y", "W", "T")
    c.h(4, 19, 3, "W")
    for y in range(7, 19, 2): c.h(5, 18, y, "S")
    c.v(7, 4, 19, "R")
    for x in range(5, 19, 3):                            # the spiral
        c.fill(x, 0, x + 1, 3, "D"); c.px(x, 0, "L"); c.px(x + 1, 3, "K")
    return c.p


def ic_calc():
    c = Ic()
    c.box(4, 0, 19, 20, "L", "W", "D")
    c.fill(6, 2, 17, 6, "K"); c.fill(7, 3, 16, 5, "E")
    c.art(11, 3, ["###", "..#", ".##"], {"#": "G"}); c.art(14, 3, ["#.#", "###", "..#"], {"#": "G"})
    for j in range(4):
        for i in range(4):
            x, y = 6 + i * 3, 8 + j * 3
            k = "O" if (i == 3 and j >= 2) else "W"
            c.fill(x, y, x + 1, y + 1, k); c.px(x + 1, y + 1, "D" if k == "W" else "T")
    return c.p


def ic_tora():
    c = Ic()
    c.art(1, 1, [
        "..KK..............KK....",
        ".KOOK............KOOK...",
        ".KOWOK..........KOWOK...",
        ".KOOOOKKKKKKKKKKOOOOK...",
        "..KOOTOOOOTTOOOOTOOK....",
        "..KOTOOOOOOOOOOOOTOK....",
        ".KOOOOOOOOOOOOOOOOOOK...",
        ".KOOKKKOOOOOOOOKKKOOK...",
        ".KOKGGKOOOOOOOOKGGKOK...",
        ".KOOKKOOOOOOOOOOKKOOK...",
        ".KTOOOOOOOWWOOOOOOOTK...",
        ".KOTOOOOOWRRWOOOOOTOK...",
        "..KOOOOOWWWWWWOOOOOK....",
        "..KOOOOWWWKWWWWOOOK.....",
        "...KKOOWWKWKWWWOKK......",
        ".....KKOWWWWWWOK........",
        ".......KKKKKKKK.........",
    ], {"K": "K", "O": "O", "W": "W", "T": "T", "G": "G", "R": "R"})
    return c.p


def ic_music():
    c = Ic()
    c.disc(11, 10, 9, "K")                               # a record
    c.disc(11, 10, 7, "D")
    for r in (5, 3):
        for a in range(0, 360, 6):
            import math
            c.px(round(11 + r * math.cos(math.radians(a))), round(10 + r * math.sin(math.radians(a))), "K")
    c.disc(11, 10, 2, "R"); c.px(11, 10, "W")
    c.line(5, 4, 8, 2, "L"); c.line(14, 17, 17, 15, "L")   # its shine
    return c.p


def ic_speech():
    c = Ic()
    c.fill(1, 1, 18, 13, "K"); c.fill(2, 2, 17, 12, "W")    # a speech balloon
    c.h(2, 17, 12, "L"); c.v(17, 2, 12, "L")
    for x in (2, 17):
        c.px(x, 2, "K"); c.px(x, 12, "K")
    c.line(5, 13, 3, 18, "K"); c.line(6, 13, 4, 17, "W"); c.line(7, 13, 4, 18, "K")
    c.art(4, 4, ["..#....#...", ".#.#..#.#.#", "#...##...#.", "..........."], {"#": "B"})
    c.art(4, 8, ["#.#.###.#..", "..........."], {"#": "D"})
    for k, x in enumerate((20, 22)):                    # the sound
        c.v(x, 4 - k, 9 + k, "S")
    return c.p


def ic_gear():
    c = Ic()
    import math
    for y in range(21):
        for x in range(24):
            dx, dy = x - 11, y - 10
            r = math.hypot(dx, dy); a = math.atan2(dy, dx)
            tooth = (math.cos(a * 8) > 0.3)
            if r <= (9.5 if tooth else 7.5):
                c.px(x, y, "K" if r > (8.5 if tooth else 6.5) else ("W" if dx + dy < -4 else ("D" if dx + dy > 5 else "L")))
    c.disc(11, 10, 3, "K"); c.disc(11, 10, 2, "D"); c.px(10, 9, "L")
    return c.p


def ic_folder():
    c = Ic()
    c.fill(1, 3, 9, 6, "K"); c.fill(2, 4, 8, 6, "Y"); c.h(2, 8, 4, "W")
    c.fill(1, 5, 22, 19, "K")
    c.fill(2, 6, 21, 18, "T")
    c.fill(1, 8, 22, 19, "K")                            # the front, lit
    c.fill(2, 9, 21, 18, "Y")
    c.h(2, 21, 9, "W"); c.v(2, 9, 18, "W")
    c.h(3, 21, 18, "T"); c.v(21, 10, 18, "T")
    c.h(4, 18, 7, "W")                                   # a paper inside
    return c.p


def ic_printer():
    c = Ic()
    c.fill(6, 0, 17, 7, "K"); c.fill(7, 1, 16, 7, "W")    # the paper in
    c.h(8, 15, 3, "D"); c.h(8, 13, 5, "D")
    c.box(1, 6, 22, 15, "L", "W", "D")
    c.h(4, 19, 9, "K")                                   # the slot
    c.px(19, 12, "G"); c.px(17, 12, "O")
    c.fill(4, 14, 19, 20, "K"); c.fill(5, 15, 18, 19, "W")   # the paper out
    c.h(6, 16, 16, "D"); c.h(6, 13, 18, "D")
    return c.p


def ic_trash():
    c = Ic()
    c.fill(8, 0, 15, 2, "K"); c.fill(9, 1, 14, 2, "D")       # the handle
    c.box(2, 2, 21, 5, "L", "W", "D")                    # the lid
    for y in range(6, 21):
        inset = (y - 6) // 5
        x0, x1 = 3 + inset, 20 - inset
        c.px(x0, y, "K"); c.px(x1, y, "K")
        for x in range(x0 + 1, x1):
            c.px(x, y, "K" if y == 20 else ("W" if (x - x0) % 4 == 1 else ("D" if (x - x0) % 4 == 3 else "L")))
    return c.p


def ic_525():
    c = Ic()
    c.fill(0, 0, 21, 20, "K")
    c.fill(1, 1, 20, 19, "D")
    c.h(1, 20, 1, "L"); c.v(1, 1, 19, "L")
    c.fill(3, 3, 12, 8, "W"); c.h(4, 10, 5, "B"); c.h(4, 8, 7, "B")      # the label
    c.disc(11, 12, 3, "W"); c.disc(11, 12, 2, "K"); c.disc(11, 12, 1, "D")  # the hub
    c.fill(10, 16, 12, 19, "K")                                       # the head slot
    c.fill(19, 6, 20, 8, None) if False else c.fill(20, 6, 21, 8, "W")  # the notch, cut
    return c.p


def ic_35():
    c = Ic()
    c.fill(0, 0, 21, 20, "K")
    c.fill(1, 1, 20, 19, "N")
    c.h(1, 20, 1, "B"); c.v(1, 1, 19, "B")
    c.px(21, 0, None); c.px(20, 1, "K")                               # the clipped corner
    c.fill(6, 0, 16, 7, "K"); c.fill(7, 1, 15, 6, "L")                # the metal shutter
    c.h(7, 15, 1, "W"); c.fill(12, 2, 14, 5, "K")
    c.fill(3, 10, 18, 19, "K"); c.fill(4, 11, 17, 18, "W")            # the label
    c.h(5, 15, 13, "S"); c.h(5, 12, 15, "S")
    c.fill(2, 18, 2, 19, "W")
    return c.p


def ic_hdd():
    c = Ic()
    c.fill(2, 3, 23, 8, None)
    for k in range(4):                                   # the top, going back
        c.h(4 - k, 22 - k, 4 + k, "W" if k else "K")
    c.px(22, 4, "K")
    for k in range(4): c.px(4 - k, 4 + k, "K"); c.px(22 - k, 4 + k, "K")
    c.box(0, 8, 19, 17, "L", "W", "D")                   # the front
    c.fill(20, 5, 22, 15, "D"); c.v(23, 4, 14, "K") if False else None
    for k in range(4): c.v(19 + k + 1, 8 - k, 17 - k, "D"); c.px(19 + k + 1, 17 - k, "K")
    c.v(23, 4, 14, "K"); c.px(23, 4, "K")
    c.h(3, 12, 12, "D"); c.h(3, 12, 14, "D")
    c.fill(15, 12, 16, 13, "G")
    return c.p


M4 = {"K": "K", "W": "W", "L": "L", "D": "K", "O": "O", "R": "O", "Y": "O", "T": "K", "G": "L",
      "E": "K", "B": "K", "N": "K", "P": "K", "M": "O", "S": "L", "Q": "L"}


def icons(theme):
    """the set: 16 colours, or 4 (each colour mapped to the nearest of black,
    buff, light grey and orange)"""
    I = {"TigerWRITE": ic_tigerwrite(), "Notepad": ic_notepad(), "Calculator": ic_calc(),
         "Tora": ic_tora(), "Settings": ic_gear(), "Music": ic_music(), "Say & Play": ic_speech(),
         "Letter": ic_letter(), "BACH.SNG": ic_song(), "Roma": ic_font(), "Games": ic_folder(),
         "Printer": ic_printer(), "Trash": ic_trash(), "5.25": ic_525(), "3.5": ic_35(), "Hard": ic_hdd()}
    if theme == 16:
        return I
    return {k: [[M4.get(c, c) if c else None for c in r] for r in v] for k, v in I.items()}


# ----------------------------------------------------------------- the parts
class Mode:
    def __init__(s, w, colours):
        s.W, s.H = w, 225
        s.xs = 1 if w == 320 else 2
        s.n = colours
        s.I = icons(colours)
        if colours == 16:
            s.desk = "Q"                     # (3rd draft) a solid desktop, no dither
            s.paper, s.ink, s.acc, s.acc2 = "W", "K", "O", "R"
            s.path = "L"
            s.track = "L"
            s.selbar = "O"
            s.shadow = "D"                   # a solid dark grey shadow
        else:
            # 4 colours: black, buff, light grey, orange; the desktop a woven
            # pattern (a pattern, not a dither); shadows dithered black
            s.desk = lambda x, y: "W" if ((x // 2) % 8 in (0, 1) and y % 8 in (0, 1)) else "L"
            s.paper, s.ink, s.acc, s.acc2 = "W", "K", "O", "O"
            s.path = "L"
            s.track = "L"
            s.selbar = "O"
            s.shadow = None                  # dithered (the user, 2026-11-13: a solid black
                                             #   shadow makes the icons' lines look bold)

    def X(s, x):
        return x * s.xs


def mark(c, x, y, col):
    art = ["##.....##", "#########", "#.#####.#", "##.###.##", "#########", ".##.#.##.", "..#####..", "...###..."]
    c.art(x, y, art, col)


def stripes(c, M, x0, x1, y0, y1, col):
    for k, x in enumerate(range(x0, x1, 6 * M.xs)):
        for y in range(y0, y1 + 1):
            d = y - y0 - (y1 - y0)
            for t in range((2 if k % 2 == 0 else 3) * M.xs):
                c.px(x + d * M.xs + t, y, col)


def menubar(c, M, items, clock):
    c.fill(0, 0, M.W - 1, 11, "K")
    mark(c, M.X(3), 2, M.acc)
    x = M.X(16)
    for t in items:
        x = c.text(x, 8, t, "W") + M.X(7)
    if clock:
        cw = c.tw(clock) + M.X(8)
        c.rr(M.W - cw - M.X(3), 1, M.W - M.X(3), 10, 2, fill=M.acc, line=M.acc)
        c.text(M.W - cw + M.X(1), 8, clock, "K")
    c.fill(0, 12, M.W - 1, 12, "D" if M.n == 16 else "L")


def titlebar(c, M, ins, x0, y0, x1, title):
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: "K" if ins(x, y) else None)
    stripes(c, M, x1 - M.X(44), x1 - M.X(6), y0 + 2, y0 + 10, M.acc)
    c.rr(x0 + M.X(4), y0 + 3, x0 + M.X(13), y0 + 9, 2, fill=M.acc, line=M.acc)
    c.hl(x0 + M.X(6), x0 + M.X(11) + M.xs - 1, y0 + 6, "K")
    c.text(x0 + M.X(18), y0 + 8, title, "W", bold=True)


def window(c, M, x0, y0, x1, y1, title, path=None, status=None, scroll=True):
    ins = c.rr(x0, y0, x1, y1, 3, fill=M.paper, line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    titlebar(c, M, ins, x0, y0, x1, title)
    y = y0 + 12
    if path:
        c.fill(x0 + M.xs, y, x1 - M.xs, y + 10, M.path)
        c.rr(x0 + M.X(4), y + 1, x0 + M.X(13), y + 9, 2, fill="W", line="K")
        c.hl(x0 + M.X(6), x0 + M.X(11), y + 5, "K")
        for k in (1, 2):
            c.px(x0 + M.X(6 + k), y + 5 - k, "K"); c.px(x0 + M.X(6 + k), y + 5 + k, "K")
        pw = c.tw(path) + M.X(8)
        c.rr(x0 + M.X(17), y + 1, x0 + M.X(17) + pw, y + 9, 2, fill="W", line="K")
        c.text(x0 + M.X(21), y + 7, path, "K")
        c.hl(x0, x1, y + 11, "K")
        y += 12
    yb = y1
    if status:
        yb = y1 - 10
        c.hl(x0, x1, yb, "K")
        c.fill(x0 + 1, yb + 1, x1 - 1, y1 - 1, lambda x, yy: "K" if ins(x, yy) else None)
        c.text(x0 + M.X(6), y1 - 3, status, "W")
    if scroll:
        sx = x1 - M.X(8)
        c.fill(sx + M.xs, y + 2, x1 - M.X(3), yb - 3, M.track)
        c.rr(sx, y + 8, x1 - M.X(2), y + 26, 2, fill=M.acc, line="K")
    return y, ins


def pill(c, M, cx, y, t, sel=False, bg="W"):
    tw = c.tw(t)
    x0 = cx - tw // 2
    if sel:
        c.rr(x0 - M.X(4), y - 7, x0 + tw + M.X(3), y + 3, 2, fill=M.selbar, line="K")
        c.text(x0, y, t, "K")
    else:
        c.rr(x0 - M.X(3), y - 7, x0 + tw + M.X(2), y + 3, 2, fill=bg, line=bg)
        c.text(x0, y, t, "K")


def button(c, M, x0, y0, w, t, default=False):
    x1, y1 = x0 + w, y0 + 12
    ins = c.rr(x0, y0, x1, y1, 3, fill=M.acc if default else "W", line="K")
    c.shadow(ins, x0, y0, x1, y1, 1)
    tw = c.tw(t, bold=default)
    c.text((x0 + x1) // 2 - tw // 2 + M.xs, y0 + 8, t, "K", bold=default)
    return ins


def pointer(c, M, x, y):
    art = ["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....",
           "#ooooo#...", "#oooooo#..", "#ooo####..", "#o#o#.....", "##.#o#....", "....#o#...", ".....#...."]
    c.art(x, y, art, "K", "W")


def menu_box(c, M, x0, y0, items, hi, w):
    y1 = y0 + 6 + 10 * len(items)
    ins = c.rr(x0, y0, x0 + w, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x0 + w, y1, 2)
    for k, (t, line_after) in enumerate(items):
        ty = y0 + 10 + 10 * k
        if k == hi:
            c.rr(x0 + M.X(2), ty - 7, x0 + w - M.X(2), ty + 2, 2, fill=M.acc, line="K")
        c.text(x0 + M.X(7), ty, t, "K")
        if line_after:
            c.fill(x0 + M.X(4), ty + 4, x0 + w - M.X(4), ty + 4, "L")
    return y1


def drive_shelf(c, M, x0, y0, x1, sel=2):
    ins = c.rr(x0, y0, x1, y0 + 120, 4, fill="K", line="K")
    c.shadow(ins, x0, y0, x1, y0 + 120, 2)
    names = [("5.25", "A: TIGER"), ("3.5", "B: Music"), ("Hard", "C: Hard")]
    for k, (ic, name) in enumerate(names):
        y = y0 + 5 + k * 38
        cx = (x0 + x1) // 2
        if k == sel:
            c.rr(x0 + M.X(3), y - 2, x1 - M.X(3), y + 34, 3, fill=M.acc, line=M.acc)
        c.blit(cx - M.X(11), y, M.I[ic], shadow=False)
        tw = c.tw(name, F4)
        c.text(cx - tw // 2, y + 30, name, "K" if k == sel else "W", f=F4)


# ----------------------------------------------------------------- screens
def desktop(M):
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["apps", "file", "folder", "view", "disk", "options"], "Fri 13 Nov  2:01")
    shelf_x0 = M.W - M.X(54)
    drive_shelf(c, M, shelf_x0, 18, M.W - M.X(4))
    if M.xs == 1:
        x0, y0, x1, y1 = 5, 18, 254, 172
        yc, _ = window(c, M, x0, y0, x1, y1, "Hard Disk", path="/USER", status="10 files       12.4M free")
        files = ["TigerWRITE", "Letter", "Notepad", "Games", "Music",
                 "BACH.SNG", "Roma", "Calculator", "Tora", "Say & Play"]
        for i, n in enumerate(files):
            cx = x0 + 26 + (i % 5) * 45
            iy = yc + 6 + (i // 5) * 44
            c.blit(cx - 12, iy, M.I[n], sel={"W": "O"} if n == "Letter" else None)
            pill(c, M, cx, iy + 31, n, sel=(n == "Letter"))
        menu_box(c, M, 13, 13, [("TigerWRITE", False), ("Notepad", False), ("Calculator", True),
                                ("Music", False), ("Say & Play", True), ("Tora", False), ("Fonts", False)], 3, 72)
        pointer(c, M, 50, 50)
    else:
        # icon view on the left, a list view on the right: 80-column text
        x0, y0, x1, y1 = 8, 18, 300, 172
        yc, _ = window(c, M, x0, y0, x1, y1, "Hard Disk", path="/USER", status="10 files   12.4M free")
        files = ["TigerWRITE", "Letter", "Notepad", "Games", "Music",
                 "BACH.SNG", "Roma", "Calculator", "Tora", "Say & Play"]
        for i, n in enumerate(files):
            cx = x0 + 32 + (i % 5) * 54
            iy = yc + 6 + (i // 5) * 44
            c.blit(cx - 24, iy, M.I[n], sel={"W": "O"} if n == "Letter" else None)
            pill(c, M, cx, iy + 31, n, sel=(n == "Letter"))
        lx0, ly0, lx1, ly1 = 308, 28, 520, 184
        yl, ins = window(c, M, lx0, ly0, lx1, ly1, "B: Music", path="/SONGS", status="13 songs   96K free")
        cols = [("Name", 18), ("Size", 112), ("Date", 148)]
        c.fill(lx0 + 2, yl, lx1 - 18, yl + 9, M.path)
        for t, dx in cols:
            c.rr(lx0 + dx - 2, yl + 1, lx0 + dx + c.tw(t) + 4, yl + 9, 2, fill="W", line="W")
            c.text(lx0 + dx, yl + 7, t, "K", bold=True)
        c.hl(lx0, lx1 - 17, yl + 10, "K")
        songs = [("ALLATURK.SNG", "17K"), ("BACH.SNG", "4K"), ("BIRTHDAY.SNG", "2K"), ("CANON.SNG", "9K"),
                 ("ENTERTNR.SNG", "8K"), ("JESU.SNG", "6K"), ("MAPLE.SNG", "11K"), ("MINUET_G.SNG", "3K"),
                 ("POLONAZE.SNG", "12K"), ("RAG.SNG", "7K")]
        for k, (n, sz) in enumerate(songs):
            ry = yl + 20 + k * 10
            if k == 4:
                c.rr(lx0 + 3, ry - 7, lx1 - 19, ry + 2, 2, fill=M.acc, line="K")
            c.art(lx0 + 8, ry - 6, ["..#", "..#", "###", "##."], "K")
            c.text(lx0 + 18, ry, n, "K")
            c.text(lx0 + 112, ry, sz, "K")
            c.text(lx0 + 148, ry, "Nov 12", "K")
        menu_box(c, M, 26, 13, [("TigerWRITE", False), ("Notepad", False), ("Calculator", True),
                                ("Music", False), ("Say & Play", True), ("Tora", False), ("Fonts", False)], 3, 96)
        pointer(c, M, 96, 50)
    c.blit(M.X(10), 186, M.I["Printer"])
    pill(c, M, M.X(22), 216, "Printer")
    c.blit(M.W - M.X(44), 186, M.I["Trash"])
    pill(c, M, M.W - M.X(32), 216, "Trash")
    return c


def settings(M):
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["apps", "file", "folder", "view", "disk", "options"], "Fri 13 Nov  2:01")
    x0, y0, x1, y1 = M.X(10), 20, M.W - M.X(12), 214
    ins = c.rr(x0, y0, x1, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    titlebar(c, M, ins, x0, y0, x1, "Settings")
    lx1 = x0 + M.X(76)
    c.fill(x0 + M.xs, y0 + 12, lx1, y1 - 1, lambda x, y: (M.path(x, y) if callable(M.path) else M.path) if ins(x, y) else None)
    c.vl(lx1, y0 + 12, y1 - 1, "K")
    cats = [("Drives", "B"), ("Memory", "E"), ("Clock", "Y"), ("Display", "S"), ("Keyboard", "P"),
            ("Mouse", "R"), ("Multi-Pak", "T"), ("Sound", "G"), ("Speech", "O"), ("Printer", "D"),
            ("Network", "M")]
    yy = y0 + 16
    for t, col in cats:
        sel = t == "Speech"
        c.rr(x0 + M.X(3), yy - 1, lx1 - M.X(3), yy + 12, 3, fill=M.acc if sel else "W", line="K" if sel else "W")
        dot = col if M.n == 16 else ("K" if not sel else "W")
        c.rr(x0 + M.X(6), yy + 2, x0 + M.X(13), yy + 9, 2, fill=dot, line="K")
        c.text(x0 + M.X(18), yy + 8, t, "K", bold=sel)
        yy += 16
    px0, py0, px1 = lx1 + M.X(6), y0 + 17, x1 - M.X(6)
    tabs = ["Voice", "Words", "Device"]
    tx = px0
    for k, t in enumerate(tabs):
        on = k == 0
        w = c.tw(t, bold=on) + M.X(12)
        c.rr(tx, py0, tx + w, py0 + 11, 3, fill=M.acc if on else M.path, line="K")
        if not on:
            c.rr(tx + M.X(3), py0 + 2, tx + w - M.X(3), py0 + 9, 2, fill="W", line="W")
        c.text(tx + M.X(6), py0 + 8, t, "K", bold=on)
        tx += w + M.X(3)
    c.text(px1 - c.tw("1/3", F4), py0 + 7, "1/3", "K", f=F4)
    c.hl(px0, px1, py0 + 14, "K")
    cy = py0 + 30
    c.text(px0, cy, "Voice", "K")
    sx = px0 + M.X(46)
    for t, on in (("Male", True), ("Female", False), ("Robot", False)):
        w = c.tw(t) + M.X(12)
        c.rr(sx, cy - 8, sx + w, cy + 3, 3, fill=M.acc if on else "W", line="K")
        c.text(sx + M.X(6), cy, t, "K", bold=on)
        sx += w - M.xs
    def slider(y, label, pos, lo, hi):
        c.text(px0, y, label, "K")
        a, b = px0 + M.X(46), px1 - M.X(2)
        c.rr(a, y - 4, b, y - 1, 1, fill=M.track, line="K")
        k = a + int((b - a) * pos)
        c.fill(a + M.xs, y - 3, k, y - 2, M.acc)
        c.rr(k - M.X(4), y - 7, k + M.X(4), y + 2, 3, fill="W", line="K")
        c.vl(k, y - 5, y, "K")
        c.text(a, y + 9, lo, "K", f=F4)
        c.text(b - c.tw(hi, F4), y + 9, hi, "K", f=F4)
    slider(cy + 24, "Speed", 0.55, "slow", "fast")
    slider(cy + 50, "Pitch", 0.35, "low", "high")
    c.text(px0, cy + 76, "Try", "K")
    c.rr(px0 + M.X(46), cy + 67, px1 - M.X(2), cy + 79, 3, fill="W", line="K")
    c.text(px0 + M.X(51), cy + 76, "Hello, I am TIGER.", "K")
    c.vl(px0 + M.X(51) + c.tw("Hello, I am TIGER.") + M.xs, cy + 69, cy + 77, M.acc)
    button(c, M, px0 + M.X(46), cy + 86, M.X(46), "Say it")
    c.text(px0 + M.X(100), cy + 94, "on: CoCo 3 sound", "K", f=F4)
    button(c, M, x1 - M.X(112), y1 - 18, M.X(50), "Cancel")
    button(c, M, x1 - M.X(57), y1 - 18, M.X(50), "OK", default=True)
    pointer(c, M, px0 + M.X(76), cy + 92)
    return c


SAMPLE = ["Dear Mr. Lindner,",
          "",
          "Thank you for the Speech/Sound Pak firmware.",
          "TIGER now speaks through it, and through the",
          "CoCo's own sound when there is no cartridge.",
          "",
          "The new look is coming along: rounded windows,",
          "tiger stripes on every title bar, and colour",
          "icons on the CoCo 3.",
          "",
          "Yours,",
          "    The TIGER team"]


def tigerwrite(M, dialog=False):
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["file", "edit", "options", "page", "font", "style"], "")
    # the page box, right of the menus
    pbx = M.X(190) if M.xs == 1 else 330
    c.rr(pbx, 1, pbx + M.X(22), 10, 2, fill="W", line="W")
    c.text(pbx + M.X(3), 8, "1", "K", f=F4)
    c.rr(pbx + M.X(9), 3, pbx + M.X(18), 8, 1, fill=M.acc, line="K")
    x0, y0, x1, y1 = 0, 14, M.W - 1, M.H - 1
    ins = c.rr(x0, y0, x1, y1, 3, fill="W", line="K")
    titlebar(c, M, ins, x0, y0, x1, "Letter to Tim")
    y = y0 + 12
    # the boxes: alignment and spacing
    c.fill(x0 + M.xs, y, x1 - M.xs, y + 11, M.path)
    bx = x0 + M.X(4)
    for t, on in (("LEFT", True), ("CENTER", False), ("RIGHT", False), ("FULL", False)):
        w = c.tw(t, F4) + M.X(8)
        c.rr(bx, y + 1, bx + w, y + 10, 2, fill=M.acc if on else "W", line="K")
        c.text(bx + M.X(4), y + 8, t, "K", f=F4)
        bx += w + M.X(3)
    bx += M.X(10)
    for t, on in (("1", True), ("1.5", False), ("2", False)):
        w = c.tw(t, F4) + M.X(8)
        c.rr(bx, y + 1, bx + w, y + 10, 2, fill=M.acc if on else "W", line="K")
        c.text(bx + M.X(4), y + 8, t, "K", f=F4)
        bx += w + M.X(3)
    c.hl(x0, x1, y + 12, "K")
    y += 13
    # the ruler: inches, the margins, a tab
    page_w = 480 if M.xs == 2 else 480       # the page in design dots
    sc = 1 if M.xs == 2 else 1               # (the 640 screen shows it whole)
    left = x0 + (M.X(8) if M.xs == 1 else 40)
    c.fill(x0 + M.xs, y, x1 - M.xs, y + 9, "W")
    for i in range(0, 481, 10 if M.xs == 2 else 5):
        xx = left + (i if M.xs == 2 else i // 2 * 2)
        if xx >= x1 - M.X(10): break
        big = i % 80 == 0
        c.fill(xx, y + (2 if big else 6), xx + (M.xs - 1), y + 8, "K")
        if big and i:
            c.text(xx + 2, y + 6, str(i // 80), "K", f=F4)
    c.hl(x0, x1, y + 9, "K")
    for mx, col in ((left, M.acc), (left + (440 if M.xs == 2 else 220), M.acc), (left + (160 if M.xs == 2 else 80), "B" if M.n == 16 else "K")):
        if mx < x1:
            c.fill(mx - M.X(2), y, mx + M.X(2), y + 2, col)
    y += 11
    # the text area: the page (white), beyond it a dither
    pw = 480 if M.xs == 2 else 0
    if M.xs == 2:
        c.fill(x0 + 2, y, left - 1, y1 - 12, M.path)
        c.fill(left + 480, y, x1 - 18, y1 - 12, M.path)
        c.vl(left + 480, y, y1 - 12, "K")
    ty = y + 10
    for line in SAMPLE:
        c.text(left + (8 if M.xs == 2 else 4), ty, line, "K")
        ty += 11
    # the cursor
    c.vl(left + (8 if M.xs == 2 else 4) + c.tw("TIGER now speaks"), y + 10 + 3 * 11 - 6, y + 10 + 3 * 11 + 2, M.acc2)
    # the status foot
    c.fill(x0 + 1, y1 - 10, x1 - 1, y1 - 1, lambda x, yy: "K" if ins(x, yy) else None)
    c.text(x0 + M.X(6), y1 - 3, "Page 1 of 2    Roma 12    words 74", "W")
    if dialog:
        save_as(c, M)
    return c


def save_as(c, M):
    w, h = M.X(200), 130
    x0, y0 = (M.W - w) // 2, 46
    x1, y1 = x0 + w, y0 + h
    ins = c.rr(x0, y0, x1, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    titlebar(c, M, ins, x0, y0, x1, "Save As")
    # the drives as tabs, the folder's files
    tx = x0 + M.X(6)
    for t, on in (("A:", False), ("B:", False), ("C:", True)):
        ww = c.tw(t) + M.X(10)
        c.rr(tx, y0 + 16, tx + ww, y0 + 27, 3, fill=M.acc if on else M.path, line="K")
        c.text(tx + M.X(5), y0 + 24, t, "K", bold=on)
        tx += ww + M.X(3)
    c.text(tx + M.X(6), y0 + 24, "/USER", "K")
    lx1 = x0 + M.X(120)
    c.rr(x0 + M.X(6), y0 + 31, lx1, y0 + 92, 2, fill="W", line="K")
    for k, (n, kind) in enumerate((("Letter", "doc"), ("Notes", "doc"), ("Games", "dir"), ("Recipes", "doc"), ("Tim's list", "doc"))):
        ry = y0 + 41 + 10 * k
        c.rr(x0 + M.X(9), ry - 6, x0 + M.X(15), ry + 1, 1, fill=M.acc if kind == "dir" else "W", line="K")
        c.text(x0 + M.X(19), ry, n, "K")
    c.fill(lx1 - M.X(7), y0 + 33, lx1 - M.X(2), y0 + 90, M.track)
    c.rr(lx1 - M.X(7), y0 + 36, lx1 - M.X(2), y0 + 52, 2, fill=M.acc, line="K")
    c.text(x0 + M.X(6), y0 + 106, "Name", "K")
    c.rr(x0 + M.X(34), y0 + 97, lx1, y0 + 109, 3, fill="W", line="K")
    c.text(x0 + M.X(39), y0 + 106, "Letter to Tim", "K")
    c.vl(x0 + M.X(39) + c.tw("Letter to Tim") + M.xs, y0 + 99, y0 + 107, M.acc2)
    button(c, M, x1 - M.X(66), y0 + 34, M.X(58), "Save", default=True)
    button(c, M, x1 - M.X(66), y0 + 54, M.X(58), "Cancel")
    button(c, M, x1 - M.X(66), y0 + 74, M.X(58), "New folder")
    c.text(x1 - M.X(66), y0 + 106, "C: 12.4M free", "K", f=F4)
    pointer(c, M, x1 - M.X(40), y0 + 40)


def music(M):
    c = desktop_only(M)
    w, h = M.X(220), 132
    x0, y0 = (M.W - w) // 2 - M.X(20), 40
    x1, y1 = x0 + w, y0 + h
    ins = c.rr(x0, y0, x1, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    titlebar(c, M, ins, x0, y0, x1, "Music")
    c.blit(x0 + M.X(8), y0 + 18, M.I["Music"])
    c.text(x0 + M.X(40), y0 + 26, "Alla Turca", "K", bold=True)
    c.text(x0 + M.X(40), y0 + 38, "W. A. Mozart", "K")
    c.text(x1 - M.X(8) - c.tw("3 voices", F4), y0 + 26, "3 voices", "K", f=F4)
    # where it is in the song: a solid fill on a dithered track, the bars marked
    a, b, yy = x0 + M.X(8), x1 - M.X(8), y0 + 56
    c.rr(a, yy - 3, b, yy + 3, 2, fill=M.track, line="K")
    k = a + int((b - a) * 0.42)
    c.fill(a + M.xs, yy - 2, k, yy + 2, M.acc)
    c.rr(k - M.X(4), yy - 6, k + M.X(4), yy + 6, 3, fill="W", line="K")
    c.text(a, yy + 14, "1:12", "K", f=F4)
    c.text(b - c.tw("2:51", F4), yy + 14, "2:51", "K", f=F4)
    c.text((a + b) // 2 - c.tw("bar 38 of 90", F4) // 2, yy + 14, "bar 38 of 90", "K", f=F4)
    # transport: back, play/pause, stop, the voices' levels
    bx = x0 + M.X(8)
    for t, on in (("|<", False), ("Pause", True), ("Stop", False)):
        ww = c.tw(t) + M.X(14)
        button(c, M, bx, y0 + 80, ww, t, default=on)
        bx += ww + M.X(5)
    for v, (lv, col) in enumerate(((7, "R"), (5, "Y"), (3, "G"))):
        vx = x1 - M.X(40) + v * M.X(11)
        for s in range(8):
            on = s < lv
            cc = (col if M.n == 16 else M.acc) if on else None
            c.rr(vx, y0 + 92 - s * 3, vx + M.X(7), y0 + 93 - s * 3, 0, fill=cc, line=cc if on else None)
    c.text(x0 + M.X(8), y0 + 112, "Tempo", "K")
    a2, b2 = x0 + M.X(46), x1 - M.X(8)
    c.rr(a2, y0 + 106, b2, y0 + 109, 1, fill=M.track, line="K")
    k2 = a2 + (b2 - a2) // 2
    c.fill(a2 + M.xs, y0 + 107, k2, y0 + 108, M.acc)
    c.rr(k2 - M.X(4), y0 + 103, k2 + M.X(4), y0 + 112, 3, fill="W", line="K")
    c.text(x0 + M.X(8), y0 + 124, "on: Speech/Sound Pak", "K", f=F4)
    pointer(c, M, x0 + M.X(40), y0 + 88)
    return c


def desktop_only(M):
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["apps", "file", "folder", "view", "disk", "options"], "Fri 13 Nov  2:01")
    drive_shelf(c, M, M.W - M.X(54), 18, M.W - M.X(4), sel=1)
    c.blit(M.X(10), 186, M.I["Printer"])
    pill(c, M, M.X(22), 216, "Printer")
    c.blit(M.W - M.X(44), 186, M.I["Trash"])
    pill(c, M, M.W - M.X(32), 216, "Trash")
    return c


def desktop_full(M):
    """(the user, 2026-11-13) the 640 screen's deskTop with its window as large
    as the screen: more icons on show"""
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["apps", "file", "folder", "view", "disk", "options"], "Fri 13 Nov  2:01")
    x0, y0, x1, y1 = 2, 14, M.W - 6, M.H - 4
    yc, _ = window(c, M, x0, y0, x1, y1, "Hard Disk", path="/USER",
                   status="27 files    3 folders    12.4M free    C: Hard Disk")
    files = ["TigerWRITE", "Notepad", "Calculator", "Music", "Say & Play", "Tora", "Settings", "Games", "Games",
             "Letter", "Letter", "Letter", "Letter", "BACH.SNG", "BACH.SNG", "BACH.SNG", "Roma", "Games",
             "Letter", "Letter", "BACH.SNG", "BACH.SNG", "Roma", "Roma", "Letter", "Letter", "Letter"]
    names = ["TigerWRITE", "Notepad", "Calculator", "Music", "Say & Play", "Tora", "Settings", "Games", "Projects",
             "Letter to Tim", "Recipes", "Budget 1987", "Club news", "BACH.SNG", "ALLATURK.SNG", "MAPLE.SNG",
             "Roma", "Pictures", "To do", "Notes", "CANON.SNG", "RAG.SNG", "California", "University",
             "Manual", "Read me", "Minutes"]
    cols = 9
    for i, (ic, n) in enumerate(zip(files, names)):
        cx = x0 + 40 + (i % cols) * 66
        iy = yc + 6 + (i // cols) * 46
        sel = n == "Letter to Tim"
        c.blit(cx - 24, iy, M.I[ic])
        pill(c, M, cx, iy + 31, n, sel=sel)
    pointer(c, M, x0 + 40 + 66 + 30, yc + 6 + 46 + 12)
    return c


def desktop_workplace(M):
    """(the user, 2026-11-13: "the drives and even other documents can rest
    independently on the background like OS/2"; a 512K CoCo 3's "fully
    realized desktop") objects on the desktop itself, windows over it"""
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 13, M.W - 1, M.H - 1, M.desk)
    menubar(c, M, ["apps", "file", "folder", "view", "disk", "options"], "Fri 13 Nov  2:01")
    def obj(ic, name, cx, y, sel=False):
        c.blit(cx - M.X(12), y, M.I[ic])
        pill(c, M, cx, y + 31, name, sel=sel)
    # down the left: the drives; down the right: the printer, the trash;
    # anywhere: documents, folders and programs the user put there
    lx = M.X(24)
    for k, (ic, n) in enumerate((("5.25", "A: TIGER"), ("3.5", "B: Music"), ("Hard", "C: Hard"))):
        obj(ic, n, lx, 18 + k * 44)
    obj("Printer", "Printer", lx, 152)
    rx = M.W - M.X(24) if M.xs == 2 else M.W - 30
    obj("Trash", "Trash", rx, 182)
    obj("Letter", "Letter to Tim" if M.xs == 2 else "Letter", rx, 18, sel=True)
    obj("Letter", "To do", rx, 62)
    obj("Games", "Projects", rx, 106)
    obj("TigerWRITE", "TigerWRITE", M.X(64), 182)
    obj("Music", "Music", M.X(104), 182)
    obj("Settings", "Settings", M.X(144), 182)
    # two windows, placed by the user
    x0, y0, x1, y1 = M.X(50), 18, M.X(208), 160
    yc, _ = window(c, M, x0, y0, x1, y1, "Hard Disk", path="/USER", status="10 files   12.4M free")
    files = ["Notepad", "Calculator", "Tora", "Say & Play", "Games", "Letter", "BACH.SNG", "Roma"]
    names = ["Notepad", "Calculator", "Tora", "Say & Play", "Games", "Budget 1987", "BACH.SNG", "Roma"]
    per, step = (4, M.X(36)) if M.xs == 2 else (3, 48)
    if M.xs == 1:
        files, names = files[:6], ["Notepad", "Calc", "Tora", "Speak", "Games", "Budget"]
    for i, (ic, n) in enumerate(zip(files, names)):
        cx = x0 + M.X(22) + (i % per) * step
        iy = yc + 5 + (i // per) * 44
        c.blit(cx - M.X(12), iy, M.I[ic])
        pill(c, M, cx, iy + 31, n)
    lx0, ly0, lx1, ly1 = (M.X(150), 56, M.X(282), 176) if M.xs == 2 else (150, 56, 270, 176)
    yl, ins = window(c, M, lx0, ly0, lx1, ly1, "B: Music", path="/SONGS", status="13 songs  96K free")
    songs = [("ALLATURK.SNG", "17K"), ("BACH.SNG", "4K"), ("BIRTHDAY.SNG", "2K"), ("CANON.SNG", "9K"),
             ("ENTERTNR.SNG", "8K"), ("JESU.SNG", "6K"), ("MAPLE.SNG", "11K"), ("MINUET_G.SNG", "3K")]
    for k, (n, sz) in enumerate(songs):
        ry = yl + 9 + k * 10
        if k == 4:
            c.rr(lx0 + M.X(2), ry - 7, lx1 - M.X(11), ry + 2, 2, fill=M.acc, line="K")
        c.art(lx0 + M.X(5), ry - 6, ["..#", "..#", "###", "##."], "K")
        c.text(lx0 + M.X(11), ry, n, "K")
        c.text(lx1 - M.X(12) - c.tw(sz), ry, sz, "K")
    pointer(c, M, M.X(30), 32)
    return c


def sheet(M):
    names = list(M.I)
    per = 8
    c = Cv(M.X(per * 40 + 8), 2 * 44 + 8, M.xs, bg="W"); c.solid_shadow = M.shadow
    for i, n in enumerate(names):
        x, y = M.X(8 + (i % per) * 40), 6 + (i // per) * 44
        c.blit(x, y, M.I[n])
        tw = c.tw(n, F4)
        c.text(x + M.X(12) - tw // 2, y + 33, n, "K", f=F4)
    return c


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w, n, sx, sy in ((320, 16, 3, 3), (640, 4, 2, 4)):
        M = Mode(w, n)
        tag = "%dx225" % w
        out = {}
        out["desktop"] = desktop(M).save("coco3-%s-desktop.png" % tag, sx, sy, n)
        out["settings"] = settings(M).save("coco3-%s-settings.png" % tag, sx, sy, n)
        out["tigerwrite"] = tigerwrite(M).save("coco3-%s-tigerwrite.png" % tag, sx, sy, n)
        out["saveas"] = tigerwrite(M, dialog=True).save("coco3-%s-saveas.png" % tag, sx, sy, n)
        out["music"] = music(M).save("coco3-%s-music.png" % tag, sx, sy, n)
        out["workplace"] = desktop_workplace(M).save("coco3-%s-workplace.png" % tag, sx, sy, n)
        if w == 640:
            out["full"] = desktop_full(M).save("coco3-640x225-desktop-full.png", sx, sy, n)
        out["icons"] = sheet(M).save("coco3-%s-icons.png" % tag, sx + (1 if w == 320 else 0), sy, n)
        print(tag, {k: "".join(v) for k, v in out.items()})
