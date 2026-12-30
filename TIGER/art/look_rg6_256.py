#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_rg6_256.py - (2026-12-30, the owner's idea) the 256 swatches (RRRGGGBB) on RG6.
Black and green, or a black and white monitor: two colors mixed as on the first
Macintosh. The lightness is how many of 8 x 8 dots are lit, the hue is the weave.
On a color TV (tv...): four inks two dots wide, black, white, and the artifact colors
red and blue; 16 of them, 8 dots x 4 rows, mixed to the nearest color. In both all 256
differ. Red and blue change places from one reset to the next: SWAP gives the other.
  look_rg6_256.py table OUT.bin     2,048 bytes: 8 rows a color, 1 = lit
  look_rg6_256.py chart OUT.bin     a 6K picture for art/viewer: 16 x 16 swatches
  look_rg6_256.py tvtable OUT.bin   1,024 bytes: 4 rows a color
  look_rg6_256.py tvchart OUT.bin"""
import colorsys
import itertools
import sys
import numpy as np
from scipy.optimize import linear_sum_assignment

B2 = np.array([[0, 2], [3, 1]])
B4 = np.block([[4 * B2, 4 * B2 + 2], [4 * B2 + 3, 4 * B2 + 1]])
BAYER = np.block([[4 * B4, 4 * B4 + 2], [4 * B4 + 3, 4 * B4 + 1]])
Y, X = np.mgrid[0:8, 0:8]
R4 = np.array([0, 2, 1, 3])


def weave(phase):
    """the order the dots come on in: phase by phase, scattered inside each"""
    return (phase * 64 + BAYER).ravel().argsort().argsort().reshape(8, 8)


# grey, red, orange/yellow, green, cyan, blue, magenta
W = [weave(0 * X),
     weave(R4[(X - Y) % 4]),                                    # red: falling lines
     weave(R4[(X // 2 + Y // 2) % 2 * 2 + (X + Y) % 2]),         # yellow: small blocks
     weave(R4[Y % 4]),                                          # green: level lines
     weave(R4[(X + 2 * (Y // 2 % 2)) % 4]),                     # cyan: broken uprights
     weave(R4[(X + Y) % 4]),                                    # blue: rising lines
     weave(((X % 4 - 1.5) ** 2 + (Y % 4 - 1.5) ** 2 > 1).astype(int) * 2
           + ((X % 4 - 1.5) ** 2 + (Y % 4 - 1.5) ** 2 > 3).astype(int))]    # magenta: beads


def want(n):
    """-> the dots lit of 64, the weave"""
    c = [(n >> 5) / 7, (n >> 2 & 7) / 7, (n & 3) / 3]
    r, g, b = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c]
    h, s, _ = colorsys.rgb_to_hsv(*c)
    # lifted a little, as the first 16's patterns are: dark colors stay apart
    return 64 * (.2126 * r + .7152 * g + .0722 * b) ** .75, 0 if s < .2 else 1 + int(h * 6 + .5) % 6


def table():
    pats, seen = [], set()
    for w in range(7):
        for k in range(65):
            p = W[w] < k
            if p.tobytes() not in seen:
                seen.add(p.tobytes()); pats.append((w, k, p))
    cost = np.empty((256, len(pats)))
    for n in range(256):
        k, w = want(n)
        cost[n] = [(k - q) ** 2 + (0 if v == w else 60) for v, q, _ in pats]
    cost[0] = [0 if q == 0 else 1e6 for _, q, _ in pats]
    cost[255] = [0 if q == 64 else 1e6 for _, q, _ in pats]
    i = linear_sum_assignment(cost)[1]
    return [pats[j] for j in i]


# the inks as XRoar's TV shows them, sRGB: black, blue (dots 01), red (10), white (11)
INKS = ((5, 5, 5), (25, 92, 214), (178, 56, 14), (252, 252, 252))


def lin(c):
    v = np.array(c) / 255
    return np.where(v <= .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)


def lab(c):
    m = np.array([[.4124, .3576, .1805], [.2126, .7152, .0722], [.0193, .1192, .9505]])
    v = np.cbrt(np.maximum(m @ c / (.9505, 1, 1.089), 1e-4))
    return np.array([116 * v[1] - 16, 500 * (v[0] - v[1]), 200 * (v[1] - v[2])])


def tvtable(swap=False):
    """-> 256 blocks of 4 rows x 8 dots"""
    mix = [m for m in itertools.product(range(17), repeat=4) if sum(m) == 16]
    ink = np.array([lin(c) for c in INKS])
    have = np.array([lab(np.array(m) @ ink / 16) for m in mix])
    cost = np.empty((256, len(mix)))
    for n in range(256):
        cost[n] = ((have - lab(lin(((n >> 5) * 255 / 7, (n >> 2 & 7) * 255 / 7, (n & 3) * 255 / 3)))) ** 2).sum(1)
    cost[0] = [0 if m[0] == 16 else 1e6 for m in mix]
    cost[255] = [0 if m[3] == 16 else 1e6 for m in mix]
    out = []
    for i in linear_sum_assignment(cost)[1]:
        q = np.repeat((0, 2, 1, 3), [mix[i][k] for k in (0, 2, 1, 3)])[B4]     # dark to light, scattered
        hi, lo = q >> 1, q & 1
        out.append(np.stack((lo, hi) if swap else (hi, lo), 2).reshape(4, 8).astype(bool))
    return out


def tv(what, path, swap=False):
    P = np.array(tvtable(swap))
    assert len({p.tobytes() for p in P}) == 256
    out = np.packbits(P, axis=2)
    if what == "tvchart":
        s = np.zeros((192, 256), bool)
        for n in range(256):
            y, x = 8 + (n >> 4) * 11, (n & 15) * 16
            for yy in range(y, y + 10):
                for xx in range(x, x + 14):
                    s[yy, xx] = P[n][yy & 3, xx & 7]
        out = np.packbits(s, axis=1)
    open(path, "wb").write(out.tobytes())


def main():
    if sys.argv[1][:2] == "tv":
        return tv(sys.argv[1], sys.argv[2], "SWAP" in sys.argv)
    T = table()
    P = np.array([t[2] for t in T])
    assert len({p.tobytes() for p in P}) == 256
    off = [abs(T[n][1] - want(n)[0]) for n in range(256)]
    print("dots off: %.1f at most, %.2f on average; another weave than its hue's: %d"
          % (max(off), sum(off) / 256, sum(T[n][0] != want(n)[1] for n in range(256))))
    if sys.argv[1] == "table":
        out = np.packbits(P, axis=2)
    else:
        s = np.zeros((192, 256), bool)                          # counted from the screen's corner
        for n in range(256):
            y, x = 9 + (n >> 4) * 11, 9 + (n & 15) * 15
            s[y - 1:y + 10, x - 1:x + 14] = 1
            for yy in range(y, y + 9):
                for xx in range(x, x + 13):
                    s[yy, xx] = P[n][yy & 7, xx & 7]
        out = np.packbits(s, axis=1)
    open(sys.argv[2], "wb").write(out.tobytes())


if __name__ == "__main__":
    main()
