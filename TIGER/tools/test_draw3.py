#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_draw3.py - the Color Computer 3's 320 x 225 x 16 drawing
(drivers/draw3.asm) on the 6809 simulator, with the Kernal it hooks into:
random drawing calls (areas, patterns, colours, lines, inverted areas,
letters, bitmaps, rows put, got and copied, areas kept and put back, the
pointer), with and without a protected box, compared dot by dot.

    test_draw3.py [OTHER.bin] [CALLS] [SEED]

OTHER.bin is another build of draw3.asm (the one before a change): both
must leave the same picture, the same kept areas and the same answers.
Without it the areas, lines and inverted areas are checked against a plain
model written here. OTHER.bin must be built for the same Kernal."""
import os, random, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
B = os.path.join(HERE, "..", "build", "coco2")
SYM = {}
for f in ("d3k.inc", "geosvars.inc", "../../include/memmap.inc", "../../include/geosregs.inc", "../../include/hw.inc"):
    for line in open(os.path.join(B, f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
        if m: SYM.setdefault(m.group(1), int(m.group(2), 16))
for line in open(B + "/kernal720.lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m: SYM.setdefault(m.group(2), int(m.group(1), 16))
OWN, SB, SU = 0x38, 0x20, 0x10
W, H = 320, int(os.environ.get("ROWS", "225"))                # (200: the same with 200 rows; main does both)
UK = 0x1D00 + 18 * 3 + 44                                    # d_uk: a kept row lies under the box


class Bus:
    def __init__(self):
        self.m = bytearray(65536)
        img = open(B + "/kernal720.bin", "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.ext = bytearray(64 * 8192)
        self.tr = [OWN + i for i in range(8)]
        self.lock = False

    def read(self, a):
        if a >= 0xFF00:
            return self.tr[a - 0xFFA0] if 0xFFA0 <= a <= 0xFFA7 else 0xFF
        b = self.tr[a >> 13]
        return self.m[a] if b == OWN + (a >> 13) else self.ext[b * 8192 + (a & 0x1FFF)]

    def write(self, a, v):
        if a >= 0xFF00:
            if 0xFFA0 <= a <= 0xFFA7: self.tr[a - 0xFFA0] = v & 0x3F
            return
        b = self.tr[a >> 13]
        if b == OWN + (a >> 13): self.m[a] = v
        else: self.ext[b * 8192 + (a & 0x1FFF)] = v


class Machine:
    def __init__(self, path):
        self.bus = bus = Bus()
        m = bus.m
        m[SYM["mmuKind"]], m[SYM["moohB0"]], m[SYM["moohN"]] = 2, SU, 4 + 8
        for v, n in (("win3", OWN + 1),):
            if v in SYM: m[SYM[v]] = n
        self.call("sv_init")
        code = bytearray(open(path, "rb").read())
        code[9], code[10], code[11] = SB, m[SYM["moohB0"]] + m[SYM["sv_blk"]], m[SYM["sv_nbk"]]
        code[12], code[13] = 0x6F, 0x00                      # the table of kept areas
        assert code[0x1000] == 225, "D3_ROWS"
        code[0x1000] = H
        m[0x0400:0x0400 + len(code)] = code
        m[SYM["tickRate"]] = 60
        self.call(0x0400)
        sf = open(os.path.join(B, "tiger8.bin"), "rb").read()   # (2026-12-30: without it every letter was empty)
        assert SYM["SYSFONT"] + len(sf) < 0x8000, "the font"
        m[SYM["SYSFONT"]:SYM["SYSFONT"] + len(sf)] = sf
        self.call("UseSystemFont")
        assert m[SYM["curHeight"]], "no system font"
        bus.ext[SB * 8192:(SB + 5) * 8192] = b"\xFF" * 40960
        m[SYM["dispBufferOn"]] = 0x80
        self.steps = 0

    def call(self, name, a=0, b=0, x=0, y=0, u=0):
        cpu = CPU(self.bus)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.s = 0, a, b, x, y, u, 0x4FFE
        self.bus.m[0x4FFE], self.bus.m[0x4FFF] = 0xFF, 0x1D
        cpu.pc = SYM[name] if isinstance(name, str) else name
        for n in range(5000000):
            if cpu.pc == 0xFF1D:
                self.steps = getattr(self, "steps", 0) + n
                assert self.bus.tr == [OWN + i for i in range(8)], "a block left at " + str(self.bus.tr)
                assert cpu.s == 0x5000, "the stack"
                return cpu
            cpu.step()
        raise SystemExit("%s did not return" % name)

    def w(self, r, v):
        self.bus.m[SYM[r]], self.bus.m[SYM[r] + 1] = v >> 8 & 255, v & 255

    def box(self, t, b, l, r):
        self.bus.m[SYM["r2L"]], self.bus.m[SYM["r2H"]] = t, b
        self.w("r3", l); self.w("r4", r)

    def pic(self):
        e = self.bus.ext
        assert H == 225 or e[SB * 8192 + 160 * H:SB * 8192 + 36000] == b"\xFF" * (36000 - 160 * H), "drawn past the last row"
        return bytes(e[SB * 8192:SB * 8192 + 160 * H])

    def kept(self):
        return bytes(self.bus.ext[SU * 8192:SB * 8192])


def rbox(R):
    k = R.random()
    if k < .1: return (0, H - 1, 0, W - 1)
    t = R.randrange(H); b = min(H - 1, t + R.choice((0, 1, 7, 8, 9, 30, 100)))
    l = R.randrange(W); r = min(W - 1, l + R.choice((0, 1, 2, 3, 6, 7, 8, 15, 16, 40, 130, 319)))
    return (t, b, l, r)


class Model:                                                 # a byte a dot
    def __init__(self): self.p = bytearray([15]) * (W * H)
    def pack(self):
        p = self.p
        return bytes(p[i] << 4 | p[i + 1] for i in range(0, W * H, 2))


def again():
    """the same test with 200 rows"""
    if "ROWS" not in os.environ:
        sys.exit(subprocess.run([sys.executable] + sys.argv, env=dict(os.environ, ROWS="200")).returncode)


def main():
    other = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] != "-" else None
    calls = int(sys.argv[2]) if len(sys.argv) > 2 else 300
    R = random.Random(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    new = Machine(B + "/draw3.bin")
    old = Machine(other) if other else None
    mod = Model()
    ms = [new] + ([old] if old else [])
    kinds = ["rect", "rect", "inv", "or", "hline", "vline", "fill", "frame"] + ([] if old else ["cput", "cput", "cget"])
    if old: kinds += ["text", "text", "bmp", "clip", "put", "get", "copy", "keep", "prot", "ptr", "icon", "test", "scan", "grey", "colour", "iline", "point"]
    held = v0 = t0 = b0 = 0
    for n in range(calls):
        k = R.choice(kinds)
        bx = rbox(R); t, b, l, r = bx
        v = R.randrange(256); v2 = R.randrange(256); data = bytes(R.randrange(256) for _ in range(400))
        ans = []
        for m in ms:
            m.bus.m[0x6000:0x6000 + 400] = data
            out = None
            if k == "rect":
                m.call("SetPattern", v % 33)
                ptr = m.bus.m[SYM["curPattern"]] * 256 + m.bus.m[SYM["curPattern"] + 1]
                pat = bytes(m.bus.read(ptr + i) for i in range(8))
                m.box(*bx); m.call("Rectangle")
            elif k == "fill": m.box(*bx); m.call(0x0400 + 26, a=v & 15)
            elif k == "or":                                  # (D3_OR: not in an OTHER without it)
                m.box(*bx); m.call(0x0400 + (32 if not old else 14), a=v & 15)
            elif k == "inv": m.box(*bx); m.call("InvertRectangle")
            elif k == "frame": m.box(*bx); m.call("FrameRectangle", a=v)
            elif k in ("hline", "iline"):
                m.w("r3", l); m.w("r4", r); m.bus.m[SYM["r11L"]] = t
                m.call("HorizontalLine" if k == "hline" else "InvertLine", a=v)
            elif k == "vline":
                m.bus.m[SYM["r3L"]], m.bus.m[SYM["r3H"]] = t, b
                m.w("r4", l); m.call("VerticalLine", a=v)
            elif k == "text":
                s = bytes(32 + c % 95 for c in data[:1 + v % 20]) + b"\0"
                m.bus.m[0x6000:0x6000 + len(s)] = s
                m.bus.m[SYM["currentMode"]] = v2 & 0x78 if v2 & 1 else 0
                m.w("r11", l); m.bus.m[SYM["r1H"]] = t; m.w("r0", 0x6000); m.call("PutString")
                m.bus.m[SYM["currentMode"]] = 0
                out = bytes(m.bus.m[SYM["r11"]:SYM["r11"] + 2])
            elif k == "colour": m.call(0x0400 + 29, a=v & 15, b=(v2 & 15) | (v2 & 0x80))
            elif k in ("bmp", "clip"):
                w = 1 + v % 7; h = 1 + v2 % 25
                s = bytearray()
                while len(s) < 320: s += bytes([0x80 + 80]) + data[:80]
                m.bus.m[0x6000:0x6000 + len(s)] = s
                m.w("r0", 0x6000); m.bus.m[SYM["r1L"]], m.bus.m[SYM["r1H"]] = l // 8, t
                m.bus.m[SYM["r2L"]], m.bus.m[SYM["r2H"]] = w, h
                if k == "clip": m.w("r11", (v2 % 3) * 256 + v % 3); m.w("r12", v % min(4, h))
                m.call("BitmapUp" if k == "bmp" else "BitmapClip")
            elif k in ("cput", "cget"):
                r = min(l + v, W - 1); c = r - l
                m.call(0x0400 + (38 if k == "cput" else 35), a=t, b=c, x=l, y=0x6000)
                out = bytes(m.bus.m[0x6000:0x6000 + 400])
            elif k == "icon":                                # the dragged icon on, and off again
                m.w("spr_pos", 0)
                p = SYM["spr_pos"]
                m.bus.m[p + 3], m.bus.m[p + 4], m.bus.m[p + 5] = l >> 8, l & 255, t
                m.bus.m[SYM["spr_data"]:SYM["spr_data"] + 63] = data[:63]
                m.call("spr_draw"); out = m.pic(); m.call("spr_restore")
            elif k in ("put", "get"):
                g = l // 8; c = 1 + v % (40 - g)
                m.call(0x0400 + (17 if k == "put" else 20), a=t, b=g, x=c, y=0x6000, u=0x6100)
                out = bytes(m.bus.m[0x6000:0x6000 + 50])
            elif k == "copy":
                g = l // 8; c = 1 + v % (40 - g)
                m.call(0x0400 + 23, a=t, b=g, x=c, y=v2 % H)
            elif k == "keep":
                if held < 3 and v & 1: m.box(*bx); m.call("sv_push", a=0x80 if v & 2 else 0)
                elif held: m.call("sv_pop")
            elif k == "prot":                                # a box nothing may draw in
                m.bus.m[SYM["ov_on"]] = v & 1
                m.bus.m[SYM["ov_top"]], m.bus.m[SYM["ov_bot"]] = t, b
                m.bus.m[SYM["ov_c0"]], m.bus.m[SYM["ov_c1"]] = l // 8, r // 8
                m.bus.m[SYM["ov_lm"]] = (0xFF << (8 - l % 8) & 0xFF) if l % 8 else 0
                m.bus.m[SYM["ov_rm"]] = 0
            elif k == "ptr":
                m.w("mouseXPos", l); m.bus.m[SYM["mouseYPos"]] = min(t, H - 1)
                m.call("m_draw"); m.bus.m[SYM["m_drawn"]] = 1
            elif k in ("test", "point"):
                m.w("r3", l); m.bus.m[SYM["r11L"]] = t
                c = m.call("TestPoint" if k == "test" else "g_plot")
                out = c.cc & 1 if k == "test" and (not (v0 and t0 <= t <= b0) or m.bus.m[UK]) else None
            elif k == "scan":
                c = m.call("GetScanLine", x=t); out = None
            elif k == "grey": m.box(*bx); m.call(0x0400 + 14)
            if m.bus.m[SYM["m_drawn"]] and k != "ptr":       # (it stays for the next call)
                m.call("m_restore"); m.bus.m[SYM["m_drawn"]] = 0
            ans.append(out)
        if k == "prot": v0, t0, b0 = v & 1, t, b
        if k == "keep":
            held += 1 if held < 3 and v & 1 else (-1 if held else 0)
        if old:
            if ans[0] != ans[1] or new.pic() != old.pic() or new.kept() != old.kept():
                p, q = new.pic(), old.pic()
                d = [i for i in range(160 * H) if p[i] != q[i]]
                print("call %d, %s %s v=%d,%d: answers %s; %d bytes of the picture differ%s; kept areas %s" % (
                    n, k, bx, v, v2, ans, len(d), (", rows %d-%d, bytes %d-%d" % (d[0] // 160, d[-1] // 160, min(i % 160 for i in d), max(i % 160 for i in d))) if d else "",
                    "the same" if new.kept() == old.kept() else "differ"))
                sys.exit(1)
        else:
            p = mod.p
            def dot(x, y, bit): p[y * W + x] = 0 if bit else 15
            if k == "rect":
                for y in range(t, b + 1):
                    for x in range(l, r + 1): dot(x, y, pat[y & 7] >> (7 - x & 7) & 1)
            elif k == "fill":
                for y in range(t, b + 1): p[y * W + l:y * W + r + 1] = bytes([v & 15]) * (r - l + 1)
            elif k == "or":
                for y in range(t, b + 1):
                    for x in range(l, r + 1): p[y * W + x] |= v & 15
            elif k == "inv":
                for y in range(t, b + 1):
                    for x in range(l, r + 1): p[y * W + x] ^= 15
            elif k == "cput":
                for x in range(c + 1): p[t * W + l + x] = data[x // 2] >> (0 if x & 1 else 4) & 15
            elif k == "cget":
                got = [ans[0][x // 2] >> (0 if x & 1 else 4) & 15 for x in range(c + 1)]
                if got != list(p[t * W + l:t * W + r + 1]) or ans[0][c // 2 + 1:] != data[c // 2 + 1:]:
                    print("call %d, cget row %d, dots %d-%d: not what is there" % (n, t, l, r)); sys.exit(1)
            if k in ("hline", "frame"):
                for y in ((t,) if k == "hline" else (t, b)):
                    for x in range(l, r + 1): dot(x, y, v >> (7 - x & 7) & 1)
            if k in ("vline", "frame"):
                for x in ((l,) if k == "vline" else (l, r)):
                    for y in range(t, b + 1): dot(x, y, v >> (7 - y & 7) & 1)
            q = mod.pack(); g = new.pic()
            if g != q:
                d = [i for i in range(160 * H) if g[i] != q[i]]
                print("call %d, %s %s v=%d: %d bytes differ, the first in row %d, byte %d ($%02X, not $%02X)" % (n, k, bx, v, len(d), d[0] // 160, d[0] % 160, g[d[0]], q[d[0]]))
                sys.exit(1)
    if not old:                                              # rows put and got back where a box covers a part
        m = new
        def row(t):
            o = b""
            for l, c in ((0, 256), (256, 64)):
                m.call(0x0400 + 35, a=t, b=c - 1, x=l, y=0x6000); o += bytes(m.bus.m[0x6000:0x6000 + c // 2])
            return [b >> i & 15 for b in o for i in (4, 0)]
        m.box(40, 90, 64, 219); m.call("sv_push", a=0)
        for name, v in (("ov_on", 1), ("ov_top", 40), ("ov_bot", 90), ("ov_c0", 8), ("ov_c1", 27), ("ov_lm", 0xE0), ("ov_rm", 0x0F)):
            m.bus.m[SYM[name]] = v
        for n in range(calls // 3):
            t = R.choice((39, 40, 41, 60, 90, 91)); l = R.randrange(W); c = min(R.randrange(256), W - 1 - l)
            data = bytes(R.randrange(256) for _ in range(200)); m.bus.m[0x6000:0x6000 + 200] = data
            seen = new.pic()[t * 160:t * 160 + 160]
            a = row(t); m.bus.m[0x6000:0x6000 + 200] = data
            m.call(0x0400 + 38, a=t, b=c, x=l, y=0x6000)
            want = a[:]
            for x in range(c + 1): want[l + x] = data[x // 2] >> (0 if x & 1 else 4) & 15
            now = new.pic()[t * 160:t * 160 + 160]
            hid = 40 <= t <= 90 and seen[40:104] != now[40:104]
            if row(t) != want or hid:
                print("under a box, row %d, dots %d-%d: %s" % (t, l, l + c, "drawn over the box" if hid else "not what was put")); sys.exit(1)
    print("test_draw3: %d calls, the same dots%s" % (calls, " (%d and %d instructions)" % (new.steps, old.steps) if old else ""))

    again()


if __name__ == "__main__":
    main()
