#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_part.py - the Kernal's 24-bit sector for the drivers (0.747,
kernal/disk.asm dk_rw): dv_alsn = the drive's partition start (dv_part,
3 bytes a drive) + dv_lsn, with the carry into the top byte, for each of
the four drives; the driver is then called with dv_alsn set."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, FAKE = 0x0400, 0xFF1D, 0x7000
lst = open(os.path.join(BUILD, "kernal.lst")).read()


def sym(name):
    m = re.search(r"^([0-9A-F]{4}) .*?\)\:\d+\s+" + re.escape(name) + r"\s", lst, re.M)
    return int(m.group(1), 16)


syms = {n: sym(n) for n in ("dk_rw", "dv_tab", "dv_lsn", "dv_alsn", "dv_part")}
for line in open(os.path.join(BUILD, "geosvars.inc")):
    m = re.match(r"(curDrive)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms["curDrive"] = int(m.group(2), 16)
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


def main():
    bus = Bus()
    for d in range(4):                           # every drive: a fake driver
        bus.m[syms["dv_tab"] + 2 * d:syms["dv_tab"] + 2 * d + 2] = bytes([FAKE >> 8, FAKE & 0xFF])
    bus.m[FAKE + 12] = 0x39                      # its DV_RW: RTS
    cases = [(0, 0x000000, 0x1234, 0x001234), (1, 0x010000, 0x0005, 0x010005),
             (2, 0x02FFFF, 0x0002, 0x030001), (3, 0xFE0000, 0x9000, 0xFE9000)]
    for drive, part, lsn, want in cases:
        p = syms["dv_part"] + 3 * drive
        bus.m[p:p + 3] = part.to_bytes(3, "big")
        bus.m[syms["curDrive"]] = drive
        bus.m[syms["dv_lsn"]:syms["dv_lsn"] + 2] = lsn.to_bytes(2, "big")
        c = bus.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        bus.m[c.s], bus.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.pc, c.cc, c.x, c.y = syms["dk_rw"], 0x50, 0x1111, 0x2222
        for _ in range(10000):
            if c.pc == DONE:
                break
            c.step()
        got = int.from_bytes(bus.m[syms["dv_alsn"]:syms["dv_alsn"] + 3], "big")
        check("drive %d: $%06X + $%04X = $%06X" % (drive, part, lsn, want),
              c.pc == DONE and got == want and c.x == 0x1111, (hex(got), hex(c.x)))
    for drive in range(4):                       # not TIGER's: refused
        p = syms["dv_part"] + 3 * drive
        bus.m[p:p + 3] = b"\xFF\0\0"
        bus.m[syms["curDrive"]] = drive
        bus.m[syms["dv_lsn"]:syms["dv_lsn"] + 2] = (0, 1, 0x1234, 0xFFFF)[drive].to_bytes(2, "big")
        c = bus.cpu
        c.s = STACK_TOP - 2
        bus.m[c.s], bus.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.pc, c.cc, ran = syms["dk_rw"], 0x50, False
        for _ in range(10000):
            if c.pc == DONE:
                break
            ran |= c.pc == FAKE + 12
            c.step()
        check("drive %d: another system's: refused" % drive,
              c.pc == DONE and c.cc & 1 and not ran and c.x == 13 and c.s == STACK_TOP, (hex(c.cc), ran, c.x))
    print("test_part: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
