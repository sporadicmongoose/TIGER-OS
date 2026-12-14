#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkaprog.py STARTER.mod IMAGE.raw OUT - (0.708) an A program's file: the
starter (an ordinary module, apps/astart.inc) padded to a whole sector,
then the image (assembled for $2000; at most 56K, to $FEFF). LdApplic
loads only the starter (its module size); the starter runs the image with
ARun (apps/maps.asm)."""
import sys

st, img = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read()
if len(img) > 0xFF00 - 0x2000:
    sys.exit("mkaprog: the image is over 56K")
out = st + bytes(-len(st) % 256) + img
open(sys.argv[3], "wb").write(out)
print("%s: A program, starter %d bytes, image %d bytes" % (sys.argv[3], len(st), len(img)))
