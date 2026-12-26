#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_linmem.py - linear memory (apps/linmem.asm) in tools/sim6809.py,
against a strict model of the VM calls and a plain Python array.

The model has 1 or 2 frames. It fails a map when every frame is held, loses
what was written to a page let go as unchanged, fills a frame that was let
go with rubbish, and ruins the registers a call need not keep. So a stale
pointer, a lost write or a kept register shows as a wrong byte."""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

ORG, DONE = 0x1000, 0xDEAD
VMA, VMM, VMU = 0x9AF7, 0x9AFA, 0x9AFD   # VMAllocW, VMMapW, VMUnmapW
NAMES = ["lm_alloc", "lm_open", "lm_ptr", "lm_ld", "lm_st", "lm_ldw",
         "lm_stw", "lm_read", "lm_write", "lm_drop", "t_hit"]
CUR1, CUR2, BUF = 0x0200, 0x0210, 0x3000
PAGES = 20
PS = 0x200                           # a page: 512 bytes (two sectors)
FAIL, COUNT, CYC = [], {}, {}


def build():
    src = [f"                org     ${ORG:X}"]
    src += [f"                lbra    {n}" for n in NAMES]
    for n, v in (("VMAllocW", VMA), ("VMMapW", VMM), ("VMUnmapW", VMU),
                 ("CC_C", 1), ("INSUFF_SPACE", 3), ("INV_RECORD", 8)):
        src.append(f"{n:15} equ     ${v:X}")
    src.append('                include "linmem.asm"')
    src += ["t_hit           LM_HIT  t_miss          ; the inline read",
            "                rts",
            "t_miss          lbsr    lm_ld",
            "                rts"]
    d = tempfile.mkdtemp()
    asm, out = os.path.join(d, "t.asm"), os.path.join(d, "t.bin")
    open(asm, "w").write("\n".join(src) + "\n")
    subprocess.run([os.environ.get("LWASM", "lwasm"), "--6809", "-I",
                    os.path.join(HERE, "..", "apps"), "--format=raw",
                    "-o", out, asm], check=True)
    return open(out, "rb").read()


class Machine:
    def __init__(self, img, frames, rng):
        self.m = bytearray(65536)
        self.m[ORG:ORG + len(img)] = img
        self.entry = {n: ORG + 3 * i for i, n in enumerate(NAMES)}
        self.size = len(img)
        self.frames = [0x5000, 0x7000][:frames]
        self.held = [None] * frames          # (handle, page) in each
        self.store = {}
        self.rng = rng
        self.maps = 0

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v

    def vm(self, cpu):
        if cpu.pc == VMA:
            if not 1 <= cpu.x <= 32752:               # X = pages of 512
                cpu.x, cpu.cc = 3, cpu.cc | 1
            else:
                h = 1 + len({k[0] for k in self.store})
                for p in range(cpu.x):
                    self.store[(h, p)] = bytes(PS)
                cpu.a, cpu.x, cpu.cc = h, 0, cpu.cc & ~1
            return
        key = (cpu.a, cpu.x)                        # handle, page word
        if cpu.pc == VMM:
            if key not in self.store:
                cpu.x, cpu.cc = 8, cpu.cc | 1
            elif key in self.held or None in self.held:
                if key in self.held:
                    f = self.held.index(key)
                else:
                    f = self.held.index(None)
                    self.held[f] = key
                    a = self.frames[f]
                    self.m[a:a + PS] = self.store[key]
                    self.maps += 1
                cpu.y, cpu.x, cpu.cc = self.frames[f], 0, cpu.cc & ~1
            else:
                cpu.x, cpu.cc = 3, cpu.cc | 1
        else:
            if key not in self.held:
                raise SystemExit(f"unmap of a page not mapped: {key}")
            f = self.held.index(key)
            a = self.frames[f]
            if cpu.y:
                self.store[key] = bytes(self.m[a:a + PS])
            self.held[f] = None
            self.m[a:a + PS] = self.rng.randbytes(PS)
            cpu.x = 0x1234
        cpu.a, cpu.b = self.rng.randrange(256), self.rng.randrange(256)

    def run(self, name, a=0, b=0, x=0, y=0, u=CUR1, count=None, d=None):
        if d is not None:
            a, b = d >> 8, d & 0xFF
        cpu = CPU(self)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.cc = 0, a, b, x, y, u, 0
        s = 0x0F00
        if count is not None:
            s -= 2
            self.m[s], self.m[s + 1] = count >> 8, count & 0xFF
        s -= 2
        self.m[s], self.m[s + 1] = DONE >> 8, DONE & 0xFF
        cpu.s = s
        cpu.pc = self.entry[name]
        for _ in range(3000000):
            if cpu.pc == DONE:
                if cpu.u != u:
                    raise SystemExit(f"{name}: changed U")
                if cpu.s != s + 2:
                    raise SystemExit(f"{name}: stack off by {cpu.s - s - 2}")
                return cpu
            if cpu.pc in (VMA, VMM, VMU):
                self.vm(cpu)
                cpu.pc = self.m[cpu.s] << 8 | self.m[cpu.s + 1]
                cpu.s += 2
                continue
            cpu.step()
        raise SystemExit(f"{name}: did not return")


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def pos(rng, room, pages=PAGES):
    """a position, often beside a page's edge; room bytes must fit"""
    if rng.random() < 0.4:
        p = rng.randrange(1, pages) * PS + rng.randrange(-3, 3)
    else:
        p = rng.randrange(pages * PS)
    return min(p, pages * PS - room)


def session(img, frames, seed, steps, pages=PAGES):
    rng = random.Random(seed)
    m = Machine(img, frames, rng)
    c = m.run("lm_alloc", d=pages // 2)
    check("alloc: pages from K", not c.cc & 1 and len(m.store) == pages,
          f"{len(m.store)} pages")
    h = c.a
    m.run("lm_open", a=h, x=CUR2, u=CUR1)
    m.run("lm_open", a=h, x=CUR1, u=CUR2)
    model = bytearray(pages * PS)
    for step in range(steps):
        u = rng.choice((CUR1, CUR2))
        op = rng.choice(("hit", "ld", "st", "ldw", "stw", "ptr", "read", "write",
                         "drop"))
        n = {"ldw": 2, "stw": 2}.get(op, 1)
        if op in ("read", "write"):
            n = rng.choice((0, 1, 2, 17, 300, 1500))
        p = pos(rng, max(n, 1), pages)
        hi, lo = p >> 16, p & 0xFFFF
        tag = f"frames {frames} seed {seed} step {step} {op} {p:05X}"
        if op == "hit":
            c = m.run("t_hit", b=hi, x=lo, u=u)
            ok = not c.cc & 1 and c.a == model[p]
        elif op == "ld":
            c = m.run("lm_ld", b=hi, x=lo, u=u)
            ok = not c.cc & 1 and c.a == model[p] and c.x == lo and c.b == hi
        elif op == "st":
            v = rng.randrange(256)
            c = m.run("lm_st", a=v, b=hi, x=lo, u=u)
            model[p] = v
            ok = not c.cc & 1 and c.a == v and c.x == lo
        elif op == "ldw":
            c = m.run("lm_ldw", b=hi, x=lo, u=u)
            ok = (not c.cc & 1 and c.d == (model[p] << 8 | model[p + 1])
                  and c.x == lo)
        elif op == "stw":
            v = rng.randrange(65536)
            c = m.run("lm_stw", b=hi, x=lo, y=v, u=u)
            model[p:p + 2] = bytes([v >> 8, v & 0xFF])
            ok = not c.cc & 1 and c.y == v
        elif op == "ptr":
            w = rng.randrange(2)
            c = m.run("lm_ptr", a=w, b=hi, x=lo, u=u)
            left = PS - (p & (PS - 1))
            ok = not c.cc & 1 and c.d == left and m.m[c.x] == model[p]
            if ok and w:
                v = rng.randrange(256)
                m.m[c.x], model[p] = v, v
        elif op == "read":
            m.m[BUF:BUF + 0x800] = bytes(0x800)
            c = m.run("lm_read", b=hi, x=lo, y=BUF, u=u, count=n)
            ok = (not c.cc & 1 and m.m[BUF:BUF + n] == model[p:p + n]
                  and not any(m.m[BUF + n:BUF + 0x800]) and c.y == BUF + n)
        elif op == "write":
            data = rng.randbytes(n)
            m.m[BUF:BUF + n] = data
            c = m.run("lm_write", b=hi, x=lo, y=BUF, u=u, count=n)
            model[p:p + n] = data
            ok = not c.cc & 1 and c.y == BUF + n
        else:
            c = m.run("lm_drop", u=u)
            ok = not c.cc & 1
        check("bytes match the model", ok, tag)
        if not ok:
            return m
    for u in (CUR1, CUR2):
        m.run("lm_drop", u=u)
    whole = b"".join(m.store[(h, p)] for p in range(pages))
    check("every write reached its page", whole == bytes(model),
          f"frames {frames} seed {seed}")
    check("no page left mapped", all(k is None for k in m.held), str(m.held))
    return m


def main():
    img = build()
    for frames in (1, 2):
        for seed in range(6):
            session(img, frames, seed, 250)
    for frames in (1, 2):                    # 160K: the high byte 0, 1, 2 (pages of 512)
        for seed in range(4):
            session(img, frames, seed, 300, 320)
    session(img, 2, 7, 300, 9600)           # 4.7M: pages past 8191
    # errors
    m = Machine(img, 1, random.Random(9))
    h = m.run("lm_alloc", d=4).a
    m.run("lm_open", a=h, x=0)
    for name in ("lm_ld", "lm_st", "lm_ldw", "lm_stw"):
        c = m.run(name, b=2, x=0)
        check("past 4K: refused", c.cc & 1 and c.x == 8, name)
        c = m.run(name, b=1, x=0)
        check("past the handle: refused", c.cc & 1 and c.x == 8, name)
    c = m.run("lm_read", b=0, x=0x0FFE, y=BUF, count=8)
    check("a copy off the end stops", c.cc & 1 and c.x == 8)
    c = m.run("lm_alloc", d=16376)
    check("16376K: allowed", not c.cc & 1)
    c = m.run("lm_alloc", d=16377)
    check("more than 16376K: refused", c.cc & 1 and c.x == 3)
    # a hit's cost
    m.run("lm_ld", b=0, x=5)
    for name, kw in (("lm_ptr", {}), ("lm_ld", {}), ("lm_st", {"a": 1}), ("t_hit", {}),
                     ("lm_ldw", {}), ("lm_stw", {})):
        cpu_cost = measure(m, name, b=0, x=5, **kw)
        CYC[name] = cpu_cost
    for k, v in COUNT.items():
        print(f"  {k}: {v}")
    print(f"  library: {len(img) - 3 * len(NAMES)} bytes; cycles when the page"
          " is mapped: " + ", ".join(f"{k} {v}" for k, v in CYC.items()))
    for f in FAIL[:10]:
        print("FAIL", f)
    print("test_linmem:", "FAIL" if FAIL else "ok")
    return 1 if FAIL else 0


def measure(m, name, **regs):
    """cycles of one call, the BSR/JSR to it not counted"""
    seen = []
    real = CPU.step

    def step(cpu):
        real(cpu)
        seen[:] = [cpu.cycles]
    CPU.step = step
    try:
        m.run(name, **regs)
    finally:
        CPU.step = real
    return seen[0] - 5          # (less the jump table's LBRA)


if __name__ == "__main__":
    sys.exit(main())
