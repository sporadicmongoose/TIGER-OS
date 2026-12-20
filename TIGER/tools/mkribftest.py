#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkribftest.py OUT.vhd - a hard drive image with one RIBF partition (8MB,
docs/ribf.md) holding what "RIBF Test" (apps/rbtest.asm) reads: a small
file kept in its descriptor, a folder of more files than one folder block
holds, and a large file of several sectors. With IDEHD and a boot disk
whose drive C is IDE (tools/xrdev.py)."""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(__file__))
import ribf  # noqa: E402

img = bytearray()
when = ribf.fmt_time((2026, 12, 20, 12, 0, 0))
v = ribf.format_volume(img, 16384, b"Work", 1, when=when, vid=0x5249)
v.makedirs("/USER/Pete", when)
v.put("/USER/Pete/Hello note", b"Hello from RIBF\r" * 3, when=when)
v.put("/USER/Pete/Big text", b"Line of text on an RIBF volume.\r" * 200, when=when)
v.put("/Read me first", b"tiny", when=when)
for i in range(12):
    v.put("/USER/file %d" % i, bytes([65 + i]) * 300, when=when)
p = v.check()
if p:
    sys.exit("mkribftest: " + "; ".join(p))
with tempfile.TemporaryDirectory() as d:
    vol = os.path.join(d, "vol.img")
    open(vol, "wb").write(img)
    subprocess.run([sys.executable, os.path.join(os.path.dirname(__file__), "mkpart.py"),
                    sys.argv[1], "--part", "tiger:4096:Work:" + vol], check=True)
