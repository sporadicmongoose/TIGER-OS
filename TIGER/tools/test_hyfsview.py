#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_hyfsview.py - (2026-12-21) the "HyFS" module (drivers/hyfsview.asm)
in sim6809, on volumes made by tools/hyfs.py: the RBF view it shows the
Kernal, sector by sector. The I/O Manager's plain read and write are a
trap here that reads and writes the image.

Checks: LSN 0 as an RBF identification sector; with 256-byte clusters
(TIGER's format) the RBF map exactly as the HyFS map says; descriptors as
RBF FDs (size, segments); folder blocks as RBF folder sectors."""
import os
import re
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
import hyfs                                                   # noqa: E402

ROOT = os.path.join(HERE, "..")
B = os.path.join(ROOT, "build", "coco2")
FAIL = []


def check(label, ok):
    print("  %-62s %s" % (label, "ok" if ok else "FAIL"))
    if not ok:
        FAIL.append(label)


# the module, assembled again for its listing (position-independent)
tmp = tempfile.mkdtemp()
lst, raw = os.path.join(tmp, "hv.lst"), os.path.join(tmp, "hv.raw")
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "drivers", "-DTARGET=2", "--format=raw", "--list=" + lst, "-o", raw,
                "drivers/hyfsview.asm"], cwd=ROOT, check=True)
SY = {}
for line in open(lst, errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SY:
        SY[m.group(2)] = int(m.group(1), 16)
GV = {}
for line in open(os.path.join(B, "geosvars.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m:
        GV[m.group(1)] = int(m.group(2), 16)

BASE, BUF, STUB_R, STUB_W, RET = 0x5000, 0x2000, 0xF000, 0xF010, 0xDEAD


class Bus:
    def __init__(self):
        self.m = bytearray(65536)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


class View:
    """the module over one volume image (drive 0)"""

    def __init__(self, img):
        self.img = img
        self.bus = Bus()
        mod = open(raw, "rb").read()
        self.bus.m[BASE:BASE + len(mod)] = mod
        self.bus.m[GV["curDrive"]] = 8          # drive A (anda #3: 0)
        self.writes = []

    def _sec(self, lsn):
        return self.img[lsn * 256:(lsn + 1) * 256]

    def call(self, entry, lsn, data=None):
        cpu = CPU(self.bus)
        cpu.dp = 0
        cpu.s = 0x03FE
        self.bus.m[0x3FE], self.bus.m[0x3FF] = RET >> 8, RET & 255
        cpu.a, cpu.b = lsn >> 8, lsn & 255
        cpu.x = BUF
        cpu.y = STUB_R if entry == 0 else STUB_W
        if data is not None:
            self.bus.m[BUF:BUF + 256] = data
        cpu.pc = BASE + SY["rv_tab"] + entry
        for _ in range(3000000):
            if cpu.pc == RET:
                return cpu
            if cpu.pc in (STUB_R, STUB_W):      # the I/O Manager's plain
                n, x = cpu.d, cpu.x             #   read or write
                if cpu.pc == STUB_R:
                    self.bus.m[x:x + 256] = self._sec(n)
                else:
                    self.img[n * 256:(n + 1) * 256] = self.bus.m[x:x + 256]
                    self.writes.append(n)
                cpu.cc &= ~1
                cpu.x = 0
                pc = (self.bus.m[cpu.s] << 8) | self.bus.m[cpu.s + 1]
                cpu.s += 2
                cpu.pc = pc
                continue
            cpu.step()
        raise SystemExit("the module did not return (LSN %d)" % lsn)

    def read(self, lsn):
        cpu = self.call(0, lsn)
        return cpu, bytes(self.bus.m[BUF:BUF + 256])


def rbf_map_expected(v, sectors):
    """the exact RBF map of a 256-byte-cluster volume, a bit a sector"""
    bits = bytearray((sectors + 7) // 8 + 2048)
    for n in range(len(bits) * 8):
        if n < v.z_start or n >= v.z_start + v.z_clusters or v.used(n - v.z_start):
            bits[n >> 3] |= 0x80 >> (n & 7)
    return bits


def rbf_name(e):
    n = bytearray()
    for c in e[:29]:
        n.append(c & 0x7F)
        if c & 0x80:
            break
    return bytes(n)


when = hyfs.fmt_time((2026, 12, 21, 9, 0, 0))
img = bytearray()
v = hyfs.format_volume(img, 9000, b"View", 0, when=when, vid=0x1234)
v.makedirs("/USER/Pete", when)
v.put("/USER/Pete/note", b"Hello\r" * 100, when=when)
for i in range(11):
    v.put("/USER/f%02d" % i, bytes([i]) * (100 * i + 1), when=when)
check("the volume made sound", v.check() == [])

print("LSN 0 and the map (256-byte clusters)")
hv = View(img)
cpu, s0 = hv.read(0)
check("LSN 0: carry clear", not cpu.cc & 1)
check("DD.TOT = 9000", (s0[0] << 16 | s0[1] << 8 | s0[2]) == 9000)
check("DD.BIT = 1", s0[6:8] == b"\0\x01")
root = v.c_lsn(v.root)
check("DD.DIR = the root's descriptor (%d)" % root, (s0[8] << 16 | s0[9] << 8 | s0[10]) == root)
exp = rbf_map_expected(v, 9000)
nmap = (9000 + 2047) // 2048
good = True
for m in range(nmap):
    _, s = hv.read(1 + m)
    if s != bytes(exp[m * 256:(m + 1) * 256]):
        good = False
        print("    map sector %d differs" % (1 + m))
check("the RBF map exact, %d sectors" % nmap, good)

print("descriptors and folders")
_, fd = hv.read(root)
check("the root's FD: a folder (FD.ATT bit 7)", fd[0] & 0x80)
segs = [(fd[0x10 + 5 * k] << 16 | fd[0x11 + 5 * k] << 8 | fd[0x12 + 5 * k],
         fd[0x13 + 5 * k] << 8 | fd[0x14 + 5 * k]) for k in range(48)]
segs = [s for s in segs if s[1]]
check("its blocks as segments (%d)" % len(segs), len(segs) >= 1)
_, ds = hv.read(segs[0][0])
names = [rbf_name(ds[k * 32:k * 32 + 29]) for k in range(8) if ds[k * 32]]
check("the root lists USER (%s)" % names, names == [b"USER"])
ua = v.walk("/USER")
_, ufd = hv.read(v.c_lsn(ua))
useg = [(ufd[0x10 + 5 * k] << 16 | ufd[0x11 + 5 * k] << 8 | ufd[0x12 + 5 * k],
         ufd[0x13 + 5 * k] << 8 | ufd[0x14 + 5 * k]) for k in range(48)]
useg = [s for s in useg if s[1]]
listed = []
for st, n in useg:
    for k in range(n):
        _, ds = hv.read(st + k)
        listed += [rbf_name(ds[j * 32:j * 32 + 29]) for j in range(8) if ds[j * 32]]
check("USER's 12 entries over its blocks (%d)" % len(listed), len(listed) == 12)
fa = v.walk("/USER/f07")
_, ffd = hv.read(v.c_lsn(fa))
check("f07's FD.SIZ = 701", struct.unpack(">I", ffd[9:13])[0] == 701)
st = ffd[0x10] << 16 | ffd[0x11] << 8 | ffd[0x12]
_, data = hv.read(st)
check("its data as it is", data == bytes([7]) * 256)

if FAIL:
    print("%d failed" % len(FAIL))
    sys.exit(1)
print("test_hyfsview: all passed.")
