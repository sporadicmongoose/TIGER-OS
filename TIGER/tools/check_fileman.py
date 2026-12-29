#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_fileman.py - the deskTop's file menu on a HyFS system drive, in XRoar:
a file duplicated, the same again (the name is taken: refused), a file into
the Trash (the folder's first one: its block was overwritten as data, before
2026-12-28), a new folder, and that file alone deleted from the Trash (refused on
a stock 64K before 2026-12-29: "not enough room"). Then the volume is checked. From TIGER/, about a
minute a machine.
  tools/check_fileman.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
STEPS = """100 type AL|104 key enter|135 key enter|160 key enter|200 point 234 92|200.3 dclick
228 ckey slash|252 point 120 50|252.3 dclick
285 point 24 50|285.3 click|290 ckey h|308 key enter|344 shot dup
350 point 24 50|350.3 click|354 ckey h|370 key enter|394 shot taken|396 key enter
425 point 24 50|425.3 click|430 ckey x|455 shot trash
460 ckey u|476 type NEW|478 key enter|510 shot folder
511 point 222 168|511.3 dclick|545 point 24 50|545.3 click|549 point 80 5|549.3 click|556.9 point 74 28|557.4 click
573 shot sure|573.3 point 80 116|574 click|600 shot deleted"""


def run(mach):
    t = tempfile.mkdtemp(prefix="fileman")
    hd = os.path.join(t, "h.vhd")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                    "--drives", "1,0,0,0", hd], **Q)
    s = STEPS.replace("\n", "|").replace("shot ", "shot " + os.path.join(SH or t, mach + "_")).split("|")
    with open(os.path.join(t, "s"), "w") as f:
        f.write("".join("at %s\n" % x for x in s) + "end 602\n")
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    before = hyfs.Volume(bytearray(open(hd, "rb").read()))
    first = before.entries(before.walk("/USER"))[0][0]
    text = before.get("/USER/" + first.decode())
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", os.path.join(t, "s"), "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    bad = list(v.check())
    if bad:
        return bad
    here = [e[0] for e in v.entries(v.walk("/USER"))]
    trash = [e[0] for e in v.entries(v.walk("/.Trash"))]
    copy = [n for n in here if n.startswith(b"Copy ")]
    if len(copy) != 1:
        bad.append("copies: %s" % copy)
    elif v.get("/USER/" + copy[0].decode())[256:] != text[256:]:
        bad.append("the copy is not the same")
    if first in here or trash:
        bad.append("not deleted by way of the Trash: %s, %s" % (here, trash))
    if b"NEW" not in here:
        bad.append("no new folder")
    return bad


rc = 0
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk"], **Q)
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    e = run(m)
    rc |= bool(e)
    print("check_fileman: %s: %s" % (m, "; ".join(e) or "ok"))
sys.exit(rc)
