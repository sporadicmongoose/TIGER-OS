#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbfloat.py - TigerBASIC's floating point (apps/tbfloat.asm) against an
exact model (Python fractions). Assembles a small wrapper with lwasm, runs it
in tools/sim6809.py.

Results of + - * / must be within one unit of the last place of the exact
answer (the code rounds on a guard byte, half up); compare, the integer
conversions and INT must be exact; text out must read back to the number
(9 digits) and follow BASIC's layout; text in within two units.
"""
import os
import random
import subprocess
import sys
import tempfile
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

ORG, DONE = 0x4000, 0xDEAD
NAMES = ["lda", "ldb", "sta", "add", "sub", "mul", "div", "cmp", "fint",
         "toint", "int", "str", "val"]
ENTRY = {n: ORG + 3 * i for i, n in enumerate(NAMES)}


def build():
    src = "\n".join(["                org     $4000"] +
                    [f"                lbra    fp_{n}" for n in NAMES] +
                    ['                include "tbfloat.asm"']) + "\n"
    d = tempfile.mkdtemp()
    asm, out = os.path.join(d, "t.asm"), os.path.join(d, "t.bin")
    open(asm, "w").write(src)
    lw = os.environ.get("LWASM", "lwasm")
    subprocess.run([lw, "--6809", "-I", os.path.join(HERE, "..", "apps"),
                    "--format=raw", "-o", out, asm], check=True)
    return open(out, "rb").read()


class Bus:
    def __init__(self, img):
        self.m = bytearray(65536)
        self.m[ORG:ORG + len(img)] = img

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


IMG = build()
BUS = Bus(IMG)
CYC = {}


def run(name, a=0, b=0, x=0, y=0):
    cpu = CPU(BUS)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.cc = 0, a, b, x, y, 0, 0
    cpu.s = 0x0F00
    cpu.s -= 2
    BUS.m[cpu.s], BUS.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = ENTRY[name]
    c0 = cpu.cycles
    for _ in range(2000000):
        if cpu.pc == DONE:
            CYC.setdefault(name, []).append(cpu.cycles - c0)
            return cpu
        cpu.step()
    raise SystemExit(f"fp_{name}: did not return")


# ---------------------------------------------------------------- the model
def pack(x):
    x = F(x)
    if x == 0:
        return bytes(5)
    s = x < 0
    x = abs(x)
    e = 0
    while x >= 1:
        x /= 2
        e += 1
    while x < F(1, 2):
        x *= 2
        e -= 1
    m = round(x * 2 ** 32)
    if m == 2 ** 32:
        m //= 2
        e += 1
    if not -127 <= e <= 127:
        return None
    mb = m.to_bytes(4, "big")
    return bytes([e + 128, (mb[0] & 0x7F) | (0x80 if s else 0)]) + mb[1:]


def unpack(b):
    if b[0] == 0:
        return F(0)
    m = int.from_bytes(bytes([b[1] | 0x80]) + b[2:5], "big")
    v = F(m, 2 ** 32) * F(2) ** (b[0] - 128)
    return -v if b[1] & 0x80 else v


def ulp(v):
    if v == 0:
        return F(0)
    b = pack(v)
    return F(2) ** (b[0] - 128 - 32)


A, B, R, T = 0x3000, 0x3010, 0x3020, 0x3100
FAIL = []
COUNT = {}


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def binop(name, x, y):
    BUS.m[A:A + 5] = pack(x)
    BUS.m[B:B + 5] = pack(y)
    run("lda", x=A)
    run("ldb", x=B)
    c = run(name)
    if c.cc & 1:
        return None, c.a
    run("sta", x=R)
    return unpack(bytes(BUS.m[R:R + 5])), 0


def rnd(lo=-20, hi=20):
    m = random.randint(2 ** 31, 2 ** 32 - 1)
    v = F(m, 2 ** 32) * F(2) ** random.randint(lo, hi)
    v = unpack(pack(v))
    return -v if random.random() < 0.5 else v


random.seed(int(os.environ.get("SEED", "1")))
OPS = {"add": lambda x, y: x + y, "sub": lambda x, y: x - y,
       "mul": lambda x, y: x * y, "div": lambda x, y: x / y}
for name, f in OPS.items():
    for i in range(400):
        if i % 4 == 0:      # near each other: cancellation in add/sub
            x = rnd()
            y = unpack(pack(x * (1 + F(random.randint(-9, 9), 10 ** 6))))
        else:
            x, y = rnd(), rnd()
        if name == "add" and i % 50 == 0:
            y = -x          # exactly 0
        got, err = binop(name, x, y)
        want = f(x, y)
        if got is None:
            check(f"fp_{name}", False, f"{x} {y}: error {err}")
            continue
        check(f"fp_{name}", abs(got - want) <= ulp(want),
              f"{float(x)!r} {name} {float(y)!r}: got {float(got)!r} want {float(want)!r}")

# zeros, division by 0, overflow, underflow
got, err = binop("div", F(1), F(0))
check("fp_div by 0", got is None and err == 2, f"{got} {err}")
got, err = binop("mul", F(2) ** 100, F(2) ** 100)
check("fp_mul overflow", got is None and err == 1, f"{got} {err}")
got, err = binop("mul", F(2) ** -100, F(2) ** -100)
check("fp_mul underflow is 0", got == 0 and err == 0, f"{got} {err}")
got, err = binop("add", F(0), F(3))
check("fp_add 0 + 3", got == 3)
got, err = binop("sub", F(3), F(0))
check("fp_sub 3 - 0", got == 3)
got, err = binop("mul", F(0), F(3))
check("fp_mul 0 x 3", got == 0)

# compare
for i in range(300):
    x, y = rnd(-3, 3), rnd(-3, 3)
    if i % 10 == 0:
        y = x
    if i % 23 == 0:
        x = F(0)
    BUS.m[A:A + 5] = pack(x)
    BUS.m[B:B + 5] = pack(y)
    run("lda", x=A)
    run("ldb", x=B)
    a = run("cmp").a
    want = 0 if x == y else (1 if x > y else 0xFF)
    check("fp_cmp", a == want, f"{x} {y}: {a}")

# integers
for v in [0, 1, -1, 2, 255, 256, 1000, -1000, 32767, -32768, 12345, -54]:
    c = run("fint", a=(v >> 8) & 0xFF, b=v & 0xFF)
    run("sta", x=R)
    check("fp_fint", unpack(bytes(BUS.m[R:R + 5])) == v, f"{v}")
for v in [F(0), F(1, 2), F(-1, 2), F(7, 2), F(-7, 2), F(32767), F(-32768),
          F(32768), F(-32769), F(100000), F(123456, 100)]:
    BUS.m[A:A + 5] = pack(v)
    run("lda", x=A)
    c = run("toint")
    t = int(v)          # toward 0
    if -32768 <= t <= 32767:
        d = (c.a << 8 | c.b)
        d = d - 65536 if d & 0x8000 else d
        check("fp_toint", not c.cc & 1 and d == t, f"{v}: {d} c={c.cc & 1}")
    else:
        check("fp_toint out of range", c.cc & 1, f"{v}")
for v in [F(0), F(1, 2), F(-1, 2), F(7, 2), F(-7, 2), F(5), F(-5), F(1, 1000),
          F(-1, 1000), F(123456789, 1000), F(-123456789, 1000), F(2) ** 40 + 1,
          rnd(-5, 30), rnd(-5, 30), rnd(-5, 30)]:
    v = unpack(pack(v))
    BUS.m[A:A + 5] = pack(v)
    run("lda", x=A)
    run("int")
    run("sta", x=R)
    import math
    check("fp_int", unpack(bytes(BUS.m[R:R + 5])) == math.floor(v), f"{v}")


# text out
def to_text(v):
    BUS.m[A:A + 5] = pack(v)
    run("lda", x=A)
    c = run("str", y=T)
    end = BUS.m.index(0, T)
    return BUS.m[T:end].decode(), c.y == end


FIXED = {F(0): "0", F(1): "1", F(-1): "-1", F(1, 2): ".5", F(10): "10",
         F(-5, 2): "-2.5", F(100): "100", F(10 ** 9): "1E+09",
         F(1, 1000): "1E-03", F(1, 100): ".01", F(1, 10): ".1",
         F(123456789): "123456789", F(1, 3): ".333333333",
         F(2, 3): ".666666667", F(3141592653, 10 ** 9): "3.14159265",
         F(-12345, 10 ** 7): "-1.2345E-03", F(10) ** 20: "1E+20",
         F(1, 20): ".05"}
for v, want in FIXED.items():
    got, yok = to_text(unpack(pack(v)))
    check("fp_str layout", got == want and yok, f"{float(v)!r}: {got!r} want {want!r}")
for i in range(150):
    v = rnd(-40, 40)
    got, _ = to_text(v)
    back = F(got.replace("E", "e")) if got not in ("0",) else F(0)
    rel = abs(back - v) / abs(v)
    check("fp_str reads back", rel <= F(6, 10 ** 9), f"{float(v)!r}: {got!r}")
    e = "E" in got
    check("fp_str E only outside .01 to 1E9", e == (abs(v) < F(1, 100) or abs(v) >= 10 ** 9 - F(1, 2)) or
          abs(abs(v) - F(1, 100)) < F(1, 10 ** 9) or abs(abs(v) - 10 ** 9) < 10, f"{float(v)!r}: {got!r}")


# text in
def from_text(s):
    BUS.m[T:T + len(s) + 1] = s.encode() + b"\0"
    run("lda", x=A)
    c = run("val", y=T)
    if c.cc & 1:
        return None, c.a
    run("sta", x=R)
    return unpack(bytes(BUS.m[R:R + 5])), c.y - T


for s in ["0", "1", "-1", "10", ".5", "0.5", "123.456", "-0.001", "1E3", "1.5e-3",
          "3.14159265358979", "12345678901234", "1.5E38", "1E-37", "+7", "65535",
          "000123", "0.000000001234", "99999999999", "1E+10", "4E-5x"]:
    got, n = from_text(s)
    body = s.rstrip("x")
    want = F(body.replace("E", "e"))
    # a power of ten beyond 1E13 is made of several exact ones, each
    # multiply rounding once: up to 4 units there, 2 otherwise
    big = "E" in body.upper() and abs(int(body.upper().split("E")[1])) > 13
    check("fp_val", got is not None and abs(got - want) <= (4 if big else 2) * ulp(want) and n == len(body),
          f"{s!r}: {got and float(got)!r} want {float(want)!r} n={n}")
got, n = from_text("x")
check("fp_val no digits", got is None, f"{got}")
for t in ["2E39", "1E999", "1E127", "123456789E40"]:
    got, n = from_text(t)
    check("fp_val too big: the overflow error", got is None and n == 1, f"{t}: {got} {n}")
for t in ["1E-542", "1E-128", "5E-60", "0.0000000001E-35"]:
    got, n = from_text(t)
    check("fp_val too small: 0", got == 0, f"{t}: {got}")
for i in range(100):
    v = rnd(-30, 30)
    s, _ = to_text(v)
    got, _ = from_text(s)
    check("fp_val(fp_str(x))", got is not None and abs(got - v) / abs(v) <= F(6, 10 ** 9),
          f"{float(v)!r} {s!r} {got and float(got)!r}")

for k in sorted(COUNT):
    print(f"  {k:<40} {COUNT[k]:>4} checks")
print("  cycles, average (CoCo 2: 0.89 MHz):")
for k in ["add", "sub", "mul", "div", "cmp", "fint", "toint", "int", "str", "val"]:
    if k in CYC:
        a = sum(CYC[k]) / len(CYC[k])
        print(f"    fp_{k:<6} {a:8.0f}  ({a / 894.886:.2f} ms)")
print(f"{len(IMG)} bytes.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:30]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
