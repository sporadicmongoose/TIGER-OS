#!/usr/bin/env python3
"""bsw8draft.py - one-off: squeeze BSW 9 into a first draft of BSW 8 (fonts/bsw8.txt).
Rows 0-6 -> 0-5 by dropping a duplicated row (lowercase drops from its body,
rows 3-5, keeping 2-row ascenders); rows 7-8 -> 6-7. Glyphs wider than 6
columns (gap included) drop duplicated columns. Hand-edit the result."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fontcat
g, h, base = fontcat.glyphs(open('fonts/bsw9.bin', 'rb').read())
out = []
for c in (chr(i) for i in range(32, 127)):
    rows = [list(r) for r in g[c]]
    top, desc = rows[:7], rows[7:]
    order = [3, 4, 5] if c.islower() else [1, 2, 4, 5, 3]
    drop = next((r for r in order if top[r] == top[r-1] or top[r] == top[r+1]), order[0])
    top = top[:drop] + top[drop+1:]
    rows = top + desc
    w = len(rows[0])
    while w > 6:
        cols = [[r[i] for r in rows] for i in range(w)]
        k = next((i for i in range(2, w) if cols[i] == cols[i-1]), None)
        if k is None: break
        rows = [r[:k] + r[k+1:] for r in rows]; w -= 1
    out.append(f"char {ord(c)} {c!r}")
    out += [''.join('#' if p else '.' for p in r) or '' for r in rows]
open('fonts/bsw8.txt', 'w').write('\n'.join(out) + '\n')
