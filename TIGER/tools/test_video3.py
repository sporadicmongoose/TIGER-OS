#!/usr/bin/env python3
"""test_video3.py - the Color Computer 3's video driver (drivers/video3.asm)
on the 6809 simulator, with a model of the GIME's registers, its MMU's
paging window (segment 1) and 512K or 128K of RAM. The Kernal calls it
makes (MouseOff, MouseUp, RecoverRectangle, ArtPhase) are returns here.
Checks, for every GIME mode at 192, 200 and 225 lines:
- VidFull: INIT0's Color Computer 2 bit off, VMODE graphics, VRES (lines,
  bytes a row, colours), the start address, the border, TIGER's palette;
  the record (width, lines, colours, bytes a row, size, blocks);
- a screen of more than 6K in free blocks next to each other, marked in
  VM_SB and cleared; a smaller one in the GUI screen's memory, cleared;
- VidMap's address and bytes left; VidPalette;
- VidGUI: the GIME, the palette, the window and the blocks as before.
And: VidModes' list on a Color Computer 3 and without the GIME, a GIME
mode refused without the GIME, a bad mode or line count refused, no room
for a big screen, PMODE 0-3 as the Color Computer 2's driver."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
DONE, STACK_TOP, MOD_BASE = 0xDEAD, 0x8000, 0x5000


def sym(path, name):
    for line in open(path):
        m = re.match(r"%s\s+equ\s+\$([0-9A-Fa-f]+)" % name, line)
        if m:
            return int(m.group(1), 16)
        m = re.match(r"%s\s+jmp\s+\S+\s*;\s*\$([0-9A-Fa-f]+)" % name, line)
        if m:
            return int(m.group(1), 16)
    raise KeyError(name)


MEMMAP = os.path.join(HERE, "..", "include", "memmap.inc")
VIDFULL, VIDCFG, MMUKIND, MOOHN, MOOHB0 = (sym(MEMMAP, n) for n in
                                           ("vidFull", "vidCfg", "mmuKind", "moohN", "moohB0"))
TICKRATE, VM_SB, WIN3 = sym(MEMMAP, "tickRate"), sym(MEMMAP, "VM_SB"), sym(MEMMAP, "win3")
STUBS = [sym(os.path.join(BUILD, "geosjt.inc"), n) for n in ("MouseOff", "MouseUp", "RecoverRectangle")]
STUBS.append(sym(os.path.join(BUILD, "tigerjt.inc"), "ArtPhase"))
WIN_TR = 0xFFA1
GIME_PAL_GUI = [0x12, 0x36, 0x09, 0x24, 0x3F, 0x1B, 0x2D, 0x26,
                0x00, 0x12, 0x00, 0x3F, 0x00, 0x12, 0x00, 0x26]   # (a GUI palette)
TIGER16 = [0x00, 0x3E, 0x38, 0x26, 0x3F, 0x24, 0x12, 0x09,
           0x36, 0x1B, 0x2D, 0x07, 0x22, 0x02, 0x01, 0x0B]
MODES = [(w, 2) for w in (128, 160, 256, 320, 512, 640)] + \
        [(w, 4) for w in (64, 80, 128, 160, 256, 320, 512, 640)] + \
        [(w, 16) for w in (40, 64, 80, 128, 160, 256, 320)]
LINES = [(192, 0x00), (200, 0x20), (225, 0x60)]

fails = []


def check(name, ok, detail=""):
    if not ok:
        print("  %-62s FAIL  %s" % (name, detail))
        fails.append(name)
    return ok


class Bus:
    def __init__(self, kind=2, ram=512):
        self.m = bytearray(65536)
        self.phys = bytearray(512 * 1024)
        self.m[MMUKIND] = kind
        if kind == 2:
            self.m[MOOHB0], self.m[MOOHN] = (0x00, 56) if ram == 512 else (0x30, 8)
        self.m[TICKRATE] = 60
        for a in STUBS:
            self.m[a] = 0x39
        self.gime = {}
        self.m[WIN_TR] = 0x39
        self.m[WIN3] = 0x39
        for i, c in enumerate(GIME_PAL_GUI):
            self.m[0xFFB0 + i] = c
        self.cpu = CPU(self)
        mod = open(os.path.join(BUILD, "video3.mod"), "rb").read()
        self.m[MOD_BASE:MOD_BASE + len(mod)] = mod
        exp = (mod[9] << 8) | mod[10]
        self.exports = [MOD_BASE + ((mod[exp + 2 * i] << 8) | mod[exp + 2 * i + 1]) for i in range(8)]

    def read(self, a):
        if 0x2000 <= a < 0x4000:
            return self.phys[(self.m[WIN_TR] & 0x3F) * 8192 + a - 0x2000]
        if 0xFFB0 <= a < 0xFFC0 or a == WIN_TR:
            return self.m[a] | 0xC0                 # (the top bits float)
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if 0x2000 <= a < 0x4000:
            self.phys[(self.m[WIN_TR] & 0x3F) * 8192 + a - 0x2000] = v
            return
        if 0xFF90 <= a <= 0xFF9F:
            self.gime[a] = v
        self.m[a] = v

    def w16(self, a):
        return (self.m[a] << 8) | self.m[a + 1]

    def call(self, n, a=0, b=0, x=0, y=0):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.a, c.b, c.x, c.y, c.cc, c.pc = a, b, x, y, 0x50, self.exports[n]
        for _ in range(2000000):
            if c.pc == DONE:
                return c
            c.step()
        raise RuntimeError("export %d did not return" % n)

    def sb_used(self):
        return [s for s in range(self.m[MOOHN]) if self.m[VM_SB + s // 8] & (0x80 >> (s % 8))]


def modes_list(bus):
    x = bus.call(2).x
    n = bus.m[x]
    out = []
    for i in range(n):
        e = x + 1 + 5 * i
        out.append((bus.m[e], bus.w16(e + 1), bus.m[e + 3], bus.m[e + 4]))
    return out


def every_mode(ram):
    bus = Bus(2, ram)
    print(" a %dK Color Computer 3:" % ram)
    lst = modes_list(bus)
    check("VidModes: the GUI, PMODE 0-3 and 21 GIME modes", len(lst) == 26, len(lst))
    check("VidModes: the GIME modes listed in order",
          [(w, c) for (_, w, _, c) in lst[5:]] == MODES and
          [n for (n, _, _, _) in lst[5:]] == list(range(0x10, 0x25)), lst[5:8])
    # something of the VM Manager's already in the lowest slot
    bus.m[VM_SB] = 0x80
    done = 0
    for i, (w, cols) in enumerate(MODES):
        for lsel, (lines, lpf) in enumerate(LINES):
            bpr = w * {2: 1, 4: 2, 16: 4}[cols] // 8
            size = bpr * lines
            blks = 0 if size <= 6144 else (size + 8191) // 8192
            tag = "%dx%dx%d" % (w, lines, cols)
            bus.gime.clear()
            for k in range(0x0400, 0x1C00):
                bus.m[k] = 0x55
            bus.phys[:] = b"\x55" * len(bus.phys)
            c = bus.call(3, a=0x10 + i, b=lsel)
            if not check(tag + ": VidFull", not (c.cc & 1), (c.cc, hex(c.x))):
                continue
            r = c.x
            ok = check(tag + ": the record",
                       (bus.m[r], bus.w16(r + 1), bus.w16(r + 3), bus.m[r + 5], bus.w16(r + 6),
                        bus.w16(r + 8), bus.m[r + 10]) == (0x10 + i, w, lines, cols, bpr, size, blks),
                       [bus.m[r + k] for k in range(12)])
            hres = {16: 0, 20: 1, 32: 2, 40: 3, 64: 4, 80: 5, 128: 6, 160: 7}[bpr]
            cres = {2: 0, 4: 1, 16: 2}[cols]
            g = bus.gime
            ok &= check(tag + ": INIT0, VMODE, VRES, border",
                        g.get(0xFF90) == 0x4C and g.get(0xFF98) == 0x80
                        and g.get(0xFF99) == lpf | hres << 2 | cres and g.get(0xFF9A) == 0,
                        {hex(k): hex(v) for k, v in g.items()})
            voff = (g.get(0xFF9D, 0) << 11) | (g.get(0xFF9E, 0) << 3)
            if blks:
                b0 = bus.m[r + 11]
                slots = bus.sb_used()
                s0 = b0 - bus.m[MOOHB0]
                ok &= check(tag + ": blocks taken from the top, next to each other",
                            slots == [0] + list(range(s0, s0 + blks)) and s0 + blks == bus.m[MOOHN], slots)
                ok &= check(tag + ": the GIME shows them", voff == b0 * 8192, hex(voff))
                ok &= check(tag + ": the screen cleared",
                            bus.phys[b0 * 8192:b0 * 8192 + size] == bytes(size))
                last = size - 1
                cm = bus.call(7, a=last >> 8, b=last & 0xFF)
                ok &= check(tag + ": VidMap of the last byte",
                            not (cm.cc & 1) and cm.y == 0x2000 + (last & 0x1FFF) and cm.x == 1
                            and bus.m[WIN_TR] == b0 + (last >> 13) and bus.m[WIN3] == bus.m[WIN_TR],
                            (hex(cm.y), cm.x, hex(bus.m[WIN_TR])))
                cm = bus.call(7, a=0x20, b=0x00)                # (8192: the second block)
                ok &= blks < 2 or check(tag + ": VidMap at 8192",
                            not (cm.cc & 1) and cm.y == 0x2000 and cm.x == min(8192, size - 8192)
                            and bus.m[WIN_TR] == b0 + 1, (hex(cm.y), cm.x))
            else:
                ok &= check(tag + ": in the GUI screen's memory, nothing taken",
                            voff == 0x70400 and bus.sb_used() == [0], hex(voff))
                ok &= check(tag + ": the screen cleared", bus.m[0x0400:0x1C00] == bytes(6144))
                cm = bus.call(7, a=0, b=10)
                ok &= check(tag + ": VidMap", cm.y == 0x040A and cm.x == size - 10, (hex(cm.y), cm.x))
            cm = bus.call(7, a=size >> 8, b=size & 0xFF)
            ok &= check(tag + ": VidMap past the end refused", cm.cc & 1)
            ok &= check(tag + ": TIGER's palette", list(bus.m[0xFFB0:0xFFC0]) == TIGER16)
            bus.call(6, a=5, b=0x3F)
            ok &= check(tag + ": VidPalette", bus.m[0xFFB5] == 0x3F)
            cg = bus.call(4)
            g = bus.gime
            ok &= check(tag + ": VidGUI: the GIME's Color Computer 2 mode",
                        not (cg.cc & 1) and g.get(0xFF90) == 0xCC and g.get(0xFF98) == 0
                        and g.get(0xFF99) == 0 and g.get(0xFF9D) == 0xE0 and g.get(0xFF9E) == 0,
                        {hex(k): hex(v) for k, v in g.items()})
            ok &= check(tag + ": VidGUI: the palette, window, blocks, vidFull",
                        list(bus.m[0xFFB0:0xFFC0]) == GIME_PAL_GUI and bus.m[WIN_TR] == 0x39
                        and bus.m[WIN3] == 0x39 and bus.sb_used() == [0] and bus.m[VIDFULL] == 0)
            done += ok
    print("  %d of %d modes x lines right" % (done, len(MODES) * 3))
    return bus


def edges():
    print(" the edges:")
    bus = Bus(2, 512)
    c = bus.call(3, a=0x25, b=0)
    check("a mode past $24 refused", c.cc & 1 and c.x == 17)
    c = bus.call(3, a=0x10, b=3)
    check("a line count past 2 refused", c.cc & 1)
    c = bus.call(3, a=4, b=0)
    check("mode 4 (between PMODE and GIME) refused", c.cc & 1)
    c = bus.call(6, a=1, b=1)
    check("VidPalette with no GIME mode on refused", c.cc & 1 and bus.m[0xFFB1] == GIME_PAL_GUI[1])
    c = bus.call(7, a=0, b=0)
    check("VidMap with no GIME mode on refused", c.cc & 1)
    bus.m[VIDFULL] = 0
    c = bus.call(3, a=0x1D, b=2)
    c2 = bus.call(3, a=0x10, b=0)
    check("a second VidFull before VidGUI refused", c2.cc & 1)
    bus.call(4)
    # 128K: 8 blocks; 6 already taken by the VM Manager: no room for 5
    bus = Bus(2, 128)
    bus.m[VM_SB] = 0xFC
    c = bus.call(3, a=0x1D, b=2)
    check("no 5 free blocks: carry set, INSUFF_SPACE, nothing taken",
          c.cc & 1 and c.x == 3 and bus.m[VM_SB] == 0xFC and bus.m[VIDFULL] == 0)
    bus.m[VM_SB] = 0x00
    c = bus.call(3, a=0x1D, b=2)
    check("128K: 640 x 225 x 4 in blocks $33-$37", not (c.cc & 1) and bus.m[c.x + 11] == 0x33,
          bus.m[c.x + 11])
    bus.call(4)
    # PAL: VMODE's 50 Hz bit
    bus.m[TICKRATE] = 50
    c = bus.call(3, a=0x12, b=0)
    check("PAL: VMODE's 50 Hz bit", bus.gime.get(0xFF98) == 0x88)
    bus.call(4)
    # PMODE 3 as the Color Computer 2's: no GIME register written
    bus.gime.clear()
    c = bus.call(3, a=3, b=1)
    check("PMODE 3: vidFull 4, the GIME left alone", not (c.cc & 1) and bus.m[VIDFULL] == 4
          and not any(k in bus.gime for k in (0xFF90, 0xFF98, 0xFF99)))
    c = bus.call(3, a=0x10, b=0)
    check("a GIME mode while a PMODE is on refused", c.cc & 1)
    bus.call(4)
    check("VidGUI from PMODE 3", bus.m[VIDFULL] == 0)
    # without the GIME
    for kind, name in ((0, "a Color Computer 2"), (1, "a MOOH")):
        bus = Bus(kind)
        lst = modes_list(bus)
        check(name + ": VidModes lists the five", len(lst) == 5, len(lst))
        c = bus.call(3, a=0x12, b=0)
        check(name + ": a GIME mode refused", c.cc & 1 and bus.m[VIDFULL] == 0)
        c = bus.call(3, a=1, b=0)
        check(name + ": PMODE 1 as ever", not (c.cc & 1) and bus.m[VIDFULL] == 2)


def main():
    every_mode(512)
    every_mode(128)
    edges()
    print("test_video3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
