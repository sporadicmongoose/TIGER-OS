#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""anymode.py - (2026-12-27) one design for every video mode.

The master is 640 x 225 x 16: the space of 640 x 225 x 4 and the colours of
320 x 225 x 16. No Color Computer has it; art/viewer/imaginary-640x16.patch gives it to
XRoar ($FF99 = $7F, 320 bytes a row, the GIME's own dot clock and line timing). Every
real mode is scaled down from it, never up.

A mode is only its width, height and colours. Everything else follows:
  1. Places. 512 and 640 dots across have 2 dots to a place, so a part keeps its
     shape (256 or 320 places wide).
  2. Space. The deskTop's right column, Trash and task bar keep to their edges; the
     window takes what is left; its icons fill as many columns as fit. Nothing is
     squeezed: a smaller screen shows less of it.
  3. Fonts. By the places and the dots in one: never scaled.
  4. Colours. 16: the reference's. 4: black, light grey, buff, orange (or the nearest a
     fixed palette has). 2: black and white, with the parts' own 2-colour drawing.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import icons_industrial as HAND                           # noqa: E402
import icons_master as MASTER                             # noqa: E402
import look_coco3_desk as D                               # noqa: E402
from tiger_faces import PEN256 as F8N                     # noqa: E402
from tiger_gime import F320S                              # noqa: E402



class S(D.S):
    """icons from the master: as drawn at 512 and 640 across, scaled down at 256 and
    320. In 2 colours at 256 and 320, drawn by hand: the special case"""

    def icon(s, x, y, name):
        f = MASTER.master if s.xs == 2 else MASTER.icon
        a, b, c = f(name, 16), f(name, 4), f(name, 2) if s.xs == 2 else HAND.icon(name, 2)
        for j in range(21):
            for i in range(24 * s.xs):
                if (a[j][i] or c[j][i]) and 0 <= x * s.xs + i < s.w:
                    s.p[y + j][x * s.xs + i] = ("i", (a[j][i] or "W", b[j][i] or "W", c[j][i] or "W"))


def desktop(w, h, menu=False):
    """the deskTop for a screen of w x h dots, in tones"""
    D.XS = 2 if w >= 512 else 1
    D.W, D.H = w // D.XS, h
    D.FONT = None if D.W >= 320 or D.XS == 2 else (F8N, 5) if D.W >= 256 else (F320S, 6)
    pw, foot = D.W, h - D.BAR
    s = S()
    m = 8 if pw >= 320 else 4                             # the margin
    wide = pw >= 200                                      # room for the right column
    right = pw - m - 1
    if wide:
        cx = pw - 3 - (s_tw(s, "TIGER OS") + 5) // 2
        pitch = 40 if h >= 225 else 37
        s.desk(cx, foot - 39, "Trash", "Trash"); s.desk(m + 22, foot - 39, "Printer", "Printer")
        for k, (n, t) in enumerate((("Hard disk", "TIGER OS"), ("3 1/2\" disk", "Music"),
                                    ("5 1/4\" disk", "Backup"))):
            if m + (k + 1) * pitch <= foot - 40:
                s.desk(cx, m + k * pitch, n, t, k == 0)
        right = cx - (s_tw(s, "TIGER OS") + 5) // 2 - 6
    cols = max(1, (right - m - 2) // 48)
    n = min(len(D.APPS), cols * 2)
    row = 42 if h >= 225 else 40
    x0, y0, x1, y1 = m, m, right, m + 26 + 4 + 2 * row + 15
    menus = ("file", "edit", "view", "disk")
    y = s.window(x0, y0, x1, y1, "Applications", menus)
    for k, (i, t) in enumerate(D.APPS[:n]):
        c, yy = x0 + (x1 - x0) * (2 * (k % cols) + 1) // (2 * cols), y + 4 + k // cols * row
        s.icon(c - 12, yy, i); s.label(c, yy + 31, t, k == 0)
    s.fill(x0 + 1, y1 - 12, x1 - 1, y1 - 1, D.G); s.fill(x0, y1 - 13, x1, y1 - 13, D.K)
    s.small = True
    x = x0 + 8
    for t in ("10 items", "1 selected", "12.4M free"):    # as many as fit
        if x + s.tw(t) < x1 - 4:
            x = s.text(x, y1 - 3, t) + 7
    s.small = False
    s.taskbar((("Applications", True),))
    if menu:
        D.menu(s)
    else:
        s.pointer(x0 + (x1 - x0) // (2 * cols) + 18, y + 14)
    return s


def s_tw(s, t):
    s.small = True; w = s.tw(t); s.small = False
    return w


def letters(s, colours):
    """each dot's colour, by its letter in CODES: rows of letters"""
    xs, out = s.xs, []
    for y, r in enumerate(s.p):
        o = []
        for x, (t, v) in enumerate(r):
            p = x // xs                                   # the place
            if t == "i":
                c = v[(16, 4, 2).index(colours)]
                c = {"O": "K"}.get(c, c) if colours == 2 else c
            elif t == "t":
                c = "W" if colours == 2 else "K"
            elif t == "q":
                dot = p % 8 in (0, 1) and y % 8 in (0, 1)
                c = "Q" if colours == 16 else "L" if colours == 4 else "K" if dot else "W"
            elif t == "s":
                c = "D" if colours == 16 else "K" if colours == 2 else "K" if (p + y) % 2 else "L"
            elif t == "a":
                c = "O" if colours > 2 else "W" if v == D.AS[1] else "K"
            elif colours == 2:
                c = "W" if v >= 0.5 else "K"
            else:
                c = "K" if v < 0.2 else "W" if v > 0.8 else "L" if v > 0.5 else "D" if colours == 16 else "K"
            o.append(c)
        out.append(o)
    return out
