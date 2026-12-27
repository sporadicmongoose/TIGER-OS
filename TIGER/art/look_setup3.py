#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_setup3.py - (2026-12-27) "Set up TIGER" (art/look_setup.py) on the
Color Computer 3, in its own modes: 320 x 225 in 16 colours and 640 x 225 in
4. The video driver is started before the first box, so the setup opens in
320 x 225; its Screen step chooses the monitor and the resolution.

Usage: look_setup3.py [OUTDIR]   (writes setup-coco3.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
sys.path.insert(0, HERE)
import look_coco3 as L                                    # noqa: E402
from look_coco3 import Cv, Mode, PAL                      # noqa: E402
from gui_assets import TICK, EMBLEM                       # noqa: E402

from tiger_gime import F320, F640                         # noqa: E402

X0, Y0, X1, Y1 = 36, 36, 283, 184
SIDE = X0 + 78
PX = SIDE + 12
RX = X1 - 12
STEPS = ("Account", "Date, time", "Screen")


def text(c, x, y, t, col):
    """y the baseline, in the mode's own font (art/tiger_gime.py)"""
    for ch in t:
        g = (F320 if c.xs == 1 else F640)[ord(ch)]
        for j, r in enumerate(g):
            for i, b in enumerate(r):
                if b == "#":
                    c.px(x + i, y - 6 + j, col)
        x += len(g[0])
    return x


def tw(c, t):
    return sum(len((F320 if c.xs == 1 else F640)[ord(ch)][0]) for ch in t)


class Page:
    def __init__(s, M, now):
        s.M = M; X = M.X
        c = s.c = Cv(M.W, M.H, M.xs)
        c.fill(0, 0, M.W - 1, M.H - 1, M.desk)
        ins = c.rr(X(X0), Y0, X(X1), Y1, 3, fill=M.paper, line="K")
        c.shadow(ins, X(X0), Y0, X(X1), Y1, 3, **({"c": M.shadow} if M.shadow else {}))
        c.fill(X(X0) + 1, Y0 + 1, X(X1) - 1, Y0 + 13, lambda x, y: "K" if ins(x, y) else None)
        L.stripes(c, M, X(X1 - 46), X(X1 - 8), Y0 + 3, Y0 + 11, M.acc)
        for j, r in enumerate(EMBLEM):                    # the tiger print
            for i, ch in enumerate(r):
                if ch == "#":
                    for k in range(M.xs):
                        c.px(X(X0 + 6 + i) + k, Y0 + 3 + j, M.acc)
        text(c, X(X0 + 20), Y0 + 9, "Set up TIGER", "W")
        c.fill(X(X0) + M.xs, Y0 + 14, X(SIDE) - 1, Y1 - 23, "L")
        s.vl(SIDE, Y0 + 14, Y1 - 23)
        c.hl(X(X0), X(X1), Y1 - 22, "K")
        for k, t in enumerate(STEPS):
            y = Y0 + 22 + k * 18
            if k == now:
                c.fill(X(X0) + M.xs, y, X(SIDE) - 1, y + 13, M.acc)
            if k < now:
                c.art(X(X0 + 6), y + 3, TICK, "K")
            text(c, X(X0 + 20), y + 9, t, "K")

    def vl(s, x, y0, y1):
        s.c.vl(s.M.X(x), y0, y1, "K")

    def text(s, x, y, t, c="K"):
        return text(s.c, s.M.X(x), y, t, c)

    def head(s, t):
        y = Y0 + 29
        s.text(PX, y, t); s.c.fill(s.M.X(PX), y + 5, s.M.X(RX), y + 6, s.M.acc)
        return y

    def field(s, x0, y, x1, t, caret=False):
        X = s.M.X
        s.c.rr(X(x0), y - 10, X(x1), y + 4, 3, fill="W", line="K")
        e = s.text(x0 + 5, y, t)
        if caret:
            s.c.vl(e + s.M.xs, y - 7, y + 1, "K")

    def popup(s, x0, y, x1, t):
        s.field(x0, y, x1, t)
        for k in range(4):
            s.c.hl(s.M.X(x1 - 12 + k), s.M.X(x1 - 5 - k) - 1, y - 5 + k, "K")

    def radio(s, x, y, t, on):
        X = s.M.X
        s.c.rr(X(x), y - 7, X(x + 9) - 1, y + 1, 4, fill="W", line="K")
        if on:
            s.c.rr(X(x + 2), y - 5, X(x + 7) - 1, y - 1, 2, fill=s.M.acc, line="K")
        s.text(x + 13, y, t)

    def button(s, x0, w, t, default=False):
        X, y = s.M.X, Y1 - 18
        s.c.rr(X(x0), y, X(x0 + w), y + 13, 3, fill=s.M.acc if default else "W", line="K")
        text(s.c, (X(2 * x0 + w) - tw(s.c, t)) // 2, y + 9, t, "K")

    def foot(s, back, nxt):
        if back:
            s.button(PX, 48, "Back")
        s.button(X1 - 68, 58, nxt, True)


def account(M):
    p = Page(M, 0); y = p.head("Create your account")
    p.text(PX, y + 24, "Name:"); p.field(PX, y + 42, RX, "Alex", True)
    p.text(PX, y + 62, "This account manages this"); p.text(PX, y + 74, "computer.")
    p.foot(False, "Next")
    return p.c


def clock(M):
    p = Page(M, 1); y = p.head("Date and time"); lx = PX + 34
    p.text(PX, y + 23, "Date:"); p.field(lx, y + 23, lx + 62, "12/27/26", True)
    p.text(PX, y + 41, "Time:"); p.field(lx, y + 41, lx + 62, "3:12 PM")
    p.text(PX, y + 59, "Order:"); p.popup(lx, y + 59, lx + 78, "MM/DD/YY")
    p.radio(PX, y + 78, "12-hour", True); p.radio(PX + 66, y + 78, "24-hour", False)
    p.foot(True, "Next")
    return p.c


def screen(M):
    p = Page(M, 2); y = p.head("Screen")
    p.text(PX, y + 19, "Monitor:")
    p.radio(PX, y + 32, "RGB", True); p.radio(PX + 48, y + 32, "Composite or TV", False)
    p.text(PX, y + 49, "Resolution:")
    p.radio(PX, y + 62, "320 x 225, 16 colors", M.n == 16)
    p.radio(PX, y + 75, "640 x 225, 4 colors", M.n == 4)
    p.foot(True, "Finish")
    return p.c


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    cap, gap = 30, 12
    im = Image.new("RGB", (2 * 960 + gap, 3 * (675 + cap)), (20, 20, 22))
    d = ImageDraw.Draw(im)
    for i, M in enumerate((Mode(320, 16), Mode(640, 4))):
        for j, (t, draw) in enumerate((("1. Account", account), ("2. Date and time", clock), ("3. Screen", screen))):
            c = draw(M)
            one = Image.new("RGB", (M.W, M.H))
            one.putdata([PAL[v] for r in c.p for v in r])
            ox, oy = i * (960 + gap), j * (675 + cap)
            d.text((ox + 8, oy + 5), "%s, %d x 225 in %d colors" % (t, M.W, M.n), font=f, fill=(243, 243, 239))
            if M.xs == 1:
                one = one.resize((960, 675), Image.NEAREST)
            else:
                one = one.resize((1920, 675), Image.NEAREST).resize((960, 675), Image.BOX)   # half-wide dots
            im.paste(one, (ox, oy + cap))
    im.save(os.path.join(OUT, "setup-coco3.png"))


if __name__ == "__main__":
    main()
