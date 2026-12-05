#!/usr/bin/env python3
"""TIGER's look: a terminal program, 80 columns on the CoCo 3 (mock-ups,
2026-11-13; the user: "a virtual 80 column terminal program on the 320x225
logging into a DOS based BBS ... and another in 640x225 both using a variant of
the IBM font with its graphic semaphores like what early BBSes used").

The 640 screen uses the Tandy 1000's own text font (the user, 2026-11-13: "I
like the tandy look and it fits with the coco"), from VileR's Ultimate
Oldschool PC Font Pack (CC BY-SA 4.0; fonts/tandy1k):
  640 x 225: 8 x 8 cells, 80 x 24 under TIGER's menu bar and status line;
  or full screen, 80 x 25 in the Tandy's 225-line 8 x 9 cells, which fill
  the CoCo 3's 225 lines exactly. 4 colours.
  320 x 225: 4 x 8 cells, 80 x 24: the "virtual 80 columns", TIGER's own
  4-dot font with the PC's line and block characters drawn to fit (no PC
  font was 4 dots wide); 16 colours, which match ANSI's 16 one for one.
Writes docs/look/coco3-*-terminal.png. Not shipped. The BBS is made up."""
import importlib.util
import os

HERE = os.path.dirname(os.path.abspath(__file__))
_sp = importlib.util.spec_from_file_location("look_coco3", os.path.join(HERE, "look_coco3.py"))
L = importlib.util.module_from_spec(_sp); _sp.loader.exec_module(L)

# ANSI's 16 colours (0-7, then bright 8-15) as TIGER's 16
ANSI16 = ["K", "R", "E", "T", "N", "P", "Q", "L", "D", "O", "G", "Y", "B", "M", "S", "W"]
# on the 4-colour screen: black, buff, light grey, orange
ANSI4 = ["K", "O", "L", "O", "L", "O", "L", "L", "L", "O", "W", "W", "W", "O", "W", "W"]

SINGLE = {"─": "h", "│": "v", "┌": "dr", "┐": "dl", "└": "ur", "┘": "ul", "├": "vr", "┤": "vl",
          "┬": "hd", "┴": "hu", "┼": "hv"}
DOUBLE = {"═": "h", "║": "v", "╔": "dr", "╗": "dl", "╚": "ur", "╝": "ul", "╠": "vr", "╣": "vl"}


def load_tandy(name):
    """the Tandy 1000 font (fonts/tandy1k: VileR's, CC BY-SA 4.0): {code: rows}"""
    L_ = open(os.path.join(HERE, "..", "fonts", "tandy1k", name)).read().split("\n")
    g, i = {}, 0
    while i < len(L_):
        if L_[i].startswith("char "):
            n = int(L_[i].split()[1]); r = []; i += 1
            while i < len(L_) and L_[i] and not L_[i].startswith("char"):
                r.append(L_[i]); i += 1
            g[n] = r
        else:
            i += 1
    return g


T8 = load_tandy("tandy1k-8x8.txt")
T9 = load_tandy("tandy1k-8x9.txt")
LOWCP = "\u0000☺☻♥♦♣♠•◘○◙♂♀♪♫☼►◄↕‼¶§▬↨↑↓→←∟↔▲▼"


def cp437(ch):
    if ch in LOWCP[1:]: return LOWCP.index(ch)
    if ch == "⌂": return 127
    try:
        return ch.encode("cp437")[0]
    except Exception:
        return 63


def glyph(ch, cw, ch_h, font, bold):
    if isinstance(font, dict) and 65 in font and isinstance(font[65], list) and len(font[65][0]) == 8:
        rows = font[cp437(ch)]                    # (the Tandy 1000's font: as it is)
        return [(x, y) for y, r in enumerate(rows) for x, b in enumerate(r) if b == "#"]
    return glyph_own(ch, cw, ch_h, font, bold)


def glyph_own(ch, cw, ch_h, font, bold):
    """a cell's dots: a list of (x, y) that are ink"""
    out = []
    mx, my = cw // 2 - (1 if cw == 8 else 0), ch_h // 2 - 1
    if ch in SINGLE or ch in DOUBLE:
        k = SINGLE.get(ch) or DOUBLE.get(ch)
        dbl = ch in DOUBLE
        th = 2 if cw == 8 else 1                       # a vertical stroke's width
        def hline(x0, x1):
            for y in ((my - 1, my + 1) if dbl else (my,)):
                for x in range(x0, x1): out.append((x, y))
        def vline(y0, y1):
            xs = ((mx - 2, mx + 2) if cw == 8 else (0, 2)) if dbl else (mx,)
            for x in xs:
                for t in range(th if not dbl or cw == 8 else 1):
                    for y in range(y0, y1): out.append((x + t, y))
        if "h" in k: hline(0, cw)
        if "v" in k: vline(0, ch_h)
        if k in ("dr", "ur", "vr", "hd", "hu", "hv") or "r" in k: hline(mx, cw)
        if "l" in k: hline(0, mx + 1)
        if "d" in k: vline(my, ch_h)
        if "u" in k: vline(0, my + 1)
        return out
    if ch in "░▒▓█▀▄▌▐■":
        for y in range(ch_h):
            for x in range(cw):
                on = {"░": (x % 2 == 0 and y % 2 == 0), "▒": (x + y) % 2 == 0,
                      "▓": not (x % 2 == 1 and y % 2 == 1), "█": True, "▀": y < ch_h // 2,
                      "▄": y >= ch_h // 2, "▌": x < cw // 2, "▐": x >= cw // 2,
                      "■": 1 <= x < cw - 1 and 2 <= y < ch_h - 2}[ch]
                if on: out.append((x, y))
        return out
    g = font.get(ord(ch), font[32])
    w = len(g[0])
    lead = 1 if all(r[0] == "." for r in g) else 0
    wid = w - lead
    smear = bold and wid + 1 <= cw - 1
    x0 = max(0, (cw - wid - (1 if smear else 0)) // 2)
    for j, r in enumerate(g[:ch_h]):
        for i, b in enumerate(r[lead:]):
            if b == "#":
                for k in range(2 if smear else 1):
                    if x0 + i + k < cw: out.append((x0 + i + k, j))
    return out


def screen():
    """the BBS's 24 lines: (text, fg, bg) runs; colours are ANSI numbers"""
    T = []
    def row(*runs):
        T.append(list(runs))
    def blank():
        T.append([])
    LOGO = {
        "T": ["█████", "  █  ", "  █  ", "  █  ", "  █  "],
        "I": ["███", " █ ", " █ ", " █ ", "███"],
        "G": [" ████", "█    ", "█ ███", "█   █", " ███ "],
        "E": ["████", "█   ", "███ ", "█   ", "████"],
        "R": ["████ ", "█   █", "████ ", "█  █ ", "█   █"],
        "'": ["█", "▀", " ", " ", " "],
        "S": [" ████", "█    ", " ███ ", "    █", "████ "],
        " ": ["  ", "  ", "  ", "  ", "  "],
        "D": ["████ ", "█   █", "█   █", "█   █", "████ "],
        "N": ["█   █", "██  █", "█ █ █", "█  ██", "█   █"],
    }
    word = "TIGER'S DEN"
    lines = ["".join(LOGO[c][r] + " " for c in word) for r in range(5)]
    row(("CONNECT 19200/ARQ/V42BIS", 15, 0))
    row(("╔" + "═" * 76 + "╗", 14, 0))
    shades = [11, 11, 9, 9, 1]
    for r, ln in enumerate(lines):
        pad = (74 - len(ln)) // 2
        row(("║ ", 14, 0), ("░" * (pad - 1) + " ", 8, 0), (ln, shades[r], 0),
            (" " + "░" * (74 - pad - len(ln) - 1), 8, 0), (" ║", 14, 0))
    row(("╠" + "═" * 76 + "╣", 14, 0))
    msg = " ▓▒░  A DOS BBS since 1989  ·  2 nodes  ·  1.2 GB of files  ░▒▓ "
    pad = (76 - len(msg)) // 2
    row(("║", 14, 0), (" " * pad, 7, 0), (msg, 0, 3), (" " * (76 - pad - len(msg)), 7, 0), ("║", 14, 0))
    row(("╚" + "═" * 76 + "╝", 14, 0))
    row(("  Node 2", 10, 0), ("  ·  ", 8, 0), ("FidoNet 1:114/42", 3, 0), ("  ·  ", 8, 0),
        ("Sysop: Rusty", 13, 0), ("  ·  ", 8, 0), ("DenBoard 4.1", 6, 0))
    blank()
    row(("  ┌─", 6, 0), (" Login ", 15, 4), ("─" * 29 + "┐", 6, 0))
    for label, val, fg in (("First name : ", "TIGER", 11), ("Last name  : ", "USER", 11),
                           ("Password   : ", "********", 12)):
        row(("  │ ", 6, 0), (label, 7, 0), (val, fg, 0), (" " * (23 - len(val)) + "│", 6, 0))
    row(("  └" + "─" * 37 + "┘", 6, 0))
    blank()
    row(("  Welcome back, ", 7, 0), ("Tiger", 15, 0), ("!  You are caller ", 7, 0), ("#48,213", 14, 0),
        (".   Last on: ", 7, 0), ("11/12/26", 15, 0))
    row(("  You have ", 7, 0), ("3", 9, 0), (" new messages.  Time left today: ", 7, 0), ("60", 10, 0),
        (" minutes.", 7, 0))
    blank()
    row(("  ", 7, 0), ("[", 8, 0), ("Press ENTER to continue", 15, 0), ("]", 8, 0), (" ", 7, 0), ("■", 9, 0))
    while len(T) < 24:
        blank()
    return T[:24]


def terminal(w, full=False):
    n = 16 if w == 320 else 4
    M = L.Mode(w, n)
    c = L.Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    cw, chh = (4, 8) if w == 320 else (8, 9 if full else 8)
    font = L.F4 if w == 320 else (T9 if full else T8)
    amap = ANSI16 if n == 16 else ANSI4
    if full:
        return full_screen(c, M, cw, chh, font, amap, n)
    # the program's menu bar, its name on the right
    c.fill(0, 0, M.W - 1, 11, "K")
    L.mark(c, M.X(3), 2, M.acc)
    x = M.X(16)
    for t in ("file", "edit", "dial", "transfer", "settings"):
        x = c.text(x, 8, t, "W") + M.X(7)
    name = "Terminal: Tiger's Den"
    nw = c.tw(name) + M.X(8)
    c.rr(M.W - nw - M.X(3), 1, M.W - M.X(3), 10, 2, fill=M.acc, line=M.acc)
    c.text(M.W - nw + M.X(1), 8, name, "K")
    # the 80 x 24 screen
    top = 13
    c.fill(0, 12, M.W - 1, top - 1, "D" if n == 16 else "L")
    T = screen()
    for r, runs in enumerate(T):
        col = 0
        y0 = top + r * chh
        for text, fg, bg in runs:
            for ch in text:
                if col >= 80: break
                x0 = col * cw
                c.fill(x0, y0, x0 + cw - 1, y0 + chh - 1, amap[bg])
                for gx, gy in glyph(ch, cw, chh, font, bold=(w == 640)):
                    c.px(x0 + gx, y0 + gy, amap[fg])
                col += 1
        if col < 80:
            c.fill(col * cw, y0, M.W - 1, y0 + chh - 1, "K")
    # the cursor
    # the status foot
    yb = top + 24 * chh
    c.fill(0, yb, M.W - 1, M.H - 1, "K")
    c.fill(0, yb, M.W - 1, yb, M.acc)
    status = ["Online 00:04", "FujiNet 19200 8N1", "ANSI", "80 x 24", "Capture off"]
    x = M.X(4)
    for k, t in enumerate(status):
        if k:
            c.rr(x, yb + 4, x + M.X(2), yb + 7, 1, fill=M.acc, line=M.acc)
            x += M.X(6)
        x = c.text(x, yb + 9, t, "W") + M.X(6)
    lim = 16 if n == 16 else 4
    return c, M, lim


def full_screen(c, M, cw, chh, font, amap, n):
    """(the Tandy 1000's own 225-line text: 80 x 25 in 8 x 9 cells fills the
    CoCo 3's 640 x 225 exactly) the terminal with TIGER's bars hidden"""
    T = screen()
    T.insert(0, [])
    T = T[:24] + [[("  ", 7, 0), ("ALT-Z: TIGER's menus  ·  ALT-X: hang up", 8, 0)]]
    for r, runs in enumerate(T[:25]):
        col = 0
        y0 = r * chh
        for text, fg, bg in runs:
            for ch in text:
                if col >= 80: break
                x0 = col * cw
                c.fill(x0, y0, x0 + cw - 1, y0 + chh - 1, amap[bg])
                for gx, gy in glyph(ch, cw, chh, font, False):
                    c.px(x0 + gx, y0 + gy, amap[fg])
                col += 1
        c.fill(col * cw, y0, M.W - 1, y0 + chh - 1, "K")
    return c, M, (16 if n == 16 else 4)


def sheet():
    """the Tandy 1000's 256 characters, 8 x 8 and 8 x 9"""
    W, H = 16 * 9 * 2 + 24, 16 * 10 + 4
    im = L.Cv(W, H, 1, bg="K")
    for k, (font, h) in enumerate(((T8, 8), (T9, 9))):
        ox = 4 + k * (16 * 9 + 16)
        for i in range(256):
            x0, y0 = ox + (i % 16) * 9, 2 + (i // 16) * (h + 1)
            for y, r in enumerate(font[i]):
                for x, b in enumerate(r):
                    if b == "#": im.px(x0 + x, y0 + y, "W")
    return im


if __name__ == "__main__":
    print("sheet", sheet().save("tandy1k-cp437.png", 3, 3, 4))
    c, M, lim = terminal(640, full=True)
    print("full", c.save("coco3-640x225-terminal-full.png", 2, 4, lim))
    for w, sx, sy in ((320, 3, 3), (640, 2, 4)):
        c, M, lim = terminal(w)
        print(w, c.save("coco3-%dx225-terminal.png" % w, sx, sy, lim))
