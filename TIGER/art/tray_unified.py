#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tray_unified.py - (2026-12-27) the tray, its pop-up panel and the message
bubble, drawn ONCE in tones and shown in 2, 4 and 16 colours, so the look is
the same on every screen.

The drawing is made of tones, not colours:
- grey 0 (black) to 1 (white), and shadow;
- accent 0 (dark) to 1 (light), TIGER's orange;
- text on the accent (black where the accent is orange, white where it is black);
- the desk.
Each screen maps the tones to the colours it has:
- 16 colours (320 x 225): greys black, dark grey, light grey, buff; accent
  brown, orange, buff. A gradient is stepped: flat bands of the nearest
  colours, like a bevel, so text on it stays clean (a dither under text at
  these sizes reads as noise);
- 4 colours (640 x 225): black, light grey, buff and orange, stepped the same
  way (dots twice as wide, so drawn twice across);
- 2 colours (256 x 192): greys from 1/2 up white, below black; the accent
  black; shadows and the desk keep the Look Book's half pattern. So
  gradients flatten to solid fills here, and nothing turns noisy.

Usage: tray_unified.py [OUTDIR]   (writes tray-unified-*.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from look_coco3 import F8, CODES, rgb                    # noqa: E402
from gui_assets import EMBLEM                            # noqa: E402

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

# tray icons, 7 x 7, in tones: '#' black, 'd' dark grey, 'm' light grey,
# 'h' white, 'a' accent, '.' the bar shows through
ICONS = {
    "calc":  ["#######", "#ddddd#", "#######", "#h#h#h#", "#######", "#h#h#a#", "#######"],
    "note":  [".#.#.#.", "#######", "#hhhhh#", "#h###h#", "#hhhhh#", "#h##hh#", "#######"],
    "clock": ["..###..", ".#hhh#.", "#hh#hh#", "#hh#ah#", "#hhhhh#", ".#hhh#.", "..###.."],
    "sound": ["...#...", "..##.a.", "#m##..a", "#m##..a", "#m##..a", "..##.a.", "...#..."],
    "print": [".#####.", ".#hhh#.", "#######", "#mmmma#", "#######", ".#hhh#.", ".#####."],
    "disk":  ["#######", "#mmmmm#", "#######", "#hhhhh#", "#hhh#a#", "#hhhhh#", "#######"],
}
TONE = {"#": ("g", 0.0), "d": ("g", 0.33), "m": ("g", 0.66), "h": ("g", 1.0), "a": ("a", 0.5)}


class Tones:
    """a picture in tones: each dot ('g', v), ('a', v) or ('q', 0) the desk"""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [[("g", 1.0)] * w for _ in range(h)]

    def px(self, x, y, t):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = t

    def fill(self, x0, y0, x1, y1, t):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, t(x, y) if callable(t) else t)

    def rr(self, x0, y0, x1, y1, r, fill, line=("g", 0.0)):
        """a rounded box: fill (a tone or tone(x, y)), a one-dot frame"""
        def inside(x, y, rr):
            cx = x0 + rr if x < x0 + rr else (x1 - rr if x > x1 - rr else x)
            cy = y0 + rr if y < y0 + rr else (y1 - rr if y > y1 - rr else y)
            return (x - cx) ** 2 + (y - cy) ** 2 <= rr * rr + rr * 0.6
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if inside(x, y, r):
                    edge = not (inside(x - 1, y, r) and inside(x + 1, y, r)
                                and inside(x, y - 1, r) and inside(x, y + 1, r)) \
                        or x in (x0, x1) or y in (y0, y1)
                    if edge and line:
                        self.px(x, y, line)
                    elif fill:
                        self.px(x, y, fill(x, y) if callable(fill) else fill)

    def shadow(self, x0, y0, x1, y1, r):
        self.rr(x0 + 2, y0 + 2, x1 + 2, y1 + 2, r, ("s", 0), ("s", 0))

    def text(self, x, y, s, t=("g", 0.0), bold=False):
        top = y - 6
        for ch in s:
            g = F8.get(ord(ch), F8[32])
            for j, r in enumerate(g):
                for i, b in enumerate(r):
                    if b == "#":
                        self.px(x + i, top + j, t)
                        if bold:
                            self.px(x + i + 1, top + j, t)
            x += len(g[0]) + (1 if bold else 0)
        return x

    def tw(self, s, bold=False):
        return sum(len(F8.get(ord(ch), F8[32])[0]) + (1 if bold else 0) for ch in s)

    def art(self, x, y, rows):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in TONE:
                    self.px(x + i, y + j, TONE[ch])


def vgrad(kind, top, bottom, y0, y1):
    """a vertical gradient between two tones"""
    return lambda x, y: (kind, top + (bottom - top) * (y - y0) / max(1, y1 - y0))


# ------------------------------------------------------------ the drawing
def scene(W, H):
    """the tray at the bar's right, its Volume panel open, a bubble above it"""
    c = Tones(W, H)
    c.fill(0, 0, W - 1, H - 1, ("q", 0))
    by = H - 12
    # a window behind, for context
    c.shadow(6, 8, W - 70, by - 30, 3)
    c.rr(6, 8, W - 70, by - 30, 3, ("g", 1.0))
    c.fill(7, 9, W - 71, 19, vgrad("g", 0.0, 0.25, 9, 19))
    c.text(12, 17, "Notepad - Grocery", ("g", 1.0), bold=True)
    for k, t in enumerate(["eggs", "milk", "tea"]):
        c.text(12, 34 + k * 11, t)
    # the task bar: a soft light gradient, a line along its top
    c.fill(0, by, W - 1, H - 1, vgrad("g", 1.0, 0.8, by, H - 1))
    c.fill(0, by, W - 1, by, ("g", 0.0))
    c.art(3, by + 2, EMBLEM)
    c.art(3, by + 2, [r.replace("#", "a") for r in EMBLEM])        # the emblem in the accent
    bx = 16
    for t, on in (("Notepad", True), ("Hard Disk", False)):
        w = c.tw(t) + 10
        fill = vgrad("a", 1.0, 0.35, by + 2, by + 10) if on else ("g", 1.0)   # text on flat paper
        c.rr(bx, by + 2, bx + w, by + 10, 1, fill)
        c.text(bx + 5, by + 9, t, ("t", 0) if on else ("g", 0.0))
        bx += w + 4
    # the tray: a short line, six icons, the clock
    clock = "12:02 PM"
    cx = W - 4 - c.tw(clock)
    c.text(cx, by + 9, clock)
    tx = cx - 6 - 6 * 10
    c.fill(tx - 4, by + 3, tx - 4, by + 9, ("g", 0.33))
    names = ["calc", "note", "clock", "sound", "print", "disk"]
    for k, n in enumerate(names):
        if n == "sound":                                          # its panel is open: pressed
            c.rr(tx + k * 10 - 2, by + 1, tx + k * 10 + 8, by + 10, 1, vgrad("g", 0.66, 0.9, by + 1, by + 10), None)
        c.art(tx + k * 10, by + 3, ICONS[n])
    sx = tx + 3 * 10
    # the Volume panel, standing on the bar over its icon
    px1 = min(W - 4, sx + 60)
    px0 = px1 - 96
    py1, py0 = by - 3, by - 3 - 52
    c.shadow(px0, py0, px1, py1, 3)
    c.rr(px0, py0, px1, py1, 3, vgrad("g", 1.0, 0.9, py0, py1))
    c.fill(px0 + 1, py0 + 1, px1 - 1, py0 + 10, vgrad("a", 0.8, 0.35, py0 + 1, py0 + 10))
    c.text(px0 + 6, py0 + 9, "Volume", ("t", 0), bold=True)
    # the slider: a groove filled with the accent ramp up to the level, a round knob
    gy = py0 + 22
    gx0, gx1 = px0 + 8, px1 - 8
    level = gx0 + int((gx1 - gx0) * 0.7)
    c.rr(gx0, gy, gx1, gy + 6, 3, ("g", 0.66))
    c.fill(gx0 + 1, gy + 1, level, gy + 5, lambda x, y: ("a", 0.3 + 0.6 * (x - gx0) / max(1, gx1 - gx0)))
    c.rr(level - 4, gy - 3, level + 4, gy + 9, 4, vgrad("g", 1.0, 0.66, gy - 3, gy + 9))
    c.text(px0 + 8, py0 + 44, "Mute")
    c.rr(px1 - 18, py0 + 36, px1 - 9, py0 + 45, 1, ("g", 1.0))
    # the bubble, over the printer icon
    bx1 = W - 4
    bx0 = bx1 - 92
    bby0, bby1 = py0 - 40, py0 - 12
    c.shadow(bx0, bby0, bx1, bby1, 3)
    c.rr(bx0, bby0, bx1, bby1, 3, vgrad("g", 1.0, 0.85, bby0, bby1))
    c.art(bx0 + 5, bby0 + 5, ICONS["print"])
    c.text(bx0 + 16, bby0 + 11, "Printing done", bold=True)
    c.text(bx0 + 16, bby0 + 22, "Letter, 2 pages")
    for k in range(4):                                            # its point, toward the tray
        c.fill(bx1 - 16 - 3 + k, bby1 + 1 + k, bx1 - 16 + 3 - k, bby1 + 1 + k, ("g", 0.0))
    return c


# ------------------------------------------------------------ the mappings
def level(v, levels, x, y, dither=False):
    """the nearest level (a stepped gradient: flat bands, so text on it stays
    clean); with dither, the ordered dither between two neighbours"""
    if not dither:
        return min(levels, key=lambda l: abs(l[0] - v))[1]
    t = BAYER[y & 3][x & 3] / 16 + 1 / 32
    for k in range(len(levels) - 1):
        a, b = levels[k], levels[k + 1]
        if a[0] <= v <= b[0]:
            f = (v - a[0]) / (b[0] - a[0]) if b[0] > a[0] else 0
            return b[1] if f > t else a[1]
    return levels[-1][1] if v > levels[-1][0] else levels[0][1]


def map16(k, v, x, y):
    if k == "t":                                    # text on the accent
        return rgb(CODES["K"])
    if k == "s":                                    # shadows: solid
        return rgb(CODES["D"])
    if k == "q":
        return rgb(CODES["Q"])
    if k == "a":
        return rgb(CODES[level(v, [(0.0, "T"), (0.5, "O"), (1.0, "W")], x, y)])
    return rgb(CODES[level(v, [(0.0, "K"), (0.33, "D"), (0.66, "L"), (1.0, "W")], x, y)])


def map4(k, v, x, y):
    if k == "t":
        return rgb(CODES["K"])
    if k == "s":                                    # shadows: dithered, as the Look Book's 640 screen
        return rgb(CODES["K" if (x // 2 + y) % 2 else "L"])
    if k == "q":                                    # the woven desk
        return rgb(CODES["L" if (x // 2 + y) % 2 else "W"])
    if k == "a":
        return rgb(CODES[level(v, [(0.0, "K"), (0.5, "O"), (1.0, "W")], x // 2, y)])
    return rgb(CODES[level(v, [(0.0, "K"), (0.66, "L"), (1.0, "W")], x // 2, y)])


def map2(k, v, x, y):
    if k == "t":                                    # the accent is black here, so its text is white
        return (255, 255, 255)
    if k == "q":
        return (0, 0, 0) if (x + y) % 2 else (255, 255, 255)
    if k == "a":
        return (0, 0, 0)
    if k == "s":                                    # shadows keep the half pattern
        return (0, 0, 0) if (x + y) % 2 else (255, 255, 255)
    return (255, 255, 255) if v >= 0.5 else (0, 0, 0)


def render(W, H, xs, f, sx, sy, path):
    from PIL import Image
    c = scene(W, H)
    im = Image.new("RGB", (W * xs, H))
    for y in range(H):
        for x in range(W):
            k, v = c.p[y][x]
            for i in range(xs):
                im.putpixel((x * xs + i, y), f(k, v, x * xs + i, y))
    im.resize((W * xs * sx, H * sy), Image.NEAREST).save(path)
    return im


def icons_sheet(out):
    """the six tray icons, one drawing each, at 16, 4 and 2 colours, enlarged"""
    from PIL import Image
    names = list(ICONS)
    c = Tones(len(names) * 10 + 2, 9)
    c.fill(0, 0, c.w - 1, c.h - 1, ("g", 1.0))
    for k, n in enumerate(names):
        c.art(2 + k * 10, 1, ICONS[n])
    rows = []
    for f, xs in ((map16, 1), (map4, 2), (map2, 1)):
        im = Image.new("RGB", (c.w * 2, c.h))
        for y in range(c.h):
            for x in range(c.w):
                k, v = c.p[y][x]
                col = f(k, v, x * xs, y)
                im.putpixel((2 * x, y), col); im.putpixel((2 * x + 1, y), col)
        rows.append(im.resize((c.w * 2 * 6, c.h * 12), Image.NEAREST))
    sheet = Image.new("RGB", (rows[0].width, sum(r.height for r in rows) + 8), (40, 40, 40))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y)); y += r.height + 4
    sheet.save(os.path.join(out, "tray-unified-icons.png"))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    render(256, 192, 1, map2, 3, 3, os.path.join(out, "tray-unified-256x192x2.png"))
    render(320, 225, 1, map16, 3, 3, os.path.join(out, "tray-unified-320x225x16.png"))
    render(320, 225, 2, map4, 2, 4, os.path.join(out, "tray-unified-640x225x4.png"))
    icons_sheet(out)


if __name__ == "__main__":
    main()
