#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""TIGER's own look, the mock-ups (2026-11-13, second draft): 256 x 192, one bit; rounded shapes, solid black and dither in equal parts, the tiger-stripe motif. Writes docs/look/tiger-look2-*.png. Not shipped: the design the new look is built from."""
import os
from PIL import Image

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look")
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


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


F8 = load_font(ROOT + "/fonts/tiger8.txt")
F4 = load_font(ROOT + "/fonts/tiger4.txt")

HALF = lambda x, y: (x + y) & 1
QTR = lambda x, y: 1 if (x % 2 == 0 and y % 2 == 0) else 0            # 25%
EIGHTH = lambda x, y: 1 if (x % 4 == 0 and y % 2 == 0) or (x % 4 == 2 and y % 2 == 1) else 0
LIGHT = lambda x, y: 1 if (x % 4 == 0 and y % 4 == 0) or (x % 4 == 2 and y % 4 == 2) else 0
CUT = {0: [], 1: [1], 2: [2, 1], 3: [3, 1, 1], 4: [4, 2, 1, 1]}


class C:
    def __init__(s, w, h, v=0):
        s.w, s.h_ = w, h
        s.p = [[v] * w for _ in range(h)]

    def px(s, x, y, v=1):
        if 0 <= x < s.w and 0 <= y < s.h_:
            s.p[y][x] = 1 if v else 0

    def get(s, x, y):
        return s.p[y][x] if 0 <= x < s.w and 0 <= y < s.h_ else 0

    def h(s, x0, x1, y, v=1):
        for x in range(x0, x1 + 1): s.px(x, y, v)

    def v(s, x, y0, y1, v=1):
        for y in range(y0, y1 + 1): s.px(x, y, v)

    def fill(s, x0, y0, x1, y1, v=1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.px(x, y, v(x, y) if callable(v) else v)

    def rr(s, x0, y0, x1, y1, r=2, fill=0, line=1):
        """a rounded rectangle: fill (0, 1 or a pattern), then its outline"""
        cut = CUT[r]
        def inside(x, y):
            if not (x0 <= x <= x1 and y0 <= y <= y1): return False
            for k, c in enumerate(cut):
                if (y == y0 + k or y == y1 - k) and (x < x0 + c or x > x1 - c): return False
            return True
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if inside(x, y):
                    edge = not all(inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    if edge and line is not None:
                        s.px(x, y, line)
                    else:
                        s.px(x, y, fill(x, y) if callable(fill) else fill)
        return inside

    def shadow_of(s, inside, x0, y0, x1, y1, d=2):
        for y in range(y0, y1 + d + 1):
            for x in range(x0, x1 + d + 1):
                if not inside(x, y) and any(inside(x - k, y - k) for k in range(1, d + 1)) and (x + y) & 1:
                    s.px(x, y, 1)

    def text(s, x, y, t, v=1, f=F8, bold=False):
        top = y - 5
        for ch in t:
            g = f.get(ord(ch), f[32])
            for j, r in enumerate(g):
                for i, b in enumerate(r):
                    if b == "#":
                        s.px(x + i, top + j, v)
                        if bold: s.px(x + i + 1, top + j, v)
            x += len(g[0]) + (1 if bold else 0)
        return x

    def tw(s, t, f=F8, bold=False):
        return sum(len(f.get(ord(c), f[32])[0]) + (1 if bold else 0) for c in t)

    def blit(s, x, y, o, inv=False, shadow=True):
        """another canvas (an icon), its outside left alone, a 2-dot dithered shadow"""
        ext = [[False] * o.w for _ in range(o.h_)]
        todo = [(i, j) for i in range(o.w) for j in (0, o.h_ - 1)] + [(i, j) for j in range(o.h_) for i in (0, o.w - 1)]
        while todo:
            i, j = todo.pop()
            if 0 <= i < o.w and 0 <= j < o.h_ and not ext[j][i] and not o.p[j][i]:
                ext[j][i] = True
                todo += [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)]
        ins = lambda i, j: 0 <= i < o.w and 0 <= j < o.h_ and not ext[j][i]
        if getattr(o, "mask", None) is not None:
            ins = lambda i, j: 0 <= i < o.w and 0 <= j < o.h_ and o.mask[j][i]
        # the inverted halo (2026-11-13): where the icon's edge would
        # meet the same colour, a 1-pixel ring of the opposite
        halo = []
        for j in range(-1, o.h_ + 1):
            for i in range(-1, o.w + 1):
                if ins(i, j): continue
                for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    if ins(i + di, j + dj):
                        e = o.p[j + dj][i + di]
                        e = (not e) if inv else e
                        if s.get(x + i, y + j) == (1 if e else 0):
                            halo.append((i, j, 0 if e else 1))
                        break
        for i, j, hc in halo:
            s.px(x + i, y + j, hc)
        if shadow:
            for j in range(o.h_ + 2):
                for i in range(o.w + 2):
                    if not ins(i, j) and (ins(i - 1, j - 1) or ins(i - 2, j - 2)) and (x + i + y + j) & 1:
                        s.px(x + i, y + j, 1)
        for j in range(o.h_):
            for i in range(o.w):
                if ins(i, j):
                    b = o.p[j][i]
                    s.px(x + i, y + j, (not b) if inv else b)

    def art(s, x, y, rows, v=1):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#": s.px(x + i, y + j, v)
                elif ch == "o": s.px(x + i, y + j, not v)

    def save(s, path, scale=3):
        im = Image.new("RGB", (s.w, s.h_))
        for y in range(s.h_):
            for x in range(s.w):
                im.putpixel((x, y), (0, 0, 0) if s.p[y][x] else (255, 255, 255))
        im = im.resize((s.w * scale, s.h_ * scale), Image.NEAREST)
        fr = Image.new("RGB", (s.w * scale + 48, s.h_ * scale + 48), (40, 40, 40))
        fr.paste(im, (24, 24))
        fr.save(path)


# ----------------------------------------------------------------- the icons
# Streamlined: a rounded tile or shape, solid black on top, dither below,
# a white glyph; documents a white page with a solid folded corner and a
# dithered foot carrying their kind.
def tile(glyph):
    """an application: a rounded solid tile, a dithered foot, a white glyph"""
    c = C(24, 21)
    c.rr(1, 0, 21, 18, 3, fill=lambda x, y: 1 if y <= 13 else HALF(x, y), line=1)
    c.h(3, 19, 14, 1)
    gx, gy = 11 - len(glyph[0]) // 2, 7 - len(glyph) // 2
    c.art(gx, gy, glyph, v=0)
    return c


def page(badge):
    """a document: a white page, its folded corner solid, a black badge
    for its kind, a dithered foot"""
    c = C(24, 21)
    c.rr(4, 0, 19, 19, 2, fill=0, line=1)
    for y in range(0, 6):                       # the corner folded over: solid
        for x in range(14, 20):
            c.px(x, y, 1 if x - 14 <= y else 0)
    c.px(19, 0, 0)
    c.fill(5, 16, 18, 18, HALF)                 # the foot
    c.h(5, 18, 15, 1)
    c.art(11 - len(badge[0]) // 2, 9 - len(badge) // 2, badge, v=1)
    return c


PEN = [".........##.",
       "........####",
       ".......####.",
       "......####..",
       ".....####...",
       "....####....",
       "...####.....",
       "..####......",
       ".###........",
       "##.........."]
CALC = ["#########",
        "#.......#",
        "#########",
        "#########",
        "##.##.###",
        "#########",
        "##.##.###",
        "#########",
        "##.##.###",
        "#########"]
CALC = ["#########",
        "##.....##",
        "#########",
        "#.#.#.#.#",
        "#########",
        "#.#.#.#.#",
        "#########",
        "#.#.#.#.#",
        "#########"]
NOTE = [".#.#.#.#.",
        "#########",
        "#.......#",
        "#.#####.#",
        "#.......#",
        "#.####..#",
        "#.......#",
        "#.#####.#",
        "#########"]
CAT = ["#.........#",
       "##.......##",
       "###.....###",
       "###########",
       "##..###..##",
       "###########",
       "#####.#####",
       ".####.####.",
       "..#######..",
       "....###...."]
GEAR = ["....#....",
        ".#.###.#.",
        "..#####..",
        ".##...##.",
        "###...###",
        ".##...##.",
        "..#####..",
        ".#.###.#.",
        "....#...."]
B_SONG = ["....##",
          "...###",
          "...#.#",
          "...#..",
          "...#..",
          ".###..",
          "####..",
          ".##..."]
B_TEXT = ["#########",
          ".........",
          "#######..",
          ".........",
          "########.",
          ".........",
          "#####...."]
B_FONT = ["..#.......",
          ".###......",
          ".#.#..###.",
          "##.##...##",
          "#####.####",
          "##.##.#.##",
          "##.##.####"]


def folder():
    c = C(24, 21)
    c.rr(1, 1, 10, 6, 2, fill=1, line=1)                        # the tab, solid
    ins = c.rr(1, 4, 22, 18, 2, fill=lambda x, y: HALF(x, y), line=1)
    c.rr(1, 7, 22, 18, 2, fill=lambda x, y: HALF(x, y), line=1)
    c.h(2, 21, 8, 1)
    return c


def trash():
    c = C(24, 21)
    c.rr(8, 0, 15, 3, 1, fill=0, line=1)                        # the handle
    c.rr(2, 2, 21, 5, 1, fill=1, line=1)                        # the lid, solid
    def body(x, y):
        return 4 <= y <= 19 and 4 + (y - 6) // 6 <= x <= 19 - (y - 6) // 6
    for y in range(6, 20):
        for x in range(3, 21):
            if body(x, y):
                edge = not (body(x - 1, y) and body(x + 1, y) and body(x, y + 1) and (y > 6))
                c.px(x, y, 1 if edge else HALF(x, y))
    for x in (8, 12, 16):                                       # the ribs, white
        c.v(x if x != 16 else 15, 8, 17, 0)
    return c


def printer():
    c = C(24, 21)
    c.rr(6, 0, 17, 7, 1, fill=0, line=1)                        # the paper
    c.h(8, 15, 2); c.h(8, 13, 4)
    c.rr(1, 6, 22, 15, 2, fill=1, line=1)                       # the body, solid
    c.h(3, 20, 9, 0)
    c.px(19, 12, 0); c.px(17, 12, 0)
    c.rr(4, 13, 19, 19, 1, fill=lambda x, y: HALF(x, y), line=1)  # the tray, dithered
    return c


def hdd(sel=False):
    c = C(24, 21)
    c.rr(0, 5, 21, 16, 3, fill=1, line=1)
    c.fill(2, 11, 19, 14, lambda x, y: HALF(x, y))
    c.h(3, 13, 8, 0)
    c.h(17, 18, 8, 0)
    return c


def drive525():
    c = C(24, 21)
    c.rr(0, 1, 21, 19, 3, fill=lambda x, y: HALF(x, y), line=1)  # the disk's jacket, dithered
    c.rr(2, 3, 12, 8, 1, fill=0, line=1)                         # the label
    c.h(4, 9, 5)
    c.rr(8, 8, 14, 14, 2, fill=0, line=1)                        # the hub
    c.rr(10, 10, 12, 12, 0, fill=1, line=1)
    c.rr(10, 15, 12, 19, 1, fill=1, line=1)                      # the head slot, solid
    return c


def drive35():
    c = C(24, 21)
    ins = c.rr(0, 0, 21, 19, 2, fill=0, line=1)
    for k in range(3):                                           # the clipped corner
        for x in range(21 - 2 + k, 22): c.px(x, k, 0)
        c.px(21 - 2 + k, k, 1)
    c.fill(5, 0, 15, 7, 1)                                       # the shutter, solid
    c.fill(10, 2, 12, 5, 0)
    c.rr(3, 10, 18, 19, 1, fill=lambda x, y: HALF(x, y), line=1)  # the label, dithered
    c.fill(5, 12, 15, 13, 0)
    return c


def mini_glyph(name):
    """the 12 x 11 icons of Settings' list"""
    G = {
        "Drives": ["############", "#..........#", "#.####..##.#", "#..........#", "############",
                   "#..........#", "#.####..##.#", "#..........#", "############"],
        "Memory": [".#.#.#.#.#..", "###########.", "#.........#.", "#.##.##.#.#.", "#.........#.",
                   "###########.", ".#.#.#.#.#.."],
        "Clock": ["...#####....", "..#.....#...", ".#...#...#..", ".#...#...#..", ".#...###.#..",
                  ".#.......#..", "..#.....#...", "...#####...."],
        "Display": ["###########.", "#.........#.", "#.#######.#.", "#.#######.#.", "#.........#.",
                    "###########.", "....###.....", "..#######..."],
        "Keyboard": ["############", "#.#.#.#.#.##", "############", "##.#.#.#.#.#", "############",
                     "#..######..#", "############"],
        "Mouse": ["....##......", ".....#......", "..######....", ".#..#...#...", ".#..#...#...",
                  ".########...", ".#......#...", ".#......#...", "..######...."],
        "Multi-Pak": ["#.##.##.##..", "#.##.##.##..", "#.##.##.##..", "##########..", "#........#..",
                      "##########.."],
        "Sound": ["....#.......", "...##..#....", "####...#.#..", "####.#.#.#..", "####...#.#..",
                  "...##..#....", "....#......."],
        "Speech": ["..######....", ".#......#...", "#..#..#..#..", "#........#..", ".#......#...",
                   "..##.###....", "...#.......", "...#......."],
        "Printer": ["...#####....", "...#...#....", ".#########..", "#.........#.", "#.......#.#.",
                    "###########.", "..#######..."],
    }
    return G[name]


# ---- the third draft's icons (agreed 2026-11-13), the CoCo 3's drawn in one
# bit, by a table (ONE): light colours white, dark ones and lines black, the
# middle ones a half pattern. A chosen icon keeps its picture; its label goes black. The icon's own shape decides what is outside.
import importlib.util as _ilu
_sp = _ilu.spec_from_file_location("look_coco3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "look_coco3.py"))
_L3 = _ilu.module_from_spec(_sp); _sp.loader.exec_module(_L3)


# each colour in one bit: 1 black, 0 white, h half (a pattern only for the
# middle colours; lines and dark edges black, light faces white)
ONE = {"K": "1", "W": "0", "L": "0", "D": "1", "Y": "0", "S": "0", "G": "0", "O": "h", "R": "h",
       "T": "h", "M": "h", "P": "h", "Q": "h", "E": "1", "N": "1", "B": "1"}


def one_bit(grid):
    """a CoCo 3 icon (colour letters, None outside) as a C canvas and its mask"""
    c = C(24, 21)
    mask = [[False] * 24 for _ in range(21)]
    for y in range(21):
        for x in range(24):
            k = grid[y][x]
            if k is None: continue
            mask[y][x] = True
            t = ONE.get(k, "1")
            v = 1 if t == "1" else (0 if t == "0" else (x + y) & 1)
            c.px(x, y, v)
    c.mask = mask
    return c


I1 = {k: one_bit(v) for k, v in _L3.icons(16).items()}


# ----------------------------------------------------------------- the parts
W, H = 256, 192
DESK = lambda x, y: 1 if (x % 8 in (0, 1) and y % 8 in (0, 1)) else 0   # (3rd draft) a woven pattern


def stripes(c, x0, x1, y0, y1, v=0):
    """the tiger-stripe accent: diagonal stripes, tapering"""
    for k, x in enumerate(range(x0, x1, 6)):
        for y in range(y0, y1 + 1):
            d = y - y0
            for t in range(2 if k % 2 == 0 else 3):
                c.px(x + d + t - (y1 - y0), y, v)


def menubar(c, items, clock):
    c.fill(0, 0, W - 1, 11, 1)                                 # solid black
    mark(c, 3, 2, v=0)
    x = 16
    for t in items:
        x = c.text(x, 8, t, v=0) + 7
    cw = c.tw(clock) + 8
    c.rr(W - cw - 3, 1, W - 3, 10, 2, fill=0, line=0)           # the clock on a white pill
    c.text(W - cw + 1, 8, clock, v=1)
    for x in range(W):
        c.px(x, 12, x & 1)                                     # a dithered edge


def mark(c, x, y, v=1):
    """TIGER's mark: a tiger's head, ears and stripes"""
    art = ["##.....##",
           "#########",
           "#.#####.#",
           "##.###.##",
           "#########",
           ".##.#.##.",
           "..#####..",
           "...###..."]
    for j, r in enumerate(art):
        for i, ch in enumerate(r):
            if ch == "#": c.px(x + i, y + j, v)


def window(c, x0, y0, x1, y1, title, path=None, status=None, scroll=True):
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    # the title bar: solid black, rounded on top, the stripes at its right end
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    stripes(c, x1 - 40, x1 - 6, y0 + 2, y0 + 10, v=0)
    # close: a white rounded pill with a dash
    c.rr(x0 + 4, y0 + 3, x0 + 13, y0 + 9, 2, fill=0, line=0)
    c.h(x0 + 6, x0 + 11, y0 + 6, 1)
    c.text(x0 + 18, y0 + 8, title, v=0, bold=True)
    y = y0 + 12
    if path:
        c.fill(x0 + 1, y, x1 - 1, y + 10, 0)                  # the path bar: plain (3rd draft)
        c.rr(x0 + 4, y + 1, x0 + 13, y + 9, 2, fill=0, line=1)  # back
        c.h(x0 + 6, x0 + 11, y + 5); c.px(x0 + 7, y + 4); c.px(x0 + 7, y + 6); c.px(x0 + 8, y + 3); c.px(x0 + 8, y + 7)
        pw = c.tw(path) + 8
        c.rr(x0 + 17, y + 1, x0 + 17 + pw, y + 9, 2, fill=0, line=1)
        c.text(x0 + 21, y + 7, path)
        c.h(x0, x1, y + 11)
        y += 12
    yb = y1
    if status:
        yb = y1 - 10
        c.h(x0, x1, yb)
        c.fill(x0 + 1, yb + 1, x1 - 1, y1 - 1, lambda x, yy: 1 if ins(x, yy) else 0)   # solid foot
        c.text(x0 + 6, y1 - 3, status, v=0)
    if scroll:
        sx = x1 - 8
        c.fill(sx, y + 1, x1 - 2, yb - 2, 0)
        c.fill(sx + 2, y + 2, x1 - 4, yb - 3, QTR)                         # a slim dotted track
        c.rr(sx + 1, y + 8, x1 - 3, y + 26, 2, fill=1, line=1)            # the thumb: solid
    return y


def pill_label(c, cx, y, t, sel=False):
    tw = c.tw(t)
    x0 = cx - tw // 2
    if sel:
        c.rr(x0 - 4, y - 7, x0 + tw + 3, y + 3, 2, fill=1, line=1)
        c.text(x0, y, t, v=0)
    else:
        c.rr(x0 - 3, y - 7, x0 + tw + 2, y + 3, 2, fill=0, line=0)
        c.text(x0, y, t)


def button(c, x0, y0, w, t, default=False):
    x1, y1 = x0 + w, y0 + 12
    ins = c.rr(x0, y0, x1, y1, 3, fill=1 if default else 0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 1)
    tw = c.tw(t, bold=default)
    c.text((x0 + x1) // 2 - tw // 2 + 1, y0 + 8, t, v=0 if default else 1, bold=default)


def pointer(c, x, y):
    art = ["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....",
           "#ooooo#...", "#oooooo#..", "#ooo####..", "#o#o#.....", "##.#o#....", "....#o#...", ".....#...."]
    for j, r in enumerate(art):
        for i, ch in enumerate(r):
            if ch == "#": c.px(x + i, y + j, 1)
            elif ch == "o": c.px(x + i, y + j, 0)


# ----------------------------------------------------------------- screens
def desktop(menu=False):
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Fri 2:01")
    # the drive shelf at the right: a solid rounded panel, the drives on it
    sx0 = 214
    ins = c.rr(sx0, 18, W - 3, 132, 4, fill=1, line=1)
    c.shadow_of(ins, sx0, 18, W - 3, 132, 2)
    for k, (ic, name, sel) in enumerate(((I1["5.25"], "A", False), (I1["3.5"], "B", False), (I1["Hard"], "C", True))):
        y = 22 + k * 37
        cx = sx0 + 20
        if sel:
            c.rr(sx0 + 3, y - 2, W - 6, y + 34, 3, fill=0, line=0)
        c.blit(cx - 11, y, ic, shadow=False)
        nm = ["TIGER", "Music", "Hard"][k]
        t = name + ": " + nm
        tw = c.tw(t, F4)
        c.text(cx - tw // 2, y + 30, t, v=1 if sel else 0, f=F4)
    # the window
    x0, y0, x1, y1 = 5, 18, 206, 150
    yc = window(c, x0, y0, x1, y1, "Hard Disk", path="/USER", status="8 files      12.4M free")
    files = [(I1["TigerWRITE"], "TigerWRITE", False), (I1["Letter"], "Letter", True), (I1["Notepad"], "Notepad", False),
             (I1["Games"], "Games", False), (I1["BACH.SNG"], "BACH.SNG", False), (I1["Roma"], "Roma", False),
             (I1["Calculator"], "Calculator", False), (I1["Tora"], "Tora", False)]
    for i, (ic, name, sel) in enumerate(files):
        cx = x0 + 25 + (i % 4) * 45
        iy = yc + 6 + (i // 4) * 42
        c.blit(cx - 12, iy, ic)
        pill_label(c, cx, iy + 30, name, sel)
    # printer and trash, one line along the bottom
    c.blit(10, 158, I1["Printer"])
    pill_label(c, 22, 186, "Printer")
    c.blit(226, 158, I1["Trash"])
    pill_label(c, 238, 186, "Trash")
    if menu:
        cx = x0 + 25 + 45
        mx0, my0 = cx - 4, yc + 16
        items = ["open", "print", "info", "duplicate", "rename", "delete"]
        mw, my1 = 64, my0 + 6 + 10 * len(items)
        ins = c.rr(mx0, my0, mx0 + mw, my1, 3, fill=0, line=1)
        c.shadow_of(ins, mx0, my0, mx0 + mw, my1, 2)
        for k, t in enumerate(items):
            ty = my0 + 10 + 10 * k
            if k == 0:
                c.rr(mx0 + 2, ty - 7, mx0 + mw - 2, ty + 2, 2, fill=1, line=1)
                c.text(mx0 + 7, ty, t, v=0)
            else:
                c.text(mx0 + 7, ty, t)
            if k in (0, 3):
                c.fill(mx0 + 4, ty + 4, mx0 + mw - 4, ty + 4, HALF)
        pointer(c, mx0 + 34, my0 + 7)
    else:
        pointer(c, 150, 162)
    return c


def settings():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Fri 2:01")
    x0, y0, x1, y1 = 4, 17, 249, 185
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    stripes(c, x1 - 40, x1 - 6, y0 + 2, y0 + 10, v=0)
    c.rr(x0 + 4, y0 + 3, x0 + 13, y0 + 9, 2, fill=0, line=0)
    c.h(x0 + 6, x0 + 11, y0 + 6, 1)
    c.text(x0 + 18, y0 + 8, "Settings", v=0, bold=True)
    # the category list: a dithered side panel, the chosen one a solid pill
    lx1 = x0 + 68
    c.fill(x0 + 1, y0 + 12, lx1, y1 - 1, lambda x, y: (QTR(x, y)) if ins(x, y) else 0)
    c.v(lx1, y0 + 12, y1 - 1)
    cats = ["Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Multi-Pak", "Sound", "Speech", "Printer"]
    yy = y0 + 15
    for t in cats:
        sel = t == "Speech"
        if sel:
            c.rr(x0 + 3, yy - 1, lx1 - 3, yy + 11, 3, fill=1, line=1)
        else:
            c.rr(x0 + 3, yy - 1, lx1 - 3, yy + 11, 3, fill=0, line=0)
        c.art(x0 + 6, yy, mini_glyph(t), v=0 if sel else 1)
        c.text(x0 + 21, yy + 8, t, v=0 if sel else 1)
        yy += 15
    # the page and its tabs
    px0, py0, px1 = lx1 + 5, y0 + 16, x1 - 5
    tabs = ["Voice", "Words", "Device"]
    tx = px0
    for k, t in enumerate(tabs):
        on = k == 0
        w = c.tw(t, bold=on) + 12
        c.rr(tx, py0, tx + w, py0 + 11, 3, fill=1 if on else (lambda x, y: QTR(x, y)), line=1)
        if not on:
            c.rr(tx + 3, py0 + 2, tx + w - 3, py0 + 9, 2, fill=0, line=0)
        c.text(tx + 6, py0 + 8, t, v=0 if on else 1, bold=on)
        tx += w + 3
    c.text(px1 - c.tw("1/3", F4), py0 + 7, "1/3", f=F4)
    c.h(px0, px1, py0 + 13)
    cy = py0 + 27
    c.text(px0, cy, "Voice")
    seg = [("Male", True), ("Female", False)]                  # a segmented control
    sx = px0 + 42
    for t, on in seg:
        w = c.tw(t) + 12
        c.rr(sx, cy - 8, sx + w, cy + 3, 3, fill=1 if on else 0, line=1)
        c.text(sx + 6, cy, t, v=0 if on else 1)
        sx += w - 1
    def slider(y, label, pos, lo, hi):
        c.text(px0, y, label)
        a, b = px0 + 42, px1 - 2
        c.rr(a, y - 4, b, y - 1, 1, fill=0, line=1)
        k = a + int((b - a) * pos)
        c.fill(a + 1, y - 3, k, y - 2, 1)
        ins2 = c.rr(k - 4, y - 7, k + 4, y + 2, 3, fill=0, line=1)
        c.v(k, y - 5, y, 1)
        c.text(a, y + 9, lo, f=F4); c.text(b - c.tw(hi, F4), y + 9, hi, f=F4)
    slider(cy + 22, "Speed", 0.55, "slow", "fast")
    slider(cy + 47, "Pitch", 0.35, "low", "high")
    c.text(px0, cy + 72, "Try")
    c.rr(px0 + 42, cy + 63, px1 - 2, cy + 75, 3, fill=0, line=1)
    c.text(px0 + 47, cy + 72, "Hello, I am TIGER.")
    c.v(px0 + 47 + c.tw("Hello, I am TIGER.") + 1, cy + 65, cy + 73)
    button(c, px0 + 42, cy + 81, 44, "Say it")
    c.text(px0 + 92, cy + 89, "CoCo DAC", f=F4)
    # the box's buttons, on a dithered foot
    button(c, x1 - 108, y1 - 17, 48, "Cancel")
    button(c, x1 - 55, y1 - 17, 48, "OK", default=True)
    pointer(c, px0 + 74, cy + 87)
    return c


def sheet():
    """the icon set, at 4x"""
    icons = list(I1.items())
    c = C(8 * 46 + 4, 2 * 40 + 4)
    for i, (n, ic) in enumerate(icons):
        x, y = 14 + (i % 8) * 46, 4 + (i // 8) * 40
        c.blit(x, y, ic)
        tw = c.tw(n, F4)
        c.text(x + 12 - tw // 2, y + 31, n, f=F4)
    return c


if __name__ == "__main__":
    desktop().save(HERE + "/tiger-look2-desktop.png")
    desktop(menu=True).save(HERE + "/tiger-look2-filemenu.png")
    settings().save(HERE + "/tiger-look2-settings.png")
    sheet().save(HERE + "/tiger-look2-icons.png", scale=4)
    print("ok")
