#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_files.py - files changed on a HyFS system drive from the deskTop, in
XRoar: one dropped on a folder, one on the Trash; then the volume is checked.
On a stock 64K the deskTop's pages are lent for it (drivers/hyborrow.asm).
From TIGER/. About a minute a machine.
  tools/check_files.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk"], **Q)
AT, FOLDER, TRASH = (28, 83), (171, 51), (235, 167)     # the first file, where it is dropped


def drag(t, a, b):
    out = ["at %.2f mdown" % (t + 0.4), "at %.2f mup" % (t + 4)]
    for k in range(115):
        f = min(1, max(0, (k * 0.04 - 1.2) / 1.8))
        out.append("at %.2f point %d %d" % (t + k * 0.04, a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    return out


def run(mach):
    t = tempfile.mkdtemp(prefix="files")
    hd = os.path.join(t, "h.vhd")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--hyfs", "--system", B + "system.dsk", "--drives", "1,0,0,0", hd], **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    v.mkdir("/AA")
    v.put("/BB", b"a small file\r" * 8)
    v.put("/CC", b"another\r" * 40)
    open(hd, "wb").write(v.img)
    s = ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190, 225)]
    s += drag(258, AT, FOLDER) + drag(310, AT, TRASH) + ["at %d shot %s" % (n, os.path.join(SH or t, mach + str(n))) for n in (305, 360)]
    s.sort(key=lambda x: float(x.split()[1]))
    open(os.path.join(t, "s"), "w").write("\n".join(s + ["end 361", ""]))
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", os.path.join(t, "s"), "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    bad = list(v.check())

    def names(p):
        return {e[0] for e in v.entries(v.walk(p) if p != "/" else v.root)}
    top, moved, gone = names("/"), names("/AA"), names("/.Trash")
    if {b"BB", b"CC"} & top or (moved | gone) != {b"BB", b"CC"} or not moved <= {b"BB"} | {b"CC"} or not gone:
        bad.append("the top folder %s, AA %s, the Trash %s" % (sorted(top), sorted(moved), sorted(gone)))
    return bad


rc = 0
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    for go in range(3):                 # (a drag can miss: the pointer is put there while TIGER moves it)
        e = run(m)
        if not e or any("the top folder" not in x for x in e):
            break
    rc |= bool(e)
    print("check_files: %s: %s" % (m, "; ".join(e) or "ok"))
sys.exit(rc)
