#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_ambient.py - (0.701) the ambient sound in the 60 Hz interrupt.

am_set (X = a pattern of counts, 0 after the last; X = 0: off) and am_tick
(called each 60th by k_irq) from the built Kernal, in sim6809: the single-
bit sound ($FF22 bit 1) turns over each time a count runs out, the pattern
round and round; off leaves the bit low and no more turns; the other bits of
$FF22 (the VDG's mode) untouched.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, PAT = 0x0400, 0xDEAD, 0x0600
SYM = {}
for line in open(os.path.join(BUILD, "kernal.lst")):
    m = re.match(r"^([0-9A-F]{4})\s.*?\s(am_[a-z]+)\s+[a-z]", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.writes = []
        self.t = 0

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        if a == 0xFF22:
            self.writes.append((self.t, v))
        self.m[a] = v


def run(bus, pc, x=0):
    cpu = CPU(bus)
    cpu.dp, cpu.x = 0, x
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = pc
    for _ in range(100000):
        if cpu.pc == DONE:
            return cpu
        cpu.step()
    raise SystemExit("did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print("  %-44s %s" % (label, "ok" if ok else "FAIL: %r, wanted %r" % (got, want)))
    if not ok:
        FAIL.append(label)


bus = Bus()
bus.m[0xFF22] = 0xF8 | 2                # PMODE 4 bits, the sound bit high
bus.m[PAT:PAT + 4] = bytes([3, 5, 2, 0])
run(bus, SYM["am_set"], PAT)
check("am_set: the bit low, the mode bits kept", bus.m[0xFF22], 0xF8)
bus.writes = []
for t in range(1, 41):
    bus.t = t
    run(bus, SYM["am_tick"])
turns = [t for (t, v) in bus.writes]
# counts 3, 5, 2, 3, 5, 2, ...: turns at 3, 8, 10, 13, 18, 20, ...
want = []
t, i, pat = 0, 0, [3, 5, 2]
while True:
    t += pat[i % 3]
    if t > 40:
        break
    want.append(t)
    i += 1
check("turns at the pattern's counts", turns, want)
check("each turn only bit 1", all((v & ~2) == 0xF8 for (t, v) in bus.writes), True)
check("bit 1 alternates", [(v >> 1) & 1 for (t, v) in bus.writes][:4], [1, 0, 1, 0])
run(bus, SYM["am_set"], 0)
check("off: the bit low", bus.m[0xFF22] & 2, 0)
bus.writes = []
for t in range(1, 30):
    bus.t = t
    run(bus, SYM["am_tick"])
check("off: no more turns", bus.writes, [])
bus.m[PAT:PAT + 9] = bytes([1, 1, 1, 1, 1, 1, 1, 1, 9])   # 8 counts, no 0
run(bus, SYM["am_set"], PAT)
bus.writes = []
for t in range(1, 17):
    bus.t = t
    run(bus, SYM["am_tick"])
check("8 counts: the ninth byte not used", len(bus.writes), 16)
print("FAILED: %s" % ", ".join(FAIL) if FAIL else "all passed")
sys.exit(1 if FAIL else 0)
