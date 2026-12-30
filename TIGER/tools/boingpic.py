#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""boingpic.py - unpack or pack the Boing demos' picture files (TIGER VLIR files).
  boingpic.py unpack FILE OUTDIR     one PNG a record: frames down, shifts across
  boingpic.py pack OLDFILE DIR NEW   the same file with the PNGs' pictures
Dots are 1 bit each (RG6); in artifact colors two dots make one color."""
import sys, os
from PIL import Image
def recs(d):
    t = d[512:768]; out = []
    for i in range(0, 256, 4):
        s, n = int.from_bytes(t[i:i+2], 'little'), int.from_bytes(t[i+2:i+4], 'little')
        if not n: break
        out.append((s * 256, n))
    return out
def shape(n):
    return (5, 40) if n == 1800 else (11, 80)        # bytes across, rows
d = bytearray(open(sys.argv[2], 'rb').read())
if sys.argv[1] == 'unpack':
    os.makedirs(sys.argv[3], exist_ok=True)
    for k, (o, n) in enumerate(recs(d)):
        w, h = shape(n)
        Image.frombytes('1', (w * 8, n // w), bytes(d[o:o+n])).save('%s/record%02d.png' % (sys.argv[3], k))
        print('record', k, 'offset', o, 'bytes', n, '=', n // (w * h), 'pictures of', w * 8, 'x', h)
else:
    for k, (o, n) in enumerate(recs(d)):
        d[o:o+n] = Image.open('%s/record%02d.png' % (sys.argv[3], k)).convert('1').tobytes()
    open(sys.argv[4], 'wb').write(d)
