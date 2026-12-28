#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""screen_fonts.py - the fonts drawn for the 320 and 640 screens (tiger_faces.py) as system
fonts: fonts/tiger320.txt, tiger320s.txt, tiger640.txt, for tools/mkbsw.py. The system's own
characters, 127-132 (the logo, the CLEAR key, x, divide, squared, root), from fonts/tiger8n.txt,
two dots wide on the 640 screen."""
import os
import tiger_faces as F
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fonts")


def read(name):
    L = open(os.path.join(ROOT, name)).read().split("\n")
    h, i, g = 8, 0, {}
    if L[0].startswith("height"):
        h, i = int(L[0].split()[1]), 1
    while i < len(L) and L[i].startswith("char"):
        g[int(L[i].split()[1])] = L[i + 1:i + 1 + h]; i += 1 + h
    return g


# 320: narrower signs, so that the font fits the 768 bytes the system keeps for it (rows
# from the first inked one)
SIGNS = {"+": (2, ".#. ### .#."), "=": (2, "### ... ###"), "^": (1, ".#. #.#"), "1": (0, ".# ## .# .# .# .# .#"),
         "\x81": (3, "#.# .#. #.#"), "\x82": (2, ".#. ... ### ... .#."), "\x83": (1, "##. ..# .#. ###")}


def make(face, wide=1, base=6):
    """the capitals' foot is row 6: the baseline is one above the underline, as TIGER 8's"""
    o = read("tiger8n.txt")
    g = {k if isinstance(k, int) else ord(k): list(v) for k, v in face.items()}
    for c in range(127, max(o) + 1):
        g[c] = ["".join(x * wide for x in r) for r in ["." * len(o[c][0])] + o[c]]
    if wide == 1:
        for c, (y, r) in SIGNS.items():
            r = [x + "." for x in r.split()]; e = ["." * len(r[0])]
            g[ord(c)] = e * y + r + e * (9 - y - len(r))
    return "height 9 baseline %d\n" % base + "".join(
        "char %d %r\n%s\n" % (c, chr(c), "\n".join(g[c])) for c in sorted(g))


if __name__ == "__main__":
    for n, f, w in (("320", F.PEN320, 1), ("320s", F.PEN320S, 1), ("640", F.PEN640, 2)):
        open(os.path.join(ROOT, "tiger%s.txt" % n), "w").write(make(f, w))
