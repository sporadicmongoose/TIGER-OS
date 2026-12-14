#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_kbd.py - the keyboard as a driver (0.614, kernal/kbd.asm): the
built-in CoCo matrix by default, and a driver put in with KeyDriver filling
the virtual CoCo matrix (kb_cur) or queueing a code of its own.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

B = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE = 0x0400, 0xDEAD
API = {}
for line in open(B + "/geosapi.inc"):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m: API[m.group(1)] = int(m.group(2), 16)
SYM = {}
for line in open(B + "/kernal.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SYM: SYM[m.group(2)] = int(m.group(1), 16)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(B + "/kernal.img", "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.col = 0xFF
        self.down = {}                  # column -> row bits pressed

    def read(self, a):
        if a == 0xFF00:                 # the rows of the columns strobed low
            v = 0
            for c in range(8):
                if not self.col & (1 << c): v |= self.down.get(c, 0)
            return (~v) & 0x7F | 0x80
        return self.m[a]

    def write(self, a, v):
        if a == 0xFF02: self.col = v
        self.m[a] = v


def run(bus, pc, x=0, b=0):
    cpu = CPU(bus)
    cpu.dp, cpu.x, cpu.b, cpu.s = 0, x, b, STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 255
    cpu.pc = pc
    for _ in range(200000):
        if cpu.pc == DONE: return cpu
        cpu.step()
    raise SystemExit("%04X did not return" % pc)


fails = []


def check(name, got, want):
    ok = got == want
    print("  %-52s %s" % (name, "ok" if ok else "FAIL (%r, want %r)" % (got, want)))
    if not ok: fails.append(name)


def key(bus):
    c = run(bus, SYM["kb_get"])
    return c.a


bus = Bus()
run(bus, SYM["kb_init"])
print("the CoCo's matrix, built in")
bus.down = {1: 1}                       # A: column 1, row 0
run(bus, SYM["kb_scan"])
check("A pressed: 'a'", key(bus), ord("a"))
bus.down = {}
run(bus, SYM["kb_scan"])
check("released: nothing more", key(bus), 0)

print("a driver (KeyDriver): its own matrix in the virtual CoCo layout")
drv = 0x5000                            # LDA #$02; STA kb_cur+2; CLC; RTS (B)
kc = SYM.get("kb_cur", 0x58)
c = run(bus, API["KeyDriver"], x=drv)
check("KeyDriver returns Y = kb_cur", c.y, 0x58)
qaddr = c.u
bus.m[drv:drv + 7] = bytes([0x86, 0x02, 0x97, 0x58 + 2, 0x1C, 0xFE, 0x39])
bus.m[0x58:0x60] = bytes(8)
run(bus, SYM["kb_scan"])
check("its key (column 2, row 1: J) comes as 'j'", key(bus), ord("j"))
print("a driver queueing a code of its own (U from KeyDriver)")
c = run(bus, qaddr, b=0x81)             # (a function key's code, say)
check("the code is in the buffer", key(bus), 0x81)
print("back to the built-in matrix (X = 0)")
run(bus, API["KeyDriver"], x=0)
bus.m[0x58:0x60] = bytes(8); bus.m[0x50:0x58] = bytes(8)
bus.down = {7: 1}                       # G: column 7, row 0
run(bus, SYM["kb_scan"])
check("G pressed: 'g'", key(bus), ord("g"))

print("%d checks failed" % len(fails) if fails else "all keyboard driver tests passed")
sys.exit(1 if fails else 0)
