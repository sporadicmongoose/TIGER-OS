#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_hypool.py - "Memory Pool" (drivers/hypool.asm) in the 6809 simulator, on
a partition made by tools/hyfs.py: random programs, records and sizes against a
model; runs never overlap, never leave the pool, never reach the volume or the
Kernal's banks; a full pool, a full table, no pool, a spoiled table and errors
of the drive are answered, not crashed on. The drive's routines spoil every
register but S and DP."""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import hyfs                                                  # noqa: E402
from sim6809 import CPU                                      # noqa: E402

T = os.path.join(HERE, "..")
MOD = open(os.path.join(T, "build/coco2/hypool.mod"), "rb").read()
BASE, CTX, REGS, DS, RD, WR, DONE, BUF = 0x5000, 0x0600, 0x0700, 0x0800, 0xD000, 0xD100, 0xFF10, 0x1000
NOROOM, NOREC, OVER, EIO = None, None, None, 0x2A
for line in open(os.path.join(T, "include/geosconst.inc")):
    w = line.split()
    if len(w) > 2 and w[1] == "equ":
        v = w[2].replace("$", "0x")
        if w[0] == "INSUFF_SPACE":
            NOROOM = int(v, 0)
        if w[0] == "INV_RECORD":
            NOREC = int(v, 0)
        if w[0] == "BFR_OVERFLOW":
            OVER = int(v, 0)
fails = 0
checks = 0


def ok(c, what):
    global fails, checks
    checks += 1
    if not c:
        fails += 1
        if fails < 20:
            print("  failed: " + what)


class Machine:
    def __init__(self, img):
        self.m = bytearray(b"\xFF" * 65536)
        self.img, self.io, self.dead = img, [], None
        self.m[BASE:BASE + len(MOD)] = MOD
        self.end = BASE + len(MOD)
        self.entry = BASE + int.from_bytes(MOD[BASE * 0 + 9:11], "big")
        self.main = BASE + int.from_bytes(MOD[self.entry - BASE:self.entry - BASE + 2], "big")
        self.m[DS:DS + 32] = bytes(32)
        for o, v in ((4, WR), (6, RD), (8, DS), (14, REGS)):
            self.m[CTX + o:CTX + o + 2] = v.to_bytes(2, "big")

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        ok(BASE <= a < self.end + 256 or 0x0E00 <= a < 0x0F00 or REGS <= a < REGS + 8 or a == DS + 16 or
           BUF <= a < BUF + 256, "a write to $%04X" % a)
        self.m[a] = v

    def call(self, op, a=0, file=0, y=0, u=0):
        c = CPU(self)
        self.m[REGS:REGS + 8] = bytes([a, 0]) + file.to_bytes(2, "big") + y.to_bytes(2, "big") + u.to_bytes(2, "big")
        c.dp, c.cc, c.s, c.a, c.u = 0, 0, 0x0EFE, op, CTX
        self.m[0x0EFE:0x0F00] = DONE.to_bytes(2, "big")
        c.pc = self.main
        for _ in range(3000000):
            if c.pc == DONE:
                ok(c.s == 0x0F00, "the stack is off")
                r = self.m[REGS:REGS + 8]
                return c.cc & 1, c.x, r[1] * 65536 + r[2] * 256 + r[3], r[4] * 256 + r[5], r[6] * 256 + r[7]
            if c.pc in (RD, WR):
                lsn, x = c.a * 256 + c.b, c.x
                self.io.append((c.pc == WR, lsn))
                bad = self.dead is not None and len(self.io) > self.dead
                if not bad and c.pc == RD:
                    self.m[x:x + 256] = self.img[lsn * 256:lsn * 256 + 256]
                elif not bad:
                    self.img[lsn * 256:lsn * 256 + 256] = self.m[x:x + 256]
                c.pc = self.m[c.s] * 256 + self.m[c.s + 1]
                c.s += 2
                c.a = c.b = 0x5A
                c.x, c.y, c.u = (EIO if bad else 0xDEAD), 0xBEEF, 0xF00D
                c.cc = (c.cc & 0xFE) | bad
                continue
            c.step()
        ok(False, "it never came back (call %d)" % op)
        return 1, 0, 0, 0, 0


def part(pool_k, sectors=8192):
    img = bytearray()
    hyfs.format_partition(img, sectors, hyfs.BANKS + pool_k // 8, name=b"T")
    return img


def session(pool_k, seed, steps):
    rnd = random.Random(seed)
    img = part(pool_k)
    v = hyfs.Volume(img)
    at, units = v.pool_area()
    before = bytes(img[:at * 256])
    m = Machine(img)
    model = {}                              # program: {record: sectors asked for}
    for _ in range(steps):
        op = rnd.choice("tgggggrrd")
        if op == "t" or not model:
            if len(model) < 12:
                c, x, f, _, _ = m.call(4)
                ok(not c and 1 <= f <= 254 and f not in model, "HyTemp: %s %s" % (c, f))
                model[f] = {}
        elif op == "g":
            f, r = rnd.choice(list(model)), rnd.randrange(7)
            n = rnd.choice((1, 7, 8, 9, 32, 100, rnd.randrange(1, 900)))
            was = sum(k for *_, k in v.pool_runs())
            c, x, *_ = m.call(5, r, f, n)
            now = sum(k for *_, k in v.pool_runs())
            if c:
                ok(x == NOROOM and was + (n + 7) // 8 > units - 1, "HyGrow: error %d with %d of %d units" % (x, was, units))
                ok(now == was, "HyGrow: refused, but %d units taken" % (now - was))
            else:
                ok(now == was + (n + 7) // 8, "HyGrow: %d units for %d sectors" % (now - was, n))
                if model[f].get(r, 0) is not None:
                    model[f][r] = model[f].get(r, 0) + (n + 7) // 8 * 8
        elif op == "r":
            f, r = rnd.choice(list(model)), rnd.randrange(7)
            want = [(at + u * 8, n * 8) for p, q, k, u, n in sorted(v.pool_runs(), key=lambda e: e[2]) if (p, q) == (f, r)]
            room = rnd.choice((40, 40, 2))
            c, x, _, y, u = m.call(6, r, f, BUF, room)
            ok(y == BUF, "HyRuns: Y changed")
            if not want:
                ok(c and x == NOREC and u == 0, "HyRuns: no record: %d %d" % (c, x))
                continue
            ok(u == min(len(want), room) and (c, x) == ((1, OVER) if len(want) > room else (0, 0)), "HyRuns: %d runs" % u)
            got = [(int.from_bytes(m.m[BUF + 6 * i:][:3], "big"), int.from_bytes(m.m[BUF + 6 * i + 3:][:3], "big")) for i in range(u)]
            ok(got == [(a, n | 0x800000) for a, n in want[:u]], "HyRuns: %s, not %s" % (got[:3], want[:3]))
            if model[f].get(r) is not None:
                ok(sum(n for _, n in want) == model[f][r], "a record's size")
        else:
            f = rnd.choice(list(model))
            c, *_ = m.call(7, 0, f)
            ok(not c and not [1 for e in v.pool_runs() if e[0] == f], "HyDel")
            del model[f]
        p = [q for q in v.check() if "pool" in q]
        ok(not p, str(p[:2]))
    ok(bytes(img[:at * 256]) == before, "the volume or the Kernal's banks changed")
    ok(all(at <= n < at + 8 for w, n in m.io if w), "a write outside the table")
    return m


for s in range(8):
    session((64, 640, 640, 256)[s % 4], s, 120)
img = part(640)                             # emptied once after a start, not again
m = Machine(img)
f = m.call(4)[2]
ok(not m.call(5, 0, f, 2400)[0], "600 of 640K at once")
ok(len([1 for e in hyfs.Volume(img).pool_runs() if e[1] != 255]) == 1, "in one run")
ok(not m.call(5, 0, f, 64)[0] and len(hyfs.Volume(img).pool_runs()) == 2, "grown: still one run")
m2 = Machine(img)
ok(m2.call(4)[2] == 1 and len(hyfs.Volume(img).pool_runs()) == 1, "a new start: empty")
for n in range(2, 225):                     # as many programs as the table holds
    ok(m2.call(4)[:3] == (0, 0, n), "program %d" % n)
c, x, *_ = m2.call(4)
ok(c and x == NOROOM, "the table full")
ok(not m2.call(7, 0, 100)[0] and m2.call(4)[2] == 100, "a free number again")
for img, what in ((part(0), "no pool"), (part(640), "a spoiled table")):
    if what != "no pool":
        a = hyfs.Volume(img).pool_area()[0]
        img[a * 256] ^= 1
    keep = bytes(img)
    for op in (4, 5, 6, 7):
        c, x, *_ = Machine(img).call(op, 0, 1, 8, 8)
        ok(c and x == NOROOM and bytes(img) == keep, "%s: call %d" % (what, op))
for op in (4, 5, 6, 7):                     # the drive gives up after n sectors
    for n in range(0, 14):
        m = Machine(part(64))
        f = m.call(4)[2]
        m.call(5, 0, f, 20)
        m.dead = len(m.io) + n
        c, x, *_ = m.call(op, 0, f, 20 if op == 5 else BUF, 8)
        ok((c and x == EIO) or len(m.io) <= m.dead, "call %d with a dead drive: %d %d" % (op, c, x))
m = Machine(part(640))
m.call(4)
n0 = len(m.io)
m.call(5, 0, 1, 256)
print("test_hypool: %d checks, %d failed; the module %d bytes; HyGrow of 64K: %d sectors read, %d written" % (
    checks, fails, len(MOD), sum(not w for w, _ in m.io[n0:]), sum(w for w, _ in m.io[n0:])))
sys.exit(bool(fails))
