#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkhyfstest.py OUT.vhd [--temp] [--sectors N] - a hard drive image with one HyFS partition (8MB,
docs/hyfs.md) holding what "HyFS Test" (apps/hytest.asm) reads: a small
file (S = 0: TIGER's format, so nothing kept in a descriptor), a folder of more files than one folder block
holds, and a large file of several sectors. With IDEHD and a boot disk
whose drive C is IDE (tools/xrdev.py)."""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(__file__))
import hyfs  # noqa: E402

SECT = 16384
if "--sectors" in sys.argv:              # a bigger volume (big memory)
    i = sys.argv.index("--sectors")
    SECT = int(sys.argv[i + 1])
    del sys.argv[i:i + 2]
POOL = 0                                # (2026-12-29) K of memory pool behind the volume
if "--pool" in sys.argv:
    i = sys.argv.index("--pool")
    POOL = int(sys.argv[i + 1])
    del sys.argv[i:i + 2]
img = bytearray()
when = hyfs.fmt_time((2026, 12, 20, 12, 0, 0))
v = hyfs.format_partition(img, SECT, hyfs.BANKS + POOL // 8 if POOL else 0, name=b"Work", shift=0, when=when, vid=0x5249)
v.makedirs("/USER/Pete", when)
v.put("/USER/Pete/Hello note", b"Hello from HyFS\r" * 3, when=when)
v.put("/USER/Pete/Big text", b"Line of text on a HyFS volume.\r" * 200, when=when)
v.put("/Read me first", b"tiny", when=when)
for i in range(12):
    v.put("/USER/file %d" % i, bytes([65 + i]) * 300, when=when)
if "--temp" in sys.argv:                # (2026-12-26) a temporary file left
    sys.argv.remove("--temp")           #   over (as after a crash): the first
    t = v.make_temp(when)               #   HyTemp after start-up empties it
    v.grow(t, 0, 40)
p = v.check()
if p:
    sys.exit("mkhyfstest: " + "; ".join(p))
with tempfile.TemporaryDirectory() as d:
    vol = os.path.join(d, "vol.img")
    open(vol, "wb").write(img)
    subprocess.run([sys.executable, os.path.join(os.path.dirname(__file__), "mkpart.py"),
                    sys.argv[1], "--part", "tiger:%d:Work:" % (SECT // 4) + vol], check=True)
