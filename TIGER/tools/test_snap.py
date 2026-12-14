#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_snap.py - several save-under snapshots (0.682, the paging window's
stage 2) on a CoCo 2 with a MOOH, in sim6809 (the MOOH as test_mooh.py
models it: a mapped segment reads from the MOOH, every write reaches the
CoCo's own RAM as well).

The Kernal's start-up for a MOOH (mw_init: the save-under area to $2000;
sv_init: SV_NBK blocks kept), then four windows bigger than the 1K area
pushed one over another, the screen changed between them; a fifth finds no
block free (kept some other way, or lost: not a snapshot). Then they are
put back in turn (sv_pop): each time the area must be the screen as it was
before that window opened, and the snapshot count must come down to 0."""
import os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
B = os.path.join(HERE, "..", "build", "coco2")
SYM = {}
for line in open(B + "/kernal.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
    m = re.match(r"^\s+([0-9A-F]{4})\s+\([^)]*\):\d+\s+(\w+)\s+equ\b", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
MM = {}
for line in open(os.path.join(HERE, "..", "include", "memmap.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: MM[m.group(1)] = int(m.group(2), 16)
for line in open(os.path.join(HERE, "..", "include", "geosregs.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: MM.setdefault(m.group(1), int(m.group(2), 16))

SCREEN, BPR = 0x0400, 32


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(B + "/kernal.img", "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.ext = bytearray(64 * 8192)
        self.tr = [0x3F] * 8

    def bank(self, a):
        if a >= 0xFF00:
            return None
        b = self.tr[a >> 13]
        return None if b == 0x3F else b

    def read(self, a):
        if 0xFFA0 <= a <= 0xFFA7:
            return self.tr[a - 0xFFA0]
        if a >= 0xFF00:
            return 0xFF
        b = self.bank(a)
        return self.ext[b * 8192 + (a & 0x1FFF)] if b is not None else self.m[a]

    def write(self, a, v):
        if 0xFFA0 <= a <= 0xFFA7:
            self.tr[a - 0xFFA0] = v & 0x3F
            return
        if a >= 0xFF00:
            return
        b = self.bank(a)
        if b is not None:
            self.ext[b * 8192 + (a & 0x1FFF)] = v
        self.m[a] = v


def call(bus, name, a=0):
    cpu = CPU(bus)
    cpu.dp, cpu.a = 0, a
    cpu.s = 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    cpu.pc = SYM[name]
    for _ in range(20000000):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit(name + " did not return")


def rect(bus, top, bot, x0, x1):
    bus.m[MM["r2"] + 1], bus.m[MM["r2"]] = top, bot   # r2L top, r2H bottom
    bus.m[MM["r3"]], bus.m[MM["r3"] + 1] = x0 >> 8, x0 & 255
    bus.m[MM["r4"]], bus.m[MM["r4"] + 1] = x1 >> 8, x1 & 255


def area(bus, top, bot, x0, x1):
    c0, c1 = x0 // 8, x1 // 8
    return bytes(bus.m[SCREEN + r * BPR + c] for r in range(top, bot + 1) for c in range(c0, c1 + 1))


FAIL = []
def check(label, ok):
    print("  %-60s %s" % (label, "ok" if ok else "FAIL"))
    if not ok:
        FAIL.append(label)


rnd = random.Random(682)
bus = Bus()
bus.m[SYM["mmuKind"]], bus.m[SYM["moohB0"]], bus.m[SYM["moohN"]] = 1, 0, 0x3E
bus.m[SYM["win3"]] = 0x3F
call(bus, "mw_init")
call(bus, "sv_init")
nbk, blk0 = bus.m[SYM["sv_nbk"]], bus.m[MM["sv_blk"]]
print("save-under snapshots, a CoCo 2 with a MOOH")
check("SV_NBK blocks kept (%d, from $%02X)" % (nbk, blk0), nbk == 4 and blk0 == 0x3E - 4)
check("moohN less them (%d)" % bus.m[SYM["moohN"]], bus.m[SYM["moohN"]] == 0x3E - 4)

wins = [(8, 150, 16, 239), (20, 170, 24, 231), (30, 120, 0, 255), (40, 180, 40, 199), (0, 191, 0, 255)]
before = []
for i, (t, b, x0, x1) in enumerate(wins):
    bus.m[SCREEN:SCREEN + 6144] = bytes(rnd.randrange(256) for _ in range(6144))
    before.append(area(bus, t, b, x0, x1))
    rect(bus, t, b, x0, x1)
    call(bus, "sv_push", 0x40)
    sp = bus.m[MM["sv_sp"]] * 256 + bus.m[MM["sv_sp"] + 1]
    kind = bus.m[sp - 1]
    xon = bus.m[MM["sv_xon"]]
    if i < 4:
        check("window %d: a snapshot, block index %d (kind $%02X), in use %d" % (i + 1, (kind >> 2) & 7, kind, xon),
              kind & 3 == 1 and (kind >> 2) & 7 == i and xon == i + 1)
    else:
        check("window 5: no block free: not a snapshot (kind $%02X)" % kind, kind & 3 != 1 and xon == 4)
# the screen as the last window drew it, then each put back
bus.m[SCREEN:SCREEN + 6144] = bytes(rnd.randrange(256) for _ in range(6144))
for i in range(len(wins) - 1, -1, -1):
    t, b, x0, x1 = wins[i]
    rect(bus, t, b, x0, x1)
    call(bus, "sv_pop")
    if i < 4:
        check("window %d put back: the screen under it as it was" % (i + 1), area(bus, t, b, x0, x1) == before[i])
check("no snapshot in use at the end (%d)" % bus.m[MM["sv_xon"]], bus.m[MM["sv_xon"]] == 0)
check("the window's register back to the CoCo's own ($%02X)" % bus.tr[1], bus.tr[1] == 0x3F)
print("test_snap: %s" % ("all snapshot tests passed" if not FAIL else "%d FAILED" % len(FAIL)))
sys.exit(1 if FAIL else 0)
