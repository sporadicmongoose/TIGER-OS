#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""twov.py "LWASM FLAGS" SOURCE BUILDDIR - TigerWRITE's overlays (0.035):
the module assembled once for each overlay (OVL=1..7), the bytes of its
overlay area (ov_area to ov_end) written as BUILDDIR/twov_a.bin .. _g.bin,
the files "TW Ov A".."TW Ov E" TigerWRITE reads (apps/tigerwrite/twov.asm).
Every build's bytes before the area must be the same: checked."""
import re
import subprocess
import sys

lw, src, out = sys.argv[1:4]
base = None
for n in range(1, 16):
    raw, lst = "%s/twov%d.raw" % (out, n), "%s/twov%d.lst" % (out, n)
    subprocess.check_call(lw.split() + ["-DOVL=%d" % n, "--format=raw",
                           "--list=" + lst, "-o", raw, src])
    sym = {}
    for line in open(lst):
        m = re.match(r"^\s+([0-9A-F]{4})\s.*\b(ov_area|ov_end|OV_MAX)\s+equ\b", line)
        if m:
            sym[m.group(2)] = int(m.group(1), 16)
    data = open(raw, "rb").read()
    a, e = sym["ov_area"], sym["ov_end"]
    if e - a > sym["OV_MAX"]:
        sys.exit("twov: overlay %d is %d bytes, over OV_MAX %d" % (n, e - a, sym["OV_MAX"]))
    if base is None:
        base = data[:a]
    elif data[:a] != base:
        sys.exit("twov: overlay %d's build differs before ov_area" % n)
    name = "%s/twov_%s.bin" % (out, "abcdefghijklmno"[n - 1])
    open(name, "wb").write(data[a:e])
    print("%s: %d bytes of %d" % (name, e - a, sym["OV_MAX"]))
