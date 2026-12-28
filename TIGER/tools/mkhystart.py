#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkhystart.py - what starts TIGER from a HyFS volume (2026-12-27; docs/hyfs.md,
"Starting from a HyFS volume"): the file .KERNAL, in one piece from sector 612:

  sectors 0-17   the start-up track: boot/boot.asm -DHDBOOT -DHYBOOT and the
                 drive's boot driver (one, or several as mkboothd.py "any")
  then           the Kernal, calling drivers/hystart.asm where it called cf_boot
  then           drivers/hystart.asm, the HyFS module in it

  mkhystart.py body KERNAL.bin KERNAL.lst START.bin OUT     what follows the track
  mkhystart.py track LOADER.bin BODY OUT KIND=DRIVER ...    the track for many kinds
"""
import re
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkboothd                                         # noqa: E402

STAGE = 0x6000                          # (boot/boot.asm HY_STAGE)
LOAD, ENTRY = 0x9500, 0x9800


def pad(b):
    return b + bytes(-len(b) % 256)


def body(kernal, lst, start):
    k = bytearray(open(kernal, "rb").read())
    for l in open(lst, errors="replace"):
        m = re.match(r"([0-9A-F]{4}) (17|8D)[0-9A-F]+ .*lbsr +cf_boot ", l)
        if m:
            o = int(m.group(1), 16) - LOAD
            if m.group(2) != "17" or k[o] != 0x17:
                sys.exit("mkhystart: the call of cf_boot is not the listing's")
            k[o:o + 3] = b"\xBD" + STAGE.to_bytes(2, "big")
            break
    else:
        sys.exit("mkhystart: no call of cf_boot in " + lst)
    assert len(k) % 256 == 0
    s = pad(open(start, "rb").read())
    return b"HB" + bytes([len(k) // 256, len(s) // 256]), bytes(k), s


def fill(loader, kn, sn, data):
    b = bytearray(open(loader, "rb").read())
    if b[:2] != b"OS":
        sys.exit("mkhystart: %s is no loader" % loader)
    b[4:12] = b"".join(v.to_bytes(2, "big") for v in (kn, LOAD, ENTRY, sum(data) & 0xFFFF))
    b[12:14] = sn.to_bytes(2, "big")    # (d_dload: the starter's sectors)
    return b


def main():
    a = sys.argv[1:]
    if a[0] == "body":
        _, k, s = body(a[1], a[2], a[3])
        open(a[4], "wb").write(k + s)
        print("mkhystart: %d + %d sectors" % (len(k) // 256, len(s) // 256))
    elif a[0] == "track":
        data = open(a[2], "rb").read()
        kn = (0xFF00 - LOAD) // 256
        b = fill(a[1], kn, len(data) // 256 - kn, data)
        ents = [(int(k, 0), open(f, "rb").read()) for k, f in (x.split("=", 1) for x in a[4:])]
        t = bytearray(mkboothd.track(b, mkboothd.anydrive(ents)))
        t[mkboothd.O_BLOB:mkboothd.O_BLOB + 2] = b"\0\0"
        t[-2:] = (sum(t[:-2]) & 0xFFFF).to_bytes(2, "big")
        open(a[3], "wb").write(t)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
