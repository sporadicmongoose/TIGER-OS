#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkbigcode.py OUT INC - "Big Code Data": ten code segments of about 8,000 bytes each
(80,000 bytes of code, more than the CPU's 64K) for apps/bigcode.asm.
(2026-12-22: the far calls run on a program larger than the machine's map)

Segment n: sums its own 7,900 data bytes into Y, counts itself in A, then
far-calls segment n+1 (all but the last), so ten calls nest and return.
The segments are written as sources and built by tools/mkfar.py.
(2026-12-23: through mkfar, no call bytes by hand)"""
import os
import subprocess
import sys
import tempfile

N, DATA = 10, 7900
out, inc = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
total, sources = 0, []
with tempfile.TemporaryDirectory() as tmp:
    for n in range(N):
        data = bytes((i * 7 + n * 31) & 255 for i in range(DATA))
        total = (total + sum(data)) & 0xFFFF
        call = "        farcall seg%d\n" % (n + 1) if n < N - 1 else ""
        rows = "".join("        fcb     %s\n" % ",".join(map(str, data[i:i + 16]))
                       for i in range(0, DATA, 16))
        sources.append(os.path.join(tmp, "seg%d.asm" % n))
        with open(sources[-1], "w") as f:
            f.write("seg%d\n" % n
                    + "        pshs    a\n"
                    + "        leax    data%d,pcr\n" % n
                    + "        ldu     #%d\n" % DATA
                    + "l%d      ldb     ,x+\n" % n
                    + "        clra\n"
                    + "        leay    d,y\n"
                    + "        leau    -1,u\n"
                    + "        cmpu    #0\n"
                    + "        bne     l%d\n" % n
                    + "        puls    a\n"
                    + "        inca\n"
                    + call + "        rts\n"
                    + "data%d\n" % n + rows)
    subprocess.run([sys.executable, os.path.join(here, "mkfar.py"), "--name", "Big Code Data",
                    "--out", out, "--inc", inc] + sources, check=True)
with open(inc, "a") as f:
    f.write("BIG_N           equ     %d\nBIG_SUM         equ     $%04X\n" % (N, total))
print("sum $%04X" % total)
