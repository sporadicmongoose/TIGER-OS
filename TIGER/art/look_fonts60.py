#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_fonts60.py - (2026-12-27) the deskTop's menus and names in three
fonts, 256 x 192, 1 bit a dot: TIGER 8 (today's system font, proportional,
about 55 letters a row), a narrower mix (about 60), and the mix with TIGER 5
(art/tiger5.py) for the names, as GEOS does. The mix keeps TIGER 8's wide letters and takes a 4-dot cell
for the ones that stay clear in it.

Usage: look_fonts60.py [OUTDIR]   (writes fonts-60.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from look_coco3 import F8                             # noqa: E402
from gui_assets import EMBLEM                            # noqa: E402
from tiger5 import F5                                     # noqa: E402
import icons_industrial as I                              # noqa: E402


sys.path.insert(0, os.path.join(HERE, "..", "tools"))
from tiger8n import letters                               # noqa: E402
F60 = {c: rows for c, (_, rows) in letters().items()}


def width(F, s):
    return sum(len(F[ord(c)][0]) for c in s)


def fit(F, s, room):
    if width(F, s) <= room:
        return s
    while s and width(F, s + "...") > room:
        s = s[:-1]
    return s + "..."


MENUS = ["apps", "file", "folder", "view", "disk", "options"]
FILES = [("TigerWRITE", "TigerWRITE"), ("Folder", "Applications"), ("Letter", "Sample Letter"),
         ("Say & Play", "Say & Play"), ("Settings", "Minesweeper"), ("Calculator", "Calculator"),
         ("Notepad", "Notepad Notes"), ("Folder", "TIGER Fonts")]
ROOM = 47                                                 # a name's room under an icon


def screen(F, N=None):
    """F the menus' font, N the names' (F if None)"""
    N = N or F
    p = [[(x + y) & 1 and not y & 1 for x in range(256)] for y in range(192)]

    def fill(x0, y0, x1, y1, v):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                p[y][x] = v

    def text(x, y, s, v=1, F=F):
        for c in s:
            for j, r in enumerate(F[ord(c)]):
                for i, b in enumerate(r):
                    if b == "#":
                        p[y + j][x + i] = v
            x += len(F[ord(c)][0])
        return x
    fill(0, 0, 255, 11, 0); fill(0, 12, 255, 12, 1)
    x = 16
    for j, r in enumerate(EMBLEM):
        for i, c in enumerate(r):
            p[2 + j][4 + i] = c == "#"
    for m in MENUS:
        x = text(x, 3, m) + 8
    end = x - 8
    t = "01/01/26 12:04"
    text(253 - width(F, t), 3, t)
    fill(3, 16, 214, 125, 1); fill(4, 17, 213, 124, 0); fill(4, 17, 213, 26, 1)
    text(20, 18, "Applications", 0)
    fill(4, 116, 213, 116, 1); text(8, 117, "14 files  216K free")
    cut = 0
    for n, (ic, name) in enumerate(FILES):
        cx, y = 32 + (n % 4) * 50, 30 + (n // 4) * 42
        for j, r in enumerate(I.icon(ic, 2)):
            for i, c in enumerate(r):
                if c:
                    p[y + j][cx - 12 + i] = c == "K"
        s = fit(N, name, ROOM); cut += s != name
        text(cx - width(N, s) // 2, y + 23, s, F=N)
    for ic, name, cx, y in (("5 1/4\" disk", "TIGER OS", 235, 18), ("Hard disk", "Hard Disk", 235, 54),
                            ("Printer", "Printer", 24, 152), ("Trash", "Trash", 235, 152)):
        for j, r in enumerate(I.icon(ic, 2)):
            for i, c in enumerate(r):
                if c:
                    p[y + j][cx - 12 + i] = c == "K"
        s = fit(N, name, 40); w = width(N, s)
        fill(cx - w // 2 - 1, y + 22, cx - w // 2 + w, y + (31 if N is F else 30), 0)
        text(cx - w // 2, y + 23, s, F=N)
    return p, end, cut


def main():
    from PIL import Image, ImageDraw, ImageFont
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    s, cap = 3, 34
    im = Image.new("RGB", (256 * s, 3 * (192 * s + cap)), (20, 20, 22))
    d = ImageDraw.Draw(im)
    sample = "The quick brown fox jumps over the lazy dog. TIGER runs on the Color Computer with 64K"
    for k, (name, F, N) in enumerate((("Today", F8, F8), ("60-column font for both", F60, F60),
                                     ("As GEOS: 60-column menus, small names", F60, F5))):
        cols = 256 * len(sample) / width(N, sample)
        p, end, cut = screen(F, N)
        oy = k * (192 * s + cap)
        d.text((8, oy + 5), "%s (names: %d columns)" % (name, round(cols)), font=f, fill=(243, 243, 239))
        one = Image.new("1", (256, 192))
        one.putdata([0 if v else 255 for r in p for v in r])
        im.paste(one.convert("RGB").resize((256 * s, 192 * s), Image.NEAREST), (0, oy + cap))
        print(name, "%.1f columns; menus end at %d; %d of %d names cut" % (cols, end, cut, len(FILES)))
    im.save(os.path.join(out, "fonts-60.png"))


if __name__ == "__main__":
    main()
