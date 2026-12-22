#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sleep.py - Sleep's table (kernal/getstr.asm): every sleeper wakes
once, after its frames, also one that sleeps again from its own routine, and
an empty table is not walked."""
import os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
B = os.path.join(HERE, "..", "build", "coco2")
SYM = {}
for line in open(B + "/kernal.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m:
        SYM.setdefault(m.group(2), int(m.group(1), 16))
img = open(B + "/kernal.img", "rb").read()
M = bytearray(65536)
M[0x9500:0x9500 + len(img)] = img
DONE, FAIL = 0xDEAD, []
WAKE = 0x3000                           # routine i: WAKE + 16 i


class Bus:
    def read(self, a): return M[a]
    def write(self, a, v): M[a] = v


def run(name, woke=None):
    cpu = CPU(Bus())
    cpu.dp, cpu.cc, cpu.s = 0, 0, 0x0F00
    M[0x0F00], M[0x0F01] = DONE >> 8, DONE & 0xFF
    cpu.pc = SYM[name]
    for n in range(20000):
        if cpu.pc == DONE:
            return n
        if WAKE <= cpu.pc < WAKE + 0x100 and woke is not None:
            woke.append((cpu.pc - WAKE) // 16)
            cpu.pc = M[cpu.s] << 8 | M[cpu.s + 1]
            cpu.s += 2
            continue
        cpu.step()
    raise SystemExit(f"{name}: did not return")


def sleep(routine, frames):
    """Sleep as a program calls it: the routine's address is Sleep's return"""
    cpu = CPU(Bus())
    cpu.dp, cpu.cc, cpu.s = 0, 0, 0x0EFE
    M[0x0EFE], M[0x0EFF] = routine >> 8, routine & 0xFF
    M[0x0F00], M[0x0F01] = DONE >> 8, DONE & 0xFF
    r0 = 0x00                          # (include/geosregs.inc)
    M[r0], M[r0 + 1] = frames >> 8, frames & 0xFF
    cpu.pc = SYM["k_Sleep"]
    for _ in range(1000):
        if cpu.pc == DONE:
            return
        cpu.step()
    raise SystemExit("Sleep did not return")


def check(label, ok, info=""):
    if not ok:
        FAIL.append(f"{label} {info}")


run("hi_init")
empty = run("sl_run")
check("nobody asleep: the table is not walked", empty < 6, f"{empty} steps")
rng = random.Random(1)
left = {}                               # routine -> frames to go
for step in range(3000):
    free = [i for i in range(8) if i not in left]
    if free and rng.random() < 0.15:
        i, n = rng.choice(free), rng.randrange(1, 40)
        sleep(WAKE + 16 * i, n)
        left[i] = n
    run("sl_tick")
    left = {i: max(0, n - 1) for i, n in left.items()}
    woke = []
    run("sl_run", woke=woke)
    due = sorted(i for i, n in left.items() if n == 0)
    check("each wakes when due, once", sorted(woke) == due, f"step {step}: {woke} / {due}")
    for i in due:
        del left[i]
    if FAIL:
        break
print("test_sleep:", "FAIL " + FAIL[0] if FAIL else "ok")
sys.exit(1 if FAIL else 0)
