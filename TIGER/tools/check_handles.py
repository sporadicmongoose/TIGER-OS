#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_handles.py - "Handle Test" (apps/fhtest.asm) in XRoar, started from a
720K disk and from a HyFS hard drive: its own answer, then the disk itself read
here: the files' bytes, the volume sound. From TIGER/, after make.
  tools/check_handles.py [stock|mooh|coco3] [rbf|hyfs] [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402
import rbf                                              # noqa: E402

B = "build/coco2/"
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}
subprocess.run(["make", "-s"] + [B + n for n in ("tigertest.dsk", "system.dsk", "tigerhdlaunch720.dsk")], check=True, **Q)     # (never old ones)
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
BIG = bytearray((7 * n + 13 * i) & 255 for n in range(40) for i in range(300))
BIG[5115:5122] = b"HANDLES"
WANT = {"/HTEST/big": bytes(BIG[:7000]), "/HTEST/Sub/moved": b"Written by handles.\r"}
WANT.update(("/HTEST/Fb/Fa/" + c, c.encode()) for c in "pqr")


def one(m, fs):
    t = tempfile.mkdtemp(prefix="fh")
    dsk, env, bad = t + "/d.dsk", dict(os.environ), []
    if fs == "hyfs":
        hd = t + "/h.vhd"
        subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                        "--apps", B + "tigertest.dsk", "--drives", "1,0,0,0", hd], check=True, **Q)
        v = hyfs.Volume(bytearray(open(hd, "rb").read()))
        v.put("/Autostart", b"Handle Test\r")
        open(hd, "wb").write(v.img)
        env["IDEHD"] = hd
        shutil.copy(B + "tigerhdlaunch720.dsk", dsk)
        keys, end = ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)], 420
    else:
        shutil.copy(B + "tigertest.dsk", dsk)
        for n in ("Chess", "TigerPAINT", "Solitaire", "Music", "Calculator", "Print Check", "Math Test"):
            subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", dsk, "Applications/" + n], **Q)
        subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "start", dsk, "Handle Test"], check=True, **Q)
        keys, end = ["at 80 key enter", "at 100 key enter"], 330
    open(t + "/s", "w").write("\n".join(keys + ["at %d ram %s/r" % (end - 2, t), "at %d shot %s/p" % (end - 1, t),
                                                "end %d" % end, ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, t + "/s", "--keep"] + M[m], env=env, check=True, **Q)
    r = open(t + "/r", "rb").read()
    i = r.find(b"FHT!")
    if i < 0:
        bad.append("it did not start")
    elif r[i + 4] != 1:
        bad.append("step %d, error %d%s" % (r[i + 5], r[i + 6] << 8 | r[i + 7], "" if r[i + 4] else " (still at it)"))
    if S:
        shutil.copy(t + "/p1", os.path.join(S, "handles-%s-%s.png" % (m, fs)))
    if fs == "hyfs":
        v = hyfs.Volume(bytearray(open(hd, "rb").read()))
        bad += v.check()[:4]
        get = v.get
    else:
        d = rbf.Disk(dsk)
        get = lambda p: d.read(d.lookup(p))[0]           # noqa: E731
    for p, w in WANT.items():
        try:
            g = bytes(get(p))
        except (SystemExit, Exception) as e:             # noqa: B014
            bad.append("%s: %s" % (p, e or type(e).__name__))
            continue
        if g != w:
            bad.append("%s: %d bytes, not the %d written" % (p, len(g), len(w)))
    if not bad:
        shutil.rmtree(t)
    print("check_handles: %-6s %-5s %s" % (m, fs, "; ".join(bad) + "  (" + t + ")" if bad else "ok"), flush=True)
    return bool(bad)


ms = [a for a in sys.argv[1:] if a in M] or list(M)
fss = [a for a in sys.argv[1:] if a in ("rbf", "hyfs")] or ["rbf", "hyfs"]
sys.exit(any([one(m, f) for m in ms for f in fss]))
