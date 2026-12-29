#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_textto.py - PutChar to another place (textTo, include/memmap.inc) in
sim6809 with the real Kernal: random letters and styles drawn on the screen
and then to a place in memory with rows of 5 to 128 bytes, also at x past 255
and rows past 191: the same dots, nothing beside the letter's rows and nothing
of the screen touched, r11 the same.
  test_textto.py [LETTERS] [SEED]"""
import os
import random
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
src = open(os.path.join(HERE, "test_snap.py")).read()
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(src[:src.index("rnd = random.Random(682)")], T.__file__, "exec"), T.__dict__)
MM, SYM = T.MM, T.SYM
bus = T.Bus()
m = bus.m
m[MM["scrWidth"]], m[MM["scrWidth"] + 1], m[MM["scrHeight"]] = 1, 0, 192
T.call(bus, "sv_init")
sf = open(os.path.join(HERE, "..", "build/coco2/tiger8.bin"), "rb").read()
m[MM["SYSFONT"]:MM["SYSFONT"] + len(sf)] = sf
T.call(bus, "k_UseSystemFont")
R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1229)
N = int(sys.argv[1]) if len(sys.argv) > 1 else 1500
SCR, REC, _, r11, r1 = 0x400, 0x3800, 0, MM["r11"], MM["r1"]
LOW, HIGH = 0x4000, 0x7C00          # where the places lie
bad = 0


def w16(a, v):
    m[a], m[a + 1] = v >> 8 & 255, v & 255


def draw(ch, x, y, style, top, bot, right):
    m[0xB8], m[0xB9], m[0xBA] = style, top, bot
    w16(0xBB, 0)
    w16(0xBD, right)
    w16(r11, x)
    m[r1] = y
    c = T.call(bus, "PutChar" if "PutChar" in SYM else "k_PutChar", a=ch)
    return m[r11] << 8 | m[r11 + 1]


for n in range(N):
    ch, style = R.randrange(32, 132), R.choice((0, 0, 0x40, 0x20, 0x80, 0x10, 0x08, 0x48, 0xF8, R.randrange(256) & 0xF8))
    bpr = R.choice((5, 13, 32, 32, 40, 80, 128))
    x, y = R.randrange(0, min(240, bpr * 8 - 30) if bpr > 5 else 12), R.randrange(12, 180)
    top, bot = R.choice(((0, 191), (y - 4, 191), (0, y - 2), (y, y)))
    ground = bytes(R.randrange(256) for _ in range(6144))
    w16(MM["textTo"], 0)
    m[SCR:SCR + 6144] = ground
    x1 = draw(ch, x, y, style, top, bot, 0x7FFF)
    want = bytes(m[SCR:SCR + 6144])
    # the same letter there: 8 k dots to the right, d rows down
    k = R.randrange(0, max(1, bpr - 3 - (x >> 3) - 1)) if bpr > 5 else 0
    d = R.choice((0, 0, 1, 60))
    d = min(d, 255 - bot)
    rows = 24
    y0 = y + d - 14                     # (only these rows have memory)
    size = rows * bpr
    base = R.randrange(LOW, HIGH - size)
    old = bytes(R.randrange(256) for _ in range(HIGH - LOW))
    buf = bytearray(old)
    for r in range(rows):
        for c in range(bpr):
            sr, sc = y0 + r - d, c - k
            if 0 <= sr < 192 and 0 <= sc < 32:
                buf[base - LOW + r * bpr + c] = ground[sr * 32 + sc]
    m[LOW:HIGH] = buf
    w16(REC, (base - y0 * bpr) & 0xFFFF)
    m[REC + 2] = bpr
    w16(MM["textTo"], REC)
    m[SCR:SCR + 6144] = ground
    x2 = draw(ch, x + 8 * k, y + d, style, top + d, bot + d, 0x7FFF)
    w16(MM["textTo"], 0)
    exp = bytearray(buf)
    for r in range(rows):
        for c in range(bpr):
            sr, sc = y0 + r - d, c - k
            if 0 <= sr < 192 and 0 <= sc < 32 and want[sr * 32 + sc] != ground[sr * 32 + sc]:
                exp[base - LOW + r * bpr + c] = want[sr * 32 + sc]
    if bytes(m[LOW:HIGH]) != bytes(exp) or bytes(m[SCR:SCR + 6144]) != ground or x2 - 8 * k != x1:
        bad += 1
        if bad < 6:
            print("letter %d style %02X x %d y %d bpr %d k %d d %d: place %s, screen %s, r11 %d %d" % (
                ch, style, x, y, bpr, k, d, bytes(m[LOW:HIGH]) == bytes(exp), bytes(m[SCR:SCR + 6144]) == ground, x1, x2 - 8 * k))
print("test_textto: %d letters, %d failed" % (N, bad))
sys.exit(bad != 0)
