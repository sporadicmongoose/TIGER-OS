#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_ansi.py - the ANSI/VT100 sequences (apps/ansi.asm) in sim6809: what it
asks of the screen is carried out on a grid here; set cases, then random text
and sequences against a model.
  test_ansi.py [STEPS] [SEED]"""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(os.path.join(HERE, ".."))
from sim6809 import CPU                                      # noqa: E402

ORG, REC, STUB, SP, HOOK = 0x1000, 0x4000, 0x0100, 0x0F00, 0x0200
T = {}
for ln in open("include/ansi.inc"):
    p = ln.split(";")[0].split()
    if len(p) == 3 and p[1] == "equ":
        T[p[0]] = int(p[2].lstrip("$"), 16 if p[2][0] == "$" else 10)
src = ['                include "ansi.inc"', "                org $%X" % ORG, "                lbra an_init",
       "                lbra an_putc", '                include "../apps/ansi.asm"']
with tempfile.TemporaryDirectory() as d:
    open(d + "/t.asm", "w").write("\n".join(src) + "\n")
    subprocess.run(["lwasm", "--raw", "-I", os.path.abspath("include"), "-I", os.path.abspath("apps"),
                    "-o", d + "/t.bin", d + "/t.asm"], check=True)
    code = open(d + "/t.bin", "rb").read()


class Screen:
    """the screen's side: a grid of (glyph, att, att2)"""

    def __init__(self, rows, cols):
        self.rows, self.cols = rows, cols
        self.g = [[(32, 7, 0)] * cols for _ in range(rows)]
        self.sent, self.bells = bytearray(), 0

    def blank(self):
        return [(32, 7, 0)] * self.cols

    def scroll(self, top, bot, up):
        part = self.g[top:bot + 1]
        part = part[1:] + [self.blank()] if up else [self.blank()] + part[:-1]
        self.g[top:bot + 1] = part

    def erase(self, r1, c1, r2, c2):
        assert 0 <= r1 <= r2 < self.rows and 0 <= c1 <= c2 < self.cols, (r1, c1, r2, c2)
        for r in range(r1, r2 + 1):
            for c in range(c1, c2 + 1):
                self.g[r][c] = (32, 7, 0)


class Bus:
    def __init__(self):
        self.m = bytearray(65536)

    def read(self, a):
        return self.m[a & 0xFFFF]

    def write(self, a, v):
        self.m[a & 0xFFFF] = v


bus = Bus()
bus.m[ORG:ORG + len(code)] = code
bus.m[HOOK] = 0x39
scr = None


def run(entry, a=0):
    c = CPU(bus)
    bus.m[STUB:STUB + 3] = bytes((0xBD, (ORG + entry) >> 8, (ORG + entry) & 255))
    c.dp, c.cc, c.a, c.b, c.x, c.y, c.u, c.s, c.pc = 0, 0, a, 0x5A, 0x1111, 0x2222, REC, SP, STUB
    for _ in range(100000):
        if c.pc == STUB + 3:
            break
        if c.pc == HOOK:
            m = bus.m
            cy, cx = m[REC + T["AN_CY"]], m[REC + T["AN_CX"]]
            if c.a == T["ANO_PUT"]:
                assert cy < scr.rows and cx < scr.cols
                scr.g[cy][cx] = (c.b, m[REC + T["AN_ATT"]], m[REC + T["AN_ATT2"]])
            elif c.a == T["ANO_ERASE"]:
                scr.erase(c.x >> 8, c.x & 255, c.y >> 8, c.y & 255)
            elif c.a in (T["ANO_UP"], T["ANO_DOWN"]):
                scr.scroll(c.b, m[REC + T["AN_BOT"]], c.a == T["ANO_UP"])
            elif c.a == T["ANO_BEL"]:
                scr.bells += 1
            else:
                scr.sent.append(c.b)
        c.step()
    else:
        raise SystemExit("did not return (byte %d)" % a)
    if (c.a, c.b, c.x, c.y, c.u, c.s) != (a, 0x5A, 0x1111, 0x2222, REC, SP):
        raise SystemExit("registers changed (byte %d)" % a)


def new(rows=24, cols=64, vt100=False):
    global scr
    scr = Screen(rows, cols)
    bus.m[REC:REC + 64] = b"\xAA" * 64
    bus.m[REC:REC + 4] = bytes((HOOK >> 8, HOOK & 255, rows, cols))
    run(0)
    if vt100:
        bus.m[REC + T["AN_MODE"]] |= T["ANM_VT100"]


def out(text):
    for ch in text.encode("latin-1"):
        run(3, ch)


def cur():
    return bus.m[REC + T["AN_CY"]], bus.m[REC + T["AN_CX"]]


def row(r):
    return bytes(c[0] for c in scr.g[r]).decode("cp437").rstrip()


fails = 0


def is_(what, got, want):
    global fails
    if got != want:
        fails += 1
        print("FAIL %s: got %r, want %r" % (what, got, want))


E = "\x1b["
new()
out("hi\r\nthere")
is_("text", (row(0), row(1), cur()), ("hi", "there", (1, 5)))
out(E + "5;10Hx" + E + "H!")
is_("to a place", (row(4), row(0)[0], cur()), (" " * 9 + "x", "!", (0, 1)))
out(E + "200;200H")
is_("clipped", cur(), (23, 63))
out("A")
is_("last column: not yet wrapped", cur(), (23, 63))
is_("nothing scrolled", row(4), " " * 9 + "x")
out("B")
is_("then wraps and scrolls", (row(3), row(23), cur()), (" " * 9 + "x", "B", (23, 1)))
new(4, 10)
out("0123456789\r\nz")
is_("a full row then CR LF: no empty row", (row(0), row(1)), ("0123456789", "z"))
out(E + "?7l" + E + "3;9Habcd")
is_("no wrap", (row(2), cur()), ("        ad", (2, 9)))
new(5, 10)
out("a\r\nb\r\nc\r\nd\r\ne" + E + "2;4r")
is_("region: home", cur(), (0, 0))
out(E + "4;1H\nf")
is_("region scrolls", [row(i) for i in range(5)], ["a", "c", "d", "f", "e"])
out(E + "2;1H\x1bM")
is_("reverse index", [row(i) for i in range(5)], ["a", "", "c", "d", "e"])
out(E + "99A")
is_("up stops at the region", cur(), (1, 0))
out(E + "99B")
is_("down too", cur(), (3, 0))
out(E + "r" + E + "4;5H" + E + "3C" + E + "D")
is_("relative", cur(), (3, 6))
new(3, 10)
full = "abcdefghij" * 3


def fill():
    new(3, 10)
    out(full[:29] + E + "?7l" + full[29] + E + "2;5H")


for seq, want in (("K", ["abcdefghij", "abcd", "abcdefghij"]), ("1K", ["abcdefghij", "     fghij", "abcdefghij"]),
                  ("2K", ["abcdefghij", "", "abcdefghij"]), ("J", ["abcdefghij", "abcd", ""]),
                  ("1J", ["", "     fghij", "abcdefghij"]), ("2J", ["", "", ""])):
    fill()
    out(E + seq)
    is_(seq, [row(i) for i in range(3)], want)
is_("2J homes (ansi)", cur(), (0, 0))
new(vt100=True)
out(E + "3;3H" + E + "2J")
is_("2J stays (vt100)", cur(), (2, 2))
new()
out(E + "1;4;31;42mX" + E + "mY" + E + "7;5;8mZ" + E + "0;33;44;39;49mW")
is_("attributes", scr.g[0][:4], [(88, 1 | 2 << 3 | 0x40, 1), (89, 7, 0), (90, 0x87, 6), (87, 7, 0)])
out("\r\n\x1b(0lqk\x1b(Bq")
is_("line drawing", row(1), "\u250c\u2500\u2510q")
out("\r\n\x01\x02\x07\tx\ty\x08z\x1b[99;99;99;99;99;99;99;99;99;99q\x1b]k")
is_("tabs, bell, unknown ones swallowed", (row(2), scr.bells), ("        x       zk", 1))
out("\r" + E + "3g" + E + "1;5H\x1bH\r\tq")
is_("own tab stop", cur(), (0, 5))
new()
out(E + "12;34H\x1b7" + E + "1m" + E + "H\x1b8Q")
is_("ESC 7 8", (cur(), scr.g[11][33]), ((11, 34), (81, 7, 0)))
out(E + "s" + E + "H" + E + "u")
is_("s u", cur(), (11, 34))
out(E + "6n" + E + "c")
is_("answers", bytes(scr.sent), b"\x1b[12;35R\x1b[?1;0c")
new(128, 80)
for r, c in ((1, 1), (10, 9), (100, 80), (128, 77)):
    scr.sent.clear()
    out(E + "%d;%dH" % (r, c) + E + "6n")
    is_("report %d %d" % (r, c), bytes(scr.sent), b"\x1b[%d;%dR" % (r, c))


class Model:
    def __init__(self, rows, cols):
        self.s = Screen(rows, cols)
        self.y = self.x = 0
        self.pend = False
        self.top, self.bot = 0, rows - 1

    def move(self, y, x):
        self.y, self.x = max(0, min(y, self.s.rows - 1)), max(0, min(x, self.s.cols - 1))
        self.pend = False

    def index(self):
        self.pend = False
        if self.y == self.bot:
            self.s.scroll(self.top, self.bot, True)
        elif self.y < self.s.rows - 1:
            self.y += 1

    def put(self, ch):
        if self.pend:
            self.x = 0
            self.index()
        self.s.g[self.y][self.x] = (ch, 7, 0)
        if self.x == self.s.cols - 1:
            self.pend = True
        else:
            self.x += 1

    def do(self, op, a, b):
        n = max(a, 1)
        s = self.s
        if op == "A":
            self.move(max(self.y - n, self.top if self.y >= self.top else 0), self.x)
        elif op == "B":
            self.move(min(self.y + n, self.bot if self.y <= self.bot else s.rows - 1), self.x)
        elif op == "C":
            self.move(self.y, self.x + n)
        elif op == "D":
            self.move(self.y, self.x - n)
        elif op == "H":
            self.move(n - 1, max(b, 1) - 1)
        elif op == "M":
            self.pend = False
            if self.y == self.top:
                s.scroll(self.top, self.bot, False)
            elif self.y:
                self.y -= 1
        elif op == "J":
            self.pend = False
            if a == 0:
                s.erase(self.y, self.x, self.y, s.cols - 1)
                if self.y + 1 < s.rows:
                    s.erase(self.y + 1, 0, s.rows - 1, s.cols - 1)
            elif a == 1:
                if self.y:
                    s.erase(0, 0, self.y - 1, s.cols - 1)
                s.erase(self.y, 0, self.y, self.x)
            elif a == 2:
                s.erase(0, 0, s.rows - 1, s.cols - 1)
                self.y = self.x = 0
        elif op == "K":
            self.pend = False
            if a <= 2:
                s.erase(self.y, self.x if a == 0 else 0, self.y, self.x if a == 1 else s.cols - 1)
        elif op == "r":
            top, bot = n - 1, (b if 0 < b <= s.rows else s.rows) - 1
            if bot > top:
                self.top, self.bot = top, bot
                self.move(0, 0)


steps = int(sys.argv[1]) if len(sys.argv) > 1 else 600
R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
new(6, 12)
M = Model(6, 12)
for i in range(steps):
    k = R.random()
    if k < 0.5:
        t = "".join(R.choice("abcdefgh ") for _ in range(R.randint(1, 20)))
        for ch in t:
            M.put(ord(ch))
    elif k < 0.6:
        t = R.choice(("\r", "\n", "\r\n", "\x08"))
        for ch in t:
            if ch == "\r":
                M.move(M.y, 0)
            elif ch == "\n":
                M.index()
            else:
                M.move(M.y, M.x - 1)
    else:
        op, a, b = R.choice("ABCDHMJKr"), R.choice((0, 1, 2, 3, 5, 13, 300)), R.choice((0, 1, 4, 6, 20))
        t = "\x1bM" if op == "M" else E + "%d" % a + (";%d" % b if op in "Hr" else "") + op
        M.do(op, min(a, 255), b)
    out(t)
    if (scr.g, cur()) != (M.s.g, (M.y, M.x)):
        is_("step %d %r: cursor" % (i, t), cur(), (M.y, M.x))
        is_("step %d %r: screen" % (i, t), scr.g, M.s.g)
        break
print("test_ansi: %d bytes of code, record %d; %d random steps, %d failed" % (len(code) - 6, T["AN_SIZE"], steps, fails))
sys.exit(1 if fails else 0)
