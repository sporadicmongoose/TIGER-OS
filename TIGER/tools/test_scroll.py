#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_scroll.py - (2026-12-28) scrolling views (apps/scrlib.asm,
include/scroll.inc) against a model, in sim6809: a document of numbered
lines, the view's rows as the calls leave them. The Kernal's drawing and
DM_SCROLL are stood in for here, with DM_SCROLL working, failing, and not
wanted."""
import os, random, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU


class Bus:
    def __init__(s):
        s.m = bytearray(65536)

    def read(s, a):
        return s.m[a]

    def write(s, a, v):
        s.m[a] = v


ROOT = os.path.join(HERE, "..")
tmp = tempfile.mkdtemp()
src = os.path.join(tmp, "t.asm")
RECT, SETP, HIDE, IOC, DRAWN, ORG, REC = 0x7000, 0x7010, 0x7020, 0x7030, 0x7040, 0x4000, 0x6000
CALLS = "OPEN ALL TO BY DO SHOW DOCLEN ROLL REDRAW BAR HIT".split()
with open(src, "w") as f:
    f.write(' include "geosregs.inc"\n include "scroll.inc"\n include "displib.inc"\n'
            "Rectangle equ $%X\nSetPattern equ $%X\nTempHideMouse equ $%X\nIOCall equ $%X\n org $%X\n"
            % (RECT, SETP, HIDE, IOC, ORG))
    for c in CALLS:                             # 5 bytes each
        f.write(" SCRL SCRL_%s\n rts\n" % c)
    f.write(' include "scrlib.asm"\n')
raw = os.path.join(tmp, "t.raw")
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "apps", "-I", "build/coco2",
                "--format=raw", "-o", raw, src], cwd=ROOT, check=True)
code = open(raw, "rb").read()
bus = Bus()
bus.m[ORG:ORG + len(code)] = code
rnd = random.Random(1228)
FAIL = []


def reg(name):
    for line in open(os.path.join(ROOT, "include/geosregs.inc")):
        w = line.split()
        if len(w) >= 3 and w[0] == name and w[1] == "equ":
            return int(w[2].replace("$", "0x"), 0)
    raise SystemExit("no " + name)


R2L, R2H, R3, R4 = reg("r2L"), reg("r2H"), reg("r3"), reg("r4")


def w16(p):
    return bus.m[p] << 8 | bus.m[p + 1]


def p16(p, v):
    bus.m[p], bus.m[p + 1] = v >> 8 & 255, v & 255


class Doc:                                  # a line is its number, but those changed
    def __init__(s, n):
        s.n, s.c = n, {}

    def __len__(s):
        return s.n

    def __getitem__(s, i):
        if isinstance(i, slice):
            return [s[k] for k in range(i.start, i.stop)]
        return s.c.get(i, i)

    def __setitem__(s, i, v):
        s.c.update(zip(range(i.start, i.stop), v))


class View:
    def __init__(s, top, lh, rows, left, right, doc, org, mode):
        s.top, s.lh, s.rows, s.left, s.right = top, lh, rows, left, right
        s.mode, s.moves, s.tries, s.asked = mode, 0, 0, 0
        s.text = Doc(doc)                       # the document
        s.scr = [None] * rows                   # what each row shows; W: white
        bus.m[REC:REC + 31] = bytes(rnd.randrange(256) for _ in range(31))
        bus.m[REC], bus.m[REC + 1], bus.m[REC + 2], bus.m[REC + 3] = top, lh, rows, 1 if mode == "draw" else 0
        for o, v in ((4, left), (6, right), (9, doc), (12, org), (14, DRAWN), (16, 0xBEEF)):
            p16(REC + o, v)
        bus.m[REC + 8], bus.m[REC + 11] = doc >> 16, org >> 16

    def org(s):
        return bus.m[REC + 11] << 16 | w16(REC + 12)

    def area(s):
        if (w16(R3), w16(R4)) != (s.left, s.right):
            FAIL.append("the rectangle's sides")
        t, b = bus.m[R2L] - s.top, bus.m[R2H] + 1 - s.top
        if t % s.lh or b % s.lh or not 0 <= t < b <= s.rows * s.lh:
            FAIL.append("the rectangle's rows %d %d" % (t, b))
        return t // s.lh, b // s.lh

    def call(s, name, a=0, b=0, x=0x1111):
        cpu = CPU(bus)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.s = 0, a, b, x, 0x2222, REC, 0x5FF0
        p16(0x5FF0, 0xDEAD)
        cpu.pc = ORG + 5 * CALLS.index(name) - 0
        for _ in range(200000):
            pc = cpu.pc
            if pc == 0xDEAD:
                if cpu.cc & 1 or (cpu.x, cpu.y, cpu.u) != (x, 0x2222, REC) or name != "BAR" and cpu.b != b:
                    FAIL.append("%s: registers or carry" % name)
                return cpu.a, cpu.b
            if pc in (RECT, SETP, HIDE, DRAWN, IOC):
                ret = w16(cpu.s)
                cpu.s += 2
                if pc == RECT:
                    f, e = s.area()
                    s.scr[f:e] = ["W"] * (e - f)
                elif pc == DRAWN:
                    s.asked += 1
                    if cpu.y != 0xBEEF or cpu.u != REC or (cpu.b << 16 | cpu.x) != s.org() + cpu.a:
                        FAIL.append("%s: SCRL_DRAW's registers" % name)
                    for r in range(cpu.a, bus.m[REC + 19] + 1):
                        if s.scr[r] != "W":
                            FAIL.append("%s: row %d not white" % (name, r))
                        i = s.org() + r
                        s.scr[r] = s.text[i] if i < len(s.text) else "W"
                    cpu.a, cpu.b, cpu.x, cpu.y = 1, 2, 3, 4
                elif pc == IOC:
                    if bus.m[ret] != 102:
                        FAIL.append("not DM_SCROLL")
                    ret += 1
                    s.tries += 1
                    f, e = s.area()
                    n = cpu.a - 256 if cpu.a > 127 else cpu.a
                    if s.mode == "fail":
                        cpu.cc |= 1
                    else:
                        s.moves += 1
                        if n % s.lh or not 0 < abs(n) // s.lh < e - f or s.left & 7 or s.right & 7 != 7:
                            FAIL.append("DM_SCROLL by %d" % n)
                        n //= s.lh
                        rows = s.scr[f:e]
                        s.scr[f:e] = rows[n:] + ["W"] * n if n > 0 else ["W"] * -n + rows[:n]
                        cpu.cc &= 0xFE
                cpu.pc = ret
                continue
            cpu.step()
        raise SystemExit(name + " did not return")

    def right_now(s, what):
        o = s.org()
        want = [s.text[o + r] if o + r < len(s.text) else "W" for r in range(s.rows)]
        if s.scr != want:
            FAIL.append("%s: the view shows %s, not %s" % (what, s.scr[:6], want[:6]))


def d(v):
    return dict(a=0x5A, b=v >> 16 & 255, x=v & 0xFFFF)


TOP = 0x7FFFFF
tried = 0
for case in range(480):
    mode = ("dm", "dm", "fail", "draw")[case % 4]
    lh = rnd.choice((1, 6, 8, 9, 12))
    rows = rnd.randrange(1, min(255 // lh, 200) + 1) if lh > 1 else rnd.randrange(20, 170)
    top = rnd.randrange(0, 256 - rows * lh)
    left, right = rnd.choice(((0, 255), (8, 247), (16, 639), (3, 247), (8, 250)))
    doc = rnd.choice((0, 1, rows, rows + 1, rows * 3, 700, 65535, 65536 + rows, 200000, TOP))
    v = View(top, lh, rows, left, right, doc, rnd.randrange(doc + 9), mode)
    last = max(0, doc - rows)
    v.call("OPEN")
    v.right_now("OPEN")
    if v.org() > last:
        FAIL.append("OPEN: not limited")
    for step in range(25):
        o = v.org()
        name = rnd.choice(CALLS[1:])
        a = None
        if name == "TO":
            t = rnd.choice((rnd.randrange(doc + 5), o + rnd.randrange(4), 65535, 65536, TOP, 0xFFFFFF))
            a, want = v.call(name, **d(t))[0], min(last, 0 if t > TOP else t)
        elif name == "BY":
            t = rnd.choice((1, -1, 3, -3, rows, -rows, 127, -128, 300, -300, 32767, -32768, 70000, -70000, TOP, -TOP - 1, 0))
            a, want = v.call(name, **d(t))[0], max(0, min(last, o + t))
        elif name == "DO":
            act = rnd.randrange(6)
            pg = max(1, rows - 1)
            a = v.call(name, a=act, b=7)[0]
            want = max(0, min(last, (o - 1, o + 1, o - pg, o + pg, 0, TOP)[act]))
        elif name == "SHOW":
            t = rnd.choice((rnd.randrange(max(1, doc)), min(max(doc - 1, 0), max(0, o + rnd.randrange(-300, 300)))))
            a = v.call(name, **d(t))[0]
            want = max(0, min(last, t if t < o else t - rows + 1 if t >= o + rows else o))
        elif name == "DOCLEN":
            doc = rnd.choice((doc, max(0, doc - rnd.randrange(9)), min(TOP, doc + 5)))
            v.text = Doc(doc)
            for r in range(rows):               # (the program's part)
                v.scr[r] = o + r if o + r < doc else "W"
            last = max(0, doc - rows)
            a, want = v.call(name, **d(doc))[0], min(o, last)
        elif name == "HIT":
            pos, end = v.call("BAR")
            k = 0
            while last >> k > 255:
                k += 1
            if (pos, end) != (o >> k, last >> k):
                FAIL.append("BAR: %d of %d" % (pos, end))
            t = rnd.choice((0, end, rnd.randrange(end + 1), 255))
            if t == 255 and end == 255:
                continue
            a = v.call(name, a=t, b=7)[0]
            want = o if t == 255 else last if t >= end else t << k
        elif name == "ROLL":
            f = rnd.randrange(rows)
            e = rnd.randrange(f, rows)
            n = rnd.choice((0, 1, -1, 2, -2, 5, -5, rows, 127, -128))
            if o + e >= doc:
                continue
            part = v.text[o + f:o + e + 1]      # the text first, then the view
            k = min(abs(n), len(part))
            new = [100000 + rnd.randrange(9999) for _ in range(k)]
            v.text[o + f:o + e + 1] = part[k:] + new if n > 0 else new + part[:len(part) - k]
            v.call(name, a=n & 255, b=7, x=f << 8 | e)
            want = o
        elif name == "REDRAW":
            f = rnd.randrange(rows)
            v.call(name, x=f << 8 | rnd.randrange(f, rows))
            want = o
        else:
            v.call(name)
            want = o
        if v.org() != want:
            FAIL.append("%s: line %d, not %d (from %d)" % (name, v.org(), want, o))
        if a is not None and a != (1 if want != o else 0):
            FAIL.append("%s: answers %d" % (name, a))
        v.right_now(name + " " + mode)
        tried += 1
    if mode == "fail" and v.tries > 1 or mode == "draw" and v.tries:
        FAIL.append("DM_SCROLL asked for %d times (%s)" % (v.tries, mode))
    if FAIL:
        break
for f in FAIL[:10]:
    print("FAIL", f)
print("test_scroll: %d calls, %d failures, %d bytes" % (tried, len(FAIL), len(code) - 55))
sys.exit(1 if FAIL else 0)
