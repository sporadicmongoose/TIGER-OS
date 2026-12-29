#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_bankdrv.py - the micro driver (kernal/bankdrv.asm) on a drive made by
tools/hyfs.py: every bank read and written, on each of the four drives, with a
partition's start past 64K sectors; nothing outside the bank touched; errors
and wrong numbers refused. The drive's driver is a stand-in that spoils every
register but S and DP."""
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import hyfs                                                  # noqa: E402
from sim6809 import CPU                                      # noqa: E402

T = os.path.join(HERE, "..")
LW = os.environ.get("LWASM_BIN") or (sys.argv[1] if len(sys.argv) > 1 else "lwasm")
d = tempfile.mkdtemp(prefix="bankdrv")
open(d + "/t.asm", "w").write("""
                include "geosregs.inc"
                include "geosconst.inc"
                include "drvif.inc"
curDrive        equ     $8100
dk_wr           equ     $8101
dv_alsn         equ     $8102
dv_part         equ     $8108
dv_tab          equ     $8120
CC_C            set     1
                org     $E000
                include "bankdrv.asm"
""")
subprocess.run([LW, "-I", T + "/include", "-I", T + "/kernal", "--6809", "--format=raw", "--list=" + d + "/t.lst",
                "-o", d + "/t.bin", d + "/t.asm"], check=True)
SYM = {}
for line in open(d + "/t.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(bk_\w+)\s", line)
    if m:
        SYM[m[2]] = int(m[1], 16)
code = open(d + "/t.bin", "rb").read()
WIN, DRV, DONE = 0x4000, 0xD000, 0xFF10
fail = []


def ok(c, what):
    if not c:
        fail.append(what)


class Machine:
    def __init__(self, img, part, drive=0):
        self.m = bytearray(b"\xFF" * 65536)
        self.img, self.reads, self.writes, self.bad = img, [], [], None
        self.m[0xE000:0xE000 + len(code)] = code
        self.m[0x8100] = drive
        for k in range(4):
            self.m[0x8108 + 3 * k:0x810B + 3 * k] = (part if k == drive else 0x123456).to_bytes(3, "big")
            self.m[0x8120 + 2 * k:0x8122 + 2 * k] = (DRV if k == drive else 0xDEAD).to_bytes(2, "big")

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        ok(WIN <= a < WIN + 0x2000 or a < 0x20 or 0x0E00 <= a < 0x0F02 or a in range(0x8101, 0x8105) or
           SYM["bk_lsn"] <= a < SYM["bk_find"], "a write to $%04X" % a)
        self.m[a] = v

    def call(self, name, a=0, b=0, x=WIN, y=32):
        c = CPU(self)
        c.dp, c.cc, c.s, c.a, c.b, c.x, c.y = 0, 0, 0x0F00, a, b, x, y
        self.m[0x0F00:0x0F02] = DONE.to_bytes(2, "big")
        c.pc = SYM[name]
        for _ in range(20000):
            if c.pc == DONE:
                ok(c.s == 0x0F02, name + ": the stack is off")
                return c.cc & 1, c.x
            if c.pc == DRV + 12:                # DV_RW
                lsn = int.from_bytes(self.m[0x8102:0x8105], "big")
                buf = self.m[8] * 256 + self.m[9]
                bad = lsn == self.bad or (lsn + 1) * 256 > len(self.img)
                if bad:
                    pass
                elif self.m[0x8101]:
                    self.writes.append(lsn)
                    self.img[lsn * 256:lsn * 256 + 256] = self.m[buf:buf + 256]
                else:
                    self.reads.append(lsn)
                    self.m[buf:buf + 256] = self.img[lsn * 256:lsn * 256 + 256]
                c.a = c.b = 0xA5
                c.x = c.y = c.u = 0xBEEF
                c.cc = (c.cc | 0x0F) if bad else (c.cc | 0x0E) & ~1
                if bad:
                    c.x = 0x25
                c.pc = self.m[c.s] * 256 + self.m[c.s + 1]
                c.s += 2
                continue
            c.step()
        raise SystemExit(name + ": did not return")


for drive, off in ((0, 0), (1, 300), (2, 65500), (3, 70001)):
    img = bytearray()
    v = hyfs.format_partition(img, 3513, 16, off, name=b"Banks", vid=5)
    for k in range(16):
        v.bank(k, bytes((k * 7 + i + (i >> 8)) & 255 for i in range(8192)))
    img.extend(b"\xEE" * 1024)                  # what comes after them
    was = bytes(img)
    m = Machine(img, off, drive)
    m.call("bk_get", 0)
    ok(not m.reads, "a bank read before bk_find")
    ok(m.call("bk_find")[0] == 0, "drive %d: the banks are found" % drive)
    for k in (0, 15, 7, 1, 8):
        m.reads = []
        ok(m.call("bk_get", k)[0] == 0 and bytes(m.m[WIN:WIN + 8192]) == v.bank(k), "drive %d: bank %d read" % (drive, k))
        ok(m.reads == list(range(off + 3000 + k * 32, off + 3000 + k * 32 + 32)), "its 32 sectors, in order")
    m.reads, old = [], bytes(m.m)
    ok(m.call("bk_get", 6, 29, 0x4700, 3)[0] == 0 and m.m[0x4700:0x4A00] == v.bank(6)[29 * 256:], "three sectors of a bank")
    ok(m.m[0x4000:0x4700] == old[0x4000:0x4700] and m.m[0x4A00:0x6000] == old[0x4A00:0x6000], "to their place, no more")
    ok(bytes(img) == was and not m.writes, "reading writes nothing")
    for k in (3, 15, 0):
        new = bytes((k * 31 + i * 3) & 255 for i in range(8192))
        m.m[WIN:WIN + 8192] = new
        ok(m.call("bk_put", k)[0] == 0 and v.bank(k) == new, "drive %d: bank %d written" % (drive, k))
        a = (off + 3000 + k * 32) * 256
        was = was[:a] + new + was[a + 8192:]
    ok(bytes(img) == was, "nothing beside the banks written")
    ok(m.m[0x8101] == 0, "the drive is left reading")
    for k in (16, 17, 128, 255):
        ok(m.call("bk_get", k) == (1, 2) and m.call("bk_put", k) == (1, 2), "bank %d refused" % k)
    m.bad = off + 3000 + 5 * 32 + 9
    ok(m.call("bk_get", 5) == (1, 0x25), "a sector that can't be read: the driver's error")
    ok(bytes(img) == was, "still nothing else written")

img = bytearray()                               # a volume without banks, and no volume
hyfs.format_volume(img, 3000, b"Old", 0, vid=6)
m = Machine(img, 0)
ok(m.call("bk_find") == (1, 0) and m.call("bk_get", 0) == (1, 2), "a volume without banks has none")
m = Machine(bytearray(256 * 4000), 0)
ok(m.call("bk_find") == (1, 0), "no HyFS volume: none")
for n in (1, 37, 255, 1000):                          # other sizes
    img = bytearray()
    v = hyfs.format_partition(img, 3001 + n * 32, n, 9, vid=8)
    q = min(n, 248 if n > 255 else n)
    v.bank(q - 1, b"\x5A" * 8192)
    m = Machine(img, 9)
    ok(m.call("bk_find")[0] == 0 and m.call("bk_get", q - 1)[0] == 0 and m.m[WIN:WIN + 8192] == b"\x5A" * 8192,
       "%d banks: the last one" % n)
    ok(n >= 255 or m.call("bk_get", n) == (1, 2), "%d banks: no more than that" % n)
print("test_bankdrv: %d failed; the micro driver is %d bytes (%d to find the banks, once)"
      % (len(fail), len(code), SYM["bk_part"] - SYM["bk_find"]))
for f in fail[:12]:
    print("  " + f)
sys.exit(bool(fail))
