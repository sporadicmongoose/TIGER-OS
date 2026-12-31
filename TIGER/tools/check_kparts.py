#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_kparts.py - the Kernal in two parts (docs/kernal-parts.md), in XRoar:
TIGER started from its HyFS hard drive and from the 720K disk; where the
pieces of part 2 went, that the one in the frame is whole, and that a folder
walked and a dialog box opened change it. From TIGER/.
  tools/check_kparts.py [NAME ...] [--shots DIR]"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

B = "build/coco2/"
A = sys.argv[1:]
if "--keep" in A:
    A.remove("--keep")
SH = None
if "--shots" in A:
    i = A.index("--shots")
    SH = A[i + 1]
    del A[i:i + 2]
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "tigerhd.vhd", B + "thistle.dsk", B + "system.dsk"], check=True, stdout=subprocess.DEVNULL)
NAMES = "k2_src k2_adr k2_blk k2_slt k2_n k2_cur K2_FRAME K2_SIZE k2_id app_h dt_h db_on fc_desc".split()
S = {}
for l in open(B + "kernal720.lst", errors="replace"):
    m = re.match(r"^\s+([0-9A-F]{4})\s.*?\):\d+\s+(\w+)\s+equ\b", l) or re.match(r"^([0-9A-F]{4})\s.*?\):\d+(?: {9}|\s)(\w+)\b", l)
    if m and m[2] in NAMES:
        S.setdefault(m[2], int(m[1], 16))
PART = open(B + "kpart2.bin", "rb").read()              # (the Kernal's, then the system's own: SYSPIECES)
if re.search(r"^SYSPIECES *[:?]?= *\w", open("Makefile").read(), re.M):
    PART += open(B + "syspcs.bin", "rb").read()
# the machine, from the hard drive or the floppy, and k2_src and (a block) wanted
RUNS = {
    "stock": ([], True, (1, False)),
    "mooh": (["--mooh"], True, (2, True)),
    "coco3": (["--machine", "coco3"], True, (2, True)),
    "coco3-128": (["--machine", "coco3", "--", "-ram", "128"], True, (1, False)),
    "stock-rbf": ([], "rbf", (1, False)),
    "stock-floppy": ([], False, (2, False)),
    "coco3-floppy": (["--machine", "coco3"], False, (2, True)),
}


def run(n):
    args, hd, want = RUNS[n]
    t = tempfile.mkdtemp(prefix="kparts")
    env = dict(os.environ)
    if hd:
        shutil.copy(B + ("tigerhd.vhd" if hd == "rbf" else "tigerhy.vhd"), t + "/h.vhd")
        shutil.copy(B + "thistle.dsk", t + "/t.dsk")
        env["IDEHD"] = t + "/h.vhd"
        s = ["at 95 type AL"] + ["at %d key enter" % k for k in (99, 125, 150)]
    else:
        shutil.copy(B + "system.dsk", t + "/t.dsk")
        s = ["at %d key enter" % k for k in (95, 125, 150)]
    s += ["at 210 shot %s/%s" % (SH or t, n), "at 210 ram %s/a" % t, "end 211", ""]
    open(t + "/s", "w").write("\n".join(s))
    subprocess.run([sys.executable, "tools/xrdev.py", t + "/t.dsk", t + "/s", "--keep"] + args, check=True, env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r = open(t + "/a", "rb").read()
    r = r[-65536:]
    bad = []
    src, cur, blk = r[S["k2_src"]], r[S["k2_cur"]], r[S["k2_blk"]]
    if (src, bool(blk)) != want:
        bad.append("the pieces: k2_src %d, k2_blk %d, wanted %s" % (src, blk, want))
    f, z = S["K2_FRAME"], S["K2_SIZE"]
    if cur >= len(PART) // z or r[f:f + z] != PART[cur * z:(cur + 1) * z]:
        d = [i for i in range(z) if r[f + i] != PART[(cur % (len(PART) // z)) * z + i]]
        bad.append("the frame isn't piece %d: %d bytes differ, first $%04X" % (cur, len(d), f + d[0] if d else 0))
    if src == 2 and not blk:                        # in the 64K: each of the others in its place
        for i in range(r[S["k2_n"]]):
            a = r[S["k2_slt"] + 2 * i] * 256 + r[S["k2_slt"] + 2 * i + 1]
            if i != cur and r[a:a + z] != PART[i * z:(i + 1) * z]:
                bad.append("piece %d isn't at $%04X" % (i, a))
    if r[S["k2_n"]] != (3 if src == 2 and not blk else len(PART) // z):
        bad.append("k2_n is %d" % r[S["k2_n"]])
    fc = r[S["fc_desc"]]                            # (2026-12-30) Far Calls above the Kernal (mm_high) on a
    at = r[0x8520 + 4 * fc] if fc < 32 else 0       #   stock 64K with a hard drive
    if (at > 0x80) != (n == "stock"):         # (stock-rbf, 2026-12-31: the floppy driver fills the page)
        bad.append("Far Calls at page $%02X" % at)
    # (a hold that failed was given back at the end of dv_start: pages of the Kernal were free)
    free = [p for p in range(0x80, 0x100) if not r[0x8500 + p // 8] & (0x80 >> (p & 7)) and p < 0xF0]
    if free:
        bad.append("pages $%02X to $%02X are marked free" % (free[0], free[-1]))
    if "DESK TOP".encode()[:-1] not in r:
        bad.append("no deskTop in memory")
    if "--keep" in sys.argv: print(t)
    print("check_kparts: %-13s piece %d in the frame, k2_src %d at $%04X%s: %s" % (
        n, cur, src, r[S["k2_adr"]] * 256 + r[S["k2_adr"] + 1], ", block $%02X" % blk if blk else "", "; ".join(bad) or "ok"), flush=True)
    return bool(bad)


sys.exit(sum([run(n) for n in A or RUNS]) != 0)
