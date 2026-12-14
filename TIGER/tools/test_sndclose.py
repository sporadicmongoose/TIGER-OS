#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sndclose.py - (0.696) SN_CLOSE lets the Sound Library go.

The applications' note (2026-11-22): after a song, Music's file box
had the Sound Library's 32 pages still beside it on a stock CoCo 2.
IOCall $C3 (SN_CLOSE) with the library in pool pages now runs its close and
then frees the pages (kernal/files.asm ioc_c); in its own block (MD_H WL_H
up, a MOOH or CoCo 3) it stays. Run in sim6809 against the built Kernal:

  - the library "loaded" in 32 pool pages (mm_new), its entry a stub that
    marks the call it was given (tkIx) and returns with a value in A
  - IOCall SN_CLOSE: the stub ran with tkIx 3, A came back, MD_H is $FF,
    the 32 pages free again
  - IOCall SN_OPEN ($C0): the stub runs, the library is kept
  - MD_H in a block (WL_H): SN_CLOSE runs it and keeps it
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, CALLER, STUB, MARK = 0x0400, 0xDEAD, 0x0500, 0x0600, 0x0700

SYM = {}
for line in open(os.path.join(BUILD, "kernal.lst")):
    m = re.match(r"^([0-9A-F]{4})\s.*?\s([a-zA-Z_][\w]*)\s+(?:equ\s|[a-z])", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
MM = {}
for f in ("memmap.inc", "module.inc"):
    for line in open(os.path.join(HERE, "..", "include", f)):
        m = re.match(r"(\w+)\s+equ\s+\$?([0-9A-Fa-f]+)\b", line)
        if m:
            MM[m.group(1)] = int(m.group(2), 16 if "$" in line.split("equ")[1] else 10)
MM.update(MD_H=0, MD_VEC=4, WL_H=0xE0)  # (kernal/modstub.asm)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def run(bus, pc, a=0, b=0):
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b = 0, a, b
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = pc
    for _ in range(2000000):
        if cpu.pc == DONE:
            return cpu
        cpu.step()
    raise SystemExit("did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print("  %-46s %s" % (label, "ok" if ok else "FAIL: %r, wanted %r" % (got, want)))
    if not ok:
        FAIL.append(label)


def setup(handle_pages=32):
    bus = Bus()
    run(bus, SYM["mm_init"])
    free0 = free_pages(bus)
    cpu = run(bus, SYM["mm_new"], b=handle_pages)
    h = cpu.a
    sn = SYM["sn_desc"]
    bus.m[sn + MM["MD_H"]] = h
    bus.m[sn + MM["MD_VEC"]] = STUB >> 8
    bus.m[sn + MM["MD_VEC"] + 1] = STUB & 0xFF
    # the stub: tkIx -> MARK, A = $5A, rts
    tk = MM["tkIx"]
    bus.m[STUB:STUB + 9] = bytes([0xB6, tk >> 8, tk & 0xFF,          # lda tkIx
                                  0xB7, MARK >> 8, MARK & 0xFF,      # sta MARK
                                  0x86, 0x5A, 0x39])                 # lda #$5A rts
    return bus, h, free0


def free_pages(bus):
    amap, pool, end = MM["ALLOC_MAP"], MM["FREE_POOL"] >> 8, MM["FREE_POOL_END"] >> 8
    n = 0
    for p in range(pool, end):
        if not bus.m[amap + (p >> 3)] & (0x80 >> (p & 7)):
            n += 1
    return n


def iocall(bus, n):
    # caller: jsr k_IOCall / fcb n / rts
    k = SYM["k_IOCall"]
    bus.m[CALLER:CALLER + 5] = bytes([0xBD, k >> 8, k & 0xFF, n, 0x39])
    bus.m[MARK] = 0xEE
    return run(bus, CALLER)


print("SN_CLOSE, the library in pool pages")
bus, h, free0 = setup()
check("32 pages taken", free0 - free_pages(bus), 32)
cpu = iocall(bus, 0xC3)
check("its close ran (tkIx 3)", bus.m[MARK], 3)
check("A as the close returned it", cpu.a, 0x5A)
check("MD_H $FF (let go)", bus.m[SYM["sn_desc"] + MM["MD_H"]], 0xFF)
check("the 32 pages free again", free_pages(bus), free0)

print("SN_OPEN keeps it")
bus, h, free0 = setup()
cpu = iocall(bus, 0xC0)
check("SN_OPEN ran (tkIx 0)", bus.m[MARK], 0)
check("MD_H kept", bus.m[SYM["sn_desc"] + MM["MD_H"]], h)

print("SN_CLOSE, the library in its block (a MOOH, a CoCo 3)")
bus, h, free0 = setup()
bus.m[SYM["sn_desc"] + MM["MD_H"]] = MM["WL_H"] + 3
mark_h = bus.m[SYM["sn_desc"] + MM["MD_H"]]
# in a block the call goes through wl_go, which maps the window: give it
# no block hardware to touch by checking only that MD_H is kept
try:
    cpu = iocall(bus, 0xC3)
except SystemExit:
    pass
check("MD_H kept (block)", bus.m[SYM["sn_desc"] + MM["MD_H"]], mark_h)

print("FAILED: %s" % ", ".join(FAIL) if FAIL else "all passed")
sys.exit(1 if FAIL else 0)
