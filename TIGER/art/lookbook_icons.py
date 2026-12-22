# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) The Look Book's icons for the system's own files: the one-bit
set the Look Book's Color Computer 2 pages show (art/look_mock.py's I1, made
from art/look_coco3.py's 16-colour drawings), and its drive icons, as
24 x 21 rows of '#' and '.', ready for art/icons.py and art/drive_icon.py.
The Color Computer 3's colour sets are art/look_coco3.py's icons(16) and
icons(4)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import look_mock as _m                                   # noqa: E402

W, H = 24, 21


def rows_of(c):
    """a look_mock canvas (24 x 21) as '#'/'.' rows"""
    return ["".join("#" if c.get(x, y) else "." for x in range(W)) for y in range(H)]


# the deskTop's names (art/icons.py's ICONS) and the Look Book's drawings
DESK = {"doc": "Letter", "write": "TigerWRITE", "calc": "Calculator", "notepad": "Notepad",
        "folder": "Games", "printer": "Printer", "trash": "Trash", "font": "Roma",
        "music": "BACH.SNG", "settings": "Settings", "tora": "Tora", "sayplay": "Say & Play",
        "musicapp": "Music"}


def desk(name):
    return rows_of(_m.I1[DESK[name]])


def drives():
    """the 5 1/4" and 3 1/2" floppies and the hard drive, the Look Book's"""
    return rows_of(_m.drive525()), rows_of(_m.drive35()), rows_of(_m.hdd())


def _grid_rows(g):
    import look_defaults as _ld
    return _ld.one_bit_rows(g.p if hasattr(g, "p") else g)


def default(name):
    """art/look_defaults.py's icons (deskacc, unknown, picture, ...)"""
    import look_defaults as _ld
    return _grid_rows(_ld.DEFAULTS[name]())


def device(name):
    """art/look_devices.py's icons (mouse, keyboard, joystick, clock, screen, ...)"""
    import look_devices as _lv
    return _grid_rows(_lv.DEVICES[name]())
