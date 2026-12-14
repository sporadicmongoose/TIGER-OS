#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""ttf2txt.py - a starting bitmap for one of TIGER's document fonts, from a
freely licensed (SIL Open Font License) outline font, as an editable text
font (fonts/doc/NAME-SIZE.txt, mkbsw.py's format: "height H baseline B",
then "char N 'c'" and H rows of '#'/'.'). The text files are the source from
then on: they are touched up by hand, and tools/geosfonts.py builds the GEOS
font files from them. The outline fonts and their licences are kept in
fonts/ofl/ (the OFL asks for its text to go with the fonts and with fonts
made from them; the bitmaps carry GEOS's names, not the reserved names).

  ttf2txt.py TTF SIZE CAP OUT.txt [--var AXIS=V,...] [--outline] [--gap N]

SIZE is the GEOS point size (the record number), CAP the capital height
wanted in pixels (the outline font is scaled until "H" is that tall). The
glyphs are FreeType's own monochrome, hinted rendering. --outline keeps only
the edge of each letter, one pixel outside its ink (Bubble). --gap adds N
blank columns after each letter. --clip sets the rows by the letters and
digits alone: taller marks (brackets, a bar) are cut to fit.
"""
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont


def load(path, px, var):
    f = ImageFont.truetype(path, px)
    if var:
        axes = f.get_variation_axes()
        vals = [a["default"] for a in axes]
        for k, v in var.items():
            for i, a in enumerate(axes):
                if a["name"].decode().lower().startswith(k.lower()):
                    vals[i] = v
        f.set_variation_by_axes(vals)
    return f


def cap_of(f):
    im = Image.new("1", (200, 200), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((10, 10), "H", font=f, fill=1)
    b = im.getbbox()
    return b[3] - b[1] if b else 0


def main():
    a = sys.argv[1:]
    path, size, cap, out = a[0], int(a[1]), int(a[2]), a[3]
    var = {}
    if "--var" in a:
        for kv in a[a.index("--var") + 1].split(","):
            k, v = kv.split("=")
            var[k] = float(v)
    outline = "--outline" in a
    clip = "--clip" in a
    gap = int(a[a.index("--gap") + 1]) if "--gap" in a else 0
    px = 4
    while cap_of(load(path, px + 1, var)) <= cap:
        px += 1
    f = load(path, px, var)
    pad = 1 if outline else 0
    big = px * 3
    cells = {}
    for c in range(32, 127):
        ch = chr(c)
        adv = int(round(f.getlength(ch)))
        im = Image.new("L", (big * 2, big * 2), 0)
        d = ImageDraw.Draw(im)
        d.fontmode = "1"
        ox, oy = big // 2, big // 2
        d.text((ox, oy), ch, font=f, fill=255)
        if outline:
            fat = im.filter(ImageFilter.MaxFilter(3))
            im = ImageChops.subtract(fat, im)
        b = im.getbbox()
        x0 = min(0, b[0] - ox) if b else 0
        x1 = max(adv + 2 * pad, b[2] - ox) if b else adv
        cells[c] = (im, ox + x0, x1 - x0 + gap)
    # rows: from the highest ink to the lowest, the same for every letter
    asc, _ = f.getmetrics()
    tops, bots = [], []
    for c, (im, x, w) in cells.items():
        if clip and not chr(c).isalnum():
            continue                # (--clip: the letters and digits decide)
        b = im.getbbox()
        if b:
            tops.append(b[1])
            bots.append(b[3])
    top, bot = min(tops), max(bots)
    base = big // 2 + asc - top - 1 + pad     # the row the letters sit on
    h = bot - top
    lines = ["height %d baseline %d" % (h, base)]
    for c in range(32, 127):
        im, x, w = cells[c]
        lines.append("char %d %r" % (c, chr(c)))
        for y in range(top, bot):
            lines.append("".join("#" if x + i < im.size[0] and im.getpixel((x + i, y)) > 127 else "."
                                 for i in range(w)))
    open(out, "w").write("\n".join(lines) + "\n")
    print(out, "px", px, "height", h, "baseline", base)


if __name__ == "__main__":
    main()
