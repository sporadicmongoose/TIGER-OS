#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_tdraw.py - (2026-12-20) TigerDraw's parameters in sim6809 with the
real Kernal image: P0-P3 from the caller (r5L, r5H, r6L, r6H), a coordinate
taking Pn from an edge, TD_PARAM, TD_PADD, TD_IFP and TD_MEASURE (a width
from a string, as TD_TEXT measures it)."""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "art"))
import types                                                  # noqa: E402
_src = open(os.path.join(HERE, "test_snap.py")).read()
_src = _src[:_src.index("rnd = random.Random(682)")]          # its helpers only
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(_src, T.__file__, "exec"), T.__dict__)
SYM, MM, check = T.SYM, T.MM, T.check
T.FAIL.clear()
ROOT = os.path.join(HERE, "..")
B = os.path.join(ROOT, "build", "coco2")

# the module, position-independent: assembled again for its listing
lst = os.path.join(tempfile.mkdtemp(), "td.lst")
raw = lst[:-3] + "raw"
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "apps", "-DTARGET=2", "--format=raw", "--list=" + lst, "-o", raw,
                "apps/tdraw.asm"], cwd=ROOT, check=True)
TD = {}
for line in open(lst, errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in TD:
        TD[m.group(2)] = int(m.group(1), 16)
# (2026-12-28) "Display Calls", the calls for programs, a module of its own
clst, craw = lst[:-6] + "dc.lst", lst[:-6] + "dc.raw"
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                "-I", "apps", "-DTARGET=2", "--format=raw", "--list=" + clst, "-o", craw,
                "apps/dispcalls.asm"], cwd=ROOT, check=True)
DC = None
for line in open(clst, errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+dc_entry\s", line)
    if m and DC is None:
        DC = int(m.group(1), 16)
CONST = {}
for line in open(os.path.join(ROOT, "include", "theme.inc")):
    m = re.match(r"(\w+)\s+equ\s+(\$?[0-9A-Fa-f]+)", line)
    if m:
        v = m.group(2)
        CONST[m.group(1)] = int(v[1:], 16) if v.startswith("$") else int(v)

BASE, THEME = 0x5000, 0x6000
bus = T.Bus()
bus.m[0x68:0x6A], bus.m[0xAE] = b"\0\xFF", 191            # scrXMax, scrYMax: the Kernal's start-up sets them
mod = open(raw, "rb").read()
bus.m[BASE:BASE + len(mod)] = mod


def run(script, p=(0, 0, 0, 0), box=(50, 80, 100, 199)):
    """script 0 of a theme at THEME; returns the CPU"""
    bus.m[THEME:THEME + 256] = bytes(256)
    bus.m[THEME], bus.m[THEME + CONST["TH_SCR"] + 1] = 4, 32
    bus.m[THEME + 32:THEME + 32 + len(script)] = bytes(script)
    t = MM.get("thmPtr", 0x84B0)
    bus.m[t], bus.m[t + 1] = THEME >> 8, THEME & 255
    T.rect(bus, box[0], box[1], box[2], box[3])
    r5, r6 = MM["r5H"], MM["r6H"]           # r5L, r5H, r6L, r6H = P0-P3
    bus.m[MM["r5L"]], bus.m[MM["r5H"]], bus.m[MM["r6L"]], bus.m[MM["r6H"]] = p
    cpu = T.CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.s = 0, 0, 0, 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    cpu.pc = BASE + TD["td_main"]
    for _ in range(5000000):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit("TigerDraw did not return")


def param(n):
    return bus.m[BASE + TD["td_p"] + n]


def white():
    bus.m[T.SCREEN:T.SCREEN + 6144] = b"\xff" * 6144


C = CONST
P0, P1, P2, P3 = C["TD_P0"], C["TD_P1"], C["TD_P2"], C["TD_P3"]
T.call(bus, "k_SetPattern", 1)              # solid black (the screen's 0)
_f = open(os.path.join(B, "tiger8.bin"), "rb").read()
bus.m[SYM["SYSFONT"]:SYM["SYSFONT"] + len(_f)] = _f       # SYSFONT, as start-up reads it
bus.m[SYM["sf_inb"]] = 0                   # (the font in RAM, not a block)
bus.m[SYM["t_fblk"]] = 0
T.call(bus, "k_UseSystemFont")

print("parameters in coordinates")
white()
# a rectangle P0 in from the left, P1 in from the right, the box's rows
run([C["TD_RECTS"], 1, P0, 0, 0x80 | P1, 0x80 | 0, 0], p=(8, 16, 0, 0))
row = lambda r: bytes(bus.m[T.SCREEN + r * 32:T.SCREEN + r * 32 + 32])
r = row(60)
check("P0 8 from the left: dots 108 on (byte 13 = $F0)", r[13] == 0xF0)
check("bytes 14-22 black", r[14:23] == bytes(9))
check("P1 16 from the right: dot 183 the last (byte 23 white)", r[23] == 0xFF)
check("rows 50-80 drawn, 49 and 81 not", row(50)[16] == 0 and row(80)[16] == 0
      and row(49)[16] == 0xFF and row(81)[16] == 0xFF)

print("TD_PARAM, TD_PADD, TD_IFP")
white()
run([C["TD_PARAM"], 2, 20, C["TD_PADD"], 2, 0, 0], p=(4, 0, 0, 0))
check("P2 = 20 + P0 (4) = 24 (%d)" % param(2), param(2) == 24)
run([C["TD_PARAM"], 1, 250, C["TD_PADD"], 1, 1, 0])
check("a sum stops at 255 (%d)" % param(1), param(1) == 255)
white()
skip = [C["TD_RECTS"], 1, 0, 0, 0x80, 0x80]
run([C["TD_IFP"], 3, len(skip)] + skip + [0], p=(0, 0, 0, 0))
check("TD_IFP: P3 0, the rectangle skipped", row(60)[16] == 0xFF)
run([C["TD_IFP"], 3, len(skip)] + skip + [0], p=(0, 0, 0, 1))
check("TD_IFP: P3 1, the rectangle drawn", row(60)[16] == 0)

print("TD_MEASURE")
def cw(ch, bold=False):
    bus.m[0xB8] = 0x40 if bold else 0       # currentMode (SET_BOLD)
    cpu = T.call(bus, "k_GetCharWidth", ord(ch)) if "k_GetCharWidth" in SYM else None
    return cpu.a if cpu else None
w = sum(cw(c) for c in "Composite")
run([C["TD_MEASURE"], 0, 3] + list(b"Composite") + [0, 0])
check("P0 = width of 'Composite' (%d) + 6 = %d" % (w, param(0)), param(0) == w + 6)
wb = sum(cw(c, True) + 1 for c in "OK")
run([C["TD_MEASURE"], 1, 0x80 | 2] + list(b"OK") + [0, 0])
check("bold 'OK': %d + 4 = %d" % (wb, param(1)), param(1) == wb + 4)
check("currentMode put back", bus.m[0xB8] == 0x40)
run([C["TD_MEASURE"], 2, 120] + list(b"Composite") + [0, 0])
check("past 255: 255 (%d)" % param(2), param(2) == 255)

print("the script asked for, whatever P0-P3 hold (2026-12-22)")
# r5L used to land in A, the script's number: with any P0 but 0 another
# script ran, and RoundBox's boxes went missing (0.779-0.786)
box = [C["TD_RECTS"], 1, 0, 0, 0x80, 0x80, 0]
white()
run(box, p=(0x12, 0x34, 0x56, 0x78))
check("script 0 drawn with P0 $12", bus.m[T.SCREEN + 60 * 32 + 16] == 0)

print("the Display Manager's two ways in (2026-12-22)")
TKIX = 0x91FE
def enter(tkix, a=0, b=0, x=0, pc=None):
    cpu = T.CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.s = 0, a, b, x, 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    bus.m[TKIX] = tkix
    cpu.pc = BASE + TD["dm_entry"] if pc is None else pc
    for _ in range(5000000):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit("the Display Manager did not return")
# tkIx $FF: a script (TigerDraw), as the Kernal's stub calls it
white()
bus.m[THEME + 32:THEME + 32 + len(box)] = bytes(box)
T.rect(bus, 50, 80, 100, 199)
enter(0xFF, a=0, b=0)
check("tkIx $FF: script 0 drawn", bus.m[T.SCREEN + 60 * 32 + 16] == 0)
# tkIx 105 in "Display Calls": DM_FILL, rows 10-19, dots 64-127, black
white()
CALLS = 0x6800
code = open(craw, "rb").read()
bus.m[CALLS:CALLS + len(code)] = code
pat = 0x7400
bus.m[pat:pat + 8] = b"\xff" * 8
T.rect(bus, 10, 19, 64, 127)
bus.m[MM["r5L"]] = bus.m[MM["r5H"]] = 0
cpu = enter(105, x=pat, pc=CALLS + DC)
check("DM_FILL: carry clear", (cpu.cc & 1) == 0)
check("DM_FILL: rows 10-19, bytes 8-15 black", all(bus.m[T.SCREEN + r * 32 + c] == 0
      for r in range(10, 20) for c in range(8, 16)))
check("DM_FILL: byte 7 and row 9 untouched", bus.m[T.SCREEN + 12 * 32 + 7] == 0xFF
      and bus.m[T.SCREEN + 9 * 32 + 10] == 0xFF)

bus.m[T.SCREEN + 12 * 32 + 9] = 0x55
cpu = enter(0xFF, pc=CALLS + DC)
check("tkIx $FF (loading it): nothing drawn, carry clear",
      (cpu.cc & 1) == 0 and bus.m[T.SCREEN + 12 * 32 + 9] == 0x55)

print("the theme's extras (2026-12-30)")
bus.m[MM["scrWidth"]:MM["scrWidth"] + 2], bus.m[MM["scrHeight"]] = b"\1\0", 192   # (as the Kernal's start-up)
import mkextras, mktheme                                       # noqa: E402
from gui_assets import ASSETS                                  # noqa: E402
base, ext = mktheme.record(mktheme.THEMES["TIGER"]), mkextras.record()


def theme(ver, more=b""):
    bus.m[THEME:THEME + 1536] = (base.ljust(512, b"\0") + (more or ext)).ljust(1536, b"\xAA")
    bus.m[THEME] = ver
    white()


def dots(y, x, h, w):
    return ["".join(".#"[not bus.m[T.SCREEN + (y + j) * 32 + (x + i) // 8] >> (7 - (x + i) % 8) & 1]
                    for i in range(w)) for j in range(h)]


def draw(n, flags=0, box=(50, 57, 100, 107)):
    T.rect(bus, *box)
    enter(0xFF, a=n, b=flags)
    return sum(r.count("#") for r in dots(0, 0, 192, 256))


theme(5)
draw(19)
check("the start button: the emblem of art/gui_assets.py", dots(50, 100, 8, 8) == list(ASSETS["emblem"][0]))
theme(5)
check("a script that calls another of the extras (13: 12)", draw(13, box=(50, 62, 0, 255)) == 256)
theme(5)
check("one the theme leaves out (22), past the last (31, 32)", draw(22) + draw(31) + draw(32) == 0)
theme(4)
check("no extras: nothing drawn, script 0 as ever", draw(19) + draw(28, 1) == 0 and draw(0) > 0)
theme(5)
check("with extras: scripts 0 to 11 from the first record", draw(0) > 0 and draw(5, 1) > 0)
for k, (name, (rows, _)) in enumerate(ASSETS.items()):         # each picture, at an odd place, black and then white over it
    prog = bytes([29, k, 0, 0, 0xFF, 29, k, 0, 0, 0, 29, k, 0, 0, 0xFF, 29, 99, 0, 0, 0xFF, 0])
    x2 = bytearray(ext) + prog
    at = CONST["XT_SCR"] + 2 * (28 - 12)
    x2[at], x2[at + 1] = len(ext) >> 8, len(ext) & 255
    theme(5, bytes(x2))
    draw(28, box=(33, 60, 77, 120))
    if dots(33, 77, len(rows), len(rows[0])) != list(rows):
        T.FAIL.append("picture %d %s" % (k, name))
    theme(5, bytes(x2[:len(ext)]) + prog[:10] + b"\0")
    if draw(28, box=(33, 60, 77, 120)):
        T.FAIL.append("picture %d %s in white" % (k, name))
check("TD_ASSET: %d pictures, black and white, an unknown one skipped" % len(ASSETS), not T.FAIL)

if T.FAIL:
    print("%d failed" % len(T.FAIL)); sys.exit(1)
print("test_tdraw: all passed.")
