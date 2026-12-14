#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""geosfonts.py - TIGER's fonts as GEOS font files (2026-11-03:
fonts first; freely licensed bitmap fonts converted, plus an importer for
GEOS fonts from the own disks, kept off the TIGER disk).

GEOS font file (GEOS Technical Reference, "Font File Format"): a VLIR file
of GEOS type FONT (8). Record n is the font at point size n, a standard font
record (baseline offset, bytes per row, height, index table offset, bitstream
offset, 96 index words, then the bitstream rows; words low byte first). The
header block holds the font ID at $80, the point sizes as (ID << 6) | size
words from $82, and each size's record length as words from $61.

TIGER's fonts come from X11 bitmap fonts in the Cronyx Cyrillic set (their
ASCII half is the classic 100 dpi Helvetica, Times and Courier bitmaps). The
GEOS fonts they stand in for keep GEOS's names and IDs (
2026-11-03: the originals recreated, so documents find them):

    California (ID 2, sans)   from cronyx-helvetica  sizes 10 12 14 18 24
    Roma       (ID 3, serif)  from cronyx-times      sizes 10 12 14 18 24
    Manx       (ID 600, mono, TIGER's own) from cronyx-courier  12 14 18

Still to recreate (GEOS IDs): BSW 0 (the system font: TIGER 8, fonts/
tiger8.txt, drawn from scratch with BSW's metrics; TIGER 9 and its 640-wide
form made from it by tools/tiger9.py, 2026-12-14), University 1, Dwinelle 4, Cory 5, Tolman 6,
Bubble 7, Fontknox 8, Harmon 9, Mykonos 10, Boalt 11, Stadium 12, Tilden 13,
Evans 14, Durant 15, Telegraph 16, Superb 17, Bowditch 18, Ormond 19,
Elmwood 20, Hearst 21, Channing 23, Putnam 24, LeConte 25.

Licence of the source fonts (kept with them, as their terms ask):
    Copyright (C) 1994-1995 Cronyx Ltd.
    Changes Copyright (C) 1996 by Andrey A. Chernov, Moscow, Russia.
    (Portions Copyright (C) 1990, 1991 EWT Consulting.)
    This software may be used, modified, copied, distributed, and sold, in
    both source and binary form provided that the above copyright and these
    terms are retained. Under no circumstances is the author responsible
    for the proper functioning of this software, nor does the author assume
    any responsibility for damages incurred with its use.

Usage:
    geosfonts.py show FONT SIZE [TEXT]      ASCII preview of one of TIGER's
    geosfonts.py import IMAGE... OUT.DSK    the GEOS fonts on C64 disk images
                                            (.d64/.d81) onto a new TIGER
                                            data disk (for the own
                                            fonts; never part of the build)
"""
import gzip
import io
import os
import sys

PCF_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fonts", "cronyx")
FONTS = [
    # GEOS's own fonts, recreated under their names and IDs (
    # 2026-11-03: documents and publishing refer to fonts by ID and size, so
    # a geoWrite document set in California 12 shows in TIGER's California
    # 12); the record numbers are GEOS point sizes
    ("California", 2, [("crox1h", 10), ("crox2h", 12), ("crox3h", 14), ("crox4h", 18), ("crox5h", 24)]),
    ("Roma", 3, [("crox1t", 10), ("crox2t", 12), ("crox3t", 14), ("crox4t", 18), ("crox5t", 24)]),
    # and TIGER's own typewriter face (ID 600 up: TIGER's)
    ("Manx", 600, [("crox1c", 12), ("crox2c", 14), ("crox3c", 18)]),
]
# GEOS's other fonts, drawn for TIGER (0.6): fonts/doc/NAME-SIZE.txt, made by
# tools/ttf2txt.py from the SIL OFL fonts in fonts/ofl/ and touched up by
# hand; the GEOS names and IDs, so documents set in them find them
DOC_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fonts", "doc")
DOC_FONTS = [
    ("University", 1),      # an old-style serif (IM Fell English)
    ("Dwinelle", 4),        # blackletter (UnifrakturMaguntia)
    ("Cory", 5),            # a square computer face (VT323)
    ("Tolman", 6),          # handwriting (Gochi Hand)
    ("Bubble", 7),          # round outline letters (Fredoka, outlined)
]
FONT = 8                                # GEOS type
O_SETLEN, O_FONTID, O_PTSIZES = 0x61, 0x80, 0x82


def record_from_pcf(path):
    """A GEOS font record (bytes) from an X11 PCF font's ASCII glyphs."""
    from PIL import PcfFontFile
    p = PcfFontFile.PcfFontFile(io.BytesIO(gzip.open(path).read()))
    # Pillow 12's own character table is off (it indexes the encoding table
    # by the code without taking off the first column, and leaves the codes
    # below it out): the table read here, the glyphs from its metrics and
    # bitmaps
    metrics = p._load_metrics()
    bitmaps = p._load_bitmaps(metrics)
    fp, fmt, i16, i32 = p._getformat(PcfFontFile.PCF_BDF_ENCODINGS)
    fc, lc, fr, lr = (i16(fp.read(2)) for _ in range(4))
    i16(fp.read(2))
    enc = [i16(fp.read(2)) for _ in range((lc - fc + 1) * (lr - fr + 1))]
    gl = {}
    for c in range(32, 127):
        ix = enc[c - fc] if fc <= c <= lc else 0xFFFF
        if ix == 0xFFFF:
            gl[c] = None
            continue
        xs, ys, left, right, width, ascent, descent, attr = metrics[ix]
        gl[c] = ((width, 0), (left, descent - ys, xs + left, descent), (0, 0, xs, ys), bitmaps[ix])
    asc = max(-g[1][1] for g in gl.values() if g)
    desc = max(g[1][3] for g in gl.values() if g)
    h = asc + desc
    offs, cols = [0], []
    for c in range(32, 127):
        g = gl[c]
        adv = g[0][0] if g else 4
        cell = [[0] * adv for _ in range(h)]
        if g:
            (x0, y0, x1, y1), im = g[1], g[3]
            for j in range(im.size[1]):
                for i in range(im.size[0]):
                    if im.getpixel((i, j)):
                        x, y = x0 + i, asc + y0 + j
                        if 0 <= x < adv and 0 <= y < h:
                            cell[y][x] = 1
        cols.append(cell)
        offs.append(offs[-1] + adv)
    return pack(cols, offs, h, asc - 1)


def record_from_txt(path):
    """A GEOS font record from a text font (mkbsw.py's format)."""
    L = open(path).read().split("\n")
    h, base = int(L[0].split()[1]), int(L[0].split()[3])
    g, i = {}, 1
    while i < len(L) and L[i].startswith("char"):
        g[int(L[i].split()[1])] = L[i + 1:i + 1 + h]
        i += 1 + h
    cells, offs = [], [0]
    for c in range(32, 127):
        rows = g[c]
        cells.append([[1 if ch == "#" else 0 for ch in r] for r in rows])
        offs.append(offs[-1] + len(rows[0]))
    return pack(cells, offs, h, base)


def pack(cells, offs, h, base):
    total = offs[-1]
    bpr = (total + 7) // 8
    rows = [[0] * (bpr * 8) for _ in range(h)]
    for k, cell in enumerate(cells):
        for y in range(h):
            for x, v in enumerate(cell[y]):
                if v:
                    rows[y][offs[k] + x] = 1
    idx = 8
    data = idx + 2 * len(offs)
    rec = bytearray([base, bpr & 255, bpr >> 8, h, idx & 255, idx >> 8, data & 255, data >> 8])
    for o in offs:
        rec += bytes([o & 255, o >> 8])
    for r in rows:
        for b in range(bpr):
            v = 0
            for k in range(8):
                v = v << 1 | r[b * 8 + k]
            rec.append(v)
    return bytes(rec)


def licence_text():
    """The licences of the fonts TIGER's fonts are made from, as one text
    (CoCo line ends): Cronyx's terms, then each OFL font's copyright lines
    and the OFL once."""
    here = os.path.dirname(os.path.abspath(__file__))
    ofl = os.path.join(here, "..", "fonts", "ofl")
    out = ["Fonts on this disk and where they come from", "",
           "California, Roma, Manx: the Cronyx X11 bitmap fonts.",
           "    Copyright (C) 1994-1995 Cronyx Ltd.",
           "    Changes Copyright (C) 1996 by Andrey A. Chernov, Moscow, Russia.",
           "    (Portions Copyright (C) 1990, 1991 EWT Consulting.)",
           "    This software may be used, modified, copied, distributed, and sold, in",
           "    both source and binary form provided that the above copyright and these",
           "    terms are retained. Under no circumstances is the author responsible",
           "    for the proper functioning of this software, nor does the author assume",
           "    any responsibility for damages incurred with its use.", "",
           "University, Dwinelle, Cory, Tolman, Bubble: drawn for TIGER from fonts under",
           "the SIL Open Font License 1.1 (below), whose copyrights are:"]
    body = None
    for f in sorted(os.listdir(ofl)):
        if f.startswith("OFL-") and f.endswith(".txt"):
            t = open(os.path.join(ofl, f)).read().split("\n")
            k = next(i for i, l in enumerate(t) if l.startswith("This Font Software"))
            out += ["    " + l for l in t[:k] if l.strip()]
            body = t[k:]
    if body is None:
        return None
    out += [""] + body
    return "\r".join(l.rstrip() for l in out).encode("ascii", "replace")


def tiger_fonts():
    """[(name, id, {size: record})] for TIGER's own fonts (None if the source
    fonts are not on this machine)."""
    out = []
    for name, fid, srcs in FONTS:
        recs = {}
        for f, size in srcs:
            path = os.path.join(PCF_DIR, f + ".pcf.gz")
            if not os.path.exists(path):
                return None
            recs[size] = record_from_pcf(path)
        out.append((name, fid, recs))
    for name, fid in DOC_FONTS:
        recs = {}
        for f in sorted(os.listdir(DOC_DIR)):
            if f.startswith(name.lower() + "-") and f.endswith(".txt"):
                recs[int(f[len(name) + 1:-4])] = record_from_txt(os.path.join(DOC_DIR, f))
        if recs:
            out.append((name, fid, recs))
    return out


def vlir_file(name, gtype, records, header=None, class_name=b"", icon=None, hdr_icon=None):
    """A GEOS VLIR file in TIGER's RBF layout (docs/geos-on-rbf.md): block 0
    TIGER metadata with the directory entry, block 1 the GEOS header, blocks
    2-3 the record table (127 x first block, length), then the records,
    each from a block boundary. records: {record number: bytes}."""
    b0 = bytearray(256)
    b0[0:3] = b"GEO"
    b0[3] = 1
    b0[4] = 1                                   # VLIR
    de = bytearray(30)
    de[0] = 0x83
    nm = name.encode("ascii")[:16]
    de[3:3 + len(nm)] = nm
    for i in range(3 + len(nm), 19):
        de[i] = 0xA0
    de[21] = 1                                  # VLIR
    de[22] = gtype
    de[23:28] = bytes([126, 1, 1, 0, 0])
    b0[5:35] = de
    b1 = bytearray(header or bytes(256))
    b1[0:2] = bytes([0, 0xFF])
    if hdr_icon:
        b1[2:2 + len(hdr_icon)] = hdr_icon
    b1[0x4D:0x4D + len(class_name)] = class_name
    table = bytearray(512)
    body = bytearray()
    blk = 4
    for n in range(127):
        r = records.get(n)
        if r is None:
            continue
        nb = -(-len(r) // 256)
        table[n * 4:n * 4 + 4] = bytes([blk & 255, blk >> 8, len(r) & 255, len(r) >> 8])
        body += r + bytes(nb * 256 - len(r))
        blk += nb
    data = bytes(b0 + b1 + table + body)
    nblk = len(data) // 256
    data = bytearray(data)
    data[5 + 28:5 + 30] = bytes([nblk >> 8, nblk & 255])     # its size, blocks (high first, as the Kernal keeps it)
    return bytes(data)


def font_header(fid, records):
    h = bytearray(256)
    h[O_FONTID:O_FONTID + 2] = bytes([fid & 255, fid >> 8])
    for i, size in enumerate(sorted(records)[:15]):
        w = (fid << 6) | size
        h[O_PTSIZES + 2 * i:O_PTSIZES + 2 * i + 2] = bytes([w & 255, w >> 8])
        n = len(records[size])
        h[O_SETLEN + 2 * i:O_SETLEN + 2 * i + 2] = bytes([n & 255, n >> 8])
    return h


def font_file(name, fid, records, hdr_icon=None):
    cls = (name.ljust(12) + "V1.0").encode()
    return vlir_file(name, FONT, records, header=font_header(fid, records),
                     class_name=cls, hdr_icon=hdr_icon)


def render(rec, text):
    base, bpr, h = rec[0], rec[1] | rec[2] << 8, rec[3]
    idx, bits = rec[4] | rec[5] << 8, rec[6] | rec[7] << 8
    offs = [rec[idx + 2 * i] | rec[idx + 2 * i + 1] << 8 for i in range(96)]
    out = []
    for y in range(h):
        line = ""
        for ch in text:
            c = ord(ch) - 32
            for x in range(offs[c], offs[c + 1]):
                line += "#" if rec[bits + y * bpr + (x >> 3)] >> (7 - (x & 7)) & 1 else "."
        out.append(line + ("  <- baseline" if y == base else ""))
    return "\n".join(out)


def main(a):
    if not a:
        print(__doc__)
        return
    if a[0] == "show":
        for name, fid, recs in tiger_fonts():
            if name.lower() == a[1].lower():
                print(render(recs[int(a[2])], a[3] if len(a) > 3 else "TIGER fonts: Hamburgefonts"))
        return
    if a[0] == "import":
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from d64 import D64
        import mkrbf
        img = mkrbf.RBFImage(35, 18, "FONTS", None, dir_sectors=8)
        n = 0
        for path in a[1:-1]:
            d = D64(path)
            for e in d.entries():
                if e["gtype"] != FONT:
                    continue
                hdr = d.sec(*e["hdr"])
                recs = {i: r for i, r in enumerate(d.records(e)) if r}
                img.add_file(e["name"], vlir_file(e["name"], FONT, recs, header=hdr,
                                                  class_name=bytes(hdr[0x4D:0x61]).rstrip(b"\0")))
                n += 1
                print("%s: %s, sizes %s" % (path, e["name"], sorted(recs)))
        open(a[-1], "wb").write(img.finish())
        print("%s: %d fonts" % (a[-1], n))


if __name__ == "__main__":
    main(sys.argv[1:])
