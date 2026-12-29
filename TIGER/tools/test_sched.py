#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sched.py - the Scheduler module (drivers/sched.asm, 0.733) over the
built Kernal: started as dv_start starts it, then tasks spawned through
TIGER's jump table (Sched) and run by the main loop's pass (sc_lpv), as the
main loop runs them. Checks Spawn, Yield, Sleep, Exit, returning from the
entry, List, Kill, and that the program's r0-r15 come back unchanged."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, TICKS = 0x0400, 0xFF1D, 0x40
MOD_BASE = 0x7000

syms = {}
for line in open(os.path.join(BUILD, "scsyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)
for line in open(os.path.join(BUILD, "kernal.lst"), errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) .*\)\:\d+\s+mm_init\s", line)
    if m:
        syms["mm_init"] = int(m.group(1), 16)
for line in open(os.path.join(BUILD, "tigerjt.inc")):
    if line.startswith("Sched "):
        syms["Sched"] = int(line.split("$")[-1], 16)

fails = []


def check(name, ok, detail=""):
    print("  %-52s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.cpu = CPU(self)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v & 0xFF

    def w16(self, a):
        return (self.m[a] << 8) | self.m[a + 1]

    def call(self, pc, a=0, b=0, x=0, y=0, steps=200000):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.a, c.b, c.x, c.y, c.pc = a, b, x, y, pc
        c.cc = 0x50                             # (interrupts masked, as tests run)
        for _ in range(steps):
            if c.pc == DONE:
                return c
            c.step()
        raise RuntimeError("did not return from $%04X" % pc)

    def pass_(self):
        """one pass of the main loop over the tasks"""
        return self.call(self.w16(syms["sc_lpv"]))


def asm(bus, at, code):
    bus.m[at:at + len(code)] = bytes(code)


def main():
    bus = Bus()
    mod = open(os.path.join(BUILD, "sched.mod"), "rb").read()
    bus.m[MOD_BASE:MOD_BASE + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    start = MOD_BASE + ((mod[exp] << 8) | mod[exp + 1])
    bus.call(syms["mm_init"])                   # (the pool, as at start-up)
    before = bus.w16(syms["sc_vec"])
    bus.call(start)
    check("start sets sc_vec and sc_lpv",
          bus.w16(syms["sc_vec"]) != before and MOD_BASE <= bus.w16(syms["sc_lpv"]) < MOD_BASE + len(mod))
    S = syms["Sched"]
    hi, lo = S >> 8, S & 0xFF
    # task A ($3000): inc $3100; r0 := $AAAA; Yield; again
    asm(bus, 0x3000, [0x7C, 0x31, 0x00, 0xCC, 0xAA, 0xAA, 0xDD, 0x00,
                      0x86, 0x01, 0xBD, hi, lo, 0x20, 0xF1])
    # task B ($3020): Sleep 5; inc $3101; again
    asm(bus, 0x3020, [0x86, 0x03, 0xC6, 0x05, 0xBD, hi, lo, 0x7C, 0x31, 0x01, 0x20, 0xF4])
    # task C ($3040): inc $3102; return (its end)
    asm(bus, 0x3040, [0x7C, 0x31, 0x02, 0x39])
    asm(bus, 0x3080, b"A\0B\0C\0")
    c = bus.call(S, a=0, b=2, x=0x3000, y=0x3080)
    check("Spawn A: task 0", not (c.cc & 1) and c.b == 0, (c.cc, c.b))
    c = bus.call(S, a=0, b=1, x=0x3020, y=0x3082)
    check("Spawn B: task 1", not (c.cc & 1) and c.b == 1, (c.cc, c.b))
    c = bus.call(S, a=0, b=0, x=0x3040, y=0x3084)
    check("Spawn C: task 2", not (c.cc & 1) and c.b == 2, (c.cc, c.b))
    c = bus.call(S, a=4)
    tab, n, size = c.x, c.b, c.a
    check("List: 4 entries of 13", n == 4 and size == 13, (n, size))
    check("List: levels and names", [bus.m[tab + 1 + i * size] for i in range(3)] == [2, 1, 0]
          and bus.w16(tab + 2 + size) == 0x3082)
    bus.m[0:32] = bytes(range(32))
    bus.m[TICKS], bus.m[TICKS + 1] = 0, 100
    bus.pass_()
    check("pass 1: A ran once", bus.m[0x3100] == 1, bus.m[0x3100])
    check("pass 1: C ran and ended", bus.m[0x3102] == 1 and bus.m[tab + 2 * size] == 0, bus.m[tab + 2 * size])
    check("pass 1: B asleep", bus.m[0x3101] == 0 and bus.m[tab + size] == 2, bus.m[tab + size])
    check("the program's r0-r15 kept", bytes(bus.m[0:32]) == bytes(range(32)), bytes(bus.m[0:4]).hex())
    bus.pass_()
    check("pass 2: A again, B still asleep", bus.m[0x3100] == 2 and bus.m[0x3101] == 0)
    bus.m[TICKS + 1] = 105
    bus.pass_()
    check("pass 3 (5 ticks on): B woke and ran", bus.m[0x3101] == 1 and bus.m[0x3100] == 3,
          (bus.m[0x3101], bus.m[0x3100]))
    c = bus.call(S, a=5, b=0)
    bus.pass_()
    check("Kill A: it runs no more", bus.m[0x3100] == 3 and bus.m[tab] == 0, bus.m[0x3100])
    used = [h for h in range(32) if bus.m[0x8522 + h * 4] & 0x80]
    check("a page a task, given back when it ends: 1 left (B)", len(used) == 1, used)
    # (2026-12-28) tasks of a program in banks: a stand-in for the far calls'
    # "back" (six bytes before their first routine), which counts and keeps B
    CTX, CUR, WT, CNT, PT = 0x8ECD, 0x91FB, 0x9188, 0x8ED4, 0x9028
    asm(bus, 0x3200, [0xF7, CUR >> 8, CUR & 0xFF, 0x7C, 0x31, 0x10, 0x39])
    bus.m[syms["fc_desc"]] = 1
    bus.m[syms["fc_desc"] + 4:syms["fc_desc"] + 6] = bytes([0x32, 0x06])
    # task D: who runs to $3111, the segment to $3112; segment 5; Yield; again
    asm(bus, 0x3060, [0xB6, CTX >> 8, CTX & 0xFF, 0xB7, 0x31, 0x11, 0xB6, CUR >> 8, CUR & 0xFF, 0xB7, 0x31, 0x12,
                      0x86, 5, 0xB7, CUR >> 8, CUR & 0xFF, 0x86, 1, 0xBD, hi, lo, 0x20, 0xE8])
    bus.m[CTX], bus.m[CUR], bus.m[0x3110] = 0x80, 7, 0
    bus.call(S, a=0, b=2, x=0x3060, y=0x3080)
    bus.pass_()
    check("a new task: its own bit, no segment", (bus.m[0x3111], bus.m[0x3112]) == (0x40, 0xFF),
          (bus.m[0x3111], bus.m[0x3112]))
    check("the program's bit and segment back", (bus.m[CTX], bus.m[CUR], bus.m[0x3110]) == (0x80, 7, 2),
          (bus.m[CTX], bus.m[CUR], bus.m[0x3110]))
    bus.pass_()
    check("the task's segment there again", bus.m[0x3112] == 5, bus.m[0x3112])
    bus.m[WT:WT + 32] = bytes([0x85, 0xC1, 0x86, 0x42, 0x87, 0x82]) + bytes(26)
    bus.m[CNT:CNT + 4] = bytes([0, 1, 2, 0])
    for i in (5, 6, 7):
        bus.m[PT + 2 * i] = 0xC8
    bus.call(S, a=5, b=0)
    check("Kill: it waits nowhere, no gap in the list", bytes(bus.m[WT:WT + 5]) == bytes([0x85, 0x81, 0x87, 0x82, 0]),
          bytes(bus.m[WT:WT + 6]).hex())
    check("Kill: its home given up, its page free to move",
          bytes(bus.m[CNT:CNT + 4]) == bytes([0, 1, 1, 0]) and [bus.m[PT + 2 * i] for i in (5, 6, 7)] == [0xC8, 0xC0, 0xC8])
    bus.m[syms["fc_desc"]] = 0xFF
    c = bus.call(S, a=1)
    check("Yield from the program: returns", not (c.cc & 1))
    c = bus.call(S, a=9)
    check("an unknown function: carry set", c.cc & 1)
    for i in range(4):
        bus.call(S, a=0, b=2, x=0x3040, y=0x3084)
    c = bus.call(S, a=0, b=2, x=0x3040, y=0x3084)
    check("Spawn with no free slot: carry set", c.cc & 1)
    print("test_sched: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
