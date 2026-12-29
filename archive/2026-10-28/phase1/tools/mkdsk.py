#!/usr/bin/env python3
"""mkdsk.py - build a CoCo .DSK disk image (JVC/headerless, 256-byte sectors).

Makes a blank, RS-DOS-formatted 35-track single-sided disk and puts a boot
image on track 34, which Disk BASIC 1.1's DOS command loads. With --kernal,
the Kernal image is written to whole sectors from track 28 sector 1 (the
system area, tracks 28-33, up to 108 sectors) and the boot descriptor at
offset 4 of the boot image is filled in:

    +4 track  +5 sector  +6 count (BE)  +8 load  +10 entry  +12 checksum

The Kernal checksum is the 16-bit sum of the Kernal padded to whole sectors.
The granules the system area uses are marked as allocated in the FAT.

The boot image is padded to a full track (18 x 256 = 4608 bytes). Its last
two bytes are replaced by a 16-bit big-endian checksum (sum of all the
preceding bytes), so the boot code can confirm the whole track was loaded.

Usage: mkdsk.py --boot BOOT.BIN [--kernal KERNAL.BIN] [--load 0x9800]
                 [--tracks 35] OUT.DSK
"""
import argparse
import sys

SECTOR = 256
SPT = 18
BOOT_TRACK = 34
DIR_TRACK = 17
KERNAL_TRACK = 28
SYSTEM_TRACKS = range(28, 34)


def offset(track, sector):
    return (track * SPT + (sector - 1)) * SECTOR


def granules(track):
    g = 2 * track if track < DIR_TRACK else 2 * (track - 1)
    return (g, g + 1)


def build(boot, tracks, kernal=None, load=0x9800, entry=None):
    img = bytearray([0xFF]) * (tracks * SPT * SECTOR)

    # RS-DOS directory track: sector 2 is the granule table (FAT).
    # Mark the boot track's two granules (66, 67) as used so Disk BASIC
    # never writes over them. $C9 = last granule of a file, 9 sectors used.
    fat = offset(DIR_TRACK, 2)
    for g in (66, 67):
        img[fat + g] = 0xC9

    if kernal is not None:
        count = (len(kernal) + SECTOR - 1) // SECTOR
        if count > len(SYSTEM_TRACKS) * SPT:
            sys.exit("Kernal is %d sectors; the system area holds %d"
                     % (count, len(SYSTEM_TRACKS) * SPT))
        data = bytearray(kernal) + bytearray(count * SECTOR - len(kernal))
        # the loader skips $BFE0-$BFFF (bus hole, not readable RAM)
        hole = range(0xBFE0 - load, 0xC000 - load)
        kcsum = sum(b for i, b in enumerate(data) if i not in hole) & 0xFFFF
        start = offset(KERNAL_TRACK, 1)
        img[start:start + len(data)] = data
        last_track = KERNAL_TRACK + (count - 1) // SPT
        for t in range(KERNAL_TRACK, last_track + 1):
            for g in granules(t):
                img[fat + g] = 0xC9
        if boot is None:
            sys.exit("--kernal needs --boot")
        boot = bytearray(boot)
        if boot[:2] != b"OS" or len(boot) < 14:
            sys.exit("boot image has no descriptor")
        e = load if entry is None else entry
        boot[4:14] = bytes([KERNAL_TRACK, 1, count >> 8, count & 0xFF,
                            load >> 8, load & 0xFF, e >> 8, e & 0xFF,
                            kcsum >> 8, kcsum & 0xFF])
        print("kernal: %d bytes, %d sectors from track %d, load $%04X, "
              "checksum $%04X" % (len(kernal), count, KERNAL_TRACK, load, kcsum))

    if boot is not None:
        size = SPT * SECTOR
        if len(boot) > size - 2:
            sys.exit("boot image is %d bytes; the track holds %d"
                     % (len(boot), size - 2))
        data = bytearray(boot) + bytearray(size - len(boot))
        csum = sum(data[:size - 2]) & 0xFFFF
        data[size - 2] = csum >> 8
        data[size - 1] = csum & 0xFF
        start = offset(BOOT_TRACK, 1)
        img[start:start + size] = data
        print("boot track: %d bytes used, checksum $%04X" % (len(boot), csum))
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--boot", help="raw boot image for track 34")
    ap.add_argument("--kernal", help="raw Kernal image for the system area")
    ap.add_argument("--load", type=lambda v: int(v, 0), default=0x9800)
    ap.add_argument("--tracks", type=int, default=35)
    ap.add_argument("out")
    a = ap.parse_args()
    boot = open(a.boot, "rb").read() if a.boot else None
    kernal = open(a.kernal, "rb").read() if a.kernal else None
    img = build(boot, a.tracks, kernal, a.load)
    open(a.out, "wb").write(img)
    print("%s: %d tracks, %d bytes" % (a.out, a.tracks, len(img)))


if __name__ == "__main__":
    main()
