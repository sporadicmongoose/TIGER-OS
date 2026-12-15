#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkpart.py - TIGER's partition table (0.748; docs/partitions.md): a hard
drive or SD card image cut into partitions, each holding a volume.

The table is the device's sector 0 (256 bytes):
    $00  "TPT1"           the mark (a device without it: one volume at 0, or
                          the old 16MB slices for IDE)
    $04  version: 1
    $05  entries used (1-7)
    $06  the device's sectors (3 bytes)
    $09  the disk's ID (4 bytes, random: as a PC's disk signature)
    $0D  reserved (3)
    $10  reserved (16)
    $20  7 entries of 32 bytes:
           $00  type ID: 00 empty, 54 TIGER, 4F NitrOS-9, 52 RS-DOS, 82 swap
           $01  flags: bit 0 the system volume, bit 1 hidden
           $02  start (3 bytes, sectors from the device's start)
           $05  size (3 bytes)
           $08  the partition's ID (4 bytes, random; shown XXXX-XXXX)
           $0C  name (16 bytes, 0-ended or full)
           $1C  reserved (4)
A TIGER or NitrOS-9 partition holds an RBF volume (its own LSN 0 at the
partition's start); RS-DOS, 35 or 40 tracks of 18; swap, TIGER's swap
file format without a file system (a header sector, then 8K slots).

    mkpart.py OUT.vhd --part TYPE:SIZEK[:NAME[:IMAGE]] ...
TYPE: tiger, nitros9, rsdos, swap. IMAGE: an image to put in (an RBF volume
or an RS-DOS disk); without it a TIGER partition gets an empty TIGER volume
(mkrbf.py), swap a swap header, the rest zeros. SIZE in K (4 sectors).

    mkpart.py --list IMAGE     the table, read back
"""
import argparse
import datetime
import os
import random
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mkrbf                                            # noqa: E402

SEC = 256
MAGIC = b"TPT1"
NENT = 7
TYPES = {"tiger": 0x54, "nitros9": 0x4F, "rsdos": 0x52, "swap": 0x82}
NAMES = {v: k for k, v in TYPES.items()}
VOL_MAX = 65536             # sectors: RBF's LSNs in the Kernal (until 24 bits)


def u24(v):
    return bytes(((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF))


def swap_header(nsec):
    import mkdsk
    return mkdsk.swap_file(((nsec - 1) * SEC) // 1024)[:SEC]


def table(parts, total, disk_id):
    t = bytearray(SEC)
    t[0:4] = MAGIC
    t[4] = 1
    t[5] = len(parts)
    t[6:9] = u24(total)
    t[9:13] = struct.pack(">I", disk_id)
    for i, p in enumerate(parts):
        e = 0x20 + 32 * i
        t[e] = p["type"]
        t[e + 1] = p.get("flags", 0)
        t[e + 2:e + 5] = u24(p["start"])
        t[e + 5:e + 8] = u24(p["size"])
        t[e + 8:e + 12] = struct.pack(">I", p["id"])
        nm = p["name"].encode()[:16]
        t[e + 12:e + 12 + len(nm)] = nm
    return bytes(t)


def read(img):
    t = img[:SEC]
    if t[0:4] != MAGIC:
        return None
    out = {"total": int.from_bytes(t[6:9], "big"), "id": struct.unpack(">I", t[9:13])[0], "parts": []}
    for i in range(t[5]):
        e = 0x20 + 32 * i
        out["parts"].append({"type": t[e], "flags": t[e + 1],
                             "start": int.from_bytes(t[e + 2:e + 5], "big"),
                             "size": int.from_bytes(t[e + 5:e + 8], "big"),
                             "id": struct.unpack(">I", t[e + 8:e + 12])[0],
                             "name": t[e + 12:e + 28].split(b"\0")[0].decode("latin-1")})
    return out


def build(specs, seed=None):
    rnd = random.Random(seed)
    parts, start = [], 1                     # (sector 0: the table)
    for s in specs:
        f = s.split(":")
        kind = f[0].lower()
        if kind not in TYPES:
            sys.exit("mkpart: unknown type %s" % kind)
        size = int(f[1]) * 4
        name = f[2] if len(f) > 2 else kind.upper()
        image = open(f[3], "rb").read() if len(f) > 3 else None
        if image is not None:
            image = image[len(image) % SEC:]  # (a JVC header off)
            size = max(size, len(image) // SEC)
        if kind in ("tiger", "nitros9") and size > VOL_MAX:
            sys.exit("mkpart: %s is %d sectors; a volume is %d at most" % (name, size, VOL_MAX))
        if image is None and kind == "tiger":
            spt = 18
            vol = mkrbf.RBFImage(size // spt, spt, name, rnd.randint(1, 0xFFFF),
                                 when=datetime.datetime(2026, 1, 1), dir_sectors=8)
            vol.add_dir("USER", [])
            image = vol.finish()
        elif image is None and kind == "swap":
            image = swap_header(size)
        parts.append({"type": TYPES[kind], "start": start, "size": size, "name": name,
                      "id": rnd.getrandbits(32) or 1, "image": image or b""})
        start += size
    if len(parts) > NENT:
        sys.exit("mkpart: %d partitions; the table holds %d" % (len(parts), NENT))
    total = start
    img = bytearray(total * SEC)
    img[:SEC] = table(parts, total, rnd.getrandbits(32) or 1)
    for p in parts:
        o = p["start"] * SEC
        img[o:o + len(p["image"])] = p["image"][:p["size"] * SEC]
    return bytes(img), parts


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out", nargs="?")
    ap.add_argument("--part", action="append", default=[])
    ap.add_argument("--list")
    ap.add_argument("--seed", type=int, default=2026)
    a = ap.parse_args()
    if a.list:
        t = read(open(a.list, "rb").read())
        if not t:
            print("%s: no partition table" % a.list)
            return
        print("%s: %d sectors, disk ID %04X-%04X" % (a.list, t["total"], t["id"] >> 16, t["id"] & 0xFFFF))
        for p in t["parts"]:
            print("  %-16s %-8s %02X  start %7d  %6dK  ID %04X-%04X" % (
                p["name"], NAMES.get(p["type"], "other"), p["type"], p["start"], p["size"] // 4,
                p["id"] >> 16, p["id"] & 0xFFFF))
        return
    data, parts = build(a.part, a.seed)
    open(a.out, "wb").write(data)
    print("%s: %d partitions, %d sectors" % (a.out, len(parts), len(data) // SEC))


if __name__ == "__main__":
    main()
