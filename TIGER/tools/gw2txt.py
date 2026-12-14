#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""gw2txt.py - turn geoWrite documents in a .D64/.D81 image into plain text.

Usage: gw2txt.py IMAGE NAME [OUT.txt]
       gw2txt.py IMAGE --all OUTDIR     every geoWrite document on the disk

Handles "Write Image V1.x" (page starts with a 20-byte ruler; ruler escape
$11 + 20 bytes) and V2.x (ruler escape $11 + 26 bytes at the start of each
page). NEWCARDSET $17 + 3 bytes, graphics $10 + 4 bytes are skipped;
$0D is a new line, $09 a tab, $0C ends a page. Records 0-60 are pages.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from d64 import D64

def page_text(rec, v2):
    out = []; i = 0 if v2 else 20
    rul = 26 if v2 else 20
    while i < len(rec):
        c = rec[i]
        if c == 0x11: i += 1 + rul; continue
        if c == 0x17: i += 4; continue
        if c == 0x10: i += 5; continue
        if c == 0x0C or c == 0: break
        if c == 0x0D: out.append('\n')
        elif c == 0x09: out.append('\t')
        elif 32 <= c < 127: out.append(chr(c))
        i += 1
    return ''.join(out)

def doc_text(d, e):
    h = d.header(e); v2 = 'V2' in h['class']
    recs = d.records(e)
    return '\n'.join(page_text(r, v2) for r in recs[:61] if r)

if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 2: print(__doc__); sys.exit()
    d = D64(a[0])
    if a[1] == '--all':
        os.makedirs(a[2], exist_ok=True)
        for e in d.entries():
            h = d.header(e) if e['hdr'][0] else None
            if h and h['class'].startswith('Write Image'):
                fn = os.path.join(a[2], e['name'].replace('/', '_') + '.txt')
                open(fn, 'w').write(doc_text(d, e)); print(fn)
    else:
        t = doc_text(d, d.find(a[1]))
        if len(a) > 2: open(a[2], 'w').write(t)
        else: print(t)
