#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_card.py - a graphics card takes over calls of a program that knows
nothing of it (include/tigergl.inc, 2026-12-30), on a Color Computer 3 in XRoar:
Boing Ball 3 by itself, then the same file started by Card Test, whose card
counts DM_BLIT and has a palette of its own. The ball must be red, then blue
and as large, and the blits counted. From TIGER/, after make.
  tools/check_card.py [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def one(app):
    t = tempfile.mkdtemp(prefix="card")
    d = t + "/a.dsk"
    shutil.copy(B + "tigertest.dsk", d)
    for n in ("Chess", "Solitaire", "Music", "Calculator", "Print Check", "Math Test"):     # (room)
        subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", d, "Applications/" + n],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "put", d, B + "boing3.mod", "Boing Ball 3"], **Q)
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk", "--apps", d,
                    "--drives", "1,0,0,0", t + "/h.vhd"], **Q)
    v = hyfs.Volume(bytearray(open(t + "/h.vhd", "rb").read()))
    v.put("/Autostart", app.encode() + b"\r")
    open(t + "/h.vhd", "wb").write(v.img)
    shutil.copy(B + "tigerhdlaunch720.dsk", t + "/t.dsk")
    open(t + "/s", "w").write("at 130 type AL\nat 134 key enter\nat 165 key enter\nat 190 key enter\n"
                              "at 300 ram %s/q\nat 310 shot %s/w\nat 310.5 ram %s/r\nend 312\n" % (t, t, t))
    subprocess.run([sys.executable, "tools/xrdev.py", t + "/t.dsk", t + "/s", "--keep", "--machine", "coco3", "--", "-tv-input",
                    "rgb"],
                   env=dict(os.environ, IDEHD=t + "/h.vhd"), **Q)
    f = t + "/w1"
    im = Image.open(f).convert("RGB")
    n = [0, 0]
    for r, g, b in im.get_flattened_data() if hasattr(im, 'get_flattened_data') else im.getdata():
        n[0] += r > 150 and b < 90 and g < 90
        n[1] += b > 150 and r < 90 and g < 90
    m = []
    for k in "qr":
        r = open(t + "/" + k, "rb").read()[-65536:]
        p = [p for p in range(0x2800, 0x7D00, 256) if r[p:p + 4] == b"GL\1\x18"]        # (glPage is 0 while the
        m.append(r[p[0] + 4] << 8 | r[p[0] + 5] if p else None)                         # software does a part)
    if SH:
        shutil.copy(f, "%s/%s.png" % (SH, app.replace(" ", "")))
    shutil.rmtree(t)
    return n, m


a, ca = one("Boing Ball 3")
b, cb = one("Card Test")
print("by itself: red %d, blue %d dots, card %s; with the card: red %d, blue %d, blits %s" % (*a, ca, *b, cb))
ok = (a[0] > 2000 and a[1] < a[0] / 10 and ca == [None, None] and b[1] > a[0] * .8 and b[0] < b[1] / 10
      and None not in cb and cb[0] < cb[1])
print("check_card:", "ok" if ok else "FAILED")
sys.exit(not ok)
