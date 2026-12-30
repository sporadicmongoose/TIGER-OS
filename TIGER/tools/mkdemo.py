#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkdemo.py IN OUT - a demo of November 2026 (demos/) for today's TIGER.

Those programs draw on the 256 x 192 screen themselves. On a Color Computer 3
TIGER now shows a screen of the GIME's instead and copies the rows it is told
of, so they showed in part. Here each gets a few bytes at its end, run first:
on a Color Computer 3 a full-screen mode of the VDG's (DM_FULL, CG6), which
puts the GIME's screen away until the deskTop is back; the demo then sets RG6
itself. Its data starts where these bytes are: they have been used by then."""
import sys

import mkmod

IOCALL, MMUKIND, DM_FULL = 0x9AB8, 0x85F9, 108

m = bytearray(open(sys.argv[1], "rb").read())
size, start = m[2] << 8 | m[3], m[9] << 8 | m[10]
if m[:2] != b"\x87\xCD" or size != len(m):
    sys.exit("mkdemo: %s is not a module" % sys.argv[1])
stub = bytes((0xB6, MMUKIND >> 8, MMUKIND & 255,    # LDA mmuKind
              0x81, 2, 0x26, 7,                     # CMPA #2, BNE to the last line
              0x86, 3, 0x5F,                        # LDA #3, CLRB
              0xBD, IOCALL >> 8, IOCALL & 255, DM_FULL, 0x16))  # JSR IOCall, LBRA to the program
stub += ((start - (size + len(stub) + 2)) & 0xFFFF).to_bytes(2, "big") + b"\0\0\0"
m[2:4] = (size + len(stub)).to_bytes(2, "big")
m[9:11] = size.to_bytes(2, "big")
open(sys.argv[2], "wb").write(mkmod.finish(m + stub))
