# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""(2026-12-22) The Look Book's icons for the system's own files, as 24 x 21
rows of '#' and '.', ready for art/icons.py and art/drive_icon.py.
(2026-12-27) The set is art/icons_industrial.py's, in the industrial design
style: one drawing for 2, 4 and 16 colours. The 2-colour one is used here; the
Color Computer 3's are its icon(name, 16) and icon(name, 4)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_industrial as _i                            # noqa: E402

W, H = 24, 21


def rows_of(name):
    """an industrial icon in 2 colours as '#'/'.' rows"""
    return ["".join("#" if c == "K" else "." for c in r) for r in _i.icon(name, 2)]


# the deskTop's names (art/icons.py's ICONS) and the set's
DESK = {"doc": "Letter", "write": "TigerWRITE", "calc": "Calculator", "notepad": "Notepad",
        "folder": "Folder", "printer": "Printer", "trash": "Trash", "font": "Font",
        "music": "Song", "settings": "Settings", "tora": "Tora", "sayplay": "Say & Play",
        "musicapp": "Music"}


def desk(name):
    return rows_of(DESK[name])


def drives():
    """the 5 1/4" and 3 1/2" disks and the hard disk"""
    return rows_of('5 1/4" disk'), rows_of('3 1/2" disk'), rows_of("Hard disk")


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
