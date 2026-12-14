# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""TIGER look, revision 3 for 256 x 192 (2026-12-07): tighter, sized to the screen and the pointer."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look_mock import *

MENUS = ["apps", "file", "folder", "view", "disk", "options", "help"]

def closebox(c, x, y):
    # 9 x 9 hit area: a white rounded square with a dash
    c.rr(x, y, x + 8, y + 8, 2, fill=0, line=0)
    c.h(x + 2, x + 6, y + 4, 1)

def titlebar(c, ins, x0, y0, x1, title):
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    closebox(c, x0 + 3, y0 + 2)
    te = c.text(x0 + 16, y0 + 8, title, v=0, bold=True)
    sx = max(x1 - 30, te + 6)
    if x1 - 5 - sx >= 8:
        stripes(c, sx, x1 - 5, y0 + 2, y0 + 10, v=0)

def arrow(c, x, y, up, v=1):
    for k in range(3):
        yy = (y + 2 + k) if up else (y + 5 - k)
        c.h(x + 3 - k, x + 3 + k, yy, v)

def vscroll(c, x, y0, y1, t0, t1):
    """an 8-dot scroll bar: 8x8 arrow buttons, a dotted track, a solid rounded thumb"""
    c.fill(x, y0, x + 7, y1, 0)
    c.v(x, y0, y1, 1)
    c.h(x, x + 7, y0 + 8); arrow(c, x + 1, y0 + 1, True)
    c.h(x, x + 7, y1 - 8); arrow(c, x + 1, y1 - 7, False)
    c.fill(x + 2, y0 + 10, x + 6, y1 - 10, QTR)
    c.rr(x + 1, t0, x + 6, t1, 2, fill=1, line=1)

def fit(c, t, maxw):
    """a name cut to fit maxw dots (no ellipsis: the full name is in the window title)"""
    if c.tw(t) <= maxw:
        return t
    while t and c.tw(t) > maxw:
        t = t[:-1]
    return t.rsplit(" ", 1)[0] if " " in t else t     # a whole word where it can


def drive_icon(c, cx, y, ic, dev, vol, sel, maxw=60):
    """(2026-12-12: devices by name, 0.727) the volume's name when a disk is in,
    the device's name (FD0:) when the drive is empty; drive letters are GEOS
    legacy only and not shown"""
    c.blit(cx - 12, y, ic)
    name = fit(c, vol if vol else dev + ":", maxw)
    tw = c.tw(name)
    tx = cx - tw // 2
    if sel:
        c.rr(tx - 3, y + 22, tx + tw + 2, y + 31, 2, fill=1, line=1)
    else:
        c.rr(tx - 2, y + 22, tx + tw + 1, y + 31, 2, fill=0, line=0)
    c.text(tx, y + 29, name, v=0 if sel else 1)

DRIVES = [("5.25", "FD0", None), ("3.5", "FD1", "Music"), ("Hard", "HD0", "TIGER OS"), ("Hard", "SD0", "Work"),
          ("Hard", "DW0", "Games"), ("Hard", "HD1", "Data"), ("3.5", "FD2", None), ("Hard", "SD1", None)]

def desktop_v3(nd, ptr=True):
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, MENUS, "Fri 2:01")
    # drives at the right: one column for up to 4, two columns for more
    cols = [234] if nd <= 4 else [211, 240]
    for i in range(nd):
        ic, l, n = DRIVES[i]
        col = i // 4 if nd > 4 else 0
        drive_icon(c, cols[col], 17 + (i % 4) * 34, I1[ic], l, n, l == "HD0", 28 if nd > 4 else 34)
    # the window: wider when the drives take one column
    x0, y0 = 3, 15
    x1 = 187 if nd > 4 else 217
    y1 = 151
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, "TIGER OS")
    # the path bar
    y = y0 + 12
    c.rr(x0 + 3, y + 1, x0 + 11, y + 9, 2, fill=0, line=1)
    c.h(x0 + 5, x0 + 9, y + 5); c.px(x0 + 6, y + 4); c.px(x0 + 6, y + 6); c.px(x0 + 7, y + 3); c.px(x0 + 7, y + 7)
    pw = c.tw("HD0:/TIGER OS/USER") + 8
    c.rr(x0 + 14, y + 1, x0 + 14 + pw, y + 9, 2, fill=0, line=1)
    c.text(x0 + 18, y + 7, "HD0:/TIGER OS/USER")
    c.h(x0, x1, y + 11)
    yc = y + 12
    fy = y1 - 9
    c.h(x0, x1, fy)
    c.fill(x0 + 1, fy + 1, x1 - 1, y1 - 1, lambda x, yy: 1 if ins(x, yy) else 0)
    c.text(x0 + 5, y1 - 2, "12 files   12.4M free", v=0)
    vscroll(c, x1 - 8, yc, fy - 1, yc + 12, yc + 40)
    files = [("TigerWRITE", "TigerWRITE", False), ("Letter", "Letter", True), ("Notepad", "Notepad", False),
             ("Games", "Games", False), ("BACH.SNG", "BACH.SNG", False), ("Roma", "Roma", False),
             ("Calculator", "Calculator", False), ("Tora", "Tora", False), ("Settings", "Settings", False),
             ("Music", "Music", False), ("Say & Play", "Say & Play", False), ("Letter", "Notes", False),
             ("Games", "Work", False), ("Letter", "Budget", False), ("BACH.SNG", "MOZART", False)]
    ncol = 4
    cw = (x1 - 9 - x0) // ncol
    for i, (ic, name, sel) in enumerate(files[:ncol * 3]):
        cx = x0 + 1 + cw // 2 + (i % ncol) * cw
        iy = yc + 3 + (i // ncol) * 33
        c.blit(cx - 12, iy, I1[ic])
        pill_label(c, cx, iy + 29, name, sel)
    c.blit(8, 157, I1["Printer"]); pill_label(c, 20, 186, "Printer")
    c.blit(226, 157, I1["Trash"]); pill_label(c, 238, 186, "Trash")
    if ptr: pointer(c, 140, 160)
    return c

def checkbox(c, x, y, t, on):
    c.rr(x, y - 7, x + 8, y + 1, 1, fill=0, line=1)
    if on:
        for k, (dx, dy) in enumerate(((2, -3), (3, -2), (4, -3), (5, -4), (6, -5))):
            c.px(x + dx, y + dy); c.px(x + dx, y + dy + 1)
    c.text(x + 12, y, t)

def settings_v3():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, MENUS, "Fri 2:01")
    x0, y0, x1, y1 = 3, 15, 251, 187
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, "Settings")
    fy = y1 - 16
    lx1 = x0 + 66
    c.fill(x0 + 1, y0 + 12, lx1, fy - 1, lambda x, y: QTR(x, y) if ins(x, y) else 0)
    c.v(lx1, y0 + 12, fy - 1)
    cats = ["Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Multi-Pak", "Sound", "Speech", "Printer", "Network"]
    yy = y0 + 14
    for t in cats:
        sel = t == "Speech"
        c.rr(x0 + 2, yy - 1, lx1 - 2, yy + 10, 3, fill=1 if sel else 0, line=1 if sel else 0)
        g = mini_glyph(t if t != "Network" else "Printer")
        c.art(x0 + 4, yy, g, v=0 if sel else 1)
        c.text(x0 + 18, yy + 8, t, v=0 if sel else 1)
        yy += 13
    px0, py0, px1 = lx1 + 5, y0 + 15, x1 - 5
    tx = px0
    for k, t in enumerate(["Voice", "Words", "Device"]):
        on = k == 0
        w = c.tw(t) + 8
        c.rr(tx, py0, tx + w, py0 + 11, 3, fill=1 if on else 0, line=1)
        c.text(tx + 4, py0 + 8, t, v=0 if on else 1)
        tx += w + 2
    c.text(px1 - c.tw("1/3", F4), py0 + 8, "1/3", f=F4)
    c.h(px0, px1, py0 + 13)
    cy = py0 + 26
    c.text(px0, cy, "Voice")
    sx = px0 + 34
    for t, on in (("Male", True), ("Female", False)):
        w = c.tw(t) + 10
        c.rr(sx, cy - 8, sx + w, cy + 3, 3, fill=1 if on else 0, line=1)
        c.text(sx + 5, cy, t, v=0 if on else 1)
        sx += w - 1
    def slider(y, label, pos, lo, hi):
        c.text(px0, y, label)
        a, b = px0 + 34, px1 - 2
        c.rr(a, y - 4, b, y - 1, 1, fill=0, line=1)
        k = a + int((b - a) * pos)
        c.fill(a + 1, y - 3, k, y - 2, 1)
        c.rr(k - 4, y - 8, k + 4, y + 3, 3, fill=0, line=1)     # an 9 x 12 knob
        c.v(k, y - 6, y + 1, 1)
        c.text(a, y + 10, lo, f=F4); c.text(b - c.tw(hi, F4), y + 10, hi, f=F4)
    slider(cy + 21, "Speed", 0.55, "slow", "fast")
    slider(cy + 45, "Pitch", 0.35, "low", "high")
    ty = cy + 68
    c.rr(px0, ty - 9, px1 - 46, ty + 3, 3, fill=0, line=1)
    c.text(px0 + 4, ty, "Hello, I am TIGER.")
    button(c, px1 - 42, ty - 9, 40, "Say it")
    checkbox(c, px0, ty + 18, "Read alerts aloud", True)
    checkbox(c, px0, ty + 31, "Speak menu items", False)
    c.h(x0 + 1, x1 - 1, fy)
    button(c, x0 + 5, y1 - 14, 52, "Defaults")
    button(c, x1 - 98, y1 - 14, 44, "Cancel")
    button(c, x1 - 50, y1 - 14, 44, "OK", default=True)
    pointer(c, px1 - 20, ty - 3)
    return c

if __name__ == "__main__":
  out = (sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look"))
  desktop_v3(8).save(os.path.join(out, "tiger-v3-desktop-8drives.png"))
  desktop_v3(3).save(os.path.join(out, "tiger-v3-desktop-3drives.png"))
  settings_v3().save(os.path.join(out, "tiger-v3-settings.png"))
  print("ok")
