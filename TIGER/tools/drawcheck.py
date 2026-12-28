#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""drawcheck.py - the Kernal's own drawing goes through the jump table (2026-12-28), and so
does a module's that knows the Kernal's own names.

A screen's driver takes the drawing over by writing its addresses into the jump
table's entries (docs/drivers.md, "The drawing entries"). A Kernal routine that
calls k_Rectangle itself would still draw in the 1-bit screen, so it calls
Rectangle, the entry: the same three bytes. The routines that draw in the 1-bit
screen may call each other."""
import glob
import re
import sys

NAMES = ("Rectangle InvertRectangle HorizontalLine VerticalLine InvertLine FrameRectangle DrawPoint DrawLine "
         "BitmapUp BitmapClip BitOtherClip PutChar SmallPutChar RecoverRectangle RecoverLine ImprintRectangle").split()
CALL = re.compile(r"\s(l?bsr|l?bra|jsr|jmp)\s+k_(%s)\b" % "|".join(NAMES))
INSIDE = {("kernal/graph.asm", "HorizontalLine"),       # Rectangle's rows, one by one
          ("kernal/saveunder.asm", "RecoverRectangle")}  # RecoverLine: one row of it
bad = 0
for f in sorted(glob.glob("kernal/*.asm") + glob.glob("apps/**/*.asm", recursive=True) + glob.glob("drivers/*.asm")):
    for n, line in enumerate(open(f), 1):
        m = CALL.search(line.split(";")[0])
        if m and (f, m[2]) not in INSIDE:
            bad += 1
            print("drawcheck: %s:%d: k_%s called; call %s" % (f, n, m[2], m[2]))
print("drawcheck: %d calls round the drawing entries" % bad)
sys.exit(bad != 0)
