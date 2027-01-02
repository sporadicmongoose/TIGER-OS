#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_picture.py - the picture under a big window in the HyFS drive's
temporary RAM (drivers/hyborrow.asm, "picture"), in XRoar on a stock 64K: the
Task Manager, whole and divided, over a Solitaire that cannot redraw itself (its
recoverVector left out). The table must come back dot for dot, the picture must
have been on the drive, and have taken no pages. From TIGER/. A minute.
  tools/check_picture.py [--shots DIR]"""
import os
import re
import subprocess
import sys
import tempfile

from PIL import Image, ImageChops

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk", B + "taskmgr.mod", B + "banks/taskmgr.mod",
                B + "solitaire.mod"], **Q)
bad = 0
for tag, tm in (("whole", "taskmgr.mod"), ("divided", "banks/taskmgr.mod")):
    t = tempfile.mkdtemp(prefix="picture")
    s = open("apps/solitaire.asm").read()
    s, n = re.subn(r"(?m)^\s+st[xyud]\s+recoverVector.*\n", "\n", s)
    assert n
    open(t + "/sol.asm", "w").write(s)
    subprocess.run([sys.executable, "tools/mkprog.py", "-Iinclude", "-I" + B[:-1], "-Iapps", "-DTARGET=2", t + "/sol.asm",
                    t + "/sol.mod"], **Q)
    hd, sy, p = t + "/h.vhd", t + "/s.dsk", SH + "/" + tag if SH else t + "/p"
    subprocess.run(["cp", B + "system.dsk", sy], **Q)
    for k in "5678":                                    # (room on the disk)
        subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", sy, "System/Wallpaper " + k], **Q)
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "put", sy, t + "/sol.mod", "Solitaire"], **Q)
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", sy, "System/Task Manager"], **Q)
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "put", sy, B + tm, "Task Manager", "--kind", "accessory",
                    "--folder", "System"], **Q)
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", sy, "--drives", "1,0,0,0", hd], **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    v.put("/Autostart", b"Solitaire\r")
    open(hd, "wb").write(v.img)
    pt = lambda a, at, k: ["at %.2f point %s" % (a + i / 25, at) for i in range(k)]
    L = ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)]
    L += ["at 329 shot %s0-" % p, "at 330 kdown shift", "at 330.1 kdown clear", "at 330.2 kdown break", "at 330.5 kup break",
          "at 330.6 kup clear", "at 330.7 kup shift", "at 370 shot %s1-" % p, "at 371 ram %s/ram" % t]
    L += pt(373, "249 5", 90) + ["at 373.30 mdown", "at 376.30 mup", "at 410 shot %s2-" % p, "end 412"]
    open(t + "/x", "w").write("\n".join(L) + "\n")
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", t + "/x"], env=dict(os.environ, IDEHD=hd), **Q)
    a, w, z = (Image.open("%s%d-1" % (p, i) if os.path.exists("%s%d-1" % (p, i)) else "%s%d-1.png" % (p, i)).convert("L")
               for i in (0, 1, 2))
    dots = lambda x, y: sum(ImageChops.difference(x, y).point(lambda v: 255 if v > 60 else 0).histogram()[128:])
    for i in (a, w, z):
        i.paste(0, (240, 140, 290, 190))                # (the pointer, first at the middle)
        i.paste(0, (480, 50, 640, 90))                  # (and at the close box)
    r = open(t + "/ram", "rb").read()
    sp = r[0x1C00] * 256 + r[0x1C01]
    kind = r[sp - 1] & 7
    e = []
    if dots(a, w) < 5000:
        e.append("the Task Manager didn't open")
    if kind != 7:
        e.append("the picture is not on the drive (kind %d)" % kind)
    if dots(a, z):
        e.append("the table came back with %d dots wrong" % dots(a, z))
    bad += bool(e)
    print("check_picture: %-8s %s" % (tag, "; ".join(e) or "ok"), flush=True)
sys.exit(bad != 0)
