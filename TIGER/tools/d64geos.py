#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""d64geos.py - GEOS files out of a C64 disk image (.d64), for testing
TIGER against real GEOS documents and fonts (the disks, 2026-11-11).

  d64geos.py DISK.d64                 the GEOS files: name, type, class
  d64geos.py DISK.d64 NAME --dump     a geoWrite document's records, readable
  d64geos.py DISK.d64 NAME --font     a font file's ID and sizes

read(disk, name) -> (info block (256 bytes), {record: bytes}, GEOS type):
a sequential file is record 0."""
import sys

SPT = [21] * 17 + [19] * 7 + [18] * 6 + [17] * 10      # tracks 1-40


def off(t, s):
    return (sum(SPT[:t - 1]) + s) * 256


def petname(b):
    return bytes(c for c in b if c != 0xA0).decode("latin-1")


def chain(d, t, s):
    out = b""
    seen = set()
    while t and (t, s) not in seen:
        seen.add((t, s))
        b = d[off(t, s):off(t, s) + 256]
        if b[0] == 0:
            out += b[2:b[1] + 1]
            break
        out += b[2:]
        t, s = b[0], b[1]
    return out


def entries(d):
    t, s = 18, 1
    while t:
        b = d[off(t, s):off(t, s) + 256]
        for i in range(0, 256, 32):
            e = b[i:i + 32]
            if e[2] & 0x7F:
                yield e
        t, s = b[0], b[1]


def read(d, name):
    for e in entries(d):
        if petname(e[5:21]) == name:
            info = d[off(e[21], e[22]):off(e[21], e[22]) + 256] if e[21] else bytes(256)
            if e[23] == 1:                      # VLIR: the index block
                ix = d[off(e[3], e[4]):off(e[3], e[4]) + 256]
                recs = {}
                for n in range(127):
                    t, s = ix[2 + 2 * n], ix[3 + 2 * n]
                    if t:
                        recs[n] = chain(d, t, s)
                return info, recs, e[24]
            return info, {0: chain(d, e[3], e[4])}, e[24]
    raise KeyError(name)


if __name__ == "__main__":
    d = open(sys.argv[1], "rb").read()
    if len(sys.argv) == 2:
        for e in entries(d):
            info = d[off(e[21], e[22]):off(e[21], e[22]) + 256] if e[21] else bytes(256)
            print("%-17s type %2d %s class %r" % (petname(e[5:21]), e[24], "VLIR" if e[23] == 1 else "seq ",
                                                    info[0x4D:0x4D + 20].split(b"\0")[0].decode("latin-1")))
    else:
        info, recs, gt = read(d, sys.argv[2])
        if "--font" in sys.argv:
            fid = info[0x80] | info[0x81] << 8
            sizes = [info[0x82 + 2 * i] | info[0x83 + 2 * i] << 8 for i in range(15)]
            print("font ID %d, sizes %s, records %s" % (fid, [w & 63 for w in sizes if w], sorted(recs)))
        else:
            sys.path.insert(0, __import__("os").path.dirname(__file__))
            import gwdoc, geosfonts
            print("settings $89:", info[0x89:0x92].hex())
            gwdoc.dump(geosfonts.vlir_file("x", gt, recs, header=info))
