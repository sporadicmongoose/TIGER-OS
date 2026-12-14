#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tbsim.py - run TigerBASIC's number routines (apps/tbfloat.asm and
apps/tbmath.asm) in tools/sim6809.py, for the tests: a wrapper with a jump
table is assembled with lwasm; pack() and unpack() are the 5-byte format."""
import os
import subprocess
import sys
import tempfile
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

ORG, DONE = 0x4000, 0xDEAD


class Sim:
    def __init__(self, names, includes):
        src = ["                org     $4000"]
        src += [f"                lbra    {n if '_' in n else 'fp_' + n}" for n in names]
        src += [f'                include "{i}"' for i in includes]
        d = tempfile.mkdtemp()
        asm, out = os.path.join(d, "t.asm"), os.path.join(d, "t.bin")
        open(asm, "w").write("\n".join(src) + "\n")
        subprocess.run([os.environ.get("LWASM", "lwasm"), "--6809", "-I",
                        os.path.join(HERE, "..", "apps"), "--format=raw", "-o", out, asm],
                       check=True)
        self.img = open(out, "rb").read()
        self.m = bytearray(65536)
        self.m[ORG:ORG + len(self.img)] = self.img
        self.entry = {n: ORG + 3 * i for i, n in enumerate(names)}
        self.cycles = {}

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v

    def run(self, name, a=0, b=0, x=0, y=0, u=0x5A5A, keep_u=True):
        cpu = CPU(self)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.cc = 0, a, b, x, y, u, 0
        cpu.s = 0x0F00 - 2
        self.m[cpu.s], self.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
        cpu.pc = self.entry[name]
        c0 = cpu.cycles
        for _ in range(5000000):
            if cpu.pc == DONE:
                self.cycles.setdefault(name, []).append(cpu.cycles - c0)
                if keep_u and cpu.u != u:
                    raise SystemExit(f"fp_{name}: changed U (the runtime's)")
                return cpu
            cpu.step()
        raise SystemExit(f"fp_{name}: did not return")


def pack(x):
    x = F(x)
    if x == 0:
        return bytes(5)
    s = x < 0
    x = abs(x)
    e = 0
    while x >= 1:
        x /= 2
        e += 1
    while x < F(1, 2):
        x *= 2
        e -= 1
    m = round(x * 2 ** 32)
    if m == 2 ** 32:
        m //= 2
        e += 1
    if not -127 <= e <= 127:
        return None
    mb = m.to_bytes(4, "big")
    return bytes([e + 128, (mb[0] & 0x7F) | (0x80 if s else 0)]) + mb[1:]


def unpack(b):
    if b[0] == 0:
        return F(0)
    m = int.from_bytes(bytes([b[1] | 0x80]) + b[2:5], "big")
    v = F(m, 2 ** 32) * F(2) ** (b[0] - 128)
    return -v if b[1] & 0x80 else v


def ulp(v):
    if v == 0:
        return F(0)
    return F(2) ** (pack(v)[0] - 128 - 32)
