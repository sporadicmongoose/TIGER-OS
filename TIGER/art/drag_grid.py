# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Moveable icons (2026-12-20): the drag outline and the Clean up grid at 256 x 192, names in the small font."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *
def desk(c):
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Sun 12:02 PM")
ICONS = [("FD0:", drive525()), ("FD1:", drive35()), ("HD0:", hdd()), ("Notes", I1["Folder"] if "Folder" in I1 else folder()), ("Letters", folder()),
         ("Printer", I1["Printer"]), ("Trash", I1["Trash"])]
CW, RH, X0, Y0 = 32, 34, 4, 16            # the Clean up grid: 8 columns, 5 rows below the menu bar
def small_label(c, cx, y, t, sel=False):
    """the name under an icon in the small font (tiger4), its pill kept inside its cell"""
    tw = c.tw(t, F4)
    x0 = max(cx - 15, min(cx - tw // 2, cx + 15 - tw))
    x0 = max(2, min(x0, W - 3 - tw))
    c.rr(x0 - 2, y - 6, x0 + tw + 1, y + 2, 2, fill=1 if sel else 0, line=1 if sel else 0)
    c.text(x0, y, t, v=0 if sel else 1, f=F4)
def icon(c, gx, gy, t, art, sel=False):
    x, y = X0 + gx * CW, Y0 + gy * RH
    c.blit(x + 4, y, art)
    small_label(c, x + 16, y + 28, t, sel)
# 1: dragging
c = C(W, H); desk(c)
for k, (t, a) in enumerate(ICONS[:4]): icon(c, 7, k, t, a, sel=(k == 3))
icon(c, 6, 0, *ICONS[4])
icon(c, 0, 4, *ICONS[5]); icon(c, 7, 4, *ICONS[6])
# the drag outline: the icon's 24 x 21 box and its label's pill, dotted (every other dot, inverted on the desk)
ox, oy = 112, 70
for x in range(ox, ox + 24):
    for y in (oy, oy + 21):
        if (x + y) & 1: c.px(x, y, 1 - c.get(x, y))
for y in range(oy, oy + 22):
    for x in (ox, ox + 23):
        if (x + y) & 1: c.px(x, y, 1)
lw = c.tw("Notes", F4) + 4
for x in range(ox + 12 - lw // 2, ox + 12 + lw // 2 + 1):
    for y in (oy + 23, oy + 30):
        if (x + y) & 1: c.px(x, y, 1)
for y in range(oy + 23, oy + 31):
    for x in (ox + 12 - lw // 2, ox + 12 + lw // 2):
        if (x + y) & 1: c.px(x, y, 1)
pointer(c, ox + 10, oy + 8)
c.save(os.path.join(OUT, "drag.png"), scale=2)
# 2: the grid shown (Clean up's cells)
c = C(W, H); desk(c)
for gx in range(8):
    for gy in range(5):
        x, y = X0 + gx * CW, Y0 + gy * RH
        for xx in range(x, x + CW - 1, 2): c.px(xx, y, 1)
        for yy in range(y, y + RH - 1, 2): c.px(x, yy, 1)
for k, (t, a) in enumerate(ICONS[:4]): icon(c, 7, k, t, a)
icon(c, 6, 0, *ICONS[4])
icon(c, 0, 4, *ICONS[5]); icon(c, 7, 4, *ICONS[6])
c.save(os.path.join(OUT, "grid.png"), scale=2)
