#!/usr/bin/env python3
"""bswwide.py - make TIGER's composite-safe system font, fonts/bsw9w.txt.

Apple II GEOS's system font has BSW 9's metrics (9 high, baseline 6) with
every vertical stroke two pixels wide, so its letters stay white on an
artifact-colour screen (one lit pixel alone shows as a colour). The CoCo 2
on a composite TV has the same artifacting, so TIGER does the same thing to
its own BSW 9: each glyph is widened by one column and every lit pixel
also lights the pixel to its right. (Derived from fonts/bsw9.bin, not from
Apple's font.) The logo character 127 is carried over from fonts/tiger8.txt,
moved to the 9-high baseline.

Usage: bswwide.py [OUT.txt]
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from fontcat import glyphs

g, h, base = glyphs(open(os.path.join(HERE, "..", "fonts", "bsw9.bin"), "rb").read())
out = ["height %d baseline %d" % (h, base)]
for c in range(32, 127):
    rows = g[chr(c)]
    w = len(rows[0])
    if c == 32:
        new = [[0] * (w + 1) for _ in rows]
    else:
        new = [[(r[x] if x < w else 0) | (r[x - 1] if x >= 1 else 0) for x in range(w + 1)] for r in rows]
    out.append("char %d %r" % (c, chr(c)))
    out += ["".join("#" if p else "." for p in r) for r in new]

# the logo (char 127) from the 8-high font: one blank row on top puts its
# baseline row on the 9-high font's
L = open(os.path.join(HERE, "..", "fonts", "tiger8.txt")).read().split("\n")
i = L.index("char 127 'logo'")
logo = L[i + 1:i + 9]
out.append("char 127 'logo'")
out += ["." * len(logo[0])] + logo
open(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "fonts", "bsw9w.txt"), "w").write("\n".join(out) + "\n")
