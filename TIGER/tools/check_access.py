#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_access.py - the TIGER menu's accessories (the start menu's, with the task bar) opened from the deskTop and
closed again, in XRoar, started from a HyFS hard drive through Thistle
(2026-12-28; Settings froze a Color Computer 3 from 0.8.42 to 0.8.45, and no
check opened it). Each must change the screen, and BREAK (or the close box) bring the deskTop
back. From TIGER/.
  tools/check_access.py [stock] [mooh] [coco3] [coco3-128] [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageChops

B = "build/coco2/"
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"],
     "coco3-128": ["--machine", "coco3", "--", "-ram", "128"]}
ITEMS = [("Settings", 50), ("System Info", 61), ("Task Manager", 72, 5), ("Calculator", 83), ("Notepad", 104)]
# (2026-12-30) with extended RAM there is the task bar: the start menu's items
BAR = [("Settings", 114), ("System Info", 136), ("Task Manager", 147, 5), ("Programs", 92, 29, 198), ("Computer", 103, 28, 234)]
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "thistle.dsk"], check=True, stdout=subprocess.DEVNULL)


def dots(a, b):
    """the dots of the desk that differ (the menu bar with its clock left out)"""
    a, b = (Image.open(p).convert("L") for p in (a, b))
    h = a.height
    box = (a.width // 8, h // 6, a.width * 3 // 4, h * 3 // 4)
    d = ImageChops.difference(a.crop(box), b.crop(box)).point(lambda v: 255 if v > 60 else 0)
    return d.histogram()[255]


def items(mach):
    return ITEMS if mach.startswith("stock") else BAR


def run(mach, late=0):
    ITEMS, head = items(mach), "8 5" if mach.startswith("stock") else "8 186"
    t = tempfile.mkdtemp(prefix="access")
    hd, dsk = t + "/h.vhd", t + "/t.dsk"
    rbf = mach.endswith("-rbf")          # (2026-12-28) from the RBF drive too
    shutil.copy(B + ("tigerhd.vhd" if rbf else "tigerhy.vhd"), hd)
    shutil.copy(B + "thistle.dsk", dsk)
    s = ["at 95 type AL"] + ["at %d key enter" % n for n in (99, 125, 150)] + ["at 218 point 128 150", "at 222 shot %s/desk" % t]
    n = 225 + late      # (a poked pointer's click is missed now and then: tried again later)
    g = 9 + late        # (2026-12-28) the item's click after the menu's: later too, a poke at one moment closes the menu
    for i, (_, y, *x) in enumerate(ITEMS):
        shut = ["at %d point %d %d" % (n + 37, (x + [245])[1], x[0]), "at %.1f click" % (n + 37.3)] if x else ["at %d key break" % (n + 37)]
        s += ["at %d point %s" % (n, head), "at %.2f point %s" % (n + .25, head), "at %.2f point %s" % (n + .29, head), "at %.1f click" % (n + .3), "at %d point 40 %d" % (n + g + 0, y), "at %.2f point 40 %d" % (n + g + .25, y), "at %.2f point 40 %d" % (n + g + .29, y), "at %.1f click" % (n + g + .3),
              "at %d shot %s/open%d" % (n + 36, t, i)] + shut + ["at %d point 128 150" % (n + 55),
              "at %d shot %s/back%d" % (n + 74, t, i)]
        n += 78
    open(t + "/s", "w").write("\n".join(s + ["end %d" % n, ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, t + "/s", "--keep"] + M[mach.replace("-rbf", "")], check=True,
                   env=dict(os.environ, IDEHD=hd), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    p = lambda k: t + "/" + k + "1"
    if SH:
        for k in ["desk"] + [a + str(i) for i in range(len(ITEMS)) for a in ("open", "back")]:
            shutil.copy(p(k), "%s/%s-%s" % (SH, mach, k))
    bad = []
    for i, (name, *_) in enumerate(ITEMS):
        o, b = dots(p("desk"), p("open%d" % i)), dots(p("desk"), p("back%d" % i))
        if o < 5000:
            bad.append("%s didn't open" % name)
        elif b > 1500:
            bad.append("the deskTop isn't back after %s (%d dots)" % (name, b))
    return bad


rc = 0
for m in [x for x in sys.argv[1:] if x.replace("-rbf", "") in M] or list(M) + ["coco3-rbf"]:
    b = run(m)
    for late in (4, 7, 5):      # (a poked pointer jumps back now and then on a Color Computer 3: what
        if b and all("didn't open" in x for x in b):    #   never opens, at four timings, has failed)
            missed = b
            b = [x for x in run(m, late) if x in missed or "isn't back" in x]
    print("check_access: %-9s %s" % (m, "; ".join(b) or "ok"), flush=True)
    rc |= bool(b)
sys.exit(rc)
