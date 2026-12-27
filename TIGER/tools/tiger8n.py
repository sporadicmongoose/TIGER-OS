#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tiger8n.py - (2026-12-27) TIGER 8N, the system font: TIGER 8
(fonts/tiger8.txt) with ten small letters, the figures and the slash 3 dots
wide and a gap, so about 60 letters fit across 256 dots instead of 55.
Bowls are cut on the slant of the title bar's stripes (SLANT). Writes fonts/tiger8n.txt."""
import os
F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fonts")
NARROW = {                                                # rows 0-7, the baseline row 5
    "a": "... ... ##. .## #.# ### ... ...",
    "c": "... ... .## #.. #.. .## ... ...",
    "e": "... ... .#. ### #.. .## ... ...",
    "k": "#.. #.. #.# ##. ##. #.# ... ...",
    "o": "... ... .#. #.# #.# .#. ... ...",
    "s": "... ... .## ##. .## ##. ... ...",
    "v": "... ... #.# #.# #.# .#. ... ...",
    "x": "... ... #.# .#. .#. #.# ... ...",
    "y": "... ... #.# #.# #.# .## ..# ##.",
    "z": "... ... ### .#. #.. ### ... ...",
    # the figures: all one width, so a clock or a column of them never shifts
    "0": ".#. #.# #.# #.# #.# .#. ... ...",
    "1": ".#. ##. .#. .#. .#. ### ... ...",
    "2": "##. ..# ..# .#. #.. ### ... ...",
    "3": "##. ..# .#. ..# ..# ##. ... ...",
    "4": "#.# #.# #.# ### ..# ..# ... ...",
    "5": "### #.. ##. ..# ..# ##. ... ...",
    "6": ".## #.. ##. #.# #.# .#. ... ...",
    "7": "### ..# ..# .#. .#. .#. ... ...",
    "8": ".#. #.# .#. #.# #.# .#. ... ...",
    "9": ".#. #.# #.# .## ..# ##. ... ...",
    "/": "..# ..# .#. .#. #.. #.. ... ...",
}

SLANT = {                                                 # round at the top left and the bottom right, square
    # at the other two corners; c stays round, or it reads as an r. The widths are TIGER 8N's.
    "a": "... ... .## #.# #.# .## ... ...",
    "b": "#... #... #.#. ##.# #..# ###. .... ....",
    "d": "...# ...# .### #..# #.## .#.# .... ....",
    "g": ".... .... .### #..# #.## .#.# ...# ###.",
    "h": "#... #... #.#. ##.# #..# #..# .... ....",
    "n": ".... .... #.#. ##.# #..# #..# .... ....",
    "p": ".... .... #.#. ##.# #..# ###. #... #...",
    "q": ".... .... .### #..# #.## .#.# ...# ...#",
    "u": ".... .... #..# #..# #.## .#.# .... ....",
    "D": "##.. #.#. #..# #..# #..# ###. .... ....",
    "G": ".### #... #.## #..# #..# ###. .... ....",
    "O": ".#### #...# #...# #...# #...# ####. ..... .....",
    "Q": ".#### #...# #...# #.#.# #..#. ###.# ..... .....",
    "S": ".### #... .##. ...# ...# ###. .... ....",
    "U": "#..# #..# #..# #..# #..# ###. .... ....",
    "0": ".## #.# #.# #.# #.# ##. ... ...",
}
NEW = {**NARROW, **SLANT}


def letters():
    """code -> (its line, its 8 rows)"""
    t = open(os.path.join(F, "tiger8.txt")).read().split("\n")
    g, i = {}, 0
    while i < len(t) and t[i].startswith("char"):
        c = int(t[i].split()[1])
        g[c] = (t[i], ["." + r for r in NEW[chr(c)].split()] if chr(c) in NEW else t[i + 1:i + 9])
        i += 9
    return g


if __name__ == "__main__":
    with open(os.path.join(F, "tiger8n.txt"), "w") as f:
        for line, rows in letters().values():
            f.write(line + "\n" + "\n".join(rows) + "\n")
