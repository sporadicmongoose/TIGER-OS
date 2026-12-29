#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_hddrv.py - the IDE and MOOH SD drivers (drivers/ide.asm, moohsd.asm)
over the built Kernal, against models of an IDE drive and of an SD card on
the MOOH's SPI port: a sector read and written in the first half of its 512
bytes, the second half left out (read) or zero (written), a read's cycles,
and the versions for partition tables ("IDE 512", "MOOH SD 512"): all 512."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, BASE, BUF = 0x0400, 0xFF1D, 0x7000, 0x3000
syms, fails = {}, []
for f in ("dvsyms.inc", "geosvars.inc", "../../include/memmap.inc"):
    for line in open(os.path.join(BUILD, f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
        if m:
            syms.setdefault(m.group(1), int(m.group(2), 16))


def check(name, ok, detail=""):
    print("  %-58s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


class Ide:
    ports = range(0xFF50, 0xFF59)

    def __init__(self):
        self.r, self.disk, self.buf, self.n, self.wr, self.latch = [0] * 9, {}, b"", 512, False, 0

    def lba(self):
        return (self.r[6] & 15) << 24 | self.r[5] << 16 | self.r[4] << 8 | self.r[3]

    def read(self, a):
        a -= 0xFF50
        if a == 0:
            w = self.buf[self.n:self.n + 2] if self.n < 512 and not self.wr else b"\xEE\xEE"
            self.n += 2
            self.latch = w[1]
            return w[0]
        if a == 7:
            return 0x58 if self.n < 512 else 0x50
        return self.latch if a == 8 else self.r[a]

    def write(self, a, v):
        a -= 0xFF50
        if a == 0:
            self.buf += bytes([v, self.latch])
            self.n += 2
            if self.n == 512 and self.wr:
                self.disk[self.lba()] = self.buf
        elif a == 8:
            self.latch = v
        elif a == 7:
            self.wr, self.n = v == 0x30, 0
            self.buf = b"" if self.wr else self.disk.get(self.lba(), bytes(512))
        else:
            self.r[a] = v


class Sd:
    """an SDHC card in SPI mode; the transfer is done at once"""
    ports = range(0xFF6C, 0xFF70)

    def __init__(self):
        self.disk, self.out, self.cmd, self.inp, self.ss, self.back = {}, [], [], None, 15, 255

    def read(self, a):
        return self.back if a == 0xFF6C else 0x80

    def write(self, a, v):
        if a == 0xFF6F:
            self.ss = v
            if v & 1:
                self.cmd, self.inp, self.out = [], None, []
        if a != 0xFF6C:
            return
        self.back = self.out.pop(0) if self.out else 0xFF
        if self.ss & 1:
            return
        if self.inp is not None:
            if self.inp or v == 0xFE:
                self.inp.append(v)
                if len(self.inp) == 1 + 512 + 2:
                    self.disk[self.lba] = bytes(self.inp[1:513])
                    self.inp, self.out = None, [0xE5, 0, 0, 0xFF]
            return
        if self.cmd or 0x40 <= v < 0x80:
            self.cmd.append(v)
        if len(self.cmd) == 6:
            c, arg = self.cmd[0] & 63, int.from_bytes(bytes(self.cmd[1:5]), "big")
            self.cmd = []
            self.out = {0: [255, 1], 8: [255, 1, 0, 0, 1, 0xAA], 55: [255, 1], 41: [255, 0],
                        58: [255, 0, 0xC0, 0, 0, 0], 16: [255, 0]}.get(c, [255, 0])
            if c == 17:
                self.out += [255, 0xFE] + list(self.disk.get(arg, bytes(512))) + [0x12, 0x34]
            if c == 24:
                self.lba, self.inp = arg, []


class Bus:
    def __init__(self, dev, mod):
        self.m, self.dev = bytearray(65536), dev
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.cpu = CPU(self)
        self.m[BASE:BASE + len(mod)] = mod
        exp = mod[9] << 8 | mod[10]
        self.head = BASE + (mod[exp] << 8 | mod[exp + 1])
        self.m[syms["xc_wdk"]] = 0x39                # (the cache: nothing to forget)

    def read(self, a):
        return self.dev.read(a) if a in self.dev.ports else self.m[a]

    def write(self, a, v):
        if a in self.dev.ports:
            self.dev.write(a, v & 255)
        else:
            self.m[a] = v & 255

    def call(self, n, steps=300000):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.pc, c.cc, c.y = self.head + n, 0x50, 0
        t = c.cycles
        for _ in range(steps):
            if c.pc == DONE:
                return c, c.cycles - t
            c.step()
        raise RuntimeError("did not return")

    def rw(self, lsn, write):
        al = syms["dv_alsn"]
        self.m[al:al + 3] = lsn.to_bytes(3, "big")
        self.m[syms["dk_wr"]] = 1 if write else 0
        self.m[0x08], self.m[0x09] = BUF >> 8, BUF & 0xFF   # r4
        c, t = self.call(12)
        return not c.cc & 1, t


sect = bytes((i * 7 + (i >> 8) * 31 + 5) & 255 for i in range(512))
for name, dev, small, whole, most in (("IDE", Ide, "idedrv", "ide512", 4100), ("MOOH SD", Sd, "moohsd", "moohsd512", 15000)):
    for f in (small, whole):
        mod = open(os.path.join(BUILD, f + ".mod"), "rb").read()
        d = dev()
        b = Bus(d, mod)
        b.call(0)
        n = 512 if f == whole else 256
        d.disk[0x012345] = sect
        b.m[BUF:BUF + 520] = bytes([0x55]) * 520
        ok, t = b.rw(0x012345, False)
        check("%s: a read, %d bytes and no more" % (f, n), ok and bytes(b.m[BUF:BUF + 520]) == sect[:n] + bytes([0x55]) * (520 - n))
        b.m[BUF:BUF + 512] = sect[::-1]
        ok, tw = b.rw(0x0ABCDE, True)
        check("%s: a write, the rest of the sector zero" % f, ok and d.disk.get(0x0ABCDE) == sect[::-1][:n] + bytes(512 - n))
        ok, _ = b.rw(0x0ABCDE, False)
        check("%s: read back" % f, ok and bytes(b.m[BUF:BUF + n]) == sect[::-1][:n])
        print("  %s: a read takes %d cycles, a write %d" % (f, t, tw))
        if f == small:
            check("%s: a read in %d cycles at most" % (f, most), t <= most, t)
print("test_hddrv: %d failed" % len(fails))
sys.exit(bool(fails))
