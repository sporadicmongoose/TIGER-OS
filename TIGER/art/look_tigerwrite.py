#!/usr/bin/env python3
"""TigerWRITE in the Word for Windows 1.1 manner (2026-12-19): one layout
described as rules, drawn at 256 x 192 (Color Computer 2) and 640 x 225
(Color Computer 3) from the same code. Mock-ups, not shipped.

The rules (heights in rows, from the theme where it has them):
  menu bar 13 | ribbon 13 (can be hidden) | ruler 14 | text | horizontal
  scroll bar 8 (only when the page's line is wider than the window) |
  status bar 10.  Vertical scroll bar 8 dots at the right.
  The ruler is in inches at 80 dots an inch (geoWrite's), so a 6-inch line
  is 480 dots: wider than 256 (a horizontal scroll bar), narrower than 640
  (the whole line on screen, no horizontal bar).
  On the 640 screen the dots are half as wide: icons, buttons' padding and
  rules' widths are doubled (x2), text keeps the font's own dots.

    look_tigerwrite.py [OUTDIR]     writes docs/look/tiger-tw-*.png
"""
import os
import sys

ARTDIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ARTDIR)
import look_mock as LM                 # noqa: E402
import look_v3 as V                    # noqa: E402
from look_users import *               # noqa: E402,F401,F403

MENUS = ["file", "edit", "view", "insert", "format", "utilities", "help"]
DPI = 80
ROW = {"menu": 13, "ribbon": 13, "ruler": 14, "hscroll": 8, "status": 10}
LINE = 10                              # a text line in the system font

TEXT = ["Dear Sam,", "",
        "Thank you for the parrot picture. It looks",
        "wonderful on the Color Computer, even in",
        "black and white. I have put it on the desk",
        "as the wallpaper, and Tora keeps looking at",
        "it as if it might fly away.", "",
        "The new TigerWRITE is coming along. It looks",
        "like the word processors we used years ago:",
        "a ribbon, a ruler and plenty of room for the",
        "words. Write back soon and tell me what you",
        "think of it.", "", "Alex"]


def screen(w, h):
    """set the drawing modules' screen size"""
    for m in (LM, V):
        m.W, m.H = w, h
    return C(w, h)


def glyph_b(c, x, y, k, on, s):
    """the ribbon's style and alignment buttons: an 11 x 10 box (x2 wide on the 640 screen)"""
    w = 11 * s
    c.rr(x, y, x + w, y + 10, 2, fill=1 if on else 0, line=1)
    ink = 0 if on else 1
    if k in "BIU":
        c.text(x + (w - c.tw(k, bold=(k == "B"))) // 2, y + 8, k, v=ink, bold=(k == "B"))
        if k == "U": c.h(x + 3 * s, x + w - 3 * s, y + 9 - 1, ink)
    else:                                                    # alignment: four lines
        for i, ln in enumerate((7, 5, 7, 4)):
            ln *= s
            full = 7 * s
            x0 = {"L": x + 2 * s, "C": x + 2 * s + (full - ln) // 2, "R": x + 2 * s + full - ln,
                  "J": x + 2 * s}[k]
            c.h(x0, x0 + (full if k == "J" else ln), y + 2 + i * 2, ink)
    return x + w + 2 * s


def ribbon(c, y, w, s):
    c.fill(0, y, w - 1, y + 12, 0)
    x = 3
    popup(c, x, y + 10, x + (64 if s == 1 else 120), "Roma")       # the font
    x += (66 if s == 1 else 124)
    popup(c, x, y + 10, x + (22 if s == 1 else 40), "12")          # the size
    x += (26 if s == 1 else 46)
    for k, on in (("B", True), ("I", False), ("U", False)):
        x = glyph_b(c, x, y + 1, k, on, s)
    x += 4 * s
    for k, on in (("L", True), ("C", False), ("R", False), ("J", False)):
        x = glyph_b(c, x, y + 1, k, on, s)
    if s > 1:                                                     # room on the 640 screen
        x += 8
        c.text(x, y + 9, "Spacing", f=F4); x += c.tw("Spacing", F4) + 4
        for k, on in (("1", True), ("1.5", False), ("2", False)):
            ww = c.tw(k) + 10
            c.rr(x, y + 1, x + ww, y + 11, 2, fill=1 if on else 0, line=1)
            c.text(x + 5, y + 9, k, v=0 if on else 1); x += ww + 2
    c.h(0, w - 1, y + 12)


def ruler(c, y, w, scroll, s, left_dot):
    """inches at 80 dots; left_dot is the page dot at the window's left (scrolled)"""
    c.fill(0, y, w - 1, y + 13, 0)
    x_of = lambda d: d - left_dot + 4
    for d in range(0, 8 * DPI + 1, DPI // 8):
        x = x_of(d)
        if not (0 <= x < w - (10 if scroll else 0)): continue
        tall = 4 if d % DPI == 0 else 2 if d % (DPI // 2) == 0 else 1
        c.v(x, y + 13 - tall, y + 12)
        if d % DPI == 0 and d:
            c.text(x + 2, y + 7, str(d // DPI), f=F4)
    c.h(0, w - 1, y + 13)
    def mark(d, up):                                       # margin and indent marks: small triangles
        x = x_of(d)
        if not (0 <= x < w - 10): return
        for k in range(3):
            yy = (y + 1 + k) if up else (y + 11 - k)
            c.h(x - k, x + k, yy)
    mark(DPI // 2, False); mark(DPI // 2 + DPI // 4, True)     # left margin, first-line indent
    mark(6 * DPI + DPI // 2, False)                            # right margin
    for d in (2 * DPI + DPI // 4, 3 * DPI + 3 * DPI // 4):                    # two tab stops: an L
        x = x_of(d)
        if 0 <= x < w - 10:
            c.v(x, y + 2, y + 6); c.h(x, x + 3, y + 6)


def hscroll(c, x0, x1, y, t0, t1):
    c.fill(x0, y, x1, y + 7, 0)
    c.h(x0, x1, y)
    c.v(x0 + 8, y, y + 7); c.v(x1 - 8, y, y + 7)
    for k in range(3):                                    # the arrows
        c.v(x0 + 3 + k, y + 3 - k, y + 3 + k + 1)
        c.v(x1 - 3 - k, y + 3 - k, y + 3 + k + 1)
    c.fill(x0 + 10, y + 2, x1 - 10, y + 6, QTR)
    c.rr(t0, y + 1, t1, y + 6, 2, fill=1, line=1)


def tigerwrite(w, h, ribbon_on=True):
    c = screen(w, h)
    s = 1 if w <= 320 else 2
    menubar(c, MENUS, "Sat 3:42")
    y = ROW["menu"]
    if ribbon_on:
        ribbon(c, y, w, s); y += ROW["ribbon"]
    page_w = 6 * DPI + DPI                                # the line plus the margins shown
    scroll = page_w > w - 12
    left = DPI // 4 if scroll else 0
    ruler(c, y, w, scroll, s, left)
    y += ROW["ruler"]
    foot = h - ROW["status"] - (ROW["hscroll"] if scroll else 0)
    text_top, text_bot = y, foot - 1
    c.fill(0, text_top, w - 1, text_bot, 0)
    tx = DPI // 2 + 4 - left
    lines = (text_bot - text_top - 2) // LINE
    # the line is 6 inches; on a screen narrower than that, View > "Wrap to
    # window" (on by default there) wraps the text to the window instead
    wrap_w = min(6 * DPI, w - 12 - tx)
    paras, cur = [], []
    for t in TEXT:
        if t: cur.append(t)
        else:
            if cur: paras.append(" ".join(cur)); cur = []
            paras.append("")
    if cur: paras.append(" ".join(cur))
    body = []
    for p_ in paras:
        if not p_: body.append(""); continue
        ln = ""
        for wd in p_.split():
            tryl = (ln + " " + wd).strip()
            if c.tw(tryl) > wrap_w - (DPI // 4 if not body or body[-1] == "" else 0) and ln:
                body.append(ln); ln = wd
            else: ln = tryl
        body.append(ln)
    for i, t in enumerate(body[:lines]):
        c.text(tx + (DPI // 4 if i == 2 or (i > 0 and body[i - 1] == '' and i < len(body) - 1 and i > 2) else 0), text_top + 9 + i * LINE, t)
    if lines > len(TEXT): lines_shown = len(TEXT)
    c.v(tx + c.tw(TEXT[0]) + 1, text_top + 2, text_top + 10)     # the caret
    if scroll:
        c.fill(w - 8, text_top, w - 1, text_bot, 0)
    vscroll(c, w - 9, text_top, text_bot, text_top + 10, text_top + 30)
    if scroll:                       # the ruler and pictures still scroll sideways
        hscroll(c, 0, w - 10, foot, 14, 60)
    # the status bar
    sy = h - ROW["status"]
    c.fill(0, sy, w - 1, h - 1, 1)
    c.text(4, h - 2, "Page 1   Line 3   Col 12", v=0)
    name = "Letter to Sam"
    c.text(w - c.tw(name) - 5, h - 2, name, v=0)
    return c, lines


# --- the dialog boxes, sized for 256 dots (more room on the 640 screen) --------------

def radio(c, x, y, t, on):
    c.rr(x, y - 7, x + 8, y + 1, 4, fill=0, line=1)
    if on: c.rr(x + 2, y - 5, x + 6, y - 1, 2, fill=1, line=1)
    return c.text(x + 12, y, t) + 8


def dlg_base(title, w=256, h=192):
    base, _ = tigerwrite(w, h)
    return base


def character():
    c = dlg_base("Character")
    x0, y0, x1, y1 = 20, 24, 235, 168
    box(c, x0, y0, x1, y1, "Character")
    y = y0 + 26
    c.text(x0 + 8, y, "Font"); popup(c, x0 + 40, y, x0 + 130, "Roma")
    c.text(x0 + 138, y, "Size"); popup(c, x0 + 164, y, x1 - 8, "12")
    y += 16
    c.text(x0 + 8, y, "Style", bold=True); y += 13
    for i, (t, on) in enumerate((("Bold", True), ("Italic", False), ("Outline", False), ("Underline", False))):
        checkbox(c, x0 + 12 + (i % 2) * 96, y + (i // 2) * 12, t, on)
    y += 30
    c.text(x0 + 8, y, "Position", bold=True); y += 13
    xx = x0 + 12
    for t, on in (("Normal", True), ("Super", False), ("Sub", False)):
        xx = radio(c, xx, y, t, on)
    y += 10
    c.rr(x0 + 8, y, x1 - 8, y + 18, 2, fill=0, line=1)
    c.text(x0 + 14, y + 13, "Sample: Roma 12", bold=True)
    button(c, x1 - 98, y1 - 15, 44, "Cancel")
    button(c, x1 - 50, y1 - 15, 44, "OK", default=True)
    return c


def paragraph():
    c = dlg_base("Paragraph")
    x0, y0, x1, y1 = 20, 30, 235, 164
    box(c, x0, y0, x1, y1, "Paragraph")
    y = y0 + 26
    c.text(x0 + 8, y, "Alignment", bold=True); y += 13
    xx = x0 + 12
    for t, on in (("Left", True), ("Centre", False), ("Right", False), ("Justify", False)):
        xx = radio(c, xx, y, t, on) - 2
    y += 16
    c.text(x0 + 8, y, "Indent", bold=True); y += 13
    c.text(x0 + 12, y, "Left"); field(c, x0 + 40, y, x0 + 74, "0.5\"")
    c.text(x0 + 84, y, "First"); field(c, x0 + 112, y, x0 + 146, "0.25\"")
    c.text(x0 + 154, y, "Right"); field(c, x0 + 182, y, x1 - 8, "0\"")
    y += 18
    c.text(x0 + 8, y, "Line spacing", bold=True); y += 13
    xx = x0 + 12
    for t, on in (("Single", True), ("1.5", False), ("Double", False)):
        xx = radio(c, xx, y, t, on)
    button(c, x0 + 8, y1 - 15, 44, "Tabs...")
    button(c, x1 - 98, y1 - 15, 44, "Cancel")
    button(c, x1 - 50, y1 - 15, 44, "OK", default=True)
    return c


def page_setup():
    c = dlg_base("Page Setup")
    x0, y0, x1, y1 = 20, 22, 235, 172
    box(c, x0, y0, x1, y1, "Page Setup")
    y = y0 + 26
    c.text(x0 + 8, y, "Margins", bold=True); y += 14
    for i, (t, v) in enumerate((("Top", "1\""), ("Bottom", "1\""), ("Left", "1\""), ("Right", "1\""))):
        xx = x0 + 12 + (i % 2) * 100
        yy = y + (i // 2) * 15
        c.text(xx, yy, t); field(c, xx + 44, yy, xx + 84, v)
    y += 34
    c.text(x0 + 8, y, "Header and footer", bold=True); y += 14
    checkbox(c, x0 + 12, y, "Header", True); checkbox(c, x0 + 108, y, "Footer", True); y += 13
    checkbox(c, x0 + 12, y, "Not on the first page", True); y += 17
    c.text(x0 + 8, y, "First page number"); field(c, x0 + 120, y, x0 + 150, "1")
    button(c, x1 - 98, y1 - 15, 44, "Cancel")
    button(c, x1 - 50, y1 - 15, 44, "OK", default=True)
    return c


if __name__ == "__main__":
    out = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ARTDIR, "..", "docs", "look"))
    for (w, h, tag) in ((256, 192, "256"), (640, 225, "640")):
        for on in (True, False):
            c, n = tigerwrite(w, h, on)
            c.save(os.path.join(out, "tiger-tw-%s-%s.png" % (tag, "ribbon" if on else "noribbon")))
            print("%dx%d ribbon %s: %d text lines" % (w, h, "shown" if on else "hidden", n))
    screen(256, 192)
    character().save(os.path.join(out, "tiger-tw-character.png"))
    paragraph().save(os.path.join(out, "tiger-tw-paragraph.png"))
    page_setup().save(os.path.join(out, "tiger-tw-pagesetup.png"))
    print("ok")
