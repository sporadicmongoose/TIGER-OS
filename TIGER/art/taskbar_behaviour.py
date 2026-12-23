# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-23) How the task bar behaves, at 256 x 192: hidden, rising over a
maximized window, its own menu (Auto-hide, Lock or Unlock, windows behind or
covering it), a window going behind it or covering it, and Settings > Task bar.

The bar's settings come first: no program can move, cover or hide the bar
against them. A hidden bar rising for a moment lies over the windows; only
Lock, Unlock and the settings change the work area.

Usage: taskbar_behaviour.py [OUTDIR]   (writes tb-*.png)"""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *
import window_moves as WM
from taskbar_full import taskbar, BAR
from taskbar_layout import win_with_menus
from gui_assets import TICK, RADIO, bits       # TIGER's shared GUI assets

TW_MENUS = ["file", "edit", "view", "insert", "format", "utilities", "help"]
LETTER = ["Dear Ann,", "", "The fair opens on Saturday, and the", "tickets are at the door.", "",
          "The task bar hides itself now: push the", "pointer against the bottom edge and it",
          "comes back over the page."]
TASKS = [("TigerWRITE", 1, True), ("Notepad", 1, False)]


def letter(c, y0, rows):
    for k, t in enumerate(LETTER[:rows]):
        c.text(6, y0 + 40 + k * 12, t)


def menu(c, x0, y1, w, items, hi=-1):
    """a menu standing on the bar. items: (text, mark, line after); mark is
    'tick', 'radio' or None"""
    h = len(items) * 11 + 4
    y0 = y1 - h
    ins = c.rr(x0, y0, x0 + w, y1, 2, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x0 + w, y1, 2)
    for k, (t, mark, line) in enumerate(items):
        yy = y0 + 2 + k * 11
        v = 1
        if k == hi:
            c.fill(x0 + 1, yy, x0 + w - 1, yy + 10, 1); v = 0
        if mark == "tick":
            bits(c, x0 + 3, yy + 2, TICK, v)
        elif mark == "radio":
            bits(c, x0 + 4, yy + 3, RADIO, v)
        c.text(x0 + 13, yy + 8, t, v=v)
        if line:
            c.h(x0 + 3, x0 + w - 3, yy + 11)
    return y0


def radio(c, x, y, t, on):
    """a round button: y is the text's baseline"""
    c.rr(x, y - 7, x + 8, y + 1, 3, fill=0, line=1)
    if on:
        bits(c, x + 2, y - 5, RADIO)
    c.text(x + 12, y, t)


def main():
    # 1: auto-hide on, the bar hidden; TigerWRITE maximized uses the whole height.
    #    A one-dot line is left at the foot as the bar's edge.
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    win_with_menus(c, 0, 0, W - 1, H - 2, "TigerWRITE - Letter", TW_MENUS)
    letter(c, 0, 8)
    c.h(0, W - 1, H - 1)
    c.save(os.path.join(OUT, "tb-hidden.png"), scale=2)

    # 2: the pointer pushed against the bottom edge: the bar rises over the
    #    window, which keeps its size (no redraw, no WE_AREA)
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    win_with_menus(c, 0, 0, W - 1, H - 2, "TigerWRITE - Letter", TW_MENUS)
    letter(c, 0, 8)
    y0 = taskbar(c, W, H, TASKS)
    pointer(c, 150, H - 9)
    c.save(os.path.join(OUT, "tb-rising.png"), scale=2)

    # 3: the bar's own menu (right button, or a 3-second hold on the bar)
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    win_with_menus(c, 0, 0, W - 1, H - BAR - 1, "TigerWRITE - Letter", TW_MENUS)
    letter(c, 0, 8)
    y0 = taskbar(c, W, H, TASKS)
    menu(c, 120, y0 - 1, 132, [("Auto-hide", "tick", False), ("Lock", None, True),
                               ("Windows go behind", "radio", False), ("Windows can cover", None, True),
                               ("Task bar settings...", None, False), ("Task Manager", None, False)], hi=1)
    pointer(c, 236, y0 - 53)
    c.save(os.path.join(OUT, "tb-menu.png"), scale=2)

    # 4: windows go behind the bar (the default): a window dragged down slides under it
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    WM.window(c, 30, 20, 200, 120, "Hard Disk")
    WM.window(c, 70, 110, 240, 205, "Grocery")
    for k, t in enumerate(["eggs", "milk", "tea"]):
        c.text(76, 136 + k * 12, t)
    taskbar(c, W, H, [("Hard Disk", 1, False), ("Notepad", 1, True)])
    pointer(c, 130, 115)
    c.save(os.path.join(OUT, "tb-behind.png"), scale=2)

    # 5: windows can cover the bar: the same window lies over it
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    WM.window(c, 30, 20, 200, 120, "Hard Disk")
    taskbar(c, W, H, [("Hard Disk", 1, False), ("Notepad", 1, True)])
    WM.window(c, 70, 110, 240, 205, "Grocery")
    for k, t in enumerate(["eggs", "milk", "tea", "bread", "rice"]):
        c.text(76, 136 + k * 12, t)
    pointer(c, 130, 115)
    c.save(os.path.join(OUT, "tb-cover.png"), scale=2)

    # 6: Settings > Task bar
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    x1, y1 = W - 1, H - BAR - 1
    win_with_menus(c, 0, 0, x1, y1, "Settings", ["file", "view", "help"])
    lx = 58
    c.fill(1, 24, lx, y1 - 1, lambda x, y: 1 if (x + y) & 1 and (x % 4 == 0) else 0)
    c.fill(1, 24, lx, y1 - 1, 0)
    c.v(lx, 24, y1 - 1)
    yy = 27
    for t in ("Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Sound", "Speech",
              "Printer", "Task bar", "Network"):
        if t == "Task bar":
            c.rr(2, yy, lx - 2, yy + 10, 1, fill=1, line=1)
        c.text(5, yy + 8, t, v=0 if t == "Task bar" else 1, f=F4)
        yy += 12
    px = lx + 6
    c.text(px, 36, "The bar", bold=True)
    radio(c, px + 2, 48, "Always shown", False)
    radio(c, px + 2, 59, "Hides by itself", True)
    checkbox(c, px + 14, 70, "Locked: stays up", False)
    c.text(px, 86, "Windows", bold=True)
    radio(c, px + 2, 98, "Go behind the bar", True)
    radio(c, px + 2, 109, "Can cover the bar", False)
    c.text(px, 125, "In the tray", bold=True)
    tray = [("Calculator", True), ("Notepad", True), ("Clock", True), ("Sound", True),
            ("Printer", True), ("Disk light", False)]
    for k, (t, on) in enumerate(tray):
        checkbox(c, px + 2 + (k // 3) * 92, 137 + (k % 3) * 11, t, on)
    c.h(lx + 1, x1 - 1, y1 - 16)
    for bx, t, dflt in ((px, "Defaults", False), (x1 - 98, "Cancel", False), (x1 - 50, "OK", True)):
        w = 44 if t != "Defaults" else 48
        c.rr(bx, y1 - 13, bx + w, y1 - 3, 3, fill=1 if dflt else 0, line=1)
        c.text(bx + (w - c.tw(t)) // 2 + 1, y1 - 5, t, v=0 if dflt else 1)
    taskbar(c, W, H, [("Settings", 1, True), ("TigerWRITE", 1, False)])
    c.save(os.path.join(OUT, "tb-settings.png"), scale=2)


if __name__ == "__main__":
    main()
