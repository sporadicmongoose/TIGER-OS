#!/usr/bin/env python3
"""The File Selector, the Computer view and alerts at 256 x 192 (2026-12-12:
devices and volumes by name, 0.727; default icons, art/look_defaults.py).
Mock-ups, not shipped. Writes docs/look/tiger-*.png."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look_users import *          # noqa: F401,F403 (the revision 3 parts)
import look_defaults as LD         # noqa: E402
import look_devices as LV          # noqa: E402

DI = {k: one_bit(f()) for k, f in LD.DEFAULTS.items()}       # the default icons, one bit
DI.update({k: one_bit(f()) for k, f in LV.DEVICES.items()})  # (2026-12-12) the device icons


def ic(name):
    return DI[name] if name in DI else I1[name]


def places(c, x0, y0, x1, y1, items, sel):
    """a column of places at the left of a box: text only, the chosen one in a pill"""
    c.fill(x0, y0, x1, y1, lambda x, y: QTR(x, y))
    c.v(x1, y0, y1)
    yy = y0 + 4
    for t in items:
        if t is None:
            c.fill(x0 + 4, yy + 2, x1 - 4, yy + 2, HALF); yy += 6
            continue
        on = t == sel
        c.rr(x0 + 2, yy - 1, x1 - 2, yy + 10, 3, fill=1 if on else 0, line=1 if on else 0)
        c.text(x0 + 6, yy + 8, t, v=0 if on else 1)
        yy += 13


def file_selector():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, ["file", "edit", "options", "page", "font", "style", "help"], "Sat 3:42")
    x0, y0, x1, y1 = 3, 16, 251, 188
    ins = box(c, x0, y0, x1, y1, "Open")
    # the device and path line
    y = y0 + 13
    popup(c, x0 + 4, y + 9, x0 + 70, "HD0:")
    c.rr(x0 + 74, y + 1, x0 + 82, y + 9, 2, fill=0, line=1)            # back
    c.h(x0 + 76, x0 + 80, y + 5); c.px(x0 + 77, y + 4); c.px(x0 + 77, y + 6); c.px(x0 + 78, y + 3); c.px(x0 + 78, y + 7)
    path = "TIGER OS/USER/alex/Documents"
    c.rr(x0 + 86, y + 1, x1 - 4, y + 11, 2, fill=0, line=1)
    c.text(x0 + 90, y + 8, path)
    c.h(x0 + 1, x1 - 1, y + 14)
    # places, then the files
    fy = y1 - 32
    px1 = x0 + 62
    places(c, x0 + 1, y + 15, px1, fy - 1,
           ["Home", "Documents", "Pictures", "Downloads", None, "Computer"], "Documents")
    files = [("folder", "Letters", False), ("Letter", "Grocery", True), ("Letter", "Budget", False),
             ("unknown", "README", False), ("picture", "Parrot", False), ("music", "BACH.SNG", False),
             ("archive", "Backup", False), ("diskimg", "Games.dsk", False)]
    gx0, gx1 = px1 + 1, x1 - 10
    cw = (gx1 - gx0) // 4
    for i, (k, name, sel) in enumerate(files):
        cx = gx0 + cw // 2 + (i % 4) * cw
        iy = y + 18 + (i // 4) * 33
        c.blit(cx - 12, iy, ic(k) if k in DI else I1["Games"] if k == "folder" else I1[k])
        pill_label(c, cx, iy + 29, fit(c, name, cw), sel)
    vscroll(c, x1 - 9, y + 15, fy - 1, y + 20, y + 44)
    # the name and the buttons
    c.h(x0 + 1, x1 - 1, fy)
    c.text(x0 + 6, fy + 12, "Name")
    field(c, x0 + 34, fy + 12, x1 - 6, "Grocery", caret=True)
    c.text(x0 + 6, y1 - 5, "Show", f=F4)
    popup(c, x0 + 26, y1 - 4, x0 + 100, "Documents")
    button(c, x1 - 98, y1 - 15, 44, "Cancel")
    button(c, x1 - 50, y1 - 15, 44, "Open", default=True)
    return c


def computer():
    c = C(W, H)
    c.fill(0, 13, W - 1, H - 1, DESK)
    menubar(c, MENUS, "Sat 3:42")
    x0, y0, x1, y1 = 3, 15, 251, 152
    ins = box(c, x0, y0, x1, y1, "Computer")
    fy = y1 - 9
    def section(y, title):
        c.text(x0 + 6, y, title, bold=True)
        c.fill(x0 + 8 + c.tw(title, bold=True), y - 3, x1 - 12, y - 3, HALF)
    def item(cx, y, icon, name, dev, sel=False):
        c.blit(cx - 12, y, icon)
        pill_label(c, cx, y + 29, fit(c, name, 50), sel)
        if dev:
            tw = c.tw(dev, F4)
            c.text(cx - tw // 2, y + 38, dev, f=F4)
    y = y0 + 22
    section(y, "Drives")
    drives = [("5.25", "FD0:", ""), ("3.5", "Music", "FD1:"), ("Hard", "TIGER OS", "HD0:"),
              ("Hard", "Work", "SD0:"), ("Hard", "Games", "DW0:")]
    cw = (x1 - 12 - x0) // 5
    for i, (k, n, d) in enumerate(drives):
        item(x0 + 4 + cw // 2 + i * cw, y + 4, I1[k], n, d, n == "TIGER OS")
    y += 56
    section(y, "Other devices")
    others = [(I1["Printer"], "Printer", "P0:"), (ic("mouse"), "Mouse", "MS0:"), (ic("serial"), "Serial", "S0:"),
              (I1["Music"], "Sound", "SND0:"), (ic("clock"), "Clock", "CLK0:")]
    for i, (icon, n, d) in enumerate(others):
        item(x0 + 4 + cw // 2 + i * cw, y + 4, icon, n, d)
    c.h(x0, x1, fy)
    c.fill(x0 + 1, fy + 1, x1 - 1, y1 - 1, lambda x, yy: 1 if ins(x, yy) else 0)
    c.text(x0 + 5, y1 - 2, "5 drives   5 devices", v=0)
    return c


def alert_glyph(c, x, y, kind):
    """24 x 21 alert signs: stop (a rounded square with !), question (a speech bubble with ?)"""
    if kind == "stop":
        c.rr(x + 1, y, x + 22, y + 20, 4, fill=1, line=1)
        c.fill(x + 10, y + 4, x + 13, y + 12, 0)
        c.fill(x + 10, y + 15, x + 13, y + 17, 0)
    else:
        c.rr(x + 1, y, x + 22, y + 15, 4, fill=0, line=1)
        c.rr(x + 2, y + 1, x + 21, y + 14, 3, fill=0, line=1)
        for k in range(4): c.h(x + 5, x + 5 + 3 - k, y + 16 + k)
        c.art(x + 8, y + 3, [".####.", "##..##", "....##", "..###.", "..##..", "......", "..##.."], v=1)


def alert(kind, title, lines, buttons):
    c = desktop_v3(3, ptr=False)
    x0, y0, x1, y1 = 36, 58, 219, 136
    box(c, x0, y0, x1, y1, title)
    alert_glyph(c, x0 + 8, y0 + 18, kind)
    yy = y0 + 26
    for t in lines:
        c.text(x0 + 40, yy, t, bold=(t is lines[0]))
        yy += 11
    bx = x1 - 6
    for t, d in reversed(buttons):
        w = max(44, c.tw(t, bold=d) + 14)
        bx -= w
        button(c, bx, y1 - 18, w, t, default=d)
        bx -= 6
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look")
    file_selector().save(os.path.join(out, "tiger-fileselector.png"))
    computer().save(os.path.join(out, "tiger-computer.png"))
    alert("question", "Delete", ["Delete \"Grocery\"?", "It goes to the Trash; you", "can take it back from there."],
          [("Cancel", False), ("Delete", True)]).save(os.path.join(out, "tiger-alert-question.png"))
    alert("stop", "No disk", ["FD0: has no disk.", "Put a disk in the drive", "and try again."],
          [("Cancel", False), ("Try again", True)]).save(os.path.join(out, "tiger-alert-stop.png"))
    print("ok")
