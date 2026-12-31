#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_toolkit.py - the Toolkit's calls (0.517, apps/toolkit.asm) that need
no disk: fonts, patterns, the bell and the screen copies.

Loads the Kernal image and the Toolkit module (as if the Kernal had loaded
it: its descriptor's handle and routine set), then calls each through its
real jump-table entry. The screen copies are checked against a model of
CopyLine written here from the call's description (Apple II GEOS's).
The folder calls need a disk: they are tried in the simulator (simboot).
"""
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

B = os.path.join(HERE, "..", "build", "coco2")
IMAGE, LST, MOD = B + "/kernal.img", B + "/kernal.lst", B + "/toolkit.mod"
STACK_TOP, DONE, MODAT = 0x0400, 0xFF1D, 0x4000
SCREEN, BACKBUF, BPR = 0x0400, 0x1C00, 32       # (BACKBUF: the old back screen's place, the save-under area since 0.525)

API = {}
for line in open(B + "/geosapi.inc"):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        API[m.group(1)] = int(m.group(2), 16)
SYM = {}
for line in open(LST, errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
    m = re.match(r"^\s+([0-9A-F]{4})\s+\([^)]*\):\d+\s+(\w+)\s+equ\b", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
VARS = {}
for line in open(B + "/geosvars.inc"):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        VARS[m.group(1)] = int(m.group(2), 16)
r = {i: 2 * i for i in range(16)}                  # r0 = $00 ... (big-endian)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(IMAGE, "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        mod = open(MOD, "rb").read()
        self.m[MODAT:MODAT + len(mod)] = mod
        ex = MODAT + (mod[9] << 8 | mod[10])        # the export table
        entry = MODAT + (self.m[ex] << 8 | self.m[ex + 1])
        d = SYM["tk_desc"]
        self.m[d] = 1                               # "loaded"
        self.m[d + 4], self.m[d + 5] = entry >> 8, entry & 0xFF
        ft = open(B + "/filetools.mod", "rb").read()  # (0.535: MakeDir, MoveFile)
        fa = MODAT + ((len(mod) + 255) & ~255)
        self.m[fa:fa + len(ft)] = ft
        ex = fa + (ft[9] << 8 | ft[10])
        entry = fa + (self.m[ex] << 8 | self.m[ex + 1])
        d = SYM["ft_desc"]
        self.m[d] = 1
        self.m[d + 4], self.m[d + 5] = entry >> 8, entry & 0xFF
        self.ft_entry = entry
        gs = open(B + "/textin.mod", "rb").read()   # (0.656: GetString, the
        ga = fa + ((len(ft) + 255) & ~255)          #   Text Box module)
        self.m[ga:ga + len(gs)] = gs
        ex = ga + (gs[9] << 8 | gs[10])
        entry = ga + (self.m[ex] << 8 | self.m[ex + 1])
        d = SYM["gs_desc"]
        self.m[d] = 1
        self.m[d + 4], self.m[d + 5] = entry >> 8, entry & 0xFF
        self.m[VARS["dispBufferOn"]] = 0x80
        self.m[0x85FB:0x85FE] = 1, 0, 192           # (scrWidth, scrHeight: the 1-bit screen)
        sf = open(B + "/tiger8.bin", "rb").read()   # (0.565) the system font is a file
        self.m[0x7D00:0x7D00 + len(sf)] = sf        #   read to SYSFONT at start-up
        p = open(B + "/kpart2.bin", "rb").read()[2048:]
        for i in range(0, len(p), 2048):            # (its pieces, each in 2K of the 64K)
            at = 0x7000 if not i else 0x2800 + i    # (between the programs and the disk's)
            self.m[at:at + 2048] = p[i:i + 2048]
            self.w(SYM["k2_slt"] + 2 + i // 1024, at)
        self.m[SYM["k2_src"]] = 2                   # (2026-12-28) the Kernal's second part,
        self.w(SYM["k2_adr"], 0x7000)               #   its piece 1 in the pool, as "Kernal
                                                    #   Part 2" leaves it on a floppy's start

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v

    def w(self, a, v):
        self.m[a], self.m[a + 1] = v >> 8 & 0xFF, v & 0xFF

    def rw(self, a):
        return self.m[a] << 8 | self.m[a + 1]


RD, WR = SYM["rbf_read_lsn"], SYM["rbf_write_lsn"]


def call(bus, name, a=0, b=0, x=0, y=0, limit=3000000):
    # (0.612) File Tools as loaded before every call: the Kernal lets it go
    # once the search path is built (0.564: kernal/files.asm sp_get), and
    # here there is no memory manager to read it again
    d = SYM["ft_desc"]
    bus.m[d] = 1
    bus.m[d + 4], bus.m[d + 5] = bus.ft_entry >> 8, bus.ft_entry & 0xFF
    cpu = CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u = 0, a, b, x, y, 0x1234
    cpu.s = STACK_TOP - 2
    bus.w(cpu.s, DONE)
    cpu.pc = API[name]
    for _ in range(limit):
        if cpu.pc == DONE:
            return cpu
        if cpu.pc in (RD, WR) and getattr(bus, "disk", None) is not None:
            off = bus.dhdr + (cpu.a << 8 | cpu.b) * 256  # a sector of the image
            if cpu.pc == RD:
                bus.m[cpu.x:cpu.x + 256] = bus.disk[off:off + 256]
            else:
                bus.disk[off:off + 256] = bus.m[cpu.x:cpu.x + 256]
            cpu.cc &= ~1
            cpu.pc = bus.rw(cpu.s)
            cpu.s += 2
            continue
        cpu.step()
    raise SystemExit(f"{name}: did not return, PC={cpu.pc:04X}")


FAIL = []


def check(label, got, want):
    ok = got == want
    print(f"  {label:<56} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(f"{label}: got {got!r}, want {want!r}")


def row(bus, base, y):
    return bytearray(bus.m[base + y * BPR:base + (y + 1) * BPR])


def bits(rw):
    return [(rw[i >> 3] >> (7 - (i & 7))) & 1 for i in range(256)]


def unbits(bl):
    return bytearray(sum(bl[j * 8 + k] << (7 - k) for k in range(8)) for j in range(32))


def model_copyline(src, dst, x0, x1, dx):
    """Apple II GEOS's CopyLine: pixels x0..x1 of src to dst from dx."""
    s, d = bits(src), bits(dst)
    for i in range(x1 - x0 + 1):
        if dx + i <= 255:
            d[dx + i] = s[x0 + i]
    return unbits(d)


print("SaveFontData / RestoreFontData")
bus = Bus()
call(bus, "UseSystemFont")
bo = VARS["baselineOffset"]
before = bytes(bus.m[bo:bo + 9])
cpu = call(bus, "SaveFontData")
for i in range(9):
    bus.m[bo + i] = 0x99
call(bus, "RestoreFontData")
check("the 9 font variables come back", bytes(bus.m[bo:bo + 9]), before)
check("U kept", cpu.u, 0x1234)

print("GetPattern / SetUserPattern")
bus = Bus()
bus.w(r[0], 0x6000)
call(bus, "GetPattern", a=2)
check("pattern 2 read", bytes(bus.m[0x6000:0x6008]), bytes([0xAA, 0x55] * 4))
up = bytes([0x81, 0x42, 0x24, 0x18, 0x18, 0x24, 0x42, 0x81])
bus.m[0x6100:0x6108] = up
bus.w(r[0], 0x6100)
call(bus, "SetUserPattern", a=20)
cp = bus.rw(VARS["curPattern"])
check("SetUserPattern: the pattern is the current one", bytes(bus.m[cp:cp + 8]), up)
call(bus, "SetPattern", a=0)
bus.w(r[0], 0x6000)
call(bus, "GetPattern", a=20)
check("pattern 20 reads back as set", bytes(bus.m[0x6000:0x6008]), up)
check("GetPattern leaves curPattern alone", bus.rw(VARS["curPattern"]), SYM["g_patterns"])

print("Bell")
bus = Bus()
bus.m[0xFF22] = 0xF8
cpu = call(bus, "Bell")
check("six 60ths of it asked for, nobody waits", (bus.m[SYM["bp_n"]], cpu.cycles < 2000), (6, True))
w0, turns = bus.write, []
def spy(a, v):
    if a == 0xFF22: turns.append((cpu.cycles, v))
    w0(a, v)
bus.write = spy
used = []
for _ in range(7):
    cpu = CPU(bus)
    cpu.dp, cpu.s, cpu.pc = 0, STACK_TOP - 2, SYM["bp_tick"]
    bus.w(cpu.s, DONE)
    n = len(turns)
    while cpu.pc != DONE: cpu.step()
    used.append(cpu.cycles)
check("six frames, four half waves each, then none", len(turns), 24)
check("about 1000 Hz", all(430 < turns[i + 1][0] - turns[i][0] < 480 for i in range(24) if i % 4 != 3), True)
check("2 ms of each frame at the most", max(used) < 1900, True)
check("nearly nothing without a beep", used[-1] < 20, True)
check("the sound bit ends low, the VDG bits as they were", bus.m[0xFF22], 0xF8)

print("PutScreenLine / GetScreenLine")
bus = Bus()
data = bytes(range(10, 42))
bus.m[0x6000:0x6020] = data
bus.m[r[1] + 1], bus.m[r[1]], bus.m[r[2] + 1] = 50, 4, 10   # r1L row, r1H byte
bus.w(r[0], 0x6000)
call(bus, "PutScreenLine")
check("10 bytes at row 50, byte 4", bytes(row(bus, SCREEN, 50)[4:14]), data[:10])
check("nothing either side", (row(bus, SCREEN, 50)[3], row(bus, SCREEN, 50)[14]), (0, 0))
bus.m[r[2] + 1] = 40                                # cut at the row's end
call(bus, "PutScreenLine")
check("a count past the row's end stops there", row(bus, SCREEN, 51)[0], 0)
bus.w(r[0], 0x6100)
bus.m[r[2] + 1] = 10
call(bus, "GetScreenLine")
check("read back", bytes(bus.m[0x6100:0x610A]), data[:10])
bus.m[VARS["dispBufferOn"]] = 0xC0
bus.m[r[1] + 1] = 60
bus.w(r[0], 0x6000)
call(bus, "PutScreenLine")
check("the back-screen bit is ignored (0.525): the screen only", (bytes(row(bus, SCREEN, 60)[4:14]), bytes(row(bus, BACKBUF, 60)[4:14])), (data[:10], bytes(10)))

print("CopyLine (against a model, random cases)")
rnd = random.Random(517)
bad = 0
for n in range(60):
    bus = Bus()
    both = n % 5 == 4
    bus.m[VARS["dispBufferOn"]] = 0xC0 if both else 0x80
    for y in range(192):
        for base in (SCREEN, BACKBUF):
            bus.m[base + y * BPR:base + y * BPR + BPR] = bytes(rnd.randrange(256) for _ in range(BPR))
    sy, dy = rnd.randrange(192), rnd.randrange(192)
    if n % 3 == 0:
        dy = sy                                     # the same row
    x0 = rnd.randrange(256)
    x1 = rnd.randrange(x0, 256)
    dx = rnd.randrange(256)
    want = model_copyline(row(bus, SCREEN, sy), row(bus, SCREEN, dy), x0, x1, dx)
    wantb = model_copyline(row(bus, BACKBUF, sy), row(bus, BACKBUF, dy), x0, x1, dx)
    oldb = row(bus, BACKBUF, dy)
    bus.m[r[0] + 1], bus.m[r[3] + 1] = sy, dy
    bus.w(r[1], x0)
    bus.w(r[2], x1)
    bus.w(r[4], dx)
    call(bus, "CopyLine")
    ok = row(bus, SCREEN, dy) == want and row(bus, BACKBUF, dy) == oldb   # (no back screen since 0.525)
    if not ok:
        bad += 1
        if bad <= 3:
            print(f"    case {n}: row {sy} x {x0}-{x1} -> row {dy} x {dx}")
check("60 random copies match the model", bad, 0)

print("CopyScreenBlock")
for (top, bot, to, x0, x1, dx) in ((110, 114, 112, 3, 250, 3), (40, 60, 30, 17, 200, 9),
                                   (100, 100, 100, 0, 255, 5), (0, 191, 0, 8, 100, 0)):
    bus = Bus()
    for y in range(192):
        bus.m[SCREEN + y * BPR:SCREEN + y * BPR + BPR] = bytes(rnd.randrange(256) for _ in range(BPR))
    rows = [row(bus, SCREEN, y) for y in range(192)]
    want = [bytearray(rw) for rw in rows]
    for i in range(bot - top + 1):
        if to + i < 192:
            want[to + i] = model_copyline(rows[top + i], want[to + i], x0, x1, dx)
    bus.m[r[0] + 1], bus.m[r[0]], bus.m[r[3] + 1] = top, bot, to   # r0L, r0H, r3L
    bus.w(r[1], x0)
    bus.w(r[2], x1)
    bus.w(r[4], dx)
    call(bus, "CopyScreenBlock", limit=30000000)
    got = [row(bus, SCREEN, y) for y in range(192)]
    check(f"rows {top}-{bot} x {x0}-{x1} to row {to} x {dx}", got == want, True)

for dx in (0, 3):                                   # speed (reported only)
    bus = Bus()
    bus.m[r[0] + 1], bus.m[r[0]], bus.m[r[3] + 1] = 20, 119, 10
    bus.w(r[1], 0)
    bus.w(r[2], 255 - dx)
    bus.w(r[4], dx)
    c = call(bus, "CopyScreenBlock", limit=30000000)
    print(f"    (100 full rows, shifted {dx}: {c.cycles / 894886:.2f} s on a CoCo 2)")
bus = Bus()
bus.m[r[0] + 1], bus.m[r[0]], bus.m[r[3] + 1] = 20, 119, 10
c = call(bus, "CopyFullScreen", limit=30000000)
print(f"    (CopyFullScreen, 100 rows: {c.cycles / 894886:.3f} s)")
print("CopyFullScreen")
for (top, bot, to) in ((121, 123, 120), (10, 20, 15), (0, 190, 1)):
    bus = Bus()
    for y in range(192):
        bus.m[SCREEN + y * BPR:SCREEN + y * BPR + BPR] = bytes(rnd.randrange(256) for _ in range(BPR))
    rows = [row(bus, SCREEN, y) for y in range(192)]
    want = list(rows)
    for i in range(bot - top + 1):
        if to + i < 192:
            want[to + i] = rows[top + i]
    bus.m[r[0] + 1], bus.m[r[0]], bus.m[r[3] + 1] = top, bot, to   # r0L, r0H, r3L
    call(bus, "CopyFullScreen", limit=30000000)
    check(f"rows {top}-{bot} to row {to}", [row(bus, SCREEN, y) for y in range(192)] == want, True)

print("EraseCharacter")
bus = Bus()
for y in range(192):                                # a white screen (1 = white)
    bus.m[SCREEN + y * BPR:SCREEN + y * BPR + BPR] = b"\xFF" * BPR
call(bus, "UseSystemFont")
bus.m[VARS["windowTop"]], bus.m[VARS["windowBottom"]] = 0, 191
bus.w(VARS["leftMargin"], 0)
bus.w(VARS["rightMargin"], 255)
bus.w(r[11], 60)
bus.m[r[1]] = 100                                   # r1H: the baseline
before = [row(bus, SCREEN, y) for y in range(192)]
call(bus, "PutChar", a=ord("W"))
x_after = bus.rw(r[11])
drawn = [row(bus, SCREEN, y) for y in range(192)] != before
bus.w(r[2], 0x1111)
bus.w(r[3], 0x2222)
bus.w(r[4], 0x3333)
pat = bus.rw(VARS["curPattern"])
call(bus, "EraseCharacter", a=ord("W"))
check("PutChar drew something", drawn, True)
check("the character is gone", [row(bus, SCREEN, y) for y in range(192)] == before, True)
check("r11 back where it started", bus.rw(r[11]), 60)
check("r2, r3, r4 and the pattern kept", (bus.rw(r[2]), bus.rw(r[3]), bus.rw(r[4]), bus.rw(VARS["curPattern"])),
      (0x1111, 0x2222, 0x3333, pat))
check("x after PutChar was past 60", x_after > 60, True)

print("GetString (the Text Box module since 0.656)")
bus = Bus()
call(bus, "UseSystemFont")
bus.m[VARS["windowTop"]], bus.m[VARS["windowBottom"]] = 0, 191
bus.w(VARS["leftMargin"], 0)
bus.w(VARS["rightMargin"], 255)
bus.m[0x6400:0x6410] = b"\0" * 16
bus.w(r[0], 0x6400)
bus.m[r[1] + 1], bus.m[r[1]], bus.m[r[2] + 1] = 0, 60, 10   # r1L flags, r1H y, r2L max
bus.w(r[11], 20)
call(bus, "GetString")
kv = VARS["keyVector"]
def key(k):
    bus.m[VARS["keyData"]] = k
    a = bus.rw(kv)
    cpu = CPU(bus)
    cpu.dp, cpu.s, cpu.pc = 0, STACK_TOP - 2, a
    bus.w(cpu.s, DONE)
    for _ in range(500000):
        if cpu.pc == DONE:
            return
        cpu.step()
    raise SystemExit("the key handler did not return")
check("GetString took the keyboard", bus.rw(kv) != 0, True)
for k in b"TIGX":
    key(k)
key(8)                                              # BACKSPACE
key(ord("E"))
key(ord("R"))
key(13)
check("typed TIGX, backspace, ER, RETURN", bytes(bus.m[0x6400:0x6406]), b"TIGER\0")
check("RETURN let the keyboard go", bus.rw(kv), 0)

print("SetMsePic, HideOnlyMouse")
bus = Bus()
mi = SYM["m_image"]
API["m_mkimg"] = SYM["m_mkimg"]
call(bus, "m_mkimg")                                  # (0.525: made at start-up from m_arrow)
orig = bytes(bus.m[mi:mi + 320])
pic = bytes([0xFF, 0x80, 0x00, 0x00] * 10)          # a 9-wide halo block, no picture
bus.m[0x6500:0x6528] = pic
bus.w(r[0], 0x6500)
call(bus, "SetMsePic")
check("shift 0 is the picture", bytes(bus.m[mi:mi + 40]), pic)
check("shift 3: each word moved 3 right", bytes(bus.m[mi + 120:mi + 124]), bytes([0x1F, 0xF0, 0, 0]))
bus.w(r[0], 0)
call(bus, "SetMsePic")
check("SetMsePic 0: the arrow again (all 8 shifts)", bytes(bus.m[mi:mi + 320]), orig)
call(bus, "HideOnlyMouse")
check("HideOnlyMouse returns", True, True)

print("DoBOp, MoveBData, SwapBData, VerifyBData (bank 1: memory)")
bus = Bus()
bus.m[0x6000:0x6100] = bytes(range(256))
bus.m[0x6200:0x6300] = bytes(255 - i for i in range(256))
bus.w(r[0], 0x6000); bus.w(r[1], 0x6200); bus.w(r[2], 0x100)
bus.m[r[3] + 1], bus.m[r[3]] = 1, 1                 # r3L, r3H: banks 1
c = call(bus, "VerifyBData")
check("VerifyBData different: X = $FF", c.x, 0xFF)
call(bus, "SwapBData")
check("SwapBData", (bytes(bus.m[0x6000:0x6004]), bytes(bus.m[0x6200:0x6204])), (bytes([255, 254, 253, 252]), bytes([0, 1, 2, 3])))
call(bus, "MoveBData")
c = call(bus, "VerifyBData")
check("MoveBData then VerifyBData the same: X = 0", c.x, 0)
check("r0-r3 kept", (bus.rw(r[0]), bus.rw(r[1]), bus.rw(r[2])), (0x6000, 0x6200, 0x100))
bus.m[r[3] + 1] = 0                                 # bank 0: no virtual memory here
c = call(bus, "MoveBData", limit=20000000)
check("bank 0 without virtual memory: an error, not a crash", bool(c.cc & 1), True)

print("Folders (sectors from the 720K disk image)")
DISK = open(B + "/tiger.dsk", "rb").read()
bus = Bus()
bus.m[0x1C00], bus.m[0x1C01] = 0x1C, 0x9E          # the save-under stack empty
bus.disk = bytearray(DISK)
bus.dhdr = len(DISK) % 256
bus.m[0x848E] = 0x0F                                # drive A: 80 tracks, double sided
bus.m[0x848D] = 1
bus.m[VARS.get("curDrive", SYM.get("curDrive", 0))] = 8


def path():
    bus.w(r[2], 0x6000)
    bus.m[r[0] + 1] = 40
    bus.m[0x6000:0x6028] = b"?" * 40
    c = call(bus, "GetPathname")
    if c.cc & 1:
        return f"error {c.x}"
    return bytes(bus.m[0x6000:0x6028]).split(b"\0")[0].decode()


def name(n):
    bus.m[0x6100:0x6100 + len(n) + 1] = n.encode() + b"\0"
    return 0x6100


def err(c):
    return c.x if c.cc & 1 else 0


INCOMPATIBLE, STRUCT_MISMAT, FILE_NOT_FOUND, DIR_NOT_EMPTY = 14, 10, 5, 16
check("GetPathname at the top", path(), "/")
check("UpDirectory at the top: INCOMPATIBLE", err(call(bus, "UpDirectory")), INCOMPATIBLE)
bus.w(r[6], name("USER"))
bus.w(r[1], 0)
check("FndFilinDir USER in the top folder", err(call(bus, "FndFilinDir")), 0)
bus.w(r[9], VARS.get("dirEntryBuf", 0x8400))
check("DownDirectory into it", err(call(bus, "DownDirectory")), 0)
check("GetPathname", path(), "/User")
userfd = call(bus, "GetCurDir")
userfd = userfd.a << 8 | userfd.b
bus.w(r[6], name("Toolkit"))
check("FindFile finds Toolkit from USER (the search path)", err(call(bus, "FindFile")), 0)
bus.w(r[1], userfd)
check("FndFilinDir USER: Toolkit is not in it", err(call(bus, "FndFilinDir")), FILE_NOT_FOUND)
bus.w(r[0], name("TK DIR"))
check("MakeSubDir TK DIR", err(call(bus, "MakeSubDir")), 0)
bus.w(r[6], name("TK DIR"))
call(bus, "FindFile")
bus.w(r[9], 0x8400)
check("DownDirectory into it", err(call(bus, "DownDirectory")), 0)
check("GetPathname two deep", path(), "/User/TK DIR")
bus.w(r[2], 0x6000)
bus.m[r[0] + 1] = 8
check("GetPathname: too small a buffer", err(call(bus, "GetPathname")), 11)
bus.w(r[0], name("Inner"))
call(bus, "MakeSubDir")
check("UpDirectory", err(call(bus, "UpDirectory")), 0)
check("GetPathname", path(), "/User")
bus.w(r[0], name("TK DIR"))
check("DeleteDir with a folder in it: DIR_NOT_EMPTY", err(call(bus, "DeleteDir")), DIR_NOT_EMPTY)
bus.w(r[6], name("TK DIR"))
call(bus, "FindFile")
call(bus, "DownDirectory")
bus.w(r[0], name("Inner"))
check("DeleteDir Inner", err(call(bus, "DeleteDir")), 0)
call(bus, "UpDirectory")
bus.w(r[0], name("TK DIR"))
check("DeleteDir TK DIR, now empty", err(call(bus, "DeleteDir")), 0)
bus.w(r[6], name("TK DIR"))
check("it is gone (FindFile: FILE_NOT_FOUND)", err(call(bus, "FindFile")), FILE_NOT_FOUND)
bus.w(r[0], name("Notepad Notes"))
check("DeleteDir on a file: STRUCT_MISMAT", err(call(bus, "DeleteDir")), STRUCT_MISMAT)
bus.w(r[0], 0)
check("GoDirectory 0: the top", err(call(bus, "GoDirectory")), 0)
check("GetPathname", path(), "/")
bus.w(r[6], name("System"))
bus.w(r[1], 0)
call(bus, "FndFilinDir")
de = 0x8400
sysfd = (bus.m[de + 1] - 1) << 8 | bus.m[de + 2]
bus.w(r[0], sysfd)
call(bus, "GoDirectory")
check("GoDirectory System", path(), "/System")
bus.w(r[0], 0)
call(bus, "GoDirectory")
bus.w(r[1], sysfd)
bus.w(r[6], 0x6200)
bus.m[r[7] + 1], bus.m[r[7]] = 5, 15            # r7L desk accessories, r7H 15 at most
bus.w(r[10], 0)
c = call(bus, "FdFTypesInDir")
n = c.a
first = bytes(bus.m[0x6200:0x6210]).split(b"\0")[0].decode("latin-1")
print(f"    (System's desk accessories: {n}, the first {first!r})")
check("FdFTypesInDir finds System's desk accessories", n >= 3, True)
c = call(bus, "GetCurDir")
check("and the current folder is still the top", path(), "/")

print("DupFile (File Tools since 2026-12-28)")
bus.m[0x6300:0x630E] = b"Notepad Notes\0"
bus.m[0x6320:0x632B] = b"Notes Copy\0"
bus.m[0x6100:0x6105] = b"USER\0"
bus.w(r[6], 0x6100)
call(bus, "FindFile")
bus.w(r[9], 0x8400)
call(bus, "DownDirectory")
bus.w(r[6], 0x6300)
bus.w(r[7], 0x6320)
check("DupFile Notepad Notes -> Notes Copy", err(call(bus, "DupFile")), 0)
bus.w(r[6], 0x6320)
bus.w(r[1], userfd)
check("the copy is in USER", err(call(bus, "FndFilinDir")), 0)
sys.path.insert(0, HERE)
from rbf import Disk
import tempfile
dup = os.path.join(tempfile.mkdtemp(prefix="tktest"), "dup.dsk")
open(dup, "wb").write(bus.disk)
d = Disk(dup)
a = d.read(d.lookup("USER/Notepad Notes"))
b2 = d.read(d.lookup("USER/Notes Copy"))
check("same length", len(a), len(b2))
check("same data after the GEOS block (block 0 has the new name)", a[256:] == b2[256:], True)

print("DupFile on a disk in pieces, and what must be refused (2026-12-28)")
dup_f, H = dup, bus.dhdr

def rbf_map():
    n = (bus.disk[H + 4] << 8) | bus.disk[H + 5]
    return bytes(bus.disk[H + 256:H + 256 + n])
def fname(at, t):
    bus.m[at:at + len(t) + 1] = t.encode() + b"\0"
    return at
def copy(a, b):
    bus.w(r[6], fname(0x6300, a)); bus.w(r[7], fname(0x6320, b))
    return err(call(bus, "DupFile", limit=60000000))
def move(a, to):
    bus.w(r[6], fname(0x6300, a)); c = call(bus, "MoveFile", a=to >> 8, b=to & 255)
    return err(c)
def rename(a, b):
    bus.w(r[6], fname(0x6300, a)); bus.w(r[0], fname(0x6320, b))
    return err(call(bus, "RenameFile"))
def fd_of(path):
    open(dup_f, "wb").write(bus.disk)
    return Disk(dup_f).lookup(path)
def segs(fd):
    f, o = bus.disk[H + fd * 256:H + fd * 256 + 256], []
    for i in range(16, 256, 5):
        n = f[i + 3] * 256 + f[i + 4]
        if not n:
            break
        o.append((f[i] * 65536 + f[i + 1] * 256 + f[i + 2], n))
    return o
def data(path):
    open(dup_f, "wb").write(bus.disk)
    d = Disk(dup_f)
    return d.read(d.lookup(path))
for n in ("Wallpaper 6", "Wallpaper 7", "Wallpaper 8"):    # (2026-12-30) room for two copies in
    bus.w(r[0], fname(0x6300, n))           # pieces, however full the disk is
    check("room: DeleteFile " + n, err(call(bus, "DeleteFile")), 0)
whole, tot = bytes(rbf_map()), (bus.disk[H + 1] << 8) | bus.disk[H + 2]
def set_map(free):
    """only the sectors free() likes stay free"""
    for q in range(4, tot):
        if not bus.disk[H + 256 + q // 8] & (0x80 >> (q % 8)) and not free(q):
            bus.disk[H + 256 + q // 8] |= 0x80 >> (q % 8)
set_map(lambda q: q % 10)               # runs of nine at most
before = rbf_map()
check("a copy of Notepad Notes, its pieces nine sectors long", copy("Notepad Notes", "Pieces 1"), 0)
one = segs(fd_of("USER/Pieces 1"))
check("in more than one piece (%d)" % len(one), len(one) > 1, True)
check("a copy of that copy", copy("Pieces 1", "Pieces 2"), 0)
two = segs(fd_of("USER/Pieces 2"))
flat = lambda l: {q + i for q, n in l for i in range(n)}
check("the two share no sector", flat(one) & flat(two), set())
check("each has all its sectors", (len(flat(one)), len(flat(two))), (sum(n for _, n in one),) * 2)
check("the same data", data("USER/Pieces 1")[256:] == a[256:] == data("USER/Pieces 2")[256:], True)
check("the name taken: NAME_EXISTS", copy("Pieces 1", "Pieces 2"), 15)
check("RenameFile to a name taken: NAME_EXISTS", rename("Pieces 1", "Pieces 2"), 15)
check("RenameFile to its own name in capitals", rename("Pieces 1", "PIECES 1"), 0)
for n in ("PIECES 1", "Pieces 2"):
    bus.w(r[0], fname(0x6300, n))
    check("DeleteFile " + n, err(call(bus, "DeleteFile")), 0)
check("and the map is as it was", rbf_map() == before, True)
set_map(lambda q: q < 0)                # two sectors less than needed
need = len(flat(one)) + 1
hole = [q for q in range(4, tot) if not before[q // 8] & (0x80 >> (q % 8))][:need - 2]
for q in hole:
    bus.disk[H + 256 + q // 8] &= ~(0x80 >> (q % 8)) & 255
short = rbf_map()
check("too little room: INSUFF_SPACE", copy("Notepad Notes", "No Room"), 3)
check("and nothing is taken", rbf_map() == short, True)
bus.disk[H + 256:H + 256 + len(whole)] = whole
bus.w(r[0], fname(0x6300, "Outer"))
check("MakeDir Outer", err(call(bus, "MakeDir")), 0)
outer = fd_of("USER/Outer")
check("DupFile on a folder: IS_FOLDER", copy("Outer", "Outer 2"), 19)
bus.w(r[6], fname(0x6300, "Outer")); call(bus, "FindFile"); bus.w(r[9], 0x8400); call(bus, "DownDirectory")
bus.w(r[0], fname(0x6300, "Inner")); check("MakeDir Inner in it", err(call(bus, "MakeDir")), 0)
inner = fd_of("USER/Outer/Inner")
call(bus, "UpDirectory")
check("MoveFile Outer into Inner: IN_ITSELF", move("Outer", inner), 18)
check("MoveFile Notes Copy into Inner", move("Notes Copy", inner), 0)
check("there with its data", data("USER/Outer/Inner/Notes Copy")[256:] == a[256:], True)

print()
if FAIL:
    print("FAILED:")
    for f in FAIL:
        print("  " + f)
    sys.exit(1)
print("all Toolkit tests passed")
