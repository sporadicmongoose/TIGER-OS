#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_banks.py - programs in banks (tools/mkprog.py; docs/virtual-memory.md
section 16) in XRoar: TigerPAINT and Chess, divided, against the same programs
whole: the start, a menu, a file box, a chess move and its answer must look the
same, on a stock 64K and a MOOH from the floppy and on a stock 64K from a HyFS
hard drive. Then TigerPAINT with no "VM Core" on the disk: it must say so.
From TIGER/. About five minutes.   tools/check_banks.py [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageChops

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
T = tempfile.mkdtemp(prefix="banks")
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else T
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
APPS = ("TigerPAINT", "Chess")
subprocess.run(["make", "-s"] + [B + n for n in ("banktest.dsk", "tiger360.dsk", "tigerhdlaunch360.dsk")]
               + [B + "%s.mod" % a.lower() for a in APPS], check=True, **Q)


def disk(*a):
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py"] + list(a), check=True, **Q)


BANK, WHOLE = B + "banktest.dsk", os.path.join(T, "whole.dsk")
shutil.copy(BANK, WHOLE)
for app in APPS:
    disk("put", WHOLE, B + app.lower() + ".mod", app)
STEPS = {"TigerPAINT": [("", "a", 0), ("20 6", "b", 25), ("20 28", "c", 50)],
         "Chess": [("", "a", 0), ("116 153", None, 12), ("116 121", "b", 170), ("24 6", "c", 25)]}
bad = 0


def say(what, ok):
    global bad
    bad += not ok
    print("check_banks: %-58s %s" % (what, "ok" if ok else "FAILED"))


def run(app, src, where, tag):
    env, t = dict(os.environ), 330
    if where == "hyfs":
        hd = os.path.join(T, tag + ".vhd")
        subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "tiger360.dsk",
                        "--apps", src, "--drives", "1,0,0,0", hd], check=True, **Q)
        v = hyfs.Volume(bytearray(open(hd, "rb").read()))
        v.put("/Autostart", app.encode() + b"\r")
        open(hd, "wb").write(v.img)
        env["IDEHD"], dsk = hd, B + "tigerhdlaunch360.dsk"
        lines = ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)]
    else:
        dsk = os.path.join(T, tag + ".dsk")
        shutil.copy(src, dsk)
        disk("start", dsk, app)
        lines = ["at 100 key enter", "at 140 key enter"]
    shots = {}
    for at, name, wait in STEPS[app]:
        if at:
            lines += ["at %d point %s" % (t, at), "at %.1f click" % (t + 0.3)]
        t += 2 + wait
        if name:                                # (XRoar puts a 1 before the end)
            f = os.path.join(S, "%s%s.png" % (tag, name))
            lines.append("at %d shot %s" % (t, f))
            shots[name] = f[:-4] + "1.png"
        t += 2
    open(os.path.join(T, "s"), "w").write("\n".join(lines + ["end %d" % (t + 2), ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, os.path.join(T, "s")]
                   + (["--mooh"] if where == "mooh" else []), env=env, check=True, **Q)
    return {k: Image.open(f if os.path.exists(f) else f[:-5] + ".png").convert("RGB") for k, f in shots.items()}


SAYS = {"stock": "stock 64K", "mooh": "MOOH", "hyfs": "stock 64K, HyFS drive"}
for app in APPS:
    for where in ("stock", "mooh") + (("hyfs",) if app == "TigerPAINT" else ()):
        x, y = run(app, BANK, where, "b" + app + where), run(app, WHOLE, where, "w" + app + where)
        same = [k for k in y if ImageChops.difference(x[k], y[k]).getbbox() is None]
        moved = len({im.tobytes() for im in y.values()}) == len(y)      # (each step did something)
        say("%s in banks as whole, %s (%d of %d)" % (app, SAYS[where], len(same), len(y)),
            moved and len(same) == len(y))
none = os.path.join(T, "nocore.dsk")
shutil.copy(BANK, none)
disk("delete", none, "System/VM Core")
im = run("TigerPAINT", none, "stock", "none")
box = im["a"].crop((160, 150, 480, 330))
say("no VM Core on the disk: a box says so", 2 <= len(box.getcolors(100000) or [0] * 9) <= 4
    and im["a"].tobytes() != run("TigerPAINT", BANK, "stock", "again")["a"].tobytes())
sys.exit(bad != 0)
