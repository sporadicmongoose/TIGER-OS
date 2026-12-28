#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_drvpages.py - (2026-12-28) the control panel's pages for drivers, 256 x 192:
how what a driver gives (INFO, STATUS, FEATURES) is placed. Drawn on the running
Settings window, as look_setpages.py. What stands on them is an example, not what
the drivers really have. Captured by art/viewer/mkview.py.
"""
import look_setpages as P
from look_setup import checkbox

X0, X1, Y1 = P.X0, P.X1, P.Y1
TOP = 45
ICON = {
    "Desktop": ["###########", "#.........#", "#.##...##.#", "#.##...##.#", "#.........#", "#.##......#", "#.##......#", "#.........#", "###########"],
    "Serial": ["###########", "#.........#", "#.#.#.#.#.#", ".#.......#.", ".#.#.#.#.#.", "..#.....#..", "..#######..", ".....#.....", ".....####.."],
    "Multi-Pak": ["###########", "#.#.#.#.#.#", "#.#.#.#.#.#", "#.#.#.#.#.#", "###########", "#.........#", "#.##...##.#", "#.........#", "###########"],
    "Network": ["....###....", "....#.#....", "....###....", ".....#.....", ".#########.", ".#...#...#.", "###.###.###", "#.#.#.#.#.#", "###.###.###"],
    "Other": ["###########", "#.........#", "#.###.#.#.#", "#.###.#.#.#", "#.###.#.#.#", "#.........#", "###########", "..#.#.#.#..", "..#.#.#.#.."]}
OLD = {"Display": 0, "Input": 1, "Sound": 3, "Printer": 4, "Clock": 5, "Storage": 6, "Memory": 7, "Users": 8, "System Info": 9}
LIST = ("Desktop", "Display", "Input", "Storage", "Printer", "Serial", "Sound", "Clock", "Memory", "Multi-Pak",
        "Users", "System Info", "Thistle")
MORE = LIST[:9] + ("Network", "Multi-Pak", "Other") + LIST[10:]
PAK = ["#######################", "#.....................#", "#.###################.#", "#.#.................#.#", "#.#..##...#...#..##.#.#",
       "#.#.#..#..##..#.#..##.#", "#.#.#..#..#.#.#.#...#.#", "#.#..##...#..##..##.#.#", "#.#.................#.#", "#.###################.#",
       "#.....................#", "#.#####.#####.#####...#", "#.....................#", "#######################", "...#################...",
       "...#.#.#.#.#.#.#.#.#...", "...#.#.#.#.#.#.#.#.#...", "...#.#.#.#.#.#.#.#.#...", "...#################..."]
NOTE = ["#######################", "#.....................#", "#.........#######.....#", "#.........#######.....#", "#.........#.....#.....#",
        "#.........#.....#.....#", "#.........#.....#.....#", "#.........#.....#.....#", "#.......###...###.....#", "#......####..####.....#",
        "#.......##....##......#", "#.....................#", "#######################", "...#################...", "...#.#.#.#.#.#.#.#.#...",
        "...#.#.#.#.#.#.#.#.#...", "...#################..."]
BOARD = ["#######################", "#.....................#", "#.#####..###..###..##.#", "#.#####..###..###..##.#", "#.#####..###..###.....#",
         "#.#####............##.#", "#.#####..########..##.#", "#........########.....#", "#.##.##..########..##.#", "#..................##.#",
         "#######################", "...#################...", "...#.#.#.#.#.#.#.#.#...", "...#.#.#.#.#.#.#.#.#...", "...#################..."]
SCREEN = ["#######################", "#.....................#", "#.###################.#", "#.#.................#.#", "#.#.###########.....#.#",
          "#.#.#.........#..#..#.#", "#.#.#.........#..#..#.#", "#.#.###########.....#.#", "#.#.................#.#", "#.#.................#.#",
          "#.###################.#", "#.....................#", "#######################", ".........#####.........", ".....#############....."]


def clear(c, x0, y0, x1, y1):
    c.fill(x0, y0, x1, y1, 0)


def window(name, rows=LIST, first=0, nxt=False, foot=("Cancel", "OK")):
    """Settings, its list made of the classes there are: 13 rows, 11 apart. More:
    a scroll bar, and no icons, or the names wouldn't fit beside it"""
    src = P.frame("Display"); c = P.frame("Display", foot)
    icons = {}
    for n, k in OLD.items():
        inv = k == 0                                      # (the lit row's is taken from another frame)
        s = P.frame("Clock") if inv else src
        icons[n] = [[s.get(x, 25 + k * 12 + j) for x in range(1, 16)] for j in range(1, 12)]
    clear(c, 1, 25, 69, 172)
    more = len(rows) > 13
    for i, n in enumerate(rows[first:first + 13]):
        y = 26 + i * 11
        if more:
            c.text(5, y + 8, n)
        else:
            if n in icons:
                for j, r in enumerate(icons[n]):
                    for x, v in enumerate(r):
                        if v:
                            c.px(1 + x, y - 1 + j, 1)
            elif n == "Thistle":
                c.art(3, y, P.THISTLE)
            else:
                c.art(3, y, ICON[n])
            c.text(17, y + 8, n)
        if n == name:
            for yy in range(y - 1, y + 10):
                for x in range(1, 59 if more else 70):
                    c.px(x, yy, not c.get(x, yy))
    if more:
        P.scrollbar(c, 60, 24, 172, first, 13, len(rows))
    clear(c, 71, 24, 253, 41); c.text(X0, 35, name, bold=True)
    if nxt:
        c.text(X0, 184, "* At next start")
    return c


def devices(c, names, on, use, left=False, right=False):
    """a tab for each driver: tabs with square feet standing on a line, so they
    aren't taken for the pills below. The one in use has a dot"""
    y = TOP - 1; x = X0
    c.h(X0 - 4, 253, y + 13)
    if left or right:
        for xx, l, lit in ((X0, True, left), (X1 - 9, False, right)):
            c.rr(xx, y, xx + 9, y + 11, 2, fill=0, line=1)
            for j in range(4):
                a = xx + 3 + j if l else xx + 6 - j
                c.v(a, y + 6 - j, y + 6 + j)
            if not lit:
                P.dim(c, xx, y, xx + 9, y + 11)
        x += 13
    for k, t in enumerate(names):
        w = c.tw(t) + 10 + (6 if k == use else 0)
        c.rr(x, y, x + w, y + 13, 3, fill=1 if k == on else 0, line=1)
        c.fill(x, y + 9, x + w, y + 13, 1 if k == on else 0)
        c.v(x, y + 9, y + 13); c.v(x + w, y + 9, y + 13)
        if k != on:
            c.h(x, x + w, y + 13)
        v = 0 if k == on else 1; tx = x + 6
        if k == use:
            c.fill(x + 5, y + 4, x + 8, y + 7, v); tx += 6
            for p in ((x + 5, y + 4), (x + 8, y + 4), (x + 5, y + 7), (x + 8, y + 7)):
                c.px(p[0], p[1], 1 - v)
        c.text(tx, y + 9, t, v=v)
        x += w + 2
    return y + 17


def head(c, y, icon, name, line):
    """who it is, on every page of the driver: 23 rows"""
    if icon:
        c.art(X0, y + (21 - len(icon)) // 2, icon)
    c.text(X0 + 29, y + 8, name, bold=c.tw(name) < 120); c.text(X0 + 29, y + 19, line)
    return y + 25


def status(c, y, rows):
    for k, (a, b) in enumerate(rows):
        c.text(X0, y + 8 + k * 11, a); c.text(X0 + 52, y + 8 + k * 11, b)
    return y + len(rows) * 11 + 3


def scale(c, y, label, v, t):
    c.text(X0, y + 8, label); x = X0 + 52
    c.h(x, x + 84, y + 5); c.v(x, y + 3, y + 7); c.v(x + 84, y + 3, y + 7)
    k = x + 76 * v // 100
    c.rr(k, y, k + 8, y + 10, 2, fill=0, line=1); c.v(k + 4, y + 3, y + 7)
    c.text(X1 - c.tw(t), y + 8, t)


SND = ("Speech/Sound", "Orch-90", "Built in")


def sound(page=0):
    c = window("Sound")
    y = devices(c, SND, 0, 0)
    y = head(c, y, NOTE, "Speech/Sound Pak", "In use. Slot 2")
    P.tabs(c, y, ("Sound", "Voice", "About"), page)
    y += 17
    if page == 0:
        scale(c, y, "Volume:", 70, "7"); scale(c, y + 15, "Beep:", 40, "4")
        checkbox(c, X0, y + 38, "Key clicks", False)
        P.pill(c, X0, y + 47, 64, "Test sound")
    else:
        y = status(c, y - 1, (("Slot", "2"), ("Chips", "Music and speech")))
        c.h(X0, X1, y); c.text(X0, y + 11, "Tandy"); c.text(X0, y + 22, "Music in six voices, and"); c.text(X0, y + 33, "a voice of its own.")
    return c


def display():
    c = window("Display", nxt=True)
    y = head(c, TOP, SCREEN, "Built-in screen", "In use")
    P.tabs(c, y, ("Screen", "Monitor", "About"), 0)
    y += 18
    c.text(X0, y + 7, "Size:"); c.text(X0 + c.tw("Size:") + 2, y + 7, "*")
    for k, t in enumerate(("256 x 192, 2 colors", "320 x 225, 16 colors", "640 x 225, 4 colors")):
        P.radio(c, X0 + 34, y + k * 13, t, k == 1)
    y += 45
    checkbox(c, X0, y + 7, "Fast mode", True)
    return c


def mpi(tab=0):
    c = window("Multi-Pak")
    n = ("Slots", "Orch-90", "RS-DOS", "IDE")
    y = devices(c, n[:3] if tab < 3 else n[1:], tab, -1, False, True)
    if tab == 0:
        for k, (a, b) in enumerate((("Orchestra-90", "Sound"), ("Speech/Sound Pak", "Sound"), ("IDE", "Storage"), ("Floppy controller", "Storage"))):
            yy = y + 1 + k * 16
            c.rr(X0, yy, X0 + 12, yy + 12, 2, fill=0, line=1); c.text(X0 + 5, yy + 9, str(k + 1))
            c.text(X0 + 19, yy + 9, a); c.text(X1 - c.tw(b), yy + 9, b)
        y += 68; c.h(X0, X1, y)
        c.text(X0, y + 11, "In every slot:"); c.text(X0 + 60, y + 11, "nothing"); P.pill(c, X1 - 60, y + 18, 60, "Look again")
        c.text(X0, y + 27, "Starts from slot 4")
    else:
        y = head(c, y, PAK, "Orchestra-90", "Ready. Slot 1")
        P.tabs(c, y, ("Settings", "About"), 0); y += 17
        scale(c, y, "Volume:", 60, "6")
        c.text(X0, y + 23, "Speakers:"); P.radio(c, X0 + 52, y + 16, "Two", True); P.radio(c, X0 + 92, y + 16, "One", False)
        P.pill(c, X0, y + 32, 64, "Test sound")
    return c


def other():
    """hardware TIGER has never heard of, and more classes than fit the list"""
    c = window("Other", MORE, 2, foot=(None, "Close"))
    y = head(c, TOP, BOARD, "Acme Relay Board", "Ready. Slot 3")
    c.h(X0, X1, y); y = status(c, y + 2, (("Slot", "3"), ("Relays", "8, all off")))
    c.h(X0, X1, y); c.text(X0, y + 11, "Acme Micro"); c.text(X0, y + 22, "Switches eight lamps or motors.")
    c.text(X0, y + 41, "Nothing to set.")
    return c


VIEWS = (("VSOUND", "Sound: three drivers", sound), ("VABOUT", "Its About page", lambda: sound(2)),
         ("VDISP", "Display: one driver, no device tabs", display), ("VMPI", "Multi-Pak: its own tab", mpi),
         ("VMPIO", "Multi-Pak: a pak's tab", lambda: mpi(1)), ("VOTHER", "Unknown hardware; a list that scrolls", other))
