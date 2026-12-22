# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) One mouse button: choosing several icons (a rubber band and
SHIFT+click) and the context menu (hold the button still). 256 x 192."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *


def desk(c):
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Sun 12:02 PM")


def label(c, cx, y, t, sel):
    tw = c.tw(t, F4)
    x0 = cx - tw // 2
    c.rr(x0 - 2, y - 6, x0 + tw + 1, y + 2, 2, fill=1 if sel else 0, line=1 if sel else 0)
    c.text(x0, y, t, v=0 if sel else 1, f=F4)


def window(c):
    """a folder window with six files, the icon grid of the Look Book"""
    ins = c.rr(8, 20, 214, 160, 3, fill=0, line=1)
    titlebar(c, ins, 8, 20, 214, "USER")
    c.h(9, 213, 44)
    files = [("Letter", I1["Letter"]), ("Memo", I1["Letter"]), ("BACH.SNG", I1["BACH.SNG"]),
             ("Roma", I1["Roma"]), ("Notes", I1["Notepad"]), ("Games", I1["Games"])]
    pos = []
    for k, (t, a) in enumerate(files):
        x, y = 20 + (k % 4) * 48, 52 + (k // 4) * 44
        c.blit(x, y, a)
        pos.append((x, y, t))
    return pos


def dotted_rect(c, x0, y0, x1, y1):
    for x in range(x0, x1 + 1):
        for y in (y0, y1):
            if (x + y) & 1: c.px(x, y, 1)
    for y in range(y0, y1 + 1):
        for x in (x0, x1):
            if (x + y) & 1: c.px(x, y, 1)


# 1: a rubber band from empty space chooses every icon it touches
c = C(W, H); desk(c)
pos = window(c)
for k, (x, y, t) in enumerate(pos):
    label(c, x + 12, y + 30, t, k in (0, 1, 4))
dotted_rect(c, 14, 48, 72, 138)
pointer(c, 72, 138)
c.save(os.path.join(OUT, "multi-select.png"), scale=2)

# 2: the context menu: hold the button still on an icon (half a second)
c = C(W, H); desk(c)
pos = window(c)
for k, (x, y, t) in enumerate(pos):
    label(c, x + 12, y + 30, t, k == 2)
mx, my = 134, 74
items = ["Open", "Print", "-", "Duplicate", "Rename...", "Info...", "-", "Move to Trash"]
iw = max(c.tw(t) for t in items if t != "-") + 16
ih = sum(5 if t == "-" else 12 for t in items) + 3
ins = c.rr(mx, my, mx + iw, my + ih, 2, fill=0, line=1)
c.shadow_of(ins, mx, my, mx + iw, my + ih, 2)
yy = my + 2
for k, t in enumerate(items):
    if t == "-":
        c.h(mx + 1, mx + iw - 1, yy + 2); yy += 5; continue
    if k == 0:
        c.fill(mx + 1, yy, mx + iw - 1, yy + 11, 1)
    c.text(mx + 8, yy + 9, t, v=0 if k == 0 else 1)
    yy += 12
pointer(c, mx + 44, my + 5)
c.save(os.path.join(OUT, "context-menu.png"), scale=2)
