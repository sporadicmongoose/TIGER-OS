#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_ega64.py - (2026-12-28, the owner's idea) 64 color slots on any screen: each of
the GIME's 64 colors as a solid or a mix of what the screen has: 2 x 2 dots with 16
colors (3876 mixes; two bytes a color) and 4 (35; one byte), 17 levels of 4 x 4 with 2.
With 16 no two of the 64 are alike. Needs numpy (a tool; nothing of it runs in TIGER)."""
import itertools
import numpy as np
import look_ega as E


def lin(c):
    return np.array([v / 255 / 12.92 if v <= 10 else ((v / 255 + .055) / 1.055) ** 2.4 for v in E.rgb(c)])


def lab(x):
    a = np.cbrt(np.array([[.4122, .5363, .0514], [.2119, .6807, .1074], [.0883, .2817, .6300]]) @ x)
    return np.array([[.2105, .7936, -.0041], [1.9780, -2.4286, .4506], [.0259, .0783, -.8087]]) @ a


WANT = [lab(lin(c)) for c in range(64)]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def nearest(inks, n, grain):
    """-> for each of 64 the mix of n dots nearest to it, and how far off it is"""
    L = [lin(c) for c in inks]
    m = [(k, lab(sum(L[i] for i in k) / n), np.std([lab(L[i])[0] for i in k]))
         for k in itertools.combinations_with_replacement(range(len(inks)), n)]
    r = [min(((np.linalg.norm(a - t) + grain * g, np.linalg.norm(a - t), k) for k, a, g in m)) for t in WANT]
    return [x[2] for x in r], [x[1] for x in r]


def apart(inks, n, grain):
    """as nearest, but no mix used twice: the best share-out of all"""
    from scipy.optimize import linear_sum_assignment
    L = np.array([lin(c) for c in inks]); ms = np.array(list(itertools.combinations_with_replacement(range(len(inks)), n)))
    lm = np.array([lab(x) for x in L[ms].mean(1)]); g = np.array([lab(x)[0] for x in L])[ms].std(1)
    d = np.array([np.linalg.norm(lm - t, axis=1) for t in WANT])
    k = linear_sum_assignment(d + grain * g)[1]
    return [tuple(int(v) for v in ms[i]) for i in k], [d[c][i] for c, i in enumerate(k)]


M16, D16 = apart(E.pal(), 4, .10)
M4, D4 = nearest(E.INKS["TEAL"], 4, .10)
M4G, D4G = nearest(E.INKS["GREY"], 4, .10)
M2 = [round(16 * float(w[0]) ** 1.6) for w in WANT]


def chart(w, h, xs, how):
    """8 x 8 swatches -> rows of GIME codes; how: 16, "TEAL", "GREY", 2 or None (the real ones)"""
    out = [[0x3F] * (w * xs) for _ in range(h)]
    cw, ch = (w - 16) // 8, (h - 16) // 8
    order = [code(r, g, b) for r in range(4) for g in range(4) for b in range(4)]
    for k, c in enumerate(order):
        x0, y0 = (8 + k % 8 * cw) * xs, 8 + k // 8 * ch
        for y in range(y0, y0 + ch - 4):
            for x in range(x0, x0 + (cw - 4) * xs):
                if how is None:
                    v = c
                elif how == 16:
                    v = E.pal()[M16[c][int("0231"[(x & 1) | (y & 1) << 1])]]
                elif how == 2:
                    v = 0x3F if BAYER[y & 3][x & 3] < M2[c] else 0
                else:
                    v = E.INKS[how][(M4 if how == "TEAL" else M4G)[c][int("0231"[(x & 1) | (y & 1) << 1])]]
                out[y][x] = v
    return out


def code(r, g, b):
    return (r >> 1) << 5 | (g >> 1) << 4 | (b >> 1) << 3 | (r & 1) << 2 | (g & 1) << 1 | (b & 1)


if __name__ == "__main__":
    for n, m, d in (("16 colors", M16, D16), ("4, cyan", M4, D4), ("4, light grey", M4G, D4G)):
        print(n, "different:", len(set(m)), "exact:", sum(x < .01 for x in d), "close (<.06):", sum(x < .06 for x in d),
              "average off %.3f, most %.3f" % (np.mean(d), max(d)))
    print("2 colors, different:", len(set(M2)))
