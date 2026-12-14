#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_bigbox.py - (0.719; 2026-12-07) a
box bigger than the 3K save-under area on a stock 64K (no extended RAM), in
sim6809: sv_try lets it open when free pool pages can hold what the area
cannot, without keeping them (a trial); refuses it when the pool is full,
unless the program under it can redraw (recoverVector). Then a whole-screen
box pushed and popped: the screen under it comes back exactly and the pool
pages it borrowed are free again."""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import types                                                  # noqa: E402
_src = open(os.path.join(HERE, "test_snap.py")).read()
_src = _src[:_src.index("rnd = random.Random(682)")]          # its helpers only
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(_src, T.__file__, "exec"), T.__dict__)

SYM, MM, call, rect, area, check = T.SYM, T.MM, T.call, T.rect, T.area, T.check
T.FAIL.clear()


def free_pages(bus):
    cpu = call(bus, "mm_free_pages")
    return (cpu.a << 8) | cpu.b


def carry(cpu):
    return cpu.cc & 1


rnd = random.Random(719)
bus = T.Bus()
bus.m[SYM["mmuKind"]] = 0                  # a stock 64K: no MOOH, no CoCo 3
call(bus, "mm_init")
call(bus, "sv_init")
print("boxes bigger than 3K on a stock 64K (the pool lends pages)")
f0 = free_pages(bus)
check("the pool free at start (%d pages)" % f0, f0 >= 80)

rect(bus, 0, 191, 0, 255)                  # the whole screen: 6K
call(bus, "sv_size")
cpu = call(bus, "sv_try")
check("whole screen, pool free: may open", carry(cpu) == 0)
check("the trial kept nothing (%d free)" % free_pages(bus), free_pages(bus) == f0)

# the pool filled to 6 pages free: too few for the 3K the area cannot hold
cpu = call(bus, "mm_free_pages")
bus.m[0x0300] = 0
held = f0 - 6
bus.m[SYM["r2"] + 1] = 0
cpu = T.CPU(bus)
# take the pages with mm_alloc (B = pages)
def alloc(n):
    c = T.CPU(bus)
    c.dp, c.b, c.s, c.pc = 0, n, 0x03FE, SYM["mm_alloc"]
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    while c.pc != 0xDEAD:
        c.step()
    return c
a = alloc(held)
check("%d pages taken by a 'program' (carry %d)" % (held, a.cc & 1), a.cc & 1 == 0)
rect(bus, 0, 191, 0, 255)
call(bus, "sv_size")
rv = SYM.get("recoverVector", MM.get("recoverVector"))
bus.m[rv], bus.m[rv + 1] = 0, 0
cpu = call(bus, "sv_try")
check("whole screen, pool full, no recoverVector: refused", carry(cpu) == 1)
bus.m[rv], bus.m[rv + 1] = 0x40, 0x00
cpu = call(bus, "sv_try")
check("whole screen, pool full, recoverVector set: may open (redrawn)", carry(cpu) == 0)
bus.m[rv], bus.m[rv + 1] = 0, 0
# a 3K box still fits the area alone
rect(bus, 40, 135, 0, 255)                 # 96 rows x 32 = 3K
call(bus, "sv_size")
nb = bus.m[SYM["sv_nb"]] * 256 + bus.m[SYM["sv_nb"] + 1]
check("a 3K box: %d bytes, within the area" % nb, nb <= 3072)

# give the pages back; a whole-screen box pushed and popped
c = T.CPU(bus)
c.dp, c.x, c.b, c.s, c.pc = 0, a.x, held, 0x03FE, SYM["mm_rel"]
bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
while c.pc != 0xDEAD:
    c.step()
check("the pages given back (%d free)" % free_pages(bus), free_pages(bus) == f0)
bus.m[T.SCREEN:T.SCREEN + 6144] = bytes(rnd.randrange(256) for _ in range(6144))
before = area(bus, 0, 191, 0, 255)
rect(bus, 0, 191, 0, 255)
call(bus, "sv_size")
check("sv_try before the push: may open", carry(call(bus, "sv_try")) == 0)
rect(bus, 0, 191, 0, 255)
call(bus, "sv_push", 0x40)
sp = bus.m[MM["sv_sp"]] * 256 + bus.m[MM["sv_sp"] + 1]
kind = bus.m[sp - 1]
check("pushed as a split entry, area + pool (kind $%02X)" % kind, kind & 3 == 3)
lent = f0 - free_pages(bus)
check("pool pages lent while open: %d" % lent, 10 <= lent <= 14)
bus.m[T.SCREEN:T.SCREEN + 6144] = bytes(rnd.randrange(256) for _ in range(6144))
rect(bus, 0, 191, 0, 255)
call(bus, "sv_pop")
check("popped: the whole screen exactly as before", area(bus, 0, 191, 0, 255) == before)
check("popped: the pool's pages free again (%d)" % free_pages(bus), free_pages(bus) == f0)
print("test_bigbox: %s" % ("all big-box tests passed" if not T.FAIL else "%d FAILED" % len(T.FAIL)))
sys.exit(1 if T.FAIL else 0)
