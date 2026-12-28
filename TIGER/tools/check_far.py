#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_far.py - "Far Test" (apps/fctest.asm) in XRoar on a stock 64K with a
# swap file: far calls that nest, from a routine called back, and into a
# segment that is waiting, with every segment pushed out on the way; then the
# time of a call between two loaded segments. Run from TIGER/:
#   tools/check_far.py [--mooh]
import os, subprocess, sys, tempfile
t = tempfile.mkdtemp()
subprocess.run(["make", "-s", "build/coco2/fctest.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SCHED = list(range(200, 2001, 100))
with open(f"{t}/run.txt", "w") as f:
    f.write("at 100 key enter\nat 140 key enter\n")
    for n in SCHED:
        f.write(f"at {n} ram {t}/r{n}\n")
    f.write(f"end {SCHED[-1] + 2}\n")
subprocess.run(["python3", "tools/xrdev.py", "build/coco2/fctest.dsk", f"{t}/run.txt"] + sys.argv[1:],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
res, rnd, err = None, None, 0
for n in SCHED:
    if not os.path.exists(f"{t}/r{n}"):
        continue
    d = open(f"{t}/r{n}", "rb").read()
    i = d.find(b"FCT!")
    if i >= 0:
        rnd = d[i + 5]
        if d[i + 4]:
            res, err = d[i + 4], d[i + 6] << 8 | d[i + 7]
            tim = d[i + 8] << 8 | d[i + 9]
            break
if res == 1:
    print("check_far: ok, %d rounds; 1024 calls in %d frames, %.2f ms each" % (rnd, tim, tim * 1000 / 60 / 1024))
else:
    print("check_far: FAILED, result", res, "after", rnd, "rounds, error", err)
    sys.exit(1)
