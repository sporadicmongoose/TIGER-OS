# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Sign-in, first start, User Manager and Task Manager at 256 x 192 (2026-12-12)."""
import sys, os
from look_v3 import *

def box(c, x0, y0, x1, y1, title):
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    c.shadow_of(ins, x0, y0, x1, y1, 2)
    titlebar(c, ins, x0, y0, x1, title)
    return ins

def field(c, x0, y, x1, text="", dots=0, caret=False):
    c.rr(x0, y - 9, x1, y + 3, 3, fill=0, line=1)
    if dots:
        for k in range(dots):
            c.rr(x0 + 5 + k * 7, y - 5, x0 + 9 + k * 7, y - 1, 1, fill=1, line=1)
        end = x0 + 5 + dots * 7
    else:
        c.text(x0 + 4, y, text); end = x0 + 4 + c.tw(text)
    if caret: c.v(end + 1, y - 7, y + 1)

def popup(c, x0, y, x1, text):
    c.rr(x0, y - 9, x1, y + 3, 3, fill=0, line=1)
    c.text(x0 + 4, y, text)
    for k in range(3): c.h(x1 - 9 + k, x1 - 5 - k, y - 4 + k)

def label_r(c, xr, y, t):
    c.text(xr - c.tw(t), y, t)

def desk(c, menu=True):
    c.fill(0, 13 if menu else 0, W - 1, H - 1, DESK)
    if menu: menubar(c, MENUS, "Sat 3:12")

def signin():
    c = C(W, H); desk(c, menu=False)
    mark(c, 124, 6)
    x0, y0, x1, y1 = 28, 34, 227, 156
    box(c, x0, y0, x1, y1, "Welcome to TIGER")
    lx = x0 + 56
    y = y0 + 28
    label_r(c, lx - 4, y, "Date"); field(c, lx, y, lx + 76, "Sat 12 Dec 2026")
    field(c, lx + 80, y, x1 - 6, "3:12 PM")
    c.h(x0 + 6, x1 - 6, y + 9, 1)
    y += 26
    label_r(c, lx - 4, y, "User"); popup(c, lx, y, x1 - 6, "Alex")
    y += 18
    label_r(c, lx - 4, y, "Password"); field(c, lx, y, x1 - 6, dots=6, caret=True)
    y += 18
    checkbox(c, lx, y, "Sign me in automatically", False)
    c.h(x0 + 1, x1 - 1, y1 - 18)
    button(c, x0 + 6, y1 - 15, 52, "Restart")
    button(c, x1 - 58, y1 - 15, 52, "Sign in", default=True)
    pointer(c, x1 - 30, y1 - 8)
    return c

def first_admin():
    c = C(W, H); desk(c, menu=False)
    x0, y0, x1, y1 = 24, 30, 231, 168
    box(c, x0, y0, x1, y1, "Set up TIGER  (1 of 2)")
    y = y0 + 24
    for t in ["TIGER needs an admin password. You", "will be asked for it before changes", "that affect every user."]:
        c.text(x0 + 8, y, t); y += 11
    y += 10
    lx = x0 + 60
    label_r(c, lx - 4, y, "Password"); field(c, lx, y, x1 - 8, dots=8)
    y += 18
    label_r(c, lx - 4, y, "Again"); field(c, lx, y, x1 - 8, dots=5, caret=True)
    y += 15
    c.text(lx, y, "At least 6 characters.", f=F4)
    c.h(x0 + 1, x1 - 1, y1 - 18)
    button(c, x1 - 58, y1 - 15, 52, "Next", default=True)
    return c

def first_user():
    c = C(W, H); desk(c, menu=False)
    x0, y0, x1, y1 = 24, 22, 231, 176
    box(c, x0, y0, x1, y1, "Set up TIGER  (2 of 2)")
    y = y0 + 24
    c.text(x0 + 8, y, "Now make your own account."); y += 18
    lx = x0 + 60
    label_r(c, lx - 4, y, "Name"); field(c, lx, y, x1 - 8, "alex", caret=True); y += 18
    label_r(c, lx - 4, y, "Full name"); field(c, lx, y, x1 - 8, "Alex Hunter"); y += 18
    label_r(c, lx - 4, y, "Password"); field(c, lx, y, x1 - 8, dots=7); y += 18
    label_r(c, lx - 4, y, "Again"); field(c, lx, y, x1 - 8, dots=7); y += 16
    checkbox(c, lx, y, "Admin", True); y += 13
    checkbox(c, lx, y, "Sign in automatically", False)
    c.h(x0 + 1, x1 - 1, y1 - 18)
    button(c, x0 + 6, y1 - 15, 44, "Back")
    button(c, x1 - 58, y1 - 15, 52, "Create", default=True)
    return c

def usermgr():
    c = C(W, H); desk(c)
    x0, y0, x1, y1 = 3, 15, 251, 187
    ins = box(c, x0, y0, x1, y1, "User Manager")
    fy = y1 - 16
    lx1 = x0 + 74
    c.v(lx1, y0 + 12, fy - 1)
    users = [("admin", "admin"), ("alex", "admin"), ("sam", ""), ("guest", "")]
    yy = y0 + 15
    for n, role in users:
        sel = n == "sam"
        c.rr(x0 + 2, yy - 1, lx1 - 2, yy + 18, 3, fill=1 if sel else 0, line=1 if sel else 0)
        c.text(x0 + 6, yy + 8, n, v=0 if sel else 1, bold=True)
        c.text(x0 + 6, yy + 16, role or "user", v=0 if sel else 1, f=F4)
        yy += 21
    button(c, x0 + 4, fy - 33, 32, "Add")
    button(c, x0 + 38, fy - 33, 32, "Del")
    px0, px1 = lx1 + 6, x1 - 6
    lx = px0 + 46
    y = y0 + 26
    label_r(c, lx - 4, y, "Name"); field(c, lx, y, px1, "sam"); y += 18
    label_r(c, lx - 4, y, "Full name"); field(c, lx, y, px1, "Sam Hunter"); y += 18
    label_r(c, lx - 4, y, "Home"); c.text(lx, y, "HD0:/TIGER OS/USER/sam"); y += 16
    label_r(c, lx - 4, y, "Group"); popup(c, lx, y, px1, "family"); y += 17
    checkbox(c, lx, y, "Admin", False); y += 13
    checkbox(c, lx, y, "Account locked", False); y += 10
    button(c, lx, y, 96, "Change password...")
    c.h(x0 + 1, x1 - 1, fy)
    c.text(x0 + 6, y1 - 5, "Changes need the admin password.", f=F4)
    button(c, x1 - 50, y1 - 14, 44, "Close", default=True)
    return c

def tm_frame(c, page):
    c.fill(0, 0, W - 1, H - 1, 0)
    x0, y0, x1, y1 = 0, 0, W - 1, H - 1
    ins = c.rr(x0, y0, x1, y1, 3, fill=0, line=1)
    titlebar(c, ins, x0, y0, x1, "Task Manager")
    tx = 4; ty = 15
    for k, t in enumerate(["Tasks", "Performance", "Devices", "Modules"]):
        on = t == page
        w = c.tw(t) + 10
        c.rr(tx, ty, tx + w, ty + 11, 3, fill=1 if on else 0, line=1)
        c.text(tx + 5, ty + 8, t, v=0 if on else 1)
        tx += w + 2
    c.h(1, W - 2, ty + 13)
    return ty + 14

def taskmgr_tasks():
    c = C(W, H)
    y = tm_frame(c, "Tasks")
    cols = [(4, "Name"), (100, "Level"), (152, "Size"), (196, "State")]
    c.fill(1, y, W - 10, y + 10, HALF)
    for x, t in cols:
        tw = c.tw(t, bold=True)
        c.fill(x - 1, y + 1, x + tw, y + 9, 0)
        c.text(x, y + 8, t, bold=True)
    rows = [("Kernal", "Kernal", "-", "running"), ("I/O Manager", "Kernal", "1K", "running"),
            ("deskTop", "GUI", "3K", "waiting"), ("UI Manager", "GUI", "4K", "loaded"),
            ("TigerWRITE", "program", "13K", "running"), ("Clock", "background", "1K", "waiting"),
            ("Music", "background", "1K", "playing"), ("Sound Manager", "background", "2K", "loaded"),
            ("Font Manager", "GUI", "2K", "loaded"), ("Swap Windows", "Kernal", "1K", "waiting"),
            ("Drivers", "Kernal", "1K", "loaded")]
    yy = y + 20
    for i, r in enumerate(rows):
        sel = r[0] == "TigerWRITE"
        if sel: c.fill(1, yy - 8, W - 11, yy + 2, 1)
        for (x, _), t in zip(cols, r):
            if t[:1].isdigit() or t == "-":
                c.text(x + 24 - c.tw(t), yy, t, v=0 if sel else 1)
            else:
                c.text(x, yy, t, v=0 if sel else 1)
        yy += 11
    vscroll(c, W - 10, y, H - 20, y + 30, y + 80)
    fy = H - 19
    c.h(1, W - 2, fy)
    c.text(5, H - 6, "5.5K of 21K free")
    button(c, 132, H - 16, 56, "Switch to")
    button(c, 192, H - 16, 58, "End task", default=False)
    return c

def graph(c, x0, y0, x1, y1, data, label, value, fillpat=QTR):
    c.rr(x0, y0, x1, y1, 2, fill=0, line=1)
    for gy in range(y0 + (y1 - y0) // 4, y1, (y1 - y0) // 4):
        for gx in range(x0 + 2, x1 - 1, 4): c.px(gx, gy)
    n = len(data); prev = None
    for i, v in enumerate(data):
        x = x0 + 1 + i * (x1 - x0 - 2) // (n - 1)
        y = y1 - 1 - int(v * (y1 - y0 - 3))
        for yy in range(y + 1, y1):
            if fillpat(x, yy): c.px(x, yy)
        if prev:
            px, py = prev
            for k in range(max(1, x - px)):
                c.v(px + k, min(py, y), max(py, y))
        prev = (x, y)
    c.text(x0, y0 - 3, label, bold=True)
    c.text(x1 - c.tw(value), y0 - 3, value)

def taskmgr_perf():
    import math
    c = C(W, H)
    y = tm_frame(c, "Performance")
    cpu = [0.25 + 0.2 * math.sin(i / 3.0) + (0.35 if 18 < i < 26 else 0) for i in range(48)]
    mem = [0.55 + 0.1 * (i > 20) + 0.05 * math.sin(i / 7.0) for i in range(48)]
    io = [0.1 + (0.6 if i % 11 < 2 else 0) for i in range(48)]
    graph(c, 4, y + 14, 250, y + 70, cpu, "CPU", "38%  fast mode")
    graph(c, 4, y + 86, 124, y + 142, mem, "Pool", "63 / 85")
    graph(c, 132, y + 86, 250, y + 142, io, "Disk", "4 KB/s", fillpat=HALF)
    fy = H - 19
    c.h(1, W - 2, fy)
    c.text(5, H - 6, "Swap 41K/256K  Cache 92%")
    button(c, 192, H - 16, 58, "Pause")
    return c

def taskmgr_devices():
    """(2026-12-12) every device by its name (0.727), what it is, its volume"""
    c = C(W, H)
    y = tm_frame(c, "Devices")
    cols = [(4, "Device"), (44, "Kind"), (124, "Volume"), (196, "State")]
    c.fill(1, y, W - 10, y + 10, HALF)
    for x, t in cols:
        tw = c.tw(t, bold=True)
        c.fill(x - 1, y + 1, x + tw, y + 9, 0)
        c.text(x, y + 8, t, bold=True)
    rows = [("FD0:", "floppy", "", "empty"), ("FD1:", "floppy", "Music", "ready"),
            ("HD0:", "hard drive", "TIGER OS", "ready"), ("SD0:", "SD card", "Work", "ready"),
            ("DW0:", "DriveWire", "Games", "ready"), ("S0:", "serial", "", "idle"),
            ("P0:", "printer", "", "idle"), ("KBD0:", "keyboard", "", "ready"),
            ("MS0:", "mouse", "", "ready"), ("SND0:", "sound", "", "playing")]
    yy = y + 20
    for r in rows:
        if yy > H - 24: break
        sel = r[0] == "HD0:"
        if sel: c.fill(1, yy - 8, W - 11, yy + 2, 1)
        for (x, _), t in zip(cols, r):
            c.text(x, yy, t, v=0 if sel else 1, bold=(x == 4))
        yy += 11
    vscroll(c, W - 10, y, H - 20, y + 14, y + 80)
    c.h(1, W - 2, H - 19)
    c.text(5, H - 6, "HD0: 12.4M free")
    button(c, 132, H - 16, 56, "Eject")
    button(c, 192, H - 16, 58, "Info...")
    return c


def taskmgr_modules():
    """(2026-12-12) the managers, their parts under them (0.727's names)"""
    c = C(W, H)
    y = tm_frame(c, "Modules")
    cols = [(4, "Module"), (160, "Size"), (196, "State")]
    c.fill(1, y, W - 10, y + 10, HALF)
    for x, t in cols:
        tw = c.tw(t, bold=True)
        c.fill(x - 1, y + 1, x + tw, y + 9, 0)
        c.text(x, y + 8, t, bold=True)
    tree = [("Memory Manager", "1K", "running", []),
            (None, "Virtual memory", "2K", "loaded"),
            ("I/O Manager", "1K", "running", []),
            (None, "Block layer", "1K", "loaded"), (None, "I/O calls", "2K", "loaded"),
            (None, "Device table", "-", "loaded"), (None, "Drivers", "1K", "loaded"),
            ("UI Manager", "-", "running", []),
            (None, "UI calls", "4K", "loaded"), (None, "Font Manager", "2K", "loaded"),
            (None, "Toolkit", "1K", "on disk"),
            ("Sound Manager", "-", "running", []),
            (None, "Sound calls", "2K", "loaded")]
    yy = y + 20
    for row in tree:
        if yy > H - 24: break
        if row[0]:
            name, size, state, _ = row
            c.text(4, yy, name, bold=True)
        else:
            _, name, size, state = row
            c.v(8, yy - 10, yy - 4); c.h(8, 12, yy - 4)      # the tree's line
            c.text(16, yy, name)
        c.text(160 + 18 - c.tw(size), yy, size)
        c.text(196, yy, state)
        yy += 11
    vscroll(c, W - 10, y, H - 20, y + 20, y + 90)
    c.h(1, W - 2, H - 19)
    c.text(5, H - 6, "4 managers, 13 parts")
    button(c, 192, H - 16, 58, "Details...")
    return c


if __name__ == "__main__":
    out = (sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "look"))
    for n, f in (("tiger-signin.png", signin), ("tiger-firststart-admin.png", first_admin),
                 ("tiger-firststart-user.png", first_user), ("tiger-usermanager.png", usermgr),
                 ("tiger-taskmgr-tasks.png", taskmgr_tasks), ("tiger-taskmgr-perf.png", taskmgr_perf),
                 ("tiger-taskmgr-modules.png", taskmgr_modules),
                 ("tiger-taskmgr-devices.png", taskmgr_devices)):
        f().save(os.path.join(out, n))
    print("ok")
