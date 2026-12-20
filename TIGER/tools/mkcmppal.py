#!/usr/bin/env python3
"""mkcmppal.py - the Color Computer 3's RGB-to-composite palette table for
drivers/video3.asm (2026-12-19: programs give colours as RGB codes; on a
composite monitor the driver writes the composite code that looks nearest).

An RGB code is R1 G1 B1 R0 G0 B0 (two bits a gun). A composite code is two
bits of intensity (5-4) and a hue (3-0; 0 grey). The composite colours are
modelled from the GIME's measured output voltages (the same model the
emulators use): intensity's grey level and colour swing, 15 hues round the
colour wheel. Each RGB code takes the composite code nearest in a simple
perceptual space (luma weighted twice). Prints the table as lwasm source."""
import math
import sys

RGB_LEVEL = [0.000, 0.460, 0.736, 0.920]
V = [0.000, 0.170, 0.380, 0.580, 0.750]
BURST_LOW = -0.210
INTENS = [(V[0], BURST_LOW, V[2]), (V[1], V[0], V[3]), (V[2], V[1], V[4]), (V[4], V[2], V[4])]


def rgb_of_rgbcode(c):
    r = RGB_LEVEL[((c >> 4) & 2) | ((c >> 2) & 1)]
    g = RGB_LEVEL[((c >> 3) & 2) | ((c >> 1) & 1)]
    b = RGB_LEVEL[((c >> 2) & 2) | (c & 1)]
    return r, g, b


def rgb_of_cmpcode(c):
    inten, hue = c >> 4, c & 15
    grey, lo, hi = (v / V[4] + 0.20 for v in INTENS[inten])
    if hue == 0 or c == 63:
        y, u, v = grey, 0.0, 0.0
    else:
        ph = ((hue + (hue >= 12)) + 9) % 16
        a = 2 * math.pi * ph / 16 + 2 * math.pi * 15 / 1600
        u = (hi - lo) / 2 * math.sin(a) / 1.414 / 0.504
        v = (hi - lo) / 2 * math.cos(a) / 1.414 / 0.711
        y = (hi + lo) / 2
    r = y + 1.402 * v
    g = y - 0.344136 * u - 0.714136 * v
    b = y + 1.772 * u
    return tuple(min(1.0, max(0.0, k)) for k in (r, g, b))


def space(rgb):
    r, g, b = rgb
    y = 0.299 * r + 0.587 * g + 0.114 * b
    return (2 * y, r - y, b - y)


def main():
    cmp = [space(rgb_of_cmpcode(c)) for c in range(64)]
    out = []
    for c in range(64):
        s = space(rgb_of_rgbcode(c))
        best = min(range(64), key=lambda k: sum((a - b) ** 2 for a, b in zip(s, cmp[k])))
        out.append(best)
    out[0], out[63] = 0, 48                 # black and white exactly
    w = sys.stdout.write
    w("; v_cmp: RGB code -> composite code (made by tools/mkcmppal.py)\n")
    for i in range(0, 64, 16):
        w("%-16sfcb     %s\n" % ("v_cmp" if i == 0 else "", ",".join("$%02X" % x for x in out[i:i + 16])))


if __name__ == "__main__":
    main()
