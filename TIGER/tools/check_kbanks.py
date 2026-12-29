#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_kbanks.py - TIGER started from a HyFS drive with the Kernal's banks
(docs/hyfs.md), in XRoar, to the deskTop:
  banks   four of the modules the start needs are taken off the drive: they can
          only come from the banks
  old     the banks are another Kernal's (and full of rubbish): the files count
  none    a drive without banks
Each time the volume must be sound, and the banks as they were. From TIGER/.
  tools/check_kbanks.py [stock] [mooh] [coco3] [--shots DIR]"""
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
GONE = ("I/O Manager", "Drivers", "HyFS", "Kernal Part 2")
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "thistle.dsk"], check=True, stdout=subprocess.DEVNULL)

o = subprocess.run([sys.executable, "tools/ksyms.py", B + "kernal720.lst", "bv_fs"], capture_output=True, text=True).stdout
BV_FS = int(re.search(r"\$(\w+)", o)[1], 16)


def take(v, fa, names):
    """the files of these names taken away, in every folder; how many"""
    n = 0
    ents = v.entries(fa)
    for e in ents:
        if e[2] == hyfs.K_FOLDER:
            n += take(v, e[1], names)
    keep = [e for e in ents if e[2] == hyfs.K_FOLDER or e[0].decode("latin-1") not in names]
    for e in ents:
        if e not in keep:
            v.free(v.all_clusters(e[1]))
            v.wr(v.c_lsn(e[1]), bytearray(256))
            n += 1
    if len(keep) < len(ents):
        v._set_entries(fa, keep)
    return n


def run(mach, how):
    t = tempfile.mkdtemp(prefix="kbanks")
    hd, dsk = os.path.join(t, "h.vhd"), os.path.join(t, "t.dsk")
    shutil.copy(B + "thistle.dsk", dsk)
    v = hyfs.Volume(bytearray(open(B + "tigerhy.vhd", "rb").read()))
    if how == "banks":
        n = take(v, v.root, GONE)
        if n != len(GONE):
            return ["%d of %d files taken away" % (n, len(GONE))]
    elif how == "old":
        b = bytearray(b"\x3F" * 8192)
        b[:256] = v.bank(0)[:256]
        b[4:12] = b"0.2.1\0\0\0"
        v.bank(0, b)
        for k in range(1, 16):
            v.bank(k, b"\x3F" * 8192)
    else:
        v.h[0x30:0x36] = bytes(6)
        v.write_header()
        v.img[-256:] = bytes(256)
    bad = list(v.check())
    was = bytes(v.img[v.sectors * 256:])
    open(hd, "wb").write(v.img)
    s = ["at 95 type AL"] + ["at %d key enter" % n for n in (99, 125, 150)]
    s += ["at 210 shot " + os.path.join(SH or t, mach + "-" + how), "at 210 ram " + os.path.join(t, "ram"), "end 211", ""]
    open(os.path.join(t, "s"), "w").write("\n".join(s))
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, os.path.join(t, "s"), "--keep"] + more, check=True,
                   env=dict(os.environ, IDEHD=hd), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r = open(os.path.join(t, "ram"), "rb").read()
    if b"DESK TO" not in r:
        bad.append("no deskTop in memory")
    r = r[0x70000:] if len(r) > 300000 else r[-65536:]
    fs = r[BV_FS] * 256 + r[BV_FS + 1]
    if not 0x6000 <= fs < 0x8000:                       # (the starter's: the pool's bottom)
        bad.append("HyFS's table at $%04X: the module isn't in" % fs)
    d = bytearray(open(hd, "rb").read())
    v = hyfs.Volume(d)
    bad += v.check()
    if bytes(d[v.sectors * 256:]) != was:
        bad.append("the banks were changed")
    return bad


rc = 0
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    for h in ("banks", "old", "none"):
        b = run(m, h)
        print("check_kbanks: %-6s %-6s %s" % (m, h, "; ".join(b) or "ok"), flush=True)
        rc |= bool(b)
sys.exit(rc)
