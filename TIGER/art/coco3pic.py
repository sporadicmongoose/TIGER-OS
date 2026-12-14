#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""coco3pic.py PICTURE OUTDIR NAME - a picture in the CoCo 3's graphics modes
(2026-11-17, kept for the CoCo 3 plan):

  NAME-320x200x16, NAME-320x225x16   4 bits a pixel, 160 bytes a row
  NAME-640x200x4,  NAME-640x225x4    2 bits a pixel, 160 bytes a row

Each as .raw (the GIME's screen bytes, leftmost pixel in the high bits), .pal
(16 or 4 palette bytes, the GIME's RGB form: bit 5 R1, 4 G1, 3 B1, 2 R0, 1 G0,
0 B0) and .png (as an RGB monitor shows it, scaled to 640 x 480 for 4:3).
The palette is chosen from the GIME's 64 colours for each picture (median cut
on the picture, each colour then moved to the nearest of the 64), and the
picture error-diffused onto it. The picture is cut to 4:3 first; each mode
stretches it to its own pixel shape, as the screen does.
"""
import os, sys
from PIL import Image, ImageEnhance

src, outdir, name = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(outdir, exist_ok=True)
LV = (0, 85, 170, 255)

def gime(rgb):
    """nearest of the 64: (r, g, b) levels 0-3 -> the GIME RGB byte and its colour"""
    q = [min(range(4), key=lambda i: abs(LV[i] - c)) for c in rgb]
    r, g, b = q
    byte = ((r >> 1) << 5) | ((g >> 1) << 4) | ((b >> 1) << 3) | ((r & 1) << 2) | ((g & 1) << 1) | (b & 1)
    return byte, (LV[r], LV[g], LV[b])

im = Image.open(src).convert("RGB")
w, h = im.size
cw, ch = w, w * 3 // 4
if ch > h:
    ch, cw = h, h * 4 // 3
y0 = 40 if h - ch >= 40 else (h - ch) // 2      # (the parrot: as photowall.py's cut)
x0 = (w - cw) // 2
im = im.crop((x0, y0, x0 + cw, y0 + ch))
im = ImageEnhance.Color(im).enhance(1.15)

ALL64 = []
for r in range(4):
    for g in range(4):
        for b in range(4):
            ALL64.append(gime((LV[r], LV[g], LV[b])))

def dither_err(small, pal):
    """the error left after dithering a small copy onto pal (weighted by eye)"""
    pw, ph = small.size
    px = [[list(map(float, small.getpixel((x, y)))) for x in range(pw)] for y in range(ph)]
    tot = 0.0
    for y in range(ph):
        for x in range(pw):
            p = px[y][x]
            k = min(pal, key=lambda c: 3 * (c[0] - p[0]) ** 2 + 4 * (c[1] - p[1]) ** 2 + 2 * (c[2] - p[2]) ** 2)
            e = [a - b for a, b in zip(p, k)]
            tot += 3 * e[0] ** 2 + 4 * e[1] ** 2 + 2 * e[2] ** 2
            for dx, dy, f in ((1, 0, 7), (-1, 1, 3), (0, 1, 5), (1, 1, 1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < pw and yy < ph:
                    for i in range(3):
                        px[yy][xx][i] += e[i] * f / 16 * 0.85
    # blurred error: what the eye sees after the dots mix (a 4 x 4 average)
    return tot

def best4(pic):
    """(the 640 screens) 4 of the 64, by trying each slot's 64 in turn
    against the dithered error of a small copy, until nothing improves"""
    small = pic.resize((64, 40), Image.BOX)
    q = pic.quantize(colors=4, method=Image.MEDIANCUT)
    cols = q.getpalette()[:12]
    cur = [gime(cols[i * 3:i * 3 + 3]) for i in range(4)]
    best = dither_err(small, [c for _, c in cur])
    for _ in range(3):
        better = False
        for slot in range(4):
            for cand in ALL64:
                if cand in cur:
                    continue
                trial = cur[:slot] + [cand] + cur[slot + 1:]
                e = dither_err(small, [c for _, c in trial])
                if e < best:
                    best, cur, better = e, trial, True
        if not better:
            break
    return [c for _, c in cur], [b for b, _ in cur]

def make(pw, ph, ncol, tag):
    pic = im.resize((pw, ph), Image.LANCZOS)
    # the palette: median cut, snapped to the 64 (duplicates filled from a wider cut)
    pal, bytes_ = [], []
    for n in (ncol, ncol * 2, ncol * 4, 64):
        q = pic.quantize(colors=n, method=Image.MEDIANCUT)
        cols = q.getpalette()[:n * 3]
        cnt = sorted(q.getcolors(), reverse=True)
        for _, i in cnt:
            b, c = gime(cols[i * 3:i * 3 + 3])
            if c not in pal:
                pal.append(c); bytes_.append(b)
            if len(pal) == ncol:
                break
        if len(pal) == ncol:
            break
    if ncol == 4:
        pal, bytes_ = best4(pic)
    # error diffusion onto it
    px = [[list(map(float, pic.getpixel((x, y)))) for x in range(pw)] for y in range(ph)]
    idx = [[0] * pw for _ in range(ph)]
    for y in range(ph):
        d = 1 if y % 2 == 0 else -1
        for x in (range(pw) if d == 1 else range(pw - 1, -1, -1)):
            p = px[y][x]
            k = min(range(ncol), key=lambda i: sum((a - b) ** 2 for a, b in zip(pal[i], p)))
            idx[y][x] = k
            e = [a - b for a, b in zip(p, pal[k])]
            for dx, dy, f in ((d, 0, 7), (-d, 1, 3), (0, 1, 5), (d, 1, 1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < pw and yy < ph:
                    for i in range(3):
                        px[yy][xx][i] += e[i] * f / 16 * 0.85
    bpp = 4 if ncol == 16 else 2
    raw = bytearray()
    for y in range(ph):
        for x in range(0, pw, 8 // bpp):
            v = 0
            for k in range(8 // bpp):
                v = v << bpp | idx[y][x + k]
            raw.append(v)
    base = os.path.join(outdir, "%s-%s" % (name, tag))
    open(base + ".raw", "wb").write(raw)
    open(base + ".pal", "wb").write(bytes(bytes_))
    out = Image.new("RGB", (pw, ph))
    out.putdata([pal[idx[y][x]] for y in range(ph) for x in range(pw)])
    out.resize((640, 480), Image.NEAREST).save(base + ".png")
    print(base, len(raw), "bytes,", ncol, "colours:", " ".join("%02X" % b for b in bytes_))

make(320, 200, 16, "320x200x16")
make(320, 225, 16, "320x225x16")
make(640, 200, 4, "640x200x4")
make(640, 225, 4, "640x225x4")
