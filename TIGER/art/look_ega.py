#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_ega.py - (2026-12-28, the owner's idea) the interface speaks 16 colors by
number, EGA's; each screen's driver makes of them what it can: 16 solid colors at
320 x 225, dots of its four at 640 x 225, black and white dots at 256 x 192.
scene() knows numbers only, and two roles: a selection and the text on it (orange and
black; black and white where there are 2 colors). T4 and T2 are the drivers' tables."""
from tiger_faces import PEN320 as F320, PEN640 as F640
from look_setup import F8

EGA = [0x00, 0x08, 0x10, 0x18, 0x20, 0x28, 0x22, 0x38, 0x07, 0x0F, 0x17, 0x1F, 0x27, 0x2F, 0x37, 0x3F]
NAMES = ("black", "blue", "green", "cyan", "red", "magenta", "orange", "lt grey", "dk grey", "lt blue", "lt green",
         "lt cyan", "lt red", "lt mag.", "yellow", "white")
TEXT, LINE, OFF, SHADE, SHADE2 = 1, 2, 3, 4, 5            # OFF: text of what can't be used now
SEL, SELT = 16, 17                                        # the roles
ORANGE = 0x26                                             # the interface's 6, where EGA has brown


def rgb(c):
    return [85 * (2 * (c >> (3 + s) & 1) + (c >> s & 1)) for s in (2, 1, 0)]


def pal(brown=False):
    p = EGA[:]
    if not brown:
        p[6] = ORANGE
    return p


class Scene:
    def __init__(s, w, h, xs, font):
        s.w, s.h, s.xs, s.f = w, h, xs, font
        s.p = [[(3, 0)] * (w * xs) for _ in range(h)]     # (number, 0 an area, or TEXT, LINE, OFF)

    def fill(s, x0, y0, x1, y1, n, solid=0):
        for y in range(max(0, y0), min(s.h, y1 + 1)):
            for x in range(max(0, x0) * s.xs, min(s.w, x1 + 1) * s.xs):
                s.p[y][x] = (n, solid)

    def box(s, x0, y0, x1, y1, n):
        s.fill(x0, y0, x1, y1, 0, 1); s.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, n)

    def tw(s, t):
        return (sum(len(s.f[ord(c)][0]) for c in t) + s.xs - 1) // s.xs

    def line(s, x0, y0, x1, y1, n):
        s.fill(x0, y0, x1, y1, n, LINE)

    def text(s, x, y, t, n=0, how=TEXT):
        x *= s.xs
        for c in t:
            for j, r in enumerate(s.f[ord(c)]):
                for i, b in enumerate(r):
                    if b == "#":
                        s.p[y + j][x + i] = (n, how)
            x += len(s.f[ord(c)][0])

    def shadow(s, x0, y0, x1, y1):
        """a role: 2 dots of dark grey; with 2 colors 1 black line, as every other
        dot can't be seen on the desk's checkerboard"""
        for y in range(y0 + 1, y1 + 3):
            for x in range(x0 + 1, x1 + 3):
                if (x > x1 or y > y1) and 0 <= x < s.w and 0 <= y < s.h:
                    near = x <= x1 + 1 and y <= y1 + 1
                    if near or (x >= x0 + 2 and y >= y0 + 2):
                        for k in range(s.xs):
                            s.p[y][x * s.xs + k] = (8, SHADE) if near else (s.p[y][x * s.xs + k][0], SHADE2)

    def window(s, x0, y0, x1, y1, t):
        s.shadow(x0, y0, x1, y1)
        s.box(x0, y0, x1, y1, 15); s.fill(x0, y0, x1, y0 + 11, 0, 1)
        s.text(x0 + 6, y0 + 2, t, 15)
        for y in range(y0 + 1, y0 + 11):
            for x in range(x1 - 52, x1 - 14):
                if (x + y - y0) % 8 < 4 and 0 <= (x + y - y0) - (x1 - 50) < 34:
                    s.fill(x, y, x, y, 6, 1)


def scene(w, h, xs, font):
    s = Scene(w, h, xs, font)
    s.fill(0, 0, w - 1, 11, 15); s.fill(0, 12, w - 1, 12, 0, 1); s.text(6, 2, "apps  file  view  options")
    x0 = (w - 240) // 2
    s.window(x0, 20, x0 + 240, 108, "The 16 colors")
    for n in range(16):
        x, y = x0 + 7 + n % 8 * 29, 37 + n // 8 * 36
        s.box(x, y, x + 24, y + 19, n)
        t = str(n); s.text(x + 13 - s.tw(t) // 2, y + 22, t)
    y = 118
    s.window(x0, y, x0 + 118, y + 62, "Files")
    for k, t in enumerate(("Letters", "Pictures", "Songs")):
        yy = y + 15 + k * 15
        if k == 1:
            s.fill(x0 + 1, yy - 1, x0 + 117, yy + 13, SEL)
        for a, b, d, e in ((7, 1, 13, 4), (7, 3, 21, 11)):    # (an icon: never in dots)
            s.box(x0 + a, yy + b, x0 + d, yy + e, 14); s.fill(x0 + a + 1, yy + b + 1, x0 + d - 1, yy + e - 1, 14, TEXT)
        s.text(x0 + 28, yy + 3, t, SELT if k == 1 else 0)
        if k:
            s.line(x0 + 1, yy - 1, x0 + 117, yy - 1, 7)
    a, b = x0 + 134, y - 2                                # a menu: what can't be used, a separator
    s.shadow(a, b, a + 100, b + 66); s.box(a, b, a + 100, b + 66, 15)
    yy = b + 3
    for t in ("open", "print", "paste", None, "rename", "delete"):
        if t is None:
            s.line(a + 4, yy + 2, a + 96, yy + 2, 7); yy += 5
            continue
        off = t in ("print", "paste")
        if t == "open":
            s.fill(a + 1, yy - 2, a + 99, yy + 9, SEL)
        s.text(a + 9, yy, t, SELT if t == "open" else 0, OFF if off else TEXT); yy += 12
    return s


def drive(s, colors, brown=False, four="GREY"):
    """a screen's driver: numbers -> its own colors, as GIME codes"""
    p = pal(brown)
    inks, mix = INKS[four], MIX[four]
    p += [p[6], 0] if colors > 2 else [0, 0x3F]
    out = []
    for y, r in enumerate(s.p):
        q = []
        for x, (n, t) in enumerate(r):
            if t == OFF and (colors == 16 or colors == 4 and inks[1] == 0x38):                   # grey where there is a grey
                q.append(p[7])
            elif t >= SHADE and colors > 2:
                q.append(p[8] if colors == 16 else inks[(x + y) & 1])
            elif t == SHADE:
                q.append(0)
            elif colors == 16:
                q.append(p[n])
            elif colors == 4:                             # 2 x 2 dots of the four inks
                k = "0231"[(x & 1) | (y & 1) << 1]
                if t == OFF and inks[1] != 0x38:          # (no grey ink: in dots, as with 2 colors)
                    q.append(0x3F if (0x44, 0x11)[y & 1] >> (7 - (x & 7)) & 1 else 0)
                elif t == LINE and n in (7, 8) and inks[1] != 0x38:
                    q.append(0x3F if (x + y) & 1 else 0)
                elif p[n] in inks:
                    q.append(p[n])
                elif t:
                    q.append(0x3F if n in LIGHT else 0)
                else:
                    q.append(inks[int(mix[n][int(k)])])
            elif t == OFF:                                # one dot in four let go, as TIGER's grey
                q.append(0x3F if (0x44, 0x11)[y & 1] >> (7 - (x & 7)) & 1 else 0)
            elif t == LINE and 7 <= n < 15:               # a grey or light line: every other dot
                q.append(0x3F if (x + y) & 1 else 0)
            elif t in (TEXT, LINE) or n > 15:
                q.append(0x3F if n == 6 or n in LIGHT or p[n] == 0x3F else 0)
            else:
                q.append(0x3F if T2[n][y & 7] >> (7 - (x & 7)) & 1 else 0)
        out.append(q)
    return out


LIGHT = (7, 9, 10, 11, 12, 13, 14, 15)
# 4 colors, the owner's 16 gradients: each of the 16 is 2 x 2 dots of the four inks,
# no two alike (found by trying all 35 mixes for the nearest, by OKLab)
INKS = {"GREY": (0, 0x38, 0x3F, 0x26), "TEAL": (0, 0x18, 0x3F, 0x26), "BLUE": (0, 0x0F, 0x3F, 0x26)}
MIX = {
    "GREY": "0000 0011 0002 1111 0003 1133 3333 1111 0001 1123 1112 1222 1333 2233 1122 2222".split(),
    "TEAL": "0000 0001 0011 1111 0003 1133 3333 1123 0013 1113 1112 1222 1333 2233 1122 2222".split(),
    "BLUE": "0000 0011 0002 0012 0003 1133 3333 0123 0001 1111 0022 1222 1333 1113 2233 2222".split(),
}
# 8 rows of 8 dots, 1 = white: as dark or light as the color, and each its own
# texture, so that two bars of a chart can be told apart
T2 = [bytes.fromhex(v) for v in (
    "0000000000000000", "8800220088002200", "55AA11AA55AA44AA", "AA55AA55AA55AA55",
    "8844221188442211", "FF000000FF000000", "33CC33CC33CC33CC", "77DD77DD77DD77DD",
    "AA005500AA005500", "9999999999999999", "77BBDDEE77BBDDEE", "FFDDFF77FFDDFF77",
    "CC663399CC663399", "FF00FF00FF00FF00", "FFFFFFFFFF7FFFF7", "FFFFFFFFFFFFFFFF")]
FONTS = {320: F320, 640: F640, 256: F8}
