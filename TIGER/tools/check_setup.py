#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_setup.py - Set Up from the first page to the deskTop, in XRoar, on a
new hard drive started through Thistle (2026-12-28; in pieces, it stopped a
Color Computer 3 started from the RBF drive: with no application under it, its
far calls went to nobody, and the first page was not even drawn). Each page must be there,
and the deskTop at the end. From TIGER/.
  tools/check_setup.py [stock|mooh|coco3|coco3-128][-rbf] ... [--shots DIR]"""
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
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "tigerhd.vhd", B + "thistle.dsk"], check=True,
               stdout=subprocess.DEVNULL)


def light(im, x0, y0, x1, y1):
    """how much of a place on the 256 x 192 screen is light, 0 to 1"""
    c = im.crop((x0, y0, x1, y1))
    h = c.histogram()
    return sum(h[129:]) / (c.width * c.height)


def box(im):            # the title bar, dark; the page and the foot, light
    return light(im, 120, 39, 220, 47) < .3 and light(im, 94, 124, 220, 128) > .8 \
        and light(im, 30, 138, 90, 149) > .8


def button(im, x, y):   # a round button there: neither all light nor all dark
    return .3 < light(im, x, y, x + 7, y + 7) < .9


def one(mach):
    t = tempfile.mkdtemp(prefix="setup")
    rbf = mach.endswith("-rbf")
    hd, dsk = t + "/h.vhd", t + "/t.dsk"
    shutil.copy(B + ("tigerhd.vhd" if rbf else "tigerhy.vhd"), hd)
    shutil.copy(B + "thistle.dsk", dsk)
    c3 = "coco3" in mach
    ev = [(110, "shot %s/a" % t), (112, "type AL"), (117, "key enter"), (150, "shot %s/b" % t), (152, "key enter"),
          (185, "shot %s/c" % t), (187, "key enter"), (260, "shot %s/d" % t)]
    with open(t + "/s", "w") as f:
        f.write("".join("at %d %s\n" % e for e in ev) + "end 262\n")
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, t + "/s", "--keep"] + M[mach.replace("-rbf", "")], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=dict(os.environ, IDEHD=hd))
    p = [Image.open("%s/%s1" % (t, i)).convert("L").resize((320, 240), Image.NEAREST)
         .crop((32, 24, 288, 216)) for i in "abcd"]
    if SH:
        for i, im in enumerate(p):
            im.save("%s/%s-%d.png" % (SH, mach, i + 1))
    bad = ["page %d not there" % (i + 1) for i in range(3) if not box(p[i])]
    bad += ["page %d as the one before" % (i + 1) for i in (1, 2) if not ImageChops.difference(p[i], p[i - 1]).getbbox()]
    bad += ["page %d: no round buttons" % (i + 1) for i, y in ((1, 116), (2, 71)) if not button(p[i], 96, y)]
    if box(p[3]) or light(p[3], 120, 0, 160, 8) < .5:
        bad.append("no deskTop")
    shutil.rmtree(t)
    print("%-14s %s" % (mach, ", ".join(bad) or "ok"), flush=True)
    return bool(bad)


bad = [one(m) for m in [x for x in sys.argv[1:] if x.replace("-rbf", "") in M]
       or [m + r for m in M for r in ("", "-rbf")]]
print("check_setup: %s" % ("FAILED" if any(bad) else "ok"))
sys.exit(any(bad))
