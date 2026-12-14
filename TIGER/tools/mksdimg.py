#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mksdimg.py HD.vhd CARD.img - the MOOH's SD card image (0.666) from TIGER's
hard drive image: each 256-byte sector in a 512-byte block of its own, the
block's second half zero (drivers/moohsd.asm reads and writes a sector as
one block, as the IDE driver keeps one in each IDE sector). Write CARD.img
to the card as it is (dd, Etcher, ...): it starts at the card's block 0.
"""
import sys

src, dst = sys.argv[1], sys.argv[2]
data = open(src, "rb").read()
assert len(data) % 256 == 0, "not whole 256-byte sectors"
pad = bytes(256)
with open(dst, "wb") as f:
    for i in range(0, len(data), 256):
        f.write(data[i:i + 256])
        f.write(pad)
print("%s: %d sectors, %d blocks (%d MB)" % (dst, len(data) // 256, len(data) // 256, len(data) * 2 // 1048576))
