#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_drawtest.py - Draw Test (apps/drawtest.asm) in XRoar on a stock 64K, a
MOOH and a Color Computer 3 with 512K and 128K (2026-12-29): both its pictures
must be the same, dot by dot, as on the stock machine. There all libraries are
in the pool; on the others they are in blocks of extended RAM, seen through one
window, where one library's buffer can be hidden from another (a copy came out
garbled). From TIGER/. (Set Up comes at about 70 s: a key before that is lost.) About three minutes.  tools/check_drawtest.py [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageChops

B = "build/coco2/"
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else tempfile.mkdtemp(prefix="drawtest")
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(["make", "-s", B + "tigertest.dsk"], check=True, **Q)
D = os.path.join(S, "t.dsk")
shutil.copy(B + "tigertest.dsk", D)
subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "start", D, "Draw Test"], check=True, **Q)
MACH = {"stock 64K": [], "MOOH": ["--mooh"], "Color Computer 3, 512K": ["--machine", "coco3", "--", "-ram", "512"],
        "Color Computer 3, 128K": ["--machine", "coco3", "--", "-ram", "128"]}
run = []
for n, more in enumerate(MACH.values()):
    sc = os.path.join(S, "%d.txt" % n)
    with open(sc, "w") as f:
        f.write("at 76 key enter\nat 110 key enter\nat 210 shot %s/a%d-\nat 211 key x\nat 260 shot %s/b%d-\nend 261\n" % (S, n, S, n))
    run.append(subprocess.Popen([sys.executable, "tools/xrdev.py", D, sc] + more, **Q))
for p in run:
    p.wait()


def pic(k, n):
    im = Image.open("%s/%s%d-1" % (S, k, n)).convert("L").point(lambda v: 255 * (v > 128))
    return im.crop((64, 40, 576, 440))


bad = 0
for n, name in enumerate(MACH):
    for k in "ab":
        a, b = pic(k, 0), pic(k, n)
        # (a Color Computer 3's picture is a line or two higher)
        d = min(ImageChops.difference(ImageChops.offset(b, 0, dy), a).crop((8, 20, 504, 380)).histogram()[255] for dy in range(-6, 7))
        ink = a.histogram()[0]
        ok = d == 0 and ink > 5000
        bad += not ok
        print("check_drawtest: %-24s picture %s: %s" % (name, k, "ok" if ok else "%d dots differ" % d))
print("check_drawtest: %d failed" % bad)
sys.exit(bad != 0)
