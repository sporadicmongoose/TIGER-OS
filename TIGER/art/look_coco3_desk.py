#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_coco3_desk.py - (2026-12-27) TIGER on the Color Computer 3 as if its
display drivers were finished: the whole screen, in colour, with the industrial
icons, fonts drawn for each mode (art/tiger_gime.py) and the light task bar. Each scene is drawn
once in tones (art/tray_unified.py) and shown at 320 x 225 x 16 and
640 x 225 x 4.

Usage: look_coco3_desk.py [OUTDIR]   (writes coco3-desk.png and one file each)
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
sys.path.insert(0, HERE)
import tray_unified as T                                  # noqa: E402
from tray_unified import Tones, vgrad, map16, map4, rgb, CODES   # noqa: E402
from gui_assets import EMBLEM, ARROW, TICK, BTN_MIN, BTN_MAX, BTN_CLOSE   # noqa: E402
import icons_industrial as I                              # noqa: E402
from tiger_faces import PEN320 as F320, PEN320S as F320S, PEN640 as F640            # noqa: E402
F640S = F640                                              # (one font does for all at 640)

W, H, BAR = 320, 225, 14
AS = ("a", 0.5002)                                       # the tiger's stripes: white where there is no orange
PAIRS = False                                             # stripes in whole colour cells, for RG6 on a TV
XS = 1                                                    # main sets it: 1 at 320, 2 at 640
FONT = None                                               # another font and its baseline row (look_ladder.py)
K, D, G, P = ("g", 0.0), ("g", 0.33), ("g", 0.66), ("g", 1.0)
A, AT = ("a", 0.5), ("t", 0)
AF = ("a", 0.5001)                                       # the accent with text on it (black on a Color Computer 2)


class S(Tones):
    """a scene in 320 x 225 places; xs dots to a place. Everything but the text
    is drawn in places; the text in dots, with the mode's own font"""

    def __init__(s):
        s.xs = XS
        super().__init__(W * s.xs, H)
        s.fill(0, 0, W - 1, H - 1, ("q", 0))

    def px(s, x, y, t):
        if 0 <= x < W and 0 <= y < H:
            for k in range(s.xs):
                s.p[y][x * s.xs + k] = t

    small = False                                         # True: the mode's 80-column font

    def font(s):
        return FONT or (((F320, F640), (F320S, F640S))[s.small][s.xs - 1], 6)

    def text(s, x, y, t, tone=K):
        """y one row under the baseline"""
        f, base = s.font()
        x *= s.xs
        for ch in t:
            g = f[ord(ch)]
            for j, r in enumerate(g):
                for i, b in enumerate(r):
                    if b == "#" and 0 <= x + i < s.w and y - 1 - base + j < H:
                        s.p[y - 1 - base + j][x + i] = tone
            x += len(g[0])
        return (x + s.xs - 1) // s.xs

    def tw(s, t):
        f = s.font()[0]
        return (sum(len(f[ord(ch)][0]) for ch in t) - (1 if s.xs == 1 else 2) + s.xs - 1) // s.xs

    def bits(s, x, y, rows, t=K):
        for j, r in enumerate(rows):
            for i, b in enumerate(r):
                if b == "#":
                    s.px(x + i, y + j, t)

    def icon(s, x, y, name):
        a, b, c = I.icon(name, 16), I.icon(name, 4), I.icon(name, 2)
        for j in range(21):
            for i in range(24):
                if a[j][i]:
                    s.px(x + i, y + j, ("i", (a[j][i], b[j][i], c[j][i] or "W")))

    def label(s, cx, y, t, chosen=False, pill=False):
        s.small = True
        w = s.tw(t); x = cx - w // 2
        if chosen or pill:
            s.fill(x - 2, y - 8, x + w + 1, y + 2, AF if chosen else P)
        s.text(x, y, t, AT if chosen else K)
        s.small = False

    def desk(s, cx, y, name, t, chosen=False):
        s.icon(cx - 12, y, name); s.label(cx, y + 30, t, chosen, True)

    def window(s, x0, y0, x1, y1, title, menus=(), active=True):
        """-> the first row inside"""
        s.shadow(x0, y0, x1, y1, 3)
        s.rr(x0, y0, x1, y1, 3, P)
        for y in range(y0 + 1, y0 + 13):
            for x in range(x0 + 1, x1):
                if s.p[y][x * s.xs] == P:
                    s.px(x, y, K if active else G)
        s.fill(x0, y0 + 13, x1, y0 + 13, K)
        e = s.text(x0 + 8, y0 + 10, title, P if active else K)
        bx = x1 - 12
        for g in (BTN_CLOSE, BTN_MAX, BTN_MIN):
            s.rr(bx, y0 + 2, bx + 8, y0 + 10, 1, P, None if active else K)
            s.bits(bx + 2, y0 + 4, g)
            bx -= 11
        if active:
            for k in range(6):                            # the tiger's stripes
                x = bx - 42 + k * 7
                if x > e + 8:
                    for j in range(10 if PAIRS else 9):
                        if PAIRS:                         # 2 dots to a colour: step 2 across every 2 rows
                            x = (bx - 58 + k * 8) & ~1
                            for t in range(4):
                                s.px(x + (j & ~1) + t, y0 + 2 + j, AS)
                            continue
                        for t in range(2 + k % 2):
                            s.px(x + j + t, y0 + 2 + j, AS)
        y = y0 + 14
        if menus:
            s.fill(x0 + 1, y, x1 - 1, y + 10, G); s.fill(x0, y + 11, x1, y + 11, K)
            x = x0 + 8
            for m in menus:
                x = s.text(x, y + 8, m) + 10
            y += 12
        return y

    def button(s, x0, y0, w, t, default=False):
        s.rr(x0, y0, x0 + w, y0 + 12, 3, AF if default else P)
        s.text(x0 + (w - s.tw(t)) // 2, y0 + 10, t, AT if default else K)

    def radio(s, x, y, t, on):
        s.rr(x, y - 8, x + 8, y, 4, P)
        if on:
            s.rr(x + 2, y - 6, x + 6, y - 2, 2, A, None)
        s.text(x + 12, y, t)

    def taskbar(s, tasks, start=False):
        y = H - BAR; s.small = True
        s.fill(0, y, W - 1, H - 1, G); s.fill(0, y, W - 1, y, K); s.fill(0, y + 1, W - 1, y + 1, P)   # a lit edge
        if start:
            s.fill(1, y + 1, 15, H - 1, AF)
        s.bits(4, y + 3, EMBLEM, AT if start else A)
        x = 19
        for t, on in tasks:
            w = s.tw(t) + 10
            s.rr(x, y + 2, x + w, y + 12, 1, AF if on else P)
            s.text(x + 5, y + 11, t, AT if on else K); x += w + 4
        clock = "3:12 PM"; cx = W - 4 - s.tw(clock)
        s.text(cx, y + 11, clock)
        for k, n in enumerate(("note", "sound", "print", "disk")):
            s.art(cx - 46 + k * 10, y + 4, T.ICONS[n])
        s.fill(cx - 51, y + 3, cx - 51, H - 3, K)
        s.small = False

    def pointer(s, x, y):
        for j, r in enumerate(["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....",
                               "#ooooo#...", "#oooooo#..", "#ooo####..", "#o#o#.....", "##.#o#....", "....#o#...",
                               ".....#...."]):
            for i, b in enumerate(r):
                if b != ".":
                    s.px(x + i, y + j, K if b == "#" else P)


def drives(s):
    for k, (n, t) in enumerate((("Hard disk", "TIGER OS"), ("3 1/2\" disk", "Music"), ("5 1/4\" disk", "Backup"))):
        s.desk(290, 8 + k * 40, n, t, k == 0)
    s.desk(290, 172, "Trash", "Trash"); s.desk(28, 172, "Printer", "Printer")


APPS = (("TigerWRITE", "TigerWRITE"), ("Music", "Music"), ("Calculator", "Calculator"), ("Tora", "Tora"),
        ("Say & Play", "Say & Play"), ("Settings", "Settings"), ("Notepad", "Notepad"), ("Folder", "Games"),
        ("Font", "Fonts"), ("Letter", "Welcome"))


def apps_window(s, x0=8, y0=8, active=True):
    x1, y1 = x0 + 252, y0 + 132
    y = s.window(x0, y0, x1, y1, "Applications", ("file", "edit", "view", "disk"), active)
    for k, (n, t) in enumerate(APPS):
        cx, yy = x0 + 28 + (k % 5) * 49, y + 5 + (k // 5) * 42
        s.icon(cx - 12, yy, n); s.label(cx, yy + 31, t, k == 0 and active)
    s.fill(x0 + 1, y1 - 12, x1 - 1, y1 - 1, G); s.fill(x0, y1 - 13, x1, y1 - 13, K)
    s.small = True
    s.text(x0 + 8, y1 - 3, "10 items   1 selected   12.4M free")
    s.small = False


def desktop():
    s = S(); drives(s); apps_window(s); s.taskbar((("Applications", True),)); s.pointer(52, 46)
    return s


# the menu's lettering, 11 rows high, strokes 2 wide
SIDE = {"T": "######## ######## ...##... ...##... ...##... ...##... ...##... ...##... ...##... ...##... ...##...",
        "I": "## ## ## ## ## ## ## ## ## ## ##",
        "G": ".####### ######## ##...... ##...... ##...... ##..#### ##..#### ##....## ##....## ######## #######.",
        "E": "####### ####### ##..... ##..... ######. ######. ##..... ##..... ##..... ####### #######",
        "R": "#######. ######## ##....## ##....## ######## #######. ##.##... ##..##.. ##..##.. ##...##. ##....##",
        "O": ".####### ######## ##....## ##....## ##....## ##....## ##....## ##....## ##....## ######## #######.",
        "S": ".####### ######## ##...... ##...... ######.. ..###### ......## ......## ......## ######## #######."}


def side(s, x0, y0, x1, y1):
    """the bar up the menu's side: TIGER OS reading upwards, leaning, then the stripes"""
    s.fill(x0, y0, x1, y1, K)
    cells, u = {}, 0
    for ch in "TIGER OS":
        if ch == " ":
            u += 4; continue
        g = SIDE[ch].split()
        for j, r in enumerate(g):
            for i, b in enumerate(r):
                if b == "#":
                    cells[u + i, 10 - j] = "TIGER".find(ch) >= 0
        u += len(g[0]) + 3
    foot, base = y1 - 3, x1 - 2                           # where the T starts; the letters' feet
    for y in range(y0, y1 + 1):
        for x in range(x0 * s.xs, (x1 + 1) * s.xs):
            v = base + .5 - (x + .5) / s.xs + .5
            w = foot - y - max(0, v) * .35                # leaning
            c = cells.get((math.floor(w), math.floor(v)))
            if c is not None:
                s.p[y][x] = P if c else AS
            elif w > u + 3 and (x / s.xs + y) % 9 < 4.5:
                s.p[y][x] = AS


def startmenu():
    s = S(); drives(s); apps_window(s, active=False)
    menu(s)
    return s


def menu(s):
    x0, y1 = 2, H - BAR - 1
    items = ("Programs", "Documents", "Settings", "Find...", "Help", None, "Sign out", "Shut down")
    y0 = y1 - sum(6 if t is None else 14 for t in items) - 4
    x1 = x0 + 110
    s.shadow(x0, y0, x1, y1, 2); s.rr(x0, y0, x1, y1, 2, P)
    side(s, x0 + 1, y0 + 1, x0 + 17, y1 - 1)
    y, sub = y0 + 2, 0
    for t in items:
        if t is None:
            s.fill(x0 + 21, y + 3, x1 - 4, y + 3, D); y += 6; continue
        if t == "Programs":
            s.fill(x0 + 18, y, x1 - 1, y + 13, AF); sub = y
        s.text(x0 + 24, y + 10, t, AT if t == "Programs" else K)
        if t in ("Programs", "Documents", "Settings"):
            s.bits(x1 - 12, y + 4, ARROW, AT if t == "Programs" else K)
        y += 14
    items2 = ("TigerWRITE", "TigerPAINT", "TigerBASIC", "Calculator", "Music", "Games")
    a0, b0 = x1 - 1, sub - 2
    a1, b1 = a0 + 82, b0 + len(items2) * 14 + 4
    s.shadow(a0, b0, a1, b1, 2); s.rr(a0, b0, a1, b1, 2, P)
    for k, t in enumerate(items2):
        yy = b0 + 2 + k * 14
        if k == 0:
            s.fill(a0 + 1, yy, a1 - 1, yy + 13, AF)
        s.text(a0 + 8, yy + 10, t, AT if k == 0 else K)
        if t == "Games":
            s.bits(a1 - 12, yy + 4, ARROW)
    s.taskbar((("Applications", False),), start=True); s.pointer(a0 + 58, b0 + 10)


def work(k=0):
    s = S(); drives(s)
    x0, y0, x1, y1 = 6, 6, 262, 186
    y = s.window(x0, y0, x1, y1, "TigerWRITE - Welcome", ("file", "edit", "view", "insert", "format"), False)
    s.fill(x0 + 1, y, x1 - 1, y + 9, G); s.fill(x0, y + 10, x1, y + 10, K)
    for i in range(1, 49):                                # the ruler
        s.fill(x0 + 4 + i * 5, y + (3 if i % 8 == 0 else 6), x0 + 4 + i * 5, y + 9, K)
    for i, t in enumerate(("Welcome to TIGER.", "", "This letter fills the whole window, with room for", "a full line of text.",
                           "", "Pictures, fonts and sizes appear as they print.")):
        s.text(x0 + 12, y + 26 + i * 11, t)
    a0, b0, a1, b1 = 92, 62, 310, 202
    yy = s.window(a0, b0, a1, b1, "Settings", (), True)
    side = a0 + 62
    s.fill(a0 + 1, yy, side - 1, b1 - 20, G); s.fill(side, yy, side, b1 - 19, K)
    for i, t in enumerate(("Display", "Keyboard", "Joystick", "Sound", "Printer", "Drives", "Memory")):
        if i == 0:
            s.fill(a0 + 1, yy + 2, side - 1, yy + 14, A)
        s.text(a0 + 8, yy + 12 + i * 14, t)
    px = side + 9
    s.text(px, yy + 12, "Resolution:")
    s.radio(px, yy + 25, "320 x 225, 16 colors", k == 0); s.radio(px, yy + 37, "640 x 225, 4 colors", k == 1)
    s.text(px, yy + 53, "Monitor:"); s.radio(px, yy + 66, "RGB", True); s.radio(px + 44, yy + 66, "Composite", False)
    s.text(px, yy + 82, "Colors:")
    for i, t in enumerate((K, G, P, A) if k else (("q", 0), P, G, D, K, A, ("a", 0.0))):
        s.rr(px + i * 19, yy + 88, px + i * 19 + 15, yy + 98, 1, t)
    s.fill(a0, b1 - 19, a1, b1 - 19, K)
    s.button(a1 - 106, b1 - 16, 46, "Cancel"); s.button(a1 - 54, b1 - 16, 46, "OK", True)
    s.taskbar((("Welcome", False), ("Settings", True))); s.pointer(272, 193)
    return s


SCENES = (("The deskTop", "desktop", desktop), ("The start menu", "start", startmenu),
          ("TigerWRITE and Settings", "work", work))


def native(s, k, xs):
    """the screen, dot for dot"""
    from PIL import Image
    f = (map16, map4)[k]
    im = Image.new("RGB", (W * xs, H))
    for y in range(H):
        for x in range(W * xs):
            t, v = s.p[y][x]
            if t == "i":
                c = rgb(CODES[v[k]])
            elif t == "q" and k:                          # a plain desk: dots crowd the drives and names
                c = rgb(CODES["L"])
            else:
                c = f(t, v, x, y)
            im.putpixel((x, y), c)
    return im


def shown(s, k, xs):
    from PIL import Image
    im = native(s, k, xs)
    return im.resize((960, 675), Image.NEAREST if xs == 1 else Image.BOX) if xs == 1 else \
        im.resize((1920, 675), Image.NEAREST).resize((960, 675), Image.BOX)


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    im = Image.new("RGB", (1932, 3 * 705), (20, 20, 22)); d = ImageDraw.Draw(im)
    for j, (t, name, draw) in enumerate(SCENES):
        for k, (xs, m) in enumerate(((1, "320 x 225 in 16 colors"), (2, "640 x 225 in 4 colors"))):
            global XS
            XS = xs
            s = draw(k) if draw is work else draw()
            one = shown(s, k, xs)
            one.save(os.path.join(OUT, "coco3-%s-%d.png" % (name, 320 * xs)))
            d.text((k * 972 + 8, j * 705 + 5), "%s, %s" % (t, m), font=f, fill=(243, 243, 239))
            im.paste(one, (k * 972, j * 705 + 30))
    im.save(os.path.join(OUT, "coco3-desk.png"))


if __name__ == "__main__":
    main()
