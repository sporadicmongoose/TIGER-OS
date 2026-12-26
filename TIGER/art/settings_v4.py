# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Settings, revision 4 (2026-12-20): one resizable window, the panel inside it."""
import sys, os
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], os.path.dirname(os.path.abspath(__file__))]
from look_v3 import *

EXTRA = {"Joystick": ["....##......", "....##......", ".....#......", ".....#......", "..#######...",
                      ".#.......#..", ".#########.."],
         "System Info": ["...####.....", "..#....#....", "......#.....", ".....#......", ".....#......",
                         "............", ".....#......"]}
def glyph(t):
    return EXTRA[t] if t in EXTRA else mini_glyph(t)
CATS = [("Display", "Screen, desk and theme"), ("Keyboard", ""), ("Joystick", ""), ("Sound", ""),
        ("Printer", ""), ("Clock", ""), ("Drives", ""), ("Memory", ""), ("System Info", "")]

def grip(c, x1, y1):
    for k, n in enumerate((2, 5, 8)):
        for i in range(n):
            c.px(x1 - 2 - i, y1 - 2 - n + 1 + i, 1)

def radio(c, x, y, t, on):
    c.rr(x, y, x + 8, y + 8, 4, fill=0, line=1)
    if on: c.rr(x + 2, y + 2, x + 6, y + 6, 2, fill=1, line=1)
    c.text(x + 12, y + 7, t)

def popup(c, x0, y0, x1, t):
    c.rr(x0, y0, x1, y0 + 12, 3, fill=0, line=1)
    c.text(x0 + 4, y0 + 9, t)
    for k in range(3): c.h(x1 - 9 + k, x1 - 5 - k, y0 + 5 + k)

def settings(x0, y0, x1, y1, icons, name, cur="Display", panel=None):
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps","file","folder","view","disk","options"], "Sun 12:02 PM")
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    if x1 < W - 3: c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, "Settings")
    fy = y1 - 17
    lx1 = x0 + (70 if icons else 52)
    c.v(lx1, y0 + 12, fy - 1)
    # the list: rows 12 lines; the bar covers the whole row, text 2 lines below its top
    yy = y0 + 13
    for t, _ in CATS:
        if yy + 12 > fy: break
        sel = t == cur
        if sel: c.fill(x0 + 1, yy, lx1 - 1, yy + 11, lambda x, y: 1 if ins(x, y) else 0)
        tx = x0 + 4
        if icons:
            c.art(x0 + 3, yy + 2, glyph(t), v=0 if sel else 1); tx = x0 + 17
        c.text(tx, yy + 9, t if icons or t != "System Info" else "Sys Info", v=0 if sel else 1)
        yy += 12
    px0, px1 = lx1 + 5, x1 - 5
    if panel:
        panel(c, px0, px1, y0, fy)
    else:
        display_panel(c, px0, px1, y0, fy)
    c.h(x0 + 1, x1 - 1, fy)
    button(c, x0 + 5, y1 - 14, 50, "Defaults")
    button(c, x1 - 101, y1 - 14, 44, "Cancel")
    button(c, x1 - 53, y1 - 14, 40, "OK", default=True)
    grip(c, x1, y1)
    c.save(os.path.join(OUT, name), scale=2)

def display_panel(c, px0, px1, y0, fy):
    y = y0 + 23
    c.text(px0, y, "Display", bold=True)
    y += 6; c.h(px0, px1, y)
    y += 5
    c.text(px0, y + 7, "Screen"); radio(c, px0 + 40, y, "Black and white", True)
    y += 11; radio(c, px0 + 40, y, "Green", False)
    y += 15
    c.text(px0, y + 9, "Theme"); popup(c, px0 + 40, y, px1, "Look Book")
    y += 17
    c.text(px0, y + 9, "Title"); 
    hx = px0 + 40
    for t, on in (("Left", True), ("Centre", False)):
        w = c.tw(t) + 10
        c.rr(hx, y, hx + w, y + 12, 3, fill=1 if on else 0, line=1)
        c.text(hx + 5, y + 9, t, v=0 if on else 1); hx += w - 1
    y += 18
    c.text(px0, y + 7, "Desk")
    pats = [DESK, HALF, QTR, EIGHTH, LIGHT, lambda x, y: 1 if x % 4 == 0 or y % 4 == 0 else 0,
            lambda x, y: 1 if (x + y) % 4 == 0 else 0, lambda x, y: 0]
    sx, sy = px0 + 40, y - 2
    for k, p in enumerate(pats):
        if sx + 15 > px1: sx, sy = px0 + 40, sy + 15
        if k == 0: c.rr(sx - 2, sy - 2, sx + 16, sy + 14, 2, fill=1, line=1)
        c.rr(sx, sy, sx + 14, sy + 12, 1, fill=0, line=1)
        c.fill(sx + 2, sy + 2, sx + 12, sy + 10, p)
        sx += 17
    y = sy + 20
    if y + 14 < fy:
        c.text(px0, y + 9, "Picture"); popup(c, px0 + 40, y, px1, "None")


def heading(c, px0, px1, y, t):
    c.text(px0, y, t, bold=True); c.h(px0, px1, y + 6)

def driver_list(c, x0, y0, x1, rows, chosen, dflt):
    """a framed list of drivers: the default one marked with a filled dot, the chosen row inverted"""
    y1 = y0 + 3 + 12 * len(rows)
    c.rr(x0, y0, x1, y1, 2, fill=0, line=1)
    yy = y0 + 2
    for k, (t, st) in enumerate(rows):
        sel = k == chosen
        if sel: c.fill(x0 + 1, yy, x1 - 1, yy + 11, 1)
        v = 0 if sel else 1
        if k == dflt:
            c.rr(x0 + 4, yy + 3, x0 + 8, yy + 7, 2, fill=v, line=v)
        c.text(x0 + 13, yy + 9, t, v=v)
        if st: c.text(x1 - 4 - c.tw(st, F4), yy + 9, st, v=v, f=F4)
        yy += 12
    return y1

def printer_panel(c, px0, px1, y0, fy):
    y = y0 + 23
    heading(c, px0, px1, y, "Printer")
    y += 14
    c.text(px0, y, "Choose a printer:", f=F4)
    rows = [("None", ""), ("Text only", ""), ("Epson ESC/P", "SP0:"), ("Tandy DMP", ""), ("Star NX", "")]
    y = driver_list(c, px0, y + 3, px1, rows, 2, 2) + 4
    c.rr(px0 + 3, y + 3, px0 + 7, y + 7, 2, fill=1, line=1)
    c.text(px0 + 12, y + 8, "= the default printer", f=F4)
    y += 13
    button(c, px0, y, 66, "Make default")
    button(c, px0 + 70, y, 48, "Options...")
    button(c, px1 - 40, y, 40, "Test")

def sysinfo_panel(c, px0, px1, y0, fy):
    y = y0 + 23
    heading(c, px0, px1, y, "System Info")
    y += 10
    # a header card: the machine, big, then its two key figures
    c.rr(px0, y, px1, y + 30, 3, fill=1, line=1)
    c.text(px0 + 5, y + 10, "Color Computer 2", v=0, bold=True)
    c.text(px0 + 5, y + 20, "TIGER 0.773", v=0, f=F4)
    c.text(px0 + 5, y + 28, "6809E, 0.89 MHz", v=0, f=F4)
    y += 35
    def bar(y, label, used, total, frac):
        c.text(px0, y + 7, label)
        a, b = px0 + 40, px1
        c.rr(a, y, b, y + 8, 2, fill=0, line=1)
        c.fill(a + 1, y + 1, a + 1 + int((b - a - 2) * frac), y + 7, HALF)
        t = f"{used} of {total}"
        c.text(b - c.tw(t, F4), y + 16, t, f=F4)
        return y + 20
    y = bar(y, "Memory", "41K", "64K", 0.64)
    y = bar(y, "FD0:", "463K", "720K", 0.64)
    # devices, grouped
    for grp, items in (("Devices", [("Screen", "VDG, 256 x 192"), ("Printer", "Epson, SP0:"),
                                    ("Joystick", "Right, mouse"), ("Sound", "DAC, 6-bit")]),):
        c.text(px0, y + 7, grp, bold=True); y += 10
        for k, v in items:
            if y + 9 > fy - 2: break
            c.text(px0 + 4, y + 7, k, f=F4); c.text(px0 + 44, y + 7, v, f=F4); y += 9
    button(c, px1 - 40, fy - 15, 40, "Copy")

settings(0, 13, 255, 191, True, "settings-v4-full.png")
settings(20, 24, 219, 180, False, "settings-v4-small.png")
settings(0, 13, 255, 191, True, "settings-v4-printer.png", "Printer", printer_panel)
settings(0, 13, 255, 191, True, "settings-v4-sysinfo.png", "System Info", sysinfo_panel)


def memory_panel(c, px0, px1, y0, fy, backing="Swap (HD0:)", bfree="1024K", btotal="1024K", bfrac=1.0,
                 space=None):
    """(2026-12-26) System Info > Memory, the Fixer's layout: what programs can
    still use first, then what the system holds; RAM and disk never added together.
    The figures are examples until MemStats gives the real ones."""
    y = y0 + 23
    heading(c, px0, px1, y, "System Info")
    y += 9
    tx = px0
    for k, t in enumerate(("General", "Memory", "Devices")):
        on = k == 1
        w = c.tw(t, F4) + 10
        c.rr(tx, y, tx + w, y + 10, 4, fill=1 if on else 0, line=1)
        c.text(tx + 5, y + 8, t, v=0 if on else 1, f=F4)
        tx += w + 3
    y += 16
    def row(y, label, free, total, frac):
        """one line: the name, a bar (free in white, used in the pattern), "9K of 64K" """
        c.text(px0 + 2, y + 7, label, f=F4)
        a, b = px0 + 52, px0 + 104
        c.rr(a, y, b, y + 8, 2, fill=0, line=1)
        u = int((b - a - 2) * (1 - frac))
        if u > 0:
            c.fill(b - 1 - u, y + 1, b - 1, y + 7, HALF)
        t = free + " of " + total
        c.text(px1 - c.tw(t, F4), y + 7, t, f=F4)
        return y + 11
    c.text(px0, y + 7, "Free for programs", bold=True); y += 11
    y = row(y, "Main RAM", "9K", "64K", 9 / 64)
    y = row(y, "Expansion", "200K", "512K", 200 / 512)
    y = row(y, backing, bfree, btotal, bfrac)
    c.text(px0, y + 7, "Used by the system", bold=True); y += 11
    for k, v in (("TIGER and drivers", "23K"), ("HyFS", "6K"), ("Disk cache, screens", "14K")):
        c.text(px0 + 2, y + 7, k, f=F4)
        c.text(px1 - c.tw(v, F4), y + 7, v, f=F4)
        y += 9
    if space:
        c.h(px0, px1, y + 1)
        c.text(px0 + 2, y + 9, "Address space", f=F4)
        c.text(px1 - c.tw(space, F4), y + 9, space, f=F4)
    button(c, px1 - 40, fy - 15, 40, "Copy")


settings(0, 13, 255, 191, True, "settings-v4-memory.png", "System Info", memory_panel)
settings(0, 13, 255, 191, True, "settings-v4-memory-hyfs.png", "System Info",
         lambda c, a, b, y0, fy: memory_panel(c, a, b, y0, fy, "HyFS (HD0:)", "86M", "120M", 86 / 120, "16M"))

