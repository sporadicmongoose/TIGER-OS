#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_banks.py - programs in banks (tools/mkprog.py; docs/virtual-memory.md
section 16) in XRoar: TigerPAINT and Chess, divided, against the same programs
whole: the start, a menu, a file box, a chess move and its answer must look the
same, on a stock 64K and a MOOH from the floppy and on a stock 64K from a HyFS
hard drive. Then TigerPAINT with no "VM Core" on the disk: it must say so. Then
the Calculator, divided, over the deskTop: opened, 78 typed, closed, and all it
brought let go; and the Task Manager, divided, over Solitaire, divided, on a stock
64K from HyFS: opened, closed, the table drawn again as it was.
From TIGER/. About ten minutes.   tools/check_banks.py [--shots DIR]"""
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
               + [B + "%s.mod" % a.lower() for a in APPS]
               + [B + "banks/%s.mod" % a for a in ("calc", "taskmgr")], check=True, **Q)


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


def press(t, at, held=0.4):                     # the pointer held there (it drifts back)
    n = int(held / 0.04) + 12
    return (["at %.2f point %s" % (t + k / 25, at) for k in range(n)]
            + ["at %.2f mdown" % (t + 0.3), "at %.2f mup" % (t + 0.3 + held)])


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
            lines += press(t, at)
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

# desk accessories
ACC = os.path.join(T, "acc.dsk")
shutil.copy(BANK, ACC)
disk("delete", ACC, "Applications/Commander")
disk("put", ACC, B + "banks/calc.mod", "Calculator", "--kind", "accessory")
disk("put", ACC, B + "banks/taskmgr.mod", "Task Manager", "--kind", "accessory", "--folder", "System")


def go(dsk, lines, *more, **env):
    open(os.path.join(T, "s"), "w").write("\n".join(lines + [""]))
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, os.path.join(T, "s")] + list(more),
                   env=dict(os.environ, **env), check=True, **Q)


def pic(name):
    return Image.open(os.path.join(S, name + "1.png")).convert("RGB")


def clean(ram):                                 # no VM handle, no code, SWI3 the Kernal's
    d = open(ram, "rb").read()
    d = d[0x70000:] if len(d) > 65536 else d
    return not any(d[0x91B8:0x91D8]) and d[0x8ED9] == 0 and d[0x100] == 0x7E and d[0x101] >= 0xC0


for where, more in (("stock", []), ("mooh", ["--mooh"]), ("cc3", ["--machine", "coco3"])):
    f = [os.path.join(S, "calc%s%s.png" % (where, k)) for k in "abc"]
    r = os.path.join(T, where + ".ram")
    for late in (0, 0.13, 0.27, 0.41):          # (a click can miss: the pointer is put there while
        go(ACC, ["at 100 key enter", "at 140 key enter", "at 248 shot " + f[0]] + press(250 + late, "6 6")  # TIGER moves it)
           + press(258 + late, "30 61") + ["at 300 key 7", "at 304 key 8", "at 320 shot " + f[1]]
           + press(321 + late, "184 37", 2) + ["at 380 shot " + f[2], "at 381 ram " + r + "0", "at 382 ram " + r, "end 383"], *more)
        im = [pic("calc%s%s" % (where, k)).crop((64, 262, 480, 430)) for k in "abc"]  # (below the pointer)
        if ImageChops.difference(im[0], im[1]).getbbox() is not None:
            break
    say("the Calculator in banks over the deskTop, " + dict(SAYS, cc3="Color Computer 3")[where],
        ImageChops.difference(im[0], im[1]).getbbox() is not None
        and ImageChops.difference(im[0], im[2]).getbbox() is None and clean(r))
SYS, HD = os.path.join(T, "sys.dsk"), os.path.join(T, "acc.vhd")
shutil.copy(B + "tiger360.dsk", SYS)
disk("delete", SYS, "System/Task Manager")
subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", SYS, "--apps", ACC,
                "--drives", "1,0,0,0", HD], check=True, **Q)
v = hyfs.Volume(bytearray(open(HD, "rb").read()))
v.put("/Autostart", b"Solitaire\r")
open(HD, "wb").write(v.img)
f = [os.path.join(S, "task%s.png" % k) for k in "abc"]
go(B + "tigerhdlaunch360.dsk", ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)]
   + ["at 329 shot " + f[0], "at 330 kdown shift", "at 330.1 kdown clear", "at 330.2 kdown break", "at 330.5 kup break",
      "at 330.6 kup clear", "at 330.7 kup shift", "at 370 shot " + f[1]]
   + press(373, "249 5", 3) + ["at 410 shot " + f[2], "end 412"], IDEHD=HD)
im = [pic("task" + k).crop((64, 76, 576, 432)) for k in "abc"]       # (below the menu bar, where the pointer is)
for i in im:
    i.paste((0, 0, 0), (240, 140, 290, 190))    # (the pointer, first at the middle)
say("Task Manager over Solitaire, both in banks, stock 64K, HyFS",
    ImageChops.difference(im[0], im[1]).getbbox() is not None and ImageChops.difference(im[0], im[2]).getbbox() is None)
sys.exit(bad != 0)
