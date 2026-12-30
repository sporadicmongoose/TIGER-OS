#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_math.py - exercise GEOS math and utility routines in kernal/util.asm.

Loads the built Kernal image and tests:
  DShiftLeft, DShiftRight, Dabs, Dnegate, Ddec,
  BBMult, BMult, DMult, Ddiv, DSdiv,
  GetRandom, GetSerialNumber, ClearMouseMode,
  GetRealSize, CallRoutine, SmallPutChar, CRC,
  DoInlineReturn, PutDecimal, and REU stubs.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

KERNAL, GEOS_JT, STACK_TOP, DONE = 0x9800, 0x9810, 0x0400, 0xFF1D
IMAGE = os.path.join(HERE, "..", "build", "coco2", "kernal.img")

JT = {}
for line in open(os.path.join(HERE, "geos_jumptable.txt")):
    a, n = line.split()
    a = int(a[1:], 16)
    if a >= 0xC100:
        JT[n] = GEOS_JT + (a - 0xC100)


K2 = {}
for line in open(os.path.join(HERE, "..", "build", "coco2", "k2syms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        K2[m.group(1)] = int(m.group(2), 16)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(IMAGE, "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img  # (the image starts at MM_BASE)
        # (0.565) the system font, out of the Kernal: read at start-up into
        # SYSFONT ($7D00, include/memmap.inc) from System's "System Font"
        f = open(os.path.join(HERE, "..", "build", "coco2", "tiger8.bin"), "rb").read()
        self.m[0x7D00:0x7D00 + len(f)] = f
        p = open(os.path.join(HERE, "..", "build", "coco2", "kpart2.bin"), "rb").read()[2048:]
        for i in range(0, len(p), 2048):        # (the Kernal's pieces, each in 2K of the
            self.m[0x5000 + i:0x5800 + i] = p[i:i + 2048]   # 64K: docs/kernal-parts.md)
            self.m[K2["k2_slt"] + 2 + i // 1024] = 0x50 + (i >> 8)
        self.m[K2["k2_src"]] = 2

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def call(name, regs=None, mem=None, inline=b"", a=0, b=0, x=0, y=0, cc=0):
    """Run one Kernal call; return (bus, cpu) after it returns."""
    bus = Bus()
    for addr, data in (mem or {}).items():
        bus.m[addr:addr + len(data)] = data
    for reg, val in (regs or {}).items():
        bus.m[reg], bus.m[reg + 1] = (val >> 8) & 0xFF, val & 0xFF
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y = 0, a, b, x, y
    cpu.cc = cc
    cpu.s = STACK_TOP
    ret = DONE
    if inline:
        bus.m[0x7000:0x7000 + len(inline)] = inline
        ret = 0x7000
        bus.m[0x7000 + len(inline)] = 0x3F          # SWI marks "past data"
    cpu.s -= 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = ret >> 8, ret & 0xFF
    cpu.pc = JT[name]
    for _ in range(200000):
        if cpu.pc == DONE or bus.m[cpu.pc] == 0x3F and cpu.pc >= 0x7000:
            return bus, cpu
        cpu.step()
    raise SystemExit(f"{name}: did not return")


FAIL = []


def check(label, got, want):
    ok = got == want
    print(f"  {label:<52} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(f"{label}: got {got!r}, want {want!r}")


# ----------------------------------------------------------------------
# 1. DShiftLeft / DShiftRight
# ----------------------------------------------------------------------
print("DShiftLeft / DShiftRight")
# r0 = $0001, shift left 4 bits -> $0010
b, _ = call("DShiftLeft", regs={0x00: 0x0001}, b=4, x=0x00)
check("DShiftLeft shifts 1 left by 4 -> 16", (b.m[0] << 8) | b.m[1], 16)

# r0 = $1234, shift left 0 bits -> $1234
b, _ = call("DShiftLeft", regs={0x00: 0x1234}, b=0, x=0x00)
check("DShiftLeft shift by 0 is no-op", (b.m[0] << 8) | b.m[1], 0x1234)

# r0 = $0001, shift left 8 bits with count in Y -> $0100
b, _ = call("DShiftLeft", regs={0x00: 0x0001}, b=0, y=8, x=0x00)
check("DShiftLeft with count in Y", (b.m[0] << 8) | b.m[1], 0x0100)

# r0 = $0080, shift right 4 bits -> $0008
b, _ = call("DShiftRight", regs={0x00: 0x0080}, b=4, x=0x00)
check("DShiftRight shifts $80 right by 4 -> 8", (b.m[0] << 8) | b.m[1], 8)

# r0 = $8000, logical shift right 1 bit -> $4000
b, _ = call("DShiftRight", regs={0x00: 0x8000}, b=1, x=0x00)
check("DShiftRight logical zero-fill on high bit", (b.m[0] << 8) | b.m[1], 0x4000)

# ----------------------------------------------------------------------
# 2. Dabs / Dnegate / Ddec
# ----------------------------------------------------------------------
print("Dabs / Dnegate / Ddec")
# Dabs of positive
b, _ = call("Dabs", regs={0x00: 500}, x=0x00)
check("Dabs of positive unchanged", (b.m[0] << 8) | b.m[1], 500)

# Dabs of negative (-500 = $FE0C)
b, _ = call("Dabs", regs={0x00: 0x10000 - 500}, x=0x00)
check("Dabs of negative becomes positive", (b.m[0] << 8) | b.m[1], 500)

# Dnegate
b, _ = call("Dnegate", regs={0x00: 100}, x=0x00)
check("Dnegate 100 -> -100 ($FF9C)", (b.m[0] << 8) | b.m[1], 0xFF9C)

b, _ = call("Dnegate", regs={0x00: 0xFF9C}, x=0x00)
check("Dnegate -100 -> 100", (b.m[0] << 8) | b.m[1], 100)

# Ddec
b, c = call("Ddec", regs={0x00: 10}, x=0x00)
check("Ddec 10 -> 9", (b.m[0] << 8) | b.m[1], 9)
check("Ddec non-zero leaves Z clear", (c.cc & 0x04) != 0, False)

b, c = call("Ddec", regs={0x00: 1}, x=0x00)
check("Ddec 1 -> 0", (b.m[0] << 8) | b.m[1], 0)
check("Ddec zero sets Z", (c.cc & 0x04) != 0, True)

# ----------------------------------------------------------------------
# 3. BBMult / BMult / DMult
# ----------------------------------------------------------------------
print("BBMult / BMult / DMult")
# BBMult 12 * 15 = 180
b, _ = call("BBMult", regs={0x00: 12, 0x02: 15}, x=0x00, y=0x02)
check("BBMult 12 * 15 = 180", (b.m[0] << 8) | b.m[1], 180)

# BBMult with byte registers (odd addresses r0L=1, r1L=3)
b, _ = call("BBMult", regs={0x00: 20, 0x02: 30}, x=0x01, y=0x03)
check("BBMult odd addresses 20 * 30 = 600", (b.m[0] << 8) | b.m[1], 600)

# BBMult max byte: 255 * 255 = 65025
b, _ = call("BBMult", regs={0x00: 255, 0x02: 255}, x=0x00, y=0x02)
check("BBMult 255 * 255 = 65025 ($FE01)", (b.m[0] << 8) | b.m[1], 65025)

# BMult: 1000 * 50 = 50000
b, _ = call("BMult", regs={0x00: 1000, 0x02: 50}, x=0x00, y=0x02)
check("BMult 1000 * 50 = 50000", (b.m[0] << 8) | b.m[1], 50000)

# DMult: 1000 * 1000 = 1,000,000 ($000F4240)
# Lower 16 in r0 and r6 ($4240 = 16960), upper 16 in r7 ($000F = 15)
b, _ = call("DMult", regs={0x00: 1000, 0x02: 1000}, x=0x00, y=0x02)
check("DMult lower 16 in r0", (b.m[0x00] << 8) | b.m[0x01], 0x4240)
check("DMult lower 16 in r6", (b.m[0x0C] << 8) | b.m[0x0D], 0x4240)
check("DMult upper 16 in r7", (b.m[0x0E] << 8) | b.m[0x0F], 0x000F)

# DMult: 65535 * 65535 = 4294836225 ($FFFE0001)
b, _ = call("DMult", regs={0x00: 0xFFFF, 0x02: 0xFFFF}, x=0x00, y=0x02)
check("DMult max 16x16 lower 16", (b.m[0x00] << 8) | b.m[0x01], 0x0001)
check("DMult max 16x16 upper 16", (b.m[0x0E] << 8) | b.m[0x0F], 0xFFFE)

# ----------------------------------------------------------------------
# 4. Ddiv / DSdiv
# ----------------------------------------------------------------------
print("Ddiv / DSdiv")
# 100 / 7 = 14, remainder 2 (r8 is at $10)
b, _ = call("Ddiv", regs={0x00: 100, 0x02: 7}, x=0x00, y=0x02)
check("Ddiv 100 / 7 quotient 14", (b.m[0x00] << 8) | b.m[0x01], 14)
check("Ddiv 100 / 7 remainder 2 in r8", (b.m[0x10] << 8) | b.m[0x11], 2)

# 1000 / 10 = 100, remainder 0
b, _ = call("Ddiv", regs={0x00: 1000, 0x02: 10}, x=0x00, y=0x02)
check("Ddiv 1000 / 10 quotient 100", (b.m[0x00] << 8) | b.m[0x01], 100)
check("Ddiv 1000 / 10 remainder 0", (b.m[0x10] << 8) | b.m[0x11], 0)

# DSdiv: signed division
# -100 / 7 = -14 ($FFF2), remainder 2
b, _ = call("DSdiv", regs={0x00: 0x10000 - 100, 0x02: 7}, x=0x00, y=0x02)
check("DSdiv -100 / 7 quotient -14 ($FFF2)", (b.m[0x00] << 8) | b.m[0x01], 0xFFF2)
check("DSdiv remainder is positive 2", (b.m[0x10] << 8) | b.m[0x11], 2)

# 100 / -7 = -14
b, _ = call("DSdiv", regs={0x00: 100, 0x02: 0x10000 - 7}, x=0x00, y=0x02)
check("DSdiv 100 / -7 quotient -14", (b.m[0x00] << 8) | b.m[0x01], 0xFFF2)

# -100 / -7 = 14
b, _ = call("DSdiv", regs={0x00: 0x10000 - 100, 0x02: 0x10000 - 7}, x=0x00, y=0x02)
check("DSdiv -100 / -7 quotient 14", (b.m[0x00] << 8) | b.m[0x01], 14)

# ----------------------------------------------------------------------
# 5. CRC
# ----------------------------------------------------------------------
print("CRC")
# CCITT-16 of "123456789" is $29B1
test_data = b"123456789"
buf_addr = 0x5000
b, _ = call("CRC", regs={0x00: buf_addr, 0x02: len(test_data)}, mem={buf_addr: test_data})
check("CRC of '123456789' is $29B1", (b.m[0x04] << 8) | b.m[0x05], 0x29B1)

# CRC of "A" is $B915
b, _ = call("CRC", regs={0x00: buf_addr, 0x02: 1}, mem={buf_addr: b"A"})
check("CRC of 'A' is $B915", (b.m[0x04] << 8) | b.m[0x05], 0xB915)

# CRC of empty string is $FFFF
b, _ = call("CRC", regs={0x00: buf_addr, 0x02: 0})
check("CRC of 0 bytes is $FFFF", (b.m[0x04] << 8) | b.m[0x05], 0xFFFF)

# ----------------------------------------------------------------------
# 6. GetRandom / GetSerialNumber / ClearMouseMode
# ----------------------------------------------------------------------
print("GetRandom / GetSerialNumber / ClearMouseMode")
# Seed in $014E initially 0 -> advances to new pseudo-random value
b1, c1 = call("GetRandom", mem={0x014E: b"\x00\x00"})
val1 = (b1.m[0x014E] << 8) | b1.m[0x014F]
check("GetRandom advances seed from 0", val1 != 0, True)

# Second call advances seed further
b2, c2 = call("GetRandom", mem={0x014E: bytes([b1.m[0x014E], b1.m[0x014F]])})
val2 = (b2.m[0x014E] << 8) | b2.m[0x014F]
check("GetRandom produces distinct second value", val2 != val1, True)

# GetSerialNumber
b, _ = call("GetSerialNumber")
check("GetSerialNumber returns $5347 in r0", (b.m[0x00] << 8) | b.m[0x01], 0x5347)

# ClearMouseMode (m_on is at $D9)
b, _ = call("ClearMouseMode", mem={0xD9: b"\x80"})
check("ClearMouseMode clears mouseOn ($D9)", b.m[0xD9], 0x00)

# ----------------------------------------------------------------------
# 7. GetRealSize / CallRoutine / DoInlineReturn / REU stubs
# ----------------------------------------------------------------------
print("GetRealSize / CallRoutine / DoInlineReturn / REU stubs")
# First select system font to initialize font metrics in DP ($B0-$B7)
b_fnt, _ = call("UseSystemFont")
font_dp = {
    0xB0: bytes(b_fnt.m[0xB0:0xB8]),      # baselineOffset, curHeight, curIndexTable, etc.
    0xBD: b"\x00\xFF",                    # rightMargin = 255 ($00FF)
    0xF5: b"\x04\x00",                    # g_base: screen base = $0400
}

# GetRealSize for 'A' (ASCII 65) using the font state from UseSystemFont
b, c = call("GetRealSize", a=ord("A"), mem=font_dp)
check("GetRealSize returns character height > 0", c.x > 0, True)
check("GetRealSize returns character width > 0", c.y > 0, True)

# CallRoutine with target in X
target = 0x6000
# Target routine: inc $50; rts (fcb $0C,$50, $39)
b, _ = call("CallRoutine", x=target, mem={target: b"\x0C\x50\x39", 0x50: b"\x00"})
check("CallRoutine jumps to target in X", b.m[0x50], 1)

# CallRoutine with X=0, D=0, r0=0 returns immediately without jumping
b, _ = call("CallRoutine", x=0, a=0, regs={0x00: 0})
check("CallRoutine with 0 returns safely", True, True)

# DoInlineReturn
# Set returnAddress ($0150) = $6000, call with A = 5 -> jumps to $6005
target_inline = 0x6005
b, _ = call("DoInlineReturn", a=5, mem={0x0150: b"\x60\x00", target_inline: b"\x0C\x51\x39", 0x51: b"\x00"})
check("DoInlineReturn advances returnAddress and jumps", b.m[0x51], 1)

# SmallPutChar
b, _ = call("SmallPutChar", a=ord("A"), mem=font_dp, regs={0x02: 0x0A00, 0x16: 0x0010})
check("SmallPutChar advances r11 x position", ((b.m[0x16] << 8) | b.m[0x17]) > 0x0010, True)

# PutDecimal
# Print 42 at (r11=$0010, r1H=10), format A=$C0 (left justify, suppress leading zeroes)
b, _ = call("PutDecimal", a=0xC0, regs={0x00: 42, 0x02: 0x0A00, 0x16: 0x0010}, mem=font_dp)
check("PutDecimal '42' advances r11 across 2 digits", ((b.m[0x16] << 8) | b.m[0x17]) > 0x0010, True)

# REU Stubs
for stub in ("StashRAM", "FetchRAM", "SwapRAM", "VerifyRAM", "DoRAMOp"):
    _, c = call(stub)
    check(f"{stub} clears carry and returns 0", (c.cc & 0x01) == 0 and c.x == 0, True)

# ----------------------------------------------------------------------
# Summary
# ----------------------------------------------------------------------
if FAIL:
    print(f"\n{len(FAIL)} failures:")
    for f in FAIL:
        print(f"  {f}")
    sys.exit(1)
print("\nall math and utility tests passed")
