#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_devtab.py - (0.722) the I/O manager's device table: the I/O Library's
IO_DEVLIST, IO_DEVINFO and IO_DEVFIND (apps/ioldev.asm) over a table laid
out as Start-up makes it (apps/sudev.asm; include/devtab.inc).

The built I/O Library run in sim6809. Three drives: A the 720K system disk,
B the 720K Applications disk, C a floppy drive with no disk (its reads
fail). SetDevice and ReadLSN answered here. Checked:

  - no table (devTab 0, or a page without "TDEV"): every call DEV_NOT_FOUND
  - IO_DEVLIST walks 0, 1, 2 and stops
  - IO_DEVINFO: each disk's file system, ID, date, size and volume name
    from its sector 0; the empty drive: DF_MEDIA cleared, no name; the
    caller's drive as it was
  - IO_DEVFIND by legacy letter ("b", "C:"), short name ("fd1"), volume
    name (any case, with or without ":"), disk ID; unknown names refused
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, LIB = 0x0400, 0xDEAD, 0x4000
NAME, PAGE = 0x0600, 0x79

API = {}
for line in open(os.path.join(BUILD, "geosapi.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        API[m.group(1)] = int(m.group(2), 16)
MM = {}
for f in ("include/memmap.inc", "include/geosconst.inc", "include/iolib.inc",
          "include/devtab.inc", "build/coco2/geosvars.inc"):
    for line in open(os.path.join(HERE, "..", f)):
        m = re.match(r"(\w+)\s+equ\s+(\$?)([0-9A-Fa-f]+)\b", line)
        if m:
            MM[m.group(1)] = int(m.group(3), 16 if m.group(2) else 10)


def image(name):
    d = open(os.path.join(BUILD, name), "rb").read()
    return d[len(d) % 256:]


class Bus:
    def __init__(self, disks):
        self.m = bytearray(65536)
        self.disks = disks
        self.events = []

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def load_lib(bus):
    mod = open(os.path.join(BUILD, "iolib.mod"), "rb").read()
    bus.m[LIB:LIB + len(mod) + MM["DEV_SIZE"] * 64] = bytes(len(mod) + MM["DEV_SIZE"] * 64)
    bus.m[LIB:LIB + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    return LIB + ((mod[exp] << 8) | mod[exp + 1])


def call(bus, entry, ix, a=0, b=0, x=0, y=0):
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y = 0, a, b, x, y
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    bus.m[MM["tkIx"]] = ix
    cpu.pc = entry
    for _ in range(3000000):
        if cpu.pc == DONE:
            return cpu
        if cpu.pc in KCALL:
            KCALL[cpu.pc](bus, cpu)
            cpu.pc = cpu.pull16("s")
            continue
        cpu.step()
    raise SystemExit("did not return")


def ok(cpu, carry=False, x=0):
    cpu.cc = (cpu.cc & ~1) | (1 if carry else 0)
    cpu.x = x


def k_setdev(bus, cpu):
    bus.m[MM["curDrive"]] = cpu.a & 3
    bus.events.append(("set", cpu.a & 3))
    ok(cpu)


def k_rd(bus, cpu):
    d = bus.disks.get(bus.m[MM["curDrive"]])
    if d is None:
        ok(cpu, True, MM["DEV_NOT_FOUND"])
        return
    lsn = cpu.d
    bus.m[cpu.x:cpu.x + 256] = d[lsn * 256:lsn * 256 + 256]
    ok(cpu)


KCALL = {API["SetDevice"]: k_setdev, API["ReadLSN"]: k_rd}
FAIL = []


def check(label, got, want):
    good = got == want
    print("  %-56s %s" % (label, "ok" if good else "FAIL: %r, wanted %r" % (got, want)))
    if not good:
        FAIL.append(label)


def table(bus):
    """three floppy drives, as apps/sudev.asm makes them"""
    t = bytearray(256)
    t[0:6] = b"TDEV\x01\x03"
    for i, fl in enumerate((0xBD, 0x39, 0x39)):
        e = 32 + i * 32
        t[e] = MM["DK_DISK"]
        t[e + 1] = fl
        t[e + 2] = i
        t[e + 4] = ord("A") + i
        t[e + 6:e + 9] = b"FD%d" % i
        t[e + 22:e + 25] = bytes((80, 2, 18))
    bus.m[PAGE * 256:PAGE * 256 + 256] = t
    bus.m[MM["devTab"]] = PAGE


def ent(bus, n):
    a = PAGE * 256 + 32 + n * 32
    return bus.m[a:a + 32]


def cstr(bus, a):
    e = bus.m.index(0, a)
    return bytes(bus.m[a:e])


def find(bus, e, s):
    bus.m[NAME:NAME + len(s) + 1] = s + b"\0"
    c = call(bus, e, MM["IO_DEVFIND"], b=0, x=NAME)
    return None if c.cc & 1 else c.a


def main():
    sysd, apps = image("tigeros.dsk"), image("applications.dsk")
    bus = Bus({0: sysd, 1: apps})
    e = load_lib(bus)
    nf = MM["DEV_NOT_FOUND"]

    print("no table:")
    c = call(bus, e, MM["IO_DEVLIST"], a=0)
    check("IO_DEVLIST, devTab 0", (c.cc & 1, c.x), (1, nf))
    bus.m[MM["devTab"]] = PAGE
    c = call(bus, e, MM["IO_DEVINFO"], a=0)
    check("IO_DEVINFO, a page with no TDEV", (c.cc & 1, c.x), (1, nf))

    table(bus)
    print("IO_DEVLIST:")
    got, a = [], 0
    while True:
        c = call(bus, e, MM["IO_DEVLIST"], a=a)
        if c.cc & 1:
            break
        got.append((c.a, c.x))
        a = c.a + 1
    check("devices", got, [(i, PAGE * 256 + 32 + i * 32) for i in range(3)])

    print("IO_DEVINFO:")
    bus.m[MM["curDrive"]] = 1
    for n, img, nm in ((0, sysd, b"TIGER OS"), (1, apps, b"Applications")):
        c = call(bus, e, MM["IO_DEVINFO"], a=n)
        d = ent(bus, n)
        check("%s: carry, A, X" % nm.decode(), (c.cc & 1, c.a, c.x), (0, n, PAGE * 256 + 32 + n * 32))
        check("  file system RBF, DF_MEDIA", (d[MM["DE_FS"]], d[1] & MM["DF_MEDIA"]),
              (MM["FS_RBF"], MM["DF_MEDIA"]))
        check("  disk ID", bytes(d[12:14]), img[14:16])
        check("  date", bytes(d[14:19]), img[26:31])
        check("  size", bytes(d[19:22]), img[0:3])
        check("  name", cstr(bus, c.y).upper(), nm.upper())
    check("caller's drive as it was", bus.m[MM["curDrive"]], 1)
    c = call(bus, e, MM["IO_DEVINFO"], a=2)
    d = ent(bus, 2)
    check("empty drive: carry clear, no DF_MEDIA, no name",
          (c.cc & 1, d[1] & MM["DF_MEDIA"], d[MM["DE_FS"]], bus.m[c.y]), (0, 0, 0, 0))
    c = call(bus, e, MM["IO_DEVINFO"], a=3)
    check("device 3 (none)", (c.cc & 1, c.x), (1, nf))

    print("IO_DEVFIND:")
    check("\"b\"", find(bus, e, b"b"), 1)
    check("\"C:\"", find(bus, e, b"C:"), 2)
    check("\"fd1\"", find(bus, e, b"fd1"), 1)
    check("\"FD0:\"", find(bus, e, b"FD0:"), 0)
    check("\"applications\"", find(bus, e, b"applications"), 1)
    check("\"Applications:\"", find(bus, e, b"Applications:"), 1)
    check("\"tiger os\"", find(bus, e, b"tiger os"), 0)
    check("\"E\" (no such letter)", find(bus, e, b"E"), None)
    check("\"Work\" (no such volume)", find(bus, e, b"Work"), None)
    check("\"\"", find(bus, e, b""), None)
    did = (apps[14] << 8) | apps[15]
    c = call(bus, e, MM["IO_DEVFIND"], b=1, x=did)
    check("by disk ID", (c.cc & 1, c.a), (0, 1))
    c = call(bus, e, MM["IO_DEVFIND"], b=1, x=did ^ 0x5555)
    check("unknown disk ID", (c.cc & 1, c.x), (1, nf))

    if FAIL:
        raise SystemExit("test_devtab: %d failed" % len(FAIL))
    print("test_devtab: all passed")


if __name__ == "__main__":
    main()
