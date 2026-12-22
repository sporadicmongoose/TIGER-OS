#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tbrun.py - TigerBASIC's program and statements (apps/tbrun.asm):
whole programs typed in, run in tools/sim6809.py and their output compared;
then random programs, built with the output a Python model of them gives."""
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tbsim                                                   # noqa: E402
from tbsim import Sim                                          # noqa: E402
from sim6809 import CPU                                        # noqa: E402

CALLS = ["pg_new", "pg_enter", "pg_ins", "pg_del", "pg_next", "rn_run", "rn_imm", "rn_cont",
         "rn_msg", "tl_list", "fp_fint"]
S = Sim(CALLS, [f"tb{n}.asm" for n in ("float", "math", "var", "tok", "expr", "run")])
M = S.m
RT, IBUF, LBUF, NAMES, PRG, WLO = 0x1000, 0x1100, 0x1200, 0x1300, 0x1800, 0x2800
WHI, SRC, TEXT = 0x3F00, 0x0A00, 0x0C00
HOOK = 0xE000           # an address a hook: the simulator does its work here
HOOKS = ["out", "inl", "cls", "loc", "pol", "key", "tim"]
OFFS = dict(out=85, inl=87, cls=89, loc=91, pol=93, key=81, tim=83)
FAIL, COUNT = [], {}
STACK = 0x0A00


def check(label, ok, info=""):
    COUNT[label] = COUNT.get(label, 0) + 1
    if not ok:
        FAIL.append(f"{label}: {info}")


def w16(a, v):
    M[a], M[a + 1] = (v >> 8) & 0xFF, v & 0xFF


def r16(a):
    return M[a] << 8 | M[a + 1]


class Stopped(Exception):
    pass


class Host:
    """the caller's side: the hooks, the output, the lines typed"""
    def __init__(self):
        self.out, self.typed, self.keys, self.slice, self.steps = "", [], "", 0, 0
        self.events = []

    def call(self, name, a=0, b=0, x=0, y=0, limit=4000000):
        cpu = CPU(S)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.cc = 0, a, b, x, y, RT, 0
        cpu.s = STACK - 2
        w16(cpu.s, tbsim.DONE)
        cpu.pc = S.entry[name]
        c0 = cpu.cycles
        for _ in range(limit):
            if cpu.pc == tbsim.DONE:
                self.cycles = cpu.cycles - c0
                assert cpu.u == RT and cpu.s == STACK, f"{name}: U or S changed"
                return cpu
            if HOOK <= cpu.pc < HOOK + len(HOOKS):
                self.hook(HOOKS[cpu.pc - HOOK], cpu)
                cpu.pc = r16(cpu.s)
                cpu.s += 2
                continue
            cpu.step()
        raise Stopped(f"{name} did not end: {self.out[-60:]!r}")

    def hook(self, h, cpu):
        cpu.cc &= ~1
        if h == "out":
            self.out += "\n" if cpu.a == 13 else chr(cpu.a)
            cpu.a = cpu.b = 0xEE                       # (it may change them)
        elif h == "inl":
            if not self.typed:
                cpu.a, cpu.cc = 19, cpu.cc | 1
                return
            raw = self.typed.pop(0).encode() + b"\0"
            assert len(raw) <= cpu.b + 1
            M[cpu.x:cpu.x + len(raw)] = raw
        elif h == "cls":
            self.events.append("cls")
        elif h == "loc":
            self.events.append((cpu.a, cpu.b))
        elif h == "key":
            cpu.a = ord(self.keys[0]) if self.keys else 0
            self.keys = self.keys[1:]
        elif h == "tim":
            M[0x20:0x27] = bytes([0x84, 0xA0, 0, 0, 0, 0, 0])          # 10
        elif h == "pol":
            self.steps += 1
            if self.slice and self.steps % self.slice == 0:
                cpu.a, cpu.cc = 0xFF, cpu.cc | 1


def new(prgx=0x2800, whi=WHI):
    M[0x0A00:0x4000] = bytes(0x3600)
    for off, v in [(12, NAMES), (16, PRG), (95, PRG), (99, prgx), (101, WLO), (103, whi),
                   (105, IBUF), (107, LBUF)]:
        w16(RT + off, v)
    for i, h in enumerate(HOOKS):
        w16(RT + OFFS[h], HOOK + i)
    M[RT + 77:RT + 81] = b"\x12\x34\x56\x78"
    h = Host()
    c = h.call("pg_new")
    assert not c.cc & 1
    return h


def enter(h, line):
    raw = line.encode() + b"\0"
    M[SRC:SRC + len(raw)] = raw
    c = h.call("pg_enter", x=SRC)
    if c.cc & 1:
        return ("error", c.a)
    return ("direct" if c.a else "stored", None)


def end():
    return r16(RT + 97)


def program(h, text):
    for line in text.strip("\n").split("\n"):
        r, e = enter(h, line)
        assert r != "error", (line, e)
        if r == "direct":
            c = h.call("pg_ins", x=end())
            assert not c.cc & 1, line


def listing(h):
    out, a = [], PRG
    while M[a]:
        c = h.call("tl_list", x=a + 1, b=M[a] - 1, y=TEXT)
        out.append(bytes(M[TEXT:c.y]).decode())
        a += M[a] + 1
    check("the program's end is where it should be", a == end(), f"{a:x} {end():x}")
    return out


def line_no():
    a, n, cl = PRG, 1, r16(RT + 109)
    while a != cl and M[a]:
        a += M[a] + 1
        n += 1
    return n


def result(h, c):
    return (h.out, None) if not c.cc & 1 else (h.out, (c.a, line_no()))


def run(text, typed=(), keys="", whi=WHI):
    h = new(whi=whi)
    h.typed, h.keys = list(typed), keys
    program(h, text)
    try:
        c = h.call("rn_run")
    except Stopped as e:
        return (str(e), None), h
    return result(h, c), h


def case(label, text, want, err=None, **kw):
    (out, e), h = run(text, **kw)
    check(label, out == want and e == err, f"{text!r}: {out!r} {e} want {want!r} {err}")
    return h


L = "printing"
case(L, 'PRINT "hi"', "hi\n")
case(L, 'PRINT 5; -3; "x"; 2.5', " 5 -3 x 2.5 \n")
case(L, 'PRINT "a";\nPRINT "b"', "ab\n")
case(L, 'PRINT "a",\nPRINT "b"', "a             b\n")
case(L, 'PRINT 1,2', " 1             2 \n")
case(L, 'PRINT\nPRINT "z"', "\nz\n")
case(L, 'PRINT TAB(5); "x"; TAB(3); "y"', "    x\n  y\n")
case(L, 'PRINT TAB(0); "x"; SPC(3); "y"', "x   y\n")
case(L, 'PRINT "a" "b": PRINT "c"', "ab\nc\n")
case(L, "? 1 ' a remark", " 1 \n")
case(L, 'PRINT STRING$(3,"ab"); STRING$(2,65); STRING$(0,"x"); "."', "aaaAA.\n")
case(L, 'PRINT "123456789012345", "x"', "123456789012345             x\n")
L = "names given values"
case(L, 'a=5\nLET b%=7.6\nc$="x"\nPRINT a;b%;c$', " 5  8 x\n")
case(L, 'a$="ab"\na$=a$+a$\nb$=a$\na$="z"\nPRINT a$;b$', "zabab\n")
case(L, 'x(3)=9\nx(2)=x(3)+1\nPRINT x(2);x(3);x(4)', " 10  9  0 \n")
case(L, 'n$(1)="q"\nn$(2)=n$(1)+"r"\nPRINT n$(2)', "qr\n")
case(L, 'CONST a=1, b$="k"\nPRINT a;b$', " 1 k\n")
case(L, 'DIM a(20), b$(3,2), c%(5), d\na(20)=1: b$(3,2)="s": c%(5)=4\nPRINT a(20);b$(3,2);c%(5)', " 1 s 4 \n")
case(L, 'a=1: b=2: SWAP a,b: PRINT a;b', " 2  1 \n")
case(L, 'a%=1: b%=2: SWAP a%,b%: PRINT a%;b%', " 2  1 \n")
case(L, 'a$="one": b$="three": SWAP a$,b$: PRINT a$;b$\na$=a$+"!": b$=b$+"?": PRINT a$;b$', "threeone\nthree!one?\n")
case(L, 'a$="x": SWAP a$,q$: PRINT a$;"/";q$', "/x\n")
L = "jumps"
case(L, '10 PRINT 1\n20 GOTO 40\n30 PRINT 3\n40 PRINT 4', " 1 \n 4 \n")
case(L, 'GOTO fin\nPRINT "no"\nfin: PRINT "yes"', "yes\n")
case(L, 'GOTO @fin\nPRINT "no"\n@fin PRINT "yes"', "yes\n")
case(L, '10 @a: PRINT "in": IF n=1 THEN END\nn=1\nGOTO @a', "in\nin\n")
case(L, 'GOSUB s: PRINT "back"\nEND\ns: PRINT "sub"\nRETURN', "sub\nback\n")
case(L, 'FOR i=1 TO 3: GOSUB s: NEXT\nEND\ns: FOR j=1 TO 5: IF j=2 THEN RETURN\nPRINT i;j\nNEXT',
     " 1  1 \n 2  1 \n 3  1 \n")
case(L, 'FOR i=0 TO 4\nON i GOSUB a, b, @c\nNEXT\nEND\na: PRINT "a": RETURN\nb: PRINT "b": RETURN\n@c PRINT "c": RETURN',
     "a\nb\nc\n")
case(L, 'ON 2 GOTO 10,20\n10 PRINT 1\n20 PRINT 2', " 2 \n")
case(L, 'ON 3 GOTO 10,20: PRINT "none"\n10 PRINT 1\n20 PRINT 2', "none\n 1 \n 2 \n")
L = "IF"
case(L, 'IF 1 THEN PRINT "y" ELSE PRINT "n"', "y\n")
case(L, 'IF 0 THEN PRINT "y" ELSE PRINT "n"\nPRINT "z"', "n\nz\n")
case(L, 'IF 0 THEN PRINT "y": PRINT "y2"\nPRINT "z"', "z\n")
case(L, 'IF 1 THEN IF 0 THEN PRINT "a" ELSE PRINT "b"\nIF 0 THEN IF 1 THEN PRINT "c" ELSE PRINT "d"\nPRINT "."', "b\n.\n")
case(L, 'IF 0 THEN IF 1 THEN PRINT 1 ELSE PRINT 2 ELSE PRINT 3', " 3 \n")
case(L, 'IF 1 THEN 20 ELSE 30\n20 PRINT 2: END\n30 PRINT 3', " 2 \n")
case(L, 'IF 0 THEN 20 ELSE 30\n20 PRINT 2: END\n30 PRINT 3', " 3 \n")
case(L, 'IF 1 GOTO 30\n20 PRINT 2: END\n30 PRINT 3', " 3 \n")
B = 'FOR i=1 TO 4\nIF i=1 THEN\nPRINT "one"\nELSEIF i=2 THEN\'two\nPRINT "two"\nELSEIF i=3 THEN\nIF 1 THEN\nPRINT "three"\nELSE\nPRINT "bad"\nEND IF\nELSE\nPRINT "more"\nEND IF\nNEXT'
case(L, B, "one\ntwo\nthree\nmore\n")
case(L, 'IF 0 THEN\nIF 1 THEN PRINT "a" ELSE PRINT "b"\nIF 1 THEN\nELSE\nEND IF\nELSE\nPRINT "ok"\nEND IF', "ok\n")
case(L, 'IF 1 THEN\nIF 0 THEN PRINT 1: ELSE PRINT 2\nELSE\nPRINT 3\nEND IF: PRINT 4', " 2 \n 4 \n")
L = "FOR"
case(L, 'FOR i=1 TO 3: PRINT i;: NEXT i', " 1  2  3 ")
case(L, 'FOR i=3 TO 1 STEP -1: PRINT i;: NEXT', " 3  2  1 ")
case(L, 'FOR i=5 TO 1: PRINT "no": NEXT: PRINT i', " 5 \n")
case(L, 'FOR i%=1 TO 2: FOR j=1 TO 2: PRINT i%*10+j;: NEXT j,i%\nPRINT "."', " 11  12  21  22 .\n")
case(L, 'FOR i=1 TO 2: FOR j=5 TO 1: PRINT "no": NEXT j,i\nPRINT i', " 3 \n")
case(L, 'FOR x=0 TO 1 STEP .25: PRINT x;: NEXT', " 0  .25  .5  .75  1 ")
case(L, 'FOR i=1 TO 9: IF i=3 THEN EXIT FOR\nPRINT i;\nNEXT\nPRINT "out";i', " 1  2 out 3 \n")
case(L, 'FOR i=1 TO 2\nFOR j=1 TO 9\nIF j=2 THEN EXIT FOR\nPRINT i;j\nNEXT j,i\nPRINT "."', " 1  1 \n 2  1 \n.\n")
case(L, '10 FOR i=1 TO 3\n20 k=k+1: IF k<200 THEN 10\n30 PRINT k;i', " 200  1 \n")
case(L, 'FOR i=1 TO 2: FOR j=1 TO 5: NEXT i: PRINT i;j', " 3  1 \n")
L = "loops"
case(L, 'WHILE a<3: a=a+1: PRINT a;: WEND: PRINT "."', " 1  2  3 .\n")
case(L, 'WHILE 0\nWHILE 1\nWEND\nDO\nLOOP\nREPEAT\nUNTIL 1\nWEND\nPRINT "z"', "z\n")
case(L, 'WHILE a<2\na=a+1\nLOOP\nPRINT a', " 2 \n")
case(L, 'DO\na=a+1\nIF a=4 THEN EXIT DO\nLOOP\nPRINT a', " 4 \n")
case(L, 'DO WHILE a<2: a=a+1: LOOP: PRINT a', " 2 \n")
case(L, 'DO UNTIL a=2: a=a+1: LOOP: PRINT a', " 2 \n")
case(L, 'DO: a=a+1: LOOP WHILE a<2: PRINT a', " 2 \n")
case(L, 'DO: a=a+1: LOOP UNTIL a>5: PRINT a', " 6 \n")
case(L, 'REPEAT: a=a+1: UNTIL a=3: PRINT a', " 3 \n")
case(L, 'DO\nDO\nb=b+1\nEXIT DO\nLOOP UNTIL 0\na=a+1\nLOOP UNTIL a=2\nPRINT a;b', " 2  2 \n")
case(L, 'WHILE 1: a=a+1: IF a>2 THEN EXIT WHILE\nWEND\nPRINT a', " 3 \n")
case(L, '10 DO\n20 k=k+1: IF k<200 THEN 10\n30 PRINT k', " 200 \n")
L = "SELECT"
SEL = 'FOR i=1 TO 9\nSELECT CASE i\nCASE 1: PRINT "a";\nCASE 2,3\nPRINT "b";\nCASE 4 TO 5, 7\nSELECT CASE i\nCASE 4: PRINT "4";\nCASE ELSE\nPRINT "c";\nEND SELECT\nCASE IS > 8\nPRINT "d";\nCASE ELSE\nPRINT "e";\nEND SELECT\nNEXT'
case(L, SEL, "abb4ceced")
case(L, 'a$="dog"\nSELECT CASE a$+"s"\nCASE "cat","cow": PRINT 1\nCASE "dog" TO "dogz": PRINT 2\nEND SELECT', " 2 \n")
case(L, 'SELECT CASE 5\nCASE 1\nPRINT 1\nEND SELECT\nPRINT "n"', "n\n")
case(L, 'a$="x"\nSELECT CASE a$\nCASE a$: PRINT a$\nEND SELECT: PRINT a$', "x\nx\n")
L = "DATA"
case(L, 'READ a,b$,c$\nPRINT a;b$;c$\nDATA 5, two words , "q, r"', " 5 two wordsq, r\n")
case(L, 'DATA 1,2\nFOR i=1 TO 3: READ a: PRINT a;: NEXT\nDATA 3', " 1  2  3 ")
case(L, 'READ a: RESTORE: READ b: RESTORE d2: READ c: PRINT a;b;c\nDATA 1\nd2: DATA 7', " 1  1  7 \n")
case(L, 'READ a%,b$\nPRINT a%;b$;"."\nDATA ,', " 0 .\n")
L = "INPUT"
case(L, 'INPUT a: PRINT a*2', "?  10 \n", typed=["5"])
case(L, 'INPUT "how many"; a, b$: PRINT a;b$', "how many?  4 x y\n", typed=["4, x y "])
case(L, 'INPUT "n:", a: PRINT a', "n: 4 \n", typed=["4"])
case(L, 'INPUT a: PRINT a', "? Type it again\n?  7 \n", typed=["seven", "7"])
case(L, 'INPUT a,b: PRINT a;b', "? Type it again\n? Type it again\n?  1  2 \n", typed=["1", "1,2,3", "1,2"])
case(L, 'LINE INPUT "> "; a$: PRINT a$', '>  a, "b" \n', typed=[' a, "b" '])
case(L, 'INPUT a(2): PRINT a(2)', "?  7 \n", typed=["7"])
L = "the rest"
case(L, 'PRINT "a": END: PRINT "b"', "a\n")
case(L, 'RANDOMIZE 5: a=RND: RANDOMIZE 5: b=RND: PRINT a=b', "-1 \n")
case(L, 'RANDOMIZE: PRINT TIMER', " 10 \n")
case(L, 'REM nothing: PRINT 1\nPRINT 2', " 2 \n")
case(L, 'a$=INKEY$: b$=INKEY$: PRINT a$;LEN(b$)', "k 0 \n", keys="k")
h = case(L, 'CLS: LOCATE 3,5: PRINT "x"', "x\n")
check(L, h.events == ["cls", (3, 5)], h.events)
L = "errors, and the line they are in"
for text, code, n in [
        ("PRINT 1/0", 2, 1), ("a=1\nPRINT )", 3, 2), ("GOTO 50", 11, 1), ("GOSUB x", 11, 1),
        ("NEXT", 12, 1), ("NEXT i", 12, 1), ("RETURN", 13, 1), ("READ a", 14, 1), ("LOOP", 15, 1),
        ("WEND", 15, 1), ("UNTIL 1", 15, 1), ("EXIT DO", 15, 1), ("EXIT FOR", 12, 1),
        ("WHILE 0", 16, 1), ("IF 0 THEN\nELSEIF 0 THEN", 16, 2), ("FOR i=2 TO 1", 16, 1),
        ("x: GOSUB x", 17, 1), ("SUB a", 18, 1), ('a="x"', 9, 1), ("a$=5", 9, 1),
        ("DIM a(5)\nDIM a(5)", 7, 2), ("a(11)=1", 6, 1), ("READ a\nDATA x", 3, 1), ("AND 1", 3, 1),
        ("SWAP a,a$", 9, 1), ("PRINT 1 2)", 3, 1), ("DIM a(1,1,1,1,1,1,1,1,1)", 3, 1),
        ("FOR a$=1 TO 2", 9, 1), ("ABS(1)", 3, 1), ("STOP", 19, 1), ("a%=40000", 1, 1),
        ("LOCATE 0,1", 4, 1), ("DIM a(5000)", 5, 1), ("DO: DO: EXIT FOR", 12, 1), ("5", 3, 1)]:
    (out, e), _ = run(text if text != "5" else "a: 5")
    check(L, e == (code, n), f"{text!r}: {e} want {(code, n)} ({out!r})")

L = "lines typed in"
h = new()
for t in ["20 PRINT 2", "10 PRINT 1", "30 PRINT 3", "20 print 22", "25 a=5", "25"]:
    check(L, enter(h, t)[0] == "stored", t)
check(L, listing(h) == ["10 PRINT 1", "20 PRINT 22", "30 PRINT 3"], listing(h))
check(L, enter(h, "99") == ("stored", None) and len(listing(h)) == 3)
check(L, enter(h, "PRINT a")[0] == "direct")
check(L, enter(h, "10 a=" + "1+" * 130)[0] == "error" and listing(h)[0] == "10 PRINT 1")
h = new(prgx=PRG + 40)
enter(h, '10 PRINT "0123456789"')
r = enter(h, '10 PRINT "' + "x" * 30 + '"')
check(L, r == ("error", 5) and listing(h) == ['10 PRINT "0123456789"'], f"{r} {listing(h)}")
model, h, rnd = {}, new(), random.Random(3)
for _ in range(150):
    n = rnd.randrange(1, 40)
    if rnd.random() < .3:
        model.pop(n, None)
        enter(h, str(n))
    else:
        model[n] = f'{n} PRINT "{"x" * rnd.randrange(12)}"'
        enter(h, model[n])
check(L, listing(h) == [model[k] for k in sorted(model)], "random lines")

L = "direct lines, stopping and going on"


def direct(h, line):
    assert enter(h, line)[0] == "direct"
    h.out = ""
    c = h.call("rn_imm")
    return h.out, c.a if c.cc & 1 else None


h = new()
check(L, direct(h, "a=5: b$=\"q\"") == ("", None))
check(L, direct(h, "PRINT a;b$") == (" 5 q\n", None))
check(L, direct(h, "FOR i=1 TO 3: PRINT i;: NEXT") == (" 1  2  3 ", None))
program(h, "10 PRINT a\n20 a=7: STOP: PRINT \"on\"\n30 PRINT a")
check(L, direct(h, "GOTO 10")[1] == 19)
check(L, direct(h, "PRINT a") == (" 7 \n", None))
c = h.call("rn_cont")
check(L, c.cc & 1 and c.a == 20, "a direct line leaves nothing to go on with")
h.out = ""
c = h.call("rn_run")
check(L, result(h, c) == (" 0 \n", (19, 2)), result(h, c))
h.out = ""
c = h.call("rn_cont")
check(L, result(h, c) == ("on\n 7 \n", None), result(h, c))
for text, want in [(B, "one\ntwo\nthree\nmore\n"), (SEL, "abb4ceced")]:
    h = new()
    program(h, text)
    h.slice = 1
    c = h.call("rn_run")
    n = 0
    h.slice = 2                     # (stopped at every other statement)
    while c.cc & 1 and c.a == 0xFF and n < 500:
        c = h.call("rn_cont")
        n += 1
    check(L, result(h, c) == (want, None), result(h, c))
h = new()
program(h, "INPUT a: PRINT a")
c = h.call("rn_run")
check(L, c.cc & 1 and c.a == 19)
h.typed, h.out = ["3"], ""
c = h.call("rn_cont")
check(L, result(h, c) == ("?  3 \n", None), result(h, c))
h = new()
program(h, "PRINT 1")
for i in range(30):
    r = direct(h, f"v{i}={i}")
    if r[1]:
        break
check(L, i == 16 and r[1] == 5, f"names past the room: {i} {r}")

L = "messages"
msgs = []
for i in range(22):
    c = h.call("rn_msg", a=i)
    msgs.append(bytes(M[c.x:M.index(0, c.x)]).decode())
check(L, msgs[2] == "Division by zero" and msgs[12] == "NEXT without FOR" and
      msgs[20] == "Nothing to continue" and msgs[0] == msgs[21] == "Error", msgs)

# strings made and let go, over and over, in a small workspace
L = "long runs"
s, b = "", {}
for i in range(1, 301):
    s += chr(65 + i % 26)
    if len(s) > 60:
        s = s[29:]
    b[i % 5] = s
case(L, 'FOR i=1 TO 300\na$=a$+CHR$(65+i MOD 26)\nIF LEN(a$)>60 THEN a$=MID$(a$,30)\nb$(i MOD 5)=a$\nNEXT\nPRINT a$;b$(3)',
     s + b[3] + "\n", whi=WLO + 1500)
primes = [p for p in range(2, 200) if all(p % q for q in range(2, p))]
case(L, 'DIM f%(200)\nFOR i=2 TO 200\nIF f%(i)=0 THEN\nPRINT i;\nFOR j=i+i TO 200 STEP i: f%(j)=1: NEXT\nEND IF\nNEXT',
     "".join(f" {p} " for p in primes))


# random programs: a tree of statements, its text and what it prints
class Gen:
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.v = {k: 0 for k in "abcd"}
        self.out, self.n, self.loops = [], 0, 0

    def expr(self):
        r = self.r
        k = r.choice("abcd")
        n = r.randrange(1, 9)
        return r.choice([(f"{n}", lambda v: n), (k, lambda v: v[k]),
                         (f"{k}+{n}", lambda v: v[k] + n), (f"({k}*{n}) MOD 97", lambda v: (abs(v[k]) * n % 97) * (1 if v[k] >= 0 else -1)),
                         (f"{k}-{n}", lambda v: v[k] - n)])

    def cond(self):
        a, fa = self.expr()
        b, fb = self.expr()
        op, f = self.r.choice([("<", lambda x, y: x < y), ("=", lambda x, y: x == y),
                               (">=", lambda x, y: x >= y), ("<>", lambda x, y: x != y)])
        return f"{a} {op} {b}", lambda v: f(fa(v), fb(v))

    def block(self, d, inloop=None):
        return [self.stmt(d, inloop) for _ in range(self.r.randrange(1, 4))]

    def stmt(self, d, inloop):
        r = self.r
        k = r.choice(["let", "print", "print", "if", "if1", "for", "do", "select", "exit"]) if d else \
            r.choice(["let", "print", "exit"])
        if k == "exit" and not inloop:
            k = "print"
        if k == "let":
            return ("let", r.choice("abcd"), self.expr())
        if k == "print":
            return ("print", self.expr())
        if k == "exit":
            return ("exit", inloop, self.cond())
        if k == "if1":
            return ("if1", self.cond(), self.stmt(0, None), self.stmt(0, None) if r.random() < .5 else None)
        if k == "if":
            arms = [(self.cond(), self.block(d - 1, inloop)) for _ in range(r.randrange(1, 4))]
            return ("if", arms, self.block(d - 1, inloop) if r.random() < .6 else None)
        self.loops += 1
        i = f"i{self.loops}"
        if k == "for":
            a, b, s = r.randrange(4), r.randrange(5), r.choice([1, 1, 2, -1])
            return ("for", i, a, b, s, self.block(d - 1, "FOR"), r.random() < .5)
        if k == "do":
            return ("do", i, r.randrange(1, 4), r.randrange(5), self.block(d - 1, "DO"))
        arms = [(r.choice([(f"{x}", lambda v, x=x: v == x), (f"{x} TO {x + 9}", lambda v, x=x: x <= v <= x + 9),
                           (f"IS < {x}", lambda v, x=x: v < x)]), self.block(d - 1, inloop))
                for x in (r.randrange(20) for _ in range(r.randrange(1, 4)))]
        return ("select", self.expr(), arms, self.block(d - 1, inloop) if r.random() < .6 else None)

    def text(self, b):
        L = []
        for s in b:
            k = s[0]
            if k == "let":
                L.append(f"{s[1]} = ({s[2][0]}) MOD 1000")
            elif k == "print":
                L.append(f"PRINT {s[1][0]};")
            elif k == "exit":
                L.append(f"IF {s[2][0]} THEN EXIT {s[1]}")
            elif k == "if1":
                L.append(f"IF {s[1][0]} THEN {self.text([s[2]])[0]}" +
                         (f" ELSE {self.text([s[3]])[0]}" if s[3] else ""))
            elif k == "if":
                for i, (c, bb) in enumerate(s[1]):
                    L.append(("ELSEIF " if i else "IF ") + c[0] + " THEN")
                    L += self.text(bb)
                if s[2] is not None:
                    L += ["ELSE"] + self.text(s[2])
                L.append("END IF")
            elif k == "for":
                L.append(f"FOR {s[1]} = {s[2]} TO {s[3]}" + (f" STEP {s[4]}" if s[4] != 1 else ""))
                L += self.text(s[5]) + ["NEXT" + (f" {s[1]}" if s[6] else "")]
            elif k == "do":
                head, tail = [(f"DO WHILE {s[1]} < {s[2]}", "LOOP"), (f"DO UNTIL {s[1]} >= {s[2]}", "LOOP"),
                              ("DO", f"LOOP UNTIL {s[1]} >= {s[2]}"), ("DO", f"LOOP WHILE {s[1]} < {s[2]}"),
                              ("REPEAT", f"UNTIL {s[1]} >= {s[2]}")][s[3]]
                L += [f"{s[1]} = 0", head, f"{s[1]} = {s[1]} + 1"] + self.text(s[4]) + [tail]
            else:
                L.append(f"SELECT CASE {s[1][0]}")
                for c, bb in s[2]:
                    L += [f"CASE {c[0]}"] + self.text(bb)
                if s[3] is not None:
                    L += ["CASE ELSE"] + self.text(s[3])
                L.append("END SELECT")
        return L

    def do(self, b):
        """-> 'FOR' or 'DO' when that loop is being left"""
        v = self.v
        for s in b:
            self.n += 1
            if self.n > 700:
                raise OverflowError
            k, x = s[0], None
            if k == "let":
                q = s[2][1](v)
                v[s[1]] = abs(q) % 1000 * (1 if q >= 0 else -1)
            elif k == "print":
                q = s[1][1](v)
                self.out.append(f"{q} " if q < 0 else f" {q} ")
            elif k == "exit":
                if s[2][1](v):
                    return s[1]
            elif k == "if1":
                x = self.do([s[2]]) if s[1][1](v) else self.do([s[3]]) if s[3] else None
            elif k == "if":
                for c, bb in s[1]:
                    if c[1](v):
                        x = self.do(bb)
                        break
                else:
                    x = self.do(s[2]) if s[2] is not None else None
            elif k == "select":
                q = s[1][1](v)
                for c, bb in s[2]:
                    if c[1](q):
                        x = self.do(bb)
                        break
                else:
                    x = self.do(s[3]) if s[3] is not None else None
            elif k == "for":
                i = s[2]
                while i <= s[3] if s[4] > 0 else i >= s[3]:
                    if self.do(s[5]):
                        break
                    i += s[4]
            else:
                i = 0
                while True:
                    i += 1
                    if self.do(s[4]) or i >= s[2]:
                        break
            if x:
                return x
        return None


seed, done = int(os.environ.get("SEED", "1")), 0
want_n = int(os.environ.get("PROGRAMS", "120"))
while done < want_n:
    seed += 1
    g = Gen(seed)
    b = g.block(3) + g.block(3)
    lines = g.text(b)
    if len(lines) > 90:
        continue
    try:
        g.do(b)
    except OverflowError:
        continue
    h = new()
    program(h, "\n".join(lines))
    try:
        c = h.call("rn_run")
        r = result(h, c)
    except Stopped as e:
        r = str(e)
    check("random programs", r == ("".join(g.out), None), f"seed {seed}: {r} want {''.join(g.out)!r}\n" + "\n".join(lines))
    done += 1

for k in sorted(COUNT):
    print(f"  {k:<58} {COUNT[k]:>4}")
for name, text in [("an empty FOR, a turn", "FOR i=1 TO 100: NEXT"),
                   ("a%=a%+1", "FOR i=1 TO 100: a%=a%+1: NEXT")]:
    h = new()
    program(h, text)
    h.call("rn_run")
    print(f"    {name:<24} {h.cycles / 100:7.0f} cycles")
print(f"{len(S.img)} bytes with the rest of the core.", "FAILED:" if FAIL else "All passed.")
for f in FAIL[:25]:
    print("   ", f if os.environ.get("LONG") else f[:330])
sys.exit(1 if FAIL else 0)
