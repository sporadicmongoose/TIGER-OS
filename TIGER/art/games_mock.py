#!/usr/bin/env python3
"""games_mock.py OUTDIR - mock-ups of Solitaire and Chess on TIGER (the user,
2026-11-17: "a mock-up of how the solitaire game and chess (3d board
configuration) might look like on tiger? Using pmode 4 artifact and pure black
and white"). Each a real PMODE 4 screen (256 x 192, one bit), drawn here, in
two forms: artifact colour (pixel pairs: 10 orange, 01 blue, 00 black, 11
white, as the Kernal's phase 0 has them) and plain black and white; PNG
previews as a composite CoCo (colour) or a monochrome monitor shows them.
TIGER's own drawings; the games' rules and layout are common knowledge.
"""
import math, os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look_mock import C, F8, F4, HALF, QTR, mark, pointer

W, H = 256, 192
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)

ORANGE, BLUE = 2, 1                     # a pair's bits: 10, 01


def pair(c, x, y, k):
    """the pixel pair holding x set to colour k (0 black, 1 blue, 2 orange, 3 white)"""
    x &= ~1
    c.px(x, y, k >> 1 & 1)
    c.px(x + 1, y, k & 1)


def raw(c, path):
    """the screen's 6144 bytes (1 = white), for XRoar"""
    d = bytearray()
    for y in range(H):
        for xb in range(32):
            v = 0
            for i in range(8):
                v = v << 1 | c.p[y][xb * 8 + i]
            d.append(v)
    open(path, "wb").write(d)


def preview(c, colour, path):
    pal = {0: (0, 0, 0), 3: (255, 255, 235), 2: (235, 115, 35), 1: (55, 120, 255)}
    im = Image.new("RGB", (W, H))
    for y in range(H):
        for x in range(0, W, 2):
            a, b = c.p[y][x], c.p[y][x + 1]
            if colour:
                col = pal[a << 1 | b]
                im.putpixel((x, y), col); im.putpixel((x + 1, y), col)
            else:
                im.putpixel((x, y), (235, 235, 235) if a else (0, 0, 0))
                im.putpixel((x + 1, y), (235, 235, 235) if b else (0, 0, 0))
    im = im.resize((W * 3, H * 3), Image.NEAREST)
    fr = Image.new("RGB", (W * 3 + 40, H * 3 + 40), (30, 30, 30))
    fr.paste(im, (20, 20))
    fr.save(path)


# here 1 = white (the screen's own sense), unlike look_mock's 1 = black: the
# canvas is drawn with look_mock's helpers in its sense and turned over at the
# end (inv), so its text and marks come out right
def finish(c):
    for y in range(H):
        for x in range(W):
            c.p[y][x] ^= 1


def menubar(c, items, clock):
    c.fill(0, 0, W - 1, 11, 0)
    mark(c, 3, 2)
    x = 17
    for t in items:
        x = c.text(x, 8, t) + 8
    c.text(W - c.tw(clock) - 4, 8, clock)
    c.h(0, W - 1, 12)


def titlebar(c, y0, title, x0=0, x1=W - 1):
    c.fill(x0, y0, x1, y0 + 10, 1)
    tw = c.tw(title, bold=True)
    c.text((x0 + x1) // 2 - tw // 2, y0 + 8, title, v=0, bold=True)
    c.fill(x1 - 9, y0 + 2, x1 - 3, y0 + 8, 0)            # the close box
    c.fill(x1 - 8, y0 + 3, x1 - 4, y0 + 7, 1)
    c.fill(x1 - 7, y0 + 4, x1 - 5, y0 + 6, 0)


# --------------------------------------------------------------- the cards
SUITS = {
    "H": [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."],
    "D": ["...#...", "..###..", ".#####.", "#######", ".#####.", "..###..", "...#..."],
    "S": ["...#...", "..###..", ".#####.", "#######", "##.#.##", "...#...", "..###.."],
    "C": ["..###..", "..###..", "##.#.##", "#######", "##.#.##", "...#...", "..###.."],
}
SMALL = {
    "H": ["##.##", "#####", ".###.", "..#.."],
    "D": ["..#..", ".###.", "#####", ".###.", "..#.."],
    "S": ["..#..", ".###.", "#####", "..#..", ".###."],
    "C": [".###.", "#####", "#####", "..#..", ".###."],
}
CW, CH = 30, 40


class Table:
    def __init__(s, colour):
        s.colour = colour
        s.c = C(W, H, 0)
        s.red = []                       # (x, y): pixels of red ink, coloured last

    def felt(s, x0, y0, x1, y1):
        c = s.c
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if s.colour:
                    c.px(x, y, 1 if x & 1 == 0 else 0)     # (inverted later: 01 blue)
                else:
                    c.px(x, y, 0 if (x % 2 == 0 and y % 2 == 0) else 1)   # 25% grey

    def card_box(s, x, y, h=CH):
        c = s.c
        c.fill(x + 1, y, x + CW - 2, y + h - 1, 0)
        c.fill(x, y + 1, x + CW - 1, y + h - 2, 0)
        c.h(x + 1, x + CW - 2, y, 1); c.h(x + 1, x + CW - 2, y + h - 1, 1)
        c.v(x, y + 1, y + h - 2, 1); c.v(x + CW - 1, y + 1, y + h - 2, 1)
        if s.colour:                    # (colour: the sides a whole pair wide,
            c.v(x + 1, y + 1, y + h - 2, 1)       # so they stay black)
            c.v(x + CW - 2, y + 1, y + h - 2, 1)

    def back(s, x, y, h=CH):
        s.card_box(x, y, h)
        c = s.c
        for yy in range(y + 2, y + h - 2):
            for xx in range(x + 2, x + CW - 2):
                if s.colour:
                    on = ((xx // 2 + yy) % 4 == 0) or ((xx // 2 - yy) % 4 == 0)
                    c.px(xx, yy, 0 if on else (1 if xx & 1 == 0 else 0))
                else:
                    c.px(xx, yy, 1 if ((xx + yy) % 4 == 0 or (xx - yy) % 4 == 0) else 0)

    def ink(s, x, y, rows, red):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    if red and s.colour:
                        s.red.append((x + i, y + j))
                    elif red:
                        s.redbw.append((x + i, y + j, rows, x, y))
                    else:
                        s.c.px(x + i, y + j, 1)

    def face(s, x, y, rank, suit, h=CH):
        s.card_box(x, y, h)
        red = suit in "HD"
        c = s.c
        # rank at the top left, a small suit under it
        t0 = len(s.red)
        if red and s.colour:
            sub = C(W, H, 0)
            sub.text(x + 3, y + 7, rank)
            for yy in range(y, y + 9):
                for xx in range(x, x + 16):
                    if sub.p[yy][xx]: s.red.append((xx, yy))
        elif red:
            # black and white: red ranks plain, red suits hollow
            c.text(x + 3, y + 7, rank)
        else:
            c.text(x + 3, y + 7, rank)
        s.suit(x + 3, y + 10, SMALL[suit], red)
        if h >= CH:
            s.suit(x + CW // 2 - 3, y + 22, SUITS[suit], red)
        if s.colour:                    # black ink by whole pairs: no fringes
            for yy in range(y + 1, y + h - 1):
                for xx in range(x + 2, x + CW - 2, 2):
                    if c.p[yy][xx] or c.p[yy][xx + 1]:
                        c.px(xx, yy, 1); c.px(xx + 1, yy, 1)

    def suit(s, x, y, rows, red):
        c = s.c
        if red and not s.colour:
            # hollow: the shape's edge only
            for j, r in enumerate(rows):
                for i, ch in enumerate(r):
                    if ch != "#": continue
                    edge = False
                    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ii, jj = i + di, j + dj
                        if not (0 <= jj < len(rows) and 0 <= ii < len(rows[jj]) and rows[jj][ii] == "#"):
                            edge = True
                    if edge: c.px(x + i, y + j, 1)
            return
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    if red: s.red.append((x + i, y + j))
                    else: c.px(x + i, y + j, 1)

    def slot(s, x, y, label):
        c = s.c
        for xx in range(x, x + CW):
            if xx % 2 == 0: c.px(xx, y, 0); c.px(xx, y + CH - 1, 0)
        for yy in range(y, y + CH):
            if yy % 2 == 0: c.px(x, yy, 0); c.px(x + CW - 1, yy, 0)
        if label:
            s.suit(x + CW // 2 - 3, y + CH // 2 - 3, SUITS[label], False) if False else None

    def done(s):
        """red ink: whole pixel pairs made orange (in the drawing's sense, before
        the turn-over: orange 10 on screen is 01 here)"""
        for x, y in s.red:
            x &= ~1
            s.c.px(x, y, 0); s.c.px(x + 1, y, 1)
        finish(s.c)


def solitaire(colour, won=False):
    t = Table(colour)
    c = t.c
    menubar(c, ["game", "options"], "11/17/26 3:41")
    titlebar(c, 14, "Solitaire")
    t.felt(0, 25, W - 1, H - 11)
    # the stock, the waste (three fanned), the four foundations
    t.back(4, 29)
    for k, (r, su) in enumerate([("4", "C"), ("J", "D"), ("7", "S")]):
        t.face(40 + k * 7, 29, r, su)
    if won:
        tops = [("K", "H"), ("K", "S"), ("K", "D"), ("K", "C")]
    else:
        tops = [("3", "H"), ("A", "S"), (None, None), ("2", "C")]
    for k, (r, su) in enumerate(tops):
        x = 112 + k * 36
        if r: t.face(x, 29, r, su)
        else: t.slot(x, 29, None)
    if not won:
        piles = [
            [("K", "S")],
            [None, ("9", "H")],
            [None, None, ("Q", "D"), ("J", "C"), ("10", "H")],
            [None, None, None, ("5", "S")],
            [None, None, None, None, ("8", "D"), ("7", "C")],
            [None, None, None, None, None, ("2", "D")],
            [None, None, None, None, None, None, ("6", "H")],
        ]
        for i, pile in enumerate(piles):
            x, y = 4 + i * 36, 74
            for j, cd in enumerate(pile):
                last = j == len(pile) - 1
                if cd is None:
                    t.back(x, y, CH if last else 5); y += 4
                else:
                    t.face(x, y, cd[0], cd[1], CH if last else 11); y += 10
        # a card being dragged, the pointer on it
        t.face(150, 120, "6", "C")
        pointer(c, 163, 130)
    else:
        # the win: kings leaping off the foundations, each leaving its trail
        for k, (x0, vx, su) in enumerate([(220, -2.6, "C"), (184, -3.1, "D"), (148, 2.4, "S")]):
            x, y, vy = float(x0), 29.0, -1.5
            pts = []
            for step in range(60):
                pts.append((int(x), int(y)))
                x += vx; vy += 0.55; y += vy
                if y > H - 11 - CH:
                    y = H - 11 - CH; vy = -vy * 0.78
                if x < -CW or x > W: break
            for (px_, py_) in pts[::3][: 12 if k else 16]:
                if 0 <= px_ <= W - CW and py_ >= 26:
                    t.face(px_, py_, "K", su)
        c.text(70, 165, "", v=0)
    # the status foot
    c.fill(0, H - 10, W - 1, H - 1, 1)
    c.text(4, H - 3, "Score 145" if not won else "You won!  Score 620", v=0)
    c.text(W - 64, H - 3, "Time 3:12" if not won else "Time 6:48", v=0)
    t.done()
    return c


# --------------------------------------------------------------- the chess
PIECES = {
    "P": ["....#....", "...###...", "...###...", "....#....", "...###...", "...###...",
          "..#####..", ".#######."],
    "R": [".#.#.#.#.", ".#######.", "..#####..", "..#####..", "..#####..", "..#####..",
          ".#######.", "#########"],
    "N": ["..##.#...", ".######..", "########.", "##.#####.", "....####.", "...#####.",
          "..######.", ".#######.", "#########"],
    "B": ["....#....", "...###...", "..##.##..", "..#.###..", "..#####..", "...###...",
          "..#####..", ".#######.", "#########"],
    "Q": ["#.#.#.#.#", "#########", ".#######.", "..#####..", "..#####..", "...###...",
          "..#####..", ".#######.", "#########"],
    "K": ["....#....", "...###...", "....#....", ".#######.", "#########", ".#######.",
          "..#####..", "..#####..", ".#######.", "#########"],
}


def board_point(f, r, top, bot, y0, y1, xc):
    """file f, rank r (0-8, from the far edge) -> screen x, y: perspective"""
    t = r / 8.0
    # rows nearer the viewer taller: a gentle perspective
    tt = (math.pow(1.6, t) - 1) / (1.6 - 1)
    y = y0 + (y1 - y0) * tt
    w = top + (bot - top) * tt
    return xc - w / 2 + w * f / 8.0, y


def chess(colour):
    c = C(W, H, 0)
    red = []
    menubar(c, ["game", "options", "level"], "11/17/26 3:41")
    titlebar(c, 14, "Chess")
    # the room behind: colour blue, black and white a light dither
    for y in range(25, H - 10):
        for x in range(W):
            if colour: c.px(x, y, 1 if x & 1 == 0 else 0)
            else: c.px(x, y, 1 if (x % 4 == 0 and y % 2 == 0) or (x % 4 == 2 and y % 2 == 1) else 0)
    top, bot, y0, y1, xc = 132, 232, 46, 166, 128
    # the board's front edge, thick
    (ax, ay), (bx, by) = board_point(0, 8, top, bot, y0, y1, xc), board_point(8, 8, top, bot, y0, y1, xc)
    c.fill(int(ax), int(ay), int(bx), int(ay) + 7, 1)
    for x in range(int(ax) + 1, int(bx)):
        for y in range(int(ay) + 1, int(ay) + 7):
            c.px(x, y, 0 if (x + y) % 3 else 1) if not colour else red.append((x, y)) if (x // 2 + y) % 3 else None
    # the squares
    for r in range(8):
        for f in range(8):
            p = [board_point(f, r, top, bot, y0, y1, xc), board_point(f + 1, r, top, bot, y0, y1, xc),
                 board_point(f + 1, r + 1, top, bot, y0, y1, xc), board_point(f, r + 1, top, bot, y0, y1, xc)]
            ys = int(p[0][1]); ye = int(p[3][1])
            dark = (f + r) % 2 == 1
            for y in range(ys, ye + 1):
                t = (y - p[0][1]) / max(1e-6, p[3][1] - p[0][1])
                xl = p[0][0] + (p[3][0] - p[0][0]) * t
                xr = p[1][0] + (p[2][0] - p[1][0]) * t
                for x in range(int(round(xl)), int(round(xr))):
                    if not dark:
                        c.px(x, y, 0)                                  # light: white
                    elif colour:
                        c.px(x, y, 0); red.append((x, y))              # dark: orange
                    else:
                        c.px(x, y, 1 if (x + y) & 1 else 0)            # dark: half grey
    # the edge lines
    for k in range(9):
        a = board_point(0, k, top, bot, y0, y1, xc); b = board_point(8, k, top, bot, y0, y1, xc)
        if k in (0, 8): c.h(int(a[0]), int(b[0]), int(a[1]), 1)
    for k in (0, 8):
        for y in range(y0, y1 + 1):
            t = (y - y0) / (y1 - y0)
            tt = math.log(1 + t * 0.6) / math.log(1.6)
            # (the side edges follow the same perspective)
        for r in range(8 * 8 + 1):
            a = board_point(k, r / 8.0, top, bot, y0, y1, xc)
            c.px(int(a[0]) - (1 if k == 0 else 0), int(a[1]), 1)
    # the pieces: a game under way; back to front
    pos = {
        (0, 0): "bR", (2, 0): "bB", (3, 0): "bQ", (4, 0): "bK", (7, 0): "bR",
        (0, 1): "bP", (1, 1): "bP", (2, 1): "bP", (5, 1): "bP", (6, 1): "bP", (7, 1): "bP",
        (2, 2): "bN", (5, 2): "bN", (3, 3): "bP", (4, 3): "bP",
        (4, 4): "wP", (3, 4): "wB", (5, 5): "wN",
        (0, 6): "wP", (1, 6): "wP", (2, 6): "wP", (3, 6): "wP", (5, 6): "wP", (6, 6): "wP", (7, 6): "wP",
        (0, 7): "wR", (1, 7): "wN", (2, 7): "wB", (3, 7): "wQ", (4, 7): "wK", (7, 7): "wR",
    }
    sel = (5, 5)                                   # the knight picked up: its moves marked
    marks = [(4, 3), (6, 3), (3, 4), (7, 4), (6, 7)]
    for (f, r) in marks:
        a = board_point(f + 0.5, r + 0.5, top, bot, y0, y1, xc)
        for dy in (-1, 0, 1):
            for dx in (-2, -1, 0, 1, 2):
                if abs(dx) + abs(dy) < 3: c.px(int(a[0]) + dx, int(a[1]) + dy, 1)
    for r in range(8):
        for f in range(8):
            pc = pos.get((f, r))
            if not pc: continue
            a = board_point(f + 0.5, r + 0.8, top, bot, y0, y1, xc)
            art = PIECES[pc[1]]
            scale = 1.05 + 0.55 * (r / 7.0)                       # nearer: bigger
            hgt = len(art) * scale * 1.35
            wid = 9 * scale
            sx = a[0] - wid / 2
            sy = a[1] - hgt
            if (f, r) == sel: sy -= 4                              # lifted
            # the piece's shape at its size
            shape = set()
            for j in range(int(hgt) + 1):
                for i in range(int(wid) + 1):
                    aj = min(len(art) - 1, int(j / (scale * 1.35)))
                    ai = min(8, int(i / scale))
                    if art[aj][ai] == "#": shape.add((int(sx) + i, int(sy) + j))
            edge = {(x, y) for (x, y) in shape
                    if any((x + dx, y + dy) not in shape for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
            # an outline ring outside it, the opposite of the piece
            ring = set()
            for (x, y) in shape:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if (x + dx, y + dy) not in shape: ring.add((x + dx, y + dy))
            white = pc[0] == "w"
            for (x, y) in ring:
                if white: c.px(x, y, 1)     # (a black piece: no ring, solid)
                if (x, y) in set(red): pass
            for (x, y) in shape:
                if white:
                    c.px(x, y, 1 if (x, y) in edge else 0)
                else:
                    c.px(x, y, 1)
            # a highlight down a black piece's side; shading on a white one's
            if not white:
                for (x, y) in shape:
                    if (x - 1, y) not in shape and (x + 1, y) in shape and (x + 2, y) in shape and y % 2 == 0:
                        c.px(x + 1, y, 0)
            red = [p for p in red if p not in shape and p not in ring]
    # the status foot
    c.fill(0, H - 10, W - 1, H - 1, 1)
    c.text(4, H - 3, "White to move  12. Nc3-?", v=0)
    c.text(W - 46, H - 3, "Level 3", v=0)
    pointer(c, 172, 118)
    for (x, y) in red:
        x &= ~1
        c.px(x, y, 0); c.px(x + 1, y, 1)
    finish(c)
    return c


if __name__ == "__main__":
    for colour, tag in ((True, "color"), (False, "bw")):
        for name, cv in (("solitaire", solitaire(colour)), ("solitaire-win", solitaire(colour, won=True)),
                         ("chess", chess(colour))):
            preview(cv, colour, os.path.join(OUT, "%s-%s.png" % (name, tag)))
            raw(cv, os.path.join(OUT, "%s-%s.scr" % (name, tag)))
    print("written to", OUT)
