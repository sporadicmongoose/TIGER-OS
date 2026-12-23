# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) Moving windows and the CUA buttons at 256 x 192: dragging by
the title bar (a dotted outline), minimized windows on the desk, and the
optional task bar."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *
from gui_assets import window_buttons          # TIGER's shared GUI assets


def desk(c):
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Sun 12:02 PM")


def buttons(c, x1, y0, full=False):
    """TIGER's window buttons at the bar's right, as script 3 draws them"""
    window_buttons(c, x1, y0, full)


def window(c, x0, y0, x1, y1, title):
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1 - 33, title)
    c.fill(x1 - 33, y0 + 1, x1 - 1, y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    c.fill(x0 + 2, y0 + 1, x0 + 12, y0 + 10, lambda x, y: 1 if ins(x, y) else 0)  # (close is at the right now)
    buttons(c, x1, y0)


def dotted(c, x0, y0, x1, y1):
    for x in range(x0, x1 + 1):
        for y in (y0, y0 + 11, y1):
            if (x + y) & 1: c.px(x, y, 1 - c.get(x, y))
    for y in range(y0, y1 + 1):
        for x in (x0, x1):
            if (x + y) & 1: c.px(x, y, 1 - c.get(x, y))


def mini(c, x, y, title, sel=False):
    """a minimized window on the desk: a small window drawing and its title"""
    c.rr(x + 2, y, x + 22, y + 17, 2, fill=0, line=1)
    c.fill(x + 3, y + 1, x + 21, y + 4, 1)
    for k in range(3):
        c.h(x + 6, x + 18 - 3 * k, y + 8 + 3 * k)
    tw = c.tw(title, F4)
    c.rr(x + 12 - tw // 2 - 2, y + 20, x + 12 + tw // 2 + 2, y + 28, 2, fill=1 if sel else 0, line=1 if sel else 0)
    c.text(x + 12 - tw // 2, y + 26, title, v=0 if sel else 1, f=F4)


def main():
    # 1: dragging a window by its title bar
    c = C(W, H); desk(c)
    window(c, 10, 24, 170, 120, "Notepad")
    dotted(c, 62, 60, 222, 156)
    pointer(c, 120, 64)
    c.save(os.path.join(OUT, "win-drag.png"), scale=2)

    # 2: minimized windows on the desk (left column, from the bottom up)
    c = C(W, H); desk(c)
    window(c, 40, 22, 214, 150, "TigerWRITE")
    mini(c, 4, 160, "Notepad"); mini(c, 4, 128, "Calc")
    c.save(os.path.join(OUT, "win-minimized.png"), scale=2)

    # 3: the optional task bar (a theme's choice): 12 rows at the bottom
    c = C(W, H); desk(c)
    window(c, 20, 22, 236, 166, "TigerWRITE")
    c.fill(0, 179, W - 1, H - 1, 0); c.h(0, W - 1, 179)
    x = 3
    for t, on in (("TigerWRITE", True), ("Notepad", False), ("Calc", False)):
        w = c.tw(t) + 10
        c.rr(x, 181, x + w, 190, 3, fill=1 if on else 0, line=1)
        c.text(x + 5, 188, t, v=0 if on else 1)
        x += w + 3
    c.save(os.path.join(OUT, "win-taskbar.png"), scale=2)


if __name__ == "__main__":
    main()
