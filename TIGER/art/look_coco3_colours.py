#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_coco3_colours.py - Settings > Display > Colours on the Color Computer 3
(2026-12-23), in the task bar style: 320 x 225 in 16 colours, 640 x 225 in 4.

The user picks a part of the look (desk, title bar, accent, selection, paper,
text, shadow) and gives it any of the GIME's 64 colours, all shown at once as
swatches, as Color Max 3 showed its palette: the colour band across the foot
of the window is drawn in rows of lines, and in the two lines between rows
the system reloads the palette slots the next row uses.

- 320 x 225 x 16: the band's lines hold only the picker, black, buff and the
  desk's teal, so the other 13 slots are free to reload for each row
  (8 swatches of the grid and 4 of a ramp: 12 a row).
- 640 x 225 x 4: the band's lines are switched to 320 x 16 mode (the GIME's
  video mode can change between lines), work as above, then switch back.

Beside the grid, three ramps show the chosen colour with only its red, green or
blue changed (4 levels each). A click on any swatch sets the part's slot, live:
the whole screen is the preview. OK keeps it; Cancel puts the old one back.

Usage: look_coco3_colours.py [OUTDIR]   (writes coco3-<mode>-colours.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import look_coco3 as L                                    # noqa: E402
from look_coco3 import Mode, F8, button, pointer, CODES, rgb   # noqa: E402
import look_coco3_taskbar as T                            # noqa: E402

# all 64 colours as colour letters for the mock-up ("c26" is $26)
for _k in range(64):
    L.PAL["c%02X" % _k] = rgb(_k)

# the parts of the look, and the palette slot each uses (16 colours; 4 colours)
ROLES = [("Desk", "Q", "L"), ("Title bar", "K", "K"), ("Accent", "O", "O"),
         ("Selection", "O", "O"), ("Paper", "W", "W"), ("Text", "K", "K"), ("Shadow", "D", "K")]
CHOSEN = 2                                                 # Accent: stripes, highlights


def levels(code):
    """the GIME's 6-bit colour as red, green and blue levels, 0-3 each"""
    r = ((code >> 5) & 1) * 2 + ((code >> 2) & 1)
    g = ((code >> 4) & 1) * 2 + ((code >> 1) & 1)
    b = ((code >> 3) & 1) * 2 + (code & 1)
    return r, g, b


def code_of(r, g, b):
    return ((r >> 1) << 5) | ((r & 1) << 2) | ((g >> 1) << 4) | ((g & 1) << 1) | ((b >> 1) << 3) | (b & 1)


def text2(c, x, y, t, col):
    """text in the band: on the 640 screen the band's lines are in 320 mode,
    so its letters are 2 dots wide"""
    if c.xs == 1:
        return c.text(x, y, t, col)
    top = y - 5
    for ch in t:
        g = F8.get(ord(ch), F8[32])
        for j, r in enumerate(g):
            for i, b in enumerate(r):
                if b == "#":
                    c.px(x + 2 * i, top + j, col); c.px(x + 2 * i + 1, top + j, col)
        x += 2 * len(g[0])
    return x


def mark(c, M, sx, sy, sw, sh, code):
    """the chosen swatch stands out: a buff ring and a black one round it"""
    c.fill(sx - M.X(3), sy - 3, sx + sw - 1 + M.X(3), sy + sh + 2, "K")
    c.fill(sx - M.X(2), sy - 2, sx + sw - 1 + M.X(2), sy + sh + 1, "W")
    c.fill(sx, sy, sx + sw - 1, sy + sh - 1, "c%02X" % code)


def band(c, M, x0, y0, x1, current):
    """the colour band: all 64 colours in an 8 x 8 grid (four 4 x 4 blocks,
    one for each red level: green down, blue across), the three ramps and
    the chosen colour's code"""
    X = M.X
    c.fill(x0, y0, x1, y0 + 70, "W")
    c.hl(x0, x1, y0, "K")
    sw, sh, gap = X(12), 6, 2                   # swatch 12 x 6, 2 lines between rows
    gx, gy = x0 + X(6), y0 + 5
    r0, g0, b0 = levels(current)
    for row in range(8):
        for col in range(8):
            r = (row // 4) * 2 + (col // 4)
            code = code_of(r, row % 4, col % 4)
            sx = gx + col * (sw + X(2)) + (X(3) if col >= 4 else 0)
            sy = gy + row * (sh + gap) + (2 if row >= 4 else 0)
            c.fill(sx - M.xs, sy - 1, sx + sw - 1 + M.xs, sy + sh, "K")    # a black edge
            c.fill(sx, sy, sx + sw - 1, sy + sh - 1, "c%02X" % code)
            if code == current:
                chosen = (sx, sy, code)
    mark(c, M, *chosen[:2], sw, sh, chosen[2])
    # the ramps, each lined up with a row of the grid
    rx = gx + 8 * (sw + X(2)) + X(16)
    for k, name in enumerate(("Red", "Green", "Blue")):
        sy = gy + (2 * k + 1) * (sh + gap)
        text2(c, rx, sy + 6, name, "K")
        lv = (r0, g0, b0)
        for n in range(4):
            v = list(lv); v[k] = n
            sx = rx + X(28) + n * (sw + X(2))
            c.fill(sx - M.xs, sy - 1, sx + sw - 1 + M.xs, sy + sh, "K")
            c.fill(sx, sy, sx + sw - 1, sy + sh - 1, "c%02X" % code_of(*v))
            if n == lv[k]:
                mark(c, M, sx, sy, sw, sh, code_of(*v))
    text2(c, rx, gy + 7 * (sh + gap) + 2, "$%02X" % current, "K")


def colours(M):
    X = M.X
    c = T.new(M)
    y0 = M.H - T.BAR
    x0, wy0, x1, wy1 = X(2), 2, M.W - X(3), y0 - 3
    yc, ins = T.window(c, M, x0, wy0, x1, wy1, "Settings", ["file", "view", "help"], True, scroll=False)
    by0 = wy1 - 71                                          # the colour band's top
    # the category list, Display chosen
    lx1 = x0 + X(62)
    c.fill(x0 + M.xs, yc, lx1, by0 - 1, lambda x, y: "L" if ins(x, y) else None)
    c.vl(lx1, yc, by0 - 1, "K")
    yy = yc + 3
    for t in ("Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Sound", "Speech"):
        if t == "Display":
            c.rr(x0 + X(2), yy - 1, lx1 - X(2), yy + 9, 1, fill=M.acc, line=M.acc)
        c.text(x0 + X(6), yy + 7, t, "K")
        yy += 11
    # the tabs
    px0, px1 = lx1 + X(5), x1 - X(5)
    py = yc + 3
    tx = px0
    for k, t in enumerate(["Screen", "Theme", "Colours"]):
        on = k == 2
        w = c.tw(t, bold=on) + X(10)
        c.rr(tx, py, tx + w, py + 11, 2, fill=M.acc if on else "L", line="K")
        c.text(tx + X(5), py + 8, t, "K", bold=on)
        tx += w + X(3)
    c.hl(px0, px1, py + 13, "K")
    # the scheme
    sy = py + 25
    c.text(px0, sy, "Scheme", "K")
    sx = px0 + X(34)
    sw = X(66)
    c.rr(sx, sy - 9, sx + sw, sy + 3, 2, fill="W", line="K")
    c.text(sx + X(4), sy, "Look Book", "K")
    for k in range(3):
        c.hl(sx + sw - X(9) + k * M.xs, sx + sw - X(5) - k * M.xs, sy - 5 + k, "K")
    button(c, M, sx + sw + X(5), sy - 10, X(46), "Save as...")
    # the parts, two columns, each with its slot's swatch
    ly = sy + 8
    cw = X(60)
    for k, (t, s16, s4) in enumerate(ROLES):
        cx = px0 + (k // 4) * (cw + X(4))
        ry = ly + (k % 4) * 11
        if k == CHOSEN:
            c.rr(cx, ry, cx + cw, ry + 10, 1, fill=M.acc, line=M.acc)
            c.rr(cx + X(2), ry + 1, cx + X(13), ry + 9, 1, fill="W", line="W")
        fill = M.desk if t == "Desk" else (s16 if M.n == 16 else s4)
        c.rr(cx + X(3), ry + 2, cx + X(12), ry + 8, 1, fill=fill, line="K")
        c.text(cx + X(16), ry + 8, t, "K")
    # OK, Cancel and Defaults at the right of the parts
    bx = px1 - X(50)
    button(c, M, bx, ly - 2, X(50), "OK", default=True)
    button(c, M, bx, ly + 13, X(50), "Cancel")
    button(c, M, bx, ly + 28, X(50), "Defaults")
    # the colour band across the window
    slot = ROLES[CHOSEN][1] if M.n == 16 else ROLES[CHOSEN][2]
    band(c, M, x0 + M.xs, by0, x1 - M.xs, CODES[slot])
    T.taskbar(c, M, [("Settings", 1, True), ("Hard Disk", 1, False)],
              clock="12:02 PM" if M.xs == 1 else "Wed 23 Dec  12:02 PM")
    pointer(c, M, x0 + X(6) + 6 * X(14) + X(9), by0 + 5 + 5 * 8 + 2 + 3)
    return c


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    L.OUT = out
    for w, n, sx, sy in ((320, 16, 3, 3), (640, 4, 2, 4)):
        M = Mode(w, n)
        used = colours(M).save("coco3-%dx225-colours.png" % w, sx, sy, n + 64)
        print(w, len(used), "colours in the picture (the band reloads its slots row by row)")


if __name__ == "__main__":
    main()
