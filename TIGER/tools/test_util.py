#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_util.py - exercise the GEOS utility calls in kernal/util.asm.

Loads the built Kernal image at $9800 and calls each routine through its
real jump-table entry, so the table wiring is tested too. Jump-table
addresses come from tools/geos_jumptable.txt, not from constants here.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

KERNAL, GEOS_JT, STACK_TOP, DONE = 0x9800, 0x9810, 0x0400, 0xDEAD
IMAGE = os.path.join(HERE, "..", "build", "coco2", "kernal.img")

JT = {}
for line in open(os.path.join(HERE, "geos_jumptable.txt")):
    a, n = line.split()
    a = int(a[1:], 16)
    if a >= 0xC100:
        JT[n] = GEOS_JT + (a - 0xC100)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(IMAGE, "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img  # (the image starts at MM_BASE)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def call(name, regs=None, mem=None, inline=b"", a=0, x=0, y=0):
    """Run one Kernal call; return (bus, cpu) after it returns."""
    bus = Bus()
    for addr, data in (mem or {}).items():
        bus.m[addr:addr + len(data)] = data
    for reg, val in (regs or {}).items():          # pseudo-registers, high byte first
        bus.m[reg], bus.m[reg + 1] = val >> 8, val & 0xFF
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y = 0, a, 0, x, y
    cpu.s = STACK_TOP
    ret = DONE
    if inline:                                      # inline data sits after the JSR
        bus.m[0x7000:0x7000 + len(inline)] = inline
        ret = 0x7000
        bus.m[0x7000 + len(inline)] = 0x3F          # SWI marks "past the data"
    cpu.s -= 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = ret >> 8, ret & 0xFF
    cpu.pc = JT[name]
    for _ in range(200000):
        if cpu.pc == DONE or bus.m[cpu.pc] == 0x3F and cpu.pc >= 0x7000:
            return bus, cpu
        cpu.step()
    raise SystemExit(f"{name}: did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print(f"  {label:<52} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(f"{label}: got {got!r}, want {want!r}")


src, dst = 0x4000, 0x5000
print("FillRam / ClearRam")
# r2L is the fill byte: r2 is at $04, so r2L is $05
b, _ = call("FillRam", regs={0x00: 8, 0x02: src, 0x04: 0x00AA},
            mem={src - 1: b"\x11", src + 8: b"\x22"})
check("FillRam fills exactly 8 bytes", bytes(b.m[src:src + 8]), b"\xAA" * 8)
check("FillRam leaves the bytes either side", bytes(b.m[src - 1:src]) + bytes(b.m[src + 8:src + 9]), b"\x11\x22")
b, _ = call("FillRam", regs={0x00: 0, 0x02: src, 0x04: 0x00AA}, mem={src: b"\x5A"})
check("FillRam with length 0 writes nothing", b.m[src], 0x5A)
b, _ = call("ClearRam", regs={0x00: 4, 0x02: src}, mem={src: b"\xFF\xFF\xFF\xFF\xFF"})
check("ClearRam zeroes 4 and stops", bytes(b.m[src:src + 5]), b"\x00\x00\x00\x00\xFF")

print("MoveData")
b, _ = call("MoveData", regs={0x00: src, 0x02: dst, 0x04: 5}, mem={src: b"ABCDE"})
check("MoveData copies a disjoint block", bytes(b.m[dst:dst + 5]), b"ABCDE")
b, c = call("MoveData", regs={0x00: src, 0x02: dst, 0x04: 5}, mem={src: b"ABCDE"})
check("MoveData preserves r0/r1/r2", (b.m[0x00] << 8 | b.m[0x01], b.m[0x02] << 8 | b.m[0x03], b.m[0x04] << 8 | b.m[0x05]), (src, dst, 5))
# the ripple case: destination inside the source block, above it
b, _ = call("MoveData", regs={0x00: src, 0x02: src + 2, 0x04: 8}, mem={src: b"ABCDEFGH"})
check("MoveData overlapping upward does not ripple", bytes(b.m[src + 2:src + 10]), b"ABCDEFGH")
# overlapping downward: forward copy is the safe direction
b, _ = call("MoveData", regs={0x00: src + 2, 0x02: src, 0x04: 8}, mem={src: b"xxABCDEFGH"})
check("MoveData overlapping downward", bytes(b.m[src:src + 8]), b"ABCDEFGH")
b, _ = call("MoveData", regs={0x00: src, 0x02: dst, 0x04: 0}, mem={dst: b"\x5A"})
check("MoveData with length 0 writes nothing", b.m[dst], 0x5A)

print("InitRam")
table = bytes([0x40, 0x00, 3, 1, 2, 3, 0x50, 0x00, 2, 9, 8, 0x00, 0x00])
b, _ = call("InitRam", regs={0x00: 0x6000}, mem={0x6000: table})
check("InitRam sets both regions", bytes(b.m[0x4000:0x4003]) + bytes(b.m[0x5000:0x5002]), b"\x01\x02\x03\x09\x08")

print("CopyString / CopyFString")
mem = {0x4000: b"hello\x00", 0x20: b"\x40\x00", 0x22: b"\x50\x00"}
b, _ = call("CopyString", mem=mem, x=0x20, y=0x22)
check("CopyString copies through the zero", bytes(b.m[0x5000:0x5006]), b"hello\x00")
b, _ = call("CopyString", mem=mem, x=0x20, y=0x22)
check("CopyString leaves the pointers alone", bytes(b.m[0x20:0x24]), b"\x40\x00\x50\x00")
b, c = call("CopyFString", mem=mem, x=0x20, y=0x22, a=3)
check("CopyFString copies exactly 3", bytes(b.m[0x5000:0x5004]), b"hel\x00")
check("CopyFString preserves X and Y", (c.x, c.y), (0x20, 0x22))

print("CmpString / CmpFString")
mem = {0x4000: b"hello\x00", 0x5000: b"hello\x00", 0x20: b"\x40\x00", 0x22: b"\x50\x00"}
b, c = call("CmpString", mem=mem, x=0x20, y=0x22)
check("CmpString equal sets Z", bool(c.cc & 0x04), True)
mem2 = dict(mem); mem2[0x5000] = b"hellX\x00"
b, c = call("CmpString", mem=mem2, x=0x20, y=0x22)
check("CmpString different clears Z", bool(c.cc & 0x04), False)
b, c = call("CmpFString", mem=mem2, x=0x20, y=0x22, a=4)
check("CmpFString equal over the first 4", bool(c.cc & 0x04), True)
b, c = call("CmpFString", mem=mem2, x=0x20, y=0x22, a=5)
check("CmpFString different at byte 5", bool(c.cc & 0x04), False)

print("i_FillRam / i_MoveData (inline data)")
b, c = call("i_FillRam", inline=bytes([0x00, 0x04, 0x40, 0x00, 0x7E]), mem={0x4004: b"\x22"})
check("i_FillRam fills from inline data", bytes(b.m[0x4000:0x4005]), b"\x7E\x7E\x7E\x7E\x22")
check("i_FillRam returns past its 5 bytes", c.pc, 0x7005)
b, c = call("i_MoveData", inline=bytes([0x40, 0x00, 0x50, 0x00, 0x00, 0x04]), mem={0x4000: b"WXYZ"})
check("i_MoveData moves from inline data", bytes(b.m[0x5000:0x5004]), b"WXYZ")
check("i_MoveData returns past its 6 bytes", c.pc, 0x7006)

print()
if FAIL:
    print(f"{len(FAIL)} FAILED")
    for f in FAIL:
        print("  " + f)
    sys.exit(1)
print("all utility call tests passed")
