# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
import sys, os
from look_users import *

def grip(c, x1, y1):
    # an 8 x 8 resize grip in the corner: three diagonal lines
    for k in (2, 5, 8):
        for i in range(k):
            c.px(x1 - 1 - i, y1 - k + i)

def tm_window(x0, y0, x1, y1, cols_mode):
    c = C(W, H)
    desktop = desktop_v3(3, ptr=False)
    c.p = [row[:] for row in desktop.p]
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, "Task Manager")
    tx, ty = x0 + 3, y0 + 14
    tabs = ["Tasks", "Perf.", "Devices", "Modules"] if cols_mode == "small" else ["Tasks", "Performance", "Devices", "Modules"]
    for t in tabs:
        on = t == "Tasks"
        w = c.tw(t) + 8
        if tx + w > x1 - 4: break
        c.rr(tx, ty, tx + w, ty + 11, 3, fill=1 if on else 0, line=1)
        c.text(tx + 4, ty + 8, t, v=0 if on else 1)
        tx += w + 2
    y = ty + 14
    c.h(x0 + 1, x1 - 1, y - 1)
    if cols_mode == "small":
        cols = [(x0 + 4, "Name"), (x1 - 38, "Size")]
    else:
        cols = [(x0 + 4, "Name"), (x0 + 80, "Level"), (x1 - 56, "Size")]
    c.fill(x0 + 1, y, x1 - 10, y + 10, HALF)
    for x, t in cols:
        tw = c.tw(t, bold=True)
        c.fill(x - 1, y + 1, x + tw, y + 9, 0)
        c.text(x, y + 8, t, bold=True)
    rows = [("Kernal", "Kernal", "-"), ("I/O Manager", "Kernal", "1K"), ("deskTop", "GUI", "3K"),
            ("UI Manager", "GUI", "4K"), ("TigerWRITE", "program", "13K"), ("Clock", "backgr.", "1K"),
            ("Music", "backgr.", "1K"), ("Sound Manager", "backgr.", "2K"), ("Font Manager", "GUI", "2K")]
    fy = y1 - 16
    yy = y + 20
    for r in rows:
        if yy > fy - 3: break
        sel = r[0] == "TigerWRITE"
        if sel: c.fill(x0 + 1, yy - 8, x1 - 10, yy + 2, 1)
        vals = (r[0], r[2]) if cols_mode == "small" else r
        for (x, _), t in zip(cols, vals):
            if t[:1].isdigit() or t == "-":
                c.text(x + 24 - c.tw(t), yy, t, v=0 if sel else 1)
            else:
                c.text(x, yy, t, v=0 if sel else 1)
        yy += 11
    vscroll(c, x1 - 9, y, fy - 1, y + 14, y + 40)
    c.h(x0 + 1, x1 - 1, fy)
    button(c, x1 - 58, y1 - 14, 48, "End task")
    if cols_mode != "small":
        button(c, x1 - 112, y1 - 14, 50, "Switch to")
    c.text(x0 + 5, y1 - 5, "5.5K free" if cols_mode == "small" else "5.5K of 21K free")
    grip(c, x1 - 1, y1 - 1)
    pointer(c, x1 - 4, y1 - 4)
    return c

if __name__ == "__main__":
    out = (sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look"))
    tm_window(60, 24, 250, 176, "medium").save(os.path.join(out, "tiger-taskmgr-window.png"))
    tm_window(128, 40, 250, 160, "small").save(os.path.join(out, "tiger-taskmgr-small.png"))
    print("ok")
