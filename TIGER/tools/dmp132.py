#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""dmp132.py - a virtual Tandy DMP-132: printer data to pages (2026-12-23).

Usage: dmp132.py [--lf] [--dpi N] DATA OUT.pdf|OUT.png

DATA is what TIGER sent the printer (printer type 3, Tandy DMP), as XRoar
writes it with  -serial-out DATA -serial-out-baud 2400.  The pages come out
as one PDF, or as OUT-1.png, OUT-2.png, ... for a .png name.

What it reads (the DMP 132's manual, chapter 6):
  CHR$(18)        graphics mode on; CHR$(30) off
  graphics bytes  128 + 7 dots, the top dot 1: one column of 480 (60 an inch)
  CR (13)         back to the left margin; with --lf (DIP switch 1-2) a
                  line feed as well
  LF (10)         a line: 1/6" in text, 7/72" in graphics mode
  FF (12)         the next page
  32-126          text at 10 characters an inch
Anything else is ignored. The page is 8.5 x 11 inches with the print area
8 inches wide from a quarter-inch margin, as on the printer.
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFont

PAGE_W, PAGE_H = 8.5, 11.0
MARGIN = 0.25


class Printer:
    def __init__(self, dpi, auto_lf):
        self.dpi = dpi
        self.auto_lf = auto_lf
        self.pages = []
        self.font = self._font()
        self._new_page()
        self.gfx = False

    def _font(self):
        size = max(8, int(self.dpi / 7))
        for name in ("DejaVuSansMono.ttf", "LiberationMono-Regular.ttf"):
            try:
                return ImageFont.truetype(name, size)
            except OSError:
                pass
        try:
            return ImageFont.load_default(size=size)
        except TypeError:
            return ImageFont.load_default()

    def _new_page(self):
        img = Image.new("1", (int(PAGE_W * self.dpi), int(PAGE_H * self.dpi)), 1)
        self.pages.append(img)
        self.draw = ImageDraw.Draw(img)
        self.x = 0.0                    # inches from the margin
        self.y = MARGIN                 # inches from the top of the page

    def line_feed(self):
        self.y += 7 / 72 if self.gfx else 1 / 6
        if self.y > PAGE_H - MARGIN:
            self._new_page()

    def column(self, b):
        d = self.dpi
        x0 = int((MARGIN + self.x) * d)
        x1 = max(x0 + 1, int((MARGIN + self.x + 1 / 60) * d))
        for bit in range(7):
            if b & (1 << bit):
                y0 = int((self.y + bit / 72) * d)
                y1 = max(y0 + 1, int((self.y + (bit + 1) / 72) * d))
                self.draw.rectangle([x0, y0, x1 - 1, y1 - 1], fill=0)
        self.x += 1 / 60

    def char(self, c):
        if self.x < 8.0:
            d = self.dpi
            self.draw.text((int((MARGIN + self.x) * d), int(self.y * d)), chr(c), font=self.font, fill=0)
        self.x += 1 / 10

    def feed(self, data):
        for b in data:
            if b == 18:
                self.gfx = True
            elif b == 30:
                self.gfx = False
            elif b == 13:
                self.x = 0.0
                if self.auto_lf:
                    self.line_feed()
            elif b == 10:
                self.line_feed()
            elif b == 12:
                self._new_page()
            elif self.gfx and b >= 128:
                self.column(b & 127)
            elif not self.gfx and 32 <= b < 127:
                self.char(b)

    def used_pages(self):
        pages = list(self.pages)
        while len(pages) > 1 and pages[-1].getextrema()[0] != 0:      # blank (no black dot)
            pages.pop()
        return pages


def main():
    ap = argparse.ArgumentParser(description="a virtual Tandy DMP-132: printer data to pages")
    ap.add_argument("data")
    ap.add_argument("out")
    ap.add_argument("--lf", action="store_true", help="CR also feeds a line (DIP switch 1-2)")
    ap.add_argument("--dpi", type=int, default=144)
    a = ap.parse_args()
    p = Printer(a.dpi, a.lf)
    with open(a.data, "rb") as f:
        p.feed(f.read())
    pages = p.used_pages()
    if a.out.lower().endswith(".pdf"):
        rgb = [pg.convert("RGB") for pg in pages]
        rgb[0].save(a.out, save_all=True, append_images=rgb[1:], resolution=a.dpi)
        print("%s: %d page(s)" % (a.out, len(pages)))
    else:
        base, ext = os.path.splitext(a.out)
        for i, pg in enumerate(pages, 1):
            pg.save("%s-%d%s" % (base, i, ext or ".png"))
        print("%s: %d page(s), %s-1%s ..." % (a.out, len(pages), base, ext or ".png"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
