#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfssmall.py - ordinary memory handles on a HyFS drive, in XRoar on a
# stock 64K with no swap file (their pages in records 4 and 5 of the program's
# temporary file): Free Test (2K pages, freed eight times over), Stream Test
# (8K pages, by pieces) and Linear Test, which ends: its file must be gone. Run
# from TIGER/:  tools/check_hyfssmall.py [--mooh]
import os, shutil, subprocess, sys, tempfile
sys.path.insert(0, "tools")
import hyfs
B = "build/coco2/"
t = tempfile.mkdtemp()
q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(["make", "-s", B + "hysmall.dsk"], **q)
subprocess.run(["python3", "tools/mkhyfstest.py", f"{t}/c0.vhd", "--sectors", "32768"], **q)
mooh = "--mooh" in sys.argv
bad = 0
for name, mod, mark in (("Free Test", "lftest", b"LFT!"), ("Stream Test", "sttest", b"STRM"), ("Linear Test", "lmtest", None)):
    shutil.copy(B + "hysmall.dsk", f"{t}/a.dsk")
    shutil.copy(f"{t}/c0.vhd", f"{t}/c.vhd")
    subprocess.run(["python3", "sdk/tools/tigerdisk.py", "put", f"{t}/a.dsk", f"{B}{mod}.mod", name], **q)
    subprocess.run(["python3", "sdk/tools/tigerdisk.py", "start", f"{t}/a.dsk", name], **q)
    with open(f"{t}/run.txt", "w") as f:
        f.write("at 135 key enter\nat 180 key enter\n")   # (2026-12-28: Set Up in pieces: its page is whole at 120-130)
        # Linear Test: OK in its box; the others loop, their result read
        f.write("at 740 ram %s/r0\nat 742 ram %s/r\nend 744\n" % (t, t) if mark else "at 550 key enter\nend 740\n")
    subprocess.run(["python3", "tools/xrdev.py", f"{t}/a.dsk", f"{t}/run.txt", "--keep"] + sys.argv[1:],
                   env=dict(os.environ, IDEHD=f"{t}/c.vhd"), **q)
    a, b = open(f"{t}/c0.vhd", "rb").read(), open(f"{t}/c.vhd", "rb").read()
    n = sum(a[i:i + 256] != b[i:i + 256] for i in range(0, len(a), 256))
    v = hyfs.Volume(bytearray(b), 1)
    p = list(v.check())
    if mark:
        d = open(f"{t}/r", "rb").read()
        i = d.find(mark)
        if i < 0 or d[i + 4] != 1:
            p.append("result %s" % (d[i + 4] if i >= 0 else None))
    elif n < 100 and not mooh:
        p.append("it did not run through")
    elif v.temps():
        p.append("the program ended and its temporary file is still there")
    if not mooh and n < 30:
        p.append("only %d sectors changed: not paged to the volume" % n)
    print("check_hyfssmall: %s: %s (%d sectors changed)" % (name, "; ".join(p) if p else "ok", n))
    bad |= bool(p)
sys.exit(bad)
