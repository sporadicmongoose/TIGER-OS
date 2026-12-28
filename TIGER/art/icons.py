#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""The deskTop's own icons, 24x21 (GEOS's icon size), at full resolution:
one-pixel strokes and real detail (2026-11-01), for the black-and-white
RG6 screen (256 x 192), TIGER's default. Applications sit in a frame with a drop
shadow, documents are a page with a folded corner (Apple II GEOS's way).
Own drawings. The earlier two-pixel set is kept in art/icons_2px.py for the
artifact-colour experiment.

Writes apps/desktop/dticons.inc (only the icons the deskTop itself draws:
DESK_ICONS); tools/mkdsk.py takes any icon here for a file's header.
--png FILE writes a preview sheet (4x)."""
import sys

W, H = 24, 21


class C:
    """a 24 x 21 one-bit canvas"""
    def __init__(self):
        self.p = [[0] * W for _ in range(H)]

    def px(self, x, y, v=1):
        if 0 <= x < W and 0 <= y < H:
            self.p[y][x] = v

    def h(self, x0, x1, y, v=1):
        for x in range(x0, x1 + 1):
            self.px(x, y, v)

    def v(self, x, y0, y1, v=1):
        for y in range(y0, y1 + 1):
            self.px(x, y, v)

    def rect(self, x0, y0, x1, y1, v=1):
        self.h(x0, x1, y0, v); self.h(x0, x1, y1, v)
        self.v(x0, y0, y1, v); self.v(x1, y0, y1, v)

    def fill(self, x0, y0, x1, y1, v=1):
        for y in range(y0, y1 + 1):
            self.h(x0, x1, y, v)

    def grey(self, x0, y0, x1, y1, ph=0):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, (x + y + ph) & 1)

    def line(self, x0, y0, x1, y1, v=1):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        e = dx + dy
        while True:
            self.px(x0, y0, v)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * e
            if e2 >= dy:
                e += dy; x0 += sx
            if e2 <= dx:
                e += dx; y0 += sy

    def ellipse(self, cx, cy, rx, ry, v=1, fill=None):
        """outline (and, with fill= 0/1/'grey', inside) of an ellipse"""
        import math
        for y in range(cy - ry, cy + ry + 1):
            d = 1 - ((y - cy) / ry) ** 2
            if d < 0:
                continue
            w = rx * math.sqrt(d)
            x0, x1 = round(cx - w), round(cx + w)
            if fill is not None:
                for x in range(x0 + 1, x1):
                    self.px(x, y, ((x + y) & 1) if fill == "grey" else fill)
            self.px(x0, y, v); self.px(x1, y, v)
        for x in range(cx - rx, cx + rx + 1):
            d = 1 - ((x - cx) / rx) ** 2
            if d < 0:
                continue
            hgt = ry * math.sqrt(d)
            self.px(x, round(cy - hgt), v); self.px(x, round(cy + hgt), v)

    def art(self, x, y, rows, clear=False):
        """ASCII: # black, o white (cleared), anything else left alone"""
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    self.px(x + i, y + j, 1)
                elif ch == "o" or (clear and ch == "."):
                    self.px(x + i, y + j, 0)

    def text(self, x, y, s, v=1):
        """the 3 x 5 digits and a few letters"""
        for ch in s:
            g = FONT35[ch]
            for j, r in enumerate(g):
                for i, b in enumerate(r):
                    if b == "#":
                        self.px(x + i, y + j, v)
            x += len(g[0]) + 1

    def rows(self):
        return ["".join("#" if b else "." for b in r) for r in self.p]


FONT35 = {
    "0": ["###", "#.#", "#.#", "#.#", "###"],
    "1": [".#", "##", ".#", ".#", ".#"],
    "2": ["###", "..#", "###", "#..", "###"],
    "3": ["###", "..#", ".##", "..#", "###"],
    "4": ["#.#", "#.#", "###", "..#", "..#"],
    "5": ["###", "#..", "###", "..#", "###"],
    "6": ["###", "#..", "###", "#.#", "###"],
    "7": ["###", "..#", "..#", ".#.", ".#."],
    "8": ["###", "#.#", "###", "#.#", "###"],
    "9": ["###", "#.#", "###", "..#", "###"],
    ".": [".", ".", ".", ".", "#"],
    "A": [".#.", "#.#", "###", "#.#", "#.#"],
    "b": ["#..", "#..", "##.", "#.#", "##."],
    ">": ["#..", ".#.", "..#", ".#.", "#.."],
    "_": ["...", "...", "...", "...", "###"],
    "O": ["###", "#.#", "#.#", "#.#", "###"],
    "S": ["###", "#..", "###", "..#", "###"],
    "B": ["##.", "#.#", "##.", "#.#", "##."],
    "D": ["##.", "#.#", "#.#", "#.#", "##."],
    "T": ["###", ".#.", ".#.", ".#.", ".#."],
    "I": ["###", ".#.", ".#.", ".#.", "###"],
    "N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
    "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
}


def framed():
    """an application: TIGER's rounded window shape with its 1-pixel shadow
    (0.532; was a square frame with a 1-pixel drop shadow); the drawing
    goes inside x 2..20, y 2..17"""
    c = C()
    roundframe(c, 0, 0, 22, 19)
    return c


def roundframe(c, l, t, r, b):
    """TIGER's window shape at icon size (0.532, docs/ui-design.md): rounded
    corners (2-pixel, as the dialog buttons') and a 1-pixel shadow of the
    same shape, white inside"""
    c.fill(l + 1, t + 1, r - 1, b - 1, 0)
    c.h(l + 2, r - 2, t); c.h(l + 2, r - 2, b)
    c.v(l, t + 2, b - 2); c.v(r, t + 2, b - 2)
    for X, Y in ((l + 1, t + 1), (r - 1, t + 1), (l + 1, b - 1), (r - 1, b - 1)):
        c.px(X, Y)
    c.v(r + 1, t + 3, b - 1); c.h(l + 3, r - 1, b + 1); c.px(r, b)


def drop_shadow(c):
    """TIGER's 1-pixel shadow for an object (0.534: the Trash, the printer):
    the icon's silhouette moved 1 right and 1 down, wherever it lands outside"""
    ext = [[False] * W for _ in range(H)]
    todo = [(x, y) for x in range(W) for y in (0, H - 1)] + [(x, y) for y in range(H) for x in (0, W - 1)]
    while todo:
        x, y = todo.pop()
        if 0 <= x < W and 0 <= y < H and not ext[y][x] and not c.p[y][x]:
            ext[y][x] = True
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    for y in range(1, H):
        for x in range(1, W):
            if ext[y][x] and not ext[y - 1][x - 1]:
                c.p[y][x] = 1


def words(c, x0, x1, y, seed):
    """a line of text: short words, one-pixel gaps"""
    lens = [3, 2, 4, 1, 3, 5, 2, 3, 4, 2]
    x, i = x0, seed
    while x <= x1:
        n = lens[i % len(lens)]
        c.h(x, min(x + n - 1, x1), y)
        x += n + 2
        i += 1


def page(c, x0, y0, x1, y1, fold=4, shadow=False):
    """a page with its top right corner folded over; shadow: TIGER's
    1-pixel shadow at its right and bottom (0.533, a document on its own)"""
    if shadow:
        c.v(x1 + 1, y0 + fold + 1, y1 + 1); c.h(x0 + 1, x1 + 1, y1 + 1)
    c.h(x0, x1 - fold, y0)
    c.v(x0, y0, y1)
    c.h(x0, x1, y1)
    c.v(x1, y0 + fold, y1)
    c.line(x1 - fold, y0, x1, y0 + fold)
    c.v(x1 - fold, y0, y0 + fold)
    c.h(x1 - fold, x1, y0 + fold)


def disk(c, x, y, w, h):
    """a small 3.5-inch disk: corner clipped, shutter, label"""
    c.fill(x, y, x + w - 1, y + h - 1, 0)
    c.rect(x, y, x + w - 1, y + h - 1)
    c.px(x + w - 1, y, 0); c.px(x + w - 2, y + 1)
    c.fill(x + 2, y, x + w - 4, y + 3)
    c.fill(x + w - 5, y + 1, x + w - 5, y + 2, 0)
    c.rect(x + 2, y + h - 4, x + w - 3, y + h - 1)


def disk35(c, x, y, label=True):
    """a 3.5-inch disk, 13 x 13 at x, y: shutter at the top, label below"""
    c.rect(x, y, x + 12, y + 12)
    c.px(x + 12, y, 0)
    c.px(x + 11, y + 1)
    c.fill(x + 3, y, x + 9, y + 4)          # the shutter
    c.fill(x + 7, y + 1, x + 8, y + 3, 0)   # its window
    if label:
        c.rect(x + 2, y + 6, x + 10, y + 12)
        c.h(x + 4, x + 8, y + 8)
        c.h(x + 4, x + 7, y + 10)


ICONS = {}

# --- documents ---------------------------------------------------------
c = C()
page(c, 4, 0, 18, 19, 5, shadow=True)
for i, y in enumerate((7, 9, 11, 13, 15, 17)):
    words(c, 7, 16 if y > 6 else 12, y, i)
c.h(7, 12, 3); c.h(7, 11, 5)
ICONS["doc"] = c.rows()

# --- a font file (GEOS type FONT): a page with a large "A" and a small "a"
c = C()
page(c, 4, 0, 18, 19, 5, shadow=True)
c.line(6, 16, 9, 7); c.line(7, 16, 10, 7)       # A, 2 px strokes
c.line(10, 7, 12, 16); c.line(9, 7, 11, 16)
c.h(8, 11, 13)
c.h(14, 16, 11); c.px(17, 12)                   # a
c.h(14, 16, 13); c.px(13, 14); c.px(13, 15)
c.h(14, 17, 16); c.v(17, 12, 16)
ICONS["font"] = c.rows()

# --- folder (0.533: rounded corners and TIGER's 1-pixel shadow) --------
c = C()
c.h(2, 8, 2); c.px(1, 3); c.px(9, 3)   # the tab
c.h(10, 20, 4); c.px(21, 5)            # the top, its corner rounded
c.v(0, 4, 17); c.v(22, 6, 17)          # the sides
c.px(1, 18); c.h(2, 20, 19); c.px(21, 18)   # the bottom, rounded
c.h(1, 21, 7)                          # the front flap's top edge
c.v(23, 7, 18); c.px(22, 19); c.h(3, 21, 20)   # the shadow
ICONS["folder"] = c.rows()

# --- trash (redrawn 2026-11-02, the old one looked like a
# scribble beside the 1-pixel set): a lid with a handle, a tapered can,
# straight ribs, a rim under the lid; 0.534: rounded lid ends, one row
# shorter and TIGER's 1-pixel shadow
def can(c):
    c.line(3, 6, 5, 19); c.line(20, 6, 18, 19)    # the can, tapering
    c.h(4, 19, 7)                                 # its rim
    c.h(6, 17, 19)                                # its bottom
    for x in (7, 10, 13, 16):
        c.v(x, 9, 17)                             # the ribs

c = C()
c.h(9, 14, 0); c.v(8, 1, 2); c.v(15, 1, 2)    # the handle
c.h(3, 20, 2); c.h(2, 21, 3); c.h(3, 20, 5)   # the lid: top, edge, under,
c.px(2, 2, 0); c.px(1, 4); c.px(22, 4)        #   its ends rounded
can(c)
drop_shadow(c)
ICONS["trash"] = c.rows()

# --- trash, full (2026-11-07: an "empty" and a "full" icon, the
# same size; no lid on the full one, paper out of the top where it was):
# the empty can's body exactly, crumpled paper heaped over its rim
c = C()
def wad(pts, crease):                         # crumpled paper: straight
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):  #   edges at odd angles and a
        c.line(x0, y0, x1, y1)                #   crease (the round
    c.line(*crease)                           #   ones looked like pistachios)
wad([(3, 6), (3, 3), (6, 2), (8, 4)], (5, 3, 6, 5))
wad([(8, 5), (9, 1), (12, 0), (15, 2), (14, 6)], (11, 1, 12, 4))
wad([(15, 2), (18, 2), (20, 4), (20, 6)], (17, 3, 18, 5))
can(c)
drop_shadow(c)
ICONS["trashfull"] = c.rows()

# --- printer (0.534: 23 wide, its corners rounded, TIGER's shadow) -------
c = C()
c.rect(5, 0, 17, 8)                   # paper going in at the back
words(c, 7, 15, 2, 0); words(c, 7, 15, 4, 3); words(c, 7, 13, 6, 5)
c.art(0, 8, [
    "..###################..",
    ".#...................#.",
    "#.....................#",
    "#.###################.#",
    "#.#.................#.#",
    "#.###################.#",
    "#.....................#",
    "#..............#.#.##.#",
    "#.....................#",
    "#######################",
    ".#...................#.",
    "..###################..",
], clear=True)
drop_shadow(c)
ICONS["printer"] = c.rows()

# --- applications ------------------------------------------------------
c = framed()                            # geoWrite: a page and a pen
page(c, 3, 2, 14, 17, 3)
for i, y in enumerate((6, 8, 10, 12, 14)):
    words(c, 5, 12, y, i + 2)
c.h(5, 9, 4)
c.line(19, 3, 12, 10); c.line(20, 4, 13, 11)
c.line(19, 3, 20, 4)
c.line(12, 10, 11, 12); c.line(13, 11, 11, 12)
c.px(18, 5, 0); c.px(17, 6, 0)
c.fill(19, 4, 19, 4)
ICONS["write"] = c.rows()

c = framed()                            # geoPaint: a palette and a brush
c.ellipse(9, 11, 8, 6)
c.ellipse(14, 14, 1, 1, fill=0)           # the thumb hole
c.ellipse(5, 9, 2, 1, fill=1)             # paints: black, grey, white
c.ellipse(10, 8, 2, 1, fill="grey")
c.ellipse(5, 13, 2, 1)
c.ellipse(10, 14, 1, 1, fill=1)
c.line(21, 2, 17, 7); c.line(21, 3, 18, 7); c.px(20, 2)
c.fill(15, 8, 17, 9)                      # the ferrule and bristles
c.fill(14, 10, 15, 10); c.px(13, 11); c.px(14, 11); c.px(13, 12)
ICONS["paint"] = c.rows()

c = framed()                            # the Calculator
c.rect(4, 2, 18, 17)
c.rect(6, 4, 16, 10)
c.text(9, 5, "42")
for ky in (12, 15):
    for kx in (6, 9, 12, 15):
        c.fill(kx, ky, kx + 1, ky + 1)

ICONS["calc"] = c.rows()

c = framed()                            # Notepad: a spiral-bound pad
c.rect(4, 4, 18, 17)
c.h(5, 18, 18) if False else None
c.v(19, 5, 18); c.h(5, 19, 18)
for x in (6, 9, 12, 15):
    c.v(x, 2, 5); c.px(x + 1, 2); c.v(x + 1, 6, 6)
    c.px(x, 4, 0)
c.h(4, 18, 5)
for i, y in enumerate((8, 10, 12, 14)):
    words(c, 6, 16 if i < 3 else 11, y, i + 4)
ICONS["notepad"] = c.rows()

c = framed()                            # Terminal: a screen and a keyboard
c.rect(3, 2, 19, 12)
c.fill(5, 4, 17, 10)
c.text(6, 5, ">", 0)
c.text(10, 5, "_", 0)
c.h(9, 13, 13); c.h(7, 15, 14)
c.rect(2, 15, 20, 17)
for x in range(4, 19, 2):
    c.px(x, 16)
ICONS["term"] = c.rows()

c = framed()                            # the deskTop: a screen with a window
c.rect(3, 2, 19, 12)
c.h(4, 18, 4)                             # the menu bar
for x in (5, 8, 11):
    c.h(x, x + 1, 3)
c.rect(5, 6, 13, 11)                      # a window
c.h(6, 12, 7)
c.h(7, 11, 9); c.h(7, 10, 10) if False else None
c.fill(15, 6, 17, 7); c.fill(15, 9, 17, 10)   # icons on the desk
c.h(9, 13, 13); c.h(7, 15, 14)
c.rect(2, 15, 20, 17)
for x in range(4, 19, 2):
    c.px(x, 16)
ICONS["desk"] = c.rows()

c = framed()                            # any other application: a window
c.rect(3, 3, 19, 16)
for y in (4, 6):
    c.h(4, 18, y)
c.fill(5, 4, 7, 6, 0); c.rect(5, 4, 7, 6)
c.h(3, 19, 7)
c.art(8, 9, [
    "...#...",
    "..#.#..",
    ".#.#.#.",
    "#.###.#",
    ".#.#.#.",
    "..#.#..",
    "...#...",
])
ICONS["app"] = c.rows()

# --- the utilities (header icons only) ---------------------------------
c = framed()                            # Drives: two drive faces
for y in (2, 10):
    c.rect(3, y, 19, y + 6)
    c.h(6, 14, y + 3)
    c.fill(16, y + 2, 17, y + 4)
    c.px(5, y + 5)
ICONS["drives"] = c.rows()

c = framed()                            # Disk Copy: a disk onto another
disk(c, 2, 2, 10, 10)
disk(c, 11, 8, 10, 10)
ICONS["diskcopy"] = c.rows()

c = framed()                            # Rename Disk: a label being typed
disk35(c, 5, 2, label=False)
c.fill(6, 8, 16, 18, 0)
c.rect(5, 8, 17, 17)
c.text(7, 11, "Ab")
c.v(15, 10, 16)
ICONS["rename"] = c.rows()

c = framed()                            # Verify Disk: a disk and a tick
disk(c, 2, 2, 11, 12)
for d in (-1, 0, 1, 2):
    c.line(10, 11 + d, 13, 14 + d, 0)
    c.line(13, 14 + d, 20, 4 + d, 0)
for d in (0, 1):
    c.line(11, 11 + d, 13, 13 + d)
    c.line(13, 13 + d, 20, 4 + d)
ICONS["verify"] = c.rows()

c = framed()                            # Format: a bare disk, its tracks
c.art(3, 2, [
    ".....#######.....",
    "...##.......##...",
    "..#...#####...#..",
    ".#..##.....##..#.",
    ".#.#...###...#.#.",
    "#..#..#...#..#..#",
    "#.#..#..#..#..#.#",
    "#.#..#.###.#..#.#",
    "#.#..#..#..#..#.#",
    "#..#..#...#..#..#",
    ".#.#...###...#.#.",
    ".#..##.....##..#.",
    "..#...#####...#..",
    "...##.......##...",
    ".....#######.....",
])
c.fill(10, 8, 12, 10)                     # the hub
ICONS["format"] = c.rows()

c = framed()                            # File Copy: a page to another drive
page(c, 2, 2, 10, 13, 3)
for y in (6, 8, 10):
    c.h(4, 8, y)
c.art(11, 6, [
    "..#..",
    "..##.",
    "#####",
    "..##.",
    "..#..",
])
disk(c, 13, 8, 8, 9)
ICONS["filecopy"] = c.rows()

c = framed()                            # System Info: a chip and an "i"
c.rect(5, 4, 15, 14)                      # the chip
for y in range(6, 14, 2):
    c.h(3, 4, y); c.h(16, 17, y)          # its legs
for x in range(7, 14, 2):
    c.v(x, 2, 3); c.v(x, 15, 16)
c.fill(5, 4, 15, 14)                      # black, a white "i" on it
c.px(10, 6, 0)
c.v(10, 8, 12, 0); c.px(9, 8, 0); c.h(9, 11, 12, 0)
ICONS["sysinfo"] = c.rows()

c = framed()                            # (2026-12-19) Task Manager: a window
c.rect(4, 3, 18, 16)                      #   with a title bar and a live graph
c.fill(4, 3, 18, 5)
pts = ((6, 13), (8, 11), (10, 12), (12, 8), (14, 9), (16, 7))
for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
    c.line(x0, y0, x1, y1)
c.h(6, 16, 14)                            # the graph's base line
ICONS["taskmgr"] = c.rows()

c = framed()                            # Swap Files: a disk, memory in and out
disk(c, 2, 4, 11, 12)
c.art(14, 4, [
    "...#..",
    "..###.",
    ".#####",
    "...#..",
    "...#..",
    "......",
    "..#...",
    "..#...",
    "#####.",
    ".###..",
    "..#...",
])
ICONS["swapset"] = c.rows()

# --- OS-9 files (2026-11-02: files from outside GEOS show as
# their own system's; OS-9 modules carry headers, so the kind is known) ---
def os9band(c, x0, x1, y):
    """a black band with "OS9" in white"""
    c.fill(x0, y, x1, y + 6)
    c.text((x0 + x1) // 2 - 5, y + 1, "OS9", 0)

c = C()                                 # OS-9 data: a page, banded
page(c, 4, 0, 18, 19, 5, shadow=True)
os9band(c, 5, 17, 7)
c.h(7, 12, 3)
for i, y in enumerate((15, 17)):
    words(c, 7, 16, y, i + 3)
ICONS["os9file"] = c.rows()

c = framed()                            # OS-9 program module: a shell prompt
os9band(c, 3, 19, 3)
c.rect(3, 3, 19, 16)
c.text(5, 10, ">", 1)
c.text(9, 10, "_", 1)
ICONS["os9prog"] = c.rows()

c = C()                                 # any other OS-9 module: a chip
os9band(c, 6, 17, 1)
c.rect(5, 0, 18, 18)
for y in range(10, 18, 2):
    c.h(2, 4, y); c.h(19, 21, y)
c.fill(9, 11, 14, 15)
ICONS["os9mod"] = c.rows()

# --- RS-DOS files (2026-11-02): by RS-DOS's own four types ---
def band(c, x0, x1, y, s):
    """a black band with S in white, centred"""
    c.fill(x0, y, x1, y + 6)
    w = sum(len(FONT35[ch][0]) + 1 for ch in s) - 1
    c.text((x0 + x1 + 1 - w) // 2, y + 1, s, 0)

c = C()                                 # BASIC program: numbered lines
page(c, 4, 0, 18, 19, 5, shadow=True)
band(c, 5, 17, 6, "BAS")
for i, y in enumerate((14,)):
    c.text(6, y, "10", 1)
    c.h(14, 17, y + 2)
ICONS["rsbas"] = c.rows()

c = C()                                 # data: a page of records
page(c, 4, 0, 18, 19, 5, shadow=True)
band(c, 5, 17, 7, "DAT")
for y in (15, 17):
    for x in range(6, 18, 3):
        c.h(x, x + 1, y)
ICONS["rsdata"] = c.rows()

c = framed()                            # machine language: a program
band(c, 3, 19, 3, "BIN")
c.rect(3, 3, 19, 16)
c.text(6, 11, "101", 1)
c.text(14, 11, "0", 1)
ICONS["rsbin"] = c.rows()

c = C()                                 # text: a page of words
page(c, 4, 0, 18, 19, 5, shadow=True)
band(c, 5, 17, 7, "TXT")
for i, y in enumerate((15, 17)):
    words(c, 7, 16, y, i + 5)
ICONS["rstext"] = c.rows()

c = framed()                            # TIGER's own system modules (0.534;
c.art(4, 2, [                           #   TIGER should have its own
    "......###......",                  #   system icons): a gear
    "......#.#......",
    "..##..#.#..##..",
    "..#.###.###.#..",
    "..##.......##..",
    "...#..###..#...",
    "###..#...#..###",
    "#...#.....#...#",
    "###..#...#..###",
    "...#..###..#...",
    "..##.......##..",
    "..#.###.###.#..",
    "..##..#.#..##..",
    "......#.#......",
    "......###......",
])
ICONS["system"] = c.rows()

c = framed()                            # the Clock panel: a clock face
c.ellipse(11, 10, 7, 7)
for (x, y) in ((11, 4), (11, 16), (5, 10), (17, 10)):
    c.px(x, y)
c.v(11, 6, 10)                            # the hands: 12 and 3 o'clock
c.h(11, 15, 10)
c.px(11, 10)
ICONS["clockset"] = c.rows()

c = framed()                            # the Display panel: a monitor
c.rect(4, 2, 18, 12)
c.fill(6, 4, 9, 6); c.fill(13, 8, 16, 10)   # two colour patches
c.grey(10, 4, 16, 6); c.grey(6, 8, 12, 10)
c.h(9, 13, 13); c.h(7, 15, 14)
c.v(19, 4, 6) if False else None
ICONS["display"] = c.rows()

c = framed()                            # the Keyboard Mouse panel: the four
for (x, y) in ((8, 2), (2, 10), (8, 10), (14, 10)):   # arrow keys, 7 x 7
    c.rect(x, y, x + 6, y + 6)
c.px(11, 4); c.h(10, 12, 5)                 # up
c.h(10, 12, 13); c.px(11, 14)               # down
c.px(4, 13); c.v(5, 12, 14)                 # left
c.px(18, 13); c.v(17, 12, 14)               # right
ICONS["kbdmouse"] = c.rows()

c = framed()                            # the Joystick panel: a CoCo joystick,
c.ellipse(11, 4, 2, 2, fill=1)          #   its knob, stick and square base
c.v(11, 6, 10)                          #   with the fire button
c.rect(3, 11, 19, 16)
c.h(4, 18, 17)
c.fill(15, 12, 17, 13)
ICONS["joystick"] = c.rows()

c = framed()                            # Tora: oneko's striped cat
import os as _os, importlib.util as _ilu  #   (art/tora.py), its head and
_sp = _ilu.spec_from_file_location("tora", _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "tora.py"))
_nk = _ilu.module_from_spec(_sp); _sp.loader.exec_module(_nk)
_ink, _msk = _nk.frame("mati2")         #   shoulders at full size
for _y in range(18):                    # (its columns 9-23 and rows 3-20,
    for _x in range(15):                #   centred in the frame's inside,
        if _ink[3 + _y][9 + _x]:        #   x 1-21, y 1-18)
            c.px(_x + 4, _y + 1)
ICONS["tora"] = c.rows()

c = framed()                            # the Multi-Pak panel (0.548): the
c.rect(2, 12, 20, 17)                   #   Multi-Pak, its four slots, two
for i in range(4):                      #   cartridges standing in them
    c.h(4 + i * 4, 6 + i * 4, 12, 0)
c.rect(4, 3, 6, 12); c.px(5, 5)
c.rect(12, 6, 14, 12); c.px(13, 8)
c.h(4, 18, 15)
ICONS["multipak"] = c.rows()

c = framed()                            # the Sound panel (0.606): a speaker
c.rect(4, 7, 7, 12)                     #   (its box and cone) and the sound
for i in range(5):                      #   coming from it
    c.v(8 + i, 7 - i, 12 + i)
c.v(14, 8, 11)
c.v(16, 6, 13)
c.v(18, 4, 15)
ICONS["sound"] = c.rows()

# (2026-12-22) the Look Book's drawings for the files it shows; the rest stay
# TIGER's own until the Look Book draws them
import os as _os                                          # noqa: E402
sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import lookbook_icons as _lb                              # noqa: E402
for _n in ("doc", "write", "calc", "notepad", "folder", "printer", "trash", "font"):
    ICONS[_n] = _lb.desk(_n)
# the full Trash: the Look Book's can with crumpled paper over its rim
_t = [list(r) for r in ICONS["trash"]]
for _x, _y in ((5, 0), (6, 0), (7, 1), (16, 0), (17, 1), (18, 0), (11, 0)):
    _t[_y][_x] = "#"
ICONS["trashfull"] = ["".join(r) for r in _t]
# desk accessories and the Settings box's panels: the Look Book's default and
# device drawings (art/look_defaults.py, art/look_devices.py)
ICONS["desk"] = _lb.default("deskacc")
for _n, _d in (("kbdmouse", "mouse"), ("joystick", "joystick"), ("clockset", "clock"),
               ("display", "screen")):
    ICONS[_n] = _lb.device(_d)
ICONS["sound"] = _lb.desk("sayplay")
ICONS["drives"] = _lb.drives()[2]
ICONS["tora"] = _lb.desk("tora")
ICONS["music"], ICONS["sayplay"] = _lb.desk("musicapp"), _lb.desk("sayplay")
import look_devices as _lv                                # noqa: E402
ICONS["taskmgr"] = _lb._grid_rows(_lv.TOOLS["taskmgr"]())


def unframed(rows):
    """the Look Book draws programs as objects, not in a framed window: the
    frame and shadow of framed() taken away, the drawing kept"""
    g = [list(r) for r in rows]
    for y in range(H):
        for x in range(W):
            if y in (0, 19, 20) or x in (0, 22, 23) or (x, y) in ((1, 1), (21, 1), (1, 18), (21, 18)):
                g[y][x] = "."
    return ["".join(r) for r in g]


for _n in ("paint", "term", "app", "diskcopy", "rename", "verify", "format", "filecopy",
           "sysinfo", "swapset", "system", "multipak", "os9prog", "rsbin"):
    ICONS[_n] = unframed(ICONS[_n])
ICONS["system"] = _lb.desk("settings")
# (2026-12-28) programs that had a stand-in or an older drawing: art/icons_more.py
import icons_more as _im                                  # noqa: E402
for _n, _d in (("basic", "TigerBASIC"), ("solitaire", "Solitaire"), ("chess", "Chess"), ("commander", "Commander"),
               ("mines", "Minesweeper"), ("paint", "TigerPAINT"), ("term", "TigerSHELL"),
               ("diskutil", "Disk Utilities"), ("install", "Install TIGER")):
    ICONS[_n] = ["".join("#" if c == "K" else "." for c in r) for r in _im.icon(_d, 2)]

# the icons the deskTop module itself carries (dticons.inc)
ICONS["song"] = _lb.rows_of("Song")     # (2026-12-26) files named .SNG
DESK_ICONS = ["doc", "app", "song",
              "trash", "trashfull", "folder", "printer",
              "os9file", "os9prog", "os9mod",
              "rsbas", "rsdata", "rsbin", "rstext"]
# the Settings box's panel icons: in its own module (apps/settings.asm)
SET_ICONS = ["drives", "swapset", "clockset", "display", "kbdmouse", "joystick", "multipak", "sound"]

# --- Disk Utilities' four (2026-11-11: the disk menu's tools in one
# program): a disk and what is done to it
c = C()
disk35(c, 2, 4)
c.fill(13, 5, 21, 7, 0)
c.line(13, 15, 20, 8); c.line(14, 16, 21, 9); c.line(15, 17, 22, 10)   # a pencil
c.line(20, 8, 22, 10); c.px(12, 17); c.px(13, 18); c.px(12, 18); c.px(13, 16); c.px(14, 17)
ICONS["durename"] = c.rows()
c = C()
disk35(c, 1, 1)
c.fill(9, 6, 23, 20, 0)
disk35(c, 10, 7)
ICONS["ducopy"] = c.rows()
c = C()
disk35(c, 2, 4)
c.line(13, 12, 16, 15); c.line(13, 13, 16, 16); c.line(16, 15, 22, 6); c.line(16, 16, 23, 6)  # a tick
ICONS["duverify"] = c.rows()
c = C()
disk35(c, 2, 4, label=False)
c.v(18, 2, 8); c.h(15, 21, 5); c.px(16, 3); c.px(20, 3); c.px(16, 7); c.px(20, 7)   # new: a star
ICONS["duformat"] = c.rows()
c = C()                                 # (0.678) RS-DOS Disk: a 5 1/4"
disk(c, 1, 2, 17, 17)                   #   floppy and a list beside it, an
c.fill(15, 7, 23, 19, 0)                #   RS-DOS disk's files
c.rect(14, 6, 23, 19)
for _y in (9, 12, 15):
    c.h(16, 21, _y)
ICONS["dursdos"] = c.rows()
c = C()                                 # (0.750) Partitions: a hard drive
c.rect(1, 3, 22, 10)                    #   (its box and light) and a bar
c.fill(18, 6, 20, 7)                    #   cut in three below it, as the
c.rect(1, 13, 22, 19)                   #   tool shows a disk
c.fill(2, 14, 9, 18)
c.v(10, 13, 19)
c.v(16, 13, 19)
for _x in range(17, 22, 2):
    for _y in range(14, 19, 2):
        c.px(_x, _y)
ICONS["duparts"] = c.rows()
DU_ICONS = ["durename", "ducopy", "duverify", "duformat", "dursdos", "duparts"]


def emit(name, rows):
    assert len(rows) == H, (name, len(rows))
    out = ["dt_ic_" + name, "                fcb     $80+%d" % (3 * H)]
    for r in rows:
        assert len(r) == W, (name, r, len(r))
        v = int(r.replace("#", "1").replace(".", "0"), 2)
        out.append("                fcb     $%02X,$%02X,$%02X  ; %s" % (v >> 16, v >> 8 & 255, v & 255, r))
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    if "--png" in sys.argv:
        from PIL import Image, ImageDraw
        names = list(ICONS)
        S, PER = int(dict(a.split("=") for a in sys.argv if "=" in a).get("S", 4)), 6
        cols = PER
        rws = (len(names) + PER - 1) // PER
        im = Image.new("RGB", (cols * (W + 8) * S, rws * (H + 8) * S), (170, 170, 170))
        d = ImageDraw.Draw(im)
        for i, n in enumerate(names):
            ox, oy = (i % PER) * (W + 8) + 4, (i // PER) * (H + 8) + 4
            for y, r in enumerate(ICONS[n]):
                for x, ch in enumerate(r):
                    d.rectangle([(ox + x) * S, (oy + y) * S, (ox + x) * S + S - 1, (oy + y) * S + S - 1],
                                fill=(0, 0, 0) if ch == "#" else (255, 255, 255))
        im.save(sys.argv[sys.argv.index("--png") + 1])
    else:
        open("apps/desktop/dticons.inc", "w").write(
            "; SPDX-FileCopyrightText: 2026 The TIGER contributors\n; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception\n; generated by art/icons.py: the deskTop's 24x21 icons (3 bytes x 21 rows)\n\n"
            + "\n".join(emit(n, ICONS[n]) for n in DESK_ICONS))
        open("apps/duicons.inc", "w").write(
            "; SPDX-FileCopyrightText: 2026 The TIGER contributors\n; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception\n; generated by art/icons.py: Disk Utilities' icons (24x21)\n\n"
            + "\n".join(emit(n, ICONS[n]) for n in DU_ICONS))
        open("apps/seticons.inc", "w").write(
            "; SPDX-FileCopyrightText: 2026 The TIGER contributors\n; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception\n; generated by art/icons.py: the Settings box's panel icons (24x21)\n\n"
            + "\n".join(emit(n, ICONS[n]) for n in SET_ICONS))
