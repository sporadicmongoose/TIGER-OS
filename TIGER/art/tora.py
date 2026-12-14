#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tora.py - the cat for TIGER's Tora desk accessory (2026-11-08:
oneko's own cat, which is public domain; art/oneko/README.md): its striped
"tora" cat (tora: tiger, as in TIGER).

Reads art/oneko/bitmaps-tora/*_tora.xbm (the black lines and stripes) and bitmasks/*_mask.xbm (the
cat's shape: white inside), 32 x 32 each, and writes OUT.bin: one 256-byte
sector a frame, in ORDER (0.559: Tora reads them from its own file as it
needs them, so the cat fits beside the deskTop; tools/moddata.py puts them
after the module):

  each frame: fcb the first row, the number of rows; then per row 4 mask
              bytes and 4 line bytes (leftmost pixel in bit 7); then zeros

Rows the cat does not touch are left out. With a second argument, a preview
PNG.

  tora.py OUT.bin [PREVIEW.png]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
# the order apps/tora.asm knows them by: idle poses, then the 8 directions
# (up, up-right, right, down-right, down, down-left, left, up-left) two
# frames each, then scratching at the 4 edges (up, right, down, left)
ORDER = ["mati2", "jare2", "kaki1", "kaki2", "mati3", "sleep1", "sleep2", "awake",
         "up1", "up2", "upright1", "upright2", "right1", "right2", "dwright1", "dwright2",
         "down1", "down2", "dwleft1", "dwleft2", "left1", "left2", "upleft1", "upleft2",
         "utogi1", "utogi2", "rtogi1", "rtogi2", "dtogi1", "dtogi2", "ltogi1", "ltogi2"]


def xbm(path):
    t = open(path).read()
    w = int(re.search(r"width (\d+)", t).group(1))
    h = int(re.search(r"height (\d+)", t).group(1))
    assert (w, h) == (32, 32), path
    b = [int(x, 16) for x in re.findall(r"0x([0-9a-fA-F]{2})", t)]
    return [[(b[y * 4 + x // 8] >> (x % 8)) & 1 for x in range(32)] for y in range(32)]


def frame(name):
    ink = xbm(os.path.join(HERE, "oneko", "bitmaps-tora", name + "_tora.xbm"))
    msk = xbm(os.path.join(HERE, "oneko", "bitmasks", name + "_mask.xbm"))
    msk = [[m | i for m, i in zip(mr, ir)] for mr, ir in zip(msk, ink)]
    return ink, msk


def row_bytes(r):
    return [sum(r[x * 8 + k] << (7 - k) for k in range(8)) for x in range(4)]


def main():
    out = bytearray()
    for n in ORDER:
        ink, msk = frame(n)
        used = [y for y in range(32) if any(msk[y])]
        y0, y1 = min(used), max(used)
        f = bytearray([y0, y1 - y0 + 1])
        for y in range(y0, y1 + 1):
            f += bytes(row_bytes(msk[y]) + row_bytes(ink[y]))
        assert len(f) <= 256, n
        out += f + bytes(256 - len(f))
    open(sys.argv[1], "wb").write(out)
    print("%s: %d frames, a sector each" % (sys.argv[1], len(ORDER)))
    if len(sys.argv) > 2:
        from PIL import Image
        Z = 4
        im = Image.new("RGB", (8 * 34 * Z, 4 * 34 * Z), (200, 200, 180))
        for i, n in enumerate(ORDER):
            ink, msk = frame(n)
            ox, oy = (i % 8) * 34, (i // 8) * 34
            for y in range(32):
                for x in range(32):
                    c = (0, 0, 0) if ink[y][x] else (255, 255, 255) if msk[y][x] else None
                    if c:
                        for dy in range(Z):
                            for dx in range(Z):
                                im.putpixel(((ox + x) * Z + dx, (oy + y) * Z + dy), c)
        im.save(sys.argv[2])


if __name__ == "__main__":
    main()
