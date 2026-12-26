#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_speed.py - "Memory Speed" (apps/lmspeed.asm) in XRoar: plain RAM against
# the linear memory, from RAM dumps taken every STEP frames. Run from TIGER/:
#   tools/check_speed.py [--mooh]
import os, subprocess, sys, tempfile
sys.path.insert(0, "tools")
SCHED = list(range(110, 330, 2)) + list(range(330, 1800, 40))
LAST = SCHED[-1] + 1
t = tempfile.mkdtemp()
subprocess.run(["make", "-s", "build/coco2/speed.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(["python3", "tools/mkhyfstest.py", f"{t}/c.vhd", "--swap", "768", "--sectors", "32768"], check=True, stdout=subprocess.DEVNULL)
with open(f"{t}/run.txt", "w") as f:
    f.write("at 90 key enter\nat 120 key r\n")
    for n in SCHED:
        f.write(f"at {n} ram {t}/r{n}\n")
    f.write(f"end {LAST + 1}\n")
env = dict(os.environ, IDEHD=f"{t}/c.vhd")
subprocess.run(["python3", "tools/xrdev.py", "build/coco2/speed.dsk", f"{t}/run.txt", "--keep"] + sys.argv[1:],
               env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
seen, base = {}, None
for n in SCHED:
    d = open(f"{t}/r{n}", "rb").read()
    i = d.find(b"BNCH") if base is None else base
    if i < 0:
        continue
    base = i
    ph = d[i + 4]
    seen.setdefault(ph, n)
print("phase first seen at frame:", sorted(seen.items()))
