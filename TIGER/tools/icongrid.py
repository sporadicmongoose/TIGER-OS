#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""icongrid.py - icon test grid: GEOS 128's own file icons in TIGER's three
horizontal resolutions, drawn the way a CoCo screen shows them.

Usage: icongrid.py GEOS128.D64 OUTDIR

A CoCo stretches every mode across the same 4:3 picture, so only the
horizontal pixel size changes between modes: 256, 320 or 640 pixels in the
same width (the brief's open icon question, 2026-10-31). Each panel is a
deskTop-style file window rendered pixel for pixel, then scaled to a 4:3
picture (960x720), so the icons look as they would on the real machine.

Panels:
  256x192  BSW 8, icons 24x21 as stored
  320x200  BSW 9, icons 24x21 as stored
  640x200  BSW 9 (GEOS 128's 640 variant), icons 24x21 as stored  (option A)
  640x200  the same, icons doubled across to 48x21                 (option B)
Each has a check shape in the top-right corner that should look square on a
correct 4:3 display (24x24, 24x20 and 48x20 pixels): if it looks like a
rectangle, the display is not showing the CoCo's true proportions.
"""
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import d64        # noqa: E402
import fontcat    # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = {"bsw8": os.path.join(HERE, "..", "fonts", "tiger8.txt"),     # (2026-12-14: TIGER's
        "bsw9": os.path.join(HERE, "..", "fonts", "tiger9.txt"),     #   own fonts, not
        "bsw9_640": os.path.join(HERE, "..", "fonts", "tiger9_640.txt")}  #   Berkeley's BSW)
OUT_W, OUT_H = 960, 720          # a 4:3 picture


class Screen:
    """A 1-bit screen, 1 = black, as GEOS draws it."""
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [[0] * w for _ in range(h)]

    def set(self, x, y, v=1):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = v

    def rect(self, x0, y0, x1, y1, v):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, v)

    def frame(self, x0, y0, x1, y1):
        for x in range(x0, x1 + 1):
            self.set(x, y0); self.set(x, y1)
        for y in range(y0, y1 + 1):
            self.set(x0, y); self.set(x1, y)

    def pattern(self, x0, y0, x1, y1):           # GEOS 50% grey
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, (x + y) & 1)

    def icon(self, x, y, hd, xscale=1, size=None):
        w = hd["icon_w"]
        if size:                                  # area-average downscale
            src = [[int(b) for b in "".join(format(c, "08b")
                    for c in hd["icon"][r * w:(r + 1) * w])][:24] for r in range(21)]
            tw, th = size
            for ty in range(th):
                for tx in range(tw):
                    x0, x1 = tx * 24 / tw, (tx + 1) * 24 / tw
                    y0, y1 = ty * 21 / th, (ty + 1) * 21 / th
                    tot = cov = 0.0
                    for sy in range(int(y0), min(21, int(y1 + 0.999))):
                        for sx in range(int(x0), min(24, int(x1 + 0.999))):
                            a = (min(x1, sx + 1) - max(x0, sx)) * (min(y1, sy + 1) - max(y0, sy))
                            tot += a; cov += a * src[sy][sx]
                    if cov / tot >= 0.5:
                        self.set(x + tx, y + ty)
            return
        for r in range(min(hd["icon_h"], 21)):
            bits = "".join(format(b, "08b") for b in hd["icon"][r * w:(r + 1) * w])
            for c, bit in enumerate(bits):
                if bit == "1":
                    for k in range(xscale):
                        self.set(x + c * xscale + k, y + r)

    def text(self, x, y, s, font, reverse=False):
        """Draw text with its top at y; returns the width."""
        lines, _ = fontcat.render(font, s)
        for r, line in enumerate(lines):
            for c, ch in enumerate(line):
                on = ch not in (" ", ".", "0", False, 0)
                if reverse:
                    on = not on
                self.set(x + c, y + r, 1 if on else 0)
        return len(lines[0]) if lines else 0

    def image(self):
        im = Image.new("L", (self.w, self.h))
        im.putdata([0 if v else 255 for row in self.p for v in row])
        return im


def text_width(font, s):
    lines, _ = fontcat.render(font, s)
    return len(lines[0]) if lines else 0


def panel(files, w, h, font, xscale, per_row, title, size=None):
    """A deskTop-like screen: menu bar, a file window with two rows of
    icons, labels centred under them, a check square top right."""
    s = Screen(w, h)
    s.pattern(0, 0, w - 1, h - 1)                    # deskTop background
    bar_h = 12
    s.rect(0, 0, w - 1, bar_h, 0)
    s.frame(0, 0, w - 1, bar_h)
    s.text(4, 2, "geos  file  view  disk  select  page  options", font)
    # check square, top right of the menu bar area
    sq_w = 48 if w == 640 else 24             # 24x24, 24x20, 48x20
    sq_h = round(sq_w * 4 * h / (3 * w))
    s.rect(w - sq_w - 4, bar_h + 4, w - 5, bar_h + 3 + sq_h, 1)
    # file window
    icon_w = size[0] if size else 24 * xscale
    win_x0, win_y0 = 6, bar_h + 8
    win_x1 = w - sq_w - 12
    win_y1 = min(h - 12, win_y0 + 98)
    s.rect(win_x0, win_y0, win_x1, win_y1, 0)
    s.frame(win_x0, win_y0, win_x1, win_y1)
    s.rect(win_x0, win_y0, win_x1, win_y0 + 10, 1)   # title bar
    tw = text_width(font, title)
    s.rect((win_x0 + win_x1 - tw) // 2 - 3, win_y0 + 1,
           (win_x0 + win_x1 + tw) // 2 + 3, win_y0 + 9, 0)
    s.text((win_x0 + win_x1 - tw) // 2, win_y0 + 1, title, font)
    inner = win_x1 - win_x0 - 4
    slot = inner // per_row
    y = win_y0 + 16
    for i, (name, hd) in enumerate(files[:per_row * 2]):
        row, col = divmod(i, per_row)
        cx = win_x0 + 2 + col * slot + slot // 2
        iy = y + row * 40
        s.icon(cx - icon_w // 2, iy, hd, xscale, size)
        lw = text_width(font, name)
        if lw > slot - 2:                             # clip to the slot
            while name and text_width(font, name + "...") > slot - 2:
                name = name[:-1]
            name += "..."
            lw = text_width(font, name)
        s.text(cx - lw // 2, iy + 23, name, font)
    info = "%d files on this page, %d per row, slot %d px" % (
        min(len(files), per_row * 2), per_row, slot)
    s.text(win_x0 + 4, win_y1 - 10, info, font)
    return s


def to_crt(img, label):
    """Scale to a 4:3 picture, as the CoCo's monitor would show it, and
    caption it."""
    big = img.resize((OUT_W, OUT_H), Image.NEAREST).convert("RGB")
    out = Image.new("RGB", (OUT_W, OUT_H + 40), (40, 40, 40))
    out.paste(big, (0, 40))
    ImageDraw.Draw(out).text((10, 12), label, fill=(255, 255, 255))
    return out


def main(disk, outdir):
    d = d64.D64(disk)
    files = []
    for e in d.entries():
        if e["cbm"] == 0:
            continue
        hd = d.header(e)
        if hd:
            files.append((e["name"], hd))
    import fontcat
    fonts = {k: fontcat.record(v) for k, v in FONT.items()}
    os.makedirs(outdir, exist_ok=True)
    sheets = [
        ("grid_256x192.png", 256, 192, "bsw8", 1, 4,
         "256x192 (CoCo 2 / Level 1): 24x21 icons as stored, BSW 8"),
        ("grid_256x192_16.png", 256, 192, "bsw8", 1, 5,
         "256x192 option: 24x21 scaled down automatically to 16x20 (2 bytes), BSW 8",
         (16, 20)),
        ("grid_320x200.png", 320, 200, "bsw9", 1, 5,
         "320x200 (CoCo 3 / Level 2): 24x21 icons as stored, BSW 9"),
        ("grid_640x200_A.png", 640, 200, "bsw9_640", 1, 10,
         "640x200 option A: 24x21 icons as stored (same pixels, more per row)"),
        ("grid_640x200_B.png", 640, 200, "bsw9_640", 2, 8,
         "640x200 option B: icons doubled across to 48x21 (same size on screen)"),
    ]
    made = []
    for fn, w, h, f, xs, per_row, label, *sz in sheets:
        scr = panel(files, w, h, fonts[f], xs, per_row, "System 128",
                    sz[0] if sz else None)
        out = to_crt(scr.image(), label + "   (check shape top right should look square)")
        out.save(os.path.join(outdir, fn))
        made.append(out)
    # all four together, 2 x 2
    made = [made[0], made[2], made[3], made[4], made[1]]
    sheet = Image.new("RGB", (OUT_W * 2 + 20, (OUT_H + 60) * 3), (20, 20, 20))
    for i, im in enumerate(made):
        sheet.paste(im, ((i % 2) * (OUT_W + 20), (i // 2) * (OUT_H + 60)))
    sheet.save(os.path.join(outdir, "grid_all.png"))
    print("icon grids in", outdir, "-", len(files), "GEOS 128 file icons")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
