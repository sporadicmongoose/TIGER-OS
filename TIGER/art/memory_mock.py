#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""memory_mock.py OUTDIR - mock-ups of the planned Memory page in Settings
(2026-11-18): three tabs (This computer, Swap files, Windows) and the Details
box, in today's TIGER look (the title bar, the slanted tabs, the buttons as
System Info and the Clock have them), the window within the 3K save-under
(224 x 106). Each a PMODE 4 screen, previewed in artifact colour and in black
and white (games_mock.py's previews). Not shipped: the design to build from.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look_mock import C, F8, F4
from games_mock import preview, raw, W, H
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)
BK, WH = 0, 1                     # the screen's sense: 1 = white


def desk(c):
    for y in range(13, H):
        for x in range(W):
            c.px(x, y, 0 if (y % 2 == 0 and x % 4 == (0 if y % 4 == 0 else 2)) else 1)   # (the deskTop's own)


def menubar(c):
    c.fill(0, 0, W - 1, 11, WH)
    m = ["##.....##", "#########", "#.#####.#", "##.###.##", "#########", ".##.#.##.", "..#####..", "...###..."]
    for j, r in enumerate(m):
        for i, ch in enumerate(r):
            if ch == "#": c.px(3 + i, 2 + j, BK)
    x = 18
    for t in ["apps", "file", "folder", "view", "disk", "options"]:
        x = c.text(x, 8, t, v=BK) + 6
    clk = "01/01/26 12:00"
    c.text(W - c.tw(clk) - 3, 8, clk, v=BK)
    c.h(0, W - 1, 12, BK)


def frame(c, x0, y0, x1, y1, title):
    for x in range(x0 + 2, x1 + 3):              # the drop shadow
        c.px(x, y1 + 1, BK); c.px(x, y1 + 2, BK)
    for y in range(y0 + 2, y1 + 3):
        c.px(x1 + 1, y, BK); c.px(x1 + 2, y, BK)
    c.fill(x0, y0, x1, y1, WH)
    c.h(x0 + 1, x1 - 1, y0, BK); c.h(x0 + 1, x1 - 1, y1, BK)
    c.v(x0, y0 + 1, y1 - 1, BK); c.v(x1, y0 + 1, y1 - 1, BK)
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, BK)  # the title bar
    tw = c.tw(title, bold=True)
    c.text((x0 + x1) // 2 - tw // 2, y0 + 9, title, v=WH, bold=True)
    bx = x1 - 11                                  # the close box
    c.fill(bx, y0 + 3, bx + 6, y0 + 9, WH)
    c.fill(bx + 1, y0 + 4, bx + 5, y0 + 8, BK)
    c.fill(bx + 2, y0 + 5, bx + 4, y0 + 7, WH)


def tabs(c, x0, y, names, sel, x1):
    """slanted tabs, as System Info's (0.628): the chosen one open below"""
    x = x0 + 4
    base = y + 11
    c.h(x0 + 1, x1 - 1, base, BK)
    for k, t in enumerate(names):
        w = c.tw(t, bold=(k == sel)) + 10
        for j in range(11):                       # the slanted sides
            c.px(x + j // 3, base - j, BK)
            c.px(x + w + 3 - j // 3, base - j, BK)
        c.h(x + 3, x + w, y, BK)
        c.text(x + 7, y + 8, t, v=BK, bold=(k == sel))
        if k == sel:
            c.h(x + 1, x + w + 2, base, WH)
        x += w + 3
    return base


def button(c, x0, y0, t, w=None):
    w = w or c.tw(t) + 14
    x1, y1 = x0 + w, y0 + 11
    c.h(x0 + 2, x1, y1 + 1, BK); c.v(x1 + 1, y0 + 2, y1 + 1, BK)   # shadow
    c.h(x0 + 1, x1 - 1, y0, BK); c.h(x0 + 1, x1 - 1, y1, BK)
    c.v(x0, y0 + 1, y1 - 1, BK); c.v(x1, y0 + 1, y1 - 1, BK)
    c.text(x0 + (w - c.tw(t)) // 2 + 1, y0 + 8, t, v=BK)
    return x1


def radio(c, x, y, on):
    ring = [".###.", "#...#", "#...#", "#...#", ".###."]
    for j, r in enumerate(ring):
        for i, ch in enumerate(r):
            if ch == "#": c.px(x + i, y + j, BK)
    if on:
        c.fill(x + 1, y + 1, x + 3, y + 3, BK)


def check(c, x, y, on):
    c.h(x, x + 6, y, BK); c.h(x, x + 6, y + 6, BK)
    c.v(x, y, y + 6, BK); c.v(x + 6, y, y + 6, BK)
    if on:
        for i in range(1, 6):
            c.px(x + i, y + i, BK); c.px(x + 6 - i, y + i, BK)


def spinner(c, x, y, val, w=44):
    """a value in a rounded box with the Clock's up and down arrows"""
    c.h(x + 1, x + w - 1, y, BK); c.h(x + 1, x + w - 1, y + 10, BK)
    c.v(x, y + 1, y + 9, BK); c.v(x + w, y + 1, y + 9, BK)
    c.text(x + w - 3 - c.tw(val), y + 8, val, v=BK)
    ax = x + w + 3
    c.h(ax, ax + 6, y, BK); c.h(ax, ax + 6, y + 10, BK); c.h(ax, ax + 6, y + 5, BK)
    c.v(ax, y, y + 10, BK); c.v(ax + 6, y, y + 10, BK)
    for i in range(3):
        c.h(ax + 3 - i, ax + 3 + i, y + 2 + i, BK)
        c.h(ax + 3 - i, ax + 3 + i, y + 8 - i, BK)


def small(c, x, y, t):
    """a hint line in TIGER 4 (the 63-column font)"""
    c.text(x, y, t, v=BK, f=F4)


X0, Y0, X1, Y1 = 16, 26, 239, 131        # 224 x 106: within the 3K save-under
NAMES = ["This computer", "Swap files", "Windows"]


def screen(sel, details=False):
    c = C(W, H, 1)
    desk(c)
    menubar(c)
    frame(c, X0, Y0, X1, Y1, "Memory")
    top = tabs(c, X0, Y0 + 13, NAMES, sel, X1) + 3
    L = X0 + 8
    if sel == 0:
        rows = [("Main memory:", "64K"), ("Extra memory:", "none"),
                ("Swap file:", "1024K on drive C"), ("Free for programs:", "21K")]
        y = top + 10
        for a, b in rows:
            c.text(X0 + 104 - c.tw(a), y, a, v=BK)
            c.text(X0 + 108, y, b, v=BK)
            y += 11
        button(c, L, Y1 - 16, "Details...")
        button(c, X1 - 40, Y1 - 16, "OK", 30)
    elif sel == 1:
        small(c, L, top + 8, "A swap file is space on a disk that TIGER")
        small(c, L, top + 16, "uses as extra memory when its own is full.")
        y = top + 22
        c.text(L, y + 8, "Drive C (hard drive):", v=BK)
        spinner(c, X0 + 128, y, "1024K")
        y += 14
        c.text(L, y + 8, "Drive A (floppy):", v=BK)
        spinner(c, X0 + 128, y, "none")
        small(c, L, Y1 - 6, "Free on drive C: 13988K")
        button(c, X1 - 40, Y1 - 16, "OK", 30)
    else:
        c.text(L, top + 9, "Keep what is behind a window:", v=BK, bold=True)
        opts = [("In memory", "Fastest. Best with floppy disks.", True),
                ("On the hard drive: a faster disk", "Windows open a moment slower; files faster.", False),
                ("On the hard drive: more for programs", "Recommended. Programs get more room.", False)]
        y = top + 11
        for t, h, on in opts:
            radio(c, L + 2, y + 2, on)
            c.text(L + 11, y + 8, t, v=BK)
            small(c, L + 11, y + 15, h)
            y += 17
        check(c, L + 1, Y1 - 13, True)
        c.text(L + 11, Y1 - 6, "Several windows at once", v=BK)
        button(c, X1 - 40, Y1 - 16, "OK", 30)
    if details:
        dx0, dy0, dx1, dy1 = 52, 52, 203, 121
        frame(c, dx0, dy0, dx1, dy1, "Details")
        rows = [("Behind windows:", "3K in memory"), ("Disk speed-up:", "none"),
                ("Program room:", "85 pages, 21K"), ("Extra memory:", "none")]
        y = dy0 + 22
        for a, b in rows:
            c.text(dx0 + 72 - c.tw(a), y, a, v=BK)
            c.text(dx0 + 76, y, b, v=BK)
            y += 10
        button(c, dx1 - 38, dy1 - 15, "OK", 30)
    # the pointer
    art = ["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....",
           "#ooooo#...", "#oooooo#..", "#ooo####..", "#o#o#.....", "##.#o#....", "....#o#..."]
    px, py = (226, 122) if not details else (192, 113)
    for j, r in enumerate(art):
        for i, ch in enumerate(r):
            if ch == "#": c.px(px + i, py + j, BK)
            elif ch == "o": c.px(px + i, py + j, WH)
    return c


shots = [("1-this-computer", screen(0)), ("2-swap-files", screen(1)),
         ("3-windows", screen(2)), ("4-details", screen(0, True))]
for colour, tag in ((True, "colour"), (False, "bw")):
    files = []
    for nm, c in shots:
        p = os.path.join(OUT, "memory-%s-%s.png" % (nm, tag))
        preview(c, colour, p)
        files.append(p)
        if colour:
            raw(c, os.path.join(OUT, "memory-%s.scr" % nm))
    ims = [Image.open(f) for f in files]
    w, h = ims[0].size
    sheet = Image.new("RGB", (w * 2, h * 2), (30, 30, 30))
    for k, im in enumerate(ims):
        sheet.paste(im, ((k % 2) * w, (k // 2) * h))
    sheet.save(os.path.join(OUT, "memory-page-%s.png" % tag))
print("written to", OUT)
