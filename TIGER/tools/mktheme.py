#!/usr/bin/env python3
"""mktheme.py (0.713; include/theme.inc, docs/themes.md) - a theme file: the
record Start-up loads into a pool page and points thmPtr at. One sector.

    mktheme.py OUT [--name NAME]

TIGER's own theme today: the values the system draws with, written down.
The UI side changes the values (and adds fields after TH_SEL, raising
TH_VERSION) as the new look comes in."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkroundbox  # noqa: E402

TH_VERSION = 3
TD_NS = 8
THEMES = {
    "TIGER": dict(
        swin=1, sbtn=1, spart=0,   # shadows: windows, buttons, small parts
        desk=0xFF,                 # the desk: Display's own choice
        focus=0xAA,                # the focus outline: dotted
        grey=(0x44, 0x11),         # dimmed items: one dot in four made white,
                                   #   so 1-dot text stays readable (
                                   #   2026-12-12; was the $55,$AA checkerboard)
        radius=3,                  # boxes' corners
        barh=11, itemh=12, border=1,
        accent=0, sel=0),
}


def record(t):
    hdr = bytes([TH_VERSION, t["swin"], t["sbtn"], t["spart"], t["desk"], t.get("titlel", 16),
                 t.get("stripw", 28), t["focus"], t["barh"], t["itemh"], t["border"], t["accent"],
                 t["sel"], {"centre": 0, "left": 1}[t.get("titlealign", "centre")], 0, 0])
    ss = mkroundbox.scripts(t["focus"], t["grey"], t["radius"])
    tab, body, o = [0] * TD_NS, b"", 16 + TD_NS
    for i, x in enumerate(ss):
        tab[i] = o + len(body)
        body += x
    rec = hdr + bytes(tab) + body
    assert len(hdr) == 16 and len(rec) <= 256, len(rec)
    return rec                  # (Start-up builds it in: no padding)


def main():
    out = sys.argv[1]
    name = sys.argv[sys.argv.index("--name") + 1] if "--name" in sys.argv else "TIGER"
    open(out, "wb").write(record(THEMES[name]))


if __name__ == "__main__":
    main()
