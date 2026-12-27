#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_setup.py - (2026-12-27) the first start as one box, "Set up TIGER":
the account, the date and time, the screen; and the box at later starts.
256 x 192. The box with its shadow is 26 bytes by 116 rows, 3,016 bytes: under
the 3,030 a stock 64K can save under a box. It replaces the four boxes in a
row, and look_users.py's first_admin and first_user.

Usage: look_setup.py [OUTDIR]   (writes setup.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")   # (before the imports, which set their own)
os.makedirs(OUT, exist_ok=True)                           # (settings_v4 writes there as it loads)
from look_v3 import *                                     # noqa: E402,F403
from look_users import field, popup                       # noqa: E402
import settings_v4 as S4                                  # noqa: E402
from gui_assets import TICK, bits                 # noqa: E402

F8.update(load_font(ROOT + "/fonts/tiger8n.txt"))         # the 60-column system font
X0, Y0, X1, Y1 = 24, 38, 229, 151
SIDE = X0 + 66                                            # the list of steps' right edge
PX = SIDE + 8


def radio(c, x, y, t, on):
    S4.radio(c, x, y - 7, t, on)                          # y the text's baseline


def button(c, x0, y0, w, t, default=False):
    """as look_mock's, its text never bold: bold closes up the narrow letters"""
    x1, y1 = x0 + w, y0 + 12
    ins = c.rr(x0, y0, x1, y1, 3, fill=1 if default else 0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 1)
    c.text((x0 + x1 - c.tw(t)) // 2 + 1, y0 + 8, t, v=0 if default else 1)


def head(c, y, t):
    c.text(PX, y, t); c.h(PX, X1 - 8, y + 4)


def frame(steps, now, title="Set up TIGER"):
    c = C(W, H); c.fill(0, 0, W - 1, H - 1, DESK)
    ins = c.rr(X0, Y0, X1, Y1, 3, fill=0, line=1)
    c.shadow_of(ins, X0, Y0, X1, Y1, 2)
    c.fill(X0 + 1, Y0 + 1, X1 - 1, Y0 + 11, lambda x, y: 1 if ins(x, y) else 0)
    c.text(X0 + 8, Y0 + 8, title, v=0)
    c.h(X0 + 1, X1 - 1, Y1 - 18)
    if steps:
        c.v(SIDE, Y0 + 12, Y1 - 19)
        for k, s in enumerate(steps):
            y = Y0 + 17 + k * 15
            if k == now:
                c.fill(X0 + 1, y, SIDE - 1, y + 11, 1)
            if k < now:
                bits(c, X0 + 4, y + 2, TICK)
            c.text(X0 + 15, y + 8, s, v=0 if k == now else 1)
    return c


def foot(c, back, nxt):
    if back:
        button(c, PX, Y1 - 15, 44, "Back")
    button(c, X1 - 58, Y1 - 15, 52, nxt, default=True)


STEPS = ["Account", "Date, time", "Screen"]


def account():
    c = frame(STEPS, 0)
    y = Y0 + 25
    head(c, y, "Create your account")
    c.text(PX, y + 18, "Name:"); field(c, PX, y + 32, X1 - 8, "Alex", caret=True)
    c.text(PX, y + 47, "This account manages")
    c.text(PX, y + 57, "this computer.")
    foot(c, False, "Next")
    return c


def clock():
    c = frame(STEPS, 1)
    y = Y0 + 25
    head(c, y, "Date and time")
    lx = PX + 30
    c.text(PX, y + 16, "Date:"); field(c, lx, y + 16, lx + 50, "12/27/26", caret=True)
    c.text(PX, y + 31, "Time:"); field(c, lx, y + 31, lx + 50, "3:12 PM")
    c.text(PX, y + 46, "Order:"); popup(c, lx, y + 46, lx + 66, "MM/DD/YY")
    radio(c, PX, y + 61, "12-hour", True); radio(c, PX + 58, y + 61, "24-hour", False)
    foot(c, True, "Next")
    return c


def screen(look="White", fills=False):
    """the 2-colour screen: its look changes at once; the red or blue question
    only comes with colour fills, which need it"""
    c = frame(STEPS, 2)
    y = Y0 + 25
    head(c, y, "Choose a look")
    radio(c, PX, y + 15, "White", look == "White")
    radio(c, PX, y + 27, "Green (clearer on a TV)", look == "Green")
    if look == "White":
        c.h(PX, X1 - 8, y + 33)
        checkbox(c, PX, y + 44, "Color fills (color TV)", fills)
        if fills:
            c.text(PX, y + 55, "This box is:")
            radio(c, PX, y + 66, "Red", True); radio(c, PX + 40, y + 66, "Blue", False)
            swatch(c, X1 - 38, y + 48)
    foot(c, True, "Finish")
    return c


def swatch(c, x, y):
    """alternate dots: red or blue on a colour TV"""
    c.rr(x, y, x + 29, y + 19, 2, fill=0, line=1)
    c.fill(x + 2, y + 2, x + 27, y + 17, lambda i, j: i & 1)


def monitor():
    c = frame(STEPS, 2)
    y = Y0 + 25
    head(c, y, "Which monitor?")
    radio(c, PX, y + 17, "RGB monitor", True)
    radio(c, PX, y + 30, "Composite or TV", False)
    c.text(PX, y + 49, "Change it later in")
    c.text(PX, y + 59, "Settings > Display.")
    foot(c, True, "Finish")
    return c


def later(fills=False):
    global Y1
    full = Y1
    if not fills:
        Y1 = Y0 + 58                                      # nothing more to ask: a short box
    c = frame(None, 0, "Date and time")
    y = Y0 + 27
    c.text(X0 + 10, y, "Date:"); field(c, X0 + 40, y, X0 + 92, "12/27/26", caret=True)
    c.text(X0 + 106, y, "Time:"); field(c, X0 + 136, y, X0 + 188, "3:12 PM")
    if fills:                                             # else nothing more to ask
        c.h(X0 + 8, X1 - 8, y + 11)
        y += 27
        c.text(X0 + 10, y, "What color is this box?"); swatch(c, X1 - 42, y - 8)
        radio(c, X0 + 10, y + 15, "Red", True); radio(c, X0 + 50, y + 15, "Blue", False)
    button(c, X1 - 58, Y1 - 15, 52, "OK", default=True)
    Y1 = full
    return c


def display(look="White", fills=False):
    """Settings > Display, page 1"""
    def panel(c, px0, px1, y0, fy):
        y = y0 + 23; tx = px0 + 58
        c.text(px0, y, "Display"); c.h(px0, px1, y + 5)
        y += 19; c.text(px0, y, "Screen:"); c.text(tx, y, "2 colors")
        y += 15; c.text(px0, y, "Look:"); radio(c, tx, y, "White", look == "White")
        y += 12; radio(c, tx, y, "Green (for a TV)", look == "Green")
        if look == "White":
            y += 15; c.text(px0, y, "Color fills:"); checkbox(c, tx, y, "On a color TV", fills)
            if fills:
                y += 13; radio(c, tx, y, "Red", True); radio(c, tx + 34, y, "Blue", False); swatch(c, px1 - 30, y - 11)
                y += 8
        y += 12; c.h(px0, px1, y - 7)
        y += 8; c.text(px0, y, "Icon names:"); radio(c, tx, y, "Normal", True); radio(c, tx + 52, y, "Small", False)
    got = []
    keep = C.save
    C.save = lambda c, *a, **k: got.append(c)
    try:
        S4.settings(0, 13, 255, 191, True, "", "Display", panel)
    finally:
        C.save = keep
    return got[0]


VIEWS = (("SETUPW", "First start: White", lambda: screen()), ("SETUPG", "First start: Green", lambda: screen("Green")),
         ("SETUPF", "First start: White with color fills", lambda: screen("White", True)),
         ("LATER", "Later starts: nothing more to ask", lambda: later()),
         ("DISPW", "Settings > Display: White", lambda: display()),
         ("DISPG", "Settings > Display: Green", lambda: display("Green")),
         ("DISPF", "Settings > Display: White with color fills", lambda: display("White", True)),
         ("LATERF", "Later starts, color fills on", lambda: later(True)))


def main():
    from PIL import Image, ImageDraw, ImageFont
    out = OUT
    os.makedirs(out, exist_ok=True)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    s, cap, gap = 3, 30, 10
    y0, h = 28, 136                                       # the rows shown
    items = (("1. Account (hard drive only)", account(), None), ("2. Date and time", clock(), None),
             ("3. Screen, White", screen(), None), ("3. Screen, Green", screen("Green"), "green"),
             ("3. Screen, Color Computer 3 in RG6", monitor(), None),
             ("Every later start, one box", later(), None))
    im = Image.new("RGB", (2 * W * s + gap, 3 * (h * s + cap)), (20, 20, 22))
    d = ImageDraw.Draw(im)
    for k, (t, c, how) in enumerate(items):
        ox, oy = (k % 2) * (W * s + gap), (k // 2) * (h * s + cap)
        d.text((ox + 8, oy + 5), t, font=f, fill=(243, 243, 239))
        one = Image.new("RGB", (W, h))
        for y in range(h):
            for x in range(W):
                v = c.get(x, y + y0)
                col = (0, 0, 0) if v else (40, 200, 40) if how == "green" else (243, 243, 239)
                if isinstance(how, tuple) and how[0] <= x <= how[2] and how[1] <= y + y0 <= how[3]:
                    col = (215, 70, 20)                   # as a TV shows the pattern
                one.putpixel((x, y), col)
        im.paste(one.resize((W * s, h * s), Image.NEAREST), (ox, oy + cap))
    im.save(os.path.join(out, "setup.png"))


if __name__ == "__main__":
    main()
