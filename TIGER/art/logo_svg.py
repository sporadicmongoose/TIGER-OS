#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""logo_svg.py - the TIGER logo as a vector master (logo B, tiger print in a
circle; 2026-11-01), and every screen version rasterized from it,
so the logo stays the same everywhere (screen modes, web pages, print).

Usage: logo_svg.py OUTDIR
Writes OUTDIR/tiger-logo.svg (full colour), tiger-logo-bw.svg, and
logo_sheet.png (the SVG rendered, then the 16-colour, 4-colour (CoCo 3),
CoCo 2 artifact and black-and-white rasters, each made from the SVG).
"""
import math
import os
import sys

V = 320                      # viewBox size; the 32x32 icon grid is V/10 a cell
CX = CY = V / 2
R = 152                      # circle radius
RIM = 20                     # outline width (two pixels at 32x32)

# Stripes: near-vertical, wavy, tapered at both ends (x0, phase, half width),
# in 32-grid units, as in art/logo3.py's "vertical" style
STRIPES = ((4, 0.0, 1.6), (10, 1.7, 2.0), (16, 0.6, 2.0), (22, 2.4, 2.0), (28, 1.1, 1.6))


def stripe_path(x0, ph, w):
    left, right = [], []
    for i in range(0, 321):
        y = i / 10.0                       # grid units, 0..32
        t = 1 - abs(y - 15.5 - 4 * math.sin(ph * 3)) / 15
        if t <= 0:
            continue
        c = x0 + 2.2 * math.sin(y / 5.0 + ph)
        left.append((10 * (c - w * t), 10 * y))
        right.append((10 * (c + w * t), 10 * y))
    pts = left + right[::-1]
    return "M" + " L".join("%.1f %.1f" % p for p in pts) + " Z"


def svg(bw=False):
    fill = ("#ffffff" if bw else "url(#fur)")
    s = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">' % (V, V, V, V),
         '<title>TIGER</title>',
         '<defs>',
         '<linearGradient id="fur" x1="0" y1="0" x2="0" y2="1">',
         '<stop offset="0" stop-color="#faa532"/><stop offset="0.5" stop-color="#e87814"/>',
         '<stop offset="1" stop-color="#c8500a"/></linearGradient>',
         '<clipPath id="face"><circle cx="%g" cy="%g" r="%g"/></clipPath>' % (CX, CY, R - RIM / 2),
         '</defs>',
         '<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (CX, CY, R, fill),
         '<g clip-path="url(#face)" fill="#101010">']
    for x0, ph, w in STRIPES:
        s.append('<path d="%s"/>' % stripe_path(x0, ph, w))
    s += ['</g>',
          '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="#101010" stroke-width="%d"/>'
          % (CX, CY, R - RIM / 2, RIM),
          '</svg>']
    return "\n".join(s)


def render(svgtext, w, h, browser):
    """The SVG at w x h pixels (stretched if w != h), as an RGBA image."""
    from PIL import Image
    import io
    page = browser.new_page(viewport={"width": w, "height": h})
    page.set_content('<html><body style="margin:0;background:transparent">'
                     + svgtext.replace('width="%d" height="%d"' % (V, V),
                                       'width="%d" height="%d" preserveAspectRatio="none"' % (w, h))
                     + "</body></html>")
    png = page.screenshot(omit_background=True, clip={"x": 0, "y": 0, "width": w, "height": h})
    page.close()
    return Image.open(io.BytesIO(png)).convert("RGBA")


def quantize(img, palette, bw=False):
    """Each pixel to the nearest palette colour; transparent stays empty."""
    out = []
    for y in range(img.height):
        row = []
        for x in range(img.width):
            r, g, b, a = img.getpixel((x, y))
            if a < 128:
                row.append(None)
                continue
            if bw:
                row.append((16, 16, 16) if (r + g + b) / 3 < 128 else (250, 250, 240))
                continue
            row.append(min(palette, key=lambda p: (p[0] - r) ** 2 + (p[1] - g) ** 2 + (p[2] - b) ** 2))
        out.append(row)
    return out


def draw(grid, pw, ph):
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (len(grid[0]) * pw, len(grid) * ph), (250, 250, 240))
    d = ImageDraw.Draw(im)
    for y, row in enumerate(grid):
        for x, c in enumerate(row):
            if c:
                d.rectangle([x * pw, y * ph, (x + 1) * pw - 1, (y + 1) * ph - 1], c)
    return im


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    full, bw = svg(), svg(bw=True)
    open(os.path.join(out, "tiger-logo.svg"), "w").write(full)
    open(os.path.join(out, "tiger-logo-bw.svg"), "w").write(bw)
    from playwright.sync_api import sync_playwright
    from PIL import Image, ImageDraw
    K, W = (16, 16, 16), (250, 250, 240)
    P16 = [K, (250, 165, 50), (232, 120, 20), (200, 80, 10)]
    P4 = [K, (232, 120, 20), (200, 80, 10)]
    PART = [K, (232, 120, 20)]
    with sync_playwright() as p:
        b = p.chromium.launch()
        big = render(full, 256, 256, b)
        g16 = quantize(render(full, 32, 32, b), P16)
        g4 = quantize(render(full, 32, 32, b), P4)
        gart = quantize(render(full, 16, 32, b), PART)
        g2 = quantize(render(bw, 32, 32, b), None, bw=True)
        b.close()
    items = [("SVG master", big), ("16 colours", draw(g16, 8, 8)), ("4 colours (CoCo 3)", draw(g4, 8, 8)),
             ("CoCo 2 artifact", draw(gart, 16, 8)), ("2 colours", draw(g2, 8, 8))]
    sheet = Image.new("RGB", (20 + 276 * len(items), 316), (200, 200, 200))
    d = ImageDraw.Draw(sheet)
    for j, (lab, it) in enumerate(items):
        bg = Image.new("RGB", it.size, (250, 250, 240))
        bg.paste(it, (0, 0), it if it.mode == "RGBA" else None)
        sheet.paste(bg, (20 + j * 276, 40))
        d.text((20 + j * 276, 12), lab, fill=(0, 0, 0))
    sheet.save(os.path.join(out, "logo_sheet.png"))
    # the black-and-white bitmap for the About box (4 bytes a row, 1 = black)
    with open(os.path.join(out, "logo_bw.inc"), "w") as f:
        f.write("; logo_bw.inc - generated by art/logo_svg.py from tiger-logo-bw.svg\n")
        for row in g2:
            bits = "".join("1" if c == K else "0" for c in row)
            f.write("                fcb     $84," + ",".join(
                "$%02X" % int(bits[i:i + 8], 2) for i in range(0, 32, 8)) + "\n")
