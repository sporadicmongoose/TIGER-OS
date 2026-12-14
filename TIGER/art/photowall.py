#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""photowall.py PICTURE OUTDIR NAME [crop-top] - a photograph or drawing made into
two TIGER wallpapers (2026-11-17):

  NAME-color.scr  PMODE 4 artifact colour: 128 x 192 pixel pairs, each black,
                  white, blue or orange, by error diffusion (Floyd-Steinberg),
                  the picture's colours first made stronger (the four colours are
                  far apart: weak greens and yellows would come out grey);
  NAME-bw.scr     black and white: 256 x 192, Atkinson's dither (lighter, keeps
                  the highlights clean on a 1-bit screen).

Both in the wallpaper format of wallpapers.py (6144 bytes of screen, then the
389-byte sample for Display), with PNG previews. The picture is cut to the
screen's 4:3 (centred across; down from crop-top, default centred).
"""
import os, sys
from PIL import Image, ImageEnhance, ImageOps
import wallpapers as wp

src, outdir, name = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(outdir, exist_ok=True)
wp.out = outdir

im = Image.open(src).convert("RGB")
w, h = im.size
cw, ch = w, w * 3 // 4
if ch > h:
    ch, cw = h, h * 4 // 3
x0 = (w - cw) // 2
y0 = int(sys.argv[4]) if len(sys.argv) > 4 else (h - ch) // 2
im = im.crop((x0, y0, x0 + cw, y0 + ch))

# colour: the four artifact colours as a composite CoCo shows them
PAL = {wp.BLACK: (0, 0, 0), wp.WHITE: (255, 255, 255),
       wp.BLUE: (30, 120, 255), wp.RED: (255, 120, 20)}
c = ImageEnhance.Color(im).enhance(1.6)
c = ImageEnhance.Contrast(c).enhance(1.2)
c = c.resize((128, 192), Image.LANCZOS)
px = [[list(map(float, c.getpixel((x, y)))) for x in range(128)] for y in range(192)]
cells = [[0] * 128 for _ in range(192)]
for y in range(192):
    rng = range(128) if y % 2 == 0 else range(127, -1, -1)   # serpentine
    d = 1 if y % 2 == 0 else -1
    for x in rng:
        p = px[y][x]
        k = min(PAL, key=lambda q: sum((a - b) ** 2 for a, b in zip(PAL[q], p)))
        cells[y][x] = k
        e = [a - b for a, b in zip(p, PAL[k])]
        for dx, dy, f in ((d, 0, 7), (-d, 1, 3), (0, 1, 5), (d, 1, 1)):
            xx, yy = x + dx, y + dy
            if 0 <= xx < 128 and yy < 192:
                q = px[yy][xx]
                for i in range(3):
                    q[i] += e[i] * f / 16
wp.save(name + "-color", wp.pairs(cells), True)

# black and white: Atkinson
g = ImageOps.grayscale(im)
g = ImageOps.autocontrast(g, cutoff=1)
g = ImageEnhance.Contrast(g).enhance(1.15)
g = g.resize((256, 192), Image.LANCZOS)
v = [[float(g.getpixel((x, y))) for x in range(256)] for y in range(192)]
bits = [[0] * 256 for _ in range(192)]
for y in range(192):
    for x in range(256):
        o = 255.0 if v[y][x] >= 128 else 0.0
        bits[y][x] = 1 if o else 0
        e = (v[y][x] - o) / 8
        for dx, dy in ((1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)):
            xx, yy = x + dx, y + dy
            if 0 <= xx < 256 and yy < 192:
                v[yy][xx] += e
wp.save(name + "-bw", bits, False)
print("written", name, "to", outdir)
