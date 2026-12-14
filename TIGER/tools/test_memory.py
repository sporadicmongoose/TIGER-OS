#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_memory.py - exercise the Kernal's page allocator and handles.

Entry points are read from build/coco2/kernal.lst rather than hard-coded,
so the test follows the code as it moves. See kernal/memory.asm.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

KERNAL, STACK_TOP, DONE = 0x9800, 0x0400, 0xDEAD
BUILD = os.path.join(HERE, "..", "build", "coco2")
IMAGE = os.path.join(BUILD, "kernal.img")
LST = os.path.join(BUILD, "kernal.lst")


def equates(path):
    """ALLOC_MAP, HANDLE_TAB, FREE_POOL... straight from the equates file."""
    out = {}
    for line in open(path):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
        if m:
            out[m.group(1)] = int(m.group(2), 16)
    return out


SYM = {}
for line in open(LST):
    if "memory.asm):" in line:
        m = re.match(r"^([0-9A-F]{4}).*?\s(mm_[a-z_]+)\s+[a-z]", line)
        if m and m.group(2) not in SYM:
            SYM[m.group(2)] = int(m.group(1), 16)
MM = equates(os.path.join(HERE, "..", "include", "memmap.inc"))
POOL, POOL_END = MM["FREE_POOL"], MM["FREE_POOL_END"]
ALLOC_MAP, HANDLE_TAB = MM["ALLOC_MAP"], MM["HANDLE_TAB"]
POOL_PAGES = (POOL_END - POOL) // 256


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(IMAGE, "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img  # (the image starts at MM_BASE)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def call(bus, name, a=0, b=0, x=0):
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x = 0, a, b, x
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = SYM[name]
    for _ in range(2000000):
        if cpu.pc == DONE:
            return cpu
        cpu.step()
    raise SystemExit(f"{name}: did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print(f"  {label:<54} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(f"{label}: got {got!r}, want {want!r}")


def page_used(bus, page):
    return bool(bus.m[ALLOC_MAP + (page >> 3)] & (0x80 >> (page & 7)))


print(f"entry points: {len(SYM)} found; pool ${POOL:04X}-${POOL_END-1:04X} = {POOL_PAGES} pages")

print("mm_init")
bus = Bus(); call(bus, "mm_init")
check("every page outside the pool is marked in use",
      [page_used(bus, p) for p in (0x00, 0x04, (POOL >> 8) - 1, 0x80, 0x98, 0xFF)], [True] * 6)
check("every page inside the pool is marked free",
      any(page_used(bus, p) for p in range(POOL >> 8, POOL_END >> 8)), False)
cpu = call(bus, "mm_free_pages")
check("mm_free_pages counts the whole pool", (cpu.a << 8) | cpu.b, POOL_PAGES)
check("handle table cleared", all(bus.m[HANDLE_TAB + 4 * i + 2] == 0 for i in range(32)), True)

print("mm_alloc / mm_rel")
bus = Bus(); call(bus, "mm_init")
cpu = call(bus, "mm_alloc", b=4)
check("4 pages come from the start of the pool", cpu.x, POOL)
check("carry clear on success", bool(cpu.cc & 0x01), False)
check("those 4 pages are now in use",
      [page_used(bus, (POOL >> 8) + i) for i in range(5)], [True, True, True, True, False])
cpu = call(bus, "mm_free_pages")
check("free count drops by 4", (cpu.a << 8) | cpu.b, POOL_PAGES - 4)
cpu = call(bus, "mm_alloc", b=2)
check("the next block follows it", cpu.x, POOL + 4 * 256)
call(bus, "mm_rel", x=POOL, b=4)
cpu = call(bus, "mm_free_pages")
check("mm_rel gives the 4 pages back", (cpu.a << 8) | cpu.b, POOL_PAGES - 2)
cpu = call(bus, "mm_alloc", b=3)
check("a later request reuses the freed gap (first fit)", cpu.x, POOL)

print("exhaustion")
bus = Bus(); call(bus, "mm_init")
cpu = call(bus, "mm_alloc", b=POOL_PAGES)
check("the whole pool can be taken at once", (cpu.x, bool(cpu.cc & 0x01)), (POOL, False))
cpu = call(bus, "mm_alloc", b=1)
check("one more page fails with carry set", bool(cpu.cc & 0x01), True)
bus = Bus(); call(bus, "mm_init")
cpu = call(bus, "mm_alloc", b=0)
check("asking for zero pages fails", bool(cpu.cc & 0x01), True)

print("handles")
bus = Bus(); call(bus, "mm_init")
cpu = call(bus, "mm_new", b=2)
h = cpu.a
check("mm_new returns handle 0 first", (h, bool(cpu.cc & 0x01)), (0, False))
cpu = call(bus, "mm_lock", a=h)
check("mm_lock gives the block's address", cpu.x, POOL)
check("locked flag set", bool(bus.m[HANDLE_TAB + 2] & 0x40), True)
call(bus, "mm_unlock", a=h)
check("mm_unlock clears it, block still allocated",
      (bool(bus.m[HANDLE_TAB + 2] & 0x40), bool(bus.m[HANDLE_TAB + 2] & 0x80)), (False, True))
cpu = call(bus, "mm_new", b=1)
check("a second handle is distinct", cpu.a, 1)
call(bus, "mm_dispose", a=h)
check("mm_dispose frees the entry", bool(bus.m[HANDLE_TAB + 2] & 0x80), False)
cpu = call(bus, "mm_free_pages")
check("and returns its pages", (cpu.a << 8) | cpu.b, POOL_PAGES - 1)
cpu = call(bus, "mm_lock", a=h)
check("locking a disposed handle fails", bool(cpu.cc & 0x01), True)
cpu = call(bus, "mm_lock", a=99)
check("locking an out-of-range handle fails", bool(cpu.cc & 0x01), True)

print("handle exhaustion")
bus = Bus(); call(bus, "mm_init")
last = None
for i in range(32):
    cpu = call(bus, "mm_new", b=1)
    last = cpu
check("32 handles can be taken", (last.a, bool(last.cc & 0x01)), (31, False))
cpu = call(bus, "mm_new", b=1)
check("the 33rd fails with carry set", bool(cpu.cc & 0x01), True)

print()
if FAIL:
    print(f"{len(FAIL)} FAILED")
    for f in FAIL:
        print("  " + f)
    sys.exit(1)
print("all memory manager tests passed")
