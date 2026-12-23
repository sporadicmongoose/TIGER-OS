# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) The task bar, TIGER's lead style on machines with more than
64K: the tiger-print start button, tasks (grouped when a program has more than one
window), the tray (accessories, sound, printer, disk) and the clock with its
calendar. 256 x 192, and the Color Computer 3's 640 x 225."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *
import window_moves as WM
from gui_assets import ARROW, TRAY, bits, emblem   # TIGER's shared GUI assets

BAR = 12                       # the bar's rows, its line included

def taskbar(c, w, h, tasks, start=False, scale=1, tray=("calc", "note", "sound", "print", "disk"),
            clock="12:02 PM"):
    y0 = h - BAR
    c.fill(0, y0, w - 1, h - 1, 0); c.h(0, w - 1, y0)
    sw = emblem(c, 3, y0 + 2, start, scale)
    # the right end: tray icons, then the clock
    cw = c.tw(clock, F4)
    cx = w - 4 - cw
    c.text(cx, y0 + 9, clock, f=F4)
    tx = cx - 6 - len(tray) * 10
    c.v(tx - 4, y0 + 3, y0 + 9)
    for k, n in enumerate(tray):
        bits(c, tx + k * 10, y0 + 3, TRAY[n])
    # tasks between: a group shows its count
    x = 3 + sw + 5
    room = tx - 8 - x
    each = min(60 * scale, room // max(1, len(tasks)) - 2)
    for t, n, on in tasks:
        lab = t if n == 1 else "%s %d" % (t, n)
        while c.tw(lab, F4) > each - 8 and len(lab) > 3:
            lab = lab[:-2] + "."
        c.rr(x, y0 + 2, x + each, y0 + 10, 1, fill=1 if on else 0, line=1)   # rounded rectangles, not ovals
        c.text(x + 4, y0 + 9, lab, v=0 if on else 1, f=F4)
        if n > 1:
            for k in range(3):
                c.h(x + each - 7 + k, x + each - 3 - k, y0 + 5 + k, 0 if on else 1)
        x += each + 3
    return y0


def popup(c, x0, y1, w, lines, hi=0):
    h = len(lines) * 12 + 3
    y0 = y1 - h
    ins = c.rr(x0, y0, x0 + w, y1, 2, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x0 + w, y1, 2)
    for k, t in enumerate(lines):
        yy = y0 + 2 + k * 12
        if k == hi:
            c.fill(x0 + 1, yy, x0 + w - 1, yy + 11, 1)
        sub = t.endswith("\x10")           # opens another column
        t = t.rstrip("\x10").rstrip()
        c.text(x0 + 5, yy + 9, t, v=0 if k == hi else 1)
        if sub:
            bits(c, x0 + w - 9, yy + 3, ARROW, 0 if k == hi else 1)


def calendar(c, x1, y1):
    """the clock's calendar: December 2026, today ringed"""
    cw, ch = 9, 9
    w, h = 7 * cw + 6, 6 * ch + 26
    x0, y0 = x1 - w, y1 - h
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, 1)
    t = "December 2026"
    c.text(x0 + (w - c.tw(t)) // 2, y0 + 9, t, v=0)
    for k, d in enumerate("SMTWTFS"):
        c.text(x0 + 3 + k * cw + 2, y0 + 20, d, f=F4)
    day, col = 1, 2                                   # 1 December 2026 is a Tuesday
    row = 0
    while day <= 31:
        xx, yy = x0 + 3 + col * cw, y0 + 24 + row * ch
        s = str(day)
        if day == 22:
            c.rr(xx - 1, yy - 1, xx + cw - 1, yy + ch - 2, 2, fill=1, line=1)
        c.text(xx + (cw - c.tw(s, F4)) // 2, yy + 6, s, f=F4, v=0 if day == 22 else 1)
        day += 1; col += 1
        if col == 7: col, row = 0, row + 1


def desk(c, w, h):
    c.fill(0, 0, w - 1, h - 1, DESK)


def main():
    # 256 x 192: grouped Notepad windows, its list open
    c = C(W, H); desk(c, W, H)
    WM.window(c, 8, 6, 200, 120, "Notepad - Grocery")
    WM.window(c, 40, 30, 246, 160, "Notepad - Letter")
    y0 = taskbar(c, W, H, [("TigerWRITE", 1, False), ("Notepad", 2, True)])
    popup(c, 82, y0 - 1, 78, ["Letter", "Grocery"])
    c.save(os.path.join(OUT, "taskbar-256-group.png"), scale=2)

    # 256 x 192: the clock's calendar
    c = C(W, H); desk(c, W, H)
    WM.window(c, 8, 6, 200, 140, "TigerWRITE")
    y0 = taskbar(c, W, H, [("TigerWRITE", 1, True), ("Notepad", 2, False)])
    calendar(c, W - 3, y0 - 2)
    c.save(os.path.join(OUT, "taskbar-256-calendar.png"), scale=2)

    # 256 x 192: the start menu, with the accessories that can sit in the tray
    c = C(W, H); desk(c, W, H)
    y0 = taskbar(c, W, H, [("TigerWRITE", 1, False)], start=True)
    popup(c, 2, y0 - 1, 96, ["Programs  \x10", "Accessories \x10", "Documents", "Settings...",
                             "Find...", "Task Manager", "Sign out"], hi=1)
    popup(c, 100, y0 - 12, 100, ["Calculator", "Notepad", "Clock", "Sound", "Printer queue"], hi=-1)
    c.save(os.path.join(OUT, "taskbar-256-start.png"), scale=2)

    # 640 x 225, the Color Computer 3
    W3, H3 = 640, 225
    c = C(W3, H3); desk(c, W3, H3)
    WM.window(c, 10, 6, 330, 190, "TigerWRITE")
    WM.window(c, 300, 20, 620, 150, "Notepad - Letter")
    y0 = taskbar(c, W3, H3, [("TigerWRITE", 1, False), ("Notepad", 2, True), ("Calculator", 1, False),
                             ("Music", 1, False)], scale=2, clock="Tue Dec 22  12:02 PM")
    c.save(os.path.join(OUT, "taskbar-640.png"), scale=1)


if __name__ == "__main__":
    main()
