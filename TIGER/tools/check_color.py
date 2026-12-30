#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_color.py - a hard drive with a color screen chosen (vidCfg 5: 320 x 225 x 16,
6: 640 x 225 x 4, 7 and 8: the same with 200 rows) must reach the deskTop on a Color Computer 3 in XRoar, started from
the launch floppy and by Thistle, from HyFS and from RBF. (2026-12-30: from the launch
floppy the drive's driver lay where the screen's drawing part keeps its own.)
From TIGER/. About five minutes.   tools/check_color.py [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

B = "build/coco2/"
T = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else tempfile.mkdtemp(prefix="color")
CASES = [(5, "launch", "plain"), (5, "launch", "hy"), (5, "thistle", "hy"), (6, "launch", "plain"),
         (5, "launch", "rbf"), (6, "thistle", "rbf"), (6, "launch", "rbf"),
         (6, "launch", "hy"), (7, "thistle", "hy"), (8, "launch", "hy")]
subprocess.run(["make", "-s"] + [B + n for n in ("system.dsk", "tigerhdlaunch720.dsk", "thistle.dsk", "tigerhy.vhd",
                                                "tigerhd.vhd")], check=True, stdout=subprocess.DEVNULL)


def start(i, cfg, how, img):
    f = os.path.join(T, "c%d" % i)
    hd = f + ".vhd"
    if img == "plain":
        subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                        "--drives", "1,0,0,0", hd], check=True, capture_output=True)
    else:
        shutil.copy(B + ("tigerhy.vhd" if img == "hy" else "tigerhd.vhd"), hd)
    shutil.copy(B + ("tigerhdlaunch720.dsk" if how == "launch" else "thistle.dsk"), f + ".dsk")

    def go(lines):
        open(f + ".s", "w").write("\n".join(lines) + "\n")
        subprocess.run([sys.executable, "tools/xrdev.py", f + ".dsk", f + ".s", "--machine", "coco3", "--keep"],
                       env=dict(os.environ, IDEHD=hd), check=True, capture_output=True)
    if how == "launch":                         # Set Up first, then the screen in TIGER Prefs
        go(["at 130 type AL"] + ["at %d key enter" % t for t in (134, 165, 190)] + ["end 262"])
    else:
        go(["at %d key enter" % t for t in (60, 100, 135, 175)] + ["end 262"])
    b, n, at = bytearray(open(hd, "rb").read()), 0, -1
    while (at := b.find(b"\x54\x02", at + 1)) >= 0:
        if at % 256 == 0 and b[at + 24] <= 6:
            b[at + 24], n = cfg, n + 1
    open(hd, "wb").write(b)
    go(["at 60 key enter", "at 100 key enter", "at 260 shot " + f + "_", "end 261"])
    im = Image.open(f + "_1").convert("L")      # the task bar (2026-12-30), white across the foot; a box over the
    row = max(([im.getpixel((x, y)) for x in range(im.width)] for y in range(400, 470)),    # desk: grey
              key=lambda r: sum(p > 200 for p in r))
    ok = n > 0 and im.size == (640, 480) and sum(p > 200 for p in row) > 600
    print("check_color: screen %d, %-7s, %-5s: %s" % (cfg, how, img, "ok" if ok else "FAILED"), flush=True)
    return ok


with ThreadPoolExecutor(3) as ex:
    bad = sum(not r for r in ex.map(lambda a: start(a[0], *a[1]), enumerate(CASES)))
print("check_color: %d failed" % bad)
sys.exit(bad > 0)
