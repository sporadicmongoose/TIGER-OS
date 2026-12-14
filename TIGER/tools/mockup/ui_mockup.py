#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""TIGER's new look for 256x192: a mockup (4 screens). Every popup is
measured against the 3K save-under area."""
import os, re, sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = sys.argv[1]
BG, FG = (255, 255, 240), (0, 0, 0)

font = {}
cur = None
for line in open(ROOT + "/fonts/tiger8.txt"):
    line = line.rstrip("\n")
    m = re.match(r"char (\d+)", line)
    if m:
        cur = int(m.group(1)); font[cur] = []
    elif cur is not None and line and set(line) <= set(".#"):
        font[cur].append(line)

icons = {}
name = None
for line in open(ROOT + "/apps/desktop/dticons.inc").readlines() + open(ROOT + "/apps/desktop/dtdrive.inc").readlines():
    m = re.match(r"^(dt_ic_\w+)", line)
    if m:
        name = m.group(1)[6:]; icons[name] = []
    m = re.search(r";\s*([.#]{24})\s*$", line)
    if m and name:
        icons[name].append(m.group(1))


class Scr(dict):
    def __missing__(self, k):
        return 0

    def put(self, x, y, v=1):
        if 0 <= x < 256 and 0 <= y < 192:
            self[x, y] = v

    def tw(self, s, bold=False):
        return sum(len(font.get(ord(c), font[32])[0]) + (1 if bold else 0) for c in s)

    def text(self, x, y, s, bold=False, v=1):
        for c in s:
            g = font.get(ord(c), font[32])
            for r, row in enumerate(g):
                for i, ch in enumerate(row):
                    if ch == "#":
                        for b in ((0, 1) if bold else (0,)):
                            self.put(x + i + b, y + r, v)
            x += len(g[0]) + (1 if bold else 0)
        return x

    def rect(self, x0, y0, x1, y1, v):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, v)

    def frame(self, x0, y0, x1, y1, round_=False):
        for x in range(x0, x1 + 1):
            self.put(x, y0); self.put(x, y1)
        for y in range(y0, y1 + 1):
            self.put(x0, y); self.put(x1, y)
        if round_:
            for (x, y) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
                self.put(x, y, 0)

    def shadow(self, x0, y0, x1, y1, d=2):
        for y in range(y0 + d, y1 + d + 1):
            for x in range(x1 + 1, x1 + d + 1):
                self.put(x, y)
        for y in range(y1 + 1, y1 + d + 1):
            for x in range(x0 + d, x1 + d + 1):
                self.put(x, y)

    def rbox(self, l, t, r, b, fill=0, rad=3, top=True, bottom=True, shadow=1):
        """a rounded box, framed, with a shadow the same shape"""
        cut = {3: [3, 1, 1], 2: [2, 1], 1: [1], 0: []}[rad]
        def inside(x, y):
            for k, c in enumerate(cut):
                if top and y == t + k or bottom and y == b - k:
                    if x < l + c or x > r - c:
                        return False
            return l <= x <= r and t <= y <= b
        if shadow:
            for y in range(t, b + 1):
                for x in range(l, r + 1):
                    if inside(x, y):
                        self.put(x + shadow, y + shadow)
        for y in range(t, b + 1):
            for x in range(l, r + 1):
                if inside(x, y):
                    edge = not all(inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    self.put(x, y, 1 if edge else fill)
        return inside

    def icon(self, x, y, nm, clear=False):
        """the icon; its white outside its outline shows what is under it
        (the inside stays white); clear: the old way, a white box"""
        rows = icons[nm] if isinstance(nm, str) else nm
        h, w = len(rows), len(rows[0])
        out = set()
        stack = [(i, r) for i in range(w) for r in (0, h - 1)] + [(i, r) for r in range(h) for i in (0, w - 1)]
        while stack:
            i, r = stack.pop()
            if 0 <= i < w and 0 <= r < h and (i, r) not in out and rows[r][i] != "#":
                out.add((i, r))
                stack += [(i + 1, r), (i - 1, r), (i, r + 1), (i, r - 1)]
        for r, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == "#":
                    self.put(x + i, y + r, 1)
                elif clear or (i, r) not in out:
                    self.put(x + i, y + r, 0)

    def label(self, cx, y, nm, maxw, rev=False, lo=0, hi=255, left=False):
        """one line, centred on cx, cut with "..." to maxw, kept in lo..hi
        (left: cut from the left, keeping the end)"""
        if left and self.tw(nm) > maxw:
            while nm and self.tw("..." + nm) > maxw:
                k = nm.find("/", 1)          # whole folders at a time
                nm = nm[k:] if k > 0 else nm[1:]
            nm = "..." + nm
        if self.tw(nm) > maxw:
            while nm and self.tw(nm + "...") > maxw:
                nm = nm[:-1]
            nm = nm.rstrip() + "..."
        w = self.tw(nm)
        x = min(max(cx - w // 2, lo + 1), hi - w)
        self.rect(x - 1, y - 1, x + w, y + 7, 1 if rev else 0)
        self.text(x, y, nm, v=0 if rev else 1)

    def image(self):
        im = Image.new("RGB", (256, 192), BG)
        for (x, y), v in self.items():
            if v:
                im.putpixel((x, y), FG)
        return im


def cost(x0, y0, x1, y1, d=1):
    """bytes the save-under area keeps for a box and its shadow"""
    c0, c1 = x0 // 8, min(255, x1 + d) // 8
    return (c1 - c0 + 1) * (min(191, y1 + d) - y0 + 1)


# ---- the parts of the look (the theme)
def desk(s):
    for y in range(12, 192):
        for x in range(256):
            if (y % 4 == 0 and x % 4 == 0) or (y % 4 == 2 and x % 4 == 2):
                s.put(x, y)


def menubar(s, open_=None):
    s.rect(0, 0, 255, 11, 0)
    for x in range(256):
        s.put(x, 11)
    titles = [chr(127), "apps", "file", "folder", "view", "disk", "options"]
    x = 3
    pos = {}
    for t in titles:
        w = s.tw(t)
        pos[t] = (x - 3, x + w + 2)
        if t == open_:
            s.rect(x - 3, 0, x + w + 2, 10, 1)
            s.text(x, 2, t, v=0)
        else:
            s.text(x, 2, t)
        x += w + 7
    clock = "12:02 PM"
    s.text(255 - s.tw(clock) - 3, 2, clock)
    return pos


def button(s, x, y, label, default=False):
    """inside GEOS's 48 x 16 slot at (x, y): a 44 x 13 button"""
    x0, y0, x1, y1 = x + 2, y + 1, x + 45, y + 13
    s.rbox(x0, y0, x1, y1, rad=2, shadow=0)
    if default:
        s.rbox(x0 + 1, y0 + 1, x1 - 1, y1 - 1, rad=1, shadow=0)
    w = s.tw(label)
    s.text((x0 + x1 + 1 - w) // 2, y0 + 3, label)


def window(s, l, t, r, b, title, files, info, path):
    inside = s.rbox(l, t, r, b)
    for y in range(t, t + 11):                      # title bar: solid, the disk's name reversed
        for x in range(l, r + 1):
            if inside(x, y):
                s.put(x, y)
    cx0, cy0 = r - 11, t + 1                        # close box, at the right: an X
    s.rbox(cx0, cy0, cx0 + 8, cy0 + 8, rad=1, shadow=0)
    for k in range(5):
        s.put(cx0 + 2 + k, cy0 + 2 + k)
        s.put(cx0 + 6 - k, cy0 + 2 + k)
    s.text((l + r - s.tw(title)) // 2, t + 2, title, v=0)
    # the folder: the up box, then the path
    s.rbox(l + 3, t + 12, l + 13, t + 20, rad=1, shadow=0)
    for k in range(4):                              # an up arrow
        for x in range(l + 8 - k, l + 9 + k):
            s.put(x, t + 14 + k)
    s.rect(l + 7, t + 17, l + 9, t + 19, 1)
    s.label((l + r) // 2 + 8, t + 13, path, r - l - 24, lo=l + 15, hi=r - 2, left=True)
    for x in range(l, r + 1):
        s.put(x, t + 22)
    # the status line at the bottom
    for x in range(l, r + 1):
        s.put(x, b - 11)
    s.text(l + 4, b - 9, info)
    pg = "< 1/1 >"
    s.text(r - s.tw(pg) - 3, b - 9, pg)
    for i, (ic, nm) in enumerate(files):
        col, row = i % 4, i // 4
        cx = l + 1 + (r - l) * (2 * col + 1) // 8
        y = t + 25 + row * 32
        s.icon(cx - 12, y, ic)
        s.label(cx, y + 22, nm, (r - l) // 4 - 2, lo=l + 1, hi=r - 1)


SHOT = Image.open(sys.argv[2]).convert("RGB")


def grab(x0, y0, inv=False):
    """a 24 x 21 drive icon from today's screen"""
    return ["".join("#" if (sum(SHOT.getpixel(((x0 + i) * 3 + 1, (y0 + r) * 3 + 1))) < 300) != inv else "."
                    for i in range(24)) for r in range(21)]


DRV_A, DRV_B = "d35", "drive_sel"


def side_icons(s):
    for ic, nm, y, sel in ((DRV_A, "TIGER", 16, False), (DRV_B, "TIGERWRITE", 50, True)):
        s.icon(228, y, ic)
        s.label(240, y + 23, nm, 34, rev=sel, lo=219)
    for ic, nm, x, y in (("printer", "Printer", 4, 152), ("trash", "Trash", 228, 152)):
        s.icon(x + 4, y, ic)
        s.label(x + 16, y + 23, nm, 44)


FILES = [("folder", "System"), ("folder", "Applications"), ("folder", "USER"), ("doc", "Autostart"),
         ("notepad", "Notepad Notes"), ("write", "TigerWRITE"), ("calc", "Calculator"), ("app", "VM Test")]


def base(open_=None):
    s = Scr()
    desk(s)
    side_icons(s)
    window(s, 3, 15, 214, 124, "B: TIGERWRITE", FILES, "8 files  523K free", "/USER/Letters/2026/Family/Birthdays/Grandma")
    pos = menubar(s, open_)
    return s, pos


panels = []

# 1. the deskTop
s, _ = base()
panels.append((s, "deskTop: window 212 x 110; folder path on top, status at the bottom (redrawn by the deskTop: no save-under)"))

# 2. a menu
s, pos = base("file")
items = [("open", "Z"), ("duplicate", "H"), ("rename", "M"), ("delete", "X"), ("info", "Q"), ("print", "P")]
l = pos["file"][0]
w = max(s.tw(a) for a, _ in items) + 30
t, h = 11, 3 + len(items) * 11
r, b = l + w, t + h
s.rbox(l, t, r, b, top=False)
for i, (a, k) in enumerate(items):
    y = t + 2 + i * 11
    if i == 3:
        s.rect(l + 2, y, r - 2, y + 9, 1)
        s.text(l + 6, y + 1, a, v=0)
        s.text(r - 16, y + 1, chr(128) + k, v=0)
    else:
        s.text(l + 6, y + 1, a)
        s.text(r - 16, y + 1, chr(128) + k)
panels.append((s, "menu %d x %d: %d bytes of 3,072" % (r - l + 1, b - t + 1, cost(l, t, r, b))))

# 3. an alert (a GEOS dialog, positions x 4/5)
s, _ = base()
l, t, r, b = 48, 50, 207, 139
s.rbox(l, t, r, b)
s.text(l + 13, t + 12, "Delete the file", bold=True)
s.text(l + 13, t + 26, "Notepad Notes?")
s.text(l + 13, t + 40, "It cannot be undone.")
button(s, l + 8, t + 70, "OK", default=True)
button(s, l + 104, t + 70, "Cancel")
panels.append((s, "dialog 160 x 90: %d bytes of 3,072" % cost(l, t, r, b)))

# 4. the file selector (DBGETFILES)
s, _ = base()
l, t, r, b = 32, 40, 223, 141
inside = s.rbox(l, t, r, b)
for y in range(t, t + 11):
    for x in range(l, r + 1):
        if inside(x, y):
            s.put(x, y)
s.text(l + 6, t + 2, "Open a document", v=0)
lx0, ly0, lx1 = l + 8, t + 16, l + 124
names = ["Letter to Ann", "Notepad Notes", "Recipes", "Shopping", "TIGER notes", "Todo"]
ly1 = ly0 + len(names) * 10 + 1
s.frame(lx0, ly0, lx1, ly1)
for i, n in enumerate(names):
    y = ly0 + 1 + i * 10
    if i == 1:
        s.rect(lx0 + 1, y, lx1 - 9, y + 9, 1)
        s.text(lx0 + 4, y + 1, n, v=0)
    else:
        s.text(lx0 + 4, y + 1, n)
for y in range(ly0, ly1 + 1):                          # the scroll bar
    s.put(lx1 - 8, y)
s.text(lx1 - 6, ly0 + 2, "^")
s.text(lx1 - 6, ly1 - 9, "v")
s.rect(lx1 - 6, ly0 + 18, lx1 - 2, ly0 + 32, 1)
bx = l + 136
button(s, bx, t + 16, "Open", default=True)
button(s, bx, t + 36, "Disk")
button(s, bx, t + 56, "Cancel")
s.text(lx0, ly1 + 4, "on TIGERWRITE, drive B")
panels.append((s, "file selector 192 x 102: %d bytes of 3,072" % cost(l, t, r, b)))

S = 3
W, H = 256 * S, 192 * S
sheet = Image.new("RGB", (W * 2 + 60, (H + 40) * 2 + 20), (40, 40, 40))
d = ImageDraw.Draw(sheet)
for i, (s, cap) in enumerate(panels):
    x = 20 + (i % 2) * (W + 20)
    y = 10 + (i // 2) * (H + 40)
    sheet.paste(s.image().resize((W, H), Image.NEAREST), (x, y + 24))
    d.text((x, y + 4), cap, fill=(230, 230, 230))
sheet.save(OUT)
