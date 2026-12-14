#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""fontcat.py - catalogue and render GEOS fonts on .D64/.D81 images.

Usage:
  fontcat.py cat  IMAGE...                 table: disk, name, font ID, sizes
  fontcat.py show IMAGE NAME SIZE [TEXT]   render TEXT in ASCII art
  fontcat.py png  IMAGE NAME SIZE OUT.png [TEXT]   (needs Pillow)

Font file format: GEOS Technical Reference ("Font File Format").
"""
import sys, os, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from d64 import D64

def font_info(d, e):
    h = d.sec(*e['hdr'])
    fid = h[128] | h[129] << 8
    ids = [h[130+i*2] | h[131+i*2] << 8 for i in range(16)]
    ids = [x for x in ids if x]
    return fid, ids

def glyphs(rec):
    base = rec[0]
    nbytes = rec[1] | rec[2] << 8
    height = rec[3]
    idx = rec[4] | rec[5] << 8
    bits = rec[6] | rec[7] << 8
    offs = [rec[idx+i*2] | rec[idx+i*2+1] << 8 for i in range(96)]
    rows = [rec[bits+r*nbytes:bits+(r+1)*nbytes] for r in range(height)]
    def px(r, x):
        return (rows[r][x >> 3] >> (7 - (x & 7))) & 1
    out = {}
    for c in range(32, 127):
        a, b = offs[c-32], offs[c-31]
        out[chr(c)] = [[px(r, x) for x in range(a, b)] for r in range(height)]
    return out, height, base

def render(rec, text):
    g, h, base = glyphs(rec)
    lines = [[] for _ in range(h)]
    for ch in text:
        gl = g.get(ch, g['?'])
        for r in range(h): lines[r] += gl[r]
    return lines, base

def main(a):
    if not a: print(__doc__); return
    if a[0] == 'cat':
        seen = {}
        for img in a[1:]:
            d = D64(img)
            disk = d.disk_name()[0]
            for e in d.entries():
                if e['gtype'] != 8: continue      # 8 = FONT
                fid, ids = font_info(d, e)
                recs = d.records(e)
                sizes = [i for i, r in enumerate(recs) if r]
                dig = hashlib.md5(b''.join(r or b'' for r in recs)).hexdigest()[:8]
                dup = seen.get(dig)
                seen.setdefault(dig, f"{disk}:{e['name']}")
                print(f"{disk:18} {e['name']:16} id {fid:4} sizes {','.join(map(str,sizes)):24}"
                      + (f" same as {dup}" if dup else ''))
    elif a[0] in ('show', 'png'):
        d = D64(a[1]); e = d.find(a[2]); size = int(a[3])
        rec = d.records(e)[size]
        text = (a[5] if a[0] == 'png' else a[4]) if len(a) > (5 if a[0] == 'png' else 4) \
               else 'The quick brown fox jumps over 1,234 lazy dogs!'
        lines, base = render(rec, text)
        if a[0] == 'show':
            for i, l in enumerate(lines):
                print(''.join('#' if p else '.' for p in l) + ('  <base' if i == base else ''))
        else:
            from PIL import Image
            w = max(len(l) for l in lines); s = 3
            im = Image.new('1', (w*s+8, len(lines)*s+8), 1)
            for y, l in enumerate(lines):
                for x, p in enumerate(l):
                    if p:
                        for dy in range(s):
                            for dx in range(s): im.putpixel((4+x*s+dx, 4+y*s+dy), 0)
            im.save(a[4])

if __name__ == '__main__':
    main(sys.argv[1:])


def record(path):
    """(2026-12-14) a font as a GEOS record: a .bin as it is, a text font
    (fonts/*.txt) compiled first with mkbsw.py"""
    if not path.endswith(".txt"):
        return open(path, "rb").read()
    import os, subprocess, sys, tempfile
    here = os.path.dirname(os.path.abspath(__file__))
    with tempfile.TemporaryDirectory() as d:
        out = os.path.join(d, "f.bin")
        subprocess.run([sys.executable, os.path.join(here, "mkbsw.py"), path, out], check=True)
        return open(out, "rb").read()
