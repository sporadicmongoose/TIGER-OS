#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_hystart.py - TIGER started from a HyFS hard drive by itself (Thistle's
disk in drive 0, build/coco2/tigerhy.vhd), in XRoar, to the deskTop: the HyFS
module has taken over from the starter's reader (drivers/hystart.asm), whose
pages are free again, the volume is sound, and the first account has its folders
with the samples of System/Examples in them (apps/accounts.inc). From TIGER/.
  tools/check_hystart.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "thistle.dsk"], check=True, stdout=subprocess.DEVNULL)
o = subprocess.run([sys.executable, "tools/ksyms.py", B + "kernal720.lst", "bv_fs"], capture_output=True, text=True).stdout
BV_FS = int(re.search(r"\$(\w+)", o)[1], 16)


def run(mach):
    t = tempfile.mkdtemp(prefix="hystart")
    hd, dsk = os.path.join(t, "h.vhd"), os.path.join(t, "t.dsk")
    shutil.copy(B + "tigerhy.vhd", hd)
    shutil.copy(B + "thistle.dsk", dsk)
    s = ["at 95 type AL"] + ["at %d key enter" % n for n in (99, 125, 150)]
    s += ["at 210 shot " + os.path.join(SH or t, mach), "at 210 ram " + os.path.join(t, "ram"), "end 211", ""]
    open(os.path.join(t, "s"), "w").write("\n".join(s))
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, os.path.join(t, "s"), "--keep"] + more, check=True,
                   env=dict(os.environ, IDEHD=hd), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r = open(os.path.join(t, "ram"), "rb").read()
    r = r[0x70000:] if len(r) > 300000 else r[-65536:]
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    bad = list(v.check())
    try:
        for f in ("Documents", "Pictures", "Downloads"):
            v.walk("/User/AL/" + f)
        if v.read_record(v.walk("/User/AL/Music/BACH.SNG")) != open("songs/BACH.SNG", "rb").read():
            bad.append("the sample song differs")
    except hyfs.HyFSError as e:
        bad.append("AL's home: %s" % e)
    fs = r[BV_FS] * 256 + r[BV_FS + 1]
    if not 0x6000 <= fs < 0x8000:                       # (the starter's: the pool's bottom)
        bad.append("HyFS's table at $%04X: the module isn't in" % fs)
    if "DESK TOP".encode()[:-1] not in r:
        bad.append("no deskTop in memory")
    return bad


rc = 0
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    b = run(m)
    print("check_hystart: %-6s %s" % (m, "; ".join(b) or "ok"), flush=True)
    rc |= bool(b)
sys.exit(rc)
