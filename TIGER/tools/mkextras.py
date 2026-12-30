#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkextras.py - the theme's second record, the extras (include/theme.inc,
docs/themes.md): TigerDraw's scripts 12-31 (menus, the task bar, the tray,
bubbles, markers, outlines), the fonts by use, the colors and the shared
pictures. Start-up reads it from "Theme Extras" in System, behind the theme
in use (tools/mktheme.py's record keeps scripts 0-11), on machines with
extended RAM; the layout is theme.inc's XT_*.

State bits (TDF_CALLER, $1F), the same for every script:
  $01, $02, $04  the element's own (chosen, default, grouped, a mark's kind...)
  $08            pressed, or drawn on a highlight (marks then drawn white)
  $10            inactive (a window not in front)

Usage: mkextras.py [OUT.bin]   (prints a summary; writes the record if OUT given)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "art"))
from mkroundbox import (c, L, T, R, B, PILL, TD_BOX, TD_IF, TD_CALL, TD_INVERT,   # noqa: E402
                        TD_BITMAP, TD_LINE, TD_POLY, TD_CIRCLE, TD_TRI, TD_FRAME)
from mkguiassets import pack                                                     # noqa: E402
from gui_assets import ASSETS, EMBLEM                                                    # noqa: E402

XT_VER, XT_SIZE, XT_FONTS, XT_PAL16, XT_PAL4, XT_ROLES, XT_SCR, XT_DATA = 0, 1, 3, 11, 13, 15, 24, 64
XT_NAST, XT_ASSETS, XT_MIX4 = 17, 18, 20
TD_ASSET = 29
XT_LIMIT = 1024

# the proposed numbering of scripts 12-31
TDS_MENUBAR, TDS_MENULINE, TDS_DROP, TDS_MENUHI, TDS_MARK, TDS_CONTEXT = 12, 13, 14, 15, 16, 17
TDS_TASKBAR, TDS_START, TDS_TASKBTN, TDS_TRAY, TDS_CLOCK, TDS_PANEL = 18, 19, 20, 21, 22, 23
TDS_BUBBLE, TDS_MARKER, TDS_BAND, TDS_OUTLINE, TDS_CELL = 24, 25, 26, 27, 28
NAMES = {TDS_MENUBAR: "menu bar (GEOS style)", TDS_MENULINE: "a window's menu line",
         TDS_DROP: "a drop-down menu's box", TDS_MENUHI: "a highlighted menu item",
         TDS_MARK: "a menu mark (1 tick, 2 radio, 4 arrow)", TDS_CONTEXT: "a context menu's box",
         TDS_TASKBAR: "the task bar", TDS_START: "the start button (8 pressed)",
         TDS_TASKBTN: "a program button (1 active, 2 grouped, 4 attention)", TDS_TRAY: "the tray",
         TDS_CLOCK: "the clock", TDS_PANEL: "a tray pop-up panel (1 stays open)",
         TDS_BUBBLE: "a message bubble", TDS_MARKER: "an icon's marker (1 chosen)",
         TDS_BAND: "the selection band", TDS_OUTLINE: "a drag outline (1 a window)",
         TDS_CELL: "a calendar day or list cell (1 today/chosen)"}

ROLES = ("desk", "title", "accent", "selection", "paper", "text", "shadow")
# the colors by number, EGA's 16 with orange as 6: for RGB, then for composite
PAL16 = [0x00, 0x08, 0x10, 0x18, 0x20, 0x28, 0x26, 0x38, 0x07, 0x0F, 0x17, 0x1F, 0x27, 0x2F, 0x37, 0x3F,
         0x00, 0x0B, 0x1F, 0x1D, 0x06, 0x08, 0x15, 0x20, 0x10, 0x1B, 0x2F, 0x2C, 0x16, 0x28, 0x33, 0x30]
PAL4 = [0x00, 0x18, 0x3F, 0x26, 0x00, 0x1D, 0x30, 0x15]  # the inks: black, cyan, white, orange
# a color on a 4-color screen: ink digits, 2 bits each: top left, bottom right, top right, bottom left
MIX4 = "0000 0001 0011 1111 0003 1133 3333 1123 0013 1113 1112 1222 1333 2233 1122 2222"
ROLES16 = [3, 0, 6, 6, 15, 0, 8]                          # colors by number
ROLES4 = ROLES16
FONTS = [(0, 9), (0, 9), (0, 9), (1, 6)]                  # 0: the system font, 1: the small font


def bitmap(x, y, rows):
    data = bytes(int(r.replace(".", "0").replace("#", "1").ljust(8 * ((len(r) + 7) // 8), "0")[i:i + 8], 2)
                 for r in rows for i in range(0, len(r), 8))
    return bytes([TD_BITMAP, x, y, (len(rows[0]) + 7) // 8, len(rows)]) + data


def iff(mask, part):
    return bytes([TD_IF, mask, len(part)]) + part


def menubar():
    """12: the GEOS-style menu bar: white, a line under it"""
    return (bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0, 0, 0])
            + bytes([TD_LINE, c(L, 0), c(B, 0), c(R, 0), c(B, 0), 1]) + b"\0")


def drop():
    """14: a drop-down menu's box: rounded (2), its shadow two down and right"""
    return (bytes([TD_BOX, c(L, 2), c(T, 2), c(R, 2), c(B, 2), 2, 1, 0])
            + bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 2, 0, 0xFF]) + b"\0")


def menuhi():
    """15: a highlighted item: a black bar inside the item's row (corner 1)"""
    return bytes([TD_BOX, c(L, 1), c(T, 0), c(R, -1), c(B, 0), 1, 1, 0]) + b"\0"


def mark_parts(ink):
    tick = (bytes([TD_POLY, 3, ink, c(L, 1), c(T, 4), c(L, 3), c(T, 6), c(L, 7), c(T, 2)])
            + bytes([TD_POLY, 3, ink, c(L, 1), c(T, 5), c(L, 3), c(T, 7), c(L, 7), c(T, 3)]))
    radio = bytes([TD_CIRCLE, c(L, 2), c(T, 2), 5, ink, 0])
    arrow = (bytes([TD_LINE, c(L, 1), c(T, 4), c(L, 5), c(T, 4), ink])
             + bytes([TD_TRI, c(L, 5), c(T, 2), 3, 3, 0xFF if ink else 0]))
    return iff(1, tick) + iff(2, radio) + iff(4, arrow)


def mark():
    """16: a menu mark in its 9 x 9 box: 1 a tick, 2 the radio dot, 4 the
    sub-menu arrow. Drawn black; on a highlight (8) drawn again in white"""
    white = mark_parts(0)
    return mark_parts(1) + iff(8, white) + b"\0"


def taskbar():
    """18: the task bar: white, a line along its top"""
    return (bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0, 0, 0])
            + bytes([TD_LINE, c(L, 0), c(T, 0), c(R, 0), c(T, 0), 1]) + b"\0")


def start():
    """19: the start button, TIGER's circular tiger print (its 8 x 8 box).
    Pressed (8): the inside inverted, so the stripes go white on black"""
    inv = b""
    for j, r in enumerate(EMBLEM[1:-1], 1):
        a, b_ = r.index("#") + 1, r.rindex("#") - 1
        inv += bytes([TD_INVERT, c(L, a), c(T, j), c(L, b_), c(T, j)])
    return bytes([TD_ASSET, list(ASSETS).index("emblem"), c(L, 0), c(T, 0), 0xFF]) + iff(8, inv) + b"\0"


def taskbtn():
    """20: a program button: a rounded rectangle (corner 1). 1 active (black,
    the label then white), 2 grouped (a small triangle at the right), 4
    attention (a dotted frame round it). The caller keeps its label clear of
    the triangle's 8 dots"""
    off = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 1, 0, 0xFF])
    on = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 1, 1, 0xFF])
    grp_b = bytes([TD_TRI, c(R, -8), c(T, 3), 3, 1, 0xFF])
    grp_w = bytes([TD_TRI, c(R, -8), c(T, 3), 3, 1, 0])
    attn = bytes([TD_FRAME, c(L, -1), c(T, -1), c(R, 1), c(B, 1), 0xAA])
    return (off + iff(1, on) + iff(2, grp_b) + iff(1, iff(2, grp_w)) + iff(4, attn) + b"\0")


def tray():
    """21: the tray: a short line at its left"""
    return bytes([TD_LINE, c(L, 0), c(T, 2), c(L, 0), c(B, -2), 1]) + b"\0"


def panel():
    """23: a tray pop-up panel: the drop-down's box; 1 (stays open): a round
    close button at its top right"""
    close = (bytes([TD_CIRCLE, c(R, -11), c(T, 2), 9, 0, 0xFF])
             + bytes([TD_LINE, c(R, -9), c(T, 4), c(R, -5), c(T, 8), 1])
             + bytes([TD_LINE, c(R, -9), c(T, 8), c(R, -5), c(T, 4), 1]))
    return bytes([TD_CALL, TDS_DROP]) + iff(1, close) + b"\0"


def bubble():
    """24: a message bubble: a rounded box (3) with a shadow, and a point
    under its right end toward the tray"""
    return (bytes([TD_BOX, c(L, 2), c(T, 2), c(R, 2), c(B, 2), 3, 1, 0])
            + bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 3, 0, 0xFF])
            + bytes([TD_TRI, c(R, -14), c(B, 1), 4, 1, 0xFF]) + b"\0")


def marker():
    """25: an icon's marker (9 x 9): a white rounded square with a plus;
    chosen (1): black with a white tick"""
    off = (bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 1, 0, 0xFF])
           + bytes([TD_LINE, c(L, 4), c(T, 2), c(L, 4), c(T, 6), 1])
           + bytes([TD_LINE, c(L, 2), c(T, 4), c(L, 6), c(T, 4), 1]))
    on = (bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 1, 1, 0xFF])
          + bytes([TD_POLY, 3, 0, c(L, 1), c(T, 4), c(L, 3), c(T, 6), c(L, 7), c(T, 2)])
          + bytes([TD_POLY, 3, 0, c(L, 1), c(T, 5), c(L, 3), c(T, 7), c(L, 7), c(T, 3)]))
    return off + iff(1, on) + b"\0"


def band():
    """26: the selection band: a dotted frame"""
    return bytes([TD_FRAME, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0xAA]) + b"\0"


def outline():
    """27: a drag outline: dotted; 1 (a window): a second frame inside it"""
    inner = bytes([TD_FRAME, c(L, 1), c(T, 1), c(R, -1), c(B, -1), 0x55])
    return bytes([TD_FRAME, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0xAA]) + iff(1, inner) + b"\0"


def cell():
    """28: a calendar day or list cell; 1 (today, chosen): black, corner 2"""
    return iff(1, bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 2, 1, 0])) + b"\0"


def scripts():
    """scripts 12-31 by number (None: none)"""
    s = {TDS_MENUBAR: menubar(), TDS_MENULINE: bytes([TD_CALL, TDS_MENUBAR, 0]), TDS_DROP: drop(),
         TDS_MENUHI: menuhi(), TDS_MARK: mark(), TDS_CONTEXT: bytes([TD_CALL, TDS_DROP, 0]),
         TDS_TASKBAR: taskbar(), TDS_START: start(), TDS_TASKBTN: taskbtn(), TDS_TRAY: tray(),
         TDS_CLOCK: None, TDS_PANEL: panel(), TDS_BUBBLE: bubble(), TDS_MARKER: marker(),
         TDS_BAND: band(), TDS_OUTLINE: outline(), TDS_CELL: cell()}
    return [s.get(n) for n in range(12, 32)]


def record():
    out = bytearray(XT_DATA)
    out[XT_VER] = 1
    for k, (f, size) in enumerate(FONTS):
        out[XT_FONTS + 2 * k], out[XT_FONTS + 2 * k + 1] = f, size
    def put(at, v):
        out[at], out[at + 1] = v >> 8, v & 255
    put(XT_PAL16, len(out)); out += bytes(PAL16)
    put(XT_PAL4, len(out)); out += bytes(PAL4)
    put(XT_ROLES, len(out)); out += bytes(ROLES16 + ROLES4)
    put(XT_MIX4, len(out)); out += bytes(int(m, 4) for m in MIX4.split())
    out[XT_NAST] = len(ASSETS)
    tab = len(out)
    put(XT_ASSETS, tab); out += bytes(2 * len(ASSETS))
    for k, (rows, _) in enumerate(ASSETS.values()):
        put(tab + 2 * k, len(out)); out += bytes([len(rows[0]), len(rows)] + [b for r in rows for b in pack(r)])
    for k, s in enumerate(scripts()):
        if s:
            put(XT_SCR + 2 * k, len(out)); out += s
    put(XT_SIZE, len(out))
    assert len(out) <= XT_LIMIT, len(out)
    return bytes(out)


if __name__ == "__main__":
    rec = record()
    print("extras record: %d bytes of %d" % (len(rec), XT_LIMIT))
    for k, s in enumerate(scripts()):
        n = 12 + k
        if n in NAMES:
            print("  %2d %-50s %s" % (n, NAMES[n], "%d bytes" % len(s) if s else "none"))
    if len(sys.argv) > 1:
        open(sys.argv[1], "wb").write(rec)
