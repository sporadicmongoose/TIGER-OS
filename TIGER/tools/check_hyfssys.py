#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_hyfssys.py - the system on a HyFS hard drive, on a stock 64K, in XRoar
(IDE; launched from tigerhdlaunch720.dsk): the start-up's boxes, the deskTop,
its drive's window, a folder made, TigerWRITE started; then the volume checked.
From TIGER/. About a minute.
  tools/check_hyfssys.py [mooh|coco3] [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
M = next((a for a in sys.argv[1:] if a in ("mooh", "coco3")), "")
POOL, OFF = (0x4000 if M else 0x2800), (0x70000 if M == "coco3" else 0)
T = tempfile.mkdtemp(prefix="hyfssys")
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else T
subprocess.run(["make", "-s"] + [B + n for n in ("system.dsk", "applications.dsk", "tigerhdlaunch720.dsk")],
               check=True, stdout=subprocess.DEVNULL)     # (never old ones)
HD = os.path.join(T, "h.vhd")
SYS = os.path.join(T, "sys.dsk")        # (the system without its programs: the Applications disk's come first)
shutil.copy(B + "system.dsk", SYS)
for n in ("TigerSHELL", "Calculator", "Minesweeper", "Notepad", "Say & Play", "Music", "Fonts", "Tora"):
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", SYS, "Applications/" + n], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, "tools/mkhdd.py", "--hyfs", "--system", SYS,
                "--apps", B + "applications.dsk", "--drives", "1,0,0,0", HD], check=True, stdout=subprocess.DEVNULL)
steps = """at 100 type AL
at 104 key enter
at 130 shot %s/clock.png
at 135 key enter
at 160 key enter
at 225 key enter
at 255 ckey u
at 275 type STUFF
at 280 key enter
at 310 shot %s/folder.png
at 310 ram %s/a.ram
at 314 point 76 52
at 316 dclick
at 340 point %d 52
at 342 dclick
at 385 shot %s/write.png
at 385 ram %s/b.ram
end 387
""" % (S, S, T, 164 if M else 68, S, T)     # (54 pages of TigerWRITE don't fit with a pool of 61)
open(os.path.join(T, "s"), "w").write(steps)
subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", os.path.join(T, "s"), "--keep"]
               + {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(M, []),
               env=dict(os.environ, IDEHD=HD), check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
bad = 0


def say(what, ok):
    global bad
    bad += not ok
    print("check_hyfssys: %-6s %-44s %s" % (M, what, "ok" if ok else "FAILED"))


def runs(ram, mod):                     # the module at the pool's bottom
    m, r = open(B + mod + ".mod", "rb").read(), open(os.path.join(T, ram), "rb").read()
    n = m[2] << 8 | m[3]                #   or above the deskTop, which stays when it can
    return any(r[p:p + 16] == m[:16] and sum(a == b for a, b in zip(r[p:p + n], m[:n])) > n * 3 // 4
               for p in range(OFF + POOL, OFF + 0x7D00, 256))


v = hyfs.Volume(bytearray(open(HD, "rb").read()))
say("the deskTop", runs("a.ram", "desktop"))
try:
    v.walk("/STUFF")
    ok = True
except Exception:
    ok = False
say("a folder made", ok)
APP = "Solitaire" if M else "TigerWRITE"
say("%s running" % APP, runs("b.ram", APP.lower()))
p = v.check()
say("the volume sound %s" % "; ".join(p[:3]), p == [])
sys.exit(bad != 0)
