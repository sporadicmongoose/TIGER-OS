#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""logo3.py - TIGER logo candidates: tiger print in a rounded box or a circle
. Each is drawn as a 16-colour master and
reduced to 4 colours (CoCo 3), CoCo 2 artifact colours (16 across) and black
and white. Stripes are at least two pixels wide so artifact halving keeps them.

Usage: logo3.py OUT.png
"""
import math
import sys
from PIL import Image, ImageDraw

N = 32


def inside(shape, x, y):
    cx = cy = (N - 1) / 2
    if shape == "circle":
        return (x - cx) ** 2 + (y - cy) ** 2 <= 15.2 ** 2
    r = 6                                   # rounded square, corner radius
    lo, hi = 0.5, N - 1.5
    qx = min(max(x, lo + r), hi - r)
    qy = min(max(y, lo + r), hi - r)
    return (x - qx) ** 2 + (y - qy) ** 2 <= r * r


def border(shape, x, y):
    return inside(shape, x, y) and not all(
        inside(shape, x + dx, y + dy) for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)))


def stripes(style, x, y):
    """True where a black stripe is."""
    if style == "vertical":                 # tapered, wavy, near vertical
        for x0, ph, w in ((4, 0.0, 1.6), (10, 1.7, 2.0), (16, 0.6, 2.0), (22, 2.4, 2.0), (28, 1.1, 1.6)):
            c = x0 + 2.2 * math.sin(y / 5.0 + ph)
            t = 1 - abs(y - 15.5 - 4 * math.sin(ph * 3)) / 15  # taper to the ends
            if t > 0 and abs(x - c) <= w * t:
                return True
        return False
    if style == "diagonal":
        for k, w in ((-18, 2.4), (-9, 2.8), (0, 3.0), (9, 2.8), (18, 2.4)):
            d = (x - y - k) / 1.414
            c = 1.6 * math.sin((x + y) / 6.0 + k)
            t = 1 - abs((x + y) / 2 - 15.5) / 16
            if t > 0 and abs(d - c) <= w * t / 1.5:
                return True
        return False
    if style == "flanks":                   # from both sides toward the middle
        for yc, ln in ((6, 9), (12, 11), (18, 12), (24, 10)):
            for side in (0, 1):
                xe = x if side == 0 else N - 1 - x
                if xe > ln:
                    continue
                t = 1 - xe / ln
                c = yc + 2.0 * math.sin(xe / 3.0)
                if abs(y - c) <= 0.6 + 1.8 * t:
                    return True
        return False


def master(shape, style):
    g = []
    for y in range(N):
        row = ""
        for x in range(N):
            if not inside(shape, x, y):
                row += "."
            elif border(shape, x, y):
                row += "K"
            elif stripes(style, x, y):
                row += "K"
            else:
                row += "o" if y < 11 else ("O" if y < 22 else "R")   # light, mid, deep orange
        g.append(row)
    return g


PAL = {".": None, "K": (16, 16, 16), "o": (250, 165, 50), "O": (232, 120, 20),
       "R": (200, 80, 10), "W": (250, 250, 240)}


def to4(g):
    return ["".join({"o": "O", "R": "R"}.get(c, c) for c in r) for r in g]     # K O R + white bg


def to_art(g):
    rank = {"K": 3, "O": 2, "o": 2, "R": 2, ".": 0}
    return ["".join({"o": "O", "R": "O"}.get(c, c) for c in
                    (max(r[i], r[i + 1], key=lambda c: rank[c]) for i in range(0, N, 2))) for r in g]


def to2(g):
    return ["".join("W" if c in "oOR" else c for c in r) for r in g]


def draw(g, pw, ph):
    im = Image.new("RGB", (len(g[0]) * pw, len(g) * ph), (250, 250, 240))
    d = ImageDraw.Draw(im)
    for y, r in enumerate(g):
        for x, c in enumerate(r):
            if PAL.get(c):
                d.rectangle([x * pw, y * ph, (x + 1) * pw - 1, (y + 1) * ph - 1], PAL[c])
    return im


if __name__ == "__main__":
    cands = [("A  box, vertical stripes", "box", "vertical"),
             ("B  circle, vertical stripes", "circle", "vertical"),
             ("C  box, diagonal stripes", "box", "diagonal"),
             ("D  circle, stripes from the sides", "circle", "flanks")]
    cols = ["16 colours", "4 colours (CoCo 3)", "CoCo 2 artifact", "2 colours"]
    S = 6
    cw, ch = N * S + 30, N * S + 40
    im = Image.new("RGB", (190 + cw * 4, 40 + ch * len(cands)), (200, 200, 200))
    d = ImageDraw.Draw(im)
    for j, c in enumerate(cols):
        d.text((190 + j * cw, 12), c, fill=(0, 0, 0))
    for i, (label, shape, style) in enumerate(cands):
        g = master(shape, style)
        y0 = 40 + i * ch
        d.text((10, y0 + 80), label, fill=(0, 0, 0))
        for j, (gg, pw) in enumerate(((g, S), (to4(g), S), (to_art(g), 2 * S), (to2(g), S))):
            im.paste(draw(gg, pw, S), (190 + j * cw, y0))
    im.save(sys.argv[1])


# ---- the chosen logo: B, circle with vertical stripes (2026-11-01)
def logo_art():
    """CoCo 2 artifact version drawn at its own resolution (16 colour pixels
    across), not halved from the master: each colour pixel tests the stripe
    at its centre, so the stripes stay one colour pixel wide instead of
    merging into blobs."""
    g = []
    for y in range(N):
        row = ""
        for x2 in range(N // 2):
            xs = (2 * x2, 2 * x2 + 1)
            if not any(inside("circle", x, y) for x in xs):
                row += "."
            elif any(border("circle", x, y) for x in xs):
                row += "K"
            elif stripes("vertical", 2 * x2 + 0.5, y):
                row += "K"
            else:
                row += "O"
        g.append(row)
    return g


def logo_bitmap():
    """The black-and-white logo as 32 rows of 4 bytes (1 = black)."""
    g = to2(master("circle", "vertical"))
    out = []
    for r in g:
        bits = "".join("1" if c == "K" else "0" for c in r)
        out.append([int(bits[i:i + 8], 2) for i in range(0, 32, 8)])
    return out


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "chosen":
    g = master("circle", "vertical")
    S = 8
    items = [("16 colours", draw(g, S, S)), ("4 colours (CoCo 3)", draw(to4(g), S, S)),
             ("CoCo 2 artifact", draw(logo_art(), 2 * S, S)), ("2 colours", draw(to2(g), S, S))]
    im = Image.new("RGB", (20 + (N * S + 20) * 4, N * S + 60), (200, 200, 200))
    d = ImageDraw.Draw(im)
    for j, (lab, it) in enumerate(items):
        im.paste(it, (20 + j * (N * S + 20), 40))
        d.text((20 + j * (N * S + 20), 12), lab, fill=(0, 0, 0))
    im.save(sys.argv[1])
    for row in logo_bitmap():
        print("                fcb     $84," + ",".join("$%02X" % b for b in row))


def logo_art4(variant):
    """CoCo 2 artifact, all four colours (black, white, orange, blue), 16
    colour pixels across: 'highlight' = white light on the upper fur,
    'ring' = a blue ring inside the black outline, 'sky' = blue outside."""
    g = logo_art()
    out = []
    for y, r in enumerate(g):
        s = ""
        for x2, c in enumerate(r):
            xs = (2 * x2, 2 * x2 + 1)
            if variant == "sky" and c == ".":
                c = "B"
            elif variant == "ring" and c == "O" and not all(
                    inside("circle", x + dx, y + dy) and not border("circle", x + dx, y + dy)
                    for x in xs for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2))):
                c = "B"
            elif variant == "highlight" and c == "O" and y < 10:
                c = "W"
            s += c
        out.append(s)
    return out


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "art4":
    PAL["B"] = (40, 90, 230)
    S = 8
    vs = [("orange and black (as now)", logo_art()), ("+ white highlight", logo_art4("highlight")),
          ("+ blue ring", logo_art4("ring")), ("+ blue around", logo_art4("sky"))]
    im = Image.new("RGB", (20 + (N * S + 20) * 4, N * S + 60), (200, 200, 200))
    d = ImageDraw.Draw(im)
    for j, (lab, g) in enumerate(vs):
        im.paste(draw(g, 2 * S, S), (20 + j * (N * S + 20), 40))
        d.text((20 + j * (N * S + 20), 12), lab, fill=(0, 0, 0))
    im.save(sys.argv[1])
