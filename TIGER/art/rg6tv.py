#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""rg6tv.py - (2026-12-27) RG6 with colour fills. The screen is the black and
white design as it is: the same layout, 60-column font, icons and outlines, by the
dot. Red and blue are only an option to fill something in, and only where the
white area holds whole 2-dot pixels: a fill covers a pair of dots starting on an
even column when both are in the area, at least 2 pixels across. Nothing moves or
grows to make room for a colour.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import look_coco3_desk as D                               # noqa: E402
import look_ladder as L                                   # noqa: E402


def desktop(colour=True):
    """-> 192 rows of 256 bits"""
    D.XS, D.W, D.H, D.FONT = 1, 256, 192, (L.F8N, 5)
    D.PAIRS = colour                                      # the stripes in whole pixels
    s = L.small(); D.PAIRS = False
    o = L.dots(s, False)
    if not colour:
        return o
    for y, r in enumerate(s.p):
        fill = [None] * 128
        for x in range(0, 256, 2):
            a, b = r[x], r[x + 1]
            if a == b == D.AS:
                fill[x // 2] = "O"
            elif a[0] == b[0] == "i" and o[y][x] and o[y][x + 1]:     # white here, in colour elsewhere
                if a[1][1] == b[1][1] == "O":
                    fill[x // 2] = "O"
                elif a[1][0] == b[1][0] == "Q":
                    fill[x // 2] = "B"
        for k, c in enumerate(fill):
            if c and (r[k * 2] == D.AS or c in (fill[k - 1] if k else None, fill[k + 1] if k < 127 else None)):
                o[y][k * 2], o[y][k * 2 + 1] = (1, 0) if c == "O" else (0, 1)
    return o
