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
def syms(path):
    out = {}
    for line in open(path, errors="replace"):
        m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
        if m and m.group(2) not in out:
            out[m.group(2)] = int(m.group(1), 16)
    return out


SY = syms(lst)
# (2026-12-21) its writer, "HyFS Write" (drivers/hyfswrite.asm), as File
# Tools' calls load it
wlst, wraw = os.path.join(tmp, "hw.lst"), os.path.join(tmp, "hw.raw")
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "drivers", "-DTARGET=2", "--format=raw", "--list=" + wlst, "-o", wraw,
                "drivers/hyfswrite.asm"], cwd=ROOT, check=True)
WS = syms(wlst)
GV = {}
for line in open(os.path.join(B, "geosvars.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m:
        GV[m.group(1)] = int(m.group(2), 16)

BASE, WBASE, BUF, STUB_R, STUB_W, RET = 0x5000, 0x6800, 0x2000, 0xF000, 0xF010, 0xDEAD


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
        self.writer(True)

    def writer(self, on):
        """HyFS Write loaded (as md_go leaves it: its descriptor's handle
        and routine set) or not"""
        d, hp = 0x7F00, BASE + SY["hw_ptr"]   # (a descriptor in File Tools)
        if on:
            w = open(wraw, "rb").read()
            self.bus.m[WBASE:WBASE + len(w)] = w
            e = WBASE + WS["hw_main"]
            self.bus.m[d], self.bus.m[d + 4], self.bus.m[d + 5] = 0x10, e >> 8, e & 255
            self.bus.m[hp], self.bus.m[hp + 1] = d >> 8, d & 255
        else:
            self.bus.m[hp] = self.bus.m[hp + 1] = 0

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

    def write(self, lsn, data):
        """WriteLSN through the module: carry clear -> True"""
        cpu = self.call(3, lsn, bytes(data))
        return not cpu.cc & 1, cpu.x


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


# ---------------------------------------------------------------------
# writing (2026-12-21): the sectors the Kernal and File Tools write, in
# their order, through the module; then tools/hyfs.py checks the volume
# ---------------------------------------------------------------------
def runs(lsns):
    out = []
    for n in lsns:
        if out and out[-1][0] + out[-1][1] == n:
            out[-1] = (out[-1][0], out[-1][1] + 1)
        else:
            out.append((n, 1))
    return out


def segs_of(fd):
    out = []
    for k in range(48):
        st = fd[0x10 + 5 * k] << 16 | fd[0x11 + 5 * k] << 8 | fd[0x12 + 5 * k]
        n = fd[0x13 + 5 * k] << 8 | fd[0x14 + 5 * k]
        if not n:
            break
        out.append((st, n))
    return out


class Kernal:
    """the RBF side, as rbf.asm and apps/filetools.asm do it"""

    def __init__(self, hv):
        self.hv = hv
        _, s0 = hv.read(0)
        self.total = s0[1] << 8 | s0[2]

    def setnextfree(self, start=4):
        """the first free sector from start: its bit set, its map sector
        written back (SetNextFree)"""
        n = start
        while n < self.total:
            m = 1 + n // 2048
            _, ms = self.hv.read(m)
            ms = bytearray(ms)
            i = (n % 2048) >> 3
            bit = 0x80 >> (n & 7)
            if not ms[i] & bit:
                ms[i] |= bit
                ok, x = self.hv.write(m, ms)
                assert ok, "map write refused (%d)" % x
                return n
            n += 1
        raise SystemExit("full")

    def freeblock(self, n):
        m = 1 + n // 2048
        _, ms = self.hv.read(m)
        ms = bytearray(ms)
        ms[(n % 2048) >> 3] &= ~(0x80 >> (n & 7)) & 255
        ok, x = self.hv.write(m, ms)
        assert ok

    def fd(self, att, size, segs, when=(126, 12, 21, 10, 30)):
        f = bytearray(256)
        f[0] = att
        f[3:8] = bytes(when)
        f[8] = 1
        f[9:13] = struct.pack(">I", size)
        f[13:16] = bytes(when[:3])
        for k, (st, n) in enumerate(segs):
            f[0x10 + 5 * k:0x15 + 5 * k] = bytes([st >> 16, st >> 8 & 255, st & 255, n >> 8, n & 255])
        return f

    def dir_lsns(self, fd_lsn):
        _, fd = self.hv.read(fd_lsn)        # (as FindFile: remembered)
        out = []
        for st, n in segs_of(fd):
            out += range(st, st + n)
        return out

    def add_entry(self, dir_fd, name, fd_lsn):
        """GetFreeDirBlk then SetGDirEntry's write: a free slot in the
        folder's sectors"""
        for l in self.dir_lsns(dir_fd):
            _, ds = self.hv.read(l)
            ds = bytearray(ds)
            for k in range(8):
                if ds[k * 32] == 0:
                    e = bytearray(32)
                    e[0:len(name)] = name
                    e[len(name) - 1] |= 0x80
                    e[0x1D:0x20] = bytes([0, fd_lsn >> 8, fd_lsn & 255])
                    ds[k * 32:k * 32 + 32] = e
                    return self.hv.write(l, ds)
        return False, None

    def find(self, dir_fd, name):
        for l in self.dir_lsns(dir_fd):
            _, ds = self.hv.read(l)
            for k in range(8):
                if ds[k * 32] and rbf_name(ds[k * 32:k * 32 + 29]) == name:
                    return l, k, ds[k * 32 + 0x1E] << 8 | ds[k * 32 + 0x1F]
        return None

    def remove_entry(self, dir_fd, name):
        l, k, f = self.find(dir_fd, name)
        _, ds = self.hv.read(l)
        ds = bytearray(ds)
        ds[k * 32:k * 32 + 32] = bytes(32)
        assert self.hv.write(l, ds)[0]
        return f


print("writing: no writer loaded: refused")
hv.writer(False)
_, m1 = hv.read(1)
ok, x = hv.write(1, m1)
check("a map sector: WR_PR_ON ($26)", not ok and x == 0x26)
hv.writer(True)

print("writing: a record file made as File Tools makes one (tk_newrec)")
k = Kernal(hv)
user = v.c_lsn(v.walk("/USER"))
pete = v.c_lsn(v.walk("/USER/Pete"))
free0 = v.z_free
want = [n for n in range(4, 9000) if n >= v.z_start and not v.used(n - v.z_start)][:5]
blk = [k.setnextfree() for _ in range(5)]
check("five sectors taken through the map, the first free ones (%s)" % blk,
      blk == want)
v2 = hyfs.Volume(img)
check("the HyFS map and header follow (free %d -> %d)" % (free0, v2.z_free), v2.z_free == free0 - 5)
geo = bytearray(256)
geo[0:6] = b"GEO\x01\x01\x83"
geo[5 + 3:5 + 3 + 16] = b"Letter".ljust(16, b"\xa0")
geo[5 + 21] = 1
geo[5 + 22] = 7
hdr = bytearray(256)
hdr[1] = 0xFF
for n, sec in zip(blk[1:], (geo, hdr, bytes(256), bytes(256))):
    check("data sector %d written as it is" % n, hv.write(n, sec)[0] and img[n * 256:n * 256 + 256] == sec)
check("the FD written (not yet in a folder: as it is)",
      hv.write(blk[0], k.fd(0x03, 1024, runs(blk[1:])))[0])
ok, _ = k.add_entry(pete, b"Letter", blk[0])
check("its entry written to Pete's block", ok)
v2 = hyfs.Volume(img)
probs = v2.check()
check("the volume sound (%s)" % "; ".join(probs[:3]), probs == [])
a = v2.walk("/USER/Pete/Letter")
d = v2.rd_desc(a)
check("Letter a HyFS descriptor: a file, in Pete", d[3] == 1 and v2.c_lsn(a) == blk[0]
      and struct.unpack(">I", d[0x20:0x24])[0] == v2.walk("/USER/Pete"))
check("its GEOS type (7) and structure (VLIR) from TIGER's block", d[0x24] == 7 and d[0x25] == 1)
check("its bytes: TIGER's block, the header, the table", v2.get("/USER/Pete/Letter") == bytes(geo + hdr) + bytes(512))
check("Pete counts 2 entries", struct.unpack(">I", v2.rd_desc(v2.walk("/USER/Pete"))[0x38:0x3C])[0] == 2)
_, ffd = hv.read(blk[0])
check("read back as an RBF FD: 1024 bytes, its segments", struct.unpack(">I", ffd[9:13])[0] == 1024
      and segs_of(ffd) == runs(blk[1:]))

print("writing: the file grows (WriteRecord: more sectors, the FD again)")
more = [k.setnextfree(blk[-1]) for _ in range(3)]
for n in more:
    hv.write(n, bytes([0x5A]) * 256)
ok, _ = hv.write(blk[0], k.fd(0x03, 1024 + 768, runs(blk[1:] + more)))
check("the FD over the descriptor: taken", ok)
v2 = hyfs.Volume(img)
check("its size 1792, its data", v2.get("/USER/Pete/Letter")[1024:] == bytes([0x5A]) * 768)
check("still sound", v2.check() == [])

print("writing: an empty file made and deleted: its descriptor no more one (2026-12-29)")
ef = k.setnextfree()
hv.write(ef, k.fd(0x0B, 0, []))
check("made", k.add_entry(user, b"gone", ef)[0] and hyfs.Volume(img).check() == [])
check("deleted", k.remove_entry(user, b"gone") == ef)
k.freeblock(ef)
check("its mark cleared", bytes(img[ef * 256:ef * 256 + 2]) != b"RD")
print("writing: a folder where an old file's mark was left (2026-12-29)")
ef, eb = k.setnextfree(), k.setnextfree()
hv.write(ef, k.fd(0x0B, 0, []))
k.add_entry(user, b"old", ef)
old = bytes(img[ef * 256:ef * 256 + 256])
k.remove_entry(user, b"old")
k.freeblock(ef)
img[ef * 256:ef * 256 + 256] = old
assert k.setnextfree() == ef
hv.write(eb, bytes(256))
hv.write(ef, k.fd(0xBF, 64, [(eb, 1)]))
k.add_entry(user, b"New", ef)
v2 = hyfs.Volume(img)
check("a folder", v2.rd_desc(v2.walk("/USER/New"))[3] == 2 and v2.check() == [])
k.remove_entry(user, b"New")
k.freeblock(eb)
k.freeblock(ef)
print("writing: a folder made (MakeDir)")
fl = k.setnextfree()
bl = k.setnextfree()
dots = bytearray(256)
dots[0:2] = b".\xae"
dots[0x1F] = fl & 255
dots[32:33] = b"\xae"
hv.write(bl, dots)
hv.write(fl, k.fd(0xBF, 64, [(bl, 1)]))
check("its entry in USER", k.add_entry(user, b"Letters", fl)[0])
v2 = hyfs.Volume(img)
check("... and its RBF FD says where it is", hv.read(fl)[1][0xFC:] == bytes([user >> 8, user & 255, 0, 0]))
check("Letters a folder, empty", v2.rd_desc(v2.walk("/USER/Letters"))[3] == 2
      and v2.entries(v2.walk("/USER/Letters")) == [])
probs = v2.check()
check("sound (%s)" % "; ".join(probs[:3]), probs == [])

print("writing: a move (MoveFile), a rename (RenameFile), a delete")
f = k.remove_entry(pete, b"Letter")
check("moved into Letters", k.add_entry(fl, b"Letter", f)[0])
v2 = hyfs.Volume(img)
check("found there, its folder address Letters", struct.unpack(">I", v2.rd_desc(
      v2.walk("/USER/Letters/Letter"))[0x20:0x24])[0] == v2.walk("/USER/Letters"))
check("sound after the move", v2.check() == [])
l, kk, f = k.find(fl, b"Letter")
_, ds = hv.read(l)
ds = bytearray(ds)
ds[kk * 32:kk * 32 + 29] = bytes(29)
ds[kk * 32:kk * 32 + 7] = b"Lette\xf2" + b"\0"
ds[kk * 32 + 5] = ord("r") | 0x80
ds[kk * 32 + 4] = ord("e")
ds[kk * 32:kk * 32 + 6] = b"Notes\xa1"
hv.write(l, ds)
v2 = hyfs.Volume(img)
check("renamed Notes!", v2.walk("/USER/Letters/Notes!") == f - v2.z_start)
f = k.remove_entry(fl, b"Notes!")
for st, n in segs_of(hv.read(f)[1]):
    for q in range(st, st + n):
        k.freeblock(q)
k.freeblock(f)
v2 = hyfs.Volume(img)
check("deleted: its descriptor's mark cleared", bytes(img[f * 256:f * 256 + 2]) != b"RD")
probs = v2.check()
check("sound after the delete (%s)" % "; ".join(probs[:3]), probs == [])
check("the clusters back but the folder's two", v2.z_free == free0 - 2)

print("writing: a full folder grows (2026-12-28)")
img2 = bytearray()
vg = hyfs.format_volume(img2, 9000, b"Grow", 0, when=when, vid=0x4321)
vg.makedirs("/SYS", when)
for i in range(72):
    vg.put("/SYS/file%02d" % i, b"x" * 300, when=when)
hg = View(img2)
kg = Kernal(hg)
sy = vg.walk("/SYS") + vg.z_start
old = kg.dir_lsns(sy)
fl2, bl2 = kg.setnextfree(), kg.setnextfree()
hg.write(bl2, b"y" * 256)
hg.write(fl2, kg.fd(3, 256, [(bl2, 1)]))
check("no room in its %d blocks" % len(old), not kg.add_entry(sy, b"new", fl2)[0])
nb = kg.setnextfree()
hg.write(nb, bytes(256))
fd = bytearray(hg.read(sy)[1])
check("the folder longer", hg.write(sy, kg.fd(fd[0], 256 * len(old) + 32, segs_of(fd) + [(nb, 1)]))[0])
check("its new block sealed at once", bytes(img2[nb * 256:nb * 256 + 254]) == bytes(254)
      and bytes(img2[nb * 256 + 254:nb * 256 + 256]) != b"\0\0")
hg.read(0)                                      # (its blocks forgotten; the FD read again)
check("a name in it", kg.add_entry(sy, b"new", fl2)[0])
vg = hyfs.Volume(img2)
check("73 files", len(vg.entries(vg.walk("/SYS"))) == 73 and vg.get("/SYS/new") == b"y" * 256)
probs = vg.check()
check("sound (%s)" % "; ".join(probs[:3]), probs == [])

print("writing: more than two extents: an extent block (2026-12-22)")
free1 = hyfs.Volume(img).z_free
fdl = k.setnextfree()
got = [k.setnextfree() for _ in range(12)]
for q in got[1::2]:                         # every other one given back:
    k.freeblock(q)                          #   six runs
frag = got[0::2]
for i, q in enumerate(frag):
    hv.write(q, bytes([0x30 + i]) * 256)
ok, x = hv.write(fdl, k.fd(0x03, 6 * 256, runs(frag)))
check("the FD over six runs: written (it was refused past two)", ok)
check("its entry in USER", k.add_entry(user, b"Pieces", fdl)[0])
v2 = hyfs.Volume(img)
a = v2.walk("/USER/Pieces")
d = v2.rd_desc(a)
check("record 0 in an extent block ($80)", d[0x48] == 0x80)
rx = d[0x4B] << 8 | d[0x4C]
blk_rx = img[(v2.z_start + rx) * 256:(v2.z_start + rx) * 256 + 256]
check("the block: RX, six extents", bytes(blk_rx[0:2]) == b"RX" and blk_rx[2] == 6)
check("its bytes in order", v2.get("/USER/Pieces") == b"".join(bytes([0x30 + i]) * 256 for i in range(6)))
check("read back through the view: six segments", segs_of(hv.read(fdl)[1]) == runs(frag))
probs = v2.check()
check("sound (%s)" % "; ".join(probs[:3]), probs == [])
check("free: 7 sectors and the block's cluster taken (%d -> %d)" % (free1, v2.z_free), v2.z_free == free1 - 8)
print("writing: back to two runs: the extent block let go")
for q in frag[2:]:
    k.freeblock(q)
ok, _ = hv.write(fdl, k.fd(0x03, 2 * 256, runs(frag[:2])))
v2 = hyfs.Volume(img)
d = v2.rd_desc(v2.walk("/USER/Pieces"))
check("two extents here again", ok and d[0x48] == 2)
probs = v2.check()
check("sound (%s)" % "; ".join(probs[:3]), probs == [])
check("free: the block's cluster back (%d)" % v2.z_free, v2.z_free == free1 - 3)
print("writing: a file with an extent block deleted")
more = [k.setnextfree() for _ in range(4)]
for q in more[1::2]:
    k.freeblock(q)
segs = runs(frag[:2]) + runs(more[0::2])
hv.write(fdl, k.fd(0x03, 4 * 256, segs))
v2 = hyfs.Volume(img)
check("four runs: an extent block again", v2.rd_desc(v2.walk("/USER/Pieces"))[0x48] == 0x80)
f = k.remove_entry(user, b"Pieces")
for st, n in segs_of(hv.read(f)[1]):
    for q in range(st, st + n):
        k.freeblock(q)
k.freeblock(f)
v2 = hyfs.Volume(img)
probs = v2.check()
# (2026-12-22: a deleted file's extent block is not freed yet: it shows as
# the one cluster in no file, and the rest all back)
check("after the delete only the extent block left over (%s)" % "; ".join(probs[:3]),
      len(probs) == 1 and "in no file" in probs[0])
check("every cluster back but the block's (%d -> %d)" % (free1, v2.z_free), v2.z_free == free1 - 1)

print("a folder's block forgotten (2026-12-27)")
ld = k.dir_lsns(user)[0]
seen = hv.read(ld)[1]


def forget():
    for q in range(16 * 7):
        hv.bus.m[BASE + SY["rg_tab"] + q] = 0


forget()
check("read: an RBF folder sector all the same", hv.read(ld)[1] == seen)
forget()
ok, _ = hv.write(ld, bytes(seen))
v2 = hyfs.Volume(img)
probs = v2.check()
check("written: still a sound HyFS block (%s)" % "; ".join(probs[:3]), ok and len(probs) == 1 and "in no file" in probs[0])
forget()
check("and the same names in it", hv.read(ld)[1] == seen and seen[0] != 0)

if FAIL:
    print("%d failed" % len(FAIL))
    sys.exit(1)
print("test_hyfsview: all passed.")
