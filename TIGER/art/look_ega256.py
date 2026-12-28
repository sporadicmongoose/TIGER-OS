#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_ega256.py - (2026-12-28, the owner's idea) 256 colors on the 16-color screen:
8 reds x 8 greens x 4 blues (3-3-2 bits, one byte), each its own mix of 2 x 2 dots."""
import itertools
import numpy as np
from scipy.optimize import linear_sum_assignment
import look_ega as E
from look_ega64 import lin, lab


def want(n):
    v = np.array([(n >> 5) / 7, (n >> 2 & 7) / 7, (n & 3) / 3])
    return np.where(v <= .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)


def table():
    L = np.array([lin(c) for c in E.pal()]); ms = np.array(list(itertools.combinations_with_replacement(range(16), 4)))
    lm = np.array([lab(x) for x in L[ms].mean(1)]); g = np.array([lab(x)[0] for x in L])[ms].std(1)
    d = np.array([np.linalg.norm(lm - lab(want(n)), axis=1) for n in range(256)])
    k = linear_sum_assignment(d + .1 * g)[1]
    return [tuple(int(v) for v in ms[i]) for i in k], [d[n][i] for n, i in enumerate(k)]


def chart(T, real=False):
    """16 x 16 -> 320 x 225 of palette numbers (or, real, of 8-bit colors)"""
    out = [[(255, 255, 255) if real else 0x3F] * 320 for _ in range(225)]
    for n in range(256):
        r, g, b = n >> 5, n >> 2 & 7, n & 3
        x0, y0 = 8 + (b & 1) * 152 + g * 19, 4 + (b >> 1) * 110 + r * 13
        for y in range(y0, y0 + 12):
            for x in range(x0, x0 + 18):
                out[y][x] = (r * 255 // 7, g * 255 // 7, b * 85) if real else E.pal()[T[n][int("0231"[(x & 1) | (y & 1) << 1])]]
    return out


if __name__ == "__main__":
    T, d = table()
    print("different:", len(set(T)), "close (<.06):", sum(x < .06 for x in d), "average %.3f, most %.3f" % (np.mean(d), max(d)))
    n = 16
    print("pairs, order left out:", n * (n + 1) // 2, " with quarters:", n + n * (n - 1) // 2 * 3, " four to a block:", len(list(itertools.combinations_with_replacement(range(16), 4))))
