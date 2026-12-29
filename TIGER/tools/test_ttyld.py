#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_ttyld.py - the terminal's line discipline (apps/ttyld.asm) in sim6809:
set cases, then random typing and reading against a model here.
  test_ttyld.py [STEPS] [SEED]"""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(os.path.join(HERE, ".."))
from sim6809 import CPU                                      # noqa: E402

ORG, REC, BUF, STUB, SP = 0x1000, 0x4000, 0x5000, 0x0100, 0x0F00
OUT = 0xFF00                                                 # a byte to the device
NAMES = "tl_init tl_input tl_read tl_putc tl_avail tl_flush tl_setl".split()


class Bus:
    def __init__(self):
        self.m, self.out = bytearray(65536), bytearray()

    def read(self, a):
        return self.m[a & 0xFFFF]

    def write(self, a, v):
        if a & 0xFFFF == OUT:
            self.out.append(v)
        self.m[a & 0xFFFF] = v


src = ['                include "tty.inc"', '                include "ttyld.inc"', "                org $%X" % ORG]
src += ["                lbra %s" % n for n in NAMES]
src += ['echo            sta $%X' % OUT, "                rts", '                include "../apps/ttyld.asm"']
with tempfile.TemporaryDirectory() as d:
    open(d + "/t.asm", "w").write("\n".join(src) + "\n")
    subprocess.run(["lwasm", "--raw", "-I", os.path.abspath("include"), "-I", os.path.abspath("apps"),
                    "-o", d + "/t.bin", d + "/t.asm"], check=True)
    code = open(d + "/t.bin", "rb").read()
bus = Bus()
bus.m[ORG:ORG + len(code)] = code
ECHOAD = ORG + 3 * len(NAMES)                              # (echo: sta ext, rts)
T = {}
for ln in open("include/tty.inc"):
    p = ln.split(";")[0].split()
    if len(p) == 3 and p[1] == "equ":
        T[p[0]] = int(p[2].lstrip("$"), 16 if p[2][0] == "$" else 10)
fails = 0


def call(name, a=0, x=0, y=0):
    c = CPU(bus)
    at = ORG + 3 * NAMES.index(name)
    bus.m[STUB:STUB + 3] = bytes((0xBD, at >> 8, at & 255))
    c.dp, c.cc, c.a, c.b, c.x, c.y, c.u, c.s, c.pc = 0, 0, a, 0x5A, x, y, REC, SP, STUB
    for _ in range(400000):
        if c.pc == STUB + 3:
            break
        c.step()
    else:
        raise SystemExit(name + " did not return")
    if c.u != REC or c.s != SP or (name != "tl_avail" and (c.b != 0x5A or c.x != x)):
        raise SystemExit("%s: registers changed (b %02X x %04X)" % (name, c.b, c.x))
    return c


def new():
    bus.m[REC:REC + 600] = b"\xAA" * 600
    bus.m[REC + T["TIO_SIZE"]:REC + T["TIO_SIZE"] + 2] = ECHOAD.to_bytes(2, "big")
    call("tl_init")
    bus.out.clear()


def typ(text):
    sig = 0
    for ch in text:
        sig = call("tl_input", a=ch).a or sig
    return sig


def read(n=255):
    c = call("tl_read", x=BUF, y=n)
    return None if c.cc & 1 else bytes(bus.m[BUF:BUF + c.y])


def say(text):
    bus.out.clear()
    for ch in text:
        call("tl_putc", a=ch)
    return bytes(bus.out)


def shown():
    s = bytes(bus.out)
    bus.out.clear()
    return s


def flag(name, on):
    at = REC + T["TIO_LFLAG"] + 1
    v = bus.m[at] | T[name] if on else bus.m[at] & ~T[name]
    call("tl_setl", a=v)


def is_(what, got, want):
    global fails
    if got != want:
        fails += 1
        print("FAIL %s: got %r, want %r" % (what, got, want))


RUB = b"\x08 \x08"
new()
typ(b"abc\x08d")
is_("nothing before ENTER", read(), None)
typ(b"\r")
is_("erase echo", shown(), b"abc" + RUB + b"d\r\n")
is_("the line", read(), b"abd\n")
is_("then nothing", read(), None)
typ(b"hello\r")
is_("a line in pieces", (read(2), read(2), read(9), read()), (b"he", b"ll", b"o\n", None))
typ(b"one\rtwo\r")
is_("one line a read", (read(), read()), (b"one\n", b"two\n"))
typ(b"\x04")
is_("^D alone: end of file", (read(), read()), (b"", None))
typ(b"ab\x04")
is_("^D after text", (read(), read()), (b"ab", None))
new()
typ(b"junk\x15ok\r")
is_("^U", (shown(), read()), (b"junk" + RUB * 4 + b"ok\r\n", b"ok\n"))
typ(b"one two  \x17x\r")
is_("^W", read(), b"one x\n")
shown()
typ(b"\x08\x08")
is_("erase an empty line", shown(), b"")
typ(b"a\x01\x08\r")
is_("a control as ^A, erased", (shown(), read()), (b"a^A" + RUB * 2 + b"\r\n", b"a\n"))
say(b"$ ")
shown()
typ(b"\t\x08")
is_("a tab after a prompt", shown(), b"\t" + RUB * 6)
typ(b"\x16\x03\r")
is_("^V", read(), b"\x03\n")
shown()
typ(b"ab\x12\r")
is_("^R", (shown(), read()), (b"ab^R\r\nab\r\n", b"ab\n"))
is_("^C", typ(b"xy\x03"), T["SIGINT"])
typ(b"z\r")
is_("^C dropped the line", read(), b"z\n")
is_("^\\", typ(b"\x1c"), T["SIGQUIT"])
new()
is_("program LF", say(b"a\nb"), b"a\r\nb")
is_("program CR", say(b"a\rb"), b"a\r\nb")
is_("program CR LF", say(b"a\r\nb\n"), b"a\r\nb\r\n")
shown()
typ(b"\x13")
is_("^S eaten", (read(), shown()), (None, b""))
is_("stopped flag", bus.m[REC + T["TIO_SIZE"] + 6] & 1, 1)
typ(b"\x11")
is_("^Q", bus.m[REC + T["TIO_SIZE"] + 6] & 1, 0)
new()
flag("ICANON", False)
flag("ECHO", False)
typ(b"ab\x08\x04")
is_("raw: every byte", (shown(), read(3), read()), (b"", b"ab\x08", b"\x04"))
typ(b"cd")
flag("ICANON", True)
is_("cooked again: an open line", read(), None)
typ(b"e\r")
is_("with what waited", read(), b"cde\n")
typ(b"fg")
flag("ICANON", False)
is_("to raw: there at once", read(), b"fg")
new()
typ(b"x" * 300)
out = shown()
is_("full: bells", (out.count(b"x"[0]), out.count(7)), (254, 46))
typ(b"\r")
is_("a full line ends", read(), b"x" * 254 + b"\n")
new()
typ(b"\r" * 10)
is_("eight lines held", [read() for _ in range(9)], [b"\n"] * 8 + [None])

# random: typing, erasing, reading in pieces, against a model
steps = int(sys.argv[1]) if len(sys.argv) > 1 else 1500
R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
new()
lines, cur = [], bytearray()
for i in range(steps):
    k = R.random()
    held = sum(map(len, lines)) + len(cur)
    if k < 0.55:
        ch = R.choice(b"abc .\t")
        typ(bytes((ch,)))
        if held < 254:
            cur.append(ch)
    elif k < 0.65:
        typ(b"\x08")
        cur = cur[:-1]
    elif k < 0.75:
        typ(b"\r")
        if len(lines) < 8 and held < 255:
            lines.append(cur + b"\n")
            cur = bytearray()
    elif k < 0.78:
        typ(b"\x04")
        if len(lines) < 8:
            lines.append(cur)
            cur = bytearray()
    else:
        n = R.choice((1, 3, 17, 255, 1000))
        got, want = read(n), None
        if lines:
            want = bytes(lines[0][:n])
            del lines[0][:n]
            if not lines[0]:
                lines.pop(0)
        is_("step %d read %d" % (i, n), got, want)
        if fails > 5:
            break
    shown()
print("test_ttyld: %d bytes of code, record %d; %d random steps, %d failed" %
      (len(code) - 3 * len(NAMES) - 4, 27 + 2 + 7 + 8 + 256, steps, fails))
sys.exit(1 if fails else 0)
