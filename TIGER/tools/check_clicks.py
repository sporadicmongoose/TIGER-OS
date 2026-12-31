#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_clicks.py - no click lost and none made up, in XRoar on a HyFS system
drive: two clicks 1.2 s apart on a song in the deskTop's window only choose it;
a double click on it made while the deskTop still draws an earlier choice opens
it, and so does one at rest (Music's box, as it has no sound device). From
TIGER/, about a minute a machine.
  tools/check_clicks.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import re
import subprocess
import sys
import tempfile

os.environ.setdefault("XRLATE", "161:30")            # (the first start: the account's folders are made)
sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
STEPS = """100 type AL|104 key enter|135 key enter|160 key enter|200 point 234 92|200.3 dclick
235 point 24 50|235.3 click|240 point 75 50|240.3 click|241.5 click|270 snap slow
275 point 24 50|275.3 click|275.55 point 75 50|275.6 dclick|315 snap busy|316 key enter
350 point 24 50|350.3 click|355 point 75 50|355.3 dclick|395 snap rest"""
WANT = {"slow": 0, "busy": 1, "rest": 1}


def run(mach):
    t = SH or tempfile.mkdtemp(prefix="clicks")
    hd = os.path.join(t, mach + ".vhd")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                    "--drives", "1,0,0,0", hd], **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))       # (the song in the folder that opens)
    v.put("/User/BACH.SNG", open("songs/BACH.SNG", "rb").read())
    open(hd, "wb").write(v.img)
    with open(os.path.join(t, "s"), "w") as f:
        for x in STEPS.replace("\n", "|").split("|"):
            if " snap " in x:
                at, n = x.split(" snap ")
                f.write("at %s shot %s\nat %s ram %s\n" % (at, os.path.join(t, mach + "_" + n), at, os.path.join(t, mach + "." + n)))
            else:
                f.write("at %s\n" % x)
        f.write("end 397\n")
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", os.path.join(t, "s")] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    db_on = next(int(m[1], 16) for m in (re.match(r"([0-9A-F]{4}) .*?\):\d+\s+db_on\s", x)
                                         for x in open(B + "kernal720.lst", errors="replace")) if m)
    bad = []
    for n, w in WANT.items():
        r = open(os.path.join(t, mach + "." + n), "rb").read()
        if (r[(0x70000 if len(r) > 0x10000 else 0) + db_on] != 0) != w:
            bad.append("%s: %s" % (n, "not opened" if w else "opened"))
    return bad


rc = 0
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk"], **Q)
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    e = run(m)
    rc |= bool(e)
    print("check_clicks: %s: %s" % (m, "; ".join(e) or "ok"))
sys.exit(rc)
