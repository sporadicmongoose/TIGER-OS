#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Solitaire's black-and-white deck (2026-12-19): full-resolution card art,
one bit a dot, no artifact colour.

  python3 tools/solcards.py OUT.inc            the tables apps/solitaire.asm includes
  python3 tools/solcards.py --preview OUT.png  a mock table of cards, 3x

Hearts and diamonds are drawn hollow, clubs and spades solid, so red and
black can be told apart without colour. Every bitmap starts with two bytes:
its width in bytes and its height in rows; then the rows, left dot = bit 7,
a set bit = a black dot."""
import sys

RANK = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "2": [".###.", "#...#", "....#", "..##.", ".#...", "#....", "#####"],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    "10": [".#..##.", "##.#..#", ".#.#..#", ".#.#..#", ".#.#..#", ".#.#..#", "###.##."],
    "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
}
RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

SMALL = {   # 7 x 7: hearts, diamonds hollow; clubs, spades solid
    "H": [".##.##.", "#..#..#", "#.....#", "#.....#", ".#...#.", "..#.#..", "...#..."],
    "D": ["...#...", "..#.#..", ".#...#.", "#.....#", ".#...#.", "..#.#..", "...#..."],
    "C": ["..###..", "..###..", "##.#.##", "#######", "##.#.##", "...#...", "..###.."],
    "S": ["...#...", "..###..", ".#####.", "#######", "#######", ".#.#.#.", "..###.."],
}
SUITS = ["H", "D", "C", "S"]


def big(suit, n=15):
    """A large suit, n x n, from its geometry; hollow for the red suits."""
    c = (n - 1) / 2
    def inside(x, y):
        if suit == "D":
            return abs(x - c) / (c + 0.3) + abs(y - c) / (c + 0.6) <= 1
        if suit == "H":
            r = n / 4.1
            if y <= c * 0.62:
                return ((x - (c - r)) ** 2 + (y - c * 0.55) ** 2 <= r * r * 1.08
                        or (x - (c + r)) ** 2 + (y - c * 0.55) ** 2 <= r * r * 1.08)
            return abs(x - c) <= (n - 1 - y) * (c + 0.5) / (n - 1 - c * 0.62)
        if suit == "S":
            yy = n - 1 - y - 3                  # a heart upside down, a stem
            r = n / 4.4
            body = False
            if yy <= c * 0.62:
                body = ((x - (c - r)) ** 2 + (yy - c * 0.55) ** 2 <= r * r * 1.05
                        or (x - (c + r)) ** 2 + (yy - c * 0.55) ** 2 <= r * r * 1.05)
            elif yy < n:
                body = abs(x - c) <= (n - 1 - yy) * (c + 0.5) / (n - 1 - c * 0.62)
            stem = y >= n - 5 and abs(x - c) <= (y - (n - 5)) * 0.9 + 0.6
            return body or stem
        if suit == "C":
            r = n / 4.6
            for cx, cy in ((c, r + 0.2), (c - r * 1.15, c + 0.6), (c + r * 1.15, c + 0.6)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r * 1.15:
                    return True
            if abs(x - c) <= 0.6 and y >= c - 1:
                return True
            return y >= n - 4 and abs(x - c) <= (y - (n - 4)) * 1.0 + 0.6
    g = [[inside(x, y) for x in range(n)] for y in range(n)]
    if suit in "HD":                            # hollow: the shape's edge only
        def at(x, y):
            return 0 <= x < n and 0 <= y < n and g[y][x]
        g = [[g[y][x] and not (at(x - 1, y) and at(x + 1, y) and at(x, y - 1) and at(x, y + 1))
              for x in range(n)] for y in range(n)]
    return ["".join("#" if v else "." for v in row) for row in g]


COURT = {   # 16 x 18, a simple figure each
    "J": [
        "......####......",
        "....########....",
        "...##########.#.",
        "..############..",
        "..#..........#..",
        "..#..##..##..#..",
        "..#..........#..",
        "..#....##....#..",
        "..#..........#..",
        "..#...####...#..",
        "...#........#...",
        "....########....",
        "......#..#......",
        "...####..####...",
        "..#..#.##.#..#..",
        ".#..#..##..#..#.",
        ".#.#...##...#.#.",
        ".##....##....##.",
    ],
    "Q": [
        "...#...#...#....",
        "...##.###.##....",
        "...#########....",
        "..#.#.#.#.#.#...",
        ".#############..",
        ".##.........##..",
        ".#..##...##..#..",
        ".#...........#..",
        ".#.....#.....#..",
        ".##...###...##..",
        ".###.......###..",
        ".####.....####..",
        "..##.#####.##...",
        "...#..#.#..#....",
        "..#..#...#..#...",
        ".#..#.....#..#..",
        ".#.#..#.#..#.#..",
        ".##....#....##..",
    ],
    "K": [
        "..#..#..#..#..#.",
        "..##.##.##.##.#.",
        "..#############.",
        "..#.#.#.#.#.#.#.",
        "..#############.",
        "...#.........#..",
        "...#.##...##.#..",
        "...#.........#..",
        "...#....#....#..",
        "...#..#####..#..",
        "..##.##...##.##.",
        "..#.#########.#.",
        "..#..#######..#.",
        "..#...#####...#.",
        "...#...###...#..",
        "....#...#...#...",
        ".....#.....#....",
        "......#####.....",
    ],
}


def rows_bytes(rows):
    w = max(len(r) for r in rows)
    wb = (w + 7) // 8
    out = []
    for r in rows:
        r = r.ljust(wb * 8, ".")
        for i in range(wb):
            v = 0
            for b in range(8):
                if r[i * 8 + b] == "#":
                    v |= 0x80 >> b
            out.append(v)
    return wb, len(rows), out


# The card: 30 x 38, at a byte-aligned x
CW, CH = 30, 38
L_RANK = (2, 2)     # top-left rank
L_SUIT = (2, 11)    # the small suit under it
R_SUIT = (21, 2)    # the small suit at the top right (seen when cards overlap)
L_BIG = (11, 16)    # the large suit (15 x 15)
L_COURT = (11, 14)  # the court figure (16 x 18)

BACK_TILE = ["##....##", "#......#", "...##...", "..####..", "..####..", "...##...", "#......#", "##....##"]


def card_pixels(rank, suit):
    """-> CH rows of CW booleans (True = black), as the 6809 draws it."""
    g = [[False] * CW for _ in range(CH)]
    for x in range(CW):
        g[0][x] = g[CH - 1][x] = True
    for y in range(CH):
        g[y][0] = g[y][CW - 1] = True
    for x, y in ((0, 0), (CW - 1, 0), (0, CH - 1), (CW - 1, CH - 1)):
        g[y][x] = False                         # rounded corners
    def put(rows, ox, oy):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    g[oy + j][ox + i] = True
    put(RANK[rank], *L_RANK)
    put(SMALL[suit], *L_SUIT)
    put(SMALL[suit], *R_SUIT)
    if rank in COURT:
        put(COURT[rank], *L_COURT)
    else:
        put(big(suit), *L_BIG)
    return g


def back_pixels():
    g = [[False] * CW for _ in range(CH)]
    for x in range(CW):
        g[0][x] = g[CH - 1][x] = True
    for y in range(CH):
        g[y][0] = g[y][CW - 1] = True
    for x, y in ((0, 0), (CW - 1, 0), (0, CH - 1), (CW - 1, CH - 1)):
        g[y][x] = False
    for y in range(2, CH - 2):
        for x in range(2, CW - 2):
            g[y][x] = BACK_TILE[y % 8][x % 8] == "#"
    return g


def emit(path):
    o = ["; solcards.inc - generated by tools/solcards.py: Solitaire's deck.",
         "; Each bitmap: width in bytes, height, then the rows (bit 7 = left dot,",
         "; a set bit = black). Do not edit; change the script.", ""]
    def table(name, bms, comment=""):
        o.append(f"{name}{' ' * max(1, 16 - len(name))}; {comment}" if comment else name)
        for label, rows in bms:
            wb, h, data = rows_bytes(rows)
            o.append(f"                fcb     {wb},{h}            ; {label}")
            for i in range(0, len(data), 8):
                o.append("                fcb     " + ",".join(f"${v:02X}" for v in data[i:i + 8]))
    # the rank glyphs, a fixed stride: 2 + 7 bytes each
    table("sc_rank", [(r, RANK[r]) for r in RANKS], "13 x (1,7, 7 rows)")
    table("sc_ssuit", [(s, SMALL[s]) for s in SUITS], "4 x (1,7, 7 rows)")
    table("sc_bsuit", [(s, big(s)) for s in SUITS], "4 x (2,15, 30 bytes)")
    table("sc_court", [(r, COURT[r]) for r in "JQK"], "3 x (2,18, 36 bytes)")
    o.append("sc_back         ; the back's 8 x 8 tile")
    o.append("                fcb     " + ",".join(f"${rows_bytes([r])[2][0]:02X}" for r in BACK_TILE))
    for k, v in (("SC_RX", L_RANK[0]), ("SC_RY", L_RANK[1]), ("SC_LX", L_SUIT[0]),
                 ("SC_LY", L_SUIT[1]), ("SC_SX", R_SUIT[0]), ("SC_SY", R_SUIT[1]),
                 ("SC_BX", L_BIG[0]), ("SC_BY", L_BIG[1]), ("SC_CX", L_COURT[0]),
                 ("SC_CY", L_COURT[1])):
        o.insert(4, f"{k:16s}equ     {v}")
    open(path, "w").write("\n".join(o) + "\n")


def preview(path):
    from PIL import Image
    W, H = 256, 192
    img = Image.new("1", (W, H), 1)
    px = img.load()
    def draw(g, x0, y0, rows=CH):
        for y in range(min(rows, CH)):
            for x in range(CW):
                if 0 <= y0 + y < H:
                    px[x0 + x, y0 + y] = 0 if g[y][x] else 1
    for x in range(W):
        px[x, 12] = 0
    xs = [16, 48, 80, 112, 144, 176, 208]
    draw(back_pixels(), xs[0], 16)
    for i, (r, s) in enumerate((("7", "C"), ("9", "D"), ("K", "H"))):
        draw(card_pixels(r, s), xs[1] + i * 10, 16)
    for i, s in enumerate(SUITS):
        draw(card_pixels("A", s), xs[3 + i], 16)
    seq = [("K", "S"), ("Q", "H"), ("J", "C"), ("10", "D"), ("9", "S"), ("8", "H"), ("7", "C"),
           ("6", "D"), ("5", "S"), ("4", "H"), ("3", "C"), ("2", "D")]
    for c in range(7):
        y = 58
        for k in range(c):
            draw(back_pixels(), xs[c], y, 6)
            y += 6
        cards = seq[c:c + 1] if c < 6 else seq
        step = 10 if len(cards) < 8 else 7
        for k, (r, s) in enumerate(cards):
            draw(card_pixels(r, s), xs[c], y, step if k < len(cards) - 1 else CH)
            y += step
    img.resize((W * 3, H * 3), Image.NEAREST).save(path)


if __name__ == "__main__":
    if sys.argv[1] == "--preview":
        preview(sys.argv[2])
    else:
        emit(sys.argv[1])
