#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""prodos.py - read Apple II ProDOS disk images (.hdv/.po raw block order,
.dsk/.do 140K in DOS 3.3 sector order), for studying Apple II GEOS (the
closest GEOS to the CoCo 2: 280x192, black and white).

Usage:
  prodos.py ls  IMAGE            list every file, recursively
  prodos.py get IMAGE PATH OUT   extract a file's data fork (seedling/sapling/
                                 tree); other storage types are dumped raw
Read-only.
"""
import struct
import sys

# a 140K image in DOS 3.3 order: the DOS sectors holding each ProDOS block
# of a track (first half, second half)
BLOCK_DOS_SECTORS = [(0, 14), (13, 12), (11, 10), (9, 8), (7, 6), (5, 4), (3, 2), (1, 15)]


class Image:
    def __init__(self, path):
        self.d = open(path, "rb").read()
        self.dos_order = False
        if len(self.d) == 143360 and (self.raw_block(2)[4] >> 4) != 0xF:
            self.dos_order = True
            assert (self.block(2)[4] >> 4) == 0xF, "no ProDOS volume header"

    def raw_block(self, n):
        return self.d[n * 512:(n + 1) * 512]

    def block(self, n):
        if not self.dos_order:
            return self.raw_block(n)
        t, b = divmod(n, 8)
        out = b""
        for ds in BLOCK_DOS_SECTORS[b]:              # the block's two halves
            off = (t * 16 + ds) * 256
            out += self.d[off:off + 256]
        return out

    def entries(self, key):
        blk = key
        first = True
        while blk:
            b = self.block(blk)
            nxt = struct.unpack_from("<H", b, 2)[0]
            off = 4
            for i in range(13):
                e = b[off:off + 39]
                off += 39
                if first and i == 0:
                    continue                          # the directory header
                st = e[0] >> 4
                if st == 0:
                    continue
                name = e[1:1 + (e[0] & 15)].decode("ascii", "replace")
                yield dict(name=name, storage=st, type=e[16],
                           key=struct.unpack_from("<H", e, 17)[0],
                           blocks=struct.unpack_from("<H", e, 19)[0],
                           eof=e[21] | e[22] << 8 | e[23] << 16,
                           aux=struct.unpack_from("<H", e, 31)[0], raw=e)
            first = False
            blk = nxt

    def walk(self, key=2, prefix=""):
        for e in self.entries(key):
            yield prefix + e["name"], e
            if e["storage"] == 0xD:
                yield from self.walk(e["key"], prefix + e["name"] + "/")

    def data(self, e):
        st, key, eof = e["storage"], e["key"], e["eof"]
        if st == 1:
            return self.block(key)[:eof]
        if st == 2:
            idx = self.block(key)
            out = b"".join(self.block(idx[i] | idx[i + 256] << 8) if (idx[i] | idx[i + 256] << 8)
                           else bytes(512) for i in range(256))
            return out[:eof]
        if st == 3:
            mi = self.block(key)
            out = b""
            for j in range(128):
                ib = mi[j] | mi[j + 256] << 8
                if not ib:
                    continue
                idx = self.block(ib)
                for i in range(256):
                    bn = idx[i] | idx[i + 256] << 8
                    out += self.block(bn) if bn else bytes(512)
            return out[:eof]
        return self.block(key)                         # other kinds: the key block


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    img = Image(sys.argv[2])
    if sys.argv[1] == "ls":
        for path, e in img.walk():
            print("%-40s st=%X type=$%02X aux=$%04X blocks=%4d eof=%d"
                  % (path, e["storage"], e["type"], e["aux"], e["blocks"], e["eof"]))
    elif sys.argv[1] == "get":
        for path, e in img.walk():
            if path == sys.argv[3]:
                open(sys.argv[4], "wb").write(img.data(e))
                break
        else:
            raise SystemExit("not found")
