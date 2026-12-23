# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) The question: a task bar at the bottom and each window's own
menu bar, with no menu bar along the top, at 256 x 192."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *
import window_moves as WM
from gui_assets import emblem                  # TIGER's shared GUI assets


def taskbar(c, tasks, start_open=False):
    c.fill(0, 180, W - 1, H - 1, 0); c.h(0, W - 1, 180)
    emblem(c, 3, 182, start_open)
    x = 16
    for t, on in tasks:
        w = c.tw(t, F4) + 8
        c.rr(x, 182, x + w, 190, 1, fill=1 if on else 0, line=1)   # rounded rectangles, not ovals
        c.text(x + 4, 189, t, v=0 if on else 1, f=F4)
        x += w + 2
    clk = "12:02 PM"
    c.text(W - 3 - c.tw(clk, F4), 189, clk, f=F4)


def win_with_menus(c, x0, y0, x1, y1, title, menus):
    WM.window(c, x0, y0, x1, y1, title)
    c.h(x0 + 1, x1 - 1, y0 + 23)
    x = x0 + 4
    for m in menus:
        c.text(x, y0 + 20, m)
        x += c.tw(m) + 7


def main():
    c = C(W, H)
    c.fill(0, 0, W - 1, H - 1, DESK)
    win_with_menus(c, 0, 0, 255, 179, "TigerWRITE",
                   ["file", "edit", "view", "insert", "format", "utilities", "help"])
    for k, t in enumerate(["Dear Ann,", "", "The fair opens on Saturday, and the", "tickets are at the door."]):
        c.text(6, 40 + k * 12, t)
    taskbar(c, [("TigerWRITE", True), ("Notepad", False), ("Calc", False)])
    c.save(os.path.join(OUT, "taskbar-full.png"), scale=2)

    c = C(W, H)
    c.fill(0, 0, W - 1, H - 1, DESK)
    win_with_menus(c, 30, 14, 230, 150, "Notepad", ["file", "edit", "help"])
    items = ["Programs", "Documents", "Settings...", "Find...", "Task Manager", "-", "Sign out"]
    y = 179 - (len(items) * 12 - 7) - 4
    ins = c.rr(2, y, 92, 179, 2, fill=0, line=1)
    yy = y + 3
    for t in items:
        if t == "-":
            c.h(3, 91, yy + 2); yy += 5; continue
        c.text(8, yy + 9, t); yy += 12
    taskbar(c, [("Notepad", True), ("Calc", False)], start_open=True)
    c.save(os.path.join(OUT, "taskbar-start.png"), scale=2)


if __name__ == "__main__":
    main()
