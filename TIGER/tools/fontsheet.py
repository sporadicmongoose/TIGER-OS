#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""fontsheet.py - compare GEOS font records at their real on-screen size.
Usage: fontsheet.py OUT.png"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fontcat
from PIL import Image, ImageDraw
SAMPLES = ["The quick brown fox jumps over the lazy dog.",
           "ABCDEFGHIJKLMNOPQRSTUVWXYZ",
           "abcdefghijklmnopqrstuvwxyz",
           "0123456789 !\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~",
           "geos   file   view   disk   special",
           "preference mgr    Letter to Grandma Smith    5 files, 1 selected"]
FONTS = [("TIGER 9  (CoCo 3 at 320x200)", "fonts/tiger9.txt", 320),
         ("TIGER 9, 640-wide  (CoCo 3 at 640x200)", "fonts/tiger9_640.txt", 640),
         ("TIGER 8  (CoCo 2 at 256x192)", "fonts/tiger8.txt", 256)]
SCREEN_W, VS = 1024, 3                       # every screen drawn 1024 px wide
blocks = []
for title, path, sw in FONTS:
    rec = fontcat.record(path)
    rows = []
    for s in SAMPLES:
        lines, base = fontcat.render(rec, s)
        w = max(len(l) for l in lines)
        im = Image.new('L', (w, len(lines)), 255)
        for y, l in enumerate(lines):
            for x, p in enumerate(l):
                if p: im.putpixel((x, y), 0)
        f = SCREEN_W / sw
        im = im.resize((max(1, round(w * f)), len(lines) * VS),
                       Image.BOX if f < 2 else Image.NEAREST)
        rows.append((im, w))
    blocks.append((title, sw, rows))
H = sum(30 + sum(r.height + 8 for r, _ in rows) + 20 for _, _, rows in blocks)
sheet = Image.new('L', (SCREEN_W + 40, H), 255); d = ImageDraw.Draw(sheet); y = 10
for title, sw, rows in blocks:
    d.text((20, y), title, fill=90); y += 22
    d.line([(20 + SCREEN_W, y), (20 + SCREEN_W, y + sum(r.height + 8 for r, _ in rows))], fill=170)
    for im, w in rows:
        sheet.paste(im, (20, y)); d.text((24 + min(im.width, SCREEN_W - 120), y + im.height - 12), f'{w} px', fill=150) if im.width < SCREEN_W - 130 else None
        y += im.height + 8
    y += 20
sheet.save(sys.argv[1]); print(sys.argv[1], sheet.size)
