#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Device icons (2026-12-12): for the Computer view, the Task Manager's Devices
page and Settings. Drawn the Look Book's way (art/look_coco3.py: objects as
themselves, lit from the top left, thin dark outlines), so one drawing gives
the 16-colour, 4-colour and one-bit sets. Drives, the printer and sound use
the existing icons (art/look_coco3.py).

    look_devices.py                 writes apps/desktop/dtdevice.inc (one bit)
    look_devices.py --png FILE      a preview sheet: 16 colours, 4, one bit
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import look_defaults as LD          # noqa: E402  (Ic, the one-bit map, emit)

Ic = LD.Ic


def ic_mouse():                     # MS0: a mouse seen from above, its cord going up
    c = Ic()
    c.line(11, 0, 11, 2, "K"); c.line(11, 0, 14, 0, "K")
    inset = {3: 3, 4: 1, 5: 1, 19: 1, 20: 3}            # rounded top and bottom
    for y in range(3, 21):
        k = inset.get(y, 0)
        x0, x1 = 5 + k, 18 - k
        c.h(x0, x1, y, "K")
        if 3 < y < 20:
            c.h(x0 + 1, x1 - 1, y, "W" if y < 11 else "L")
    c.v(6, 6, 18, "W"); c.v(17, 6, 18, "D")             # lit from the top left
    c.h(6, 17, 10, "K"); c.v(11, 4, 10, "K")            # the two buttons
    return c.p


def ic_keyboard():                  # KBD0: a keyboard, seen from above and in front
    c = Ic()
    c.box(0, 6, 23, 17, "L", "W", "D")
    for row, (y, x0, n) in enumerate(((8, 2, 9), (10, 3, 9), (12, 4, 8))):
        for k in range(n):
            c.fill(x0 + k * 2, y, x0 + k * 2, y, "K")
    c.h(6, 17, 14, "K"); c.h(6, 17, 15, "D")            # the space bar
    c.h(1, 22, 18, "K")
    return c.p


def ic_joystick():                  # JOY0: a joystick: base, stick, red button
    c = Ic()
    c.box(2, 13, 21, 19, "L", "W", "D")
    c.h(3, 20, 20, "K")
    c.v(11, 5, 13, "K"); c.v(12, 5, 13, "D")
    c.disc(11, 4, 3, "K"); c.disc(11, 4, 2, "R"); c.px(10, 3, "W")
    c.fill(16, 14, 18, 15, "K"); c.h(16, 18, 14, "R")
    return c.p


def ic_serial():                    # S0: the round DIN plug, a cable from it
    c = Ic()
    c.disc(11, 9, 8, "K"); c.disc(11, 9, 7, "L")
    c.px(6, 6, "W"); c.px(7, 5, "W"); c.px(8, 4, "W")   # light on its rim
    for x, y in ((8, 8), (14, 8), (11, 6), (9, 12), (13, 12)):
        c.px(x, y, "K")                                 # the pins
    c.fill(10, 17, 12, 20, "K"); c.v(11, 17, 20, "D")   # the cable
    c.h(10, 12, 16, "K")
    return c.p


def ic_clock():                     # CLK0: a clock face
    c = Ic()
    c.disc(11, 10, 9, "K"); c.disc(11, 10, 8, "W")
    for x, y in ((11, 3), (18, 10), (11, 17), (4, 10)):
        c.px(x, y, "K")
    c.v(11, 5, 10, "K"); c.h(11, 15, 10, "K")           # ten past three... a quarter past
    c.px(11, 10, "R")
    c.fill(9, 19, 13, 20, "K")                          # its foot
    return c.p


def ic_screen():                    # SCR0: a monitor on a stand
    c = Ic()
    c.box(1, 1, 22, 15, "L", "W", "D")
    c.fill(3, 3, 20, 13, "K")
    c.fill(4, 4, 19, 12, "B")
    c.h(5, 12, 5, "W"); c.h(5, 9, 7, "S")               # a little on its screen
    c.fill(9, 16, 14, 17, "D"); c.fill(6, 18, 17, 19, "K")
    return c.p


def ic_network():                   # N0: two machines and the line between them
    c = Ic()
    for x0 in (0, 13):
        c.box(x0, 1, x0 + 10, 9, "L", "W", "D")
        c.fill(x0 + 2, 3, x0 + 8, 7, "B")
        c.h(x0 + 3, x0 + 7, 10, "K")
    c.v(5, 11, 16, "K"); c.v(18, 11, 16, "K"); c.h(5, 18, 16, "K")
    c.v(11, 16, 20, "K"); c.h(8, 14, 20, "K")
    c.px(11, 16, "O")
    return c.p


def ic_taskmgr():                   # (2026-12-19) the Task Manager: a window, its title
    c = Ic()                        #   bar, and a live graph rising with a dither under it
    c.box(1, 1, 22, 19, "L", "W", "D")
    c.fill(2, 2, 21, 5, "K")
    c.px(4, 3, "W"); c.px(5, 3, "W")                    # the close box
    for x in range(15, 21, 2): c.px(x, 3, "W")          # the stripes
    c.fill(4, 7, 19, 17, "W")
    pts = ((4, 15), (7, 12), (10, 13), (13, 9), (16, 10), (19, 8))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        for x in range(x0, x1 + 1):
            y = y0 + (y1 - y0) * (x - x0) // max(1, x1 - x0)
            c.px(x, y, "K")
            for yy in range(y + 1, 17):
                if (x + yy) % 2: c.px(x, yy, "D")
    c.h(4, 19, 17, "K")
    return c.p


TOOLS = {"taskmgr": ic_taskmgr}

DEVICES = {"mouse": ic_mouse, "keyboard": ic_keyboard, "joystick": ic_joystick,
           "serial": ic_serial, "clock": ic_clock, "screen": ic_screen, "network": ic_network}


def main():
    if "--png" in sys.argv:
        saved = LD.DEFAULTS
        LD.DEFAULTS = dict(DEVICES, **TOOLS)
        try:
            LD.main()
        finally:
            LD.DEFAULTS = saved
        return
    root = os.path.join(HERE, "..")
    with open(os.path.join(root, "apps", "desktop", "dtdevice.inc"), "w") as f:
        f.write("; generated by art/look_devices.py: device icons (24x21, one bit; the\n"
                "; Computer view, the Task Manager's Devices page, Settings)\n\n")
        f.write("\n".join(LD.emit(n, LD.one_bit_rows(DEVICES[n]())) for n in DEVICES))


if __name__ == "__main__":
    main()
