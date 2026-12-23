# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""gui_assets.py - TIGER's GUI assets, drawn once and reused everywhere.

Every small picture the interface uses (the emblem, menu arrow, tick marker,
window button glyphs, tray icons) is defined here and nowhere else. The
mock-ups in art/ import it, and tools/mkguiassets.py turns the same rows into
guiassets.inc (in the build folder) for the Kernal, the deskTop, the UI Library and programs,
so the screen, the mock-ups and the Look Book can never drift apart.

Rules:
- One drawing per asset. Need a variant (pressed, inverted, doubled across for
  the 640-dot screen)? Derive it in code from the one drawing.
- Rows are strings, "#" ink and "." paper, all rows the same width.
- A new asset goes in ASSETS with a one-line purpose, then into the mock-ups.
"""

# TIGER's circular tiger print: the manual's emblem, the system font's logo
# character (fonts/tiger8.txt, char 127), the start button and the TIGER menu
EMBLEM = ["..####..",
          ".#.#.##.",
          "#..#.#.#",
          "#.#..#.#",
          "#.#.#..#",
          "#..#.#.#",
          ".##.#.#.",
          "..####.."]

# The end of a menu line that opens another column
ARROW = ["...#..",
         "....#.",
         "######",
         "....#.",
         "...#.."]

# The tick on a chosen icon's marker (KDE-style selection), drawn white on black
TICK = ["......#",
        ".....##",
        "#...##.",
        "##.##..",
        ".###...",
        "..#...."]

# The mark of a chosen "one of these" item in a menu (radio)
RADIO = [".###.",
         "#####",
         "#####",
         "#####",
         ".###."]

# The plus on an unchosen icon's marker
PLUS = ["..#..",
        "..#..",
        "#####",
        "..#..",
        "..#.."]

# Window button glyphs, 5 x 5, centred in the title bar's round white buttons
BTN_MIN = [".....",
           ".....",
           ".....",
           "#####",
           "#####"]
BTN_MAX = ["#####",
           "#####",
           "#...#",
           "#...#",
           "#####"]
BTN_RESTORE = [".####",
               "....#",
               "#####",
               "#..#.",
               "####."]
BTN_CLOSE = ["#...#",
             ".#.#.",
             "..#..",
             ".#.#.",
             "#...#"]

# Tray icons, 7 x 7 (one bit required; a colour form may follow, like file icons)
TRAY = {
    "calc":  ["#######", "#.....#", "#######", "#.#.#.#", "#######", "#.#.#.#", "#######"],
    "note":  ["#.#.#..", "######.", "#....#.", "#.##.#.", "#....#.", "#.##.#.", "######."],
    "sound": ["...#...", "..##.#.", "####..#", "####..#", "####..#", "..##.#.", "...#..."],
    "print": [".####..", ".#..#..", "#######", "#.....#", "#######", ".#..#..", ".####.."],
    "clock": ["..###..", ".#.#.#.", "#..#..#", "#..##.#", "#.....#", ".#...#.", "..###.."],
    "disk":  ["#######", "#.###.#", "#######", "#.....#", "#.###.#", "#.....#", "#######"],
}

# Every asset by its include label, with its purpose
ASSETS = {
    "emblem":     (EMBLEM, "TIGER's circular tiger print: start button, TIGER menu"),
    "arrow":      (ARROW, "menu line that opens another column"),
    "tick":       (TICK, "chosen icon's marker"),
    "plus":       (PLUS, "unchosen icon's marker"),
    "radio":      (RADIO, "menu item chosen of several"),
    "btn_min":    (BTN_MIN, "window button: minimize"),
    "btn_max":    (BTN_MAX, "window button: maximize"),
    "btn_rest":   (BTN_RESTORE, "window button: restore"),
    "btn_close":  (BTN_CLOSE, "window button: close"),
}
ASSETS.update({"tray_" + k: (v, "tray icon: " + k) for k, v in TRAY.items()})

for _name, (_rows, _) in ASSETS.items():
    assert _rows and all(len(r) == len(_rows[0]) for r in _rows), _name


def bits(c, x, y, rows, v=1, sx=1):
    """Draw an asset's ink at x, y in colour v; sx=2 doubles it across."""
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch == "#":
                for k in range(sx):
                    c.px(x + i * sx + k, y + j, v)
    return len(rows[0]) * sx


def emblem(c, x, y, pressed=False, sx=1):
    """The start button is the emblem itself, its ring the button's edge.
    Pressed, the inside goes black and the stripes white. Returns its width."""
    for j, r in enumerate(EMBLEM):
        a, b = r.index("#"), r.rindex("#")
        for i, ch in enumerate(r):
            if a <= i <= b:
                ring = i in (a, b) or j in (0, len(EMBLEM) - 1)
                if (ch == "#") != (pressed and not ring):
                    for k in range(sx):
                        c.px(x + i * sx + k, y + j, 1)
    return len(EMBLEM[0]) * sx


def window_buttons(c, x1, y0, full=False):
    """TIGER's window buttons at a title bar's right (x1 its right edge, y0 its
    top): white rounded boxes holding minimize, maximize or restore, close."""
    glyphs = (BTN_MIN, BTN_RESTORE if full else BTN_MAX, BTN_CLOSE)
    for bx, g in zip((x1 - 32, x1 - 21, x1 - 10), glyphs):
        c.rr(bx, y0 + 1, bx + 8, y0 + 9, 2, fill=0, line=0)
        bits(c, bx + 2, y0 + 3, g)


def marker(c, x, y, on):
    """The KDE-style marker on an icon's corner: a tick when chosen, a plus to
    choose it under the pointer."""
    c.rr(x, y, x + 8, y + 8, 1, fill=1 if on else 0, line=1)
    if on:
        bits(c, x + 1, y + 2, TICK, 0)
    else:
        bits(c, x + 2, y + 2, PLUS)
