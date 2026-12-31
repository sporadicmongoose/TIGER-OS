#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_desk.py - the deskTop (its code in banks) in XRoar on a stock 64K
# started from a HyFS hard drive (2026-12-28): Set Up, a window, the top folder,
# the view by name, a folder and a program by double clicks, and back. After
# each step the RAM and the screen say whether it came out. From TIGER/:
#   tools/check_desk.py [--shots DIR]
import os, re, subprocess, sys, tempfile
sys.path.insert(0, "tools")
import hyfs
os.environ.setdefault("XRLATE", "161:30")            # (the first start: the account's folders are made)
B = "build/coco2/"
t = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else tempfile.mkdtemp()
subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk", B + "solitaire.mod"], check=True,
               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
apps = t + "/apps.dsk"
open(apps, "wb").write(open(B + "system.dsk", "rb").read())
D = ["python3", "sdk/tools/tigerdisk.py"]
subprocess.run(D + ["put", apps, B + "solitaire.mod", "Solitaire"], check=True, stdout=subprocess.DEVNULL)
subprocess.run(["python3", "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk", "--apps", apps,
                "--drives", "1,0,0,0", t + "/hd.vhd"], check=True, stdout=subprocess.DEVNULL)
inc = open("include/memmap.inc").read()


def addr(name):
    return int(re.search(r"^%s\s+equ\s+\$([0-9A-Fa-f]+)" % name, inc, re.M).group(1), 16)


WOPEN, PATHN, DEEP = addr("DT_WOPEN"), addr("DT_PATHN"), addr("DT_PATH")
STEPS = [       # (when, what is done), then when it is looked at
    (["100 type AL", "104 key enter", "135 key enter", "160 key enter"], 195, "the desk after Set Up"),
    (["200 point 234 92", "200.3 dclick"], 228, "a window"),
    (["232 ckey slash"], 252, "its top folder"),
    (["254 point 60 18", "254.3 click", "258.2 point 64 79", "258.7 click"], 278, "by name"),
    (["280 point 24 50", "280.3 dclick"], 309, "a folder, by a double click"),
    (["326 point 172 84", "326.3 dclick"], 362, "a program, by a double click"),
    (["364 key q"], 392, "back from it"),
]
lines = []
for n, (acts, at, _) in enumerate(STEPS):
    lines += acts + ["%d shot %s/desk.%d" % (at, t, n), "%d ram %s/ram.%d" % (at + 1, t, n)]
lines.sort(key=lambda v: float(v.split()[0]))
with open(t + "/run.txt", "w") as f:
    f.write("".join("at %s\n" % v for v in lines) + "end %d\n" % (STEPS[-1][1] + 3))
subprocess.run(["python3", "tools/xrdev.py", B + "tigerhdlaunch720.dsk", t + "/run.txt"], check=True,
               env=dict(os.environ, IDEHD=t + "/hd.vhd"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
ram = [open("%s/ram.%d" % (t, n), "rb").read() for n in range(len(STEPS))]
code = [r[0x8ED8] for r in ram]                 # cd_h: the program running has pieces
want = [
    ram[0][WOPEN] == 0 and code[0],
    ram[1][WOPEN] != 0 and ram[1][PATHN] == 1,
    ram[2][WOPEN] != 0 and ram[2][PATHN] == 0,
    ram[3][WOPEN] != 0 and ram[3][PATHN] == 0,
    ram[4][WOPEN] != 0 and ram[4][PATHN] == 1 and b"Applications" in ram[4][DEEP:DEEP + 0x88],
    not code[5],
    code[6] and ram[6][WOPEN] != 0 and ram[6][PATHN] == 1,
]
bad = [STEPS[n][2] for n, w in enumerate(want) if not w]
v = hyfs.Volume(bytearray(open(t + "/hd.vhd", "rb").read()))
if v.check():
    bad.append("the volume")
if bad:
    print("check_desk: FAILED: " + "; ".join(bad), [(r[WOPEN], r[PATHN], c) for r, c in zip(ram, code)])
    sys.exit(1)
print("check_desk: ok, %d steps on a stock 64K from HyFS" % len(STEPS))
