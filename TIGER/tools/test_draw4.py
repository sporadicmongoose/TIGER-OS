#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_draw4.py - the Color Computer 3's 640 x 225 x 4 drawing
(drivers/draw4.asm: draw3.asm built for two bits a dot) on the 6809
simulator. Two parts:
  the same random calls on it and on the 320 x 225 x 16 screen, which
  test_draw3.py checks: in black, cyan, white and orange both must show the
  same dots and give the same answers (one half without colours, as inverted
  cyan is another colour there);
  all 16 colours against a plain model made from the table in
  include/inks4.inc's comments: areas, lines, tints, grey, rows of colours.

    test_draw4.py [CALLS] [SEED]"""
import random, re, sys
import test_draw3 as T
SYM, B = T.SYM, T.B
W, H = 640, 225
TO16 = (0, 3, 15, 6)
CELL = {}
for line in open(B + "/../../include/inks4.inc"):
    for n, c in re.findall(r"(\d+): (\d{4})", line) if line.startswith(";") else []: CELL[int(n)] = [int(d) for d in c]
assert len(CELL) == 16
SOL = [0, 0, 0, 1, 0, 0, 3, None, None, 1, 2, 2, 3, 2, 2, 2]


def mix(n, x, y):                                            # top left, bottom right, top right, bottom left
    return CELL[n][(0, 2, 3, 1)[(y & 1) * 2 + (x & 1)]]


def fail(*a):
    print("test_draw4:", *a)
    sys.exit(1)


def dots4(p):
    return [p[i >> 2] >> (6 - 2 * (i & 3)) & 3 for i in range(W * H)]


def same(R, calls, colours):
    a, b = T.Machine(B + "/draw3.bin"), T.Machine(B + "/draw4.bin")
    b.bus.ext[T.SB * 8192:(T.SB + 5) * 8192] = b"\xAA" * 40960
    for m in (a, b): m.bus.m[0x40B] = 4                      # (four blocks for what is covered, so that none is lost)
    S = R.choice((0, 8, 160, 248, 320))
    for m, s in ((a, 0), (b, S)): m.w("rightMargin", 300 + s)
    kinds = ["rect", "rect", "hline", "vline", "frame", "text", "text", "text", "bmp", "clip", "put", "get", "copy", "keep", "prot", "ptr", "icon",
             "test", "iline" if not colours else "rect", "point"] + (["fill", "colour", "cput", "cget"] if colours else ["inv", "inv"])
    held = v0 = t0 = b0 = 0
    top = []                                                 # what is kept: a protected box lies over its last one
    for n in range(calls):
        k = R.choice(kinds)
        t, bt, l, r = T.rbox(R)
        if k == "keep": bt = min(bt, t + 60)                 # (16 colours take twice the room: more would be lost there only)
        v, v2 = R.randrange(256), R.randrange(256)
        if k == "prot" and top:
            t, bt, l, r = top[-1]
        if k == "keep" and held < 3 and v & 1: top.append((t, bt, l, r))
        elif k == "keep" and top: top.pop()
        data = bytes(R.randrange(256) for _ in range(400))
        if k == "cput": data = bytes(R.choice(TO16) << 4 | R.choice(TO16) for _ in range(400))
        c0, c1 = R.choice(TO16), R.choice(TO16)
        ans = []
        for m, s in ((a, 0), (b, S)):
            M, out = m.bus.m, None
            M[0x6000:0x6000 + 400] = data
            box = lambda: m.box(t, bt, l + s, r + s)
            if k == "rect": m.call("SetPattern", v % 33); box(); m.call("Rectangle")
            elif k == "fill": box(); m.call(0x41A, a=c0)
            elif k == "inv": box(); m.call("InvertRectangle")
            elif k == "frame": box(); m.call("FrameRectangle", a=v)
            elif k in ("hline", "iline"):
                m.w("r3", l + s); m.w("r4", r + s); M[SYM["r11L"]] = t
                m.call("HorizontalLine" if k == "hline" else "InvertLine", a=v)
            elif k == "vline":
                M[SYM["r3L"]], M[SYM["r3H"]] = t, bt
                m.w("r4", l + s); m.call("VerticalLine", a=v)
            elif k == "text":
                q = bytes(32 + c % 95 for c in data[:1 + v % 20]) + b"\0"
                M[0x6000:0x6000 + len(q)] = q
                M[SYM["currentMode"]] = v2 & 0x78 if v2 & 1 else 0
                m.w("r11", l + s); M[SYM["r1H"]] = t; m.w("r0", 0x6000); m.call("PutString")
                M[SYM["currentMode"]] = 0
                out = M[SYM["r11"]] * 256 + M[SYM["r11"] + 1] - s
            elif k == "colour": m.call(0x41D, a=c0, b=c1 | (v2 & 0x80))
            elif k in ("bmp", "clip"):
                w = min(1 + v % 7, 40 - l // 8); h = 1 + v2 % 25
                q = bytearray()
                while len(q) < 320: q += bytes([0x80 + 80]) + data[:80]
                M[0x6000:0x6000 + len(q)] = q
                m.w("r0", 0x6000); M[SYM["r1L"]], M[SYM["r1H"]] = (l + s) // 8, t
                M[SYM["r2L"]], M[SYM["r2H"]] = w, h
                if k == "clip": m.w("r11", (v2 % 3) * 256 + v % 3); m.w("r12", v % min(4, h))
                m.call("BitmapUp" if k == "bmp" else "BitmapClip")
            elif k in ("cput", "cget"):
                c = min(l + v, 319) - l
                m.call(0x426 if k == "cput" else 0x423, a=t, b=c, x=l + s, y=0x6000)
                out = bytearray(M[0x6000:0x6000 + 400])
                if k == "cget" and not c & 1: out[c // 2] |= 15
            elif k == "icon":
                p = SYM["spr_pos"]; q = l + s
                if l > 288: continue                         # (cut at 320 there)
                M[p + 3], M[p + 4], M[p + 5] = q >> 8, q & 255, t
                M[SYM["spr_data"]:SYM["spr_data"] + 63] = data[:63]
                m.call("spr_draw"); out = m.pic(); m.call("spr_restore")
            elif k in ("put", "get"):
                g = l // 8; c = 1 + v % (40 - g)
                m.call(0x411 if k == "put" else 0x414, a=t, b=g + s // 8, x=c, y=0x6000, u=0x6100)
                out = bytes(M[0x6000:0x6000 + 50])
            elif k == "copy":
                g = l // 8; c = 1 + v % (40 - g)
                m.call(0x417, a=t, b=g + s // 8, x=c, y=v2 % H)
            elif k == "keep":
                if held < 3 and v & 1: box(); m.call("sv_push", a=0)
                elif held: m.call("sv_pop")
            elif k == "prot":
                M[SYM["ov_on"]] = v & 1
                M[SYM["ov_top"]], M[SYM["ov_bot"]] = t, bt
                M[SYM["ov_c0"]], M[SYM["ov_c1"]] = (l + s) // 8, (r + s) // 8
                M[SYM["ov_lm"]] = (0xFF << (8 - l % 8) & 0xFF) if l % 8 else 0
                M[SYM["ov_rm"]] = 0
            elif k == "ptr":
                if not 8 < l < 300: continue
                m.w("mouseXPos", l + s); M[SYM["mouseYPos"]] = min(t, 224)
                m.call("m_draw"); M[SYM["m_drawn"]] = 1; out = m.pic()
            elif k in ("test", "point"):
                m.w("r3", l + s); M[SYM["r11L"]] = t; m.w("g_x0", l + s); m.w("g_y0", t); M[SYM["g_col"]] = v & 1
                c = m.call("TestPoint" if k == "test" else "g_plot")
                out = c.cc & 1 if k == "test" and (not (v0 and t0 <= t <= b0) or M[T.UK]) else None
            if k in ("cget", "get") and v0 and t0 <= t <= b0 and not M[T.UK]: out = None   # (covered, nothing kept: anything)
            if M[SYM["m_drawn"]] and k != "ptr": m.call("m_restore"); M[SYM["m_drawn"]] = 0
            ans.append(out)
        if k == "prot": v0, t0, b0 = v & 1, t, bt
        if k == "keep":
            v0 = a.bus.m[SYM["ov_on"]] = b.bus.m[SYM["ov_on"]] = 0
            held += 1 if held < 3 and v & 1 else (-1 if held else 0)
        where = "call %d, %s at %s v=%d,%d, %d to the right" % (n, k, (t, bt, l, r), v, v2, S)

        def cmp(p, q):
            d = dots4(q)
            for y in range(H):
                x16 = [c for z in p[y * 160:y * 160 + 160] for c in (z >> 4, z & 15)]
                row = [TO16[c] for c in d[y * W:y * W + W]]
                if row[S:S + 320] != x16 or any(c != 15 for c in row[:S] + row[S + 320:]):
                    x = next((i for i in range(320) if row[S + i] != x16[i]), None)
                    fail(where, ": row %d, dot %s: %s, not %s" % (y, x, x is not None and row[S + x], x is not None and x16[x]))
        if k in ("icon", "ptr") and ans and ans[0] is not None: cmp(*ans)
        elif ans and ans[0] != ans[-1]: fail(where, ": answers", ans)
        cmp(a.pic(), b.pic())


def colours(R, calls):
    m = T.Machine(B + "/draw4.bin")
    p = [R.randrange(4) for _ in range(W * H)]
    m.bus.ext[T.SB * 8192:T.SB * 8192 + 36000] = bytes(p[i] << 6 | p[i + 1] << 4 | p[i + 2] << 2 | p[i + 3] for i in range(0, W * H, 4))
    for n in range(calls):
        t = R.randrange(H); b = min(H - 1, t + R.choice((0, 0, 1, 5, 40)))
        l = R.randrange(W); r = min(W - 1, l + R.choice((0, 0, 1, 2, 3, 5, 6, 7, 9, 13, 30, 100, 255, 400, 639)))
        k, c = R.choice(("fill", "fill", "or", "grey", "cput", "cget", "inv", "copy")), R.randrange(16)
        data = bytes(R.randrange(256) for _ in range(200))
        m.bus.m[0x6000:0x6000 + 200] = data
        m.box(t, b, l, r)
        got = None
        if k == "fill":
            m.call(0x41A, a=c)
            line = t == b or l == r
            for y in range(t, b + 1):
                for x in range(l, r + 1):
                    p[y * W + x] = mix(c, x, y) if not line else SOL[c] if c not in (7, 8) else 2 if (x + y) & 1 else 0
        elif k in ("or", "grey"):
            m.call(0x420 if k == "or" else 0x40E, a=c)
            for y in range(t, b + 1):
                for x in range(l, r + 1):
                    if p[y * W + x] == 0:
                        p[y * W + x] = mix(c, x, y) if k == "or" else 2 if x & 3 == (3 if y & 1 else 1) else 0
        elif k == "inv":
            m.call("InvertRectangle")
            for y in range(t, b + 1):
                for x in range(l, r + 1): p[y * W + x] ^= 2
        elif k == "copy":
            u = R.randrange(H); g = l // 8; c = 1 + R.randrange(80 - g)
            m.call(0x417, a=t, b=g, x=c, y=u)
            p[t * W + g * 8:t * W + (g + c) * 8] = p[u * W + g * 8:u * W + (g + c) * 8]
        else:
            c = min(R.randrange(256), W - 1 - l)
            m.call(0x426 if k == "cput" else 0x423, a=t, b=c, x=l, y=0x6000)
            now = m.bus.m[0x6000:0x6000 + 200]
            nib = lambda d, x: d[x // 2] >> (0 if x & 1 else 4) & 15
            for x in range(c + 1):
                if k == "cput": p[t * W + l + x] = mix(nib(data, x), l + x, t)
                elif nib(now, x) != TO16[p[t * W + l + x]]: fail("colours, call %d: cget row %d, dots %d on: dot %d" % (n, t, l, x))
            if now[c // 2 + 1:] != data[c // 2 + 1:]: fail("colours, call %d: %s past its buffer" % (n, k))
        g = dots4(m.pic())
        if g != p:
            i = next(i for i in range(W * H) if g[i] != p[i])
            fail("colours, call %d, %s %d in %s: row %d, dot %d is %d, not %d" % (n, k, c, (t, b, l, r), i // W, i % W, g[i], p[i]))


def main():
    calls = int(sys.argv[1]) if len(sys.argv) > 1 else 200
    R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    colours(R, calls)
    same(R, calls, 1)
    same(R, calls, 0)
    print("test_draw4: 3 x %d calls, the same dots" % calls)


main()
