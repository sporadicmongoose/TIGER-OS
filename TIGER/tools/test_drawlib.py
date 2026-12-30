#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_drawlib.py - the Draw Library (apps/drawlib.asm, include/draw.inc) in
sim6809 with the real Kernal image, 256 x 192: random boxes, outlines, lines,
polygons, ellipses, parts of them, text and numbers, with random origins, clip
boxes, line widths, black, white and inverted, compared dot by dot with a model
written here from X11's rules. DM_COLOR is answered here.
  test_drawlib.py [CALLS] [SEED] [64]
64: the one without pictures (apps/draw64.asm); else both, one after the other"""
import os
import random
import re
import subprocess
import sys
import tempfile
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_src = open(os.path.join(HERE, "test_snap.py")).read()
_src = _src[:_src.index("rnd = random.Random(682)")]          # its helpers only
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(_src, T.__file__, "exec"), T.__dict__)
SYM, MM = T.SYM, T.MM
ROOT = os.path.join(HERE, "..")
SMALL = sys.argv[3:] == ["64"]
raw = os.path.join(tempfile.mkdtemp(), "dl.raw")
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "apps", "-DTARGET=2", "--format=raw", "--list=" + raw[:-3] + "lst", "-o", raw,
                "apps/draw64.asm" if SMALL else "apps/drawlib.asm"], cwd=ROOT, check=True)
L = {}
for line in open(raw[:-3] + "lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in L:
        L[m.group(2)] = int(m.group(1), 16)
API = {}
for f in ("geosapi.inc", "geosvars.inc"):
    for line in open(os.path.join(ROOT, "build/coco2", f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
        if m:
            API.setdefault(m.group(1), int(m.group(2), 16))
LIB, FRAMES, GC, ARG, PT, TKIX, W, H = 0x4000, (0x3000, 0x3800), 0x7000, 0x7100, 0x70F0, 0x91FE, 256, 192
INIT, LINES, SEGS, RECTS, FILL, POLY, ARCS, FARCS, TEXT, WIDTH, COPY, IMAGE, CLEAR, NEWPIC, FREEPIC, NUMBER = range(16)
bus = T.Bus()
code = open(raw, "rb").read()
bus.m[LIB:LIB + 0x2000] = b"\xFF" * 0x2000              # (what is after a module is not 0 on a real machine)
bus.m[LIB:LIB + len(code)] = code
END = LIB + len(code) + 34 * 12 + 34 * 2 + 34 * 4
assert END <= GC, "no room"
bus.m[MM["scrWidth"]], bus.m[MM["scrWidth"] + 1], bus.m[MM["scrHeight"]] = 1, 0, 192
T.call(bus, "sv_init")
sf = open(os.path.join(ROOT, "build/coco2/tiger8.bin"), "rb").read()
bus.m[MM["SYSFONT"]:MM["SYSFONT"] + len(sf)] = sf
T.call(bus, "k_UseSystemFont")
bad, cycles = [], {}


def w16(a, v):
    bus.m[a], bus.m[a + 1] = v >> 8 & 255, v & 255


# virtual memory: pages of 2K, one mapped at a time, at one of two places
# in turn; r0-r15 spoilt, as a drive's driver may
VMEM, MAPPED, TURN = {}, [], [0]


def vm_alloc(c):
    assert c.a & 0x80 and 1 <= c.a & 0x7F <= 64
    h = next((i for i in range(16) if i not in VMEM), None)
    if VMFULL[0] or h is None:
        c.x, c.cc = 3, c.cc | 1
        return
    VMEM[h] = [bytearray(R.randrange(256) for _ in range(2048)) for _ in range(c.a & 0x7F)]
    c.a, c.cc = h, c.cc & ~1


def vm_spoil(c):
    bus.m[MM["r0"]:MM["r0"] + 32] = bytes(R.randrange(256) for _ in range(32))
    c.b ^= 0x55 if c.pc != API["VMMap"] else 0


def vm_map(c):
    if c.a not in VMEM or c.b >= len(VMEM[c.a]):
        c.x, c.cc = 0x26, c.cc | 1
        return
    assert not MAPPED, "two pages mapped"
    TURN[0] ^= 1
    f = FRAMES[TURN[0]]
    bus.m[f:f + 2048] = VMEM[c.a][c.b]
    MAPPED.append((c.a, c.b, f))
    c.y, c.x, c.cc = f, 0, c.cc & ~1
    vm_spoil(c)


def vm_unmap(c):
    h, p, f = MAPPED.pop()
    assert (h, p) == (c.a, c.b)
    if c.x:
        VMEM[h][p][:] = bus.m[f:f + 2048]
    bus.m[f:f + 2048] = bytes(R.randrange(256) for _ in range(2048))
    vm_spoil(c)
    c.cc &= ~1


def vm_free(c):
    del VMEM[c.a]
    c.cc &= ~1


# the pool: one piece at a time, for the strip that text goes into a picture by
STRIP, POOL, LEAKS = 0x6000, [], []


def mm_get(c):
    n = c.b * 256
    c.a, c.b, c.y, c.u = (R.randrange(256) for _ in range(4))
    if VMFULL[0]:
        c.cc |= 1
        return
    assert not POOL and 0 < n <= 0xF00, "the pool: %d" % n
    POOL.append(n)
    bus.m[STRIP:STRIP + n + 256] = b"\xA5" * (n + 256)
    c.x, c.cc = STRIP, c.cc & ~1


def mm_put(c):
    n = POOL.pop()
    assert (c.x, c.b * 256) == (STRIP, n), "mm_rel"
    if bytes(bus.m[STRIP + n:STRIP + n + 256]) != b"\xA5" * 256:
        LEAKS.append("past the strip")


VMFULL = [0]
VMC = {API["VMAlloc"]: vm_alloc, API["VMMap"]: vm_map, API["VMUnmap"]: vm_unmap, API["VMFree"]: vm_free,
       SYM["mm_alloc"]: mm_get, SYM["mm_rel"]: mm_put}


def r16(a):
    v = bus.m[a] << 8 | bus.m[a + 1]
    return v - 65536 if v & 0x8000 else v


BIG = [bytearray(320) for _ in range(225)]      # a screen with colours


def dm(cpu, n):
    """DM_BLIT, DM_READ by displib.inc"""
    bpr, h, x0, y0 = bus.m[MM["r1"] + 1], bus.m[MM["r1"]], r16(MM["r3"]), bus.m[MM["r2"] + 1]
    if n == 99 and cpu.b not in (0, 128) or n == 96 and cpu.b & 127 > 2 or r16(MM["r5"]):
        raise SystemExit("DM: B or r5")
    if cpu.b & 128 and y0 > 127:
        y0 -= 256
    for y in range(h):
        for x in range(bpr * 8):
            at, bit, k = cpu.x + y * bpr + (x >> 3), 0x80 >> (x & 7), y * bpr + (x >> 3)
            xx, yy = x0 + x, y0 + y
            on = 0 <= xx < W and 0 <= yy < H
            sa, sb = 0x400 + yy * 32 + (xx >> 3), 0x80 >> (xx & 7)
            if n == 99:
                black = on and not bus.m[sa] & sb
                bus.m[at] = bus.m[at] & ~bit | (bit if black else 0)
            elif on:
                v = bus.m[at] & bit
                if cpu.b & 127 == 1 and not v or cpu.b & 127 == 2 and not bus.m[cpu.u + k] & bit:
                    continue
                bus.m[sa] = bus.m[sa] & ~sb | (0 if v else sb)


def run(pc, a=0, b=0, x=0, y=0, u=0):
    cpu = T.CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.s = 0, a, b, x, y, u, 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xFF, 0x1D
    cpu.pc = pc
    for _ in range(60000000):
        if cpu.pc == 0xFF1D:
            return cpu
        if cpu.pc in (0x423, 0x426):                # D3_CGET, D3_CPUT: include/draw3.inc
            assert cpu.a < 225 and cpu.x + cpu.b < len(BIG[0]), "past the screen"
            for i in range(cpu.b + 1):
                q, sh = cpu.y + (i >> 1), 0 if i & 1 else 4
                if cpu.pc == 0x423:
                    bus.m[q] = bus.m[q] & 0xF0 >> sh | BIG[cpu.a][cpu.x + i] << sh
                else:
                    BIG[cpu.a][cpu.x + i] = bus.m[q] >> sh & 15
            cpu.pc = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
            cpu.s += 2
            continue
        if cpu.pc == API["IOCall"]:                 # DM_COLOR: any colour as black, noted
            r = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
            if bus.m[r] in (96, 99):
                dm(cpu, bus.m[r])
                cpu.s += 2
                cpu.pc = r + 1
                cpu.cc &= ~1
                continue
            assert bus.m[r] == 126, "IOCall %d" % bus.m[r]
            cpu.s += 2
            cpu.pc = r + 1
            if cpu.b == 2:
                k = cpu.x & 255 if cpu.x & 0x8000 == 0 else cpu.a ^ 15
                bus.m[0xB8] = bus.m[0xB8] & 0xDF | (0 if k == 7 or k > 8 else 0x20)
            if cpu.b == 0:
                t, bt = bus.m[MM["r2"] + 1], bus.m[MM["r2"]]
                for yy in range(t, bt + 1):
                    for xx in range(r16(MM["r3"]), r16(MM["r4"]) + 1):
                        bus.m[0x400 + yy * 32 + (xx >> 3)] &= ~(0x80 >> (xx & 7))
            cpu.cc &= ~1
            continue
        if cpu.pc in VMC:
            VMC[cpu.pc](cpu)
            cpu.pc = bus.m[cpu.s] << 8 | bus.m[cpu.s + 1]
            cpu.s += 2
            continue
        cpu.step()
    raise SystemExit("did not return")


def lib(n, a=0, b=0, x=0, y=0, out=0):
    bus.m[TKIX] = n
    keep = bytes(bus.m[MM["r0"]:MM["r0"] + 32]) + bytes(bus.m[0xB8:0xBF])
    cpu = run(LIB + L["dl_main"], a, b, x, y, GC)
    if bytes(bus.m[MM["r0"]:MM["r0"] + 32]) + bytes(bus.m[0xB8:0xBF]) != keep:
        bad.append("call %d: r0-r15 or the text's settings changed" % n)
    if n != WIDTH and not out and (cpu.a, cpu.b, cpu.x if not cpu.cc & 1 else x, cpu.y, cpu.u) != (a, b, x, y, GC):
        bad.append("call %d: registers" % n)
    return cpu


def gc(func=3, fg=0, bg=255, lw=1, ox=0, oy=0, l=0, r=W - 1, t=0, b=H - 1, font=0, style=0):
    bus.m[GC:GC + 6] = bytes((22, func, fg, bg, lw, 0))
    for i, v in enumerate((ox, oy, l, r, t, b, font)):
        w16(GC + 6 + 2 * i, v)
    bus.m[GC + 20], bus.m[GC + 21] = style, 0


class P:                                            # the model: 1 = black
    def __init__(s):
        s.p = [bytearray(W) for _ in range(H)]

    def box(s, x0, y0, x1, y1):
        g = s.g
        for y in range(max(y0, g["t"], 0), min(y1, g["b"], H - 1) + 1):
            for x in range(max(x0, g["l"], 0), min(x1, g["r"], W - 1) + 1):
                s.p[y][x] = s.p[y][x] ^ 1 if g["func"] == 10 else (0 if s.col == 15 else 1)

    def line(s, x0, y0, x1, y1, lw):
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx, sy = (1 if x1 >= x0 else -1), (1 if y1 >= y0 else -1)
        a, b = lw // 2, lw - 1 - lw // 2
        steep = dy > dx
        da, db = (dy, dx) if steep else (dx, dy)
        x, y, e, st, runs = x0, y0, da // 2, (x0, y0), []
        for i in range(da + 1):
            if i == da:
                runs.append((st, (x, y)))
                break
            e -= db
            turn = e < 0
            if turn:
                e += da
                runs.append((st, (x, y)))
            if steep:
                y += sy
                x += sx if turn else 0
            else:
                x += sx
                y += sy if turn else 0
            if turn:
                st = (x, y)
        for (p, q), (u, v) in runs:
            s.box(min(p, u) - a, min(q, v) - a, max(p, u) + b, max(q, v) + b)

    def poly(s, pts):
        n = len(pts)
        for y in range(max(0, s.g["t"]), min(H - 1, s.g["b"]) + 1):
            xs = []
            for i in range(n):
                (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
                if y0 > y1:
                    x0, y0, x1, y1 = x1, y1, x0, y0
                if y0 <= y < y1:
                    xs.append(-((-(x0 * (y1 - y0) + (y - y0) * (x1 - x0))) // (y1 - y0)))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                s.box(a, y, b - 1, y)

    @staticmethod
    def lo(w, h, v):
        c = abs(2 * v + 1 - h)
        n, q = (h * h - c * c) << 16, 0
        q = int(n ** .5)
        while q * q > n:
            q -= 1
        while (q + 1) * (q + 1) <= n:
            q += 1
        return (max(0, w - (w * q >> 8) // h)) // 2

    def arc(s, x, y, w, h, lw):
        for v in range(h):
            lo = s.lo(w, h, v)
            if lw and lw <= v < h - lw and w > 2 * lw:
                li = lw + s.lo(w - 2 * lw, h - 2 * lw, v - lw)
                e = max(li - 1, lo)
                s.box(x + lo, y + v, x + e, y + v)
                s.box(x + w - 1 - e, y + v, x + w - 1 - lo, y + v)
            else:
                s.box(x + lo, y + v, x + w - 1 - lo, y + v)


def pack(p):
    return bytes(255 ^ int("".join("01"[v] for v in row[i:i + 8]), 2) for row in p.p for i in range(0, W, 8))


def put(vals, a=ARG):
    for i, v in enumerate(vals):
        w16(a + 2 * i, v)


calls = int(sys.argv[1]) if len(sys.argv) > 1 else 300
R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
M = P()
bus.m[0x400:0x1C00] = b"\xFF" * 6144
m = bus.m
lib(INIT)
if bytes(m[GC:GC + 22]) != bytes((22, 3, 0, 255, 1, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 0, 0, 191, 0, 0, 0, 0)):
    bad.append("DR_INIT")
rc = lambda: R.choice((R.randrange(-40, W + 40), R.randrange(W)))
ry = lambda: R.choice((R.randrange(-40, H + 40), R.randrange(H)))
for n in range(calls):
    ox, oy = R.choice(((0, 0), (R.randrange(-60, 60), R.randrange(-60, 60))))
    l, t = R.choice(((0, 0), (R.randrange(-5, 150), R.randrange(-5, 120))))
    r, b = R.choice(((W - 1, H - 1), (l + R.randrange(-3, 150), t + R.randrange(-3, 120))))
    g = dict(func=R.choice((3, 3, 10)), fg=R.choice((0, 0, 15, 4)), bg=R.choice((255, 0, 15)), lw=R.choice((1, 1, 0, 2, 3, 5)),
             ox=ox, oy=oy, l=l, r=r, t=t, b=b)
    gc(**g)
    M.g, M.col = g, g["fg"]
    lw = max(1, g["lw"])
    k = R.choice((LINES, LINES, SEGS, RECTS, FILL, CLEAR, POLY, POLY, ARCS, FARCS, COPY, IMAGE, IMAGE))
    if k == COPY:
        g["func"] = 3
        gc(**g)
    c = R.randrange(1, 4)
    if k in (FILL, CLEAR, RECTS):
        bx = [(rc(), ry(), R.randrange(0, 120), R.randrange(0, 90)) for _ in range(c)]
        put(sum(bx, ()))
        if k == CLEAR:
            M.g = dict(g, func=3)
            M.col = 15 if g["bg"] == 255 else g["bg"]
        for x, y, w, h in bx:
            x, y = x + ox, y + oy
            if not w or not h:
                continue
            if k != RECTS or w - 1 < 2 * lw or h - 1 < 2 * lw:
                M.box(x, y, x + w - 1, y + h - 1)
            else:
                M.box(x, y, x + w - 1, y + lw - 1)
                M.box(x, y + h - lw, x + w - 1, y + h - 1)
                M.box(x, y + lw, x + lw - 1, y + h - 1 - lw)
                M.box(x + w - lw, y + lw, x + w - 1, y + h - 1 - lw)
    elif k in (LINES, SEGS):
        pts = [(rc(), ry()) for _ in range(c * 2)]
        if R.random() < .3:
            pts[1] = R.choice(((pts[0][0], pts[1][1]), (pts[1][0], pts[0][1]), pts[0]))
        put(sum(pts, ()))
        q = [(x + ox, y + oy) for x, y in pts]
        if k == SEGS:
            for i in range(c):
                M.line(*q[2 * i], *q[2 * i + 1], lw)
        else:
            c = len(q)
            for i in range(c - 1):
                M.line(*q[i], *q[i + 1], lw)
                if g["func"] == 10 and i < c - 2:
                    M.line(*q[i + 1], *q[i + 1], lw)
    elif k == POLY:
        c = R.choice((3, 4, 5, 8, 20, 34, 2))
        pts = [(rc(), ry()) for _ in range(c)]
        put(sum(pts, ()))
        if c > 2:
            M.poly([(x + ox, y + oy) for x, y in pts])
    elif k == COPY:
        c, (sx, sy, w, h) = 1, (rc(), ry(), R.randrange(0, 150), R.randrange(0, 70))
        dx, dy = R.choice(((rc(), ry()), (sx - ox + R.randrange(-12, 12), sy - oy + R.randrange(-12, 12))))
        m[ARG] = 0
        put((sx, sy, w, h, dx, dy), ARG + 1)
        old = [bytes(q) for q in M.p]
        for y in range(h):
            for x in range(w):
                if 0 <= sx + x < W and 0 <= sy + y < H:
                    M.col = 0 if old[sy + y][sx + x] else 15
                    M.box(dx + ox + x, dy + oy + y, dx + ox + x, dy + oy + y)
    elif k == IMAGE:
        c, (x0, y0, w, h) = 1, (rc(), ry(), R.randrange(0, 90), R.randrange(0, 40))
        bpr = (w + 7) // 8 + R.randrange(0, 2)
        data = bytes(R.choice((0, 255, R.randrange(256))) for _ in range(bpr * h))
        m[0x7200:0x7200 + len(data)] = data
        put((0x7200, bpr, x0, y0, w, h))
        for y in range(h):
            for x in range(w):
                on = data[y * bpr + (x >> 3)] & 0x80 >> (x & 7)
                if on or g["bg"] != 255 and g["func"] == 3:
                    M.col = g["fg"] if on else g["bg"]
                    M.box(x0 + ox + x, y0 + oy + y, x0 + ox + x, y0 + oy + y)
    else:
        c, a = 1, (rc(), ry(), R.randrange(0, 200), R.choice((R.randrange(0, 150), 255, 1, 2)))
        put(a)
        m[ARG + 8], m[ARG + 9] = 0, 0
        if a[2] and a[3]:
            M.arc(a[0] + ox, a[1] + oy, a[2], a[3], lw if k == ARCS else 0)
    cpu = lib(k, b=c, x=ARG, y=0x1234)
    cycles.setdefault(k, []).append(cpu.cycles if hasattr(cpu, "cycles") else 0)
    if cpu.cc & 1:
        bad.append("call %d (%d): carry, X = %d" % (n, k, cpu.x))
    want = pack(M)
    if bytes(m[0x400:0x1C00]) != want:
        d = [i for i in range(6144) if m[0x400 + i] != want[i]]
        bad.append("call %d (%d) %s: %d bytes differ, first row %d col %d; %s %s" % (
            n, k, g, len(d), d[0] // 32, d[0] % 32, c, [r16(ARG + 2 * i) for i in range(min(8, 2 * c + 2))]))
        break

# text: letters as the Kernal draws them, cut dot by dot at the clip box; numbers; the calls with a length
def blank():
    m[0x400:0x1C00] = b"\xFF" * 6144


def kernal_text(s, x, y, rev=0, style=0, ground=255):
    """the letters one by one as PutChar draws them, and their widths"""
    out, at = [], x
    keep = bytes(m[0xB8:0xBF])
    m[0xB8], m[0xB9], m[0xBA] = style | rev, 0, 191
    w16(0xBB, 0)
    w16(0xBD, 0x7FFF)
    for ch in s:
        w = run(API["GetCharWidth"], a=ch).a + (1 if style & 0x40 else 0) + (2 if style & 0x08 else 0)
        m[0x400:0x1C00] = bytes([ground]) * 6144
        if 0 <= at <= 255 - w + 1:
            w16(MM["r11"], at)
            m[MM["r1"]] = y
            run(API["PutChar"], a=ch)
            out.append((at, w, bytes(m[0x400:0x1C00])))
        at += w
    m[0xB8:0xBF] = keep
    return out, at - x


SAY = b"The quick brown fox, 1984."
for n in range(60):
    x, y, ox, oy = R.randrange(-30, 200), R.randrange(12, 185), R.randrange(-9, 9), R.randrange(-5, 5)
    g = dict(l=R.choice((0, 40)), r=R.choice((255, 170)), t=R.choice((0, y - 3)), b=R.choice((191, y)), ox=ox, oy=oy,
             style=R.choice((0, 0, 0x40, 0x08)), fg=R.choice((0, 15)))
    g["bg"] = R.choice((255, 255, 15 - g["fg"]))
    under = bytes(R.choice((0, 255, R.randrange(256))) for _ in range(6144))
    rev = 0x20 if g["fg"] else 0
    ln = R.choice((0, 9))
    s = SAY[:ln or None]
    let, wide = kernal_text(s, x + ox, y + oy, rev=rev, style=g["style"])
    lets = kernal_text(s, x + ox, y + oy, rev=rev, style=g["style"], ground=0)[0]
    want = bytearray(under)
    for (at, w, pic), (_, _, low) in zip(let, lets):
        for row in range(max(0, g["t"]), min(191, g["b"]) + 1):
            for x1 in range(max(at, g["l"]), min(at + w - 1, g["r"]) + 1):
                q, bit = row * 32 + (x1 >> 3), 0x80 >> (x1 & 7)
                one, two = pic[q] & bit, low[q] & bit       # on white, on black
                if one != two:                              # (not the letter's)
                    continue
                if g["bg"] == 255:                          # black if a black letter's dot, or black before
                    one = one & want[q] if not rev else one | want[q] & bit
                want[q] = want[q] & ~bit | one & bit
    m[0x400:0x1C00] = under
    gc(**g)
    m[ARG:ARG + 40] = SAY + bytes(40 - len(SAY))
    put((x, y), PT)
    cpu = lib(TEXT, b=ln, x=ARG, y=PT)
    if cpu.cc & 1 or bytes(m[0x400:0x1C00]) != bytes(want):
        bad.append("text %d %s x %d y %d" % (n, g, x, y))
    cpu = lib(WIDTH, b=ln, x=ARG, y=PT)
    if cpu.a << 8 | cpu.b != wide:
        bad.append("DR_WIDTH: %d, not %d" % (cpu.a << 8 | cpu.b, wide))
for v, fl, s, right in ((0, 0xC0, b"0", 0), (65535, 0xC0, b"65535", 0), (600, 0xC0, b"600", 0), (42, 0x80, b"00042", 0),
                        (7, 0x40 | 50, b"7", 50), (1234, 0x40 | 5, b"1234", 5)):
    _, wide = kernal_text(s, 0, 50)
    let, _ = kernal_text(s, 20 + (right - wide if right > wide else 0), 50)
    want = bytes(map(lambda *a: __import__("functools").reduce(lambda p, q: p & q, a), *[q for _, _, q in let])) if len(let) > 1 else let[0][2]
    blank()
    gc()
    put((20, 50), PT)
    cpu = lib(NUMBER, b=fl, x=v, y=PT)
    if cpu.cc & 1 or bytes(m[0x400:0x1C00]) != want:
        bad.append("DR_NUMBER %d %02X" % (v, fl))
# parts of an ellipse: four quarters filled make up nearly all of it; an arc's
# ends are where they should be
for w, h in ((100, 80), (31, 61)):
    dots = []
    for k, args in ((FARCS, [(20, 20, w, h, a, 64) for a in (0, 64, 128, 192)]), (FARCS, [(20, 20, w, h, 0, 0)]),
                    (ARCS, [(20, 20, w, h, 0, 64)]), (ARCS, [(20, 20, w, h, 64, 256 - 64)])):
        blank()
        gc()
        for i, a in enumerate(args):
            put(a[:4], ARG + 10 * i)
            m[ARG + 10 * i + 8], m[ARG + 10 * i + 9] = a[4], a[5]
        lib(k, b=len(args), x=ARG, y=PT)
        dots.append({(x, yy) for yy in range(H) for x in range(W) if not m[0x400 + yy * 32 + (x >> 3)] >> (7 - (x & 7)) & 1})
    if not (len(dots[0] ^ dots[1]) < .08 * len(dots[1]) and (20 + w - 1, 20 + (h - 1) // 2) in dots[2]
            and any((20 + (w - 1) // 2 + i, 20) in dots[2] for i in (0, 1)) and dots[2] == dots[3]):
        bad.append("parts of a %d x %d ellipse: %d of %d differ" % (w, h, len(dots[0] ^ dots[1]), len(dots[1])))
for n, want in ((40, 255),):
    cpu = lib(n, b=1, x=ARG)
    if not cpu.cc & 1 or cpu.x != want:
        bad.append("call %d: no error" % n)
bus.m[MM["scrHeight"]] = 225
for n in range(80):
    WB = (320, 640)[n & 1]                              # (more than 512 dots: three calls a row)
    w16(MM["scrWidth"], WB)
    for q in BIG:
        q[:] = bytes(R.randrange(16) for _ in range(WB))
    old = [bytes(q) for q in BIG]
    sx, sy, w, h = R.randrange(-30, WB - 20), R.randrange(-30, 220), R.choice((R.randrange(0, WB + 10), R.randrange(9))), R.randrange(0, 60)
    dx, dy = sx + R.randrange(-40, 40), sy + R.randrange(-9, 9)
    g = dict(l=R.choice((0, 33)), r=R.choice((WB - 1, WB - 50)), t=R.choice((0, 21)), b=R.choice((224, 180)), ox=5, oy=-3)
    gc(**g)
    m[ARG] = 0
    put((sx, sy, w, h, dx - 5, dy + 3), ARG + 1)
    want = [bytearray(q) for q in old]
    for y in range(h):
        for x in range(w):
            if 0 <= sx + x < WB and 0 <= sy + y < 225 and g["l"] <= dx + x <= g["r"] and g["t"] <= dy + y <= g["b"]:
                want[dy + y][dx + x] = old[sy + y][sx + x]
    if lib(COPY, x=ARG, y=PT).cc & 1 or want != BIG:
        bad.append("DR_COPY with colours %s" % ((sx, sy, w, h, dx, dy, g),))
        break
w16(MM["scrWidth"], 256)
bus.m[MM["scrHeight"]] = 192
gc(func=6)
if not lib(FILL, b=1, x=ARG).cc & 1:
    bad.append("GXF_XOR: no error")
if SMALL:                                               # no picture to be had, none to draw in or copy from
    gc()
    for k, x, want in ((NEWPIC, 40, 0x40), (FREEPIC, 0, 17)):
        cpu = lib(k, a=1, b=1, x=x, y=20)
        if not cpu.cc & 1 or cpu.x != want:
            bad.append("call %d without pictures: %d" % (k, cpu.x))
    m[ARG] = 1
    put((0, 0, 9, 9, 20, 20), ARG + 1)
    if lib(COPY, x=ARG, y=PT).x != 17:
        bad.append("a copy from a picture: no error")
    m[GC + 5] = 1
    if lib(FILL, b=1, x=ARG).x != 17:
        bad.append("GC_PIC: no error")
    gc()
# pictures in far memory: shapes and images drawn into them, copies between
# them and the screen, both kinds of screen and of picture
DOTS = [bytes.fromhex(v) for v in """0000000000000000 8800220088002200 55AA11AA55AA44AA AA55AA55AA55AA55 8844221188442211 FF000000FF000000
33CC33CC33CC33CC 77DD77DD77DD77DD FF808080FF080808 9999999999999999 77BBDDEE77BBDDEE FFDDFF77FFDDFF77
3366CC993366CC99 FF00FF00FF00FF00 FFFFFFFFFF7FFFF7 FFFFFFFFFFFFFFFF""".split()]      # (as test_dispcalls.py)


class Pic:                                              # colours, 0-15; with 1 bit 0 or 15
    def __init__(s, w, h, bits, no):
        s.w, s.h, s.bits, s.no, s.p = w, h, bits, no, [bytearray([15]) * w for _ in range(h)]

    def paint(s, x, y, col):
        if col is None:
            s.p[y][x] ^= 15
        else:
            col = {0x80: (6, 0), 0x81: (0, 15), 0x82: (7, 7), 0x83: (8, 0)}.get(col, (col, col))[s.bits == 1]
            s.p[y][x] = col if s.bits == 4 else 15 if DOTS[col][y & 7] >> (7 - (x & 7)) & 1 else 0

    def real(s):                                        # what is in the pages
        bpr = (s.w * s.bits + 7) // 8
        rpp = min(255, 2032 // bpr)
        pages, out = VMEM[s.no - 1], []
        for y in range(s.h):
            o = 16 + y % rpp * bpr
            row = pages[y // rpp][o:o + bpr]
            out.append(bytearray((row[x >> 1] >> (0 if x & 1 else 4)) & 15 if s.bits == 4 else
                                 0 if row[x >> 3] >> (7 - (x & 7)) & 1 else 15 for x in range(s.w)))
        return out


def same(p):
    a = p.real()
    for y in range(p.h):
        if a[y] != p.p[y]:
            return "row %d, dots %s" % (y, [x for x in range(p.w) if a[y][x] != p.p[y][x]][:6])


class Clip(P):                                          # the shapes' model, into a set of dots
    def __init__(s, pic, g):
        s.pic, s.g, s.col = pic, g, 0

    def box(s, x0, y0, x1, y1):
        g = s.g
        for y in range(max(y0, g["t"], 0), min(y1, g["b"], s.pic.h - 1) + 1):
            for x in range(max(x0, g["l"], 0), min(x1, g["r"], s.pic.w - 1) + 1):
                s.pic.paint(x, y, None if g["func"] == 10 else g["fg"])


def new(w, h, bits):
    cpu = lib(NEWPIC, b=bits, x=w, y=h, out=1)
    if cpu.cc & 1:
        return cpu.x
    p = Pic(w, h, bits or (1 if W2 == 256 else 4), cpu.a)
    if same(p):
        bad.append("DR_NEWPIC: not white: " + same(p))
    return p


def screen():
    if W2 > 256:
        return [bytearray(q) for q in BIG]
    return [bytearray(0 if ~m[0x400 + y * 32 + (x >> 3)] >> (7 - (x & 7)) & 1 else 15 for x in range(256)) for y in range(192)]


for W2, H2 in () if SMALL else ((256, 192), (320, 225), (640, 225)):
    w16(MM["scrWidth"], W2)
    bus.m[MM["scrHeight"]] = H2
    gc()
    for w, h, b, e in ((0, 5, 1, 17), (5, 0, 1, 17), (1024, 9, 1, 17), (9, 256, 4, 17), (9, 9, 2, 17), (1023, 255, 4, 3)):
        if new(w, h, b) != e:
            bad.append("DR_NEWPIC %s: no error" % ((w, h, b),))
    VMFULL[0] = 1
    if new(9, 9, 1) != 3:
        bad.append("DR_NEWPIC with no room: no error")
    VMFULL[0] = 0
    pics = [new(*v) for v in ((100, 60, 0), (320, 225, 4), (77, 255, 1), (600, 40, 1), (333, 33, 4), (8, 8, 1))]
    for n in range(calls // 2):
        if W2 > 256:
            for q in BIG:
                q[:] = bytes(R.randrange(16) for _ in range(W2))
        else:
            m[0x400:0x1C00] = bytes(R.randrange(256) for _ in range(6144))
        k = R.choice((LINES, RECTS, FILL, CLEAR, POLY, FARCS, IMAGE, COPY, COPY, COPY, COPY))
        p = R.choice(pics)
        ox, oy = R.randrange(-9, 9), R.randrange(-9, 9)
        g = dict(func=R.choice((3, 3, 10)), fg=R.choice(tuple(range(16)) + (0x80, 0x81, 0x82, 0x83)), bg=R.choice((255, 0, 15, 9)),
                 lw=R.choice((1, 3)), ox=ox, oy=oy, l=R.choice((0, 7)), r=R.choice((p.w - 1, p.w + 50, p.w - 9)),
                 t=R.choice((0, 5)), b=R.choice((p.h - 1, p.h + 50, p.h - 6)))
        to, frm = p, None
        if k == COPY:
            g["func"] = 3
            frm, to = R.choice(((p, p), (p, None), (None, p), (p, R.choice(pics))))
            tw, th = (to.w, to.h) if to else (W2, H2)
            g["r"], g["b"] = tw - R.choice((1, 9)), th - R.choice((1, 6))
        gc(**g)
        m[GC + 5] = to.no if to else 0
        px = lambda: R.randrange(-20, p.w + 20)
        py = lambda: R.randrange(-20, p.h + 20)
        M = Clip(p, g)
        lw, c, before = g["lw"], R.randrange(1, 4), screen()
        if k == COPY:
            fw, fh = (frm.w, frm.h) if frm else (W2, H2)
            sx, sy, w, h = R.randrange(-9, fw), R.randrange(-9, fh), R.choice((R.randrange(12), R.randrange(700))), R.randrange(50)
            dx, dy = (sx + R.randrange(-30, 30), sy + R.randrange(-9, 9)) if frm is to else (R.randrange(-9, tw), R.randrange(-9, th))
            m[ARG] = frm.no if frm else 0
            put((sx, sy, w, h, dx - ox, dy - oy), ARG + 1)
            src = [bytearray(q) for q in (frm.p if frm else before)]
            dst = to.p if to else [bytearray(q) for q in before]
            one = (to.bits if to else 1 if W2 == 256 else 4) == 1
            for y in range(h):
                for x in range(w):
                    if 0 <= sx + x < fw and 0 <= sy + y < fh and g["l"] <= dx + x <= min(g["r"], tw - 1) and g["t"] <= dy + y <= min(g["b"], th - 1):
                        v = src[sy + y][sx + x]
                        dst[dy + y][dx + x] = v if not one else 0 if v < 7 or v == 8 else 15
            if not to:
                before = dst
        elif k in (FILL, CLEAR, RECTS):
            bx = [(px(), py(), R.randrange(0, 120), R.randrange(0, 90)) for _ in range(c)]
            put(sum(bx, ()))
            if k == CLEAR:
                M.g = dict(g, func=3, fg=15 if g["bg"] == 255 else g["bg"])
            for x, y, w, h in bx:
                x, y = x + ox, y + oy
                if not w or not h:
                    continue
                if k != RECTS or w - 1 < 2 * lw or h - 1 < 2 * lw:
                    M.box(x, y, x + w - 1, y + h - 1)
                else:
                    M.box(x, y, x + w - 1, y + lw - 1)
                    M.box(x, y + h - lw, x + w - 1, y + h - 1)
                    M.box(x, y + lw, x + lw - 1, y + h - 1 - lw)
                    M.box(x + w - lw, y + lw, x + w - 1, y + h - 1 - lw)
        elif k == LINES:
            pts = [(px(), py()) for _ in range(c + 1)]
            put(sum(pts, ()))
            for i in range(c):
                M.line(pts[i][0] + ox, pts[i][1] + oy, pts[i + 1][0] + ox, pts[i + 1][1] + oy, lw)
                if g["func"] == 10 and i < c - 1:
                    M.line(pts[i + 1][0] + ox, pts[i + 1][1] + oy, pts[i + 1][0] + ox, pts[i + 1][1] + oy, lw)
            c += 1
        elif k == POLY:
            pts = [(px(), py()) for _ in range(5)]
            put(sum(pts, ()))
            c = 5
            ys = range(max(0, g["t"]), min(p.h - 1, g["b"]) + 1)
            for y in ys:
                xs = []
                for i in range(5):
                    (x0, y0), (x1, y1) = [(a + ox, b + oy) for a, b in (pts[i], pts[(i + 1) % 5])]
                    if y0 > y1:
                        x0, y0, x1, y1 = x1, y1, x0, y0
                    if y0 <= y < y1:
                        xs.append(-((-(x0 * (y1 - y0) + (y - y0) * (x1 - x0))) // (y1 - y0)))
                xs.sort()
                for a, b in zip(xs[::2], xs[1::2]):
                    M.box(a, y, b - 1, y)
        elif k == FARCS:
            c, a = 1, (px(), py(), R.randrange(1, 90), R.randrange(1, 90))
            put(a)
            m[ARG + 8], m[ARG + 9] = 0, 0
            M.arc(a[0] + ox, a[1] + oy, a[2], a[3], 0)
        elif k == IMAGE:
            w, h = R.randrange(1, 60), R.randrange(1, 30)
            data = bytes(R.randrange(256) for _ in range(8 * h))
            m[0x7200:0x7200 + len(data)] = data
            x0, y0 = px(), py()
            put((0x7200, 8, x0, y0, w, h))
            for y in range(h):
                for x in range(w):
                    at = (x0 + ox + x, y0 + oy + y)
                    if g["func"] == 3 and g["bg"] != 255:
                        M.g = dict(g, fg=g["bg"])
                        M.box(*at, *at)
                    M.g = g
                    if data[y * 8 + (x >> 3)] >> (7 - (x & 7)) & 1:
                        M.box(*at, *at)
        cpu = lib(k, b=c, x=ARG, y=PT)
        e = ["carry, X = %d" % cpu.x] if cpu.cc & 1 else []
        e += ["a page left mapped"] if MAPPED else []
        e += ["picture %d: %s" % (i, same(z)) for i, z in enumerate(pics) if (z is to or R.random() < .1) and same(z)]
        now = screen()
        if now != before:
            y = [i for i in range(len(now)) if now[i] != before[i]][0]
            e.append("the screen's row %d, dots %s" % (y, [i for i in range(W2) if now[y][i] != before[y][i]][:6]))
        if e:
            bad.append("%d wide, call %d (%d), %s -> %s, %s %s: %s" % (
                W2, n, k, frm and (frm.w, frm.bits), to and (to.w, to.bits), g, [r16(ARG + (k == COPY) + 2 * i) for i in range(6)], e))
            break
    # text: each letter as the Kernal draws it on a white and on a black screen of
    # its own, put together in the picture
    gc()
    seen = {}

    def letter(c, style):
        if (c, style) not in seen:
            keep = bytes(m[0x400:0x1C00])
            w16(MM["scrWidth"], 256)
            m[MM["scrHeight"]] = 192
            let, wide = kernal_text(bytes((c,)), 64, 64, style=style)
            at, _, pic = let[0]
            low = kernal_text(bytes((c,)), 64, 64, style=style, ground=0)[0][0][2]
            dots = [(x - 64, y - 64, y * 32 + (x >> 3), 0x80 >> (x & 7)) for y in range(40, 100) for x in range(48, 160)]
            seen[c, style] = (wide, {(x, y) for x, y, q, b in dots if not pic[q] & b},
                              {(x, y) for x, y, q, b in dots if pic[q] & b == low[q] & b})
            m[0x400:0x1C00] = keep
            w16(MM["scrWidth"], W2)
            m[MM["scrHeight"]] = H2
        return seen[c, style]

    for n in range(max(40, calls // 5)):
        p = R.choice(pics)
        ox, oy, k = R.randrange(-9, 9), R.randrange(-9, 9), R.choice((TEXT, TEXT, TEXT, NUMBER))
        style = R.choice((0, 0, 0, 0x40, 0x80, 0x08, 0x10, 0x48, 0x18))
        g = dict(func=R.choice((3, 10)), fg=R.choice((0, 0, 4, 15, 0x80)), bg=R.choice((255, 255, 15, 0, 9)), ox=ox, oy=oy,
                 l=R.choice((0, 7)), r=R.choice((p.w - 1, p.w + 50, p.w - 9)), t=R.choice((0, 5)), b=R.choice((p.h - 1, p.h - 6)), style=style)
        x, y = R.randrange(-60, p.w), R.randrange(-5, p.h + 12)
        say = b"%d" % (v := R.randrange(65536)) if k == NUMBER else bytes(R.randrange(33, 127) for _ in range(R.choice((1, 5, 30, 110))))
        if style & 0x10 and g["bg"] != 255:            # (where two strips meet, what is behind the
            say = say[:18]                              #   second covers the slant of the first's last letter)
        gc(**g)
        m[GC + 5] = p.no
        m[ARG:ARG + 120] = say + bytes(120 - len(say))
        put((x, y), PT)
        before, M = screen(), Clip(p, dict(g, func=3))
        back = Clip(p, dict(g, func=3, fg=g["bg"]))
        at = x + ox
        up, high = m[API["baselineOffset"]], m[API["curHeight"]]
        out = 1 if style & 8 else 0
        all_ = [(c, letter(c, style)) for c in say]
        ink, cells = set(), set()
        for c, (wide, dots, cell) in all_:
            box = {(a, b) for a in range(wide) for b in range(-up - out, high - up + out)}
            if not style & 0x10 and not box <= cell | dots:
                bad.append("letter %d, style %02X: its box" % (c, style))
            ink |= {(at + a, y + oy + b) for a, b in dots}
            cells |= {(at + a, y + oy + b) for a, b in box}
            at += wide
        if g["bg"] != 255:
            for a, b in cells:
                back.box(a, b, a, b)
        for a, b in ink:
            M.box(a, b, a, b)
        cpu = lib(k, b=0xC0 if k == NUMBER else len(say), x=v if k == NUMBER else ARG, y=PT)
        e = ["carry, X = %d" % cpu.x] if cpu.cc & 1 else []
        e += ["a page left mapped"] if MAPPED else []
        e += ["the strip left"] if POOL else []
        e += LEAKS
        e += [same(p)] if same(p) else []
        e += ["textTo left"] if r16(MM["textTo"]) else []
        e += ["the screen changed"] if screen() != before else []
        if e:
            bad.append("%d wide, text %d into %d (%d), %s at %d, %d %s: %s" % (W2, n, p.w, p.bits, g, x, y, say[:9], e))
            break
    gc()
    m[GC + 5] = pics[0].no
    VMFULL[0] = 1
    if lib(TEXT, b=1, x=ARG, y=PT).x != 0x40:
        bad.append("text into a picture, no memory: no error")
    VMFULL[0] = 0
    gc()
    for p in pics:
        if lib(FREEPIC, a=p.no).cc & 1 or p.no - 1 in VMEM:
            bad.append("DR_FREEPIC")
    if VMEM or MAPPED:
        bad.append("pages left")
    m[GC + 5] = pics[0].no
    if lib(FILL, b=1, x=ARG).x != 17 or lib(FREEPIC, a=pics[0].no).x != 17:
        bad.append("a picture that is gone: no error")
    gc()
w16(MM["scrWidth"], 256)
bus.m[MM["scrHeight"]] = 192
if not SMALL and subprocess.run([sys.executable, os.path.abspath(__file__), str(calls), "2", "64"]).returncode:
    bad.append("without pictures (above)")
print("test_drawlib: %s%d calls, %d bytes, %d failed" % ("without pictures, " if SMALL else "", calls, len(code), len(bad)))
for e in bad[:8]:
    print("  " + e)
sys.exit(bool(bad))
