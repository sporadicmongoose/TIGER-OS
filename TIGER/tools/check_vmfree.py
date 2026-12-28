#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_vmfree.py - "Free Test" (apps/lftest.asm) in XRoar: 16K of 2K pages
# written, read back and freed eight times beside a 24K swap file (a stock
# 64K), so every page's part of a swap slot must be given back. Run from
# TIGER/:  tools/check_vmfree.py [--mooh]
import os, subprocess, sys, tempfile
t = tempfile.mkdtemp()
subprocess.run(["make", "-s", "build/coco2/lftest.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SCHED = list(range(200, 2001, 100))
with open(f"{t}/run.txt", "w") as f:
    f.write("at 100 key enter\nat 140 key enter\n")
    for n in SCHED:
        f.write(f"at {n} ram {t}/r{n}\n")
    f.write(f"end {SCHED[-1] + 2}\n")
subprocess.run(["python3", "tools/xrdev.py", "build/coco2/lftest.dsk", f"{t}/run.txt"] + sys.argv[1:],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
res, rnd, err = None, None, 0
for n in SCHED:
    if not os.path.exists(f"{t}/r{n}"):
        continue
    d = open(f"{t}/r{n}", "rb").read()
    i = d.find(b"LFT!")
    if i >= 0:
        rnd = d[i + 5]
        if d[i + 4]:
            res, err = d[i + 4], d[i + 6] << 8 | d[i + 7]
            break
if res == 1:
    print("check_vmfree: ok,", rnd, "rounds")
else:
    print("check_vmfree: FAILED, result", res, "after", rnd, "rounds, error", err)
    sys.exit(1)
