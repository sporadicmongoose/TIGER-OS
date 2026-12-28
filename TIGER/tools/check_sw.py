#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_sw.py - "SW Test" (apps/swtest.asm) in XRoar: the sliding text module
# loaded on a call, 20 chunks put in and read back, one put in the middle,
# packed. Run from TIGER/:  tools/check_sw.py [--mooh]
import os, subprocess, sys, tempfile
t = tempfile.mkdtemp()
subprocess.run(["make", "-s", "build/coco2/swtest.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SCHED = list(range(170, 340, 20))   # (xrdev drops the first dump after a key: the schedule starts with a spare)
with open(f"{t}/run.txt", "w") as f:
    f.write("at 100 key enter\nat 120 key enter\nat 145 key enter\n")  # (a disk never started asks one page more)
    for n in SCHED:
        f.write(f"at {n} ram {t}/r{n}\n")
    f.write(f"end {SCHED[-1] + 2}\n")
subprocess.run(["python3", "tools/mkhyfstest.py", f"{t}/c.vhd", "--sectors", "32768"], check=True, stdout=subprocess.DEVNULL)
env = dict(os.environ, IDEHD=f"{t}/c.vhd")
subprocess.run(["python3", "tools/xrdev.py", "build/coco2/swtest.dsk", f"{t}/run.txt", "--keep"] + sys.argv[1:],
               env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
res = None
for n in SCHED:
    if not os.path.exists(f"{t}/r{n}"):
        continue
    d = open(f"{t}/r{n}", "rb").read()
    i = d.find(b"SWT!")
    if i >= 0 and d[i + 4]:
        res = d[i + 4]
        break
if res == 1:
    print("check_sw: ok")
else:
    print("check_sw: FAILED, result", res)
    sys.exit(1)
