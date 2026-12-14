#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbvar.py - TigerBASIC's strings and arrays (apps/tbvar.asm) against a
Python model. A small heap makes the garbage collector run often; after every
step each variable's string is checked, and the heap walked: every live
block's back-link names a descriptor that points at it with its length, and
the live blocks are just the strings the descriptors hold."""
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from tbsim import Sim                                          # noqa: E402

NAMES = ["st_free", "st_new", "st_assign", "st_cat", "st_mid", "st_cmp", "st_gc",
         "ar_dim", "ar_elem"]
S = Sim(NAMES, ["tbfloat.asm", "tbvar.asm"])
M = S.m
RT = 0x2000
VARS, NV = 0x2100, 12                  # string variables' descriptors
TMP, NT = 0x2200, 4                    # temporaries
SLOTS = 0x2210                         # array slots
ARB = 0x2300
CONST = 0x3000                         # constants: descriptors at 0x3000 + 3i
FAIL, COUNT = [], {}


def w16(a, v):
    M[a], M[a + 1] = (v >> 8) & 0xFF, v & 0xFF


def r16(a):
    return M[a] << 8 | M[a + 1]


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def reset(heap_bytes):
    M[0x2000:0x4000] = bytes(0x2000)
    top = ARB + heap_bytes
    w16(RT + 0, top)
    w16(RT + 2, top)
    w16(RT + 4, ARB)
    w16(RT + 6, ARB)
    w16(RT + 8, TMP)
    w16(RT + 10, TMP + 3 * NT)


def text(desc):
    n = M[desc]
    p = r16(desc + 1)
    return bytes(M[p:p + n]) if n else b""


def walk():
    """the heap's live blocks: {descriptor: chars address}"""
    top, bot = r16(RT), r16(RT + 2)
    live, p = {}, top
    while p > bot:
        n, owner = M[p - 3], r16(p - 2)
        lo = p - 3 - n
        if owner:
            live[owner] = lo
            if M[owner] != n or r16(owner + 1) != lo:
                return None, f"block {lo:04X}: owner {owner:04X} says {M[owner]} at {r16(owner + 1):04X}"
        p = lo
    return live, (p == bot)


def verify(model, step, extra=()):
    for i in range(NV):
        got = text(VARS + 3 * i)
        if got != model[i]:
            check("strings hold what the model does", False,
                  f"step {step}: v{i} = {got!r}, want {model[i]!r}")
            return
    check("strings hold what the model does", True)
    live, ok = walk()
    if live is None:
        check("heap back-links", False, f"step {step}: {ok}")
        return
    owners = {VARS + 3 * i for i in range(NV) if model[i]}
    owners |= {d for d in extra if M[d]}
    owners |= {TMP + 3 * k for k in range(NT) if M[TMP + 3 * k]}
    check("heap back-links", ok and set(live) == owners,
          f"step {step}: live {sorted(map(hex, live))} owners {sorted(map(hex, owners))}")


def put_const(i, s):
    d = CONST + 3 * i
    p = 0x3100 + 256 * i
    M[d] = len(s)
    w16(d + 1, p)
    M[p:p + len(s)] = s
    return d


def call(name, **k):
    return S.run(name, u=RT, **k)


random.seed(int(os.environ.get("SEED", "1")))
reset(480)
consts = [put_const(i, bytes(random.choice(b"ABCDEFGHIJ") for _ in range(random.randint(0, 60))))
          for i in range(12)]
model = [b""] * NV
errors = 0
for step in range(600):
    op = random.random()
    i = random.randrange(NV)
    vi = VARS + 3 * i
    if op < 0.25:                                     # v = a constant
        c = random.choice(consts)
        cpu = call("st_assign", x=vi, y=c)
        model[i] = b"" if cpu.cc & 1 else text(c)
        errors += cpu.cc & 1
    elif op < 0.40:                                   # v = another variable
        j = random.randrange(NV)
        cpu = call("st_assign", x=vi, y=VARS + 3 * j)
        model[i] = model[j] if not cpu.cc & 1 or i == j else b""
        errors += cpu.cc & 1
    elif op < 0.65:                                   # v = a + b, through a temporary
        a, b = random.randrange(NV), random.randrange(NV)
        t = TMP + 3 * random.randrange(NT)
        want = model[a] + model[b]
        cpu = call("st_cat", x=t, y=VARS + 3 * a, a=(VARS + 3 * b) >> 8, b=(VARS + 3 * b) & 0xFF)
        if len(want) > 255:
            check("join past 255: string too long", cpu.cc & 1 and cpu.a == 8, f"{cpu.a}")
            continue
        if cpu.cc & 1:
            check("join: only out of memory", cpu.a == 5, f"{cpu.a}")
            errors += 1
            continue
        check("join into a temporary", text(t) == want)
        cpu = call("st_assign", x=vi, y=t)
        model[i] = want
        check("temporary handed over, emptied", M[t] == 0)
    elif op < 0.85:                                   # v = MID$(a, s, n)
        a = random.randrange(NV)
        t = TMP + 3 * random.randrange(NT)
        st, n = random.randint(0, 70), random.randint(0, 70)
        cpu = call("st_mid", x=t, y=VARS + 3 * a, a=st, b=n)
        if cpu.cc & 1:
            check("part: only out of memory", cpu.a == 5, f"{cpu.a}")
            errors += 1
            continue
        want = model[a][st:st + n]
        check("part of a string", text(t) == want, f"{model[a]!r}[{st}:{st}+{n}] = {text(t)!r}")
        call("st_assign", x=vi, y=t)
        model[i] = want
    elif op < 0.93:                                   # compare
        a, b = random.randrange(NV), random.randrange(NV)
        cpu = call("st_cmp", x=VARS + 3 * a, y=VARS + 3 * b)
        want = 0 if model[a] == model[b] else (1 if model[a] > model[b] else 0xFF)
        check("compare, the usual order", cpu.a == want, f"{model[a]!r} {model[b]!r}: {cpu.a}")
    elif op < 0.97:                                   # v = ""
        call("st_free", x=vi)
        model[i] = b""
    else:
        call("st_gc")
        top, p, dead = r16(RT), r16(RT), 0
        while p > r16(RT + 2):
            dead += r16(p - 2) == 0
            p -= 3 + M[p - 3]
        check("after a collection nothing is dead", dead == 0, f"{dead}")
    verify(model, step)
check("the heap was full at times (collections and out of memory tried)", errors > 0, f"{errors}")
# a full collection: the live bytes are exactly the strings
call("st_gc")
live_bytes = r16(RT) - r16(RT + 2)
check("after collecting, the heap is exactly the live strings",
      live_bytes == sum(len(s) + 3 for s in model if s), f"{live_bytes}")

# a join past 255 characters
reset(1200)
big = put_const(0, b"x" * 200)
call("st_assign", x=VARS, y=big)
call("st_assign", x=VARS + 3, y=big)
cpu = call("st_cat", x=TMP, y=VARS, a=(VARS + 3) >> 8, b=(VARS + 3) & 0xFF)
check("join of 200 + 200: string too long", cpu.cc & 1 and cpu.a == 8, f"{cpu.cc & 1} {cpu.a}")
check("... the two strings kept", text(VARS) == b"x" * 200 and text(VARS + 3) == b"x" * 200)


# ---------------------------------------------------------------- arrays
reset(3000)
A0, A1, A2, A3, A4 = (SLOTS + 2 * k for k in range(5))


def bounds(*b):
    for k, v in enumerate(b):
        w16(0x3800 + 2 * k, v & 0xFFFF)
    return 0x3800


def subs(*b):
    for k, v in enumerate(b):
        w16(0x3900 + 2 * k, v & 0xFFFF)
    return 0x3900


cpu = call("ar_dim", x=A0, a=0, b=2, y=bounds(3, 4))
check("DIM A(3,4)", not cpu.cc & 1)
blk = r16(A0)
check("its block: type, dimensions, sizes", bytes(M[blk:blk + 6]) == bytes([0, 2, 0, 4, 0, 5]))
check("elements zeroed", all(v == 0 for v in M[blk + 6:blk + 6 + 20 * 5]))
check("the arrays' top moved", r16(RT + 6) == blk + 6 + 100)
ok = True
for i in range(4):
    for j in range(5):
        cpu = call("ar_elem", x=A0, a=0, b=2, y=subs(i, j))
        ok &= not cpu.cc & 1 and cpu.x == blk + 6 + (i * 5 + j) * 5
check("A(i,j): every element's address", ok)
for sub in [(4, 0), (0, 5), (-1, 0), (0, -1)]:
    cpu = call("ar_elem", x=A0, a=0, b=2, y=subs(*sub))
    check("A out of bounds: bad subscript", cpu.cc & 1 and cpu.a == 6, f"{sub}")
cpu = call("ar_elem", x=A0, a=0, b=1, y=subs(1))
check("A with one subscript: bad subscript", cpu.cc & 1 and cpu.a == 6)
cpu = call("ar_dim", x=A0, a=0, b=1, y=bounds(3))
check("DIM A again: redimensioned array", cpu.cc & 1 and cpu.a == 7)
cpu = call("ar_dim", x=A1, a=1, b=1, y=bounds(-1))
check("DIM with -1: illegal quantity", cpu.cc & 1 and cpu.a == 4)

cpu = call("ar_elem", x=A1, a=1, b=2, y=subs(10, 10))
blk1 = r16(A1)
check("B%(10,10) unmade: 0-10 each, made", not cpu.cc & 1 and bytes(M[blk1:blk1 + 6]) == bytes([1, 2, 0, 11, 0, 11]))
check("B%(10,10): the last element", cpu.x == blk1 + 6 + 120 * 2)
cpu = call("ar_elem", x=A1, a=1, b=2, y=subs(11, 0))
check("B%(11,0): bad subscript", cpu.cc & 1 and cpu.a == 6)

cpu = call("ar_dim", x=A2, a=0, b=3, y=bounds(2, 3, 4))
blk2 = r16(A2)
ok = True
for i, j, k in [(0, 0, 0), (2, 3, 4), (1, 2, 3), (2, 0, 1)]:
    cpu = call("ar_elem", x=A2, a=0, b=3, y=subs(i, j, k))
    ok &= cpu.x == blk2 + 2 + 6 + ((i * 4 + j) * 5 + k) * 5
check("C(i,j,k), three dimensions", ok)

cpu = call("ar_dim", x=A3, a=0, b=2, y=bounds(200, 200))
check("DIM D(200,200): out of memory", cpu.cc & 1 and cpu.a == 5)
cpu = call("ar_dim", x=A3, a=0, b=2, y=bounds(30000, 30000))
check("DIM D(30000,30000): out of memory (the product)", cpu.cc & 1 and cpu.a == 5)
check("D not made", r16(A3) == 0)

# a string array's elements own heap strings through a collection
cpu = call("ar_dim", x=A4, a=2, b=1, y=bounds(9))
blk4 = r16(A4)
c = [put_const(k, bytes([65 + k]) * (5 + k)) for k in range(10)]
for k in range(10):
    call("ar_elem", x=A4, a=2, b=1, y=subs(k))
    el = S.run("ar_elem", u=RT, x=A4, a=2, b=1, y=subs(k)).x
    call("st_assign", x=el, y=c[k])
for k in range(0, 10, 2):                          # let half go: holes
    el = call("ar_elem", x=A4, a=2, b=1, y=subs(k)).x
    call("st_free", x=el)
call("st_gc")
ok = True
for k in range(10):
    el = call("ar_elem", x=A4, a=2, b=1, y=subs(k)).x
    want = b"" if k % 2 == 0 else bytes([65 + k]) * (5 + k)
    ok &= text(el) == want
check("S$(k) after a collection", ok)
live, whole = walk()
check("S$'s back-links", live is not None and whole and len(live) == 5)

for k in sorted(COUNT):
    print(f"  {k:<62} {COUNT[k]:>4}")
print("  cycles, average:")
for k in NAMES:
    if k in S.cycles:
        cs = S.cycles[k]
        print(f"    {k:<10} {sum(cs) / len(cs):8.0f}  (largest {max(cs)})")
print(f"{len(S.img)} bytes with tbfloat.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:25]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
