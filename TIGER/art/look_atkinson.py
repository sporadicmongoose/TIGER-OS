#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_atkinson.py - (2026-12-28, the owner's idea) a photograph in the interface's own
colors, three ways: the nearest color, mixes of 2 x 2 dots from the 64-slot table's
kind, and Bill Atkinson's dither (the Macintosh's): each dot's error is shared by six
dots after it, an eighth each, so a quarter is let go and light and dark stay clean."""
import itertools
import os
import numpy as np
from PIL import Image, ImageEnhance
import look_ega as E
from look_ega64 import lin, lab

HERE = os.path.dirname(os.path.abspath(__file__))


def photo(w, h):
    im = Image.open(os.path.join(HERE, "photos", "parrot.jpg")).convert("RGB")
    hh = im.width * 45 // 64
    im = im.crop((0, 90, im.width, 90 + hh)).resize((w, h), Image.LANCZOS)
    a = np.asarray(ImageEnhance.Color(im).enhance(1.25), float) / 255
    return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)


def near(L):
    """the nearest of the colors L, by a table of 32 steps a gun"""
    ax = (np.arange(32) / 31) ** 2.2
    g = np.stack(np.meshgrid(ax, ax, ax, indexing="ij"), -1).reshape(-1, 3)
    B = np.array([lab(x) for x in L]); G = np.array([lab(x) for x in g])
    return ((G[:, None] - B[None]) ** 2).sum(2).argmin(1).reshape(32, 32, 32)


def step(v):
    return min(31, max(0, int(max(v, 0) ** (1 / 2.2) * 31 + .5)))


def atkinson(a, inks):
    h, w, _ = a.shape
    L = [lin(c) for c in inks]; T = near(L); LL = [tuple(x) for x in L]
    p = [[list(v) for v in r] for r in a.tolist()]
    out = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = p[y][x]; k = int(T[step(v[0]), step(v[1]), step(v[2])]); out[y][x] = inks[k]; q = LL[k]
            e = [(v[i] - q[i]) / 8 for i in range(3)]
            for dx, dy in ((1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)):
                if 0 <= x + dx < w and y + dy < h:
                    t = p[y + dy][x + dx]; t[0] += e[0]; t[1] += e[1]; t[2] += e[2]
    return out


def mixed(a, inks):
    """2 x 2 dots, the mix chosen dot by dot: what a table can do"""
    L = np.array([lin(c) for c in inks]); ms = np.array(list(itertools.combinations_with_replacement(range(len(inks)), 4)))
    A = L[ms].mean(1); Lt = np.array([lab(x)[0] for x in L]); g = Lt[ms].std(1); lm = np.array([lab(x) for x in A])
    ax = (np.arange(32) / 31) ** 2.2; T = {}
    out = []
    for y, r in enumerate(a):
        q = []
        for x, v in enumerate(r):
            k = tuple(step(i) for i in v)
            if k not in T:
                T[k] = ms[np.argmin(np.linalg.norm(lm - lab(ax[list(k)]), axis=1) + .1 * g)]
            q.append(inks[T[k][int("0231"[(x & 1) | (y & 1) << 1])]])
        out.append(q)
    return out


def solid(a, inks):
    T = near([lin(c) for c in inks])
    return [[inks[int(T[step(v[0]), step(v[1]), step(v[2])])] for v in r] for r in a]


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)


def swatches(a, inks, share=False):
    """the 256 swatches (look_ega256.py): each dot's byte RRRGGGBB, looked up; share: its
    error by Atkinson's rule first, so that 4 blues and 8 reds don't show as steps"""
    import look_ega256 as Q
    T = Q.table()[0]
    h, w, _ = a.shape
    if share:
        p = [[list(v) for v in r] for r in srgb(a).tolist()]
    else:
        p = srgb(a).tolist()
    out = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = p[y][x]
            q = [min(m, max(0, int(v[i] * m + .5))) for i, m in enumerate((7, 7, 3))]
            out[y][x] = inks[T[q[0] << 5 | q[1] << 2 | q[2]][int("0231"[(x & 1) | (y & 1) << 1])]]
            if share:
                e = [(v[i] - q[i] / m) / 8 for i, m in enumerate((7, 7, 3))]
                for dx, dy in ((1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)):
                    if 0 <= x + dx < w and y + dy < h:
                        t = p[y + dy][x + dx]; t[0] += e[0]; t[1] += e[1]; t[2] += e[2]
    return out


def shared(a, inks):
    return swatches(a, inks, True)
