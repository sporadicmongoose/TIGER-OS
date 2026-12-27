#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""dskname.py - a copy of an RBF disk image under another name (LSN 0's
DD.NAM, 32 characters, bit 7 on the last).

  dskname.py IN.dsk OUT.dsk NAME
"""
import sys


def main():
    d = bytearray(open(sys.argv[1], "rb").read())
    n = sys.argv[3].encode("ascii")
    if not 0 < len(n) <= 32:
        sys.exit("dskname: 1 to 32 characters")
    o = len(d) % 256 + 0x1F             # (after a .dsk's header)
    d[o:o + 32] = (n[:-1] + bytes([n[-1] | 0x80])).ljust(32, b"\0")
    open(sys.argv[2], "wb").write(d)


main()
