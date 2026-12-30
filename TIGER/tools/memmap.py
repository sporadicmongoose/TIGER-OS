#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""memmap.py - who has the free pool: the handles in a 64K RAM dump (xrdev.py's
"ram"), named by the Kernal's module descriptors and by the module files.
From TIGER/.   tools/memmap.py RAM [kernal720.lst]"""
import glob
import re
import sys

r = open(sys.argv[1], "rb").read()
if len(r) > 0x10000:
    r = r[0x70000:]
L = {}
for l in open(sys.argv[2] if len(sys.argv) > 2 else "build/coco2/kernal720.lst", errors="replace"):
    m = re.match(r"([0-9A-F]{4}) .*?\):\d+\s+(\w+)(?:\s|$)", l)
    if m:
        L.setdefault(m[2], int(m[1], 16))
T = 0x8520
own = {}
for n, a in L.items():
    if (n.endswith("_desc") or n.endswith("_h") or n == "FM_H") and r[a] < 32:
        own.setdefault(r[a], []).append(n)
mods = {}
for f in glob.glob("build/coco2/*.mod"):
    d = open(f, "rb").read()
    mods[f.split("/")[-1][:-4]] = d
use = []
for h in range(32):
    p, n, f = r[T + h * 4:T + h * 4 + 3]
    if f & 0x80:
        use.append((p, n, h, f))
free = 0
last = None
for p, n, h, f in sorted(use):
    if last is not None and last <= 0x80 < p:
        print("  $%02X       -- the pool's end; above the Kernal (mm_high): --" % last)
    elif last is not None and p > last:
        print("  $%02X  %3d  -- free --" % (last, p - last))
    b = r[p * 256:(p + n) * 256]
    g = max(((sum(x == y for x, y in zip(b[:400], d[:400])), k) for k, d in mods.items() if len(d) > 60), default=(0, "?"))
    print("  $%02X  %3d  h%-2d %s %-16s %s" % (p, n, h, "L" if f & 0x40 else " ", g[1] if g[0] > 150 or g[0] > .6 * min(400, len(b)) else "?", ",".join(own.get(h, []))))
    last = max(last or 0, p + n)
