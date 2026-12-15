#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_mkpart.py - TIGER's partition table (tools/mkpart.py, 0.748): an
image built with three partitions reads back with the same types, starts,
sizes and names, and each TIGER partition holds an RBF volume (rbf.py)."""
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mkpart                                           # noqa: E402
import rbf                                              # noqa: E402

fails = []


def check(name, ok, detail=""):
    print("  %-52s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


data, parts = mkpart.build(["tiger:4096:WORK", "swap:1024", "tiger:2048:GAMES"], 7)
t = mkpart.read(data)
check("the mark read back", t is not None)
got = [(p["type"], p["start"], p["size"], p["name"]) for p in t["parts"]]
want = [(0x54, 1, 16384, "WORK"), (0x82, 16385, 4096, "SWAP"), (0x54, 20481, 8192, "GAMES")]
check("types, starts, sizes, names", got == want, got)
check("the device's sectors", t["total"] == 20481 + 8192, t["total"])
check("IDs set and different", len({p["id"] for p in t["parts"]} | {t["id"]}) == 4)
for p in t["parts"]:
    if p["type"] != 0x54:
        continue
    with tempfile.NamedTemporaryFile(suffix=".dsk", delete=False) as f:
        f.write(data[p["start"] * 256:(p["start"] + p["size"]) * 256])
    try:
        info = rbf.Disk(f.name).info()
        check("%s: an RBF volume of its size" % p["name"],
              info["DD.NAM volume name"] == p["name"] and info["DD.TOT total sectors"] <= p["size"],
              (info["DD.NAM volume name"], info["DD.TOT total sectors"]))
    finally:
        os.unlink(f.name)
check("swap: its header", data[16385 * 256:16385 * 256 + 8] == b"TIGERSWP")
check("no table: none read", mkpart.read(bytes(256)) is None)
print("test_mkpart: %d failed" % len(fails))
sys.exit(1 if fails else 0)
