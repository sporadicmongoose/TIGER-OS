#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""look_coco3_taskbar.py - the Look Book's Color Computer 3 screens with the
task bar (2026-12-23): no menu bar at the top, menus in each window, and the
bar at the bottom: the tiger-print start button, rounded-rectangle program
buttons (grouped), the tray and the clock with its calendar.

320 x 225 in 16 colours and 640 x 225 in 4 (black, buff, light grey, orange),
with the parts, colours and icons of art/look_coco3.py and the small pictures
of art/gui_assets.py (one drawing each, doubled across on the 640 screen).

Usage: look_coco3_taskbar.py [OUTDIR]   (writes coco3-<mode>-taskbar-*.png)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import look_coco3 as L                                    # noqa: E402
from look_coco3 import Cv, Mode, F4, stripes, pill, pointer, drive_shelf   # noqa: E402
from gui_assets import EMBLEM, ARROW, TRAY, TICK, RADIO, BTN_MIN, BTN_MAX, BTN_CLOSE    # noqa: E402
from look_coco3 import button                             # noqa: E402

BAR = 12                       # the task bar's rows, its line included


# ------------------------------------------------------------ window chrome
def emblem(c, M, x, y, pressed):
    """the start button: TIGER's circular tiger print, orange on the black
    bar; pressed, its inside turns orange and the stripes black"""
    for j, r in enumerate(EMBLEM):
        a, b = r.index("#"), r.rindex("#")
        for i, ch in enumerate(r):
            if not a <= i <= b:
                continue
            ring = i in (a, b) or j in (0, len(EMBLEM) - 1)
            ink = ch == "#"
            if pressed and not ring:
                col = "K" if ink else M.acc
            elif ink:
                col = M.acc
            else:
                col = None
            for k in range(M.xs):
                c.px(x + i * M.xs + k, y + j, col)
    return len(EMBLEM[0]) * M.xs


def window_buttons(c, M, x1, y0, maximize=True):
    """TIGER's window buttons at the title bar's right: white round boxes,
    black glyphs (minimize, maximize, close)"""
    glyphs = (BTN_MIN, BTN_MAX, BTN_CLOSE) if maximize else (BTN_CLOSE,)
    n = len(glyphs)
    for k, g in enumerate(glyphs):
        bx = x1 - M.X(10 + 11 * (n - 1 - k))
        c.rr(bx, y0 + 2, bx + M.X(8), y0 + 10, 2, fill="W", line="W")
        c.art(bx + M.X(2), y0 + 4, g, "K")
    return x1 - M.X(11 * n + 1)


def window(c, M, x0, y0, x1, y1, title, menus=(), active=True, path=None, status=None,
           scroll=True, maximize=True):
    """a window in the task bar style: the title at the left, the stripes,
    the buttons; its own menu line under the title bar"""
    ins = c.rr(x0, y0, x1, y1, 3, fill=M.paper, line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    bar = "K" if active else ("D" if M.n == 16 else "L")
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: bar if ins(x, y) else None)
    bl = window_buttons(c, M, x1, y0, maximize)
    te = c.text(x0 + M.X(5), y0 + 8, title, "W" if active or M.n == 16 else "K", bold=True)
    sx0 = max(bl - M.X(40), te + M.X(6))                 # the stripes never touch the title
    if bl - M.X(4) - sx0 >= M.X(12):
        stripes(c, M, sx0, bl - M.X(4), y0 + 2, y0 + 10, M.acc if active else ("L" if M.n == 16 else "W"))
    y = y0 + 12
    if menus:
        x = x0 + M.X(6)
        for t in menus:
            x = c.text(x, y + 8, t, "K") + M.X(8)
        c.hl(x0 + M.xs, x1 - M.xs, y + 11, "L" if M.n == 16 else "K")
        y += 12
    if path:
        c.fill(x0 + M.xs, y, x1 - M.xs, y + 10, M.path)
        c.rr(x0 + M.X(4), y + 1, x0 + M.X(13), y + 9, 2, fill="W", line="K")
        c.hl(x0 + M.X(6), x0 + M.X(11), y + 5, "K")
        for k in (1, 2):
            c.px(x0 + M.X(6 + k), y + 5 - k, "K"); c.px(x0 + M.X(6 + k), y + 5 + k, "K")
        pw = c.tw(path) + M.X(8)
        c.rr(x0 + M.X(17), y + 1, x0 + M.X(17) + pw, y + 9, 2, fill="W", line="K")
        c.text(x0 + M.X(21), y + 7, path, "K")
        c.hl(x0, x1, y + 11, "K")
        y += 12
    yb = y1
    if status:
        yb = y1 - 10
        c.hl(x0, x1, yb, "K")
        c.fill(x0 + 1, yb + 1, x1 - 1, y1 - 1, lambda x, yy: "K" if ins(x, yy) else None)
        c.text(x0 + M.X(6), y1 - 3, status, "W")
    if scroll:
        sx = x1 - M.X(8)
        c.fill(sx + M.xs, y + 2, x1 - M.X(3), yb - 3, M.track)
        c.rr(sx, y + 6, x1 - M.X(2), y + 22, 2, fill=M.acc, line="K")
    return y, ins


# ------------------------------------------------------------ the task bar
def taskbar(c, M, tasks, start=False, clock="12:02 PM", open_group=None):
    """tasks: (label, count, active); returns the bar's top row and each
    button's left edge"""
    y0 = M.H - BAR
    c.fill(0, y0, M.W - 1, M.H - 1, "K")
    c.hl(0, M.W - 1, y0, "D" if M.n == 16 else "L")
    x = M.X(4)
    x += emblem(c, M, x, y0 + 2, start) + M.X(6)
    # the right end: the clock in its orange pill, then the tray icons
    cw = c.tw(clock) + M.X(8)
    cx1 = M.W - M.X(3)
    c.rr(cx1 - cw, y0 + 2, cx1, y0 + 11, 2, fill=M.acc, line=M.acc)
    c.text(cx1 - cw + M.X(4), y0 + 9, clock, "K")
    tray = ("calc", "note", "sound", "print", "disk")
    tx = cx1 - cw - M.X(6) - len(tray) * M.X(10)
    c.vl(tx - M.X(4), y0 + 3, y0 + 10, "D" if M.n == 16 else "L")
    for k, n in enumerate(tray):
        c.art(tx + k * M.X(10), y0 + 3, TRAY[n], "W")
    room = tx - M.X(10) - x
    each = min(M.X(64), room // max(1, len(tasks)) - M.X(3))
    lefts = []
    for t, n, on in tasks:
        lab = t if n == 1 else "%s %d" % (t, n)
        while c.tw(lab) > each - M.X(14 if n > 1 else 8) and len(lab) > 3:
            lab = lab[:-2] + "."
        lefts.append(x)
        if on:
            c.rr(x, y0 + 2, x + each, y0 + 11, 1, fill=M.acc, line=M.acc)
        else:
            c.rr(x, y0 + 2, x + each, y0 + 11, 1, fill="D" if M.n == 16 else "K", line="L" if M.n == 16 else "W")
        c.text(x + M.X(4), y0 + 9, lab, "K" if on else "W")
        if n > 1:
            for k in range(3):
                c.hl(x + each - M.X(8) + k * M.xs, x + each - M.X(4) - k * M.xs, y0 + 5 + k, "K" if on else "W")
        x += each + M.X(3)
    return y0, lefts


def popup(c, M, x0, y1, w, lines, hi=0):
    """a menu box standing on the bar: lines ending in \\x10 open another
    column and end in the arrow"""
    h = len(lines) * 11 + 4
    y0 = y1 - h
    ins = c.rr(x0, y0, x0 + w, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x0 + w, y1, 2)
    for k, t in enumerate(lines):
        line_after = t.endswith("\n")
        t = t.rstrip("\n")
        sub = t.endswith("\x10")
        t = t.rstrip("\x10").rstrip()
        ty = y0 + 10 + 11 * k
        if k == hi:
            c.rr(x0 + M.X(2), ty - 8, x0 + w - M.X(2), ty + 2, 1, fill=M.acc, line=M.acc)
        c.text(x0 + M.X(7), ty, t, "K")
        if sub:
            c.art(x0 + w - M.X(10), ty - 6, ARROW, "K")
        if line_after:
            c.hl(x0 + M.X(4), x0 + w - M.X(4), ty + 4, "L")
    return y0


def calendar(c, M, x1, y1):
    """the clock's calendar: December 2026, today (the 22nd) in orange"""
    cw, ch = M.X(13), 11
    w, h = 7 * cw + M.X(8), 6 * ch + 26
    x0, y0 = x1 - w, y1 - h
    ins = c.rr(x0, y0, x1, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x1, y1, 2)
    c.fill(x0 + 1, y0 + 1, x1 - 1, y0 + 11, lambda x, y: "K" if ins(x, y) else None)
    t = "December 2026"
    c.text(x0 + (w - c.tw(t, bold=True)) // 2, y0 + 8, t, "W", bold=True)
    for k, d in enumerate("SMTWTFS"):
        c.text(x0 + M.X(4) + k * cw + (cw - c.tw(d)) // 2, y0 + 21, d, M.acc2 if k in (0, 6) else "K")
    day, col, row = 1, 2, 0                     # 1 December 2026 is a Tuesday
    while day <= 31:
        xx, yy = x0 + M.X(4) + col * cw, y0 + 25 + row * ch
        s = str(day)
        if day == 22:
            c.rr(xx + M.xs, yy, xx + cw - M.xs, yy + ch - 2, 2, fill=M.acc, line=M.acc)
        c.text(xx + (cw - c.tw(s)) // 2 + M.xs, yy + 8, s, "K")
        day += 1; col += 1
        if col == 7:
            col, row = 0, row + 1
    return x0, y0


# ------------------------------------------------------------ screens
FILES = ["TigerWRITE", "Letter", "Notepad", "Games", "Music",
         "BACH.SNG", "Roma", "Calculator", "Tora", "Say & Play"]


def new(M):
    c = Cv(M.W, M.H, M.xs); c.solid_shadow = M.shadow
    c.fill(0, 0, M.W - 1, M.H - 1, M.desk)
    return c


def hard_disk(c, M, x0, y0, x1, y1, cols, active=True):
    yc, _ = window(c, M, x0, y0, x1, y1, "Hard Disk", ["file", "folder", "view", "disk"], active,
                   path="/USER", status="10 files   12.4M free")
    step = (x1 - x0 - M.X(20)) // cols
    for i, n in enumerate(FILES[:cols * 2]):
        cx = x0 + M.X(8) + step // 2 + (i % cols) * step
        iy = yc + 5 + (i // cols) * 42
        c.blit(cx - M.X(12), iy, M.I[n], sel={"W": "O"} if n == "Letter" else None)
        pill(c, M, cx, iy + 30, n, sel=(n == "Letter"))


def notepad(c, M, x0, y0, x1, y1, name, lines, active):
    yc, _ = window(c, M, x0, y0, x1, y1, "Notepad - " + name, ["file", "edit", "search"], active)
    for k, t in enumerate(lines):
        c.text(x0 + M.X(6), yc + 10 + k * 10, t, "K")


def desk_icons(c, M, y, trash=True):
    c.blit(M.X(10), y, M.I["Printer"]); pill(c, M, M.X(22), y + 30, "Printer")
    if trash:
        c.blit(M.W - M.X(40), y, M.I["Trash"]); pill(c, M, M.W - M.X(28), y + 30, "Trash")


def screen_windows(M):
    """windows with their own menus; two Notepads grouped on one button, its
    list open"""
    c = new(M)
    if M.xs == 1:
        desk_icons(c, M, 168, trash=False)
        hard_disk(c, M, 4, 4, 236, 150, 4, active=False)
        notepad(c, M, 96, 60, 312, 160, "Grocery", ["eggs", "milk", "tea"], False)
        notepad(c, M, 120, 86, 316, 196, "Letter", ["Dear Ann,", "The TIGER task bar", "is in at last."], True)
        tasks = [("Hard Disk", 1, False), ("Notepad", 2, True)]
        y0, lefts = taskbar(c, M, tasks)
        popup(c, M, lefts[1], y0 - 2, 74, ["Letter", "Grocery"], hi=0)
        pointer(c, M, lefts[1] + 56, y0 - 30)
    else:
        desk_icons(c, M, 168)
        hard_disk(c, M, 8, 4, 330, 150, 5, active=False)
        drive_shelf(c, M, M.W - M.X(54), 6, M.W - M.X(4))
        notepad(c, M, 250, 40, 520, 140, "Grocery", ["eggs", "milk", "tea"], False)
        notepad(c, M, 300, 70, 560, 196, "Letter", ["Dear Ann,", "The TIGER task bar is in at last."], True)
        tasks = [("Hard Disk", 1, False), ("Notepad", 2, True), ("TigerWRITE", 1, False), ("Music", 1, False)]
        y0, lefts = taskbar(c, M, tasks, clock="Tue 22 Dec  12:02 PM")
        popup(c, M, lefts[1], y0 - 2, M.X(74), ["Letter", "Grocery"], hi=0)
        pointer(c, M, lefts[1] + M.X(56), y0 - 30)
    return c


def screen_start(M):
    """the start menu open, Accessories' column beside it; arrows on the
    lines that open another column"""
    c = new(M)
    if M.xs == 1:
        hard_disk(c, M, 70, 4, 316, 150, 4, active=True)
        tasks = [("Hard Disk", 1, True), ("TigerWRITE", 1, False)]
        clock = "12:02 PM"
        mw, sw = 100, 92
    else:
        hard_disk(c, M, 220, 4, 520, 150, 5, active=True)
        drive_shelf(c, M, M.W - M.X(54), 6, M.W - M.X(4))
        tasks = [("Hard Disk", 1, True), ("TigerWRITE", 1, False), ("Music", 1, False)]
        clock = "Tue 22 Dec  12:02 PM"
        mw, sw = M.X(100), M.X(92)
    y0, _ = taskbar(c, M, tasks, start=True, clock=clock)
    lines = ["Programs \x10", "Accessories \x10", "Documents \x10\n", "Settings...", "Find...",
             "Task Manager\n", "Sign out"]
    top = popup(c, M, M.X(2), y0 - 2, mw, lines, hi=1)
    acc_y = top + 10 + 11 * 1                           # Accessories' baseline
    sub = ["Calculator", "Notepad", "Clock", "Sound", "Say & Play", "Tora"]
    popup(c, M, M.X(2) + mw - M.X(2), acc_y - 10 + len(sub) * 11 + 4, sw, sub, hi=2)
    pointer(c, M, M.X(2) + mw + M.X(56), acc_y + 18)
    return c


def screen_calendar(M):
    """the clock's calendar over the tray; TigerWRITE maximized above the bar"""
    c = new(M)
    y0 = M.H - BAR
    x1 = M.W - 1
    yc, ins = window(c, M, 0, 0, x1, y0 - 1, "TigerWRITE - Letter",
                     ["file", "edit", "view", "insert", "format", "help"], True, scroll=True)
    text = ["Dear Ann,", "", "The task bar is in at last: the start", "button, a button for each program,",
            "the tray and the clock, which opens", "this month's calendar."]
    if M.xs == 2:
        text = ["Dear Ann,", "", "The task bar is in at last: the start button, a button for each",
                "program, the tray and the clock, which opens this month's calendar."]
    for k, t in enumerate(text):
        c.text(M.X(10), yc + 14 + k * 11, t, "K")
    clock = "12:02 PM" if M.xs == 1 else "Tue 22 Dec  12:02 PM"
    taskbar(c, M, [("TigerWRITE", 1, True), ("Notepad", 1, False)], clock=clock)
    calendar(c, M, M.W - M.X(3), y0 - 2)
    return c


def bar_menu(c, M, x0, y1, w, items, hi=-1):
    """the bar's own menu: (text, mark, line after); mark 'tick' or 'radio'"""
    h = len(items) * 11 + 4
    y0 = y1 - h
    ins = c.rr(x0, y0, x0 + w, y1, 3, fill="W", line="K")
    c.shadow(ins, x0, y0, x0 + w, y1, 2)
    for k, (t, mark, line) in enumerate(items):
        ty = y0 + 10 + 11 * k
        if k == hi:
            c.rr(x0 + M.X(2), ty - 8, x0 + w - M.X(2), ty + 2, 1, fill=M.acc, line=M.acc)
        if mark == "tick":
            c.art(x0 + M.X(3), ty - 6, TICK, "K")
        elif mark == "radio":
            c.art(x0 + M.X(4), ty - 5, RADIO, "K")
        c.text(x0 + M.X(13), ty, t, "K")
        if line:
            c.hl(x0 + M.X(4), x0 + w - M.X(4), ty + 4, "L")
    return y0


def screen_barmenu(M):
    """auto-hide on and the bar risen; its own menu open, Lock under the pointer"""
    c = new(M)
    y0 = M.H - BAR
    yc, _ = window(c, M, 0, 0, M.W - 1, M.H - 2, "TigerWRITE - Letter",
                   ["file", "edit", "view", "insert", "format", "help"], True)
    text = (["Dear Ann,", "", "The task bar hides itself now: push", "the pointer against the bottom",
             "edge and it comes back."] if M.xs == 1 else
            ["Dear Ann,", "", "The task bar hides itself now: push the pointer",
             "against the bottom edge and it comes back."])
    for k, t in enumerate(text):
        c.text(M.X(10), yc + 14 + k * 11, t, "K")
    clock = "12:02 PM" if M.xs == 1 else "Wed 23 Dec  12:02 PM"
    taskbar(c, M, [("TigerWRITE", 1, True), ("Notepad", 1, False)], clock=clock)
    w = M.X(110)
    x0 = M.W - w - M.X(60)
    bar_menu(c, M, x0, y0 - 2, w, [("Auto-hide", "tick", False), ("Lock", None, True),
                                   ("Windows go behind", "radio", False), ("Windows can cover", None, True),
                                   ("Task bar settings...", None, False), ("Task Manager", None, False)], hi=1)
    pointer(c, M, x0 + w - M.X(20), y0 - 2 - 6 * 11 - 4 + 10 + 11 - 3)
    return c


def radio_btn(c, M, x, y, t, on):
    c.rr(x, y - 7, x + M.X(8), y + 1, 3, fill="W", line="K")
    if on:
        c.art(x + M.X(2), y - 5, RADIO, M.acc if M.n == 16 else "K")
    c.text(x + M.X(12), y, t, "K")


def check_btn(c, M, x, y, t, on):
    c.rr(x, y - 7, x + M.X(8), y + 1, 1, fill=M.acc if on else "W", line="K")
    if on:
        c.art(x + M.X(1), y - 6, TICK, "K")
    c.text(x + M.X(12), y, t, "K")


def screen_settings(M):
    """Settings > Task bar: visibility, Lock, windows behind or covering, the tray"""
    X = M.X
    c = new(M)
    y0 = M.H - BAR
    x0, x1, y1 = X(2), M.W - X(3), y0 - 3
    yc, ins = window(c, M, x0, 2, x1, y1, "Settings", ["file", "view", "help"], True, scroll=False)
    lx1 = x0 + X(62)
    c.fill(x0 + M.xs, yc, lx1, y1 - 1, lambda x, y: "L" if ins(x, y) else None)
    c.vl(lx1, yc, y1 - 1, "K")
    yy = yc + 3
    for t in ("Drives", "Memory", "Clock", "Display", "Keyboard", "Mouse", "Sound", "Speech",
              "Printer", "Task bar", "Network"):
        if t == "Task bar":
            c.rr(x0 + X(2), yy - 1, lx1 - X(2), yy + 9, 1, fill=M.acc, line=M.acc)
        c.text(x0 + X(6), yy + 7, t, "K")
        yy += 13
    px = lx1 + X(7)
    c.text(px, yc + 12, "The bar", "K", bold=True)
    radio_btn(c, M, px + X(2), yc + 25, "Always shown", False)
    radio_btn(c, M, px + X(2), yc + 37, "Hides by itself", True)
    check_btn(c, M, px + X(14), yc + 49, "Locked: stays up", False)
    c.text(px, yc + 66, "Windows", "K", bold=True)
    radio_btn(c, M, px + X(2), yc + 79, "Go behind the bar", True)
    radio_btn(c, M, px + X(2), yc + 91, "Can cover the bar", False)
    c.text(px, yc + 108, "In the tray", "K", bold=True)
    tray = [("Calculator", True, "calc"), ("Notepad", True, "note"), ("Clock", True, "clock"),
            ("Sound", True, "sound"), ("Printer", True, "print"), ("Disk light", False, "disk")]
    for k, (t, on, ic) in enumerate(tray):
        tx = px + X(2) + (k // 3) * X(96)
        ty = yc + 121 + (k % 3) * 12
        check_btn(c, M, tx, ty, "", on)
        if ic:
            c.art(tx + X(12), ty - 7, TRAY[ic], "K")
        c.text(tx + X(22), ty, t, "K")
    button(c, M, px, y1 - 16, X(46), "Defaults")
    button(c, M, x1 - X(108), y1 - 16, X(48), "Cancel")
    button(c, M, x1 - X(56), y1 - 16, X(50), "OK", default=True)
    clock = "12:02 PM" if M.xs == 1 else "Wed 23 Dec  12:02 PM"
    taskbar(c, M, [("Settings", 1, True), ("TigerWRITE", 1, False)], clock=clock)
    return c


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "docs", "look")
    os.makedirs(out, exist_ok=True)
    L.OUT = out
    for w, n, sx, sy in ((320, 16, 3, 3), (640, 4, 2, 4)):
        M = Mode(w, n)
        tag = "%dx225" % w
        for name, f in (("windows", screen_windows), ("start", screen_start), ("calendar", screen_calendar),
                        ("barmenu", screen_barmenu), ("settings", screen_settings)):
            used = f(M).save("coco3-%s-taskbar-%s.png" % (tag, name), sx, sy, n)
            print(tag, name, "".join(used))


if __name__ == "__main__":
    main()
