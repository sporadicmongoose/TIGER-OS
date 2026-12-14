#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""logo2.py - TIGER logo: the stylized white-tiger mask from the early test
screen (kernal/gtest.asm logo_tiger, chosen 2026-11-01), coloured
in. The black-and-white version is the original bitmap.

Usage: logo2.py OUT.png
"""
import re
import sys
from PIL import Image, ImageDraw

HERE = __file__.rsplit("/", 1)[0]


def bitmap():
    s = open(HERE + "/../kernal/gtest.asm").read()
    seg = s[s.index("logo_tiger\n"):].split("\n")[1:]
    rows = []
    for l in seg:
        m = re.match(r"\s+fcb\s+\$84,(.*)", l)
        if not m:
            break
        rows.append("".join(format(int(x.strip()[1:], 16), "08b") for x in m.group(1).split(",")))
    return rows


def components(rows):
    h, w = len(rows), len(rows[0])
    seen, comps = set(), []
    for y in range(h):
        for x in range(w):
            if rows[y][x] == "1" and (x, y) not in seen:
                st, comp = [(x, y)], []
                seen.add((x, y))
                while st:
                    cx, cy = st.pop()
                    comp.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and rows[ny][nx] == "1" and (nx, ny) not in seen:
                            seen.add((nx, ny))
                            st.append((nx, ny))
                comps.append(comp)
    return comps


def colour16(rows):
    """As drawn (2026-11-01): the rounded square is a frame with a
    white inside; the tiger's head is an orange oval in it, with the two U
    shapes on top as black ears and every mark on the face black (forehead
    triangle, eyes on the centre line, stripes, nose, mouth)."""
    h, w = len(rows), len(rows[0])
    g = [["." for _ in range(w)] for _ in range(h)]
    out, st = set(), [(0, 0)]
    while st:
        x, y = st.pop()
        if (x, y) in out or not (0 <= x < w and 0 <= y < h) or rows[y][x] == "1":
            continue
        out.add((x, y))
        st += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    for y in range(h):
        for x in range(w):
            if rows[y][x] == "1":
                g[y][x] = "K"
            elif (x, y) not in out:
                head = ((x - 15.5) / 11.9) ** 2 + ((y - 18.2) / 9.4) ** 2 <= 1
                g[y][x] = "O" if head else "W"
    return ["".join(r) for r in g]


def reduce(g, m):
    return ["".join(m.get(c, c) for c in r) for r in g]


def halve(g):
    rank = {"K": 5, "Y": 4, "B": 4, "P": 3, "O": 2, "W": 1, ".": 0}
    return ["".join(max(r[i], r[i + 1], key=lambda c: rank[c]) for i in range(0, len(r), 2)) for r in g]


PAL = {".": None, "K": (16, 16, 16), "O": (230, 120, 20), "W": (250, 250, 240),
       "Y": (240, 210, 50), "P": (240, 140, 160), "B": (40, 90, 230)}


def draw(g, pw, ph):
    im = Image.new("RGB", (len(g[0]) * pw, len(g) * ph), (200, 200, 200))
    d = ImageDraw.Draw(im)
    for y, r in enumerate(g):
        for x, c in enumerate(r):
            if PAL.get(c):
                d.rectangle([x * pw, y * ph, (x + 1) * pw - 1, (y + 1) * ph - 1], PAL[c])
    return im


if __name__ == "__main__":
    rows = bitmap()
    g16 = colour16(rows)
    g4 = g16                                 # black, white, orange
    g2a = halve(g16)                         # artifact: black, white, orange
    gbw = ["".join("K" if c == "1" else ("." if x == "." else "W") for c, x in zip(r, g)) for r, g in zip(rows, g16)]
    items = [("16 colours (CoCo 3)", draw(g16, 8, 8)),
             ("4 colours (CoCo 3)", draw(g4, 8, 8)),
             ("4 colours (CoCo 2 artifact)", draw(g2a, 16, 8)),
             ("2 colours (the original)", draw(gbw, 8, 8))]
    W = 20 + sum(i.width + 20 for _, i in items)
    im = Image.new("RGB", (W, 316), (200, 200, 200))
    d = ImageDraw.Draw(im)
    x = 20
    for label, it in items:
        im.paste(it, (x, 40))
        d.text((x, 12), label, fill=(0, 0, 0))
        x += it.width + 20
    im.save(sys.argv[1])
    for r in g16:
        print(r)
