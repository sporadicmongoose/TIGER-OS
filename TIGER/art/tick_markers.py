# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) KDE-style tick markers on chosen icons, at 256 x 192: a tick on
each chosen icon's corner, a plus on the icon under the pointer.

Usage: tick_markers.py [OUTDIR]"""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = [sys.argv[0], OUT]
import select_menu as S                        # (also writes its own mock-ups to OUT)
from look_v3 import *
from gui_assets import marker                  # TIGER's shared GUI assets

c = C(W, H); S.desk(c)
pos = S.window(c)
chosen = {0, 1, 4}
for k, (x, y, t) in enumerate(pos):
    S.label(c, x + 12, y + 30, t, k in chosen)
    if k in chosen: marker(c, x - 4, y - 3, True)
x, y, t = pos[2]
marker(c, x - 4, y - 3, False)
pointer(c, x + 4, y + 6)
c.save(os.path.join(OUT, "tick-markers.png"), scale=2)
