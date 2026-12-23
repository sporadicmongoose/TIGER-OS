#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""drvtest.py - try a TIGER disk driver on the PC, before it meets a disk.

  drvtest.py DRIVER.mod DEVICE.py

DEVICE.py is your hardware, as a class Device (see examples/virtualhd and
examples/ide): what its registers answer, and the sectors it holds. The
driver runs in a 6809 simulator, called as TIGER calls it. Checked:

  - reads and writes, low and high sector numbers, every unit; only the 256
    bytes of the buffer change, and no other sector;
  - it runs at any address, and after it was moved (TIGER may);
  - it reads and writes nothing but itself, the stack, the buffer, TIGER's
    variables it was told of, and its hardware;
  - the direct page, the stack, U and the interrupts' state are kept, and
    interrupts are off while it talks to the hardware;
  - hardware that is not there, is read-only, reports errors or never
    answers: an error in the end, never a hang;
  - an older TIGER, which gives it no table: it touches nothing.

It cannot know how your real hardware behaves: that is only as true as
DEVICE.py. SEED=n in the environment gives other sectors and addresses.
"""
import importlib.util
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if not os.path.exists(os.path.join(sys.path[0], "sim6809.py")):     # (in TIGER's own tree)
    sys.path.insert(1, os.path.join(sys.path[0], "..", "..", "tools"))
from sim6809 import CPU                                             # noqa: E402

CUR, STATUS, TYPE, MPI = 0x0148, 0x0149, 0x848E, 0x8492
DONE, WDK, STACK, KIND = 0xDEAD, 0xC0DE, 0x0400, 0x70
WR_PR_ON, NO_DEV = 0x26, 13
SECOND = 894886
fails = []


def check(what, ok, more=""):
    print("  %-58s %s" % (what, "ok" if ok else "FAILED  %s" % (more,)))
    if not ok:
        fails.append(what)


class Broken(Exception):
    pass


class Machine:
    def __init__(self, module, device, r):
        self.m = bytearray(r.randrange(256) for _ in range(65536))
        self.r, self.mod = r, module
        self.dev = device.Device(self.m)
        self.cls, self.cpu = device.Device, CPU(self)
        self.watch, self.touched, self.cached = False, 0, 0
        v = r.sample(range(0x9000, 0xF000, 16), 4)          # TIGER's variables
        self.alsn, self.wr, self.live, self.table = v
        self.m[WDK] = 0x39
        self.table_ok = True
        self.place(r.randrange(0x20, 0x70) << 8)

    def place(self, at):
        self.at = at
        self.m[at:at + len(self.mod)] = self.mod
        self.find_head()

    def find_head(self):
        x = self.mod[9] << 8 | self.mod[10]
        self.head = self.at + (self.mod[x] << 8 | self.mod[x + 1])

    def move(self):
        old = bytes(self.m[self.at:self.at + len(self.mod)])
        self.m[self.at:self.at + len(old)] = bytes((0x3F,)) * len(old)
        self.at = 0x1D00
        self.m[self.at:self.at + len(old)] = old
        self.find_head()

    def hardware(self, a):
        return any(lo <= a <= hi for lo, hi in self.cls.ADDRESSES)

    def ours(self, a, write):
        if self.at <= a < self.at + len(self.mod) or STACK - 128 <= a < STACK:
            return True
        if not write and (a < 0x100 or a == CUR or TYPE <= a < TYPE + 4 or MPI <= a < MPI + 2 or a == WDK
                          or self.alsn <= a < self.alsn + 3 or a == self.wr
                          or self.table <= a < self.table + 13):
            return True
        if write and (STATUS <= a < STATUS + 4 or a == self.live):
            return True
        return self.buf <= a < self.buf + 256 if self.buf is not None else False

    def read(self, a):
        if self.hardware(a):
            self.touch(a)
            return self.dev.read(a)
        if self.watch and not self.ours(a, False):
            raise Broken("reads $%04X, which is none of its business" % a)
        return self.m[a]

    def write(self, a, v):
        if self.hardware(a):
            self.touch(a)
            return self.dev.write(a, v & 255)
        if self.watch and not self.ours(a, True):
            raise Broken("writes $%04X, which is none of its business" % a)
        self.m[a] = v & 255

    def touch(self, a):
        self.touched += 1
        if self.watch == "sector" and self.cpu.cc & 0x50 != 0x50:
            raise Broken("uses $%04X with interrupts on" % a)

    def call(self, entry, kind="other", buf=None, y=None, limit=20):
        c, self.buf = self.cpu, buf
        c.dp, c.s, c.u, c.y = 0, STACK - 2, 0x5A5A, 0x6B6B if y is None else y
        c.a, c.b, c.x, c.cc = (self.r.randrange(256) for _ in range(4))
        c.cc &= 0x0F
        if kind == "init":
            c.cc |= 0x50
        want_i = c.cc & 0x50
        self.m[c.s:c.s + 2] = DONE.to_bytes(2, "big")
        page = bytes(self.m[:256])
        c.pc, self.watch, t = self.head + entry, kind, c.cycles
        try:
            while c.pc != DONE:
                if not (self.at <= c.pc < self.at + len(self.mod) or c.pc == WDK):
                    raise Broken("runs off to $%04X" % c.pc)
                self.cached += c.pc == WDK
                c.step()
                if c.cycles - t > limit * SECOND:
                    raise Broken("still busy after %d seconds" % limit)
        finally:
            self.watch = False
        if c.s != STACK:
            raise Broken("the stack is %d bytes out" % (c.s - STACK))
        if bytes(self.m[:256]) != page:
            raise Broken("changes the direct page")
        if c.dp:
            raise Broken("changes DP")
        if kind != "init" and c.cc & 0x50 != want_i:
            raise Broken("leaves the interrupts changed")
        return c

    def start(self):
        t = [0x4456, 0xBBA9] if self.table_ok else [0x4456, 0x0000]
        b = b"".join(w.to_bytes(2, "big") for w in t) + b"\x04" + b"".join(
            w.to_bytes(2, "big") for w in (self.alsn, self.wr, WDK, self.live))
        self.m[self.table:self.table + 13] = b
        self.m[TYPE:TYPE + 4] = bytes((1, KIND | 3, KIND | 3, 0x20))
        self.m[MPI:MPI + 2] = b"\0\0"
        self.m[CUR] = 1
        self.call(0, "init", y=self.table)

    def sector(self, unit, lsn, data=None):
        """-> (the error or None, the 256 bytes at the buffer)"""
        buf = self.r.randrange(0x3000, 0x3F00) if self.at < 0x3000 or self.at > 0x4000 \
            else self.r.randrange(0x5000, 0x5F00)
        self.m[CUR] = 1 + unit
        self.m[self.alsn:self.alsn + 3] = lsn.to_bytes(3, "big")
        self.m[self.wr] = 0 if data is None else self.r.randrange(1, 256)
        self.m[8:10] = buf.to_bytes(2, "big")
        if data is not None:
            self.m[buf:buf + 256] = data
        around = bytes(self.m[buf - 16:buf]), bytes(self.m[buf + 256:buf + 272])
        n = self.cached
        c = self.call(12, "sector", buf)
        if around != (bytes(self.m[buf - 16:buf]), bytes(self.m[buf + 256:buf + 272])):
            raise Broken("writes past the buffer")
        if data is not None and bytes(self.m[buf:buf + 256]) != data:
            raise Broken("a write changes the buffer")
        if data is not None and self.cached == n and not c.cc & 1:
            raise Broken("a write without DA_WDK first")
        if hasattr(self.dev, "idle") and not self.dev.idle():
            raise Broken("leaves the hardware switched (Device.idle)")
        return (c.x if c.cc & 1 else None), bytes(self.m[buf:buf + 256])


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    module = open(sys.argv[1], "rb").read()
    spec = importlib.util.spec_from_file_location("device", sys.argv[2])
    device = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(device)
    r, D = random.Random(int(os.environ.get("SEED", "1"))), device.Device

    print("%s:" % sys.argv[1])
    if module[:2] != b"\x87\xCD" or (module[2] << 8 | module[3]) != len(module):
        sys.exit("  not a finished module (make builds one)")
    check("768 bytes at most", len(module) + (module[11] << 8 | module[12]) <= 768, "%d bytes" % len(module))

    def new(moved=False, **k):
        q = Machine(module, device, r)
        for n, v in k.items():
            setattr(q if n == "table_ok" else q.dev, n, v)
        q.start()
        if moved:
            q.move()
        return q

    def attempt(what, f):
        try:
            f()
            check(what, True)
        except (Broken, AssertionError) as e:
            check(what, False, e)
        except Exception as e:                      # (the simulator's: a bad opcode)
            check(what, False, "%s: %s" % (type(e).__name__, e))

    top = min(D.SECTORS, 1 << 24)
    numbers = [n for n in (0, 1, 255, 256, 0x1234, 0xFFFF, 0x10000, 0x123456, top - 1) if n < top]

    def rw(moved):
        def go():
            for unit in range(min(D.UNITS, 2)):
                q = new(moved)
                have = {}
                for n in numbers + [r.randrange(top) for _ in range(20)]:
                    d = bytes(r.randrange(256) for _ in range(256))
                    if r.random() < .5:
                        q.dev.disk[unit, n] = d
                    else:
                        e, _ = q.sector(unit, n, d)
                        assert e is None, "a write of sector %d failed, error %s" % (n, e)
                    have[unit, n] = d
                    assert q.dev.disk == have, "after a write, sector %d of unit %d is not right" % (n, unit)
                for (u, n), d in have.items():
                    e, got = q.sector(u, n)
                    assert e is None, "a read of sector %d failed, error %s" % (n, e)
                    assert got == d, "sector %d of unit %d reads wrong" % (n, u)
                assert q.dev.disk == have, "reading changed the disk"
        return go
    for i in range(3):
        attempt("sectors written and read, at an address of its own (%d)" % (i + 1), rw(False))
    attempt("the same after TIGER moved it", rw(True))

    def refuses(want=None, writes=True, untouched=False, **k):
        def go():
            q = new(**k)
            t = q.touched
            for d in (None, bytes(256)) if writes else (None,):
                e, _ = q.sector(0, 5, d)
                assert e is not None, "no error"
                assert e in ((want,) if want else range(1, 256)), "error %d" % e
            assert not q.dev.disk, "something was written"
            assert not untouched or not t, "it used the hardware"
        return go
    attempt("no hardware there: DEV_NOT_FOUND", refuses(NO_DEV, present=False))
    attempt("an older TIGER (no table): nothing touched", refuses(NO_DEV, table_ok=False, untouched=True))

    def later(want=None, **k):                      # it goes wrong once started
        def go():
            q = new()
            for n, v in k.items():
                setattr(q.dev, n, v)
            for d in (None, bytes(256)) if "readonly" not in k else (bytes(256),):
                e, _ = q.sector(0, 5, d)
                assert e is not None, "no error"
                assert e in ((want,) if want else range(1, 256)), "error %d" % e
            assert not q.dev.disk, "something was written"
        return go
    if D.READONLY:
        attempt("a read-only disk: WR_PR_ON", later(WR_PR_ON, readonly=True))
    attempt("gone after the start: an error", later(present=False))
    for name, what in (("broken", "it never answers: an error in the end"), ("bad", "it reports an error: passed on")):
        if hasattr(D(bytearray(65536)), name):
            attempt(what, later(**{name: True}))

    def rest():
        q = new()
        q.m[CUR] = 2
        assert q.call(9).b == 80, "DV_LIM: not the drive type's tracks"
        q.m[STATUS:STATUS + 4] = bytes(4)
        c = q.call(15)
        assert not c.cc & 1 and bytes(q.m[STATUS:STATUS + 4]) == b"\0\0\xC0\0", "DV_NEWDISK"
        assert q.call(18).cc & 1, "DV_WTRACK: not refused"
        q.call(3), q.call(6)
    attempt("the other calls", rest)
    if fails:
        sys.exit("%d FAILED" % len(fails))
    print("All passed. %d bytes." % len(module))


if __name__ == "__main__":
    main()
