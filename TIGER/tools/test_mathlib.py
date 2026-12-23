#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_mathlib.py - the Math Library (apps/mathlib.asm): every call through
the module's own entry in tools/sim6809.py, as the Kernal's gate makes it.

Checked on every call: the answer, the carry and the error's code; the
numbers unchanged after an error; and that nothing else moved: the
registers, the whole direct page (r0-r15, a0-a9), the stack. The answers
are checked against Python's fractions (within one unit of the last place)
and mpmath. All of it runs twice, on the 6809's engine and the 6309's
(H6309), which must give the same answers bit for bit on + - * / SQR.
ENGINE=6809 or 6309 runs one of them."""
import os
import random
import re
import subprocess
import sys
import tempfile
import zlib
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
TOP = os.path.join(HERE, "..")
sys.path.insert(0, HERE)
from sim6809 import CPU                                        # noqa: E402
from tbsim import pack, unpack, ulp                            # noqa: E402
import mpmath as mp                                            # noqa: E402

mp.mp.dps = 40


def equs(path):
    out = {}
    for line in open(path):
        m = re.match(r"(\w+)\s+equ\s+(\$?)([0-9A-Fa-f]+)\b", line)
        if m:
            out[m.group(1)] = int(m.group(3), 16 if m.group(2) else 10)
    return out


MA = equs(os.path.join(TOP, "include", "mathlib.inc"))
ERR = equs(os.path.join(TOP, "include", "geosconst.inc"))
TKIX = equs(os.path.join(TOP, "include", "memmap.inc"))["tkIx"]
OVF, DIV0, TEXT = ERR["MATH_OVF"], ERR["MATH_DIV0"], ERR["MATH_TEXT"]
PARAM, NONE = ERR["INV_PARAM"], ERR["NOT_AVAILABLE"]

if "ENGINE" not in os.environ:                  # both, and their check sums
    logs = []
    for e in ("6809", "6309"):
        p = subprocess.run([sys.executable, __file__], env=dict(os.environ, ENGINE=e),
                           capture_output=True, text=True)
        logs.append(p.stdout)
        print(p.stdout, end="")
        if p.returncode:
            print(p.stderr, end="")
            sys.exit("test_mathlib: FAILED on the %s's engine" % e)
    sums = [re.search(r"check sum (\w+)", t).group(1) for t in logs]
    if sums[0] != sums[1]:
        sys.exit("test_mathlib: FAILED: the engines' answers differ")
    print("test_mathlib: both engines, " + ", ".join(re.search(r"\d+ bytes, \d+ checks", t).group(0) for t in logs)
          + ". All passed.")
    sys.exit(0)
H6309 = os.environ["ENGINE"] == "6309"
mod = os.path.join(tempfile.mkdtemp(), "mathlib.raw")
subprocess.run([os.environ.get("LWASM", "lwasm")] + (["--6309", "-DH6309=1"] if H6309 else ["--6809"]) +
               ["--pragma=forwardrefmax", "-I", os.path.join(TOP, "include"), "-I", os.path.join(TOP, "build", "coco2"),
                "-I", os.path.join(TOP, "apps"), "-DTARGET=2", "--format=raw", "-o", mod,
                os.path.join(TOP, "apps", "mathlib.asm")], check=True)
IMG = open(mod, "rb").read()
ORG, DONE, STACK = 0x5300, 0xDEAD, 0x0F00       # (not a round address: PCR)
exports = IMG[9] << 8 | IMG[10]
ENTRY = ORG + (IMG[exports] << 8 | IMG[exports + 1])
A, B, T = 0x3000, 0x3010, 0x3040

FAIL, COUNT, CYC, LOW = [], {}, {}, [STACK]


class Bus:
    m = bytearray(65536)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


BUS = Bus()
M = BUS.m
M[ORG:ORG + len(IMG)] = IMG


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def call(name, n=None, d=0x1234, x=A, y=B, answers=""):
    """answers: the registers the call answers in (the rest must be kept)"""
    M[TKIX] = MA[name] if n is None else n
    M[0:256] = bytes(random.randrange(256) for _ in range(256))
    page = bytes(M[0:256])
    code = bytes(M[ORG:ORG + len(IMG)])
    c = CPU(BUS)
    c.dp, c.a, c.b, c.x, c.y, c.u, c.cc = 0, d >> 8, d & 255, x, y, 0x5A5A, random.randrange(2)
    c.s, c.h6309 = STACK - 2, H6309
    M[c.s], M[c.s + 1] = DONE >> 8, DONE & 255
    c.pc = ENTRY
    t = c.cycles
    while c.pc != DONE:
        c.step()
        LOW[0] = min(LOW[0], c.s)
        if c.cycles - t > 3000000:
            raise SystemExit(f"{name}: did not return")
    CYC.setdefault(name, []).append(c.cycles - t)
    failed = c.cc & 1
    kept = {"D": ((c.a << 8 | c.b), d), "X": (c.x, x), "Y": (c.y, y), "U": (c.u, 0x5A5A), "S": (c.s, STACK)}
    if failed:
        answers = "X"
    if "A" in answers:
        kept["D"] = (c.b, d & 255)
    bad = [k for k, (g, w) in kept.items() if k not in answers and g != w]
    check("registers kept", not bad, f"{name}: {bad}")
    check("direct page kept", bytes(M[0:256]) == page, name)
    check("the module unchanged", bytes(M[ORG:ORG + len(IMG)]) == code, name)
    return c, failed


def put(at, v):
    M[at:at + 5] = pack(v)


def num(name, v, w=None):
    """X's = f(X's, Y's): the answer, or the error's code"""
    put(A, v)
    M[B:B + 5] = b"\xEE" * 5 if w is None else pack(w)
    before = bytes(M[A:A + 5]), bytes(M[B:B + 5])
    c, bad = call(name)
    check("Y's number kept", bytes(M[B:B + 5]) == before[1], name)
    if bad:
        check("X's number kept on an error", bytes(M[A:A + 5]) == before[0], name)
        return None, c.x
    return unpack(bytes(M[A:A + 5])), 0


def near(name, args, want, got, units, extra=F(0)):
    if not isinstance(want, F):
        want = F(mp.nstr(want, 30))
    check(name, got[1] == 0 and abs(got[0] - want) <= units * ulp(want) + extra,
          f"{[float(a) for a in args]}: got {got}, want {float(want)}")


def rnd(e=12):
    v = F(random.randrange(1, 2 ** 32)) * F(2) ** random.randint(-32 - e, e)
    return unpack(pack(-v if random.random() < .5 else v))


mpf = lambda v: mp.mpf(v.numerator) / v.denominator            # noqa: E731
random.seed(int(os.environ.get("SEED", "1")))
crc = 0
BIG = F(2) ** 127
EDGE = [0x80000000, 0x80000001, 0x8000FFFF, 0x80010000, 0x80018000, 0xFFFFFFFF, 0xFFFFFFFE, 0xFFFF0000,
        0xFFFE0000, 0xFFFEFFFF, 0xFFFF8000, 0xFFFF7FFF, 0xC0000000, 0xBFFFFFFF, 0x7FFFFFFF * 2, 0x80007FFF]
for i in range(1500 + len(EDGE) ** 2):
    a, b = rnd(60 if i % 3 else 3), rnd(60 if i % 3 else 3)
    if i >= 1500:                               # every pair of the awkward mantissas
        a, b = (F(EDGE[k], 2 ** 32) for k in divmod(i - 1500, len(EDGE)))
    if i % 11 == 0:
        a = unpack(pack(-b * (1 + F(random.randint(-3, 3), 2 ** 31))))
    for name, f in (("MA_ADD", lambda: a + b), ("MA_SUB", lambda: a - b),
                    ("MA_MUL", lambda: a * b), ("MA_DIV", lambda: a / b)):
        g = num(name, a, b)
        crc = zlib.crc32(bytes(M[A:A + 5]) + bytes([g[1]]), crc)
        if abs(f()) < F(2) ** -120:
            continue
        if abs(f()) >= BIG:
            check("too big is an error", g == (None, OVF), f"{name} {float(a)} {float(b)}: {g}")
            continue
        near(name, (a, b), f(), g, 1, max(abs(a), abs(b)) / 2 ** 38 if name in ("MA_ADD", "MA_SUB") else F(0))
    if i % 4 == 0:
        put(A, a), put(B, b)
        c, bad = call("MA_CMP", answers="A")
        w = 0xFF if a < b else 1 if a > b else 0
        check("MA_CMP", not bad and c.a == w and bool(c.cc & 4) == (w == 0) and bool(c.cc & 8) == (w == 0xFF),
              f"{a} {b}: {c.a} {c.cc:02X}")
        near("MA_SQR", (abs(a),), mp.sqrt(mpf(abs(a))), num("MA_SQR", abs(a)), 2)
        crc = zlib.crc32(bytes(M[A:A + 5]), crc)
        g = num("MA_INT", a)
        check("MA_INT", g[0] == (a.numerator // a.denominator if abs(a) < 2 ** 31 else a), f"{a} {g}")

put(A, F(5)), put(B, F(5))
c, bad = call("MA_CMP", answers="A")
check("MA_CMP", not bad and c.a == 0 and c.cc & 4, "5 and 5")
put(A, F(7))
c, bad = call("MA_MUL", y=A)
check("X and Y the same number", not bad and unpack(bytes(M[A:A + 5])) == 49)
for name, a, b, e in (("MA_ADD", BIG * F(3, 4), BIG * F(3, 4), OVF), ("MA_MUL", BIG / 2, F(4), OVF),
                      ("MA_DIV", F(1), F(0), DIV0), ("MA_DIV", F(0), F(0), DIV0),
                      ("MA_DIV", BIG / 2, F(1, 4), OVF), ("MA_SQR", F(-1), None, PARAM),
                      ("MA_LOG", F(0), None, PARAM), ("MA_LOG", F(-2), None, PARAM),
                      ("MA_EXP", F(89), None, OVF), ("MA_POW", F(-2), F(1, 2), PARAM),
                      ("MA_POW", F(0), F(-1), DIV0), ("MA_POW", F(10), F(40), OVF)):
    check("errors", num(name, a, b) == (None, e), f"{name} {float(a)} {b}: want ${e:02X}")
check("too small is 0", num("MA_MUL", F(2) ** -100, F(2) ** -100) == (0, 0))

for i in range(60):
    x = abs(rnd(20))
    near("MA_LOG", (x,), mp.log(mpf(x)), num("MA_LOG", x), 4, F(1, 2 ** 33))
    x = unpack(pack(F(random.uniform(-80, 80))))
    near("MA_EXP", (x,), mp.exp(mpf(x)), num("MA_EXP", x), 4 + abs(x) / 8)
    x = unpack(pack(F(random.uniform(-20, 20))))
    for name, f in (("MA_SIN", mp.sin), ("MA_COS", mp.cos)):
        near(name, (x,), f(mpf(x)), num(name, x), 4, abs(x) / 2 ** 30 + F(1, 2 ** 34))
    near("MA_ATN", (x,), mp.atan(mpf(x)), num("MA_ATN", x), 4)
    x = unpack(pack(F(random.uniform(-1.5, 1.5))))
    t = mp.tan(mpf(x))
    near("MA_TAN", (x,), t, num("MA_TAN", x), 6, (1 + abs(F(mp.nstr(t, 20)))) ** 2 / 2 ** 31)
    x, y = unpack(pack(F(random.uniform(.1, 10)))), unpack(pack(F(random.uniform(-5, 5))))
    near("MA_POW", (x, y), mpf(x) ** mpf(y), num("MA_POW", x, y), 8 + 16 * abs(y) * abs(F(mp.nstr(mp.log(mpf(x)), 20))))
    n = random.randint(1, 8)                    # a polynomial, by Horner's rule
    co = [unpack(pack(F(random.randint(-99, 99), 8))) for _ in range(n)]
    x = F(random.randint(-16, 16), 8)
    put(A, x)
    M[T:T + 1 + 5 * n] = bytes([n]) + b"".join(pack(v) for v in co)
    c, bad = call("MA_POLY", y=T)
    want = sum(v * x ** (n - 1 - k) for k, v in enumerate(co))
    check("MA_POLY", not bad and abs(unpack(bytes(M[A:A + 5])) - want)
          <= max(sum(abs(v * x ** (n - 1 - k)) for k, v in enumerate(co)), F(1)) / 2 ** 29, f"{co} at {x}")
M[T] = 0
c, bad = call("MA_POLY", y=T)
check("errors", bad and c.x == PARAM, "MA_POLY of nothing")

for v in [0, 1, -1, 32767, -32768, 1000] + [random.randint(-32768, 32767) for _ in range(200)]:
    c, bad = call("MA_FROMW", d=v & 0xFFFF)
    check("MA_FROMW", not bad and unpack(bytes(M[A:A + 5])) == v, v)
    c, bad = call("MA_TOW", answers="D")
    check("MA_TOW", not bad and (c.a << 8 | c.b) == v & 0xFFFF, v)
for v, w in ((F(5, 2), 2), (F(-5, 2), -2), (F(32768), None), (F(-32769), None), (F(1, 3), 0)):
    put(A, v)
    c, bad = call("MA_TOW", answers="D")
    check("MA_TOW", (bad and c.x == OVF) if w is None else (not bad and (c.a << 8 | c.b) == w & 0xFFFF), v)

for i in range(200):
    v = rnd(40)
    put(A, v)
    M[T:T + 20] = b"\xEE" * 20
    c, bad = call("MA_TOTXT", y=T)
    s = bytes(M[T:T + 20])
    text = s[:s.index(0)].decode()
    check("MA_TOTXT", not bad and unpack(bytes(M[A:A + 5])) == v and set(s[16:]) == {0xEE}
          and abs(F(text.strip()) - v) <= abs(v) * F(6, 10 ** 9), f"{float(v)}: {text!r}")
    M[T:T + len(text) + 1] = text.encode() + b","
    c, bad = call("MA_FROMTXT", y=T, answers="Y")
    check("MA_FROMTXT", not bad and c.y == T + len(text)
          and abs(unpack(bytes(M[A:A + 5])) - v) <= abs(v) * F(7, 10 ** 9), text)
for text, e in (("ABC", TEXT), ("", TEXT), ("-", TEXT), ("1E99", OVF)):
    put(A, F(7))
    M[T:T + 8] = text.encode().ljust(8, b"\0")
    c, bad = call("MA_FROMTXT", y=T)
    check("errors", bad and c.x == e and unpack(bytes(M[A:A + 5])) == 7, f"FROMTXT {text!r}: {c.x}")

c, bad = call("MA_WHO", x=T, answers="A")
who = bytes(M[T:T + 16]).split(b"\0")[0].decode()
check("MA_WHO", not bad and (who, c.a) == (("6309", MA["MAE_6309"]) if H6309 else ("6809", 0)), who)
c, bad = call("MA_WHO", x=0, answers="A")
check("MA_WHO", not bad)
for name in ("MA_UMUL", "MA_SMUL", "MA_UDIV", "MA_SDIV", "MA_USQRT", "MA_SINCOS", "MA_ANGLE",
             "MA_DIST", "MA_SCALE", "MA_SUM", "MA_DOT", "MA_TURN"):
    c, bad = call(name)
    check("not there yet", bad and c.x == NONE, name)
for n in (27, 99, 255):
    c, bad = call("no call", n)
    check("not there yet", bad and c.x == NONE, n)

for k in sorted(COUNT):
    print(f"  {k:<28} {COUNT[k]:>6} checks")
print(f"  cycles, average, the {who} engine (0.89 MHz):")
for k, v in CYC.items():
    if k in MA and k != "MA_WHO" and len(v) > 2:
        print(f"    {k:<11} {sum(v) / len(v):8.0f}  ({sum(v) / len(v) / 894.886:5.2f} ms)")
print(f"  the most stack: {STACK - LOW[0]} bytes; + - * / SQR check sum {crc:08X}")
print(f"{len(IMG)} bytes, {sum(COUNT.values())} checks.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:25]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
