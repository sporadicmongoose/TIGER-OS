#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbtok.py - TigerBASIC's tokenizer and lister (apps/tbtok.asm)
against a Python model: written examples with the listing expected, then
random lines; every line's tokens and listing compared with the model's,
and a listing typed in again must list the same."""
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from tbsim import Sim, unpack                                  # noqa: E402
from mktbtok import table                                      # noqa: E402

S = Sim(["tk_line", "tl_list", "lda", "str"], ["tbfloat.asm", "tbvar.asm", "tbtok.asm"])
M = S.m
RT, NAMES, NAMEEND, SRC, OUT, LST, NUM = 0x2000, 0x2100, 0x2500, 0x3000, 0x3200, 0x3400, 0x3800
KW = {name: tok for name, tok, _ in table()}
KWNAME = {tok: name for name, tok, _ in table()}
FN = {tok for _, tok, c in table() if c == "F"}
T_PRINT, T_REM, T_DATA = KW["PRINT"], KW["REM"], KW["DATA"]
FAIL, COUNT = [], {}


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def w16(a, v):
    M[a], M[a + 1] = (v >> 8) & 0xFF, v & 0xFF


def reset():
    M[0x2000:0x4000] = bytes(0x2000)
    w16(RT + 12, NAMES)
    w16(RT + 14, NAMES)
    w16(RT + 16, NAMEEND)


class Model:
    def __init__(self):
        self.names = []                          # (text as first typed, type)

    def name(self, text, typ):
        for i, (t, ty) in enumerate(self.names):
            if ty == typ and t.upper() == text.upper():
                return i
        if sum(len(t) + 1 for t, _ in self.names) + len(text) + 1 > NAMEEND - NAMES:
            raise ValueError(5)
        self.names.append((text, typ))
        return len(self.names) - 1

    def tokens(self, s):
        out, i = [], 0
        isw = lambda c: c.isalnum() or c in "._"
        while i < len(s):
            c = s[i]
            if c == " ":
                i += 1
            elif c.isalpha():
                j = i
                while j < len(s) and isw(s[j]) and s[j].isascii():
                    j += 1
                if j - i > 40:
                    raise ValueError(8)
                w = s[i:j]
                if j < len(s) and s[j] == "$" and (w.upper() + "$") in KW:
                    out.append(KW[w.upper() + "$"])
                    i = j + 1
                    tok = out[-1]
                elif w.upper() in KW:
                    out.append(KW[w.upper()])
                    i = j
                    tok = out[-1]
                else:
                    typ = 0
                    if j < len(s) and s[j] in "$%!":
                        typ = {"$": 2, "%": 1, "!": 0}[s[j]]
                        j += 1
                    n = self.name(w, typ) | typ << 14
                    out += [4, n >> 8, n & 0xFF]
                    i = j
                    tok = None
                if tok in (T_REM, T_DATA):
                    while i < len(s) and s[i] == " ":
                        i += 1
                    r = s[i:].encode()
                    out += [5, len(r)] + list(r)
                    i = len(s)
            elif c.isdigit() or (c == "." and i + 1 < len(s) and s[i + 1].isdigit()):
                m = re.match(r"\d*\.?\d*(?:[Ee][+-]?\d+)?", s[i:])
                txt = m.group(0)
                i += len(txt)
                if i < len(s) and s[i] == "!":
                    i += 1
                v = float(txt)
                if v >= 1.70141183e38:
                    raise ValueError(1)
                if v < 2.938735877e-39:
                    v = 0.0
                if v == int(v) and v <= 32767:
                    out += [2, int(v) >> 8, int(v) & 0xFF]
                else:
                    out += [1, ("F", v)]
            elif c == '"':
                j = s.find('"', i + 1)
                j = len(s) if j < 0 else j
                r = s[i + 1:j].encode()
                out += [3, len(r)] + list(r)
                i = j + 1
            elif c == "'":
                r = s[i + 1:].encode()
                out += [6, len(r)] + list(r)
                i = len(s)
            elif c == "&" and i + 1 < len(s) and s[i + 1] in "Hh":
                j = i + 2
                while j < len(s) and s[j] in "0123456789abcdefABCDEF":
                    j += 1
                v = int(s[i + 2:j] or "0", 16)
                if v > 0xFFFF:
                    raise ValueError(1)
                out += [7, v >> 8, v & 0xFF]
                i = j
            elif c == "?":
                out.append(T_PRINT)
                i += 1
            elif 0x21 <= ord(c) <= 0x7E:
                out.append(ord(c))
                i += 1
            else:
                raise ValueError(3)
        n = sum(5 if isinstance(t, tuple) else 1 for t in out)
        if n > 250:
            raise ValueError(8)
        return out

    def listing(self, toks):
        """toks: the CPU's bytes (floats read with the CPU's fp_str)"""
        o, k, pend, lastop, i = [], 0, False, "", 0
        WORD, STMT, OP, OPEN, CLOSE, PUN = 1, 2, 3, 4, 5, 6

        def wsp(kind):
            nonlocal k, pend
            if pend or k in (WORD, STMT, CLOSE):
                o.append(" ")
            pend, k = False, kind
        while i < len(toks):
            t = toks[i]
            i += 1
            if t >= 0x80:
                wsp(WORD if t in FN else STMT)
                o.append(KWNAME[t])
            elif t == 1:
                wsp(WORD)
                o.append(float_text(bytes(toks[i:i + 5])))
                i += 5
            elif t in (2, 7):
                wsp(WORD)
                v = toks[i] << 8 | toks[i + 1]
                o.append(str(v) if t == 2 else "&H%X" % v)
                i += 2
            elif t == 3:
                wsp(WORD)
                n = toks[i]
                o.append('"' + bytes(toks[i + 1:i + 1 + n]).decode() + '"')
                i += 1 + n
            elif t == 4:
                wsp(WORD)
                nm, ty = self.names[(toks[i] & 0x3F) << 8 | toks[i + 1]]
                o.append(nm + ["", "%", "$"][ty])
                i += 2
            elif t in (5, 6):
                n = toks[i]
                txt = bytes(toks[i + 1:i + 1 + n]).decode()
                if t == 5:
                    o.append(" " + txt if n else "")
                else:
                    o.append((" " if k else "") + "'" + txt)
                i += 1 + n
                k, pend = PUN, False
            else:
                c = chr(t)
                if c == "(":
                    if k == STMT or pend:
                        o.append(" ")
                    o.append(c)
                    pend, k = False, OPEN
                elif c == ")":
                    o.append(c)
                    pend, k = False, CLOSE
                elif c in ",;:":
                    o.append(c)
                    pend, k = True, PUN
                elif c in "+-*/^\\=<>":
                    if k == OP and ((lastop in "<>" and lastop and c in "=><") or
                                    (lastop == "=" and c in "<>")):
                        o.append(c)
                        lastop = ""
                    elif k in (WORD, CLOSE):
                        o.append(" " + c)
                        pend, k, lastop = True, OP, c
                    else:
                        if k == STMT or pend:
                            o.append(" ")
                        o.append(c)
                        pend, k, lastop = False, OP, ""
                else:
                    if pend or k in (WORD, STMT, CLOSE):
                        o.append(" ")
                    o.append(c)
                    pend, k = False, PUN
        return "".join(o)


def float_text(b5):
    M[NUM:NUM + 5] = b5
    S.run("lda", x=NUM)
    S.run("str", y=NUM + 8)
    e = M.index(0, NUM + 8)
    return bytes(M[NUM + 8:e]).decode()


def cpu_tok(s):
    raw = s.encode() + b"\0"
    M[SRC:SRC + len(raw)] = raw
    c = S.run("tk_line", x=SRC, y=OUT, u=RT)
    if c.cc & 1:
        return None, c.a
    return list(M[OUT:OUT + c.b]), None


def cpu_list(toks):
    M[OUT:OUT + len(toks)] = bytes(toks)
    c = S.run("tl_list", x=OUT, b=len(toks), y=LST, u=RT)
    return bytes(M[LST:c.y]).decode()


def same(model, got):
    """the model's tokens against the CPU's (a float by its value)"""
    i = j = 0
    while i < len(model):
        t = model[i]
        if isinstance(t, tuple):
            v = unpack(bytes(got[j:j + 5]))
            if abs(v - t[1]) > abs(t[1]) * 1e-8:
                return False
            i, j = i + 1, j + 5
        else:
            if j >= len(got) or got[j] != t:
                return False
            i, j = i + 1, j + 1
    return j == len(got)


def one(s, model, want=None, label="random lines"):
    try:
        mt = model.tokens(s)
        merr = None
    except ValueError as e:
        mt, merr = None, e.args[0]
    got, err = cpu_tok(s)
    if merr is not None or err is not None:
        check(f"{label}: errors", merr == err, f"{s!r}: model {merr}, CPU {err}")
        return
    check(f"{label}: tokens", same(mt, got), f"{s!r}: {got} want {mt}")
    lst = cpu_list(got)
    check(f"{label}: listing", lst == model.listing(got), f"{s!r}: {lst!r} want {model.listing(got)!r}")
    if want is not None:
        check("the written examples list as expected", lst == want, f"{s!r}: {lst!r} want {want!r}")
    got2, err2 = cpu_tok(lst)
    if err2 is None:
        model.tokens(lst)
        check("a listing typed again lists the same", cpu_list(got2) == lst, f"{lst!r} -> {cpu_list(got2)!r}")


reset()
m = Model()
EXAMPLES = [
    ("print a+1", "PRINT a + 1"),
    ("IF x<=10 THEN GOTO 100", "IF x <= 10 THEN GOTO 100"),
    ("a$=mid$(b$,2,3)", "a$ = MID$(b$, 2, 3)"),
    ("for i%=1 to 10 step -1", "FOR i% = 1 TO 10 STEP -1"),
    ('? "hi";x', 'PRINT "hi"; x'),
    ("x=-y*-2", "x = -y * -2"),
    ("rem  hello there", "REM hello there"),
    ("data 1, 2,abc", "DATA 1, 2,abc"),
    ("a=&hff: b=1.5", "a = &HFF: b = 1.5"),
    ("if a<>b then print sin(x) else end 'done", "IF a <> b THEN PRINT SIN(x) ELSE END 'done"),
    ("PRINT #1, a", "PRINT #1, a"),
    ("x = (a+b)*c", "x = (a + b) * c"),
    ("a=2.0", "a = 2"),
    ("Total.Sum = total.sum + 1", "Total.Sum = Total.Sum + 1"),
    ("left = 3", "left = 3"),
    ("x = rnd", "x = RND"),
    ("not a and b", "NOT a AND b"),
    ("if (a) then x=1", "IF (a) THEN x = 1"),
    ("a=b>=c", "a = b >= c"),
    ("x=1e10", "x = 1E+10"),
    ("x=.25", "x = .25"),
    ("x = 40000", "x = 40000"),
    ("' just a note", "' just a note"),
    ("sub draw(x, y%)", "SUB draw(x, y%)"),
    ("dim a(10), b$(3,4)", "DIM a(10), b$(3, 4)"),
    ("print len(a$) mod 3", "PRINT LEN(a$) MOD 3"),
    ("x=1e-542", "x = 0"),
    ("x=1e-40", "x = 0"), ("x=3e-39", "x = 3E-39"),
]
for s, want in EXAMPLES:
    one(s, m, want, "written examples")

# errors
for s, e in [("a = 1 ~ 2", None), ("x" * 41 + "=1", 8), ("a=&H10000", 1), ("x=1e999", 1), ("x=2e38", 1)]:
    got, err = cpu_tok(s)
    check("errors: a name too long, a number too big", err == e, f"{s!r}: {err}")
got, err = cpu_tok('print "' + "x" * 260 + '"')
check("a line too long", err == 8, f"{err}")

# random lines
random.seed(int(os.environ.get("SEED", "1")))
WORDS = ["a", "B", "count", "x1", "Total.Sum", "n_2", "s$", "i%", "Q!", "left", "for", "next",
         "print", "mid$(", "chr$(", "sin(", "and", "or", "not", "if", "then", "goto", "to"]
BITS = WORDS + ["+", "-", "*", "/", "^", "=", "<", ">", "<=", "<>", "(", ")", ",", ";", ":",
                "1", "42", "3.5", "1e-5", ".75", "32767", "32768", "&H1f", '"text"', '""',
                "#", "?", "  "]
for _ in range(400):
    parts = [random.choice(BITS) for _ in range(random.randint(1, 14))]
    if random.random() < 0.1:
        parts.append(random.choice([" rem ok", " 'note", " data 3, x"]))
    s = "".join(p if random.random() < 0.5 else " " + p for p in parts)
    reset()
    one(s, Model())

# a full names table
reset()
m2 = Model()
full = 0
for k in range(120):
    s = f"name{k:03d}abcdefghijklmnopqrstuvwxyz = {k}"
    got, err = cpu_tok(s)
    if err:
        full = k
        check("names: out of memory when the table is full", err == 5 and k > 20, f"{k} {err}")
        break
    m2.tokens(s)
check("names: the table filled", full > 0)

for k in sorted(COUNT):
    print(f"  {k:<52} {COUNT[k]:>4}")
for k in ("tk_line", "tl_list"):
    cs = S.cycles.get(k, [0])
    print(f"    {k:<10} {sum(cs) / len(cs):8.0f} cycles on average (largest {max(cs)})")
print(f"{len(S.img)} bytes with tbfloat and tbvar.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:30]:
    print("   ", f)
sys.exit(1 if FAIL else 0)
