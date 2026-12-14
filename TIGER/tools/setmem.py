#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""setmem.py IMAGE CHOICE - the Memory page's choice (TIGER Prefs byte 47:
0 in memory, 1 the hard drive and a faster disk, 2 the hard drive and more
for programs) written into an image's SYSTEM/TIGER Prefs, for the tests
(as the Memory page's OK would). The image is changed in place."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbf

path, choice = sys.argv[1], int(sys.argv[2])
d = rbf.Disk(path)
fd = d.fd(d.lookup("SYSTEM/TIGER Prefs"))
start = fd["segs"][0][0] + 2            # (a GEOS header first: the data's sector)
hdr = os.path.getsize(path) % rbf.SEC
with open(path, "r+b") as f:
    f.seek(hdr + start * rbf.SEC)
    sec = bytearray(f.read(rbf.SEC))
    assert sec[0] == ord("T"), "not TIGER Prefs' data"
    sec[47] = choice
    f.seek(hdr + start * rbf.SEC)
    f.write(sec)
print("%s: TIGER Prefs byte 47 = %d" % (path, choice))
