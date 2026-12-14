#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sim6809.py - check the simulator against hand-worked 6809 results.

Each case is assembled with lwasm at $1000, run until it reaches the
final SWI-free "bra *" loop, and its registers/memory compared.
"""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sim6809 import CPU                     # noqa: E402

LWASM = os.environ.get("LWASM", "lwasm")


class Bus:
    def __init__(self):
        self.m = bytearray(65536)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def run(src, steps=5000):
    with tempfile.TemporaryDirectory() as d:
        asm = os.path.join(d, "t.asm")
        out = os.path.join(d, "t.bin")
        open(asm, "w").write("        org $1000\n" + src + "\ndone    bra done\n")
        r = subprocess.run([LWASM, "--6809", "--format=raw", "-o", out, asm],
                           capture_output=True, text=True)
        if r.returncode:
            raise SystemExit(r.stdout + r.stderr)
        code = open(out, "rb").read()
    bus = Bus()
    bus.m[0x1000:0x1000 + len(code)] = code
    cpu = CPU(bus)
    cpu.pc, cpu.s, cpu.u = 0x1000, 0x8000, 0x7000
    for _ in range(steps):
        before = cpu.pc
        cpu.step()
        if cpu.pc == before:       # reached "bra done"
            break
    return cpu, bus


CASES = [
    ("8-bit add with carry and half carry",
     "  lda #$8F\n  adda #$81\n  tfr cc,b",
     lambda c, m: c.a == 0x10 and (c.b & 0x23) == 0x23),   # H, V, C set
    ("subtract and compare flags",
     "  lda #$10\n  suba #$20\n  tfr cc,b",
     lambda c, m: c.a == 0xF0 and (c.b & 0x0F) == 0x09),   # N and C
    ("16-bit ADDD / SUBD / CMPD",
     "  ldd #$1234\n  addd #$0FFF\n  subd #$0233\n  cmpd #$2000",
     lambda c, m: c.d == 0x2000 and (c.cc & 0x04)),
    ("MUL",
     "  lda #200\n  ldb #200\n  mul",
     lambda c, m: c.d == 40000),
    ("PSHS / PULS order",
     "  lda #1\n  ldb #2\n  ldx #$3344\n  pshs a,b,x\n  clra\n  clrb\n"
     "  ldx #0\n  puls b,a,x",
     lambda c, m: c.a == 1 and c.b == 2 and c.x == 0x3344 and c.s == 0x8000),
    ("indexed modes: auto-increment, offset, accumulator, indirect",
     "  ldx #tab\n  lda ,x+\n  ldb 2,x\n  ldy #tab\n  ldu ptr,pcr\n"
     "  ldx [ptr2,pcr]\n  bra go\ntab fcb 5,6,7,8\nptr fdb $BEEF\n"
     "ptr2 fdb tab\ngo  ldb #2\n  lda b,y",
     lambda c, m: c.a == 7 and c.b == 2 and c.u == 0xBEEF and c.x == 0x0506),
    ("LEAX, ABX, SEX",
     "  ldx #$1000\n  leax -1,x\n  ldb #$10\n  abx\n  ldb #$F0\n  sex",
     lambda c, m: c.x == 0x100F and c.d == 0xFFF0),
    ("BSR / RTS and long branch",
     "  lda #0\n  bsr sub\n  lbra over\n  nop\nsub inca\n  rts\nover inca",
     lambda c, m: c.a == 2),
    ("shifts and rotates",
     "  lda #$81\n  lsra\n  rora\n  ldb #$81\n  aslb\n  rolb",
     lambda c, m: c.a == 0xA0 and c.b == 0x05),
    ("EXG / TFR",
     "  lda #$11\n  ldb #$22\n  exg a,b\n  ldx #$5566\n  tfr x,y",
     lambda c, m: c.a == 0x22 and c.b == 0x11 and c.y == 0x5566),
    ("STD / direct page",
     "  lda #$20\n  tfr a,dp\n  ldd #$ABCD\n  std <$10",
     lambda c, m: m.m[0x2010] == 0xAB and m.m[0x2011] == 0xCD),
    ("DEC loop and conditional branches",
     "  ldb #5\n  clra\nlp adda #3\n  decb\n  bne lp",
     lambda c, m: c.a == 15 and c.b == 0),
    ("signed compare BLT/BGE",
     "  lda #$FE\n  cmpa #2\n  blt neg\n  ldb #1\n  bra out\nneg ldb #2\nout nop",
     lambda c, m: c.b == 2),
]


def main():
    fails = 0
    for name, src, check in CASES:
        cpu, bus = run(src)
        ok = bool(check(cpu, bus))
        fails += not ok
        print("%-58s %s" % (name, "ok" if ok else
              "FAIL a=%02X b=%02X x=%04X y=%04X u=%04X s=%04X cc=%02X"
              % (cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.s, cpu.cc)))
    print("%d of %d passed" % (len(CASES) - fails, len(CASES)))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
