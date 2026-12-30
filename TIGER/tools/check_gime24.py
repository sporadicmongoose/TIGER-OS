#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_gime24.py - full-screen GIME modes from a program whose code runs in
24-bit memory (tools/mkprog.py), on a Color Computer 3 in XRoar (2026-12-28).
Its code and a large GIME screen are both seen through the paging window. DM Test
draws in RG6 and 320 x 225 x 16 through the Display manager, whole and divided:
both must show the three bands, and come back to the deskTop.
From TIGER/. About two minutes.   tools/check_gime24.py [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

B = "build/coco2/"
T = tempfile.mkdtemp(prefix="gime24")
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else T
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(["make", "-s", B + "tigertest.dsk", B + "dmtest.mod"], check=True, **Q)
bad = 0


def disk(*a):
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py"] + list(a), check=True, **Q)


def say(what, ok):
    global bad
    bad += not ok
    print("check_gime24: %-52s %s" % (what, "ok" if ok else "FAILED"))


for tag in ("whole", "divided"):
    mod = B + "dmtest.mod"
    if tag == "divided":
        mod = os.path.join(T, "dmtest.mod")
        subprocess.run([sys.executable, "tools/mkprog.py", "-Iinclude", "-I" + B[:-1], "-Iapps", "-DTARGET=2",
                        "apps/dmtest.asm", mod], check=True, **Q)
    dsk = os.path.join(T, tag + ".dsk")
    shutil.copy(B + "tigertest.dsk", dsk)
    for n in ("Print Check", "HyFS Test", "Color Test", "Draw Speed"): # (the disk is full: one long piece for the divided one)
        disk("delete", dsk, "Applications/" + n)
    disk("put", dsk, mod, "DM Test")
    disk("start", dsk, "DM Test")
    shots = ["at %d shot %s.png" % (t, os.path.join(S, "%s-%03d-" % (tag, t))) for t in range(80, 126)]
    sc = os.path.join(T, tag + ".txt")
    with open(sc, "w") as f:
        f.write("\n".join(["at 68 key enter", "at 80 key enter"] + shots
                          + ["at 170 shot %s.png" % os.path.join(S, tag + "-end-"), "end 171"]) + "\n")
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, sc, "--machine", "coco3", "--", "-ram", "512",
                    "-tv-input", "rgb"], check=True, **Q)
    seen = False
    for t in range(80, 126):
        im = Image.open(os.path.join(S, "%s-%03d-1.png" % (tag, t))).convert("RGB")
        px = [im.getpixel((500, int(im.height * y))) for y in (0.15, 0.45, 0.70)]
        seen |= (px[0][0] > 200 > px[0][1] + 100 and px[1][1] > 200 and px[1][0] < 60
                 and px[2][2] > 200 and px[2][0] < 60 and px[2][1] < 60)
    say("%s: 320 x 225 x 16, the three bands" % tag, seen)
    im = Image.open(os.path.join(S, tag + "-end-1.png")).convert("L")
    bar = im.crop((64, 46, 576, 66))
    say("%s: back on the deskTop (its menu bar)" % tag, sum(bar.histogram()[201:]) > 0.6 * bar.width * bar.height)
shutil.rmtree(T, ignore_errors=True)
print("check_gime24: %d failed" % bad)
sys.exit(bad != 0)
