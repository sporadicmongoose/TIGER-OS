#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_setpages.py - (2026-12-27) the four Settings pages that still open boxes of
their own: Clock, Drives, Memory and Users, 256 x 192. Drawn on the running
Settings window (art/settings_frame.txt: a capture of 0.8.29, dot for dot), in its
page: x 75-250, y 46-171. Rows are 14 apart, text on row + 9; every part that is
clicked is 9 rows high or more. Captured by art/viewer/mkview.py.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from look_setup import C, F8, S4                          # noqa: E402

CATS = ["Display", "Keyboard", "Joystick", "Sound", "Printer", "Clock", "Drives", "Memory", "Users", "System Info", "Thistle"]
X0, X1, Y0, Y1 = 75, 250, 46, 171
USERS = ["....###.....", "...#####....", "...#####....", "....###.....", "..#######...", ".#########..", ".#########.."]

THISTLE = ["..#.#.#.#..", "...#####...", "....###....", "...##.##...", "...#####...", "....###....", "..#..#..#..",
           "...#.#.#...", "....###...."]


def frame(name, foot=("Cancel", "OK")):
    c = C(256, 192)
    for y, r in enumerate(open(os.path.join(HERE, "settings_frame.txt")).read().split("\n")[:192]):
        for x, v in enumerate(r):
            c.px(x, y, v == "#")
    k = CATS.index(name)
    if name == "Thistle":                                 # its row, below the captured ones
        c.art(3, 147, THISTLE); c.text(17, 154, "Thistle")
    for row in (0, k):                                    # the old choice let go, the new one lit
        for y in range(25 + row * 12, 37 + row * 12):
            for x in range(1, 70):
                c.px(x, y, not c.get(x, y))
    c.fill(71, 24, 253, 41, 0); c.fill(71, 43, 253, 172, 0)
    c.text(X0, 35, name, bold=True)
    if foot[0] is None:
        c.fill(150, 174, 202, 189, 0)
    if foot[1] != "OK":
        c.fill(200, 174, 252, 189, 0); pill(c, 202, 176, 44, foot[1], True, 11)
    return c


def pill(c, x, y, w, t, on=False, h=11):
    """a tab, a button or one of a row of choices"""
    c.fill(x, y, x + w, y + h, 0)
    c.rr(x, y, x + w, y + h, 3, fill=1 if on else 0, line=1)
    c.text(x + (w - c.tw(t)) // 2 + 1, y + 8, t, v=0 if on else 1)


def dim(c, x0, y0, x1, y1):
    """greyed: every other dot let go. The words are drawn again, solid: dotted,
    letters 1 dot thick can't be read"""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x + y) & 1:
                c.px(x, y, 0)


def tabs(c, y, names, on, grey=()):
    x = X0
    for k, t in enumerate(names):
        w = c.tw(t) + 10
        pill(c, x, y, w, t, k == on)
        if k in grey:
            dim(c, x, y, x + w, y + 11); c.text(x + (w - c.tw(t)) // 2 + 1, y + 8, t)
        x += w + 3


def pills(c, y, label, names, on, x=X0 + 40, w=28, dim=()):
    c.text(X0, y + 8, label)
    for k, t in enumerate(names):
        pill(c, x + k * (w + 3), y, w, t, k == on)
        if k in dim:
            for j in range(y + 2, y + 10):
                for i in range(x + k * (w + 3) + 3, x + k * (w + 3) + w - 2):
                    if (i + j) & 1:
                        c.px(i, j, 0)


def scrollbar(c, x, y0, y1, first, show, total):
    """10 dots wide with its lines, an arrow at each end, a dotted track, the part
    on show as a solid block; only where there is more than fits"""
    c.fill(x, y0, x + 10, y1, 0); c.rr(x, y0, x + 10, y1, 0, fill=0, line=1)
    for yy, up in ((y0 + 3, True), (y1 - 6, False)):
        for j in range(4):
            n = j if up else 3 - j
            c.h(x + 5 - n, x + 5 + n, yy + j)
    c.h(x, x + 10, y0 + 9); c.h(x, x + 10, y1 - 9)
    a, b = y0 + 10, y1 - 10
    c.fill(x + 1, a, x + 9, b, lambda i, j: (i + j) & 1)
    h = max(8, (b - a + 1) * show // total)
    t = a + (b - a + 1 - h) * first // max(1, total - show)
    c.fill(x + 1, t, x + 9, t + h - 1, 0); c.fill(x + 2, t + 1, x + 8, t + h - 2, 1)


def listbox(c, y, rows, on, show, first=0):
    """rows of (name, detail, detail's x)"""
    more = len(rows) > show
    y1, xr = y + show * 12 + 2, X1 - (10 if more else 0)
    c.rr(X0, y, X1, y1, 0, fill=0, line=1)
    for k, (a, b, bx) in enumerate(rows[first:first + show]):
        yy = y + 1 + k * 12
        if k + first == on:
            c.fill(X0 + 1, yy, xr - 1, yy + 12, 1)
        v = 0 if k + first == on else 1
        c.text(X0 + 5, yy + 9, a, v=v); c.text(bx, yy + 9, b, v=v)
    if more:
        scrollbar(c, xr, y, y1, first, show, len(rows))
    return y1


def spin(c, x, y, w, t):
    """a value with up and down at its right"""
    c.rr(x, y, x + w, y + 12, 2, fill=0, line=1); c.text(x + 5, y + 9, t)
    xs = x + w - 11
    c.v(xs, y, y + 12); c.h(xs, x + w, y + 6)
    for j in range(3):
        c.h(xs + 6 - j, xs + 6 + j, y + 2 + j); c.h(xs + 4 + j, xs + 8 - j, y + 8 + j)


def radio(c, x, y, t, on):
    S4.radio(c, x, y, t, on)


DRIVES = (("FD0:", "Floppy, 5.25 in., 40 tracks", 107), ("FD1:", "Floppy, 3.5 in., 80 tracks", 107),
          ("HD0:", "SD card image", 107), ("DW0:", "DriveWire", 107), ("Add a drive...", "", 107))


MANY = DRIVES[:4] + (("VH0:", "Virtual hard disk", 107), ("RD0:", "RAM disk", 107), DRIVES[4])


def drives(on=0, rows=DRIVES, first=0):
    c = frame("Drives")
    y = listbox(c, Y0, rows, on, 5, first) + 5
    if on < 2:
        pills(c, y, "Tracks:", ("35", "40", "80"), 1 + on)
        pills(c, y + 14, "Sides:", ("1", "2"), 1)
        pills(c, y + 28, "Size:", ("5.25", "3.5"), on)
        pill(c, X1 - 52, y + 28, 52, "Remove")
    elif on < len(rows) - 1:
        c.text(X0, y + 8, "Type:"); c.text(X0 + 32, y + 8, rows[on][1]); pill(c, X1 - 52, y, 52, "Change")
        c.text(X0, y + 25, "Names change when"); c.text(X0, y + 35, "TIGER starts again.")
        pill(c, X1 - 52, y + 28, 52, "Remove")
    else:
        c.text(X0, y + 8, "Pick what to add:")
        x = X0
        for t in ("Floppy", "Hard drive", "DriveWire"):
            w = c.tw(t) + 12; pill(c, x, y + 14, w, t); x += w + 4
        x = X0
        for t in ("SD card", "RAM disk"):
            w = c.tw(t) + 12; pill(c, x, y + 28, w, t); x += w + 4
    return c


def memory(tab=0, hyfs=None, many=False):
    """hyfs: None no HyFS drive, "all" every drive (Swap files is greyed), "some"
    beside others (only its row is)"""
    c = frame("Memory")
    tabs(c, Y0, ("Swap files", "Windows"), tab, (0,) if hyfs == "all" else ())
    y = Y0 + 17
    if tab == 0:
        c.text(X0, y + 7, "Disk space TIGER uses as"); c.text(X0, y + 17, "extra memory.")
        y += 25; c.h(X0, X1, y)
        for k, (d, s, f) in enumerate((("HD0:", "256K", "12M free"), ("FD0:", "16K", "88K free"),
                                       ("FD1:", "None", "216K free"))):
            yy = y + 5 + k * 16
            if hyfs == "some" and k == 0:
                s, f = "None", "HyFS" if many else "HyFS: not needed"
            c.text(X0, yy + 9, d); spin(c, X0 + 34, yy, 56, s); c.text(X0 + 97, yy + 9, f)
            if hyfs == "some" and k == 0:
                dim(c, X0 + 34, yy, X0 + 90, yy + 12); c.text(X0 + 39, yy + 9, s)
        if many:
            scrollbar(c, X1 - 10, y + 4, y + 51, 0, 3, 6)
        y += 56; c.h(X0, X1, y)
        c.text(X0, y + 11, "A hard drive is the best place."); c.text(X0, y + 21, "Floppy disks are much slower.")
    else:
        c.text(X0, y + 7, "Keep what is behind windows:")
        y += 12
        for k, (a, b) in enumerate((("In memory", "Best with floppy disks"),
                                    ("Hard drive, faster files", "Windows open a moment slower"),
                                    ("Hard drive, bigger programs", "Recommended"))):
            radio(c, X0, y + k * 25, a, k == 2); c.text(X0 + 12, y + k * 25 + 17, b)
        y += 77; c.h(X0, X1, y)
        c.text(X0, y + 11, "Changes when TIGER starts again.")
    return c


def users(many=False):
    c = frame("Users", (None, "Close"))
    who = [("Alex", "Administrator", 172), ("Sam", "", 172), ("Guest", "", 172)]
    if many:
        who += [(n, "", 172) for n in ("Kim", "Lee", "Office", "Pat")]
    y = listbox(c, Y0, who, 4 if many else 1, 5, 2 if many else 0) + 5
    from look_setup import checkbox
    checkbox(c, X0, y + 9, "Administrator", False)
    c.text(X0 + 12, y + 20, "Can add and delete accounts")
    x = X0
    for t in ("Add...", "Delete"):
        w = c.tw(t) + 12; pill(c, x, y + 29, w, t); x += w + 4
    return c


def clock():
    c = frame("Clock")
    y = Y0
    c.text(X0, y + 9, "Date:"); spin(c, X0 + 34, y, 74, "12/27/2026")
    c.text(X0, y + 26, "Time:"); spin(c, X0 + 34, y + 17, 74, "3:12 PM")
    y += 37; c.h(X0, X1, y)
    c.text(X0, y + 13, "Date order:")
    for k, t in enumerate(("12/27/26", "27/12/26", "26-12-27")):
        radio(c, X0 + 72, y + 6 + k * 13, t, k == 0)
    y += 47; c.h(X0, X1, y)
    c.text(X0, y + 13, "Show time as:"); radio(c, X0 + 72, y + 6, "3:12 PM", True); radio(c, X0 + 72, y + 19, "15:12", False)
    return c



ITEMS = ("Date and time", "Cartridges", "Printer and serial port", "Sound",
         "Joystick or mouse", "Monitor")


def thistle(off=(), held=(), here=True):
    """what TIGER takes from Thistle at every start. off: switched off; held:
    Thistle keeps it back (block byte 45: bit 0 the first, bit 1 the second,
    bit 2 the last four, always together). All storage follows Thistle: no switch"""
    from look_setup import checkbox
    c = frame("Thistle")
    if not here:
        c.text(X0, Y0 + 9, "TIGER was not started by Thistle."); c.text(X0, Y0 + 23, "It uses its own settings.")
    else:
        c.text(X0, Y0 + 6, "At each start, take from Thistle:")
        for k, t in enumerate(ITEMS):
            y = Y0 + 19 + k * 12
            checkbox(c, X0, y, t, k not in off and k not in held)
            if k in held:
                dim(c, X0, y - 8, X0 + 9, y + 2)
                c.text(X1 - c.tw("Not shared"), y, "Not shared")
    y = Y1 - 24
    c.h(X0, X1, y - 5)
    if here:
        c.text(X0, y + 4, "All drives always follow Thistle.")
    pill(c, X0, y + 12, 108, "Make a Thistle disk...")
    if here:
        t = "3F7A01C2"; c.text(X1 - c.tw(t), y + 20, t); c.text(X1 - c.tw(t) - 14, y + 20, "ID")
    return c


def box(c, w, h, title):
    """a box over the page: a title bar, a rule above its buttons"""
    x0, y0 = (256 - w) // 2, (192 - h) // 2 + 4
    x1, y1 = x0 + w, y0 + h
    c.fill(x0 + 2, y0 + 2, x1 + 2, y1 + 2, 1)
    c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, 1); c.text(x0 + 9, y0 + 8, title, v=0)
    c.h(x0, x1, y1 - 18)
    return x0, y0, x1, y1


def make():
    c = thistle()
    x0, y0, x1, y1 = box(c, 196, 112, "Make a Thistle disk")
    x, y = x0 + 9, y0 + 18
    c.text(x, y + 8, "Drive:")
    pill(c, x + 32, y, 34, "FD0:"); pill(c, x + 69, y, 34, "FD1:", True)
    c.text(x, y + 25, "Everything on the disk in FD1:"); c.text(x, y + 35, "will be erased.")
    c.text(x, y + 51, "The settings come from TIGER. The"); c.text(x, y + 61, "boot list and colors start fresh.")
    pill(c, x1 - 128, y1 - 15, 66, "Make disk"); pill(c, x1 - 58, y1 - 15, 50, "Cancel", True)
    return c


def warn(admin=True):
    c = thistle()
    if admin:
        x0, y0, x1, y1 = box(c, 196, 102, "This is a Thistle disk")
        x, y = x0 + 9, y0 + 16
        c.text(x, y + 6, "FD1: holds a Thistle disk.")
        c.text(x, y + 21, "This disk:"); c.text(x + 86, y + 21, "5B20C41E")
        c.text(x, y + 31, "TIGER started with:"); c.text(x + 86, y + 31, "3F7A01C2")
        c.text(x, y + 47, "Replace it? All of its settings"); c.text(x, y + 57, "will be lost.")
        pill(c, x1 - 118, y1 - 15, 56, "Replace"); pill(c, x1 - 58, y1 - 15, 50, "Cancel", True)
    else:
        x0, y0, x1, y1 = box(c, 196, 62, "This is a Thistle disk")
        c.text(x0 + 9, y0 + 25, "Only an administrator can do this.")
        pill(c, x1 - 58, y1 - 15, 50, "OK", True)
    return c


VIEWS = (("PDRIVES", "Drives: a floppy drive", lambda: drives(0)), ("PDRIVEH", "Drives: another kind", lambda: drives(2)),
         ("PDRIVEA", "Drives: adding one", lambda: drives(4)), ("PMEM", "Memory: swap files", lambda: memory(0)),
         ("PWIN", "Memory: windows", lambda: memory(1)),
         ("PMEMH", "Memory: every drive is HyFS", lambda: memory(1, "all")),
         ("PMEMS", "Memory: HyFS beside another kind", lambda: memory(0, "some")), ("PUSERS", "Users", users), ("PUSERSM", "Users: more than fit", lambda: users(True)),
         ("PDRIVEM", "Drives: more than fit", lambda: drives(4, MANY, 1)),
         ("PMEMM", "Memory: more drives than fit", lambda: memory(0, None, True)), ("PCLOCK", "Clock", clock),
         ("PTHIS", "Thistle", thistle), ("PTHISH", "Thistle: one off, four not shared", lambda: thistle((1,), (2, 3, 4, 5))),
         ("PTHISN", "Not started by Thistle", lambda: thistle(here=False)), ("PTHISM", "Making a disk", make),
         ("PTHISW", "An administrator's warning", warn), ("PTHISU", "Anyone else", lambda: warn(False)))
