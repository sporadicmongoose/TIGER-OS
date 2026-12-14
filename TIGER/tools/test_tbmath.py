#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbmath.py - TigerBASIC's maths functions (apps/tbmath.asm) against
mpmath at 40 digits. Each result must be within a few units of its last
place (SIN and COS also allow for the argument's own rounding, |x| 2^-30);
the errors (illegal quantity, overflow, division by 0) as BASIC's."""
import os
import random
import sys
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from tbsim import Sim, pack, unpack, ulp                       # noqa: E402
import mpmath as mp                                            # noqa: E402

mp.mp.dps = 40
NAMES = ["lda", "ldb", "sta", "sqr", "log", "exp", "sin", "cos", "tan", "atn", "pwr", "rnd"]
S = Sim(NAMES, ["tbfloat.asm", "tbmath.asm"])
A, B, R, SEED = 0x3000, 0x3010, 0x3020, 0x3030
FAIL, COUNT, WORST = [], {}, {}


def call1(name, x, y=None):
    S.m[A:A + 5] = pack(x)
    S.run("lda", x=A)
    if y is not None:
        S.m[B:B + 5] = pack(y)
        S.run("ldb", x=B)
    c = S.run(name)
    if c.cc & 1:
        return None, c.a
    S.run("sta", x=R)
    return unpack(bytes(S.m[R:R + 5])), 0


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def near(name, x, want, got, units, extra=F(0)):
    want = F(mp.nstr(want, 30)) if not isinstance(want, F) else want
    err = abs(got - want)
    tol = units * ulp(want) + extra
    if want != 0 and ulp(want):
        WORST[name] = max(WORST.get(name, 0), float(err / ulp(want)))
    check(name, err <= tol, f"{x if isinstance(x, tuple) else float(x)!r}: got {float(got)!r} want {float(want)!r} "
          f"({float(err / ulp(want)) if ulp(want) else 0:.2f} units)")


def rnd(lo, hi, neg=True):
    v = F(random.uniform(lo, hi)).limit_denominator(10 ** 12)
    v = unpack(pack(v))
    return -v if neg and random.random() < 0.5 else v


random.seed(int(os.environ.get("SEED", "1")))
mpf = lambda v: mp.mpf(v.numerator) / v.denominator          # noqa: E731

for i in range(150):
    x = unpack(pack(F(random.random()) * F(10) ** random.randint(-30, 30)))
    got, e = call1("sqr", x)
    near("SQR", x, mp.sqrt(mpf(x)), got if got is not None else F(-1), 2)
for x in [F(0), F(1), F(4), F(2), F(1, 4), F(10 ** 10)]:
    got, e = call1("sqr", x)
    near("SQR", x, mp.sqrt(mpf(x)), got, 1)
check("SQR(-1) illegal", call1("sqr", F(-1)) == (None, 4))

for i in range(150):
    x = unpack(pack(F(random.random()) * F(10) ** random.randint(-30, 30) + F(1, 10 ** 40)))
    got, e = call1("log", x)
    near("LOG", x, mp.log(mpf(x)), got if got is not None else F(10 ** 9), 4, F(1, 2 ** 33))
for x in [F(1), F(2), F(1, 2), F(10), unpack(pack(F(10001, 10000)))]:
    got, e = call1("log", x)
    near("LOG", x, mp.log(mpf(x)), got, 4, F(1, 2 ** 33))
check("LOG(0) illegal", call1("log", F(0)) == (None, 4))
check("LOG(-2) illegal", call1("log", F(-2)) == (None, 4))

for i in range(150):
    x = rnd(0, 88)
    got, e = call1("exp", x)
    near("EXP", x, mp.exp(mpf(x)), got if got is not None else F(0), 4 + abs(x) / 8)
for x in [F(0), F(1), F(-1), F(88), F(-87)]:
    got, e = call1("exp", x)
    near("EXP", x, mp.exp(mpf(x)), got, 4 + abs(x) / 8)
check("EXP(89) overflow", call1("exp", F(89))[1] == 1)
check("EXP(-100) is 0", call1("exp", F(-100)) == (0, 0))

for name, f in (("SIN", mp.sin), ("COS", mp.cos)):
    for i in range(150):
        x = rnd(0, 20) if i % 3 else rnd(0, 1000)
        got, e = call1(name.lower(), x)
        near(name, x, f(mpf(x)), got, 4, abs(x) / 2 ** 30 + F(1, 2 ** 34))
    for x in [F(0), unpack(pack(F(mp.nstr(mp.pi / 2, 25)))), unpack(pack(F(mp.nstr(mp.pi, 25)))), F(1), F(-1)]:
        x = F(x) if not isinstance(x, F) else x
        got, e = call1(name.lower(), x)
        near(name, x, f(mpf(x)), got, 4, abs(x) / 2 ** 30 + F(1, 2 ** 34))
for i in range(80):
    x = rnd(0, 1.5)
    got, e = call1("tan", x)
    t = mp.tan(mpf(x))
    near("TAN", x, t, got, 6, (1 + abs(F(mp.nstr(t, 20)))) ** 2 * F(1, 2 ** 31))

for i in range(150):
    x = rnd(0, 3) if i % 2 else rnd(0, 1000)
    got, e = call1("atn", x)
    near("ATN", x, mp.atan(mpf(x)), got, 4)
for x in [F(0), F(1), F(-1), unpack(pack(F(mp.nstr(mp.tan(mp.pi / 12), 25))))]:
    got, e = call1("atn", x)
    near("ATN", x, mp.atan(mpf(x)), got, 4)

for i in range(120):
    if i % 2:
        x, y = rnd(0, 10, False), rnd(0, 5)
    else:
        x, y = rnd(0, 10), F(random.randint(-12, 12))
    if x == 0:
        continue
    want = mpf(x) ** mpf(y)
    if abs(want) > mp.mpf("1e37") or abs(want) < mp.mpf("1e-37"):
        continue
    got, e = call1("pwr", x, y)
    lnx = abs(F(mp.nstr(mp.log(abs(mpf(x))), 20)))
    near("^", (x, y), want, got if got is not None else F(10 ** 30), 8 + 16 * abs(y) * lnx)
check("2^10 exact", call1("pwr", F(2), F(10)) == (1024, 0))
check("(-2)^3 = -8", call1("pwr", F(-2), F(3)) == (-8, 0))
check("2^-2 = .25", call1("pwr", F(2), F(-2)) == (F(1, 4), 0))
check("5^0 = 1", call1("pwr", F(5), F(0)) == (1, 0))
check("0^3 = 0", call1("pwr", F(0), F(3)) == (0, 0))
check("0^-1 division by 0", call1("pwr", F(0), F(-1))[1] == 2)
check("(-2)^.5 illegal", call1("pwr", F(-2), F(1, 2))[1] == 4)

S.m[SEED:SEED + 4] = bytes(4)
vals = []
for i in range(400):
    S.m[A:A + 5] = pack(10)
    S.run("lda", x=A)
    S.run("rnd", x=SEED)
    S.run("sta", x=R)
    vals.append(unpack(bytes(S.m[R:R + 5])))
check("RND(10) within 0 to 10", all(0 <= v < 10 for v in vals))
check("RND(10) spread", len(set(int(v) for v in vals)) == 10 and len(set(vals)) > 390)
mean = sum(vals) / len(vals)
check("RND(10) mean near 5", abs(mean - 5) < F(1, 2), f"{float(mean)}")

for k in sorted(COUNT):
    w = f"   worst {WORST[k]:.2f} units" if k in WORST else ""
    print(f"  {k:<26} {COUNT[k]:>4} checks{w}")
print("  cycles, average (CoCo 2: 0.89 MHz):")
for k in ["sqr", "log", "exp", "sin", "cos", "tan", "atn", "pwr", "rnd"]:
    if k in S.cycles:
        a = sum(S.cycles[k]) / len(S.cycles[k])
        print(f"    {k.upper():<4} {a:8.0f}  ({a / 894.886:5.1f} ms)")
print(f"{len(S.img)} bytes with tbfloat.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:25]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
