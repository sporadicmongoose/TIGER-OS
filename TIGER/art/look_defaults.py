#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Default icons for files with no icon of their own (2026-12-12).

Drawn the Look Book's way (art/look_coco3.py: objects as themselves, lit from
the top left, thin dark outlines, a badge at a document's lower left for its
kind), so one drawing gives the 16-colour, 4-colour and one-bit sets.

The deskTop and the File Selector choose a file's icon in this order:
  1. the icon in its GEOS header;
  2. by GEOS file type (application, desk accessory, printer or input
     driver, system file, auto-exec, font, application data);
  3. for a file with no GEOS type, by its name's extension (.txt, .bas,
     .bin, .pic, .sng, .zip, .dsk ...);
  4. "unknown".
The table is in docs/ui-design.md, "Default icons".

    look_defaults.py                 writes apps/desktop/dtdefault.inc (one bit)
    look_defaults.py --png FILE      a preview sheet: 16 colours, 4, one bit
"""
import importlib.util as _ilu
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    sp = _ilu.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    m = _ilu.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m


L3 = _load("look_coco3")
Ic, sheet_page, badge = L3.Ic, L3.sheet_page, L3.badge


def doc_with(face, lite, dark, glyph, gc, lines=True):
    c = Ic()
    sheet_page(c, lines=lines)
    badge(c, 1, 12, face, lite, dark, glyph, gc)
    return c


def ic_unknown():
    c = Ic()
    sheet_page(c, lines=False)
    c.art(8, 5, [".####.", "##..##", "....##", "...##.", "..##..", "..##..", "......", "..##..", "..##.."],
          {"#": "D"})
    return c.p


def ic_deskacc():
    """a desk accessory: a small window of its own"""
    c = Ic()
    c.box(2, 3, 21, 18, "W", "W", "L")
    c.fill(3, 4, 20, 6, "K")                             # its title bar
    c.px(5, 5, "O"); c.px(4, 5, "O")                     # the close box
    for x in range(14, 20, 2): c.px(x, 5, "W")           # the stripes
    for y, w in ((9, 13), (11, 10), (13, 12), (15, 8)):
        c.h(5, 5 + w, y, "D")
    return c.p


PRN = [".###.", "#####", "#...#", "#####", ".###."]
MOUSE = [".###.", "#.#.#", "#####", "#...#", ".###."]
GEAR5 = ["#.#.#", ".###.", "##.##", ".###.", "#.#.#"]
BOLT = ["..###", ".###.", "#####", ".##..", "##..."]
DISK5 = ["####.", "#.#.#", "#####", "#...#", "#####"]


def ic_prndrv():
    return doc_with("L", "W", "D", PRN, "K").p


def ic_inpdrv():
    return doc_with("L", "W", "D", MOUSE, "K").p


def ic_sysfile():
    return doc_with("D", "L", "K", GEAR5, "W").p


def ic_autoexec():
    return doc_with("O", "Y", "R", BOLT, "K").p


def ic_picture():
    c = Ic()
    sheet_page(c, lines=False)
    c.fill(6, 6, 16, 17, "K")                            # a framed picture
    c.fill(7, 7, 15, 16, "S")                            # the sky
    c.disc(13, 9, 1, "O")                                # the sun
    for x in range(7, 16):                               # the hills
        top = 16 - max(0, 5 - abs(x - 10)) if x < 13 else 16 - max(0, 3 - abs(x - 14))
        c.v(x, top, 16, "D")
    return c.p


def ic_music():
    c = Ic()
    sheet_page(c, lines=False)
    c.art(6, 4, [".....######", ".....######", ".....#....#", ".....#....#", ".....#....#",
                 ".....#....#", "..###..####", ".####.#####", ".###...###."], {"#": "K"})
    c.h(7, 16, 15, "D"); c.h(7, 14, 17, "D")
    return c.p


def ic_archive():
    c = Ic()
    sheet_page(c, lines=False)
    for y in range(1, 13):                               # the zip's teeth
        c.px(10 if y % 2 else 11, y, "K")
        c.px(11 if y % 2 else 12, y, "D")
    c.box(8, 13, 13, 19, "L", "W", "D")                  # its pull
    c.fill(10, 15, 11, 17, "K")
    return c.p


def ic_diskimg():
    return doc_with("N", "B", "K", DISK5, "W", lines=True).p


DEFAULTS = {"unknown": ic_unknown, "deskacc": ic_deskacc, "prndrv": ic_prndrv,
            "inpdrv": ic_inpdrv, "sysfile": ic_sysfile, "autoexec": ic_autoexec,
            "picture": ic_picture, "music": ic_music, "archive": ic_archive,
            "diskimg": ic_diskimg}

# one bit (art/look_mock.py's ONE): black, white, or the half dither
ONE = {"K": "1", "W": "0", "L": "0", "D": "1", "Y": "0", "S": "0", "G": "0", "O": "h", "R": "h",
       "T": "h", "M": "h", "P": "h", "Q": "h", "E": "1", "N": "1", "B": "1"}


def one_bit_rows(grid):
    out = []
    for y, r in enumerate(grid):
        s = ""
        for x, k in enumerate(r):
            t = ONE.get(k, "1") if k else "0"
            s += "#" if (t == "1" or (t == "h" and (x + y) & 1)) else "."
        out.append(s)
    return out


def emit(name, rows):
    out = ["dt_ic_" + name, "                fcb     $80+63"]
    for r in rows:
        v = int(r.replace("#", "1").replace(".", "0"), 2)
        out.append("                fcb     $%02X,$%02X,$%02X  ; %s" % (v >> 16, v >> 8 & 255, v & 255, r))
    return "\n".join(out) + "\n"


def main():
    if "--png" in sys.argv:
        from PIL import Image
        S, gap = 4, 8
        names = list(DEFAULTS)
        im = Image.new("RGB", ((24 + gap) * len(names) * S, (21 + gap) * 3 * S), (200, 200, 200))
        for i, n in enumerate(names):
            g16 = DEFAULTS[n]()
            g4 = [[L3.M4.get(k, k) if k else None for k in r] for r in g16]
            g1 = one_bit_rows(g16)
            for row, (grid, one) in enumerate(((g16, False), (g4, False), (g1, True))):
                ox, oy = i * (24 + gap) + gap // 2, row * (21 + gap) + gap // 2
                for y in range(21):
                    for x in range(24):
                        if one:
                            col = (0, 0, 0) if grid[y][x] == "#" else (255, 255, 255)
                        else:
                            k = grid[y][x]
                            col = L3.PAL[k] if k else (255, 255, 255)
                        for a in range(S):
                            for b in range(S):
                                im.putpixel(((ox + x) * S + a, (oy + y) * S + b), col)
        im.save(sys.argv[sys.argv.index("--png") + 1])
        return
    root = os.path.join(HERE, "..")
    with open(os.path.join(root, "apps", "desktop", "dtdefault.inc"), "w") as f:
        f.write("; generated by art/look_defaults.py: default icons for files with none of\n"
                "; their own (24x21, one bit; chosen by GEOS type, then name extension:\n"
                "; docs/ui-design.md, \"Default icons\")\n\n")
        f.write("\n".join(emit(n, one_bit_rows(DEFAULTS[n]())) for n in DEFAULTS))


if __name__ == "__main__":
    main()
