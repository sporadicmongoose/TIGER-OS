#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_registry.py - (0.703) the registry, the I/O Library's IO_RGET,
IO_RSET, IO_RDEL, IO_RLIST and IO_RMAKE (apps/iolreg.asm).

The built I/O Library run in sim6809 against a copy of the release's hard
drive image (build/coco2/tigerhd.vhd): SetDevice, OpenDisk, ReadLSN and
WriteLSN answered here from the image. Checked:

  - a floppy system (the system drive's kind 0): no registry, FILE_NOT_FOUND
  - a hard drive system with none: IO_RGET says FILE_NOT_FOUND; IO_RMAKE
    makes "TIGER Registry" (2K, one segment, in the top folder, the map's
    bits set, the header); a second IO_RMAKE changes nothing
  - IO_RSET, IO_RGET of several keys; the same value again writes nothing;
    a longer value; IO_RDEL; IO_RLIST by a start of names
  - the library read again (nothing remembered) finds the registry
  - full: INSUFF_SPACE; names over 31 characters, values over 128 refused
  - the caller's drive (0, a floppy) selected and opened again after each
    call on the system drive (2)
"""
import os
import re
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, LIB = 0x0400, 0xDEAD, 0x4000
NAME, BUF, VAL = 0x0600, 0x0700, 0x0800

API = {}
for line in open(os.path.join(BUILD, "geosapi.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        API[m.group(1)] = int(m.group(2), 16)
MM = {}
for f in ("include/memmap.inc", "include/geosconst.inc", "include/iolib.inc",
          "build/coco2/geosvars.inc"):
    for line in open(os.path.join(HERE, "..", f)):
        m = re.match(r"(\w+)\s+equ\s+(\$?)([0-9A-Fa-f]+)\b", line)
        if m:
            MM[m.group(1)] = int(m.group(3), 16 if m.group(2) else 10)


class Bus:
    def __init__(self, disk):
        self.m = bytearray(65536)
        self.disk = disk
        self.writes = []
        self.events = []
        self.cur = 0

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def load_lib(bus, path=None):
    mod = open(path or os.path.join(BUILD, "iolib.mod"), "rb").read()
    bus.m[LIB:LIB + 0x1000 + 1024] = bytes(0x1000 + 1024)
    bus.m[LIB:LIB + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    return LIB + ((mod[exp] << 8) | mod[exp + 1])


def call(bus, entry, ix, x=0, y=0, b=0):
    """IOCall routine ix (its number x 3 in tkIx), the Kernal's calls here"""
    cpu = CPU(bus)
    cpu.dp, cpu.b, cpu.x, cpu.y = 0, b, x, y
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    bus.m[MM["tkIx"]] = ix
    cpu.pc = entry
    for _ in range(3000000):
        pc = cpu.pc
        if pc == DONE:
            return cpu
        if pc in KCALL:
            KCALL[pc](bus, cpu)
            cpu.pc = cpu.pull16("s")
            continue
        cpu.step()
    raise SystemExit("did not return")


def ok(cpu, carry=False, x=0):
    cpu.cc &= ~1
    if carry:
        cpu.cc |= 1
    cpu.x = x


def k_setdev(bus, cpu):
    d = cpu.a & 3 if cpu.a >= 8 else cpu.a & 3
    bus.m[MM["curDrive"]] = d
    bus.events.append(("set", d))
    ok(cpu)


def k_open(bus, cpu):
    bus.events.append(("open", bus.m[MM["curDrive"]]))
    ok(cpu)


def k_rd(bus, cpu):
    assert bus.m[MM["curDrive"]] == 2, "read on drive %d" % bus.m[MM["curDrive"]]
    lsn = cpu.d
    bus.m[cpu.x:cpu.x + 256] = bus.disk[lsn * 256:lsn * 256 + 256]
    ok(cpu)


def k_wr(bus, cpu):
    assert bus.m[MM["curDrive"]] == 2, "write on drive %d" % bus.m[MM["curDrive"]]
    lsn = cpu.d
    bus.disk[lsn * 256:lsn * 256 + 256] = bus.m[cpu.x:cpu.x + 256]
    bus.writes.append(lsn)
    ok(cpu)


KCALL = {API["SetDevice"]: k_setdev, API["OpenDisk"]: k_open,
         API["ReadLSN"]: k_rd, API["WriteLSN"]: k_wr}

FAIL = []


def check(label, got, want):
    good = got == want
    print("  %-52s %s" % (label, "ok" if good else "FAIL: %r, wanted %r" % (got, want)))
    if not good:
        FAIL.append(label)


def put(bus, a, s):
    bus.m[a:a + len(s) + 1] = s + b"\0"


def carry(cpu):
    return cpu.cc & 1


def rget(bus, e, name, most=128):
    put(bus, NAME, name)
    c = call(bus, e, MM["IO_RGET"], NAME, BUF, most)
    return (None if carry(c) else bytes(bus.m[BUF:BUF + min(c.b, most)])), c


def rset(bus, e, name, val):
    put(bus, NAME, name)
    bus.m[VAL:VAL + len(val)] = val
    return call(bus, e, MM["IO_RSET"], NAME, VAL, len(val))


def dir_find(disk, fdl, name):
    """the entry named so in the folder whose descriptor is fdl -> its descriptor"""
    S = lambda n: disk[n * 256:n * 256 + 256]
    fd = S(fdl)
    size, off = int.from_bytes(fd[9:13], "big"), 0
    want = name[:-1] + bytes([name[-1] | 0x80])
    for g in range(0x10, 0xF0, 5):
        lsn, n = int.from_bytes(fd[g:g + 3], "big"), int.from_bytes(fd[g + 3:g + 5], "big")
        if n == 0:
            break
        for s_ in range(lsn, lsn + n):
            d = S(s_)
            for i in range(0, 256, 32):
                if off < size and d[i:i + len(want)] == want:
                    return int.from_bytes(d[i + 29:i + 32], "big")
                off += 32
    return None


def root_of(disk):
    return int.from_bytes(disk[8:11], "big")


def find_reg(disk, where="System"):
    """(0.705) the registry in System (where="System") or the top folder"""
    root = root_of(disk)
    if where != "System":
        return dir_find(disk, root, b"TIGER Registry")
    sysf = dir_find(disk, root, b"System")
    return dir_find(disk, sysf, b"TIGER Registry")


def main():
    tmp = tempfile.mkdtemp()
    img = os.path.join(tmp, "hd.vhd")
    shutil.copy(os.path.join(BUILD, "tigerhd.vhd"), img)
    disk = bytearray(open(img, "rb").read())
    bus = Bus(disk)
    e = load_lib(bus)
    m = bus.m
    m[MM["curDrive"]] = 0
    m[MM["sysDrv"]] = 2
    dt = MM["driveType"]

    print("a floppy system")
    m[dt + 2] = 0x0F                         # kind 0
    v, c = rget(bus, e, b"Sound/Device")
    check("IO_RGET: FILE_NOT_FOUND", (carry(c), c.x), (1, MM["FILE_NOT_FOUND"]))
    check("  no drive changed", bus.events, [])

    print("a hard drive system, no registry yet")
    m[dt + 2] = 0x40 | 0x0F                  # a hard drive kind
    if find_reg(disk) is not None or find_reg(disk, "top") is not None:
        raise SystemExit("the image has a registry already")
    v, c = rget(bus, e, b"Sound/Device")
    check("IO_RGET: FILE_NOT_FOUND", (carry(c), c.x), (1, MM["FILE_NOT_FOUND"]))
    check("  drive 0 back, opened", bus.events[-2:], [("set", 0), ("open", 0)])
    c = call(bus, e, MM["IO_RMAKE"])
    check("IO_RMAKE", carry(c), 0)
    fd = find_reg(disk)
    check("  \"TIGER Registry\" in System, not the top folder",
          (fd is not None, find_reg(disk, "top")), (True, None))
    if fd is None:
        return
    f = disk[fd * 256:fd * 256 + 256]
    st, n = int.from_bytes(f[0x11:0x13], "big"), int.from_bytes(f[0x13:0x15], "big")
    check("  one segment of 8 sectors, size 2048", (n, int.from_bytes(f[9:13], "big"), f[0x15:0x1A]),
          (8, 2048, bytes(5)))
    check("  its header", bytes(disk[st * 256:st * 256 + 8]), b"TREG\x01\0\0\0")
    check("  protected (attributes $01)", f[0], 0x01)
    bit = lambda l: (disk[256 + l // 8] >> (7 - l % 8)) & 1
    check("  the map's bits (descriptor and sectors)", [bit(l) for l in range(fd, st + 8)], [1] * (st + 8 - fd))
    bus.writes = []
    c = call(bus, e, MM["IO_RMAKE"])
    check("IO_RMAKE again: nothing written", (carry(c), bus.writes), (0, []))

    print("keys")
    c = rset(bus, e, b"Sound/Device", b"\x01\x02")
    check("IO_RSET Sound/Device", carry(c), 0)
    c = rset(bus, e, b"Speech/Voice", b"\x05\x06")
    c2 = rset(bus, e, b"Input/Settings", bytes(range(16)))
    check("IO_RSET two more", (carry(c), carry(c2)), (0, 0))
    v, c = rget(bus, e, b"Sound/Device")
    check("IO_RGET Sound/Device", (v, c.b), (b"\x01\x02", 2))
    v, c = rget(bus, e, b"Input/Settings", 4)
    check("IO_RGET 4 of 16: the first 4, B = 16", (v, c.b), (bytes(range(4)), 16))
    v, c = rget(bus, e, b"Sound/Dev")
    check("IO_RGET a name's start only: not found", v, None)
    bus.writes = []
    c = rset(bus, e, b"Sound/Device", b"\x01\x02")
    check("IO_RSET the same: nothing written", (carry(c), bus.writes), (0, []))
    c = rset(bus, e, b"Sound/Device", b"\x09\x08")
    check("IO_RSET changed in place: one write", (carry(c), len(bus.writes)), (0, 1))
    c = rset(bus, e, b"Sound/Device", b"longer value")
    v, c = rget(bus, e, b"Sound/Device")
    check("IO_RSET a longer value", v, b"longer value")
    v, c = rget(bus, e, b"Speech/Voice")
    check("  the others kept", v, b"\x05\x06")
    c = rset(bus, e, b"Sound/Empty", b"")
    v, c = rget(bus, e, b"Sound/Empty")
    check("IO_RSET 0 bytes", (v, c.b), (b"", 0))

    names = []
    put(bus, NAME + 64, b"Sound/")
    for i in range(5):
        c = call(bus, e, MM["IO_RLIST"], NAME + 64, BUF, i)
        if carry(c):
            break
        names.append(bytes(m[BUF:BUF + 32]).split(b"\0")[0])
    check("IO_RLIST \"Sound/\"", names, [b"Sound/Device", b"Sound/Empty"])
    put(bus, NAME + 64, b"")
    c = call(bus, e, MM["IO_RLIST"], NAME + 64, BUF, 3)
    check("IO_RLIST \"\" the 4th", bytes(m[BUF:BUF + 32]).split(b"\0")[0], b"Sound/Empty")
    c = call(bus, e, MM["IO_RLIST"], NAME + 64, BUF, 4)
    check("IO_RLIST past the end", (carry(c), c.x), (1, MM["FILE_NOT_FOUND"]))

    put(bus, NAME, b"Speech/Voice")
    c = call(bus, e, MM["IO_RDEL"], NAME)
    v, c2 = rget(bus, e, b"Speech/Voice")
    check("IO_RDEL Speech/Voice", (carry(c), v), (0, None))
    v, c2 = rget(bus, e, b"Input/Settings")
    check("  after it, Input/Settings", v, bytes(range(16)))
    put(bus, NAME, b"Speech/Voice")
    c = call(bus, e, MM["IO_RDEL"], NAME)
    check("IO_RDEL again: FILE_NOT_FOUND", (carry(c), c.x), (1, MM["FILE_NOT_FOUND"]))

    print("limits")
    c = rset(bus, e, b"A" * 32, b"x")
    check("a 32-character name refused", (carry(c), c.x), (1, MM["INSUFF_SPACE"]))
    c = rset(bus, e, b"A" * 31, b"x")
    check("a 31-character name taken", carry(c), 0)
    c = rset(bus, e, b"Big/Value", bytes(129))
    check("129 bytes refused", (carry(c), c.x), (1, MM["INSUFF_SPACE"]))
    c = rset(bus, e, b"Big/Value", bytes(range(128)))
    v, c = rget(bus, e, b"Big/Value")
    check("128 bytes taken", v, bytes(range(128)))

    print("the library read again")
    e = load_lib(bus)
    v, c = rget(bus, e, b"Big/Value")
    check("IO_RGET finds the registry", v, bytes(range(128)))

    print("full")
    i = 0
    while True:
        c = rset(bus, e, b"Fill/%03d" % i, bytes([i]) * 100)
        if carry(c):
            break
        i += 1
        if i > 100:
            break
    check("INSUFF_SPACE when full (after %d)" % i, (carry(c), c.x), (1, MM["INSUFF_SPACE"]))
    check("  2K holds 13-15 of 109 bytes beside the rest", 12 <= i <= 16, True)
    ok_all = True
    for j in range(i):
        v, c = rget(bus, e, b"Fill/%03d" % j)
        ok_all &= v == bytes([j]) * 100
    check("  every one read back", ok_all, True)
    v, c = rget(bus, e, b"Input/Settings")
    check("  the earlier keys kept", v, bytes(range(16)))
    check("drive 0 current at the end", m[MM["curDrive"]], 0)
    open(img, "wb").write(disk)

    print("0.703-0.704's registry (the top folder) moved into System")
    disk2 = bytearray(open(os.path.join(BUILD, "tigerhd.vhd"), "rb").read())
    bus2 = Bus(disk2)
    m2 = bus2.m
    m2[MM["curDrive"]], m2[MM["sysDrv"]] = 0, 2
    m2[MM["driveType"] + 2] = 0x40 | 0x0F
    old = os.path.join(HERE, "testdata_iolib_0704.mod")
    e2 = load_lib(bus2, old)
    call(bus2, e2, MM["IO_RMAKE"])
    rset(bus2, e2, b"Old/Key", b"kept")
    ofd = find_reg(disk2, "top")
    check("  made by 0.704 in the top folder", (ofd is not None, find_reg(disk2)), (True, None))
    e2 = load_lib(bus2)
    v, c = rget(bus2, e2, b"Old/Key")
    check("  0.705 reads it", v, b"kept")
    check("  now in System, the same file", (find_reg(disk2), find_reg(disk2, "top")), (ofd, None))
    check("  protected", disk2[ofd * 256], 0x01)
    shutil.rmtree(tmp)


if __name__ == "__main__":
    main()
    print("test_registry: %s" % ("all passed" if not FAIL else "%d FAILED" % len(FAIL)))
    sys.exit(1 if FAIL else 0)
