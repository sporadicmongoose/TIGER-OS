#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tiger9.py - TIGER's 9-high fonts, made from TIGER 8 (fonts/tiger8.txt, drawn
from scratch for TIGER). They replace the Berkeley BSW 9 fonts that were kept
for comparison only (2026-12-14: the tree under the GPL; GEOS's own fonts are
not in it):

  fonts/tiger9.txt      9 high, baseline 6 (BSW 9's metrics, for a CoCo 3 at
                        320 wide): TIGER 8 with a blank row on top
  fonts/tiger9_640.txt  the same, every column doubled (a CoCo 3 at 640 wide)
  fonts/tiger9w.txt     composite-safe: one column wider, every lit pixel also
                        lighting the one to its right, so a letter stays white
                        on an artifact-colour screen (make SYSFONT=fonts/tiger9w.txt)

Usage: tiger9.py   (writes the three files)
"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
F = os.path.join(HERE, "..", "fonts")


def read(path):
    L = open(path).read().split("\n")
    h, b, i = 8, 5, 0
    if L[0].startswith("height"):
        h, b, i = int(L[0].split()[1]), int(L[0].split()[3]), 1
    g = []
    while i < len(L) and L[i].startswith("char"):
        g.append((L[i], L[i + 1:i + 1 + h]))
        i += 1 + h
    return h, b, g


def write(path, h, b, g):
    out = ["height %d baseline %d" % (h, b)]
    for head, rows in g:
        out.append(head)
        out += rows
    open(path, "w").write("\n".join(out) + "\n")


h, b, g = read(os.path.join(F, "tiger8.txt"))
nine = [(head, ["." * len(rows[0])] + rows) for head, rows in g]
write(os.path.join(F, "tiger9.txt"), h + 1, b + 1, nine)
write(os.path.join(F, "tiger9_640.txt"), h + 1, b + 1,
      [(head, ["".join(c + c for c in r) for r in rows]) for head, rows in nine])
wide = []
for head, rows in nine:
    if head.startswith("char 32 "):
        wide.append((head, [r + "." for r in rows]))
        continue
    wide.append((head, ["".join("#" if (x < len(r) and r[x] == "#") or (x >= 1 and r[x - 1] == "#") else "."
                                for x in range(len(r) + 1)) for r in rows]))
write(os.path.join(F, "tiger9w.txt"), h + 1, b + 1, wide)
