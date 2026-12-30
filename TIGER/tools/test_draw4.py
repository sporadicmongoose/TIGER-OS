#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_draw4.py - the Color Computer 3's 640 x 225 x 4 drawing
(drivers/draw4.asm, wide640.asm), two of its dots to a place of 320, in the simulator:
  the same random calls on it and on the 320 x 225 x 16 screen, which
  test_draw3.py proves: each place must be the two inks include/inks4.inc has for
  the other's colour in that row; its colours, tints and inverting against a model
  written here; its own letters dot by dot against fonts/tiger640p.txt; THEME.
  test_draw4.py [CALLS [SEED]]"""
import os, random, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_draw3 as T
B, SYM = T.B, T.SYM
W, H = 320, T.H
for line in open(B + "/draw4.lst", errors="replace"):
    k = re.match(r"^\s*([0-9A-F]{4}) .{16} *\([^)]*\):\d+ +(sf_ix|d_dz|D3_TABS)\s", line)
    if k: SYM.setdefault(k.group(2), int(k.group(1), 16))
CELL, IN = {}, {0: 0, 1: 1, 2: 3, 3: 2}                      # (the inks as they are on this screen)
for line in open(os.path.join(B, "../../include/inks4.inc")):
    for n, c in re.findall(r"(\d+): (\d{4})", line): CELL[int(n)] = [int(q) for q in c]
SOL = [c[0] if len(set(c)) == 1 else None if n in (7, 8) else None for n, c in sorted(CELL.items())]
line = [q for q in open(os.path.join(B, "../../include/inks4.inc")) if "fcb" in q][:2]
SOL = [int(q, 16) & 3 for l in line for q in re.findall(r"\$(..)", l)]
SOL[7] = SOL[8] = None                                       # (dots)


def fail(*a): raise SystemExit("test_draw4: " + " ".join(map(str, a)))


def mix(c, y):                                               # a colour's place in row y
    q = CELL[c]                                              # (top left, bottom right, top right, bottom left)
    a, b = (q[3], q[1]) if y & 1 else (q[0], q[2])
    return IN[a] << 2 | IN[b]


def places(p): return [c for z in p for c in (z >> 4, z & 15)]


class Machine(T.Machine):
    """the 640 one, with what stays in the pool"""
    def __init__(self, wide):
        T.Machine.__init__(self, B + "/draw4.bin")
        if not wide: self.w("sf_ix", 1)                      # (as another font: two dots to one)


STAY = 0x6F00 - 61 + 211                                     # (W6_PG)
_init = T.Bus.__init__
def _bus(self, *a, **k):
    _init(self, *a, **k)
    self.m[STAY:STAY + len(WIDE)] = WIDE
    self.m[0x3800:0x3800 + len(LETTERS)] = LETTERS         # (the fonts' block, in the window)
WIDE = open(B + "/wide640.bin", "rb").read()
LETTERS = open(B + "/tiger640p.bin", "rb").read()
T.Bus.__init__ = _bus
_rd = T.CPU.rd
def _strict(self, a):                                        # PutChar has the block in the window while the Kernal
    if 0x3800 <= a < 0x3800 + len(LETTERS) and (0x0400 <= self.pc < 0x2000 or STAY <= self.pc < STAY + len(WIDE)): # draws; the driver must not read it (2026-12-30)
        raise SystemExit("test_draw4: the letters read at %04X outside PutChar" % self.pc)
    return _rd(self, a)
T.CPU.rd = _strict


def same(R, calls, colours):
    a, b = T.Machine(B + "/draw3.bin"), Machine(False)
    for m in (a, b): m.bus.m[0x40B] = 4                      # (four blocks for what is covered, so that none is lost)
    S = 0
    INKS = (0, 3, 6, 15, 1, 2, 4, 5, 9, 10, 11, 12, 13, 14, 8)       # (7: in dots)
    for m, s in ((a, 0), (b, S)): m.w("rightMargin", 319)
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
        if k == "cput": data = bytes(R.randrange(256) for _ in range(400))
        c0, c1 = R.choice((0, 3, 6, 15)), R.randrange(16)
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
                m.call(0x417, a=t, b=g + s // 8, x=c, y=v2 % (H // 2 - 1) * 2 + (t & 1))   # (from a row of the same mix)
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
                m.w("mouseXPos", l + s); M[SYM["mouseYPos"]] = min(t, H - 1)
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
            p, q = places(p), places(q)
            for y in range(H):
                x16, row = [mix(c, y) for c in p[y * W:y * W + W]], q[y * W:y * W + W]
                if row != x16:
                    x = next(i for i in range(W) if row[i] != x16[i])
                    fail(where, ": row %d, place %d: %X, not %X" % (y, x, row[x], x16[x]))
        if k == "cget" and ans and ans[0] is not None:
            ans = [[mix(z, t) for z in places(q)[:(min(l + v, 319) - l | 1)]] for q in ans]
        if colours and k in ("get", "test"): ans = []          # (dark or light: by the inks shown there, not the colour)
        if k in ("icon", "ptr") and ans and ans[0] is not None: cmp(*ans)
        elif ans and ans[0] != ans[-1]: fail(where, ": answers", ans)
        cmp(a.pic(), b.pic())


def colours(R, calls, m=None):
    m = m or Machine(True)
    p = [R.randrange(16) for _ in range(W * H)]
    m.bus.ext[T.SB * 8192:T.SB * 8192 + 160 * H] = bytes(p[i] << 4 | p[i + 1] for i in range(0, W * H, 2))
    for n in range(calls):
        t = R.randrange(H); b = min(H - 1, t + R.choice((0, 0, 1, 5, 40)))
        l = R.randrange(W); r = min(W - 1, l + R.choice((0, 0, 1, 2, 3, 5, 6, 7, 9, 13, 30, 100, 255, 319)))
        k, c = R.choice(("fill", "fill", "or", "grey", "cput", "cget", "inv", "copy")), R.randrange(16)
        data = bytes(R.randrange(256) for _ in range(200))
        m.bus.m[0x6000:0x6000 + 200] = data
        m.box(t, b, l, r)
        if k == "fill":
            m.call(0x41A, a=c)
            for y in range(t, b + 1):
                for x in range(l, r + 1):
                    p[y * W + x] = mix(c, y) if not (t == b or l == r) else IN[SOL[c]] * 5 if SOL[c] is not None else 12 if y & 1 else 3
        elif k in ("or", "grey"):
            m.call(0x420 if k == "or" else 0x40E, a=c)
            for y in range(t, b + 1):
                for x in range(l, r + 1): p[y * W + x] |= mix(c, y) if k == "or" else GREY[y & 1][x & 1]
        elif k == "inv":
            m.call("InvertRectangle")
            for y in range(t, b + 1):
                for x in range(l, r + 1): p[y * W + x] ^= 15
        elif k == "copy":
            u = R.randrange(H); g = l // 8; c = 1 + R.randrange(40 - g)
            m.call(0x417, a=t, b=g, x=c, y=u)
            p[t * W + g * 8:t * W + (g + c) * 8] = p[u * W + g * 8:u * W + (g + c) * 8]
        else:
            c = min(R.randrange(256), W - 1 - l)
            m.call(0x426 if k == "cput" else 0x423, a=t, b=c, x=l, y=0x6000)
            now = places(m.bus.m[0x6000:0x6000 + 200]); old = places(data)
            for x in range(c + 1):
                if k == "cput": p[t * W + l + x] = mix(old[x], t)
                else:
                    v = p[t * W + l + x]
                    if v in [mix(z, t) for z in range(16)] and mix(now[x], t) != v: fail("colours, call %d: cget row %d, place %d on: %d" % (n, t, l, x))
            if now[(c // 2 + 1) * 2:] != old[(c // 2 + 1) * 2:]: fail("colours, call %d: %s past its buffer" % (n, k))
        g = places(m.pic())
        if g != p:
            i = next(i for i in range(W * H) if g[i] != p[i])
            fail("colours, call %d, %s %d in %s: row %d, place %d is %X, not %X" % (n, k, c, (t, b, l, r), i // W, i % W, g[i], p[i]))


def letters(R, calls):
    """the screen's own letters: fonts/tiger640p.txt's dots"""
    F, L = {}, open(os.path.join(B, "../../fonts/tiger640p.txt")).read().split("\n")
    h = int(L[0].split()[1]); base = int(L[0].split()[3])
    for i in range(1, len(L) - h, h + 1): F[int(L[i].split()[1])] = L[i + 1:i + 1 + h]
    m = Machine(True)
    M = m.bus.m
    sf = open(B + "/tiger320s.bin", "rb").read()             # (its widths: START puts them there)
    M[SYM["SYSFONT"]:SYM["SYSFONT"] + len(sf)] = sf
    m.call("UseSystemFont")
    for n in range(calls):
        m.bus.ext[T.SB * 8192:T.SB * 8192 + 160 * H] = b"\xFF" * (160 * H)
        c, d, ch, x, y = R.randrange(16), R.randrange(16), R.randrange(33, 127), R.randrange(300), R.randrange(10, H - 10)
        bare, bold = R.randrange(4) == 0, R.randrange(3) == 0
        m.call(0x41D, a=c, b=d | bare << 7)
        m.w("rightMargin", 319); m.w("r11", x); M[SYM["r1H"]] = y; M[SYM["currentMode"]] = 0x40 if bold else 0
        m.call("PutChar", a=ch)
        M[SYM["currentMode"]] = 0
        g = F[ch]; w = len(g[0]) + 2 * bold
        if M[SYM["r11"]] * 256 + M[SYM["r11"] + 1] != x + w // 2: fail("letters: %r moved on by another width" % chr(ch))
        q = [z >> s & 3 for z in places(m.pic()) for s in (2, 0)]
        ink, dz = (IN[SOL[c]], 0) if SOL[c] is not None else (0, c == 7)
        for r in range(H):
            row = [3] * 640
            if y - base <= r < y - base + h:
                bits = g[r - y + base] + ".."
                for i in range(w):
                    X, on = 2 * x + i, bits[i] == "#" or bold and i and bits[i - 1] == "#"
                    if on and dz and X & 3 == (3 if r & 1 else 1): on = False
                    if on: row[X] = ink
                    elif not bare: row[X] = mix(d, r) >> (0 if X & 1 else 2) & 3
            if q[r * 640:r * 640 + 640] != row:
                X = next(i for i in range(640) if q[r * 640 + i] != row[i])
                fail("letters: call %d, %r %s in %d on %s at %d, %d: row %d, dot %d is %d, not %d" % (n, chr(ch), "bold" if bold else "", c, "nothing" if bare else d, x, y, r, X, q[r * 640 + X], row[X]))


GREY = [[3, 0], [0, 3]]


D3_OFF = 0x403


def theme(R, name, n):
    """THEME (drivers/full3.asm) on both screens: made-up extras, then the driver's own again"""
    four = name == "4"
    lab = {}
    for line in open(B + "/full%s.lst" % name, errors="replace"):
        k = re.match(r"^\s*([0-9A-F]{4}) (?=[0-9A-F]).{16} *\([^)]*\):\d+ +(f_theme|ds_beg|ds_pal|f_mix)\s", line)
        if k: lab[k.group(2)] = int(k.group(1), 16)
    raw = open(B + "/full%s.raw" % name, "rb").read()
    code = open(B + "/draw%s.bin" % name, "rb").read()
    MOD, PAGE, EX = 0x2000, 0x5E00, 0x5000
    g = {"CELL0": dict(CELL), "SOL0": list(SOL)}
    for turn in range(n):
        m = Machine(True) if four else T.Machine(B + "/draw3.bin")
        M, pal = m.bus.m, bytearray(16)
        put = m.bus.write

        def write(a, v, put=put, pal=pal):
            if 0xFFB0 <= a <= 0xFFBF: pal[a - 0xFFB0] = v
            put(a, v)
        m.bus.write = write
        code = bytearray(code); code[9:14] = M[0x409:0x40E]; code[0x1000] = H
        M[MOD:MOD + len(raw)] = raw
        page = raw[lab["ds_beg"]:lab["ds_beg"] + 0xF0]
        M[PAGE:PAGE + len(page)] = page
        M[PAGE + 8] = T.SB
        on = turn % 3 != 2
        keep = (T.SB + 4) * 8192 + 0xD00
        m.bus.ext[keep:keep + len(code)] = code

        def hide(m=m, M=M, keep=keep, n=len(code)):            # (as ds_hide: the tail from the copy, first)
            M[0x1400:0x400 + n] = m.bus.ext[keep + 0x1000:keep + n]
            m.call(D3_OFF)
        M[PAGE + 9] = on
        if not on: hide()
        M[SYM["g_dirty"]:SYM["g_dirty"] + 3] = bytes((0x7E, PAGE + 60 >> 8, PAGE + 60 & 255))
        comp = turn & 1
        M[SYM["vidCfg"] + 6] = comp
        for own in (0, 1):
            pals = [bytes(R.randrange(64) for _ in range(4 if four else 16)) for _ in (0, 1)]
            cells = [[R.randrange(4) for _ in range(4)] if R.randrange(3) else [R.randrange(4)] * 4 for _ in range(16)]
            ex = bytearray(1024)
            havep, havem = turn % 5 != 1, turn % 5 != 3
            ex[13 if four else 11:15 if four else 13] = (100 if havep else 0).to_bytes(2, "big")
            ex[100:100 + 2 * len(pals[0])] = pals[0] + pals[1]
            ex[20:22] = (300 if havem else 0).to_bytes(2, "big")
            ex[300:316] = bytes(c[0] << 6 | c[1] << 4 | c[2] << 2 | c[3] for c in cells)
            M[EX:EX + 1024] = ex
            cpu = m.call(MOD + lab["f_theme"], a=1, b=2, x=0 if own else EX, y=3, u=4)
            if (cpu.cc & 1, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u) != (0, 1, 2, 0 if own else EX, 3, 4): fail("THEME: registers")
            n = 4 if four else 16
            dflt = bytes(raw[lab["ds_pal"]:lab["ds_pal"] + 2 * n])
            want = dflt if own or not havep else b"".join(p[:2] + p[3:] + p[2:3] if four else p for p in pals)
            if bytes(M[PAGE + lab["ds_pal"] - lab["ds_beg"]:][:2 * n]) != want: fail("THEME: the palette kept", name, turn, own, bytes(M[PAGE + lab["ds_pal"] - lab["ds_beg"]:][:32]).hex(), want.hex())
            if on and bytes(pal[:n]) != want[n * comp:n * comp + n]: fail("THEME: the palette shown", name, turn, comp, own, pal.hex(), want.hex())
            if not on and any(pal): fail("THEME: a palette while a program has the screen")
            if not four: continue
            if not on:                                        # brought back from the copy
                M[0x400:0x400 + len(code)] = m.bus.ext[keep:keep + len(code)]
                m.call(0x400)
            CELL.clear(); CELL.update(g["CELL0"] if own or not havem else dict(enumerate(cells)))
            SOL[:] = [(c[0] if len(set(c)) == 1 else d) for c, d in zip([CELL[i] for i in range(16)], g["SOL0"])]
            for c in (7, 8):                                  # (black: in dots still)
                if SOL[c] == 0: SOL[c] = None
            colours(R, 12, m)
            if not on: hide()


def main():
    calls = int(sys.argv[1]) if len(sys.argv) > 1 else 200
    R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    colours(R, calls)
    same(R, calls, 1)
    same(R, calls, 0)
    letters(R, calls)
    theme(R, "3", 10)
    theme(R, "4", 10)
    print("test_draw4: 3 x %d calls, the same dots; its letters; THEME on both screens; %d rows" % (calls, H))
    T.again()


main()
