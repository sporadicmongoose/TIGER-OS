#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkbigcode.py OUT INC - "Big Code Data": ten code segments of 8,000 bytes each
(80,000 bytes of code, more than the CPU's 64K) for apps/bigcode.asm.
(2026-12-22: the far calls run on a program larger than the machine's map)

Segment n: sums its own 7,900 data bytes into Y, counts itself in A, then
far-calls segment n+1 (all but the last), so ten calls nest and return.
The code is position independent: it runs from any frame."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geosfonts

N, DATA = 10, 7900
recs, total = {}, 0
for n in range(N):
    data = bytes((i * 7 + n * 31) & 255 for i in range(DATA))
    total = (total + sum(data)) & 0xFFFF
    call = bytes([0x11, 0x3F, n + 1, 0, 0]) if n < N - 1 else b""   # SWI3, segment, offset
    # pshs a ; leax data,pcr ; ldu #DATA ; l: ldb ,x+ ;
    # clra ; leay d,y) ; leau -1,u ; cmpu #0 ; bne l ; puls a ; inca
    head = bytearray([0x34, 0x02, 0x30, 0x8D, 0, 0, 0xCE, DATA >> 8, DATA & 255])
    loop = bytes([0xE6, 0x80, 0x4F, 0x31, 0xAB, 0x33, 0x5F, 0x11, 0x83, 0, 0, 0x26, 0xF3])
    tail = bytes([0x35, 0x02, 0x4C]) + call + b"\x39"
    code = head + loop + tail
    off = len(code) - 6                     # from after leax (at 6) to the data
    code[4:6] = off.to_bytes(2, "big")
    recs[n] = bytes(code) + data
open(sys.argv[1], "wb").write(geosfonts.vlir_file("Big Code Data", 7, recs, class_name=b"Big Code Data"))
open(sys.argv[2], "w").write("BIG_N           equ     %d\nBIG_SUM         equ     $%04X\n" % (N, total))
print("segments %d, bytes %d, sum $%04X" % (N, sum(map(len, recs.values())), total))
