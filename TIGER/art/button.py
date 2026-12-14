#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""A dialog button with any label, in the look of the Kernal's system buttons
(TIGER's UI, 0.527: tools/mkdbbtn.py's shape: rounded ends, a 1-pixel
shadow, 16 rows), as BitmapUp literal rows, for a dialog's DBUSRICON. The
label in BSW 8, centred, where the Kernal puts its buttons' words.
Usage: button.py LABEL NAME [WIDTH_BYTES]  -> the fcb lines on stdout."""
import sys, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
L = open(os.path.join(ROOT, "fonts", "tiger8.txt")).read().split("\n")
g = {}; i = 0
if L[0].startswith("height"): i = 1
while i < len(L) and L[i].startswith("char"):
    g[int(L[i].split()[1])] = L[i + 1:i + 9]; i += 9


def button(label, wb=None):
    tw = sum(len(g[ord(c)][0]) for c in label)
    wb = wb or (tw + 16 + 7) // 8
    W, H = wb * 8, 16
    p = [[0] * W for _ in range(H)]
    l, t, r, b = 2, 1, W - 3, 13
    def ins(x, y):
        for k, c in enumerate((2, 1)):
            if (y == t + k or y == b - k) and (x < l + c or x > r - c):
                return False
        return l <= x <= r and t <= y <= b
    for y in range(H):                      # the shadow, the same shape
        for x in range(W):
            if ins(x - 1, y - 1):
                p[y][x] = 1
    for y in range(H):
        for x in range(W):
            if ins(x, y):
                edge = not all(ins(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                p[y][x] = 1 if edge else 0
    x0 = (l + r + 1 - tw) // 2
    for c in label:
        gl = g[ord(c)]
        for rr, row in enumerate(gl):
            for k, ch in enumerate(row):
                if ch == "#" and 4 + rr < 13:
                    p[4 + rr][x0 + k] = 1
        x0 += len(gl[0])
    return wb, p


if __name__ == "__main__":
    label, name = sys.argv[1], sys.argv[2]
    wb, p = button(label, int(sys.argv[3]) if len(sys.argv) > 3 else None)
    print("%s_w%s equ     %d" % (name, " " * max(1, 10 - len(name)), wb))
    print(name)
    for row in p:
        bs = [int("".join(str(b) for b in row[k * 8:k * 8 + 8]), 2) for k in range(wb)]
        print("                fcb     $%02X,%s" % (0x80 + wb, ",".join("$%02X" % b for b in bs)))
