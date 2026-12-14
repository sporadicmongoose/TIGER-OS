#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_mooh.py - the Kernal's mooh_xfer (0.522) against a MOOH as XRoar
models it on a CoCo 2: reads from a mapped segment come from the MOOH, and
every write reaches the CoCo's own RAM (the SAM) as well as the MOOH. An
8K page is written to a block and read back; the CoCo's own RAM under
the window must be as it was."""
import os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
B = os.path.join(HERE, "..", "build", "coco2")
SYM = {}
for line in open(B + "/kernal.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
    m = re.match(r"^\s+([0-9A-F]{4})\s+\([^)]*\):\d+\s+(\w+)\s+equ\b", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(B + "/kernal.img", "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.ext = bytearray(64 * 8192)
        self.tr = [0x3F] * 8

    def bank(self, a):
        if a >= 0xFF00:
            return None
        b = self.tr[a >> 13]
        return None if b == 0x3F else b

    def read(self, a):
        if 0xFFA0 <= a <= 0xFFA7:
            return self.tr[a - 0xFFA0]
        b = self.bank(a)
        return self.ext[b * 8192 + (a & 0x1FFF)] if b is not None else self.m[a]

    def write(self, a, v):
        if 0xFFA0 <= a <= 0xFFA7:
            self.tr[a - 0xFFA0] = v & 0x3F
            return
        b = self.bank(a)
        if b is not None:
            self.ext[b * 8192 + (a & 0x1FFF)] = v
        self.m[a] = v                    # the SAM writes the CoCo's own RAM anyway


def xfer(bus, x, y, seg, blk, wr):
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u = 0, blk, wr, x, y, 0xFFA0 + seg
    cpu.s = 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    cpu.pc = SYM["mooh_xfer"]
    for _ in range(3000000):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit("mooh_xfer did not return")


FAIL = []
def check(label, got, want):
    print(f"  {label:<56} {'ok' if got == want else 'FAIL'}")
    if got != want:
        FAIL.append(label)

rnd = random.Random(522)
bus = Bus()
bus.m[SYM["mmuKind"]], bus.m[SYM["moohB0"]] = 1, 0
bus.tr = [0x3F] + [0x37 + n for n in range(1, 7)] + [0x3E]   # (0.709) the system's segments 1-6 in blocks $38-$3D
for n in range(1, 7):                     # (their contents: the Kernal's code)
    bus.ext[(0x37 + n) * 8192:(0x38 + n) * 8192] = bus.m[n * 8192:(n + 1) * 8192]
bus.write(SYM["win3"], 0x38)
page = bytes(rnd.randrange(256) for _ in range(8192))
under = bytes(rnd.randrange(256) for _ in range(8192))
bus.ext[0x39 * 8192:0x3A * 8192] = page   # the RAM frame (segment 2, block $39)
bus.ext[0x3A * 8192:0x3B * 8192] = under  # what the window hides (segment 3, block $3A)
print("mooh_xfer, a CoCo 2 with a MOOH")
c = xfer(bus, 0x4000, 0x6000, 3, 5, 1)
check("written: the block holds the page", bytes(bus.ext[5 * 8192:6 * 8192]), page)
check("the system's RAM under the window as it was", bytes(bus.ext[0x3A * 8192:0x3B * 8192]), under)
check("the window's register back to the system's block", bus.tr[3], 0x3A)
print(f"    ({c.cycles / 894886:.2f} s for 8K written)")
bus.ext[0x39 * 8192:0x3A * 8192] = bytes(8192)
xfer(bus, 0x4000, 0x6000, 3, 5, 0)
check("read back into the frame", bytes(bus.ext[0x39 * 8192:0x3A * 8192]), page)
check("the window's RAM still as it was", bytes(bus.ext[0x3A * 8192:0x3B * 8192]), under)
print("mooh_xfer, a CoCo 3 (its MMU: writes go to the block only)")
bus = Bus()
bus.m[SYM["mmuKind"]], bus.m[SYM["moohB0"]] = 2, 0
bus.m[SYM["win3"]] = 0x38 + 3           # (the same: a CoCo 3 with nothing in the window)
bus.m[0x4000:0x6000] = page
c = xfer(bus, 0x4000, 0x6000, 3, 9, 1)
check("written (the quick way)", bytes(bus.ext[9 * 8192:10 * 8192]), page)
check("the window's register: GIME_OWN + 3", bus.tr[3], 0x38 + 3)
print(f"    ({c.cycles / 894886:.2f} s at 0.89 MHz)")
print()
if FAIL:
    sys.exit("FAILED: " + ", ".join(FAIL))
print("all MOOH transfer tests passed")
