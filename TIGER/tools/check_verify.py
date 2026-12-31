#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_verify.py - Disk Utilities' Verify on a HyFS system drive, in XRoar
(apps/hycheck.inc): a Trash that holds itself, two files no folder names and
clusters marked used for nothing are repaired; the volume is then sound to
tools/hyfs.py, the files are in Lost Files, all others as they were. From
TIGER/, about a minute a machine; tools/test_hycheck.py has the random cases.
  tools/check_verify.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

os.environ.setdefault("XRLATE", "161:30")            # (the first start: the account's folders are made)
B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
STEPS = """100 type AL|104 key enter|135 key enter|160 key enter|196 point 8 186|196.3 click|203.2 point 40 125|203.7 click
235 point 122 52|235.3 click|300 shot found|305 point 79 127|305.3 click
380 shot repaired|381 key enter"""
TEXT = b"lost and found" * 100


def tree(v, a, path=""):
    out = {}
    for name, da, kind, *_ in v.entries(a):
        p = path + "/" + name.decode()
        if kind == hyfs.K_FOLDER:
            out.update(tree(v, da, p))
        else:
            out[p] = [v.read_record(da, r) for r in v.records(da)]
    return out


def run(mach):
    t = tempfile.mkdtemp(prefix="verify")
    hd = os.path.join(t, "h.vhd")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                    "--drives", "1,0,0,0", hd], **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    was = tree(v, v.root)
    v.makedirs("/.Trash")
    v.put("/.Trash/Bin", TEXT)
    v.put("/USER/LOST", TEXT)
    tr, us = v.walk("/.Trash"), v.walk("/USER")
    v.repair_entries(tr, [(e[0], tr, hyfs.K_FOLDER) + tuple(e[3:]) if e[0] == b"Bin" else e for e in v.entries(tr)])
    v.repair_entries(us, [e for e in v.entries(us) if e[0] != b"LOST"])
    s = v.rd(v.z_map + v.z_groups - 1)
    s[200] |= 0x3C
    v.wr(v.z_map + v.z_groups - 1, s)
    open(hd, "wb").write(v.img)
    with open(os.path.join(t, "s"), "w") as f:
        steps = STEPS.replace("\n", "|").replace("shot ", "shot " + os.path.join(SH or t, mach + "_")).split("|")
        f.write("".join("at %s\n" % x for x in steps) + "end 400\n")
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", os.path.join(t, "s"), "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    bad = list(v.check())[:4]
    if bad:
        return bad
    now = tree(v, v.root)
    if [now.get("/Lost Files/Found %d" % n, [0])[0] for n in (1, 2)] != [TEXT, TEXT]:
        bad.append("the lost files are not in Lost Files")
    # (TIGER writes its settings as it starts)
    bad += ["%s has changed" % p for p in was if now.get(p) != was[p] and "TIGER" not in p][:4]
    return bad


rc = 0
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk"], **Q)
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    e = run(m)
    rc |= bool(e)
    print("check_verify: %s: %s" % (m, "; ".join(e) or "ok"))
sys.exit(rc)
