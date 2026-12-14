#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_module.py - the OS-9-style module header reader (kernal/module.asm).

Builds modules by hand and checks md_valid accepts sound ones and turns
away the rest. Header layout and constants: include/module.inc, which
follows NitrOS-9's os9.d.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

KERNAL, STACK_TOP, DONE, AT = 0x9800, 0x0400, 0xDEAD, 0x4000
BUILD = os.path.join(HERE, "..", "build", "coco2")

SYM = {}
for line in open(os.path.join(BUILD, "kernal.lst")):
    for src, pre in (("module.asm):", "md_"), ("memory.asm):", "mm_")):
        if src in line:
            m = re.match(r"^([0-9A-F]{4}).*?\s(" + pre + r"[a-z_]+)\s+[a-z]", line)
            if m and m.group(2) not in SYM:
                SYM[m.group(2)] = int(m.group(1), 16)

MM = {}
for line in open(os.path.join(HERE, "..", "include", "memmap.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m:
        MM[m.group(1)] = int(m.group(2), 16)
POOL = MM["FREE_POOL"]

MT_PRGRM, MT_DRIVR, ML_6809 = 0x10, 0xE0, 0x01


def module(size=0x40, name=0x20, mtype=MT_PRGRM | ML_6809, revs=0,
           exec_off=0x0D, mem=0x80, sync=0x87CD, break_parity=False):
    """A module whose header is correct unless asked otherwise."""
    h = bytearray(15)
    h[0], h[1] = sync >> 8, sync & 0xFF
    h[2], h[3] = size >> 8, size & 0xFF
    h[4], h[5] = name >> 8, name & 0xFF
    h[6], h[7] = mtype, revs
    p = 0
    for b in h[0:8]:
        p ^= b
    h[8] = (~p) & 0xFF                      # nine header bytes EOR to $FF
    if break_parity:
        h[8] ^= 0x01
    h[9], h[10] = exec_off >> 8, exec_off & 0xFF
    h[11], h[12] = mem >> 8, mem & 0xFF
    return bytes(h) + bytes(size - len(h))


class Bus:
    def __init__(self, mod):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img  # (the image starts at MM_BASE)
        self.m[AT:AT + len(mod)] = mod

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def call(mod, name, a=0, x=AT):
    bus = Bus(mod)
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.x = 0, a, x
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = SYM[name]
    for _ in range(100000):
        if cpu.pc == DONE:
            return cpu
        cpu.step()
    raise SystemExit(f"{name}: did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print(f"  {label:<52} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(f"{label}: got {got!r}, want {want!r}")


print(f"entry points: {sorted(SYM)}")

print("md_valid")
cpu = call(module(), "md_valid")
check("a sound program module is accepted", bool(cpu.cc & 0x01), False)
check("D returns the module size", (cpu.a << 8) | cpu.b, 0x40)
check("Y returns the entry as an absolute address", cpu.y, AT + 0x0D)

cpu = call(module(sync=0x1234), "md_valid")
check("a wrong sync marker is refused", bool(cpu.cc & 0x01), True)
cpu = call(module(break_parity=True), "md_valid")
check("a bad header parity is refused", bool(cpu.cc & 0x01), True)

cpu = call(module(size=0x1000, exec_off=0x0123), "md_valid")
check("a larger module reports its own size", (cpu.a << 8) | cpu.b, 0x1000)
check("and its own entry offset", cpu.y, AT + 0x0123)

cpu = call(module(mtype=MT_DRIVR | ML_6809), "md_valid")
check("a driver module is just as valid", bool(cpu.cc & 0x01), False)

print("md_is_type")
cpu = call(module(mtype=MT_PRGRM | ML_6809), "md_is_type", a=MT_PRGRM)
check("a program module matches MT_PRGRM", bool(cpu.cc & 0x01), False)
cpu = call(module(mtype=MT_DRIVR | ML_6809), "md_is_type", a=MT_PRGRM)
check("a driver does not match MT_PRGRM", bool(cpu.cc & 0x01), True)
cpu = call(module(mtype=MT_DRIVR | ML_6809), "md_is_type", a=MT_DRIVR)
check("a driver matches MT_DRIVR", bool(cpu.cc & 0x01), False)
cpu = call(module(mtype=MT_PRGRM), "md_is_type", a=MT_PRGRM | ML_6809)
check("the language nibble is ignored", bool(cpu.cc & 0x01), False)

print("md_place")


class Live(Bus):
    """A machine that keeps its state between calls."""
    def run(self, name, a=0, b=0, x=AT):
        cpu = CPU(self)
        cpu.dp, cpu.a, cpu.b, cpu.x = 0, a, b, x
        cpu.s = STACK_TOP - 2
        self.m[cpu.s], self.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
        cpu.pc = SYM[name]
        for _ in range(2000000):
            if cpu.pc == DONE:
                return cpu
            cpu.step()
        raise SystemExit(f"{name}: did not return")


def fresh(mod, at=AT):
    bus = Live(b"")
    bus.m[at:at + len(mod)] = mod
    bus.run("mm_init")
    return bus


mod = module(size=0x240, exec_off=0x0D)     # 576 bytes: three pages
bus = fresh(mod)
cpu = bus.run("md_place", x=AT)
check("a module is placed with carry clear", bool(cpu.cc & 0x01), False)
check("it lands at the start of the pool", cpu.x, POOL)
check("its handle comes back in A", cpu.a, 0)
check("the entry is the base plus its offset", cpu.y, POOL + 0x0D)
check("the bytes really were copied", bytes(bus.m[POOL:POOL + 2]), b"\x87\xcd")
cpu = bus.run("mm_free_pages")
check("three pages were taken", (cpu.a << 8) | cpu.b, ((MM["FREE_POOL_END"] - POOL) // 256) - 3)

cpu = bus.run("md_place", x=AT)
check("a second copy lands after the first", cpu.x, POOL + 3 * 256)
check("and gets its own handle", cpu.a, 1)

bus = fresh(module(sync=0x1234))
cpu = bus.run("md_place", x=AT)
check("a bad header is refused", bool(cpu.cc & 0x01), True)
cpu = bus.run("mm_free_pages")
check("and nothing was allocated", (cpu.a << 8) | cpu.b, (MM["FREE_POOL_END"] - POOL) // 256)

bus = fresh(module(size=0x240))
bus.run("mm_alloc", b=(MM["FREE_POOL_END"] - POOL) // 256)      # take it all
cpu = bus.run("md_place", x=AT)
check("with the pool full, placing fails", bool(cpu.cc & 0x01), True)

print()
if FAIL:
    print(f"{len(FAIL)} FAILED")
    for f in FAIL:
        print("  " + f)
    sys.exit(1)
print("all module header tests passed")
