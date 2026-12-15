#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_vhd.py - the virtual hard disk driver (drivers/vhd.asm, 0.738) over
the built Kernal, against a model of the emulators' interface ($FF80-$FF85,
as MAME's coco_vhd and VCC's hard disk): sectors read and written at
256 x LSN in the image $FF86 picks (VCC), the second drive of the kind the
second image, a read-only image, and no image at all."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, BASE, BUF = 0x0400, 0xDEAD, 0x7000, 0x3000
DRK_VHD, DRV_KIND = 0x70, 0x70

syms = {}
for line in open(os.path.join(BUILD, "dvsyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)
for line in [l for f in (os.path.join(BUILD, "geosvars.inc"), os.path.join(HERE, "..", "include", "memmap.inc")) for l in open(f)]:
    m = re.match(r"(curDrive|driveType)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)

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
        self.reg = [0] * 7
        self.status = 0xFF
        self.disk = {}            # sector number -> 256 bytes
        self.image, self.readonly = True, False

    def read(self, a):
        if 0xFF80 <= a <= 0xFF86:
            return self.status if a == 0xFF83 else self.reg[a - 0xFF80]
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if 0xFF80 <= a <= 0xFF86:
            if a == 0xFF83:
                self.command(v)
            else:
                self.reg[a - 0xFF80] = v
            return
        self.m[a] = v

    def command(self, c):
        lrn = (self.reg[6] << 24) | (self.reg[0] << 16) | (self.reg[1] << 8) | self.reg[2]
        buf = (self.reg[4] << 8) | self.reg[5]
        if not self.image:
            self.status = 4
        elif c == 0:
            self.m[buf:buf + 256] = self.disk.get(lrn, bytes(256))
            self.status = 0
        elif c == 1:
            if self.readonly:
                self.status = 5
            else:
                self.disk[lrn] = bytes(self.m[buf:buf + 256])
                self.status = 0
        else:
            self.status = 0xFE

    def call(self, pc, steps=200000):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.pc, c.cc = pc, 0x50
        for _ in range(steps):
            if c.pc == DONE:
                return c
            c.step()
        raise RuntimeError("did not return")


def main():
    bus = Bus()
    mod = open(os.path.join(BUILD, "vhddrv.mod"), "rb").read()
    bus.m[BASE:BASE + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    head = BASE + ((mod[exp] << 8) | mod[exp + 1])
    dk_rw = head + 4 * 3
    bus.m[syms["xc_wdk"]] = 0x39                # (the cache: nothing to forget)
    dt = syms["driveType"]
    bus.m[dt:dt + 4] = bytes([0x01, DRK_VHD | 3, DRK_VHD | 3, 0])

    def rw(drive, lsn, write):
        bus.m[syms["curDrive"]] = drive
        bus.m[syms["dv_lsn"]], bus.m[syms["dv_lsn"] + 1] = lsn >> 8, lsn & 0xFF
        al = syms["dv_alsn"]                        # (0.747: as the Kernal's dk_rw
        bus.m[al:al + 3] = bytes([0, lsn >> 8, lsn & 0xFF])   #   sets it, partition 0)
        bus.m[syms["dk_wr"]] = 1 if write else 0
        bus.m[0x08], bus.m[0x09] = BUF >> 8, BUF & 0xFF   # r4
        c = bus.call(dk_rw)
        return c.cc & 1, c.x

    bus.disk[0x0123] = bytes(range(256))
    cy, x = rw(1, 0x0123, False)
    check("read: drive B, LSN $0123", not cy and bytes(bus.m[BUF:BUF + 256]) == bytes(range(256)), (cy, x))
    bus.m[BUF:BUF + 256] = bytes([0xA5]) * 256
    cy, x = rw(2, 0x0456, True)
    check("write: drive C (VCC's second image)", not cy and bus.disk.get(0x1000456) == bytes([0xA5]) * 256, (cy, x))
    bus.readonly = True
    cy, x = rw(1, 5, True)
    check("write to a read-only image: carry, WR_PR_ON", cy and x == 0x26, (cy, hex(x)))
    bus.readonly, bus.image = False, False
    cy, x = rw(1, 5, False)
    check("no image: carry, DEV_NOT_FOUND", cy and x == 13, (cy, x))
    print("test_vhd: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
