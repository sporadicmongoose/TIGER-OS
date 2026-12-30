#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_dispcalls.py - (2026-12-28) the Display Manager's calls for programs
("Display Calls": DM_BLIT, DM_READ, DM_SCROLL, DM_FILL) against a model, in
sim6809 with the real Kernal image: the 256 x 192 screen, a full-screen VDG
mode's 1 and 2 bits a dot, and a larger screen whose driver's row calls
(D3_PUT, D3_GET, D3_COPY) are watched: nothing may write at the old screen."""
import os, random, re, subprocess, sys, tempfile, types
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_src = open(os.path.join(HERE, "test_snap.py")).read()
_src = _src[:_src.index("rnd = random.Random(682)")]          # its helpers only
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(_src, T.__file__, "exec"), T.__dict__)
SYM, MM, check = T.SYM, T.MM, T.check
T.FAIL.clear()
ROOT = os.path.join(HERE, "..")
raw = os.path.join(tempfile.mkdtemp(), "dc.raw")
lst = raw[:-3] + "lst"
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "apps", "-DTARGET=2", "--format=raw", "--list=" + lst, "-o", raw,
                sys.argv[1] if len(sys.argv) > 1 else "apps/dispcalls.asm"], cwd=ROOT, check=True)
L = {}
for line in open(lst, errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in L:
        L[m.group(2)] = int(m.group(1), 16)
CALLS, SRC, MSK, CLIP, PAT, TKIX = 0x6000, 0x7000, 0x7400, 0x77F0, 0x77E0, 0x91FE
SCR = T.SCREEN
DRP = 0x0400 + 17
RECT = SYM["Rectangle"] if "Rectangle" in SYM else 0xC124
bus = T.Bus()
code = open(raw, "rb").read()
bus.m[CALLS:CALLS + len(code)] = code
CLEAN = bytes(code)
# (g_dirty of the Kernal it was assembled for, an RTS)
bus.m[int(re.search(r"g_dirty\s+equ\s+\$(\w+)", open(os.path.join(ROOT, "build/coco2/aksyms.inc")).read()).group(1), 16)] = 0x39
rnd = random.Random(1228)


class S:                                    # the model: a screen of dots
    def __init__(s, w, h, bpp, gui, far=0):
        s.w, s.h, s.bpp, s.gui, s.far = w, h, bpp, gui, far     # (far: a GIME mode's, not in the 64K)
        s.bpr = w * bpp // 8
        s.b = bytearray(rnd.randrange(256) for _ in range(s.bpr * h))     # as a program sees it

    def bit(s, x, y):
        return s.b[y * s.bpr + (x >> 3)] >> (7 - (x & 7)) & 1

    def put(s, x, y, v):
        i, m = y * s.bpr + (x >> 3), 0x80 >> (x & 7)
        s.b[i] = s.b[i] & ~m | (m if v else 0)


big = None                                  # the larger screen: its driver, here
calls = []


def rect_off(cpu):
    """Rectangle on the larger screen: its driver's own, not looked at here"""
    cpu.pc = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
    cpu.s += 2


def driver(cpu):
    """D3_PUT, D3_GET, D3_COPY called: done on the model `big`"""
    n = (cpu.pc - DRP) // 3
    if n > 2:                               # D3_FILL, D3_TEXT
        calls.append(("fill", cpu.a) if n == 3 else ("text", cpu.a, cpu.b))
        cpu.pc = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
        cpu.s += 2
        return
    row, col, cnt = cpu.a, cpu.b, cpu.x
    calls.append((n, row, col, cnt))
    if not (row < big.h and 1 <= cnt and col + cnt <= big.bpr):
        T.FAIL.append("a row call off the screen: %d row %d col %d n %d" % (n, row, col, cnt))
        cnt = 0
    for i in range(cnt):
        p = row * big.bpr + col + i
        if n == 0:
            d, m = bus.m[cpu.y + i], bus.m[cpu.u + i]
            big.b[p] = big.b[p] & ~m | d & m
        elif n == 1:
            bus.m[cpu.y + i] = big.b[p]
        else:
            big.b[p] = big.b[(cpu.y & 255) * big.bpr + col + i]
    cpu.pc = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
    cpu.s += 2


gime = None                                 # a GIME mode: Video's VidMap, here
MDGO = int(re.search(r"md_go\s+equ\s+\$(\w+)", open(os.path.join(ROOT, "build/coco2/aksyms.inc")).read()).group(1), 16)
GBUF = 0x7900


def vidmap(cpu):
    """md_go for the driver's export 7: a piece of the screen to GBUF or back
    (the caller's D, X, Y, U are on the stack, then its return)"""
    s = cpu.s
    d, x, y = (bus.m[s + k] << 8 | bus.m[s + k + 1] for k in (0, 2, 4))
    cpu.u = bus.m[s + 6] << 8 | bus.m[s + 7]
    if cpu.b == 18:                         # DvBlit: r0 the source, r1 its pitch, r2-r5 the rectangle in dots
        src, pit, w, h, px, py = (bus.m[k] << 8 | bus.m[k + 1] for k in range(0, 12, 2))
        n, c = (w * gime.bpp + 7) // 8, px * gime.bpp // 8
        if px * gime.bpp % 8 or 0x2000 <= src < 0x4000 or d >> 8:
            T.FAIL.append("DvBlit: x %d, source $%04X, format %d" % (px, src, d >> 8))
        for i in range(h):
            for k in range(n):
                if py + i < gime.h and c + k < gime.bpr:
                    gime.b[(py + i) * gime.bpr + c + k] = bus.m[src + i * pit + k]
        vidmap.quick += 1
        cpu.a, cpu.b, cpu.x, cpu.y, cpu.cc = d >> 8, d & 255, x, y, cpu.cc & ~1
        cpu.pc, cpu.s = bus.m[s + 8] << 8 | bus.m[s + 9], s + 10
        return
    if cpu.b == 24:                         # DvFlip
        vidmap.flips += 1
        cpu.a, cpu.b, cpu.x, cpu.y, cpu.cc = d >> 8, d & 255, x, y, cpu.cc & ~1
        cpu.pc, cpu.s = bus.m[s + 8] << 8 | bus.m[s + 9], s + 10
        return
    if cpu.b != 14:
        T.FAIL.append("the driver's export %d" % (cpu.b // 2))
    if y == 0:
        vidmap.at, x = d, min(x, 32)
        vidmap.n = x
        if not 1 <= x or d + x > len(gime.b):
            T.FAIL.append("VidMap off the screen: %d, %d" % (d, x))
        bus.m[GBUF:GBUF + x] = gime.b[d:d + x]
    else:
        d, x = vidmap.at, vidmap.n
        gime.b[d:d + x] = bus.m[GBUF:GBUF + x]
        bus.m[GBUF:GBUF + 32] = b"\xE5" * 32
    cpu.a, cpu.b, cpu.x, cpu.y, cpu.cc = d >> 8, d & 255, x, GBUF, cpu.cc & ~1
    cpu.pc, cpu.s = bus.m[s + 8] << 8 | bus.m[s + 9], s + 10


vidmap.quick = 0


def enter(tkix, a=0, b=0, x=0, u=0):
    cpu = T.CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.u, cpu.y, cpu.s = 0, a, b, x, u, 0x1234, 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    bus.m[TKIX] = tkix
    cpu.pc = CALLS + L["dc_entry"]
    regs = bytes(bus.m[0:12])
    for _ in range(9000000):
        if cpu.pc == 0xDEAD:
            T.LAST = cpu
            if (cpu.a, cpu.b, cpu.x, cpu.u, cpu.y) != (a, b, x, u, 0x1234) or cpu.cc & 1:
                T.FAIL.append("registers or carry after call %d" % tkix)
            if bytes(bus.m[0:12]) != regs:
                T.FAIL.append("r0 to r5 after call %d" % tkix)
            return
        if big and DRP <= cpu.pc < DRP + 15:
            driver(cpu)
            continue
        if big and cpu.pc == RECT:
            rect_off(cpu)
            continue
        if gime and cpu.pc == MDGO:
            vidmap(cpu)
            continue
        cpu.step()
    raise SystemExit("Display Calls did not return")


def w16(p, v):
    bus.m[p], bus.m[p + 1] = v >> 8 & 255, v & 255


def show(s):
    global big, gime
    bus.m[CALLS:CALLS + len(code)] = CLEAN
    big = gime = None
    w16(MM["scrWidth"], s.w if s.gui else 256)
    bus.m[MM["scrHeight"]] = s.h if s.gui else 192
    bus.m[MM["vidFull"]] = 0 if s.gui else 1
    if s.gui and s.w != 256:
        big = s
        bus.m[SCR:SCR + 6144] = b"\xA7" * 6144
        return
    x = 255 if s.gui else 0
    if s.far:
        gime = s
        bus.m[SCR:SCR + 6144] = b"\xA7" * 6144
    else:
        bus.m[SCR:SCR + len(s.b)] = bytes(v ^ x for v in s.b)
    if not s.gui:
        o = CALLS
        w16(o + L["dm_bpr"], s.bpr)
        for k, v in (("dm_rows", s.h), ("dm_bpp", s.bpp), ("dm_inv", 0), ("dm_gime", s.far), ("dm_fs", 1)):
            if k in L:
                bus.m[o + L[k]] = v


def same(s, what):
    if big or gime:
        ok = bytes((big or gime).b) == bytes(MODEL.b) and bus.m[SCR:SCR + 6144] == b"\xA7" * 6144
    else:
        x = 255 if s.gui else 0
        ok = bytes(v ^ x for v in bus.m[SCR:SCR + len(s.b)]) == bytes(s.b)
    if not ok:
        T.FAIL.append(what)
    return ok


def clip(s):
    if rnd.random() < .4:
        w16(MM["r5H"] if MM["r5H"] < MM["r5L"] else MM["r5L"], 0)
        return 0, s.h - 1, 0, s.bpr - 1
    t, l = rnd.randrange(s.h), rnd.randrange(s.bpr)
    b, r = min(255, t + rnd.randrange(80)), min(255, l + rnd.randrange(20))
    bus.m[CLIP:CLIP + 4] = bytes((t, b, l, r))
    w16(min(MM["r5H"], MM["r5L"]), CLIP)
    return t, min(b, s.h - 1), l, min(r, s.bpr - 1)


def blit(s, m, big_w):
    w, h = rnd.choice((1, 2, 3, 4, 7, rnd.randrange(1, big_w))), rnd.randrange(1, 14)
    x = rnd.randrange(-70, s.w + 20) if rnd.random() < .8 else rnd.choice((-300, -8 * w // s.bpp, s.w - 1, s.w, 0, -1, 700))
    y = rnd.randrange(0, min(256, s.h + 10))
    f = rnd.random() < .3
    if f:
        y = rnd.randrange(-20, 100)
    mode = rnd.randrange(3)
    buf = bytes(rnd.randrange(256) for _ in range(w * h))
    msk = bytes(rnd.randrange(256) for _ in range(w * h))
    bus.m[SRC:SRC + w * h], bus.m[MSK:MSK + w * h] = buf, msk
    t, b, l, r = clip(s)
    bus.m[MM["r1L"]], bus.m[MM["r1H"]], bus.m[MM["r2L"]] = w, h, y & 255
    w16(min(MM["r3L"], MM["r3H"]), x & 65535)
    enter(96, 0, mode | (128 if f else 0), SRC, MSK)
    for j in range(h):
        if not t <= y + j <= b:
            continue
        for i in range(w * 8):
            xb = x * s.bpp + i
            if not l * 8 <= xb < r * 8 + 8:
                continue
            d, k = buf[j * w + (i >> 3)] >> (7 - (i & 7)) & 1, msk[j * w + (i >> 3)] >> (7 - (i & 7)) & 1
            if mode == 0 or mode == 1 and d or mode == 2 and k:
                m.put(xb, y + j, d)
    return "DM_BLIT w %d h %d x %d y %d mode %d box %s" % (w, h, x, y, mode, (t, b, l, r))


def read(s, m, big_w):
    w, h = rnd.randrange(1, big_w), rnd.randrange(1, 14)
    x, y = rnd.randrange(-70, s.w + 20), rnd.randrange(0, min(256 - h, s.h + 10))
    f = rnd.random() < .3
    if f:
        y = rnd.randrange(-20, 100)
    bus.m[SRC:SRC + w * h + 1] = b"\x5A" * (w * h + 1)
    bus.m[MM["r1L"]], bus.m[MM["r1H"]], bus.m[MM["r2L"]] = w, h, y & 255
    w16(min(MM["r3L"], MM["r3H"]), x & 65535)
    enter(99, 0, 128 if f else 0, SRC)
    what = "DM_READ w %d h %d x %d y %d" % (w, h, x, y)
    want = bytearray(w * h + 1)
    want[-1] = 0x5A
    if x < s.w:
        for j in range(h):
            for i in range(w * 8):
                xb = x * s.bpp + i
                if 0 <= y + j < s.h and 0 <= xb < s.w * s.bpp and m.bit(xb, y + j):
                    want[j * w + (i >> 3)] |= 0x80 >> (i & 7)
        if bytes(bus.m[SRC:SRC + w * h + 1]) != bytes(want):
            T.FAIL.append(what)
    return what


def scroll(s, m, big_w):
    t = rnd.randrange(s.h - 1)
    b = rnd.randrange(t, s.h)
    l = rnd.randrange(s.bpr)
    r = rnd.randrange(l, s.bpr)
    n = rnd.randrange(-20, 21)
    bus.m[MM["r2L"]], bus.m[MM["r2H"]] = t, b
    w16(min(MM["r3L"], MM["r3H"]), l * 8 // s.bpp)
    w16(min(MM["r4L"], MM["r4H"]), (r * 8 + 7) // s.bpp)
    enter(102, n & 255)
    old = bytes(m.b)
    for y in range(t, b + 1):
        for c in range(l, r + 1):
            f = y + n
            if t <= f <= b:
                m.b[y * s.bpr + c] = old[f * s.bpr + c]
            elif not big:                   # (a larger screen's: Rectangle, not here)
                m.b[y * s.bpr + c] = 255 if s.gui else 0
    return "DM_SCROLL %d-%d, bytes %d-%d, by %d" % (t, b, l, r, n)


def fill(s, m, big_w):
    t = rnd.randrange(s.h)
    b = rnd.randrange(t, min(s.h, t + 30))
    l = rnd.randrange(s.bpr)
    r = rnd.randrange(l, s.bpr)
    p = bytes(rnd.randrange(256) for _ in range(8))
    bus.m[PAT:PAT + 8] = p
    bus.m[MM["r2L"]], bus.m[MM["r2H"]] = t, b
    w16(min(MM["r3L"], MM["r3H"]), l * 8 // s.bpp)
    w16(min(MM["r4L"], MM["r4H"]), (r * 8 + 7) // s.bpp)
    enter(105, x=PAT)
    for y in range(t, b + 1):
        for c in range(l, r + 1):
            m.b[y * s.bpr + c] = p[y & 7]
    return "DM_FILL %d-%d, bytes %d-%d" % (t, b, l, r)


T.call(bus, "k_SetPattern", 1)              # solid black: what a scroll leaves
for name, w, h, bpp, gui in (("a GIME mode, 320 x 200, 4 bits a dot", 320, 200, 4, 0), ("a GIME mode, 640 x 192, 1 bit", 640, 192, 1, 0),
                             ("the GUI's 256 x 192", 256, 192, 1, 1), ("RG3, 1 bit a dot", 128, 192, 1, 0),
                             ("CG6, 2 bits a dot", 128, 192, 2, 0), ("a larger screen, 320 x 225", 320, 225, 1, 1),
                             ("a larger screen, 640 x 225", 640, 225, 1, 1)):
    print(name)
    s = S(w, h, bpp, gui, "GIME" in name)
    show(s)
    for op, n in ((blit, 150), (read, 80), (scroll, 25), (fill, 15)):
        if gui and w != 256 and op is fill:
            continue                        # (Rectangle: the driver's own)
        bad = len(T.FAIL)
        for _ in range(n):
            if big or gime:
                MODEL = S(w, h, bpp, gui)
                MODEL.b[:] = s.b
            m = MODEL if big or gime else s
            what = op(s, m, 44 if w < 640 else 70)
            same(s, what)
            if len(T.FAIL) > bad:
                break
        check("%s, %d at random" % (op.__name__, n), len(T.FAIL) == bad)
print("DM_COLOR")
DOTS = """0000000000000000 8800220088002200 55AA11AA55AA44AA AA55AA55AA55AA55 8844221188442211 FF000000FF000000
33CC33CC33CC33CC 77DD77DD77DD77DD FF808080FF080808 9999999999999999 77BBDDEE77BBDDEE FFDDFF77FFDDFF77
3366CC993366CC99 FF00FF00FF00FF00 FFFFFFFFFF7FFFF7 FFFFFFFFFFFFFFFF""".split()      # (context/color-numbers.md)
s = S(256, 192, 1, 1)
show(s)
for n in list(range(16)) + [0x80, 0x81, 0x82, 0x83]:
    for line in (0, 1):
        t = 3 + n % 16 * 8
        bus.m[MM["r2L"]], bus.m[MM["r2H"]] = t, t if line else t + 9
        w16(min(MM["r3L"], MM["r3H"]), 40)
        w16(min(MM["r4L"], MM["r4H"]), 87)
        enter(126, n, line)
        c = {0x80: 0, 0x81: 15, 0x82: 7, 0x83: 0}.get(n, n)
        c = c if not line or c == 15 else 0 if c < 7 else 3
        for y in range(t, t + (1 if line else 10)):
            for x in range(5, 11):
                s.b[y * 32 + x] = 255 ^ bytes.fromhex(DOTS[c])[y & 7]
        same(s, "DM_COLOR %X, %s" % (n, "line" if line else "area"))
check("2 colours: areas in dots, lines, roles", not T.FAIL)
s = S(320, 225, 1, 1)
show(s)
calls.clear()
for n in (0, 6, 15, 0x80, 0x81, 0x82, 0x83):
    enter(126, n, 0)
check("16 colours: the driver's D3_FILL", calls == [("fill", v) for v in (0, 6, 15, 6, 0, 7, 8)])
calls.clear()
for ink, back in ((0, 6), (4, 0xFFFF), (0x81, 0x80), (0x82, 15)):
    enter(126, ink, 2, back)
check("16 colours: the text's, D3_TEXT", calls == [("text", 0, 6), ("text", 4, 255), ("text", 0, 6), ("text", 7, 15)])
show(S(256, 192, 1, 1))
got = []
for ink, back in ((0, 15), (0, 6), (15, 0), (0x81, 0x80), (0x82, 15), (4, 0xFFFF), (15, 0xFFFF), (0, 7), (15, 8)):
    enter(126, ink, 2, back)
    got.append(bus.m[0xB8] >> 5 & 1)
check("2 colours: SET_REVERSE where it is dark behind it %s" % got, got == [0, 1, 1, 1, 0, 0, 1, 0, 1])
kept = bytes(bus.m[SCR:SCR + 6144])
for b in (3, 4, 9, 255):                                     # (until they are built: refused, with a reason)
    before = len(T.FAIL)
    enter(126, 4, b, 0x1234)
    err = T.LAST
    del T.FAIL[before:]
    if not (err.cc & 1 and err.x == 17 and bytes(bus.m[SCR:SCR + 6144]) == kept):
        T.FAIL.append("DM_COLOR with B = %d: carry %d, X = %d" % (b, err.cc & 1, err.x))
check("whole-byte copies in a GIME mode: straight to the driver (%d)" % vidmap.quick, vidmap.quick > 5)
check("any other B: carry set, INV_PARAM, nothing drawn", not T.FAIL)
# DM_FLIP (2026-12-30): the driver's DvFlip in a GIME mode; else refused, X = INV_PARAM. Two screens in a VDG
# mode (DM_FULL, B + $80): refused before anything is touched
s = S(320, 225, 4, 0, True)
show(s)
vidmap.flips = 0
enter(117)
check("DM_FLIP in a GIME mode: the driver's", vidmap.flips == 1 and not T.LAST.cc & 1)
show(S(256, 192, 1, 1))
for call, a, b in ((117, 0, 0), (108, 0, 0x80), (108, 3, 0x81)):
    before = len(T.FAIL)
    enter(call, a, b)
    del T.FAIL[before:]
    check("call %d, A = %d, B = $%02X: carry set, INV_PARAM" % (call, a, b),
          T.LAST.cc & 1 and T.LAST.x == 17 and bus.m[MM["vidFull"]] == 0)
if T.FAIL:
    print("\n".join(T.FAIL[:12]))
    print("test_dispcalls: %d failed" % len(T.FAIL)); sys.exit(1)
print("test_dispcalls: all passed.")
