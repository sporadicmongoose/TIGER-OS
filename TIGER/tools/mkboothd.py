#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkboothd.py - a hard drive's own boot tracks (2026-12-26).

boot/boot.asm -DHDBOOT is one loader for every kind of hard drive: the
drive's boot driver (drivers/*.asm -DHDBOOT) goes at its end, and the loader
reads the drive with it. A track is 18 sectors, loaded at $2600, "OS" first,
the 16-bit sum of its other bytes in its last two.

  mkboothd.py file LOADER KERNAL OUT KIND=DRIVER ...
      the "Boot Tracks" file the install disk carries (apps/install.asm):
        0  "TBT1"           4  the loader's bytes (2)     6  drivers (1)
        7  for each: kind (1; driveType's bits 4-6), its driver's offset
           in this file (2), bytes (2)
        the loader, its descriptor filled in, then the drivers
      The installer puts the driver after the loader, its length at offset
      41, the volume's first sector at 38, and the sum.
  mkboothd.py track LOADER KERNAL OUT DRIVER [BASE]
      one finished track (tests; tools/mkhdd.py)
"""
import sys

TRACK = 18 * 256
LOAD, ENTRY = 0x9500, 0x9800
O_BASE, O_BLOB = 38, 41


def loader(path, kernal):
    b = bytearray(open(path, "rb").read())
    k = open(kernal, "rb").read()
    if b[:2] != b"OS":
        sys.exit("mkboothd: %s is no boot loader" % path)
    n = (len(k) + 255) // 256
    b[4:12] = b"".join(v.to_bytes(2, "big") for v in (n, LOAD, ENTRY, sum(k) & 0xFFFF))
    return b


def track(b, drv, base=0):
    b = bytearray(b)
    b[O_BASE:O_BASE + 3] = base.to_bytes(3, "big")
    b[O_BLOB:O_BLOB + 2] = len(drv).to_bytes(2, "big")
    t = b + drv
    if len(t) > TRACK - 2:
        sys.exit("mkboothd: %d bytes do not fit a track" % len(t))
    t += bytes(TRACK - 2 - len(t))
    return bytes(t) + (sum(t) & 0xFFFF).to_bytes(2, "big")


def main():
    a = sys.argv[1:]
    if a[0] == "track":
        open(a[3], "wb").write(track(loader(a[1], a[2]), open(a[4], "rb").read(),
                                     int(a[5], 0) if len(a) > 5 else 0))
        return
    b = loader(a[1], a[2])
    ents = [(int(k, 0), open(f, "rb").read()) for k, f in (x.split("=", 1) for x in a[4:])]
    o = 7 + 5 * len(ents) + len(b)
    head, body = b"TBT1" + len(b).to_bytes(2, "big") + bytes([len(ents)]), b""
    for k, d in ents:
        track(b, d)                     # (it fits)
        head += bytes([k]) + (o + len(body)).to_bytes(2, "big") + len(d).to_bytes(2, "big")
        body += d
    out = head + bytes(b) + body
    open(a[3], "wb").write(out)
    print("%s: a loader of %d bytes, %d drivers, %d bytes" % (a[3], len(b), len(ents), len(out)))


if __name__ == "__main__":
    main()
