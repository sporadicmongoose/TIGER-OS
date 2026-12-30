#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_rooms.py - do the libraries find their room? In XRoar:
  apps    Window Test from the deskTop's apps menu, then the Task Manager over
          it: MOOH, Color Computer 3 with 512K and (without the Task Manager)
          128K. The Draw Library must be in a block of extended RAM
  verify  a stock 64K on a HyFS drive: after Disk Utilities' Verify the UI
          Library must be back, or the folder's window has no frame
  floppy  the same machine: a click on FD0: opens its window, with a frame
(2026-12-30: the menu by the keyboard: with 128K the pointer, poked while
a menu is open, does not always arrive; the joystick itself does.)
From TIGER/, about two minutes.  tools/check_rooms.py [--shots DIR]"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

B = "build/coco2/"
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
T = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else tempfile.mkdtemp(prefix="rooms")
SYM = {}
APPS = """76 key enter|110 key enter|140 key enter|186 key clear|192 key right|207.0 key down|207.6 key down|208.2 key down|208.8 key down|209.4 key down|210.0 key down|210.6 key down|212 key enter|260 snap 0
265 kdown shift|265.1 kdown clear|265.2 kdown break|265.4 kup break|265.5 kup clear|265.6 kup shift|300 snap 1|end 301"""
VERIFY = """100 type AL|104 key enter|135 key enter|160 key enter|200 point 234 92|200.3 dclick|232 point 118 5|232.3 click|236 point 124 54|236.7 click
275 point 122 52|275.3 click|335 snap 0|337 key enter|380 snap 1|end 382"""

FLOPPY = """100 type AL|104 key enter|135 key enter|160 key enter|195 point 234 26|195.3 click|255 snap 1|end 257"""


def start(name, disk, steps, args, env):
    f = os.path.join(T, name)
    with open(f + ".s", "w") as o:
        for x in steps.replace("\n", "|").split("|"):
            if " snap " in x:
                at, n = x.split(" snap ")
                o.write("at %s shot %s_%s\nat %s ram %s.%s\n" % (at, f, n, at, f, n))
            else:
                o.write(x + "\n" if x.startswith("end") else "at %s\n" % x)
    return subprocess.Popen([sys.executable, "tools/xrdev.py", disk, f + ".s"] + args, env=dict(os.environ, **env), **Q)


def at(name, n, sym):
    r = open(os.path.join(T, "%s.%d" % (name, n)), "rb").read()
    return r[(0x70000 if len(r) > 0x20000 else 0x10000 if len(r) > 0x10000 else 0) + SYM[sym]]


subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk", B + "tigertest.dsk"], check=True, **Q)
for line in open(B + "kernal720.lst", errors="replace"):
    m = re.match(r"([0-9A-F]{4}) .*?\):\d+\s+(\w+)(?:\s|$)", line)
    if m:
        SYM.setdefault(m[2], int(m[1], 16))
hd = os.path.join(T, "h.vhd")
subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk", "--drives", "1,0,0,0", hd],
               check=True, **Q)
hd2 = os.path.join(T, "h2.vhd")
shutil.copy(hd, hd2)
CC3 = ["--machine", "coco3"]
runs = [start("mooh", B + "tigertest.dsk", APPS, ["--mooh"], {}), start("coco3", B + "tigertest.dsk", APPS, CC3, {}),
        start("coco3-128", B + "tigertest.dsk", APPS, CC3 + ["--", "-ram", "128"], {}),
        start("verify", B + "tigerhdlaunch720.dsk", VERIFY, [], {"IDEHD": hd}),
        start("floppy", B + "tigerhdlaunch720.dsk", FLOPPY, [], {"IDEHD": hd2})]
for r in runs:
    r.wait()
bad = 0
for name, what in (("mooh", 1), ("coco3", 1), ("coco3-128", 0)):
    e = []
    if at(name, 0, "wm_desc") == 0xFF:
        e.append("Window Test did not start")
    elif not 0xE0 <= at(name, 0, "dw_desc") < 0xFF:
        e.append("the Draw Library is not in a block")
    if what and at(name, 1, "da_h") == 0xFF:
        e.append("no Task Manager over it")
    if what and at(name, 1, "ui_desc") == 0xFF:
        e.append("the Task Manager without the UI Library")
    print("check_rooms: %s: %s" % (name, "; ".join(e) or "ok"))
    bad += bool(e)
for name in ("verify", "floppy"):
    e = at(name, 1, "ui_desc") == 0xFF
    print("check_rooms: %s: %s" % (name, "no UI Library after it" if e else "ok"))
    bad += e
print("check_rooms: %d failed" % bad)
sys.exit(bool(bad))
