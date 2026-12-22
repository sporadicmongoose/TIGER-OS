#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mktheme.py (0.713; include/theme.inc, docs/themes.md) - a theme file: the
record Start-up loads into a pool page and points thmPtr at. One sector.

    mktheme.py OUT [--name NAME]      (NAME: "TIGER", the default (the Look Book's), "Look Book" or "Classic")

TIGER's own theme today: the values the system draws with, written down.
The UI side changes the values (and adds fields after TH_SEL, raising
TH_VERSION) as the new look comes in."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkroundbox  # noqa: E402

TH_VERSION = 4
TD_NS = 16
THEMES = {
    # (2026-12-22) TIGER's built-in theme is now the Look Book's (the title at
    # the left, cut before the stripes); the earlier one, its title centred,
    # stays as "Classic"
    "Classic": dict(
        swin=1, sbtn=1, spart=0,   # shadows: windows, buttons, small parts
        desk=0xFF,                 # the desk: Display's own choice
        focus=0xAA,                # the focus outline: dotted
        grey=(0x44, 0x11),         # dimmed items: one dot in four made white,
                                   #   so 1-dot text stays readable (
                                   #   2026-12-12; was the $55,$AA checkerboard)
        radius=3,                  # boxes' corners
        barh=11, itemh=12, border=1,
        accent=0, sel=0),
    # (2026-12-13) the Look Book's look (the new default theme to be): as
    # TIGER's, with the title at the left just after the close box, cut at a
    # whole word before the stripes. Black and white on the Color Computer 2.
    # Build it with --name "Look Book" and put it on a disk as SYSTEM:TIGER
    # Theme to try it.
    "Look Book": dict(
        swin=1, sbtn=1, spart=0,
        desk=0xFF,
        focus=0xAA,
        grey=(0x44, 0x11),
        radius=3,
        barh=11, itemh=12, border=1,
        accent=0, sel=0,
        titlealign="left", titlel=16, stripw=28),
}
THEMES["TIGER"] = THEMES["Look Book"]


def record(t):
    hdr = bytes([TH_VERSION, t["swin"], t["sbtn"], t["spart"], t["desk"], t.get("titlel", 16),
                 t.get("stripw", 28), t["focus"], t["barh"], t["itemh"], t["border"], t["accent"],
                 t["sel"], {"centre": 0, "left": 1}[t.get("titlealign", "centre")], 0, 0])
    ss = mkroundbox.scripts(t["focus"], t["grey"], t["radius"])
    # (TH_VER 4, 2026-12-22) the table: TD_NS words, script n's offset in the
    # record (big-endian, 0 = the Kernal's own); the record up to 512 bytes
    tab, body, o = [0] * TD_NS, b"", 16 + 2 * TD_NS
    for i, x in enumerate(ss):
        tab[i] = o + len(body)
        body += x
    rec = hdr + b"".join(bytes([v >> 8, v & 255]) for v in tab) + body
    assert len(hdr) == 16 and len(rec) <= 512, len(rec)
    return rec                  # (Start-up builds it in: no padding)


def main():
    out = sys.argv[1]
    name = sys.argv[sys.argv.index("--name") + 1] if "--name" in sys.argv else "TIGER"
    open(out, "wb").write(record(THEMES[name]))


if __name__ == "__main__":
    main()
