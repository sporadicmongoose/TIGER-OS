#!/usr/bin/env python3
"""mkroundbox.py - TIGER's own TigerDraw scripts (0.525 RoundBox's shape;
0.713 TigerDraw, docs/tigerdraw.md; 0.714 the one-pass box). As the theme
carries them (tools/mktheme.py) and as the Kernal's own, square ones
(kernal/tdkernal.inc, written when run). A rectangle is x0, y0, x1, y1; each
coordinate a byte: bit 7 = from the box's right (x) or bottom (y) edge,
else its left or top; bits 0-6 a signed offset."""
L, T, R, B = 0, 0, 1, 1


def c(base, off):
    return (base << 7) | (off & 0x7F)


# TigerDraw (0.713; docs/tigerdraw.md, include/theme.inc): the commands
NEWPATTERN, TD_RECTS, TD_FRAME, TD_GREY, TD_IF, TD_CALL = 5, 11, 12, 13, 14, 15
TD_INVERT, TD_BITMAP, TD_BOX = 16, 17, 18                    # (0.714)
TD_PATTERN = 19                 # (proposed, 2026-12-12) 8 bytes: the pattern, inline,
                                #   on the screen's own 8 x 8 grid, as NEWPATTERN's
TDF_BW, TDF_ORA, TDF_ORB = 0x80, 0x40, 0x20                  # (0.730) set by TigerDraw
PILL = 0xFF                                                 # radius: half the height
TDS_BOX, TDS_GREY, TDS_FOCUS = 0, 1, 2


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


def stripe_pattern(lit_col):
    """(2026-12-12) orange stripes for artifact colour: an 8 x 8 pattern on the
    screen's grid, so the phase is right wherever the bar is. They slant as
    the Look Book's do, down to the right, one dot a row on average: a step
    of 2 dots every 2 rows, since 2 dots is one colour cycle and a 1-dot step
    would turn the stripe blue on every other row. Bands 4 dots wide every 8;
    inside a band only the dots of lit_col (0: even columns, 1: odd) are
    white, the rest black: those dots alone make the orange. A set bit is
    black."""
    out = []
    for r in range(8):
        v = 0
        for col in range(8):
            band = (col - 2 * (r // 2)) % 8 < 4
            white = band and col % 2 == lit_col
            if not white:
                v |= 0x80 >> col
        out.append(v)
    return bytes(out)


def title_script():
    """(2026-12-12) script 3, the title bar. Its box is the bar itself
    (11 rows): filled black; a 9 x 9 white close box with a dash at its
    left; tiger stripes at its right end, one of three by TigerDraw's own
    flags (0.730): black and white, hatching (the area inverted to white,
    the stripes drawn black over it); artifact colour, orange stripes on the
    phase the start-up box says is orange (TDF_ORA: even columns, TDF_ORB:
    odd). The title's text is drawn after it by the UI Library."""
    s = bytes([NEWPATTERN, 1]) + rects([(c(L, 0), c(T, 0), c(R, 0), c(B, 0))])
    s += bytes([TD_BOX, c(L, 3), c(T, 1), c(L, 11), c(T, 9), 2, 0, 0])        # close box
    s += rects([(c(L, 5), c(T, 5), c(L, 9), c(T, 5))])                         # its dash
    area = (c(R, -28), c(T, 1), c(R, -5), c(T, 9))
    bw = bytes([TD_INVERT]) + bytes(area) + bytes([TD_BITMAP, c(R, -28), c(T, 1), 3, 9]) + stripe_rows()
    s += bytes([TD_IF, TDF_BW, len(bw)]) + bw
    for flag, col in ((TDF_ORA, 0), (TDF_ORB, 1)):
        part = bytes([TD_PATTERN]) + stripe_pattern(col) + rects([area])
        s += bytes([TD_IF, flag, len(part)]) + part
    return s + b"\0"


def scripts(focus_line=0xAA, grey=(0x55, 0xAA), radius=3):
    """TIGER's own scripts, as the theme carries them: box, grey, focus,
    title bar (3: drawn once the UI Library calls it)"""
    return [box_script(radius), grey_script(grey), focus_script(focus_line), title_script()]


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
    open("kernal/tdkernal.inc", "w").write(kernal_inc())
