#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""regdump.py IMAGE - list the keys of a hard drive image's "TIGER Registry"
(0.703, apps/iolreg.asm; in System since 0.705, the top folder before): one line a key, its name, length and bytes in hex.
"""
import sys


def sec(d, n):
    return d[n * 256:n * 256 + 256]


def find(d, fdl, name):
    fd = sec(d, fdl)
    size = int.from_bytes(fd[9:13], "big")
    found, off = None, 0
    want = name[:-1] + bytes([name[-1] | 0x80])
    for g in range(0x10, 0xF0, 5):
        lsn, n = int.from_bytes(fd[g:g + 3], "big"), int.from_bytes(fd[g + 3:g + 5], "big")
        if n == 0:
            break
        for s in range(lsn, lsn + n):
            b = sec(d, s)
            for i in range(0, 256, 32):
                if off < size and b[i:i + len(want)] == want:
                    found = int.from_bytes(b[i + 29:i + 32], "big")
                off += 32
    return found


def main(path):
    d = open(path, "rb").read()
    root = int.from_bytes(sec(d, 0)[8:11], "big")
    sysf = find(d, root, b"System")
    found = (find(d, sysf, b"TIGER Registry") if sysf else None) or find(d, root, b"TIGER Registry")
    if found is None:
        sys.exit("no TIGER Registry")
    f = sec(d, found)
    st, n = int.from_bytes(f[0x10:0x13], "big"), int.from_bytes(f[0x13:0x15], "big")
    if sec(d, st)[:4] != b"TREG":
        sys.exit("no TREG header")
    for k in range(n):
        b, i = sec(d, st + k), (8 if k == 0 else 0)
        while i < 254 and b[i]:
            j = b.index(0, i)
            name, ln = b[i:j].decode("latin-1"), b[j + 1]
            print("%-32s %3d  %s" % (name, ln, b[j + 2:j + 2 + ln].hex(" ")))
            i = j + 2 + ln


if __name__ == "__main__":
    main(sys.argv[1])
