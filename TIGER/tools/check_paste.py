#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_paste.py - cut, copy and paste of files on the deskTop, in XRoar, on a
HyFS drive whose free space is in pieces. Afterwards every file is compared and
the volume checked. From TIGER/, about two minutes a machine.
  files    one cut and pasted into a folder, one pasted where it is ("copy of"),
           one copied into a folder; a folder with folders in it thrown away and
           deleted alone from the Trash
  folders  a
           folder copied into another; one cut and pasted onto the start disk,
           and from there back. The copies are in many
           pieces: File Copy spoilt the volume then, before 2026-12-29
  tools/check_paste.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import random
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
START = "100 type AL|104 key enter|135 key enter|160 key enter|200 point 234 92|200.3 dclick|226 ckey slash|"
# the top folder: System Applications USER AA / BB CC DD F
FILES = START + """243 point 72 83|243.3 click|250 ckey x|256 shot cut|257 point 168 50|257.3 dclick|285 ckey v|315 shot moved
316 ckey slash|335 point 72 83|335.3 click|341 ckey c|347 ckey v|385 shot copyof
386 point 72 83|386.3 click|391 ckey c|397 point 168 50|397.3 dclick|425 ckey v|475 shot copied
476 ckey slash|495 point 24 83|495.3 click|500 ckey k|530 point 222 168|530.3 dclick|565 shot trash
566 point 24 50|566.3 click|572 ckey k|585 shot sure|586 point 80 116|586.5 click|640 shot gone"""
FOLDERS = START + """243 point 24 83|243.3 click|250 ckey c|256 point 168 50|256.3 dclick|285 ckey v|375 shot copied
376 ckey slash|395 point 24 83|395.3 click|401 ckey x|407 point 234 26|407.3 dclick|440 ckey slash|465 ckey v|590 shot floppy
592 point 139 76|592.3 click|600 ckey x|608 point 234 92|608.3 dclick|640 ckey slash|660 shot back
661 ckey v|800 shot moved"""

# the same on a stock 64K, where two windows take their time
SLOW = START + """243 point 24 83|243.3 click|250 ckey c|258 point 168 50|258.3 dclick|290 ckey v|440 shot copied
442 ckey slash|470 point 24 83|470.3 click|478 ckey x|486 point 234 26|486.3 dclick|600 ckey slash|680 ckey v|980 shot floppy
982 point 139 76|982.3 click|995 ckey x|1010 point 234 92|1010.3 dclick|1120 ckey slash|1200 shot back
1202 ckey v|1500 shot moved"""

def drive(path):
    """the hard drive: folders, files, and room in pieces -> {name: bytes}"""
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                    "--drives", "1,0,0,0", path], **Q)
    v = hyfs.Volume(bytearray(open(path, "rb").read()))
    r = random.Random(4)
    have = {}
    for p in ("/AA", "/BB", "/BB/IN", "/BB/IN/DEEP"):
        v.mkdir(p)
    for p, n in (("/BB/ONE", 700), ("/BB/IN/TWO", 5000), ("/BB/IN/DEEP/THREE", 300), ("/CC", 9000), ("/DD", 3000)):
        have[p] = bytes(r.randrange(32, 127) for _ in range(n))
        v.put(p, have[p])
    v.mkdir("/F")
    for i in range(90):
        v.put("/F/f%02d" % i, b"x" * 200)
    for i in range(0, 90, 2):           # (every second one deleted, their sectors as TIGER leaves them: no
        a = v.walk("/F/f%02d" % i)      #  descriptor's mark)
        c = list(v.all_clusters(a))
        v.remove("/F/f%02d" % i)
        for st, n in c:
            for k in range(st, st + n):
                if not v.used(k):
                    v.wr(v.c_lsn(k), bytes(256))
    assert not list(v.check())
    open(path, "wb").write(v.img)
    return have


def tree(v, p="/"):
    out = {}
    for e in v.entries(v.walk(p) if p != "/" else v.root):
        q = p.rstrip("/") + "/" + e[0].decode()
        if q in ("/System", "/Applications", "/User", "/F"):
            continue
        if e[2] == hyfs.K_FOLDER:
            out[q] = None
            out.update(tree(v, q))
        else:
            out[q] = v.get(q)
    return out


def run(mach, what, steps):
    t = tempfile.mkdtemp(prefix="paste")
    hd, fd = os.path.join(t, "h.vhd"), os.path.join(t, "f.dsk")
    have = drive(hd)
    shutil.copy(B + "tigerhdlaunch720.dsk", fd)          # (--keep writes both back)
    s = steps.replace("\n", "|").replace("shot ", "shot " + os.path.join(SH or t, mach + "_")).split("|")
    s = [x + ".png" if " shot " in x else x for x in s]
    end = max(float(x.split()[0]) for x in s) + 2
    with open(os.path.join(t, "s"), "w") as f:
        f.write("".join("at %s\n" % x for x in s) + "end %d\n" % end)
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", fd, os.path.join(t, "s"), "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    bad = list(v.check())
    if bad:
        return bad
    want = {"/.Trash": None, "/AA": None}
    bb = {p[3:]: d for p, d in have.items() if p.startswith("/BB/")}
    if what == "files":
        want.update({"/AA/CC": have["/CC"], "/DD": have["/DD"], "/copy of DD": have["/DD"], "/AA/DD": have["/DD"]})
    else:
        want.update({"/CC": have["/CC"], "/DD": have["/DD"]})
        for top in ("/AA/BB", "/BB"):
            want.update({top: None, top + "/IN": None, top + "/IN/DEEP": None})
            want.update({top + p: d for p, d in bb.items()})
    got = tree(v)
    for p in sorted(set(want) | set(got)):
        if p not in got:
            bad.append("missing: " + p)
        elif p not in want:
            bad.append("should not be there: " + p)
        elif want[p] != got[p]:
            bad.append("not the same: " + p)
    return bad


rc = 0
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    for w, st in (("files", FILES), ("folders", FOLDERS)):
        if m == "stock" and w == "folders":
            st = SLOW
        b = run(m, w, st)
        print("check_paste: %s, %s: %s" % (m, w, "ok" if not b else "; ".join(b[:6])))
        rc |= bool(b)
sys.exit(rc)
