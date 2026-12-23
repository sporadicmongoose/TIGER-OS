#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkroundbox.py - TIGER's own TigerDraw scripts (0.525 RoundBox's shape;
0.713 TigerDraw, docs/tigerdraw.md; 0.714 the one-pass box). As the theme
carries them (tools/mktheme.py) and as the Kernal's own, square ones
(apps/tdkernal.inc, written when run). A rectangle is x0, y0, x1, y1; each
coordinate a byte: bit 7 = from the box's right (x) or bottom (y) edge,
else its left or top; bits 0-6 a signed offset."""
L, T, R, B = 0, 0, 1, 1


def c(base, off):
    return (base << 7) | (off & 0x7F)


# TigerDraw (0.713; docs/tigerdraw.md, include/theme.inc): the commands
NEWPATTERN, TD_RECTS, TD_FRAME, TD_GREY, TD_IF, TD_CALL = 5, 11, 12, 13, 14, 15
TD_INVERT, TD_BITMAP, TD_BOX = 16, 17, 18                    # (0.714)
PILL = 0xFF                                                 # radius: half the height
TDS_BOX, TDS_GREY, TDS_FOCUS = 0, 1, 2
TD_LINE, TD_PSET, TD_POLY, TD_CIRCLE, TD_TRI, TD_TEXT = 19, 20, 21, 22, 23, 24   # (2026-12-20)
TD_P0, TD_P1 = 0x40, 0x41                                  # a coordinate: Pn from the edge
TDS_TITLE, TDS_BUTTON, TDS_CHECK, TDS_VSCROLL = 3, 4, 5, 6
TDS_HSCROLL, TDS_SLIDER, TDS_TAB, TDS_GRIP, TDS_POPUP = 7, 8, 9, 10, 11       # (2026-12-22)
TD_PARAM, TD_PADD = 26, 27


def p(base, n):
    """a coordinate: parameter Pn in from the left/top (L, T) or the right/bottom (R, B)"""
    return (base << 7) | (TD_P0 + n)


def rects(rs):
    return bytes([TD_RECTS, len(rs)]) + b"".join(bytes(r) for r in rs)


def box_script(radius=3):
    """(0.714) a box in one pass (TD_BOX): white inside, the frame black, its
    corners of that radius; flag 1: the shadow first, the same shape one down
    and right, filled black"""
    sh = bytes([TD_BOX, c(L, 1), c(T, 1), c(R, 1), c(B, 1), radius, 1, 0])
    return (bytes([TD_IF, 1, len(sh)]) + sh
            + bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), radius, 0, 0xFF, 0]))


def grey_script(masks=(0x55, 0xAA)):
    """a dimmed menu item: grey inside the item's row, clear of the menu's
    frame; masks: the dots made white on even and on odd rows (0.714)"""
    return bytes([TD_GREY, c(L, 1), c(T, 1), c(R, -1), c(B, -1), masks[0], masks[1], 0])


def focus_script(line=0xAA):
    """the focus: a dotted frame 2 pixels round the control"""
    return bytes([TD_FRAME, c(L, -2), c(T, -2), c(R, 2), c(B, 2), line, 0])


def stripe_rows(w_bytes=3, h=9):
    """the title bar's tiger stripes in black and white, as the Look Book
    draws them (art/look_mock.py stripes): white stripes on the black bar,
    slanting down to the right one dot a row, every 6 dots, 2 and 3 dots
    wide in turn. Drawn over the area inverted to white, so a set bit
    (black) is everything that is not a stripe."""
    out = b""
    for y in range(h):
        for bx in range(w_bytes):
            v = 0
            for i in range(8):
                if (bx * 8 + i - y) % 12 not in (0, 1, 6, 7, 8):
                    v |= 0x80 >> i
            out += bytes([v])
    return out


def title_script():
    """(2026-12-12; the window buttons 2026-12-22) script 3, the title bar.
    Its box is the bar itself (11 rows), filled black. At its right end,
    TIGER's window buttons: small white rounded boxes (the Look Book's old
    close box), 9 x 9 and 2 dots apart, each with a black glyph: close (an
    X) always; with flags, minimize (a bar along the bottom, flag 1) and
    maximize (a little window, its title bar filled, flag 2) or restore (a
    little window in front of another, flag 4, in maximize's place when the
    window is full). The Look Book's tiger stripes sit left of the buttons;
    the title starts at the bar's left (TH_TITLEL 4)."""
    s = bytes([NEWPATTERN, 1]) + rects([(c(L, 0), c(T, 0), c(R, 0), c(B, 0))])

    def box(x0, x1):
        return bytes([TD_BOX, c(R, x0), c(T, 1), c(R, x1), c(T, 9), 2, 0, 0])

    def ln(x0, y0, x1, y1):
        return bytes([TD_LINE, c(R, x0), c(T, y0), c(R, x1), c(T, y1), 1])
    s += box(-10, -2) + ln(-8, 3, -4, 7) + ln(-8, 7, -4, 3)                   # close: X
    s += bytes([TD_PARAM, 0, 36, TD_PARAM, 1, 13])                            # the stripes'
    two = bytes([TD_PARAM, 0, 58, TD_PARAM, 1, 35]) + box(-32, -24) + box(-21, -13)
    s += bytes([TD_IF, 7, len(two)]) + two                                    #   place
    mn = ln(-30, 7, -26, 7) + ln(-30, 6, -26, 6)                              # minimize: a bar
    mx = (bytes([TD_BOX, c(R, -19), c(T, 3), c(R, -15), c(T, 7), 0, 0, 0xFF])  # maximize: a
          + ln(-19, 4, -15, 4))                                               #   window
    rs = (bytes([TD_BOX, c(R, -19), c(T, 5), c(R, -16), c(T, 7), 0, 0, 0xFF])  # restore: one
          + ln(-18, 3, -15, 3) + ln(-15, 3, -15, 5))                          #   before another
    for flag, part in ((1, mn), (2, mx), (4, rs)):
        s += bytes([TD_IF, flag, len(part)]) + part
    s += bytes([TD_INVERT, p(R, 0), c(T, 1), p(R, 1), c(T, 9)])               # stripes' ground
    s += bytes([TD_BITMAP, p(R, 0), c(T, 1), 3, 9]) + stripe_rows()
    return s + b"\0"


def button_script(radius=3):
    """(2026-12-21) script 4, a push button. Its box is the button (11 rows;
    the caller sizes it, TD_MEASURE helps). Flag 1: the default button,
    filled black (its label then drawn white). The label is the caller's."""
    s = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), radius, 0, 0xFF])
    on = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), radius, 1, 0xFF])
    return s + bytes([TD_IF, 1, len(on)]) + on + b"\0"


TICK = ["......#", ".....##", "#...##.", "##.##..", ".###...", "..#...."]


def check_script():
    """(2026-12-21) script 5, a check box or a radio button. Its box is the
    9 x 9 control. Flags: 1 a check box (rounded square), 2 a radio button
    (circle), 4 checked (a 2-dot tick), 8 chosen (a round 5-dot dot). A caller
    sets 1 or 2, and 4 or 8 when on."""
    sq = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 1, 0, 0xFF])
    ci = bytes([TD_CIRCLE, c(L, 0), c(T, 0), 9, 0, 0xFF])
    rows = bytes(int(r.replace(".", "0").replace("#", "1").ljust(8, "0"), 2) for r in TICK)
    tk = bytes([TD_BITMAP, c(L, 1), c(T, 2), 1, len(TICK)]) + rows
    dot = bytes([TD_BITMAP, c(L, 2), c(T, 2), 1, 5, 0x70, 0xF8, 0xF8, 0xF8, 0x70])
    s = b""
    for flag, part in ((1, sq), (2, ci), (4, tk), (8, dot)):
        s += bytes([TD_IF, flag, len(part)]) + part
    return s + b"\0"


def vscroll_script():
    """(2026-12-21) script 6, a vertical scroll bar. Its box is the bar, 8
    wide. Arrow buttons 8 high at each end; the thumb from P0 rows below the
    bar's top to P1 rows above its bottom (the caller works both out from
    the list's length and place)."""
    s = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0, 0, 0xFF])
    s += bytes([TD_LINE, c(L, 0), c(T, 7), c(R, 0), c(T, 7), 1])
    s += bytes([TD_LINE, c(L, 0), c(B, -7), c(R, 0), c(B, -7), 1])
    s += bytes([TD_TRI, c(L, 2), c(T, 2), 3, 0, 0xFF])
    s += bytes([TD_TRI, c(L, 2), c(B, -5), 3, 1, 0xFF])
    s += bytes([TD_BOX, c(L, 1), p(T, 0), c(R, -1), p(B, 1), 2, 1, 0xFF])
    return s + b"\0"


def hscroll_script():
    """(2026-12-22) script 7, a horizontal scroll bar. Its box is the bar, 8
    high. Arrow buttons 8 wide at each end; the thumb from P0 columns right
    of the bar's left to P1 columns left of its right."""
    s = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), 0, 0, 0xFF])
    s += bytes([TD_LINE, c(L, 7), c(T, 0), c(L, 7), c(B, 0), 1])
    s += bytes([TD_LINE, c(R, -7), c(T, 0), c(R, -7), c(B, 0), 1])
    s += bytes([TD_TRI, c(L, 2), c(T, 1), 3, 2, 0xFF])
    s += bytes([TD_TRI, c(R, -5), c(T, 1), 3, 3, 0xFF])
    s += bytes([TD_BOX, p(L, 0), c(T, 1), p(R, 1), c(B, -1), 2, 1, 0xFF])
    return s + b"\0"


def slider_script():
    """(2026-12-22) script 8, a slider. Its box is the slider, 12 rows. A
    track 4 rows high across the middle, filled black up to the knob; the
    knob, 9 wide, with its left P0 columns from the box's left."""
    s = bytes([TD_BOX, c(L, 0), c(T, 4), c(R, 0), c(T, 7), 1, 0, 0xFF])           # the track
    s += bytes([TD_BOX, c(L, 0), c(T, 4), p(L, 0), c(T, 7), 1, 1, 0xFF])          # filled to the knob
    s += bytes([TD_PARAM, 1, 8, TD_PADD, 1, 0, TD_PARAM, 2, 4, TD_PADD, 2, 0])    # P1 = P0+8, P2 = P0+4
    s += bytes([TD_BOX, p(L, 0), c(T, 0), p(L, 1), c(B, 0), 3, 0, 0xFF])          # the knob
    s += bytes([TD_LINE, p(L, 2), c(T, 3), p(L, 2), c(B, -3), 1])                 # its grip line
    return s + b"\0"


def tab_script():
    """(2026-12-22) script 9, a tab: a pill. Flag 1: the chosen tab, filled
    black (its label then drawn white). The label is the caller's."""
    s = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), PILL, 0, 0xFF])
    on = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), PILL, 1, 0xFF])
    return s + bytes([TD_IF, 1, len(on)]) + on + b"\0"


def grip_script():
    """(2026-12-22) script 10, the resize grip: three diagonal lines in the
    bottom right of its box (8 x 8, the window's corner)."""
    s = b""
    for n in (2, 5, 8):
        s += bytes([TD_LINE, c(R, -1), c(B, -n), c(R, -n), c(B, -1), 1])
    return s + b"\0"


def popup_script(radius=3):
    """(2026-12-22) script 11, a pop-up: a text field's rounded box with a
    filled triangle pointing down at its right. Its box is the pop-up, 13
    rows; the caller draws the chosen item's text."""
    s = bytes([TD_BOX, c(L, 0), c(T, 0), c(R, 0), c(B, 0), radius, 0, 0xFF])
    s += bytes([TD_TRI, c(R, -9), c(T, 5), 3, 1, 0xFF])
    return s + b"\0"


def scripts(focus_line=0xAA, grey=(0x55, 0xAA), radius=3):
    """TIGER's own scripts, as the theme carries them: box, grey, focus,
    title bar (3: drawn once the UI Library calls it), and the controls
    (4 button, 5 check box / radio button, 6 and 7 the scroll bars, 8 slider,
    9 tab, 10 resize grip, 11 pop-up)"""
    return [box_script(radius), grey_script(grey), focus_script(focus_line), title_script(),
            button_script(radius), check_script(), vscroll_script(), hscroll_script(),
            slider_script(), tab_script(), grip_script(), popup_script(radius)]


# the Kernal's own (0.713), for when no theme is loaded (before Start-up):
# square corners (radius 0)


def kernal_inc():
    ss = [box_script(0), grey_script(), focus_script(), b"\0"]
    out = ("; generated by tools/mkroundbox.py (0.713; docs/tigerdraw.md): the Kernal's own\n"
           "; TigerDraw scripts (box, grey, focus, none), used until the theme is loaded\n"
           "td_kt           fcb     ")
    offs, o = [], 4
    for x in ss:
        offs.append(o)
        o += len(x)
    out += ",".join("%d" % v for v in offs) + "\n"
    for x in ss:
        out += "                fcb     " + ",".join("$%02X" % v for v in x) + "\n"
    return out


if __name__ == "__main__":
    open("apps/tdkernal.inc", "w").write(kernal_inc())
