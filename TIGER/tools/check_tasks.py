#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_tasks.py - "Leave Test" (apps/tktest.asm) in XRoar: a program goes back
# to the deskTop with two background tasks still running, from its main loop
# and from inside a task, on a stock 64K and a Color Computer 3. The Scheduler
# must have been loaded, then given back, and the deskTop running. From TIGER/.
import re, subprocess, sys, tempfile
B = "build/coco2/"
subprocess.run(["make", "-s", B + "tktest.dsk", B + "tktest2.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
sym = {}
for l in subprocess.run(["python3", "tools/ksyms.py", B + "kernal720.lst", "sc_h", "app_h", "dt_h"],
                        check=True, capture_output=True, text=True).stdout.splitlines():
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", l)
    if m:
        sym[m[1]] = int(m[2], 16)
TIMES = list(range(120, 260, 2))
bad = 0
for disk, how in (("tktest", "main loop"), ("tktest2", "inside a task")):
    for mach, off in (("coco2bus", 0), ("coco3", 0x70000)):
        t = tempfile.mkdtemp()
        with open(t + "/s", "w") as f:
            f.write("at 100 key enter\nat 118 key enter\n" + "".join(f"at {n} ram {t}/r{n}\n" for n in TIMES) + "end 262\n")
        subprocess.run(["python3", "tools/xrdev.py", B + disk + ".dsk", t + "/s", "--machine", mach],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        seen, last = False, None
        for n in TIMES:
            d = open(f"{t}/r{n}", "rb").read()
            o = off if len(d) > off + 0xFFFF else 0
            h = d[o + sym["sc_h"]]
            seen |= h < 32
            last = h, d[o + sym["app_h"]], d[o + sym["dt_h"]]
        ok = seen and last[0] == 0xFF and last[1] == last[2] != 0xFF
        bad += not ok
        print(f"check_tasks: {how}, {mach}: {'ok' if ok else 'FAILED'} (Scheduler seen {seen}; at the end {last})")
sys.exit(bool(bad))
