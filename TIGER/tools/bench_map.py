#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""bench_map.py - cycle counts for the software MMU's building blocks
(2026-12-22): an 8K copy by a plain loop, an unrolled loop and the stack
(PULU/PSHS), and the hit paths of a direct-mapped page lookup (LMPtr) and a
one-entry fat-pointer cache (FP_LD). Cycle-exact in tools/sim6809.py; a
Color Computer runs 894,886 cycles a second, so a 60 Hz frame is 14,915."""
import os, random, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
tmp = tempfile.mkdtemp()
hexf, lst = tmp + "/b.hex", tmp + "/b.lst"
subprocess.check_call(["lwasm", "--6809", "--format=ihex", "--list=" + lst, "-o", hexf,
                       os.path.join(HERE, "bench_map.asm")])
mem = bytearray(65536)
for l in open(hexf):
    if l[0] == ":" and int(l[7:9], 16) == 0:
        n, a = int(l[1:3], 16), int(l[3:7], 16)
        for i in range(n):
            mem[a + i] = int(l[9 + 2 * i:11 + 2 * i], 16)


class Bus:
    def read(self, a): return mem[a]
    def write(self, a, v): mem[a] = v


def lab(name):
    for l in open(lst, errors="replace"):
        m = re.match(r"^([0-9A-F]{4})\s+[0-9A-F]*\s*\(.*\):\d+\s+%s(\s|$)" % name, l)
        if m:
            return int(m.group(1), 16)
    raise SystemExit("label " + name + " not found")


def run(entry, setup=None):
    cpu = CPU(Bus())
    cpu.s, cpu.dp = 0x7FFE, 1
    mem[0x7FFE], mem[0x7FFF] = 0xDE, 0xAD
    if setup:
        setup(cpu)
    cpu.pc = entry
    for _ in range(5000000):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit("no return")


FAIL = []
rnd = random.Random(1222)
src = bytes(rnd.randrange(256) for _ in range(0x2000))
print("8K copy (cycles, cycles a byte, frames at 60 Hz)")
for name in ("copy_plain", "copy_unr", "copy_stack", "copy_stack4"):
    mem[0x2000:0x4000] = src
    mem[0x4000:0x6000] = bytes(0x2000)
    c = run(lab(name))
    n = 8192 - 8192 % 7 if "stack" in name else 8192     # whole 7-byte blocks
    ok = bytes(mem[0x6000 - n:0x6000]) == src[0x2000 - n:0x2000]
    if "stack" in name:                                  # (the last block overran the
        ok = bytes(mem[0x6000 - n + 7:0x6000]) == src[0x2000 - n + 7:0x2000]   # source's end)
    print(f"  {name:12} {c.cycles:7}  {c.cycles / 8192:5.2f}  {c.cycles / 14915:4.1f}  {'ok' if ok else 'WRONG'}")
    if not ok:
        FAIL.append(name)


def setup_lm(cpu):
    mem[0x0100], mem[0x0101], mem[0x0102] = 0x01, 0x13, 0x45
    e = 0x0600 + 16
    mem[e:e + 5] = bytes([0x01, 0x10, 0x00, 0x30, 0x00])


def setup_fp(cpu):
    mem[0x0110:0x0118] = bytes([0x01, 0x13, 0x45, 0x01, 0x10, 0x00, 0x30, 0x00])
    mem[0x3345] = 0x77


print("lookup hit paths")
c = run(lab("lmptr"), setup_lm)
print(f"  LMPtr (direct mapped, 4 x 2K frames): {c.cycles} cycles")
if (c.x, c.d) != (0x3345, 2048 - 0x345):
    FAIL.append("lmptr")
c = run(lab("fp_ld"), setup_fp)
print(f"  FP_LD (one-entry cache, loads the byte): {c.cycles} cycles")
if c.a != 0x77:
    FAIL.append("fp_ld")
if FAIL:
    sys.exit("FAILED: " + ", ".join(FAIL))
