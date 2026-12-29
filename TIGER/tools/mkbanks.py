#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkbanks.py - what the Kernal's banks hold (docs/hyfs.md, "The Kernal's
banks"): the modules and drivers that start HyFS and the memory manager.

  mkbanks.py VERSION OUT NAME=MODULE ...      VERSION: the Kernal's, "0.2.67"

Bank 0 begins with the list (256 bytes; more banks of it are not needed):
   0  "KB", 1 (the list's version), how many entries
   4  the Kernal's version, 8 bytes, 0-ended
  12  the 16-bit sum of every byte of the entries' modules, in their order
  14  0, 0
  16  entries of 16 bytes: the first 11 letters of the name (0s after), its bank,
      its offset in the bank (2), its size (2)
A module lies in one bank (they are 8K at most) and begins a sector of it (its
offset is a multiple of 256), so it can be read straight to its place."""
import sys

BANK, LIST = 8192, 256


def pack(version, mods):
    if len(mods) > (LIST - 16) // 16:
        sys.exit("mkbanks: more than %d modules" % ((LIST - 16) // 16))
    keys = [n[:11] for n, _ in mods]
    if len(set(keys)) < len(keys):
        sys.exit("mkbanks: two names with the same first 11 letters")
    banks, ents = [bytearray(LIST)], b""
    for (n, d), k in zip(mods, keys):
        if not 0 < len(d) <= BANK:
            sys.exit("mkbanks: %s is %d bytes" % (n, len(d)))
        b = next((i for i, x in enumerate(banks) if len(x) + len(d) <= BANK), None)
        if b is None:
            b = len(banks)
            banks.append(bytearray())
        ents += k.encode().ljust(11, b"\0") + bytes([b]) + len(banks[b]).to_bytes(2, "big") + len(d).to_bytes(2, "big")
        banks[b] += d + bytes(-len(d) % 256)
    head = b"KB\1" + bytes([len(mods)]) + version.encode()[:7].ljust(8, b"\0")
    head += (sum(sum(d) for _, d in mods) & 0xFFFF).to_bytes(2, "big") + b"\0\0"
    banks[0][:len(head) + len(ents)] = head + ents
    return b"".join(bytes(x).ljust(BANK, b"\0") for x in banks)


def unpack(data):
    """-> (the Kernal's version, {name: module}), or None: no list, or a wrong sum"""
    if data[:3] != b"KB\1":
        return None
    out = {}
    for i in range(data[3]):
        e = data[16 + 16 * i:32 + 16 * i]
        o = e[11] * BANK + int.from_bytes(e[12:14], "big")
        out[e[:11].rstrip(b"\0").decode()] = data[o:o + int.from_bytes(e[14:16], "big")]
    if sum(sum(d) for d in out.values()) & 0xFFFF != int.from_bytes(data[12:14], "big"):
        return None
    return data[4:12].rstrip(b"\0").decode(), out


if __name__ == "__main__":
    a = sys.argv[1:]
    out = pack(a[0], [(x.split("=", 1)[0], open(x.split("=", 1)[1], "rb").read()) for x in a[2:]])
    open(a[1], "wb").write(out)
    print("%s: %d modules in %d banks" % (a[1], len(a) - 2, len(out) // BANK))
