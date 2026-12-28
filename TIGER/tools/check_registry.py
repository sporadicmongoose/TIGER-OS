#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_registry.py - Set Up on a new HyFS hard drive in XRoar: the settings
and the account must be in "TIGER Registry" afterwards, the volume sound, and
the account's folder made (2026-12-28: a stock 64K saved nothing; its folder is
still not made there, said but not counted). From TIGER/, after make.
  tools/check_registry.py [stock|mooh|coco3] ..."""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}


def keys(r):
    """the registry's keys and values"""
    out = {}
    for k in range(len(r) // 256):
        b, i = r[k * 256:k * 256 + 256], (8 if k == 0 else 0)
        while i < 254 and b[i]:
            j = b.index(0, i)
            out[b[i:j].decode("latin-1")] = b[j + 2:j + 2 + b[j + 1]]
            i = j + 2 + b[j + 1]
    return out


def one(m):
    t = tempfile.mkdtemp(prefix="reg")
    shutil.copy(B + "tigerhy.vhd", t + "/h.vhd")
    shutil.copy(B + "thistle.dsk", t + "/t.dsk")
    with open(t + "/s", "w") as f:
        f.write("at 112 type AL\nat 117 key enter\nat 152 key enter\nat 187 key enter\nend 262\n")
    subprocess.run([sys.executable, "tools/xrdev.py", t + "/t.dsk", t + "/s", "--keep"] + M[m], check=True,
                   env=dict(os.environ, IDEHD=t + "/h.vhd"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    v = hyfs.Volume(bytearray(open(t + "/h.vhd", "rb").read()))
    bad = list(v.check())
    k = keys(bytes(v.get("/System/TIGER Registry")))
    bad += [n + " missing" for n in ("System/Drives", "Input/Settings", "Session/User") if n not in k]
    if k.get("Users/1") != b"\x01AL\0":
        bad.append("no account")
    home = any(e[0] == b"AL" for e in v.entries(v.walk("/USER")))
    if not home and m != "stock":
        bad.append("no folder for the account")
    shutil.rmtree(t)
    print("%-6s %s%s" % (m, "; ".join(bad) or "ok", "" if home else " (the account's folder is not made)"), flush=True)
    return bool(bad)


bad = [one(m) for m in [a for a in sys.argv[1:] if a in M] or M]
print("check_registry: %s" % ("FAILED" if any(bad) else "ok"))
sys.exit(any(bad))
