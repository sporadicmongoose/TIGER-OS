#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""lsnmap.py IMAGE [TRACE]: what each sector of an RBF image is (LSN 0, the
bitmap, a file's descriptor or data); with an --fdc-trace log from simboot,
count the reads by what they read."""
import collections, re, sys
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from rbf import Disk, u24, u16


def lsn_map(d):
    m = {0: "LSN0"}
    nb = u16(d.s0, 4)
    for i in range((nb + 255) // 256):
        m[1 + i] = "bitmap"
    def walk(lsn, path):
        m[lsn] = path + " FD"
        f = d.fd(lsn)
        k = 0
        for st, n in f["segs"]:
            for i in range(n):
                m.setdefault(st + i, path + " +%d" % k); k += 1
        if f["att"] & 0x80:
            for name, sub in d.dir(lsn):
                walk(sub, path.rstrip("/") + "/" + name)
    walk(u24(d.s0, 8), "/")
    return m


if __name__ == "__main__":
    d = Disk(sys.argv[1])
    m = lsn_map(d)
    spt = d.s0[3] or 18
    sides = 2 if d.s0[0x10] & 1 else 1
    if len(sys.argv) > 2:
        c = collections.Counter(); seq = []
        for line in open(sys.argv[2]):
            r = re.search(r"read track (\d+) side (\d) sector (\d+)", line)
            if r:
                t, s, sec = map(int, r.groups())
                lsn = (t * sides + s) * spt + sec - 1
                c[m.get(lsn, "?%d" % lsn)] += 1
                seq.append(m.get(lsn, "?%d" % lsn))
        for k, v in c.most_common(40):
            print("%4d  %s" % (v, k))
        if "-s" in sys.argv:
            print("\n".join(seq))
    else:
        for k in sorted(m):
            print(k, m[k])
