#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""A sample geoWrite document for TigerWRITE's disks (2026-11-11:
open and save first): the format of docs/research-geowrite-apple2.md
section 1, byte for byte as geoWrite 2.1 writes it (words low byte first,
as on the C64). Two pages; a ruler and a font at each page's start, a font
change and a second ruler inside page 1, a tab, a page break.

  python3 tools/gwdoc.py --dump FILE   a document's records, readable"""
import sys

RULER, FONT, PAGEBREAK, CR, TAB = 0x11, 0x17, 0x0C, 0x0D, 0x09
BSW9 = (0 << 6) | 9
CAL12 = (2 << 6) | 12
ROMA18 = (3 << 6) | 18
BOLD, ITALIC, UNDERLINE = 0x40, 0x10, 0x80


def w(v):
    return bytes([v & 255, v >> 8])


def ruler(left=0, right=479, tabs=(), indent=None, align=0, spacing=0):
    if indent is None:                  # (a paragraph's first line: at the
        indent = left                   #   left margin unless said otherwise)
    t = list(tabs) + [right] * (8 - len(tabs))
    return (bytes([RULER]) + w(left) + w(right) + b"".join(w(x) for x in t)
            + w(indent) + bytes([align | spacing << 2, 0, 0, 0]))


def font(idsize, style=0):
    return bytes([FONT]) + w(idsize) + bytes([style])


def sample():
    """-> (header block, {record: bytes})"""
    p1 = (ruler() + font(ROMA18, BOLD) + b"TigerWRITE\r"
          + ruler(align=0) + font(CAL12) + b"This is a sample document in geoWrite's own format. "
          b"TigerWRITE opens it, shows it, and saves it again " + font(CAL12, ITALIC) + b"byte for byte"
          + font(CAL12) + b" as it was.\r"
          + ruler(left=40, right=439, tabs=(160, 280)) + font(BSW9)
          + b"Item\tPrice\tStock\rDisk\t2.50\t40\rRibbon\t7.25\t12\r"
          + ruler() + font(CAL12, UNDERLINE) + b"The second page follows." + font(CAL12) + b"\r"
          + bytes([PAGEBREAK]) + bytes([0]))
    p2 = (ruler() + font(CAL12) + b"Page two.\r"
          + ruler(align=1) + font(CAL12, BOLD) + b"Centred, in bold." + font(CAL12) + b"\r" + bytes([0]))
    h = bytearray(256)
    h[0x89:0x8B] = w(1)                 # the first page's number
    h[0x8B] = 0                         # flags
    h[0x8C:0x8E] = w(0)                 # header height
    h[0x8E:0x90] = w(0)                 # footer height
    h[0x90:0x92] = w(752)               # page height
    return bytes(h), {0: p1, 1: p2}


def full(size=6900):
    """(TigerWRITE 0.031, the full-page tests) one page of about SIZE bytes in
    BSW 9: numbered paragraphs of two or three lines, so the page is long and
    the window must follow the cursor down it; a short second page"""
    p = ruler() + font(BSW9)
    n = 1
    words = (b"alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima "
             b"mike november oscar papa quebec romeo sierra tango uniform victor whiskey ").split()
    while len(p) < size - 120:
        para = b"%d. " % n + b" ".join(words[(n * 3 + k) % len(words)] for k in range(14 + n % 9)) + b"\r"
        p += para
        n += 1
    p += b"The end of page one." + bytes([PAGEBREAK]) + bytes([0])
    p2 = ruler() + font(BSW9) + b"Page two.\r" + bytes([0])
    h = bytearray(256)
    h[0x89:0x8B] = w(1)
    h[0x90:0x92] = w(752)
    return bytes(h), {0: p, 1: p2}


def mixed(size=4000):
    """(TigerWRITE 0.032, the line table's tests) one page of about SIZE bytes
    whose paragraphs change ruler, alignment, spacing, font and style, so a
    window drawn from a checkpoint must take all of them up as they stand"""
    rulers = [ruler(), ruler(left=40, right=439), ruler(align=1), ruler(left=20, indent=60),
              ruler(align=2), ruler(spacing=1), ruler(align=3)]
    fonts = [font(BSW9), font(CAL12), font(BSW9, BOLD), font(CAL12, ITALIC), font(ROMA18)]
    words = (b"alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima "
             b"mike november oscar papa quebec romeo sierra tango uniform victor whiskey ").split()
    p = ruler() + font(BSW9)
    n = 1
    while len(p) < size - 120:
        if n % 3 == 0:
            p += rulers[(n // 3) % len(rulers)]
        p += fonts[n % len(fonts)]
        ws = [words[(n * 5 + k) % len(words)] for k in range(10 + n % 7)]
        mid = len(ws) // 2
        p += (b"%d. " % n + b" ".join(ws[:mid]) + b" " + fonts[(n + 2) % len(fonts)]
              + b" ".join(ws[mid:]) + b"\r")
        n += 1
    p += font(BSW9) + b"The end of page one." + bytes([PAGEBREAK]) + bytes([0])
    p2 = ruler() + font(BSW9) + b"Page two.\r" + bytes([0])
    h = bytearray(256)
    h[0x89:0x8B] = w(1)
    h[0x90:0x92] = w(752)
    return bytes(h), {0: p, 1: p2}


def flowtest(lines=80):
    """(TigerWRITE 0.047, text flowing back) page 1 short and ended without a
    page break, as repagination leaves a page it cut; page 2 carries on"""
    p1 = ruler() + font(CAL12) + b"Short page.\r" + bytes([0])
    p2 = ruler() + font(CAL12) + b"".join(b"Line %d\r" % n for n in range(1, lines + 1)) + bytes([0])
    h = bytearray(256)
    h[0x89:0x8B] = w(1)
    h[0x90:0x92] = w(752)
    return bytes(h), {0: p1, 1: p2}


def flowtest2():
    """(TigerWRITE 0.047, text flowing on) page 1 full and ended without a
    page break, page 2 carrying on: a few lines typed on page 1 go to page 2"""
    p1 = ruler() + font(CAL12) + b"".join(b"Line %d\r" % n for n in range(1, 50)) + bytes([0])
    p2 = ruler() + font(CAL12) + b"".join(b"Line %d\r" % n for n in range(50, 81)) + bytes([0])
    h = bytearray(256)
    h[0x89:0x8B] = w(1)
    h[0x90:0x92] = w(752)
    return bytes(h), {0: p1, 1: p2}


def flowtest3():
    """(TigerWRITE 0.049, the cut carried down) three pages, the first two full
    and ended without a page break: lines typed on page 1 push lines on to
    page 2, and page 2's overflow on to page 3"""
    def page(a, b):
        return ruler() + font(CAL12) + b"".join(b"Line %d\r" % n for n in range(a, b)) + bytes([0])
    h = bytearray(256)
    h[0x89:0x8B] = w(1)
    h[0x90:0x92] = w(752)
    return bytes(h), {0: page(1, 50), 1: page(50, 99), 2: page(99, 111)}


def geos_file(name="Sample Letter", maker=None):
    import geosfonts
    h, recs = (maker or sample)()
    return geosfonts.vlir_file(name, 7, recs, header=h, class_name=b"Write Image V2.1")


def dump(data):
    table = data[512:1024]
    for n in range(127):
        blk = table[n * 4] | table[n * 4 + 1] << 8
        ln = table[n * 4 + 2] | table[n * 4 + 3] << 8
        if not blk:
            continue
        r = data[blk * 256:blk * 256 + ln]
        out, i = [], 0
        while i < len(r):
            c = r[i]
            if c == RULER:
                out.append("<ruler %d-%d>" % (r[i + 1] | r[i + 2] << 8, r[i + 3] | r[i + 4] << 8)); i += 27
            elif c == FONT:
                v = r[i + 1] | r[i + 2] << 8
                out.append("<font %d/%d style %02X>" % (v >> 6, v & 63, r[i + 3])); i += 4
            elif c == 0x10:
                out.append("<picture>"); i += 5
            elif c < 32:
                out.append({0: "<end>", 9: "<tab>", 12: "<page>", 13: "<cr>\n"}.get(c, "<%02X>" % c)); i += 1
            else:
                out.append(chr(c)); i += 1
        print("record %d, %d bytes:\n%s\n" % (n, ln, "".join(out)))


if __name__ == "__main__":
    if "--dump" in sys.argv:
        dump(open(sys.argv[sys.argv.index("--dump") + 1], "rb").read())
    else:
        sys.path.insert(0, __import__("os").path.dirname(__file__))
        d = geos_file()
        print(len(d), "bytes")
        dump(d)
