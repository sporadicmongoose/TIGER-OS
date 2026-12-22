#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Chess's pieces and its 3D board (2026-12-22): black and white at the
screen's full resolution, no artifact colour.

  python3 tools/chesspcs.py OUT.inc             the tables apps/chess.asm includes
  python3 tools/chesspcs.py --preview OUT.png   both boards, mocked up, 3x (needs PIL)

The pieces are drawn from shapes (a height of 1, the base at 0) and cut at
each size. Every piece has three bitmaps: its mask (the shape and a one-dot
halo around it: the dots it covers), White's (a black edge, white inside)
and Black's (black, with white lines). A bitmap starts with its width in
bytes and its height; then the rows, left dot = bit 7, set = black.

Sizes: 0 for the 2D board (20 rows); the 3D board's ranks, near to far,
use 24, 20 (the 2D one) and 17 rows (SIZE3D): three sizes keep Chess small
enough for the I/O Library to load beside it on a 64K Color Computer 2.

The 3D board: seen from behind the near rank, in perspective. The tables
give each rank's edge line, and for every line of the board its left end
and width; and where each square's piece stands."""
import sys

SIZES = [20, 24, 17]
SIZE3D = [1, 1, 1, 0, 0, 0, 2, 2]      # the 3D board's ranks, near to far
TYPES = ["P", "N", "B", "R", "Q", "K"]

# --- the shapes: u across (height units, 0 the middle), v up (0 the base) ---


def rect(x0, y0, x1, y1):
    return lambda u, v: x0 <= u <= x1 and y0 <= v <= y1


def circle(cx, cy, r):
    return lambda u, v: (u - cx) ** 2 + (v - cy) ** 2 <= r * r


def ellipse(cx, cy, rx, ry):
    return lambda u, v: ((u - cx) / rx) ** 2 + ((v - cy) / ry) ** 2 <= 1


def poly(pts):
    def inside(u, v):
        n, c = len(pts), False
        for i in range(n):
            (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
            if (y0 > v) != (y1 > v) and u < x0 + (v - y0) * (x1 - x0) / (y1 - y0):
                c = not c
        return c
    return inside


BASE = [rect(-.36, 0, .36, .07), rect(-.30, .06, .30, .13)]


def band(v, w):
    return rect(-w, v - .012, w, v + .012)


SHAPES = {
    "P": (BASE + [poly([(-.17, .13), (.17, .13), (.08, .48), (-.08, .48)]),
                  ellipse(0, .49, .17, .045), circle(0, .66, .15)],
          [band(.09, .26), band(.49, .13)]),
    "R": (BASE + [rect(-.22, .13, .22, .66),
                  poly([(-.22, .62), (.22, .62), (.29, .72), (-.29, .72)]),
                  rect(-.29, .72, .29, .84), rect(-.29, .84, -.17, .97),
                  rect(-.06, .84, .06, .97), rect(.17, .84, .29, .97)],
          [band(.09, .26), band(.24, .17), band(.70, .2)]),
    "N": (BASE + [poly([(-.26, .13), (.28, .13), (.31, .36), (.28, .58), (.19, .78),
                        (.07, .91), (.03, 1.0), (-.05, .90), (-.17, .84), (-.30, .70),
                        (-.40, .58), (-.37, .51), (-.25, .51), (-.12, .55), (-.03, .49),
                        (-.16, .37), (-.24, .25)])],
          [band(.09, .26), circle(-.15, .74, .04),
           poly([(.21, .60), (.25, .60), (.15, .80), (.11, .80)])]),
    "B": (BASE + [poly([(-.16, .13), (.16, .13), (.09, .43), (-.09, .43)]),
                  ellipse(0, .45, .18, .045), ellipse(0, .62, .16, .17),
                  poly([(-.12, .73), (.12, .73), (0, .89)]), circle(0, .93, .05)],
          [band(.09, .26), band(.45, .13),
           poly([(-.01, .60), (.03, .57), (.12, .71), (.08, .74)])]),
    "Q": (BASE + [poly([(-.20, .13), (.20, .13), (.11, .50), (-.11, .50)]),
                  ellipse(0, .52, .20, .045),
                  poly([(-.13, .54), (.13, .54), (.30, .82), (.22, .72), (.15, .88),
                        (.075, .74), (0, .92), (-.075, .74), (-.15, .88), (-.22, .72),
                        (-.30, .82)]),
                  circle(.29, .83, .055), circle(-.29, .83, .055), circle(.15, .89, .055),
                  circle(-.15, .89, .055), circle(0, .94, .055)],
          [band(.09, .26), band(.52, .15), band(.60, .14)]),
    "K": (BASE + [poly([(-.20, .13), (.20, .13), (.12, .48), (-.12, .48)]),
                  ellipse(0, .50, .20, .045),
                  poly([(-.14, .52), (.14, .52), (.26, .72), (.20, .79), (-.20, .79),
                        (-.26, .72)]),
                  ellipse(0, .77, .21, .05), rect(-.035, .78, .035, 1.0),
                  rect(-.12, .86, .12, .92)],
          [band(.09, .26), band(.50, .15), band(.70, .19)]),
}


def raster(fns, h, wbytes, ss=4):
    """the shape at h rows, wbytes wide, centred: a grid of booleans"""
    w = wbytes * 8
    g = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            hit = 0
            for sy in range(ss):
                for sx in range(ss):
                    u = (x + (sx + .5) / ss - w / 2) / h
                    v = 1 - (y + (sy + .5) / ss) / h
                    v = v * 1.03 - .015          # a dot's margin top and bottom
                    if any(f(u, v) for f in fns):
                        hit += 1
            g[y][x] = hit * 2 >= ss * ss
    return g


def piece(t, h):
    body, lines = SHAPES[t]
    wbytes = (int(h * .84) + 2 + 7) // 8
    s = raster(body, h, wbytes)
    d = raster(lines, h, wbytes)
    w = wbytes * 8

    def at(g, x, y):
        return 0 <= x < w and 0 <= y < h and g[y][x]
    mask = [[any(at(s, x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
             for x in range(w)] for y in range(h)]
    edge = [[s[y][x] and not all(at(s, x + dx, y + dy) for dx, dy in
                                 ((1, 0), (-1, 0), (0, 1), (0, -1)))
             for x in range(w)] for y in range(h)]
    white = [[edge[y][x] or (s[y][x] and d[y][x]) for x in range(w)] for y in range(h)]
    black = [[s[y][x] and not (d[y][x] and not edge[y][x]) for x in range(w)]
             for y in range(h)]
    return wbytes, h, mask, white, black


def rows(g):
    out = []
    for r in g:
        for i in range(0, len(r), 8):
            b = 0
            for bit in range(8):
                if r[i + bit]:
                    b |= 0x80 >> bit
            out.append(b)
    return out


# --- the 3D board: z from 12 (the near edge) to 20 (the far), 8 wide ---
Z0, K_Y, Y_H, K_X, CX = 12, 3810.0, -130.5, 360.0, 128


def rank_y(k):
    return Y_H + K_Y / (Z0 + k)


def board3d():
    ry = [int(round(rank_y(k))) for k in range(9)]           # 187 .. 60
    top, bot = ry[8], ry[0]
    lines = []
    for y in range(top, bot + 1):
        z = K_Y / (y + .5 - Y_H)
        half = K_X * 4 / z
        left = int(round(CX - half))
        lines.append((left, int(round(2 * half))))
    pos = []
    for r in range(8):
        zc = Z0 + r + .5
        yb = int(round(Y_H + K_Y / zc)) + 2
        for f in range(8):
            pos.append((int(round(CX + K_X * (f - 3.5) / zc)), yb))
    return ry, lines, pos


def fcb(vals, per=16):
    out = []
    for i in range(0, len(vals), per):
        out.append("                fcb     " + ",".join(f"${v:02X}" for v in vals[i:i + per]))
    return "\n".join(out)


def write_inc(path):
    o = ["; chesspcs.inc - made by tools/chesspcs.py: do not edit", ""]
    o.append("; pieces: [size * 6 + type - 1] -> offset from cp_tab of: width bytes,")
    o.append("; height, then the mask, White's and Black's rows")
    labels = []
    body = []
    for si, h in enumerate(SIZES):
        for t in TYPES:
            wb, hh, m, wh, bl = piece(t, h)
            lab = f"cp_{si}{t}"
            labels.append(lab)
            body.append(f"{lab}          fcb     {wb},{hh}")
            body.append(fcb(rows(m) + rows(wh) + rows(bl)))
    o.append("; the size for each rank of the 3D board, near first")
    o.append("cp_size3        fcb     " + ",".join(str(v) for v in SIZE3D))
    o.append("cp_tab          fdb     " + ",".join(f"{lb}-cp_tab" for lb in labels[:12]))
    for i in range(12, len(labels), 12):
        o.append("                fdb     " + ",".join(f"{lb}-cp_tab" for lb in labels[i:i + 12]))
    o += body
    ry, lines, pos = board3d()
    o.append("")
    o.append("; the 3D board: each rank's near and far lines (9, near first)")
    o.append(f"B3_TOP          equ     {ry[8]}")
    o.append(f"B3_BOT          equ     {ry[0]}")
    o.append("b3_ry           " + fcb(ry).strip())
    o.append("; every line B3_TOP..B3_BOT: the board's left end, its width")
    o.append("b3_line")
    o.append(fcb([v for ln in lines for v in ln]))
    o.append("; each square (rank * 8 + file, near rank first): where its piece's base")
    o.append("; is centred: x, y")
    o.append("b3_pos")
    o.append(fcb([v for p in pos for v in p]))
    open(path, "w").write("\n".join(o) + "\n")


def preview(path):
    from PIL import Image
    W, H = 256, 192
    img = Image.new("1", (W * 2 + 8, H), 1)
    px = img.load()
    start = ["RNBQKBNR", "PPPPPPPP", "", "", "", "", "pppppppp", "rnbqkbnr"]

    def dark(x, y):
        return ((x >> 1) + (y >> 1)) & 1

    def blit(ox, oy, p, black):
        wb, h, m, wh, bl = p
        for y in range(h):
            for x in range(wb * 8):
                if m[y][x] and 0 <= ox + x < img.size[0] and 0 <= oy + y < H:
                    px[ox + x, oy + y] = 0 if (bl if black else wh)[y][x] else 1
    # 2D: 24 x 21 squares, x 8, y 16
    for r in range(8):
        for f in range(8):
            x0, y0 = 8 + f * 24, 16 + (7 - r) * 21
            for y in range(21):
                for x in range(24):
                    if (r + f) % 2 == 0 and dark(x0 + x, y0 + y):
                        px[x0 + x, y0 + y] = 0
            row = start[r]
            if f < len(row) and row[f] != ".":
                ch = row[f]
                p = piece(ch.upper(), SIZES[0])
                blit(x0 + 12 - p[0] * 4, y0 + 20 - p[1], p, ch.islower())
    # 3D
    ox = W + 8
    ry, lines, pos = board3d()
    for i, (left, width) in enumerate(lines):
        y = ry[8] + i
        k = max(r for r in range(8) if ry[r] >= y) if y <= ry[0] else 0
        for f in range(8):
            a = left + width * f // 8
            b = left + width * (f + 1) // 8
            for x in range(a, b):
                if (k + f) % 2 == 0 and dark(x, y):
                    px[ox + x, y] = 0
        px[ox + left, y] = 0
        px[ox + left + width, y] = 0
    for r in range(7, -1, -1):
        for f in range(8):
            row = start[r]
            if f < len(row):
                ch = row[f]
                si = SIZE3D[r]
                p = piece(ch.upper(), SIZES[si])
                x, yb = pos[r * 8 + f]
                blit(ox + x - p[0] * 4, yb - p[1], p, ch.islower())
    img = img.resize((img.size[0] * 3, H * 3), Image.NEAREST)
    img.save(path)


if __name__ == "__main__":
    if sys.argv[1] == "--preview":
        preview(sys.argv[2])
    else:
        write_inc(sys.argv[1])
