#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkthistle.py - TIGER's copy of the Thistle disk (as Thistle's own
tools/build.py makes it from thistle/*.tar.gz) with the hard drive its first choice:
the boot entry that starts one is named TIGER and starts by itself after the
countdown. Nothing else changes; Setup still counts as never saved, so the
machine's settings in it are not taken for the user's.

  mkthistle.py IN.dsk OUT.dsk
"""
import sys

CFG = (34 * 18 + 17) * 256              # track 34, sector 18: the settings
ENTS, ESIZE, E_KIND, E_HD = 32, 44, 12, 6


def main():
    d = bytearray(open(sys.argv[1], "rb").read())
    c = d[CFG:CFG + 256]
    if len(d) != 35 * 18 * 256 or c[:4] != b"THST" or not c[4] or sum(c) & 255:
        sys.exit("mkthistle: %s is not a Thistle disk this knows" % sys.argv[1])
    n = [i for i in range(5) if c[ENTS + i * ESIZE + E_KIND] == E_HD]
    if not n:
        sys.exit("mkthistle: no entry starts a hard drive")
    o = ENTS + n[0] * ESIZE
    c[o:o + 12] = b"TIGER".ljust(12, b"\0")
    c[8] = n[0]                         # the entry that starts by itself
    c[5] = (c[5] - sum(c)) & 255
    d[CFG:CFG + 256] = c
    open(sys.argv[2], "wb").write(d)


main()
