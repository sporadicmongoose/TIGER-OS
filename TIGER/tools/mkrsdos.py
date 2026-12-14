#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Make an RS-DOS disk image (35 tracks, one side, 18 sectors of 256 bytes:
161,280 bytes, no header) holding a few files of each RS-DOS type, to test
TIGER's RS-DOS reader.

Track 17: sector 2 the file allocation table (68 granules of 9 sectors:
$FF free, 0-67 the next granule, $C0+n the last with n sectors used),
sectors 3-11 the directory (32-byte entries: name 8, extension 3, type,
ASCII flag, first granule, bytes used in the last sector).

usage: mkrsdos.py OUT.dsk"""
import sys

SPT, TRACKS = 18, 35
FILES = [  # name, ext, type (0 BASIC, 1 data, 2 machine language, 3 text), ASCII, size
    ("HELLO", "BAS", 0, False, 300),
    ("LISTING", "BAS", 0, True, 1200),
    ("SCORES", "DAT", 1, False, 5000),
    ("GAME", "BIN", 2, False, 9000),
    ("README", "TXT", 3, True, 800),
    ("NOEXT", "", 1, True, 100),
]


def gran_lsn(g):
    """a granule's first LSN: 2 a track, track 17 skipped"""
    t = g // 2
    if t >= 17:
        t += 1
    return t * SPT + (g % 2) * 9


def main():
    img = bytearray(b"\xFF" * (SPT * 256 * TRACKS))
    fat = bytearray(b"\xFF" * 256)
    fat[68:] = bytes(256 - 68)
    dirs = bytearray(b"\xFF" * (9 * 256))
    nxt = 0
    for i, (nm, ext, ty, asc, size) in enumerate(FILES):
        data = bytes((i * 7 + k) & 0xFF for k in range(size))
        sectors = (size + 255) // 256
        grans = (sectors + 8) // 9
        first = nxt
        for j in range(grans):
            g = nxt
            nxt += 1
            chunk = data[j * 2304:(j + 1) * 2304]
            img[gran_lsn(g) * 256:gran_lsn(g) * 256 + len(chunk)] = chunk
            if j < grans - 1:
                fat[g] = nxt
            else:
                fat[g] = 0xC0 + (sectors - 9 * j)
        last = size % 256 or 256
        e = (nm.ljust(8) + ext.ljust(3)).encode() + bytes([ty, 0xFF if asc else 0, first]) \
            + last.to_bytes(2, "big") + bytes(16)
        dirs[i * 32:i * 32 + 32] = e
    t17 = 17 * SPT * 256
    img[t17:t17 + SPT * 256] = bytes(SPT * 256)
    img[t17 + 256:t17 + 512] = fat
    img[t17 + 512:t17 + 512 + len(dirs)] = dirs
    open(sys.argv[1], "wb").write(img)


if __name__ == "__main__":
    main()
