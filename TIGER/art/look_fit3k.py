# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""3K-fit versions of the Look Book's Settings and deskTop windows (2026-12-07)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look_mock import *

def saveunder(x0, y0, x1, y1, d=2):
    cols = (x1 + d) // 8 - x0 // 8 + 1
    rows = y1 + d - y0 + 1
    return cols * rows

def titlebar(c, ins, x0, y0, x1, title):
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    stripes(c, x1 - 34, x1 - 6, y0 + 2, y0 + 10, v=0)
    c.rr(x0 + 4, y0 + 3, x0 + 13, y0 + 9, 2, fill=0, line=0)
    c.h(x0 + 6, x0 + 11, y0 + 6, 1)
    c.text(x0 + 18, y0 + 8, title, v=0, bold=True)

def settings3k():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Fri 2:01")
    x0, y0 = 32, 30
    x1, y1 = x0 + 181, y0 + 130
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, "Settings")
    fy = y1 - 19                                   # the foot's top line
    # the category list, KDE style: a narrow column that scrolls
    lx1 = x0 + 58
    c.fill(x0 + 1, y0 + 12, lx1, fy - 1, lambda x, y: QTR(x, y) if ins(x, y) else 0)
    c.v(lx1, y0 + 12, fy - 1)
    cats = ["Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Multi-Pak", "Sound", "Speech", "Printer", "Network"]
    first, shown = 3, 6
    yy = y0 + 15
    for t in cats[first:first + shown]:
        sel = t == "Speech"
        c.rr(x0 + 3, yy - 1, lx1 - 9, yy + 11, 3, fill=1 if sel else 0, line=1 if sel else 0)
        c.text(x0 + 6, yy + 8, t, v=0 if sel else 1)
        yy += 14
    # its scroll bar: arrows, dotted track, thumb
    sx = lx1 - 7
    c.fill(sx, y0 + 13, lx1 - 1, fy - 2, 0)
    c.fill(sx + 2, y0 + 20, lx1 - 3, fy - 9, QTR)
    for k in range(3):                              # up arrow
        c.h(sx + 3 - k, sx + 3 + k, y0 + 15 + k)
    for k in range(3):                              # down arrow
        c.h(sx + 3 - k, sx + 3 + k, fy - 4 - k)
    c.rr(sx + 1, y0 + 42, lx1 - 2, y0 + 62, 2, fill=1, line=1)
    # the page
    px0, py0, px1 = lx1 + 5, y0 + 15, x1 - 5
    tx = px0
    for k, t in enumerate(["Voice", "Words", "Device"]):
        on = k == 0
        w = c.tw(t) + 6
        c.rr(tx, py0, tx + w, py0 + 11, 3, fill=1 if on else 0, line=1)
        c.text(tx + 3, py0 + 8, t, v=0 if on else 1)
        tx += w + 1
    c.text(px1 - c.tw("1/3", F4), py0 + 7, "1/3", f=F4)
    c.h(px0, px1, py0 + 13)
    cy = py0 + 26
    c.text(px0, cy, "Voice")
    sx = px0 + 30
    for t, on in (("Male", True), ("Female", False)):
        w = c.tw(t) + 8
        c.rr(sx, cy - 8, sx + w, cy + 3, 3, fill=1 if on else 0, line=1)
        c.text(sx + 4, cy, t, v=0 if on else 1)
        sx += w - 1
    def slider(y, label, pos, lo, hi):
        c.text(px0, y, label)
        a, b = px0 + 30, px1 - 2
        c.rr(a, y - 4, b, y - 1, 1, fill=0, line=1)
        k = a + int((b - a) * pos)
        c.fill(a + 1, y - 3, k, y - 2, 1)
        c.rr(k - 4, y - 7, k + 4, y + 2, 3, fill=0, line=1)
        c.v(k, y - 5, y, 1)
        c.text(a, y + 9, lo, f=F4); c.text(b - c.tw(hi, F4), y + 9, hi, f=F4)
    slider(cy + 20, "Speed", 0.55, "slow", "fast")
    slider(cy + 43, "Pitch", 0.35, "low", "high")
    c.rr(px0, cy + 57, px1 - 2, cy + 69, 3, fill=0, line=1)
    c.text(px0 + 4, cy + 66, "Hello, I am TIGER.")
    # the foot: Say it at the left, Cancel and OK at the right
    c.h(x0 + 1, x1 - 1, fy)
    button(c, x0 + 6, y1 - 15, 40, "Say it")
    button(c, x1 - 96, y1 - 15, 42, "Cancel")
    button(c, x1 - 48, y1 - 15, 42, "OK", default=True)
    pointer(c, x0 + 24, y1 - 9)
    return c, saveunder(x0, y0, x1, y1)

def desktop3k():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["apps", "file", "folder", "view", "disk", "options"], "Fri 2:01")
    # drives rest on the desk like any icon (movable later); no shelf
    for k, (ic, t, sel) in enumerate(((I1["5.25"], "A: TIGER", False), (I1["3.5"], "B: Music", False), (I1["Hard"], "C: Hard", True))):
        y = 20 + k * 40
        c.blit(222, y, ic)
        tw = c.tw(t, F4); tx = 234 - tw // 2
        if sel: c.rr(tx - 3, y + 25, tx + tw + 2, y + 34, 2, fill=1, line=1)
        else: c.rr(tx - 2, y + 25, tx + tw + 1, y + 34, 2, fill=0, line=0)
        c.text(tx, y + 32, t, v=0 if sel else 1, f=F4)
    x0, y0, x1, y1 = 8, 18, 193, 141
    yc = window(c, x0, y0, x1, y1, "Hard Disk", path="/USER", status="8 files     12.4M free")
    files = [(I1["TigerWRITE"], "TigerWRITE", False), (I1["Letter"], "Letter", True), (I1["Notepad"], "Notepad", False),
             (I1["Games"], "Games", False), (I1["BACH.SNG"], "BACH.SNG", False), (I1["Roma"], "Roma", False),
             (I1["Calculator"], "Calculator", False), (I1["Tora"], "Tora", False)]
    for i, (ic, name, sel) in enumerate(files):
        cx = x0 + 24 + (i % 4) * 43
        iy = yc + 4 + (i // 4) * 40
        c.blit(cx - 12, iy, ic)
        pill_label(c, cx, iy + 30, name, sel)
    c.blit(10, 158, I1["Printer"]); pill_label(c, 22, 186, "Printer")
    c.blit(226, 158, I1["Trash"]); pill_label(c, 238, 186, "Trash")
    pointer(c, 150, 160)
    return c, saveunder(x0, y0, x1, y1)

out = (sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look"))
for name, fn in (("tiger-3k-settings.png", settings3k), ("tiger-3k-desktop.png", desktop3k)):
    c, n = fn()
    c.save(os.path.join(out, name))
    print(name, n, "bytes", "OK" if n <= 3072 else "OVER")
