#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbexpr.py - TigerBASIC's expressions (apps/tbexpr.asm): written
cases (functions, strings, arrays, errors) and random number expressions
from a tree, printed with as few brackets as QuickBASIC's precedence
allows and worked out by a Python model of its rules."""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from tbsim import Sim, pack, unpack                            # noqa: E402

S = Sim(["tk_line", "ev_eval", "ev_tfree", "ar_elem", "sta"],
        ["tbfloat.asm", "tbmath.asm", "tbvar.asm", "tbtok.asm", "tbexpr.asm"])
M = S.m
RT, NAMES, NMEND, VARS, ARRS = 0x2000, 0x2100, 0x2500, 0x2500, 0x2700
TMPLO, NTMP, HEAPLO, HEAPHI = 0x2780, 32, 0x2800, 0x3C00
CONST, SRC, TOK, NUM = 0x3D00, 0x3E00, 0x3F00, 0x3E80
FAIL, COUNT = [], {}


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def w16(a, v):
    M[a], M[a + 1] = (v >> 8) & 0xFF, v & 0xFF


def r16(a):
    return M[a] << 8 | M[a + 1]


def reset():
    M[0x2000:0x4000] = bytes(0x2000)
    for off, v in [(0, HEAPHI), (2, HEAPHI), (4, HEAPLO), (6, HEAPLO), (8, TMPLO),
                   (10, TMPLO + 3 * NTMP), (12, NAMES), (14, NAMES), (16, NMEND),
                   (66, VARS), (68, ARRS), (70, TMPLO)]:
        w16(RT + off, v)
    M[RT + 77:RT + 81] = bytes([0x12, 0x34, 0x56, 0x78])


def tokens(text):
    raw = text.encode() + b"\0"
    M[SRC:SRC + len(raw)] = raw
    c = S.run("tk_line", x=SRC, y=TOK, u=RT)
    assert not c.cc & 1, (text, c.a)
    M[TOK + c.b] = 0
    return c.b


def name_index(name):
    tokens(name)
    return r16(TOK + 1) & 0x3FFF


def set_num(name, v):
    a = VARS + 5 * name_index(name)
    M[a:a + 5] = pack(v)


def set_int(name, v):
    w16(VARS + 5 * name_index(name), v & 0xFFFF)


CONST_TOP = [CONST]


def set_str(name, s):
    a = VARS + 5 * name_index(name)
    p = CONST_TOP[0]
    M[p:p + len(s)] = s.encode()
    CONST_TOP[0] += len(s)
    M[a] = len(s)
    w16(a + 1, p)


def evaluate(text):
    """-> ('n', value) / ('s', text) / ('e', code), and whether all was taken"""
    n = tokens(text)
    c = S.run("ev_eval", y=TOK, u=RT)
    if c.cc & 1:
        r = ("e", c.a)
    elif M[RT + 74] & 0x80:
        d = r16(RT + 75)
        r = ("s", bytes(M[r16(d + 1):r16(d + 1) + M[d]]).decode())
    else:
        S.run("sta", x=NUM)
        r = ("n", unpack(bytes(M[NUM:NUM + 5])))
    whole = c.cc & 1 or c.y == TOK + n
    S.run("ev_tfree", u=RT)
    check("the temporaries all let go after", r16(RT + 70) == TMPLO)
    return r, whole


def near(a, b, tol=1e-6):
    return abs(a - b) <= tol * max(1.0, abs(b))


reset()
set_num("x", 3.5)
set_int("n%", 7)
set_str("s$", "hello")
set_str("t$", " world")
CASES = [
    ("1+2*3", 7), ("(1+2)*3", 9), ("2^10", 1024), ("-2^2", -4), ("2^-1", 0.5),
    ("10-4-3", 3), ("100/10/5", 2), ("7\\2", 3), ("-7\\2", -3), ("7 MOD 3", 1),
    ("-7 MOD 3", -1), ("7.6\\2", 4), ("5 AND 3", 1), ("5 OR 3", 7), ("5 XOR 3", 6),
    ("NOT 0", -1), ("NOT 5", -6), ("1 EQV 1", -1), ("0 IMP 0", -1), ("1 IMP 0", -2),
    ("3<4", -1), ("3>4", 0), ("3<=3", -1), ("3>=4", 0), ("3<>4", -1), ("3=3", -1),
    ("NOT 1=2", -1), ("1<2 AND 2<3", -1), ("x*2", 7), ("n%+1", 8), ("x+n%", 10.5),
    ("ABS(-2)", 2), ("SGN(-3)", -1), ("SGN(0)", 0), ("INT(-2.5)", -3), ("FIX(-2.5)", -2),
    ("FIX(2.9)", 2), ("SQR(16)", 4), ("SIN(0)", 0), ("EXP(1)", math.e), ("LOG(EXP(2))", 2),
    ("ATN(1)*4", math.pi), ("COS(0)", 1), ("TAN(0)", 0), ("LEN(s$)", 5), ("LEN(\"\")", 0),
    ("ASC(\"A\")", 65), ("VAL(\" 12.5x\")", 12.5), ("VAL(\"abc\")", 0), ("VAL(\"-3E2\")", -300),
    ("INSTR(s$,\"l\")", 3), ("INSTR(4,s$,\"l\")", 4), ("INSTR(s$,\"z\")", 0),
    ("INSTR(\"abc\",\"\")", 1), ("INSTR(s$,\"llo\")", 3), ("INSTR(\"ab\",\"abc\")", 0),
    ("\"ab\" < \"b\"", -1), ("\"ab\" = \"ab\"", -1), ("s$ > t$", -1), ("\"a\" <> \"a\"", 0),
    ("LEN(s$ + t$)", 11), ("&HFF", 255), ("&HFFFF", -1),
]
for text, want in CASES:
    r, whole = evaluate(text)
    check("written number cases", r[0] == "n" and near(r[1], want) and whole, f"{text}: {r} want {want}")
SCASES = [
    ("s$", "hello"), ("s$ + t$", "hello world"), ("\"a\" + \"b\" + \"c\"", "abc"),
    ("LEFT$(\"hello\",2)", "he"), ("RIGHT$(\"hello\",3)", "llo"), ("RIGHT$(\"hi\",5)", "hi"),
    ("MID$(\"hello\",2,3)", "ell"), ("MID$(\"hello\",4)", "lo"), ("MID$(\"hello\",9)", ""),
    ("CHR$(66)", "B"), ("STR$(12)", " 12"), ("STR$(-3.5)", "-3.5"), ("STR$(0)", " 0"),
    ("UCASE$(\"aBc1\")", "ABC1"), ("LCASE$(\"aBc1\")", "abc1"), ("SPACE$(3)", "   "),
    ("LEFT$(s$ + t$, 7)", "hello w"), ("MID$(s$ + t$, 5, 3)", "o w"),
    ("UCASE$(LEFT$(t$,3))", " WO"), ("CHR$(ASC(\"a\")+1)", "b"),
]
for text, want in SCASES:
    r, whole = evaluate(text)
    check("written string cases", r == ("s", want) and whole, f"{text}: {r} want {want!r}")
ECASES = [
    ("1/0", 2), ("7\\0", 2), ("1 MOD 0", 2), ("(1+2", 3), ("1+", 3), ("40000 AND 1", 1),
    ("s$ + 1", 9), ("1 + s$", 9), ("LEFT$(\"a\",-1)", 4), ("MID$(\"a\",0)", 4),
    ("ASC(\"\")", 4), ("SQR(-1)", 4), ("LEN(3)", 9), ("SIN(\"a\")", 9), ("s$ * 2", 9),
    ("1E38*10", 1),
]
for text, want in ECASES:
    r, whole = evaluate(text)
    check("errors", r == ("e", want), f"{text}: {r} want {want}")
r, _ = evaluate(" + ".join(['"a"'] * 40))
check("forty strings joined (the temporaries reused)", r == ("s", "a" * 40), f"{r}")
r, _ = evaluate('"a"+(' * 33 + '"a"' + ")" * 33)
check("errors: too many strings waiting at once", r == ("e", 10), f"{r}")
r, _ = evaluate(" + ".join(['"ab"'] * 20))
check("twenty strings joined", r == ("s", "ab" * 20), f"{r}")
ok = True
for _ in range(50):
    v, _ = evaluate("RND")
    ok &= v[0] == "n" and 0 <= v[1] < 1
check("RND from 0 to below 1", ok)
r2, _ = evaluate("RND(1)")
check("RND(1)", r2[0] == "n" and 0 <= r2[1] < 1)

# arrays: made on first use, an element written through ar_elem
r, _ = evaluate("a(3) + 1")
check("an array made on first use (0-10): its element 0", r == ("n", 1), f"{r}")
ai = name_index("a")
c = S.run("ar_elem", x=ARRS + 2 * ai, a=0, b=1, y=0x3B00, u=RT)  # (subscript at $3B00)
M[0x3B00:0x3B02] = bytes([0, 4])
c = S.run("ar_elem", x=ARRS + 2 * ai, a=0, b=1, y=0x3B00, u=RT)
M[c.x:c.x + 5] = pack(2.25)
for text, want in [("a(4)", 2.25), ("a(2+2)*2", 4.5), ("a(n%-3)", 2.25), ("a(a(0))", 0)]:
    r, _ = evaluate(text)
    check("array elements, subscripts worked out", r[0] == "n" and near(r[1], want), f"{text}: {r}")
r, _ = evaluate("b(2,3) + b(10,10)")
check("a 2-dimension array", r == ("n", 0), f"{r}")
r, _ = evaluate("b(11,0)")
check("a subscript out of range", r == ("e", 6), f"{r}")

# random number expressions
PREC = {"IMP": 1, "EQV": 2, "XOR": 3, "OR": 4, "AND": 5, "=": 7, "<>": 7, "<": 7, ">": 7,
        "<=": 7, ">=": 7, "+": 8, "-": 8, "MOD": 9, "\\": 10, "*": 11, "/": 11, "^": 13}


class Skip(Exception):
    pass


def cint(v):
    f = v - math.trunc(v)
    if abs(abs(f) - 0.5) < 1e-6:
        raise Skip
    r = math.trunc(v + (0.5 if v >= 0 else -0.5))
    if not -32768 <= r <= 32767:
        raise ArithmeticError(1)
    return r


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def value(t):
    k = t[0]
    if k == "num":
        return t[1]
    if k == "neg":
        return -value(t[1])
    if k == "not":
        return s16(~cint(value(t[1])))
    op, a, b = t[1], value(t[2]), value(t[3])
    if op == "+":
        return a + b
    if op == "-":
        return a - b
    if op == "*":
        return a * b
    if op == "/":
        if b == 0:
            raise ArithmeticError(2)
        return a / b
    if op == "^":
        return a ** b
    if op in ("=", "<>", "<", ">", "<=", ">="):
        if a != b and near(a, b, 1e-6):
            raise Skip
        return -1 if {"=": a == b, "<>": a != b, "<": a < b, ">": a > b,
                      "<=": a <= b, ">=": a >= b}[op] else 0
    x, y = cint(a), cint(b)
    if op in ("\\", "MOD"):
        if y == 0:
            raise ArithmeticError(2)
        q = abs(x) // abs(y) * (1 if (x < 0) == (y < 0) else -1)
        return q if op == "\\" else x - q * y
    return s16({"AND": x & y, "OR": x | y, "XOR": x ^ y, "EQV": ~(x ^ y), "IMP": ~x | y}[op])


def prec(t):
    return {"num": 14, "neg": 12, "not": 6}.get(t[0]) or PREC[t[1]]


def text(t):
    k = t[0]
    if k == "num":
        return t[2]
    if k in ("neg", "not"):
        inner = text(t[1])
        need = 12 if k == "neg" else 7
        if prec(t[1]) < need or t[1][0] in ("neg", "not"):
            inner = "(" + inner + ")"
        return ("-" if k == "neg" else "NOT ") + inner
    p = PREC[t[1]]
    a, b = text(t[2]), text(t[3])
    if prec(t[2]) < p or t[2][0] == "not":
        a = "(" + a + ")"
    if prec(t[3]) <= p or t[3][0] in ("not", "neg"):
        b = "(" + b + ")"
    sp = " " if t[1].isalpha() else random.choice(["", " "])
    return a + sp + t[1] + sp + b


VALUES = [(3.5, "x"), (7, "n%")]


def tree(d):
    if d == 0 or random.random() < 0.3:
        r = random.random()
        if r < 0.15:
            v, s = random.choice(VALUES)
            return ("num", v, s)
        if r < 0.65:
            v = random.randint(0, 99)
            return ("num", v, str(v))
        v = random.choice([0.5, 2.25, 1.75, 0.125, 10.75, 3.25])
        return ("num", v, str(v))
    r = random.random()
    if r < 0.08:
        return ("neg", tree(d - 1))
    if r < 0.12:
        return ("not", tree(d - 1))
    op = random.choice(list(PREC))
    if op == "^":
        return ("bin", op, ("num", random.choice([2, 3, 1.5]), None) and
                ("num", 2, "2"), ("num", random.randint(0, 5), None))
    return ("bin", op, tree(d - 1), tree(d - 1))


def fix(t):
    if t[0] == "bin" and t[1] == "^":
        b = t[3][1]
        return ("bin", "^", ("num", 2, "2"), ("num", b, str(b)))
    if t[0] == "bin":
        return ("bin", t[1], fix(t[2]), fix(t[3]))
    if t[0] in ("neg", "not"):
        return (t[0], fix(t[1]))
    return t


random.seed(int(os.environ.get("SEED", "1")))
done = 0
while done < 400:
    t = fix(tree(4))
    s = text(t)
    try:
        want = ("n", value(t))
        if abs(want[1]) > 1e30:
            continue
    except Skip:
        continue
    except ArithmeticError as e:
        want = ("e", e.args[0])
    except OverflowError:
        continue
    if len(s) > 120:
        continue
    r, whole = evaluate(s)
    ok = r[0] == want[0] and (near(r[1], want[1], 1e-5) if r[0] == "n" else r == want)
    check("random number expressions", ok and whole, f"{s}: {r} want {want}")
    done += 1

for k in sorted(COUNT):
    print(f"  {k:<58} {COUNT[k]:>4}")
cs = S.cycles.get("ev_eval", [0])
print(f"    ev_eval {sum(cs) / len(cs):8.0f} cycles on average (largest {max(cs)})")
print(f"{len(S.img)} bytes with the number, maths, string and line code.",
      "FAILED:" if FAIL else "All passed.")
for f in FAIL[:30]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
