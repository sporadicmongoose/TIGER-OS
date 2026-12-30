#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_stream.py - "Stream Test" (apps/sttest.asm) in XRoar on a MOOH: the
# stream registers (VGetByte, VPutByte, VRead, VWrite, VFlush: the module "VM
# Streams") over a handle of 4 pages, frames taken, across page boundaries,
# written and read back. Run from TIGER/:  tools/check_stream.py
import os, subprocess, sys, tempfile
t = tempfile.mkdtemp()
subprocess.run(["make", "-s", "build/coco2/sttest.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SCHED = list(range(145, 315, 20))   # (xrdev drops the first dump after a key: the schedule starts with a spare)
with open(f"{t}/run.txt", "w") as f:
    f.write("at 115 key enter\nat 135 key enter\n")
    for n in SCHED:
        f.write(f"at {n} ram {t}/r{n}\n")
    f.write(f"end {SCHED[-1] + 2}\n")
subprocess.run(["python3", "tools/mkhyfstest.py", f"{t}/c.vhd", "--sectors", "32768"], check=True, stdout=subprocess.DEVNULL)
env = dict(os.environ, IDEHD=f"{t}/c.vhd")
subprocess.run(["python3", "tools/xrdev.py", "build/coco2/sttest.dsk", f"{t}/run.txt", "--mooh"],
               env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
res = None
bad = err = 0
for n in SCHED:
    if not os.path.exists(f"{t}/r{n}"):
        continue
    d = open(f"{t}/r{n}", "rb").read()
    i = d.find(b"STRM")
    if i >= 0 and d[i + 4]:
        res = d[i + 4]
        bad = d[i + 7] << 8 | d[i + 8]
        err = d[i + 9] << 8 | d[i + 10]
        break
if res == 1:
    print("check_stream: ok")
else:
    print("check_stream: FAILED, result", res, "wrong bytes", bad, "error", err if res else None)
    sys.exit(1)
