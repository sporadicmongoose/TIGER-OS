#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_ladder.py - (2026-12-27) one deskTop on every screen TIGER has, to check
that each part is recognizable on all of them. 320 x 225 x 16 is the reference;
its colours are adapted to the others:
  640 x 225 x 4    black, light grey, buff, orange
  256 x 192 x 16   the reference's own colours, the small layout and font
  256 x 192 RG6    a Color Computer 2: black, white, blue and orange as a TV shows
                   them (two dots to a colour), or black and white, or green
On RG6 the accent behind text is black: a letter one dot wide is lost in a
colour made of alternate dots.

Usage: look_ladder.py [OUTDIR]   (writes screens-all.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
sys.path.insert(0, HERE)
import look_coco3_desk as D                               # noqa: E402
from tiger_faces import PEN256 as F8N                          # noqa: E402
from tray_unified import map16                            # noqa: E402



def small():
    """the deskTop laid out for 256 x 192"""
    s = D.S()
    for k, (n, t) in enumerate((("Hard disk", "TIGER OS"), ("3 1/2\" disk", "Music"), ("5 1/4\" disk", "Backup"))):
        s.desk(231, 5 + k * 37, n, t, k == 0)
    s.desk(231, 142, "Trash", "Trash"); s.desk(28, 142, "Printer", "Printer")
    x0, y0, x1, y1 = 4, 4, 199, 128
    y = s.window(x0, y0, x1, y1, "Applications", ("file", "edit", "view", "disk"))
    for k, (n, t) in enumerate(D.APPS[:8]):
        cx, yy = x0 + 27 + (k % 4) * 47, y + 4 + (k // 4) * 40
        s.icon(cx - 12, yy, n); s.label(cx, yy + 31, t, k == 0)
    s.fill(x0 + 1, y1 - 11, x1 - 1, y1 - 1, D.G); s.fill(x0, y1 - 12, x1, y1 - 12, D.K)
    s.text(x0 + 8, y1 - 3, "10 items  1 selected")
    s.taskbar((("Applications", True),)); s.pointer(46, 42)
    return s


def dots(s, colour):
    """RG6's 256 x 192 dots; colour: orange and blue as alternate dots"""
    o = []
    for y in range(192):
        row = []
        for x in range(256):
            t, v = s.p[y][x]
            if t == "i":
                c = v[1 if colour else 2]                 # the icon's 4 colours, or its 2
                b = {"K": 0, "O": x % 2 == 0}.get(c, 1)
            elif t == "t":
                b = 1
            elif t == "q":
                b = x % 2 if colour else (x % 8 in (0, 1) and y % 8 in (0, 1)) == 0
            elif t == "s":
                b = 0
            elif t == "a":
                b = 0 if v == D.AF[1] else x % 2 == 0 if colour else v == D.AS[1]
            else:
                b = v >= 0.5
            row.append(int(b))
        o.append(row)
    return o


def tv(b):
    """what a composite TV makes of the dots: a dot unlike both its neighbours
    takes a colour from its place, odd or even; runs stay black or white"""
    orange, blue = (232, 88, 24), (24, 104, 240)
    out = []
    for r in b:
        q = []
        for x, v in enumerate(r):
            a, c = r[x - 1] if x else v, r[x + 1] if x < 255 else v
            if a != v and c != v:
                q.append(orange if (x % 2 == 0) == bool(v) else blue)
            else:
                q.append((243, 243, 239) if v else (0, 0, 0))
        out.append(q)
    return out


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    pics = []
    for k, (xs, t) in enumerate(((1, "320 x 225, 16 colors: the reference"), (2, "640 x 225, 4 colors: the largest"))):
        D.XS = xs
        pics.append((t, D.shown(D.desktop(), k, xs)))
    D.XS, D.W, D.H, D.FONT = 1, 256, 192, (F8N, 5)
    s = small()

    def pic(get):
        im = Image.new("RGB", (256, 192))
        im.putdata([get(x, y) for y in range(192) for x in range(256)])
        return im.resize((960, 720), Image.NEAREST)
    from tray_unified import rgb, CODES
    pics.append(("256 x 192, 16 colors, Color Computer 3",
                 pic(lambda x, y: rgb(CODES[s.p[y][x][1][0]]) if s.p[y][x][0] == "i" else map16(*s.p[y][x], x, y))))
    D.PAIRS = True; c = tv(dots(small(), True)); D.PAIRS = False
    pics.append(("256 x 192, 4 colors, Color Computer 2 on a TV", pic(lambda x, y: c[y][x])))
    b = dots(s, False)
    pics.append(("256 x 192, black and white, Color Computer 2", pic(lambda x, y: (243, 243, 239) if b[y][x] else (0, 0, 0))))
    pics.append(("256 x 192, green, Color Computer 2", pic(lambda x, y: (40, 200, 40) if b[y][x] else (0, 0, 0))))
    im = Image.new("RGB", (1932, 705 + 2 * 750), (20, 20, 22)); d = ImageDraw.Draw(im)
    for k, (t, p) in enumerate(pics):
        x, y = (k % 2) * 972, (0, 705, 1455)[k // 2]
        d.text((x + 8, y + 5), t, font=f, fill=(243, 243, 239)); im.paste(p, (x, y + 30))
    im.save(os.path.join(OUT, "screens-all.png"))


if __name__ == "__main__":
    main()
