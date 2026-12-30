#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkkimg.py KERNAL.bin DRIVER.drv DVSYMS.inc OUT.img - the boot image
(0.543): the Kernal with a disk's own driver in its driver area (DRV_AREA,
the free space after its code: include/drvif.inc), as the boot loader loads
them in one piece. The driver must have been assembled against this Kernal
(the same DRV_AREA) and end below $FEEE (the vectors)."""
import os, re, sys
k = bytearray(open(sys.argv[1], "rb").read())
d = open(sys.argv[2], "rb").read()
area = None
for line in open(sys.argv[3]):
    m = re.match(r"DRV_AREA\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        area = int(m.group(1), 16)
if area is None:
    sys.exit("mkkimg: no DRV_AREA in " + sys.argv[3])
end = area + len(d)
if end > 0xFEEE:
    sys.exit("mkkimg: %s ends at $%04X: past $FEEE" % (sys.argv[2], end))
top = int(re.search(r"^DRV_MAX\s+equ\s+(\d+)", open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "include",
                    "drvif.inc")).read(), re.M)[1])
if len(d) > top:
    sys.exit("mkkimg: %s is %d bytes, at most %d (DRV_MAX, include/drvif.inc)" % (sys.argv[2], len(d), top))
o = area - 0x9500
if any(b != 0xFF for b in k[o:0xFEEE - 0x9500]):
    sys.exit("mkkimg: the Kernal's driver area at $%04X is not free" % area)
k[o:o + len(d)] = d
open(sys.argv[4], "wb").write(bytes(k))
print("%s: driver %s at $%04X-$%04X (%d bytes free)" % (
    sys.argv[4], sys.argv[2].rsplit("/", 1)[-1], area, end - 1, 0xFEEE - end))
