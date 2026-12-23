#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_plat.py - plat_init (2026-12-22) sets platID and platCaps from mmuKind:
a plain Color Computer 2 asks for no capability; a MOOH has the MMU, two
tasks, constant RAM and RAM banks; a Color Computer 3 adds the GIME's video,
the palette and the fast clock."""
import os, re, sys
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
img = open(B + "/kernal.img", "rb").read()
FAIL = []


def run(kind, h6309=False, turns=None):
    m = bytearray(65536)
    m[0x9500:0x9500 + len(img)] = img
    m[SYM["mmuKind"]] = kind
    a = SYM["platSpeed"]
    if turns:
        m[a:a + 2] = turns.to_bytes(2, "big")

    class Bus:
        def read(self, a): return m[a]
        def write(self, a, v): m[a] = v
    cpu = CPU(Bus())
    cpu.h6309 = h6309
    cpu.s = 0x03FE
    m[0x3FE], m[0x3FF] = 0xDE, 0xAD
    cpu.pc = SYM["plat_init"]
    for _ in range(1000):
        if cpu.pc == 0xDEAD:
            if turns:
                return int.from_bytes(m[a:a + 2], "big")
            return m[SYM["platID"]], m[SYM["platCaps"]]
        cpu.step()
    raise SystemExit("plat_init did not return")


def check(label, got, want):
    ok = got == want
    print(f"  {label:<52} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(label)


print("plat_init")
check("Color Computer 2: platID 0, no capability", run(0), (0, 0x00))
check("Color Computer 2 with a MOOH: platID 1, MMU/tasks/RAM", run(1), (1, 0x87))
check("Color Computer 3: platID 2, plus GIME/palette/fast", run(2), (2, 0xBF))
check("a 6309 in a Color Computer 2: its bit alone", run(0, True), (0, 0x40))
check("a 6309 in a Color Computer 3", run(2, True), (2, 0xFF))
check("platSpeed: a Color Computer 2 keeps its count", run(0, turns=1147), 1147)
check("platSpeed: a Color Computer 3 runs twice as fast", run(2, turns=1147), 2294)
if FAIL:
    sys.exit("FAILED: " + ", ".join(FAIL))
print("all platform profile tests passed")
