#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_syspiece.py - SysPiece (kernal/k2.asm, docs/kernal-parts.md) on the
simulated 6809: pieces of the system's own behind the Kernal's, in two blocks
of extended RAM. Registers through and back, pieces that call each other and
the Kernal's in any order, a piece that isn't there, a system with none."""
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(os.path.join(HERE, ".."))
import test_files as T                                  # noqa: E402

B = "build/coco2/"
SRC = """
                org     0
                lbra    regs
                lbra    chain
regs            leax    1,x
                leay    2,y
                leau    3,u
                addd    #$1234
                orcc    #1
                rts
; X = a script: a piece and a routine each time, $FF the end; each step is
; written down at Y going in and coming out. Piece 2 is asked for a checksum
chain           lda     #NUM
                sta     ,y+
                lda     ,x+
                cmpa    #$FF
                beq     c_out
                cmpa    #2
                beq     c_crc
                ldb     #1
                jsr     SysPiece
                bra     c_out
c_crc           pshs    x,y
                ldd     #$8000
                std     <0
                ldd     #16
                std     <2
                jsr     CRC
                puls    x,y
                ldb     #1
                lda     #NUM
                lbra    chain
c_out           lda     #NUM+$80
                sta     ,y+
                rts
"""
fails = 0


def check(name, ok, detail=""):
    global fails
    print("  %-56s %s" % (name, "ok" if ok else "FAIL  %s" % (detail,)))
    fails += not ok


t = tempfile.mkdtemp(prefix="syspiece")
raws = []
for n in (3, 4, 5):
    f = "%s/p%d" % (t, n)
    open(f + ".asm", "w").write("NUM equ %d\nSysPiece equ %d\nCRC equ %d\n" % (n, T.JT["SysPiece"], T.JT["CRC"]) + SRC)
    subprocess.run(["lwasm", "--raw", "--list=" + f + ".lst", "-o", f + ".raw", f + ".asm"], check=True)
    raws.append(f + ".raw")
tool = [sys.executable, "tools/syspiece.py", "3"]
subprocess.run(tool + raws + [t + "/all"], check=True, stdout=subprocess.DEVNULL)
ALL = open(B + "kpart2.bin", "rb").read() + open(t + "/all", "rb").read()
check("six pieces, each with its mark", len(ALL) == 6 * 2048 and all(ALL[i * 2048 + 2046:i * 2048 + 2048] == bytes((75, i)) for i in range(6)))
shutil.copy(t + "/all", t + "/syspcs.bin")                # (as SYSPIECES would: the file "System Pieces")
r = subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", t, "-I", "include", "-I", B[:-1], "-DTARGET=0", "-DSYSP", "--raw", "-o", t + "/sys.raw", "apps/kpart2.asm"],
                   capture_output=True, text=True)
check("\"System Pieces\" assembled, and under 8K", r.returncode == 0 and os.path.getsize(t + "/sys.raw") <= 8192, r.stderr[:200])
for name, src in (("a variable", "x fcb 0\n sta x\n"), ("JSR by a pointer", " jsr [$8000]\n"), ("too long", " zmb 2045\n")):
    open(t + "/bad.asm", "w").write(" org 0\n lbra s\ns rts\n" + src)
    subprocess.run(["lwasm", "--raw", "--list=" + t + "/bad.lst", "-o", t + "/bad.raw", t + "/bad.asm"], check=True)
    r = subprocess.run(tool + [t + "/bad.raw", t + "/no"], capture_output=True)
    check("the build stops: " + name, r.returncode != 0 and not os.path.exists(t + "/no"))

S = dict((m[1], int(m[2], 16)) for m in re.finditer(r"^(\w+) +equ +\$(\w+)", open(B + "k2syms.inc").read(), re.M))
WIN, REG = 0x2000, None
hw = open("include/hw.inc").read()
seg = int(re.search(r"^WIN_SEG +equ +(\d+)", hw, re.M)[1])
REG = int(re.search(r"^MOOH_TR0 +equ +\$(\w+)", hw, re.M)[1], 16) + seg
WIN = seg * 0x2000


class Bus(T.Bus):
    """with extended RAM: the window's register shows a block"""
    def __init__(self, count=6):
        super().__init__(parts=False)
        self.own, self.cur = 0x39, 0x39
        self.blocks = {0x25: bytearray(ALL[:8192]), 0x24: bytearray((ALL[8192:] + bytes(8192))[:8192])}
        self.fetched = 0
        self.m[0x84A0] = self.own
        for k, v, n in (("k2_src", 2, 1), ("k2_adr", WIN, 2), ("k2_ad2", WIN, 2), ("k2_blk", 0x25, 1), ("k2_n", count, 1)):
            self.m[S[k]:S[k] + n] = v.to_bytes(n, "big")

    def read(self, a):
        if self.cur != self.own and WIN <= a < WIN + 0x2000:
            return self.blocks[self.cur][a - WIN]
        return super().read(a)

    def write(self, a, v):
        if a == REG:
            self.fetched += v != self.own
            self.cur = v
            return
        if self.cur != self.own and WIN <= a < WIN + 0x2000:
            raise RuntimeError("a write into the pieces' block")
        super().write(a, v)


def go(bus, a, b, x, y, u):
    cpu = T.CPU(bus)
    bus.cpu = cpu
    cpu.halt_check = lambda: False
    cpu.dp, cpu.cc, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u = 0, 0x50, a, b, x, y, u
    cpu.s = T.STACK_TOP - 4
    bus.m[cpu.s:cpu.s + 2] = T.DONE.to_bytes(2, "big")
    cpu.pc = T.JT["SysPiece"]
    for _ in range(3000000):
        if cpu.pc == T.DONE:
            check_s = cpu.s == T.STACK_TOP - 2
            return cpu, check_s
        cpu.step()
    raise RuntimeError("SysPiece did not return")


bus = Bus()
for n in (3, 4, 5):
    c, ok = go(bus, n, 0, 0x1111, 0x2222, 0x3333)
    want = ((n << 8) + 0x1234, 0x1112, 0x2224, 0x3336, 1)
    got = (c.a << 8 | c.b, c.x, c.y, c.u, c.cc & 1)
    check("piece %d: every register in and out" % n, ok and got == want, (got, want))
c, ok = go(bus, 6, 0, 1, 2, 3)
check("a piece that isn't there: carry, X = 5, the rest kept", ok and (c.cc & 1, c.x, c.y, c.u, c.a) == (1, 5, 2, 3, 6))
bus = Bus(3)
c, ok = go(bus, 3, 0, 1, 2, 3)
check("a system with the Kernal's pieces only", ok and (c.cc & 1, c.x, bus.fetched) == (1, 5, 0))

rnd, bad, most = random.Random(7), 0, 0
for i in range(400):
    bus = bus if i % 20 else Bus()
    script = [rnd.choice((2, 3, 4, 5)) for _ in range(rnd.randint(0, 7))]
    first = rnd.choice((3, 4, 5))
    log, cur, out = [], first, []
    log.append(first)
    for s in script:                                    # (what it must write down)
        if s == 2:
            log.append(cur)
        else:
            out.append(cur)
            cur = s
            log.append(s)
    out.append(cur)
    log += [n + 0x80 for n in reversed(out)]
    bus.m[0x4000:0x4000 + len(script) + 1] = bytes(script + [0xFF])
    bus.m[0x5000:0x5040] = bytes(64)
    before = bus.fetched
    c, ok = go(bus, first, 1, 0x4000, 0x5000, 0)
    got = list(bus.m[0x5000:0x5000 + len(log) + 1])
    most = max(most, bus.fetched - before)
    if not ok or got != log + [0] or c.y != 0x5000 + len(log):
        bad += 1
        if bad == 1:
            print("   ", first, script, got, log)
check("400 random chains of pieces, the Kernal's among them", not bad, bad)
print("test_syspiece: %d failed (at most %d fetches in a chain)" % (fails, most))
sys.exit(fails > 0)
