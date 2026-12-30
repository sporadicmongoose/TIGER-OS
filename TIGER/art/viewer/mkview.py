#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkview.py - (2026-12-27) the mock-ups as pictures a real Color Computer shows:
each becomes a program (viewer + picture, LOADM"NAME":EXEC) for its own screen
mode, run in XRoar, and the screenshot is XRoar's.

  mkview.py OUTDIR [NAME...]      NAME.BIN and NAME.png for each

XRDEV names the emulator (tools/xrdev.py); the TV pictures need one whose
headless screenshots go through the TV renderer (SSRENDER=s)."""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, ONLY = sys.argv[1], sys.argv[2:]
sys.path.insert(0, os.path.dirname(HERE))
import look_coco3_desk as D                               # noqa: E402
import anymode as A                                       # noqa: E402
import rg6tv as TV                                        # noqa: E402
import look_ladder as L                                   # noqa: E402
from tray_unified import CODES, map16, rgb                # noqa: E402

XROAR = os.environ.get("XRDEV", "/tmp/xrdev/bin/xroar-dev")
CC3, CC2 = "coco3", "coco2bus"


def seg(a, b):
    return bytes([0, len(b) >> 8, len(b) & 255, a >> 8, a & 255]) + bytes(b)


def asm(name, d, **defs):
    o = os.path.join(d, "v.bin")
    subprocess.run(["lwasm", "--decb", "-o", o, "-I", d] + ["-D%s=%d" % v for v in defs.items()]
                   + [os.path.join(HERE, name)], check=True, cwd=d)
    return open(o, "rb").read()


def build3(im, pal, bits, vres):
    """a GIME picture: im's colours -> palette places, packed"""
    where = {rgb(CODES[c]): i for i, c in enumerate(pal)}
    w, h = im.size
    q = list(im.getdata())
    n = 8 // bits
    data = bytearray()
    for i in range(0, w * h, n):
        b = 0
        for c in q[i:i + n]:
            b = b << bits | where[c]
        data.append(b)
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, "pal.bin"), "wb").write(bytes(CODES[c] for c in (pal * 8)[:16]))
        first = 0x2C if len(data) > 0xA000 else 0x30
        v = asm("view3.asm", d, VRES=vres, FIRST=first)
    o = b""                                               # (0x2C: 9 blocks, for the master)
    for k in range(0, len(data), 8192):                   # each 8K block into the window
        o += seg(0xFFA2, [first + k // 8192]) + seg(0x4000, data[k:k + 8192])
    return o + seg(0xFFA2, [0x3A]) + v


def build2(b, css, mode=0xF0):
    data = bytes(int("".join(str(v) for v in r[x:x + 8]), 2) for r in b for x in range(0, 256, 8))
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, "pic.bin"), "wb").write(data)
        return asm("view2.asm", d, CSS=css, MODE=mode)


def small16():
    from PIL import Image
    s = L.small()
    im = Image.new("RGB", (256, 192))
    im.putdata([rgb(CODES[s.p[y][x][1][0]]) if s.p[y][x][0] == "i" else map16(*s.p[y][x], x, y)
                for y in range(192) for x in range(256)])
    return im


def full(scene, k):
    D.XS, D.W, D.H, D.FONT = k + 1, 320, 225, None
    return D.native(scene(), k, k + 1)


def tiny(colour):
    D.XS, D.W, D.H, D.FONT, D.PAIRS = 1, 256, 192, (L.F8N, 5), colour
    s = L.small()
    D.PAIRS = False
    return L.dots(s, colour)


def tiny16():
    D.XS, D.W, D.H, D.FONT = 1, 256, 192, (L.F8N, 5)
    return small16()


D.S = A.S                                                 # every scene with the master icons
P16, P4 = "".join(CODES), "KWLO"


def any3(w, h, colours, menu=False):
    """a GIME mode from its width, height and colours alone (art/anymode.py)"""
    from PIL import Image
    rows = A.letters(A.desktop(w, h, menu), colours)
    im = Image.new("RGB", (w, h)); im.putdata([rgb(CODES[c]) for r in rows for c in r])
    bits = {16: 4, 4: 2, 2: 1}[colours]
    b = w * bits // 8
    hres = {64: 2, 128: 6, 160: 7, 80: 5, 320: 7}[b]
    vres = {192: 0, 200: 1, 225: 3}[h] << 5 | hres << 2 | {4: 2, 2: 1, 1: 0}[bits]
    if b == 320:                                          # the imaginary master
        vres = 0x7F
    return build3(im, {16: P16, 4: P4, 2: "KW"}[colours], bits, vres)



# name: (machine, TV input, renderer, the program)
VIEWS = {}
for n, f in (("DESK", D.desktop), ("START", D.startmenu), ("WORK", D.work)):
    VIEWS[n + "320"] = (CC3, "rgb", None, lambda f=f: build3(full(f, 0), P16, 4, 0x7E))
    VIEWS[n + "640"] = (CC3, "rgb", None, lambda f=f: build3(full(f, 1), P4, 2, 0x7D))
VIEWS["DESK256"] = (CC3, "rgb", None, lambda: build3(tiny16(), P16, 4, 0x1A))
VIEWS["RG6TV"] = (CC2, "cmp-br", "s", lambda: build2(TV.desktop(), 8))
VIEWS["RG6BW"] = (CC2, "cmp", None, lambda: build2(tiny(False), 8))
VIEWS["RG6GREEN"] = (CC2, "cmp", "s", lambda: build2(tiny(False), 0))
MODES = ((640, 225, 16), (640, 225, 4), (320, 225, 16), (640, 225, 2), (640, 200, 4), (512, 225, 4), (512, 192, 4),
         (320, 225, 4), (320, 200, 16), (256, 225, 16), (256, 192, 16))
for m in MODES:
    VIEWS["%dX%dX%d" % m] = (CC3, "rgb", None, lambda m=m: any3(*m))


def swatches(css, what="chart"):
    """the 256 on two colors (art/look_rg6_256.py)"""
    with tempfile.NamedTemporaryFile() as f:
        subprocess.run([sys.executable, os.path.join(os.path.dirname(HERE), "look_rg6_256.py"), what, f.name], check=True)
        q = open(f.name, "rb").read()
    return build2([[q[y * 32 + x // 8] >> 7 - x % 8 & 1 for x in range(256)] for y in range(192)], css)


VIEWS["SW256BW"] = (CC2, "cmp", None, lambda: swatches(8))
VIEWS["SW256GREEN"] = (CC2, "cmp", "s", lambda: swatches(0))
VIEWS["SW256TV"] = (CC2, "cmp-br", "s", lambda: swatches(8, "tvchart"))


def rg6(css):
    """a Color Computer 2, by the same rules"""
    return build2(TV.desktop(False), css)


VIEWS["RG6BW"] = (CC2, "cmp", None, lambda: rg6(8))
VIEWS["RG6GREEN"] = (CC2, "cmp", "s", lambda: rg6(0))


VIEWS["START320"] = (CC3, "rgb", None, lambda: any3(320, 225, 16, True))
VIEWS["START640"] = (CC3, "rgb", None, lambda: any3(640, 225, 4, True))
VIEWS["STARTBW"] = (CC2, "cmp", None, lambda: build2(
    [[int(c == "W") for c in q] for q in A.letters(A.desktop(256, 192, True), 2)], 8))


def two(n, f, green, tv):
    VIEWS[n] = (CC2, "cmp-br" if tv else "cmp", "s" if tv or green else None,
                lambda: build2([[1 - int(bool(f().get(x, y))) for x in range(256)] for y in range(192)], 0 if green else 8))


if any(n[:3] in ("SET", "LAT", "DIS", "PDR", "PME", "PWI", "PUS", "PCL", "PTH", "VSO", "VAB", "VDI", "VMP", "VOT") for n in ONLY):     # (it draws files of its own when imported)
    sys.argv = [sys.argv[0], tempfile.mkdtemp()]
    import look_setup as ST                               # noqa: E402
    import look_setpages as SP                            # noqa: E402
    import look_drvpages as DP                            # noqa: E402
    for n, t, f in ST.VIEWS + SP.VIEWS + DP.VIEWS:
        f = __import__("functools").lru_cache(f)
        two(n, f, n.endswith("G"), n.endswith("F"))


def ega(w, colors, four="TEAL"):
    """art/look_ega.py: one scene in color numbers, by three drivers"""
    import look_ega as E
    from PIL import Image
    h = 192 if w == 256 else 225
    q = E.drive(E.scene(320 if w == 640 else w, h, 2 if w == 640 else 1, E.FONTS[w]), colors, four=four)
    if colors == 2:
        return build2([[int(c > 0) for c in r] for r in q], 8)
    codes = E.pal() if colors == 16 else E.INKS[four]
    names = [chr(0x100 + i) for i in range(len(codes))]
    CODES.update(zip(names, codes))
    im = Image.new("RGB", (w, h)); im.putdata([rgb(c) for r in q for c in r])
    return build3(im, names, 4 if colors == 16 else 2, 0x7E if colors == 16 else 0x7D if w == 640 else 0x75)


VIEWS["EGA16"] = (CC3, "rgb", None, lambda: ega(320, 16))
for f4 in ("GREY", "TEAL", "BLUE"):
    VIEWS["EGA4" + f4] = (CC3, "rgb", None, lambda f4=f4: ega(640, 4, f4))
    VIEWS["EGA3" + f4] = (CC3, "rgb", None, lambda f4=f4: ega(320, 4, f4))


def all64(w, how):
    """art/look_ega64.py: 64 color slots"""
    import look_ega64 as C
    from PIL import Image
    h = 192 if w == 256 else 225
    q = C.chart(320 if w == 640 else w, h, 2 if w == 640 else 1, how)
    if how == 2:
        return build2([[int(c > 0) for c in r] for r in q], 8)
    codes = C.E.pal() if how == 16 else C.E.INKS[how]
    names = [chr(0x100 + i) for i in range(len(codes))]
    CODES.update(zip(names, codes))
    im = Image.new("RGB", (w, h)); im.putdata([rgb(c) for r in q for c in r])
    return build3(im, names, 4 if how == 16 else 2, 0x7E if how == 16 else 0x7D)


def picture(w, inks, how):
    """art/look_atkinson.py: a photograph in the interface's colors"""
    import look_atkinson as K
    from PIL import Image
    h = 192 if w == 256 else 225
    q = getattr(K, how)(K.photo(w, h), inks)
    if len(inks) == 2:
        return build2([[int(c > 0) for c in r] for r in q], 8)
    names = [chr(0x100 + i) for i in range(len(inks))]
    CODES.update(zip(names, inks))
    im = Image.new("RGB", (w, h)); im.putdata([rgb(c) for r in q for c in r])
    return build3(im, names, 4 if len(inks) == 16 else 2, {(320, 16): 0x7E, (640, 4): 0x7D, (320, 4): 0x75}[w, len(inks)])


def inks(n):
    import look_ega as E
    return E.pal() if n == 16 else E.INKS["TEAL"] if n == 4 else (0, 0x3F)


for _h in ("solid", "mixed", "atkinson"):
    for _w, _n in ((320, 16), (640, 4), (320, 4)):
        VIEWS["PIC%d_%d_%s" % (_w, _n, _h)] = (CC3, "rgb", None, lambda w=_w, n=_n, h=_h: picture(w, inks(n), h))
    VIEWS["PIC256_2_%s" % _h] = (CC2, "cmp", None, lambda h=_h: picture(256, inks(2), h))
for _h in ("swatches", "shared"):
    VIEWS["PIC320_16_" + _h] = (CC3, "rgb", None, lambda h=_h: picture(320, inks(16), h))


def all256():
    """art/look_ega256.py: 256 colors on the 16-color screen"""
    import look_ega256 as Q
    from PIL import Image
    names = [chr(0x100 + i) for i in range(16)]
    CODES.update(zip(names, Q.E.pal()))
    im = Image.new("RGB", (320, 225)); im.putdata([rgb(c) for r in Q.chart(Q.table()[0]) for c in r])
    return build3(im, names, 4, 0x7E)


VIEWS["ALL256"] = (CC3, "rgb", None, all256)
VIEWS["ALL16"] = (CC3, "rgb", None, lambda: all64(320, 16))
VIEWS["ALL4TEAL"] = (CC3, "rgb", None, lambda: all64(640, "TEAL"))
VIEWS["ALL4GREY"] = (CC3, "rgb", None, lambda: all64(640, "GREY"))
VIEWS["ALL2"] = (CC2, "cmp", None, lambda: all64(256, 2))
VIEWS["EGA2"] = (CC2, "cmp", None, lambda: ega(256, 2))


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in ONLY or VIEWS:
        machine, tv, ren, make = VIEWS[n]
        f, png = os.path.join(OUT, n + ".BIN"), os.path.join(OUT, n + ".png")
        open(f, "wb").write(make())
        env = dict(os.environ)
        if ren:
            env["SSRENDER"] = ren
        subprocess.run([XROAR, "-headless", "-m", machine, "-tv-input", tv, "-ccr", "simulated" if ren else "none",
                        "-run", f, "-trap", "seconds=12", "-trap-screenshot", png, "-timeout", "13"],
                       check=True, env=env, stdout=subprocess.DEVNULL)
        if os.path.exists(png[:-4] + "1.png"):            # (some builds number their shots)
            os.replace(png[:-4] + "1.png", png)
        print(n, os.path.getsize(f))
    if not ONLY:
        sheet()


def sheet():
    """every capture on one page, XRoar's dots untouched"""
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 16)
    T = (("DESK320", "320 x 225, 16 colors: the reference"), ("DESK640", "640 x 225, 4 colors: the largest"),
         ("START320", "320 x 225, the TIGER menu"), ("START640", "640 x 225, the TIGER menu"),
         ("WORK320", "320 x 225, at work"), ("WORK640", "640 x 225, at work"),
         ("DESK256", "256 x 192, 16 colors, Color Computer 3"), ("RG6TV", "256 x 192, Color Computer 2, color TV"),
         ("RG6BW", "256 x 192, Color Computer 2, black and white"), ("RG6GREEN", "256 x 192, Color Computer 2, green on a TV"))
    im = Image.new("RGB", (1296, 516 * 5), (60, 60, 66)); d = ImageDraw.Draw(im)
    for k, (n, t) in enumerate(T):
        x, y = k % 2 * 656, k // 2 * 516
        d.text((x + 8, y + 6), t, font=f, fill=(243, 243, 239))
        im.paste(Image.open(os.path.join(OUT, n + ".png")).convert("RGB"), (x, y + 30))
    im.save(os.path.join(OUT, "xroar-screens.png"))


if __name__ == "__main__":
    main()
