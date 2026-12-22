#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkmod.py - finish an OS-9-style module after assembly.

Usage: mkmod.py IN.bin OUT.bin

The assembled module must start with the $87CD sync marker and carry its
size at +2 (header and the 3-byte CRC included) and three placeholder
bytes at the end for the CRC. mkmod fills in the header parity byte (+8:
the first eight bytes EORed, complemented) and the 24-bit CRC, exactly as
OS-9 does, so the module is valid for TIGER's md_valid and for OS-9 tools.
"""
import sys


def os9_crc(data, crc=(0xFF, 0xFF, 0xFF)):
    """OS-9's 24-bit module CRC (as computed by F$CRC / ToolShed)."""
    c0, c1, c2 = crc
    for a in data:
        a ^= c0
        c0 = c1
        c1 = c2
        c1 ^= a >> 7
        c2 = (a << 1) & 0xFF
        c1 ^= a >> 2
        c2 ^= (a << 6) & 0xFF
        a ^= (a << 1) & 0xFF
        a ^= (a << 2) & 0xFF
        a ^= (a << 4) & 0xFF
        if a & 0x80:
            c0 ^= 0x80
            c2 ^= 0x21
    return c0, c1, c2


def finish(mod):
    mod = bytearray(mod)
    if mod[:2] != b"\x87\xCD":
        sys.exit("mkmod: no $87CD sync marker")
    size = mod[2] << 8 | mod[3]
    if size != len(mod):
        sys.exit("mkmod: header size %d, file is %d bytes" % (size, len(mod)))
    p = 0
    for b in mod[:8]:
        p ^= b
    mod[8] = p ^ 0xFF
    if any(mod[-3:]):                               # (2026-12-22) the CRC's room:
        print("mkmod: warning: %s: its last 3 bytes are not 0 (no 'fcb 0,0,0' "
              "before mod_end?): the CRC goes over them" % sys.argv[1], file=sys.stderr)
    c = os9_crc(mod[:-3])
    mod[-3:] = bytes(x ^ 0xFF for x in c)
    assert os9_crc(mod) == (0x80, 0x0F, 0xE3)       # OS-9's check value
    return bytes(mod)


if __name__ == "__main__":
    src, dst = sys.argv[1:3]
    out = finish(open(src, "rb").read())
    open(dst, "wb").write(out)
    print("%s: module, %d bytes" % (dst, len(out)))
