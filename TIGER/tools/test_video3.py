#!/usr/bin/env python3
"""test_video3.py - the video driver ("Video", drivers/video.asm, and the
Color Computer 3's "GIME Video" it loads, drivers/video3.asm) on the 6809
simulator, with a model of the GIME's registers, its MMU's paging window
(segment 1) and 512K or 128K of RAM. The Kernal calls it makes (MouseOff,
MouseUp, RecoverRectangle, ArtPhase) are returns here; the 60 Hz tick
($40) counts on by itself. Checks:
- VidFull for every GIME mode at 192, 200 and 225 lines: the GIME's
  registers, the record (no addresses), the screen's blocks (from the top
  of VM_SB, next to each other) or the GUI screen's memory, cleared, the
  program's colours (RGB, and composite through v_cmp);
- DvBlit in each format, DvFill (solid and a pattern), DvScroll (up and
  down), in every mode: the bytes that land in the screen;
- two screens and DvFlip; mode 4 on a Color Computer 3 (pairs to colours);
- VidPalette (one, all, read back), VidApply's monitor change;
- VidGUI: the GIME, the GUI's colours from the table, the window and the
  blocks as before; nothing read back from the palette;
- the mode list; without the GIME, the VDG modes 0-4 only and the Dv calls refused;
- DvSave / DvRestore (packed rows) to and from base memory and a VM
  handle, whole screens and parts, no room, another rectangle; DvBlit
  from a VM handle; the caller's r0-r5, v1 and window kept;
- GIME Video loaded (md_load) only for a GIME screen, let go (md_free) by
  VidGUI or a refused VidFull; never on a Color Computer 2; not there:
  VidFull refused, nothing else changed;
- (2026-12-26) the colour desks through "GIME Desk" (drivers/desk3.asm),
  and DvSave / DvRestore through "GIME Save" (drivers/save3.asm, linked
  to GIME Video where it is loaded), each loaded by Video only for its
  calls and let go after; the sizes of GIME Video, GIME Desk, GIME Save."""
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
DONE, STACK_TOP, MOD_BASE, MOD2_BASE, MOD3_BASE, MOD4_BASE = 0xFF1D, 0x8000, 0x5000, 0x6400, 0x4000, 0x4900
SRC = 0x6000                                                 # a buffer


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
SCRW = sym(MEMMAP, "scrWidth")
GIMENAT = sym(MEMMAP, "gimeNat")
TICKRATE, VM_SB, WIN3 = sym(MEMMAP, "tickRate"), sym(MEMMAP, "VM_SB"), sym(MEMMAP, "win3")
STUBS = [sym(os.path.join(BUILD, "geosjt.inc"), n) for n in ("MouseOff", "MouseUp", "RecoverRectangle")]
STUBS.append(sym(os.path.join(BUILD, "tigerjt.inc"), "ArtPhase"))
VREAD, VWRITE, VFLUSH = (sym(os.path.join(BUILD, "tigerjt.inc"), n) for n in ("VRead", "VWrite", "VFlush"))
V1, INV_RECORD = 0x78, 8
LST = open(os.path.join(BUILD, "video3.lst")).read()
KSYMS = os.path.join(BUILD, "ksyms.inc")
V3K = os.path.join(BUILD, "v3k.inc")
MD_LOAD, MD_FREE, MDL_D, MD_GO = (sym(KSYMS, n) for n in ("md_load", "md_free", "mdl_d", "md_go"))
MOD5_BASE = 0x7000                                          # (2026-12-28) the full part
MM_NEWTOP, MM_LOCK, MM_DISPOSE, G_DIRTY, DK_LIVE = (sym(V3K, n) for n in ("mm_newtop", "mm_lock", "mm_dispose", "g_dirty", "dk_live"))
DK_HANDLE = 7                                       # (the handle the trap hands out)
SV_IRQ, IRQ_RTS, POOL = 0x010C, 0x0131, 0x7A00   # (the desk: its old handler, its pages)
FILE_NOT_FOUND = 10


def lsym(name):
    """a GIME Video symbol, where the test loads it"""
    m = re.search(r"^([0-9A-F]{4}) \S*\s+\(.*?\):\d+\s+%s\s" % name, LST, re.M)
    return MOD2_BASE + int(m.group(1), 16)


VLST = open(os.path.join(BUILD, "video.lst")).read()


def lsym_k(name):                              # (2026-12-27) GIME Desk's own
    for l in open(os.path.join(BUILD, "desk3.lst")):
        f = l.split()
        if len(f) > 3 and re.match(r"[0-9A-F]{4}$", f[0]) and re.search(r"\):\d+\s+" + name + r"\s", l):
            return MOD3_BASE + int(f[0], 16)
    raise KeyError(name)


def lsym_v(name):
    """a Video symbol"""
    m = re.search(r"^([0-9A-F]{4}) \S*\s+\(.*?\):\d+\s+%s\s" % name, VLST, re.M)
    return MOD_BASE + int(m.group(1), 16)


V = {n: lsym(n) for n in ("v_b0", "v_ppg", "v_draw", "v_show", "v_ibpr", "v_pages", "v_cmp")}
WIN_TR, TICKS = 0xFFA1, 0x40
GPAL_RGB = [18, 36, 11, 7, 63, 31, 9, 38, 0, 18, 0, 63, 0, 18, 0, 38]
GPAL_CMP = [18, 54, 9, 36, 63, 27, 45, 38, 0, 18, 0, 63, 0, 18, 0, 38]
TIGER16 = [0x00, 0x3E, 0x38, 0x26, 0x3F, 0x24, 0x12, 0x09,
           0x36, 0x1B, 0x2D, 0x07, 0x22, 0x02, 0x01, 0x0B]


def gui_pal(monitor, paper=63):
    """the GUI's colours: the Color Computer 2 mode's, 0 and 1 the GIME's own mode's"""
    return [0, paper] + (GPAL_CMP if monitor else GPAL_RGB)[2:]


def native(bus, paper=63):
    """the 256 x 192 screen in the GIME's own mode: 2 colours, 32 bytes a row, at $70400"""
    m = bus.m
    return (m[0xFF90] == 0x4C and m[0xFF98] == 0x80 and m[0xFF99] == 0x08 and m[0xFF9A] == paper
            and bus.w16(0xFF9D) == 0xE080
            and list(m[0xFFB0:0xFFB2]) == [0, paper] and m[GIMENAT] == 0x80)


MODES = [(w, 2) for w in (128, 160, 256, 320, 512, 640)] + \
        [(w, 4) for w in (64, 80, 128, 160, 256, 320, 512, 640)] + \
        [(w, 16) for w in (40, 64, 80, 128, 160, 256, 320)]
LINES = [(192, 0x00), (200, 0x20), (225, 0x60)]
LB = {2: 0, 4: 1, 16: 2}

fails = []


def check(name, ok, detail=""):
    if not ok:
        print("  %-62s FAIL  %s" % (name, detail))
        fails.append(name)
    return bool(ok)


class Bus:
    def __init__(self, kind=2, ram=512, monitor=0):
        self.m = bytearray(65536)
        self.phys = bytearray(512 * 1024)
        self.m[MMUKIND] = kind
        if kind == 2:
            self.m[MOOHB0], self.m[MOOHN] = (0x00, 56) if ram == 512 else (0x30, 8)
        self.m[TICKRATE] = 60
        self.m[SCRW:SCRW + 3] = 1, 0, 192           # (2026-12-28: the GUI's size)
        self.m[0x69], self.m[0xAE] = 255, 191       # (scrXMax, scrYMax)
        self.m[VIDCFG + 6] = monitor
        for a in STUBS:
            self.m[a] = 0x39
        self.gime = {}
        self.pal_reads = 0
        self.m[WIN_TR] = 0x39
        self.m[0xFFA6] = 0x3E
        self.m[WIN3] = 0x39
        self.cpu = CPU(self)
        self.cpu.h6309 = H6309[0]                   # (2026-12-22: TFM paths)
        self.cpu.w = 0x5A5A
        mod = open(os.path.join(BUILD, "video.mod"), "rb").read()
        self.m[MOD_BASE:MOD_BASE + len(mod)] = mod
        exp = (mod[9] << 8) | mod[10]
        self.exports = [MOD_BASE + ((mod[exp + 2 * i] << 8) | mod[exp + 2 * i + 1]) for i in range(17)]
        g = open(os.path.join(BUILD, "video3.mod"), "rb").read()  # (in place; md_load
        self.m[MOD2_BASE:MOD2_BASE + len(g)] = g                  #   fills the vectors)
        gexp = (g[9] << 8) | g[10]
        self.gvec = [MOD2_BASE + ((g[gexp + 2 * i] << 8) | g[gexp + 2 * i + 1]) for i in range(10)]
        k = open(os.path.join(BUILD, "desk3.mod"), "rb").read()   # (2026-12-26: GIME Desk)
        self.m[MOD3_BASE:MOD3_BASE + len(k)] = k
        kexp = (k[9] << 8) | k[10]
        self.kvec = [MOD3_BASE + ((k[kexp] << 8) | k[kexp + 1])]
        sv = open(os.path.join(BUILD, "save3.mod"), "rb").read()  # (2026-12-26: GIME Save)
        self.m[MOD4_BASE:MOD4_BASE + len(sv)] = sv
        sexp = (sv[9] << 8) | sv[10]
        self.svec = [MOD4_BASE + ((sv[sexp + 2 * i] << 8) | sv[sexp + 2 * i + 1]) for i in range(3)]
        self.sloads = self.sfrees = self.ffrees = 0
        self.swap = self.opened = None
        self.info_on = 0
        self.loads = self.frees = 0
        self.dloads = self.dfrees = 0
        self.gfail = self.kfail = False
        self.vm = {}                    # VM handles: bytes
        self.vmcalls = 0
        self.m[G_DIRTY] = 0x39          # (the Kernal's hook: an RTS)
        self.m[SV_IRQ], self.m[SV_IRQ + 1], self.m[SV_IRQ + 2] = 0x7E, IRQ_RTS >> 8, IRQ_RTS & 255
        self.m[IRQ_RTS] = 0x39          # (the Kernal's IRQ, here an RTS)
        self.allocs = self.rels = 0
        self.nopool = False

    def read(self, a):
        if 0xC000 <= a < 0xE000 and self.m[0xFFA6] != 0x3E:  # (2026-12-27: the desk's work)
            return self.phys[(self.m[0xFFA6] & 0x3F) * 8192 + a - 0xC000]
        if 0x2000 <= a < 0x4000:
            return self.phys[(self.m[WIN_TR] & 0x3F) * 8192 + a - 0x2000]
        if 0xFFB0 <= a < 0xFFC0:
            self.pal_reads += 1
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if 0xC000 <= a < 0xE000 and self.m[0xFFA6] != 0x3E:
            self.phys[(self.m[0xFFA6] & 0x3F) * 8192 + a - 0xC000] = v
            return
        if 0x2000 <= a < 0x4000:
            self.phys[(self.m[WIN_TR] & 0x3F) * 8192 + a - 0x2000] = v
            return
        if 0xFF90 <= a <= 0xFF9F:
            self.gime[a] = v
        self.m[a] = v

    def w16(self, a):
        return (self.m[a] << 8) | self.m[a + 1]

    def put16(self, a, v):
        self.m[a], self.m[a + 1] = (v >> 8) & 0xFF, v & 0xFF

    def call_at(self, pc, a=0, b=0):
        """a routine at pc (the desk's), as call"""
        self.exports.append(pc)
        try:
            return self.call(len(self.exports) - 1, a=a, b=b)
        finally:
            self.exports.pop()

    def call(self, n, a=0, b=0, x=0, y=0, regs=None):
        if regs:
            for k, v in regs.items():
                self.put16(2 * k, v)
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.a, c.b, c.x, c.y, c.cc, c.pc = a, b, x, y, 0x50, self.exports[n]
        for i in range(4000000):
            if c.pc == DONE:
                assert self.m[0xFFA6] == 0x3E, "segment 6 not put back"
                return c
            if c.pc == MD_GO:
                self.full_part(c)
                continue
            if c.pc in (MD_LOAD, MD_FREE):
                self.kernal(c)
                continue
            if c.pc in (VREAD, VWRITE, VFLUSH):
                self.vmcall(c)
                continue
            if c.pc in (MM_NEWTOP, MM_LOCK, MM_DISPOSE):
                if c.pc == MM_NEWTOP:
                    if self.nopool or c.b != 1:
                        c.cc |= 1
                    else:
                        c.a, c.cc = DK_HANDLE, c.cc & 0xFE
                        self.allocs += 1
                elif c.pc == MM_LOCK:
                    c.x, c.cc = (POOL if c.a == DK_HANDLE else 0), c.cc & 0xFE
                else:
                    self.rels += 1 if c.a == DK_HANDLE else 100
                c.pc = self.w16(c.s)
                c.s += 2
                continue
            c.step()
            if i % 3000 == 2999:
                self.put16(TICKS, (self.w16(TICKS) + 1) & 0xFFFF)
        raise RuntimeError("export %d did not return" % n)

    def full_part(self, c):
        """md_go (X a descriptor, B a routine; D X Y U on the stack): the
        driver's full part, opened by its pipe name (2026-12-28)"""
        x, n = c.x, self.info_on or c.b // 2
        name = bytearray()
        p = self.w16(x + 2)
        while self.m[p]:
            name.append(self.m[p])
            p += 1
        self.opened = name.decode()
        mod = open(os.path.join(BUILD, {"Display.VDG": "vidvdg.mod", "Display.GIME": "vidgime.mod"}[self.swap or self.opened]), "rb").read()
        self.m[MOD5_BASE:MOD5_BASE + len(mod)] = mod
        self.m[x] = 0x23
        exp = (mod[9] << 8) | mod[10]
        c.a, c.b, c.x, c.y, c.u = self.m[c.s], self.m[c.s + 1], self.w16(c.s + 2), self.w16(c.s + 4), self.w16(c.s + 6)
        c.s += 8
        c.pc = MOD5_BASE + ((mod[exp + 2 * n] << 8) | mod[exp + 2 * n + 1])

    def kernal(self, c):
        """md_load (mdl_d's module: GIME Video) and md_free (X)"""
        if c.pc == MD_LOAD:
            d = self.w16(MDL_D)
            name = bytes(self.m[self.w16(d + 2):self.w16(d + 2) + 10])
            if not (self.gfail or self.kfail) and name == b"GIME Desk\0" and self.m[d + 1] == 1:
                self.m[d] = 0x21
                self.put16(d + 4, self.kvec[0])
                c.x, c.cc = 0, c.cc & 0xFE
                self.dloads += 1
            elif not self.gfail and name == b"GIME Save\0" and self.m[d + 1] == 3:
                self.m[d] = 0x22
                for i, v in enumerate(self.svec):
                    self.put16(d + 4 + 2 * i, v)
                c.x, c.cc = 0, c.cc & 0xFE
                self.sloads += 1
            elif self.gfail or name != b"GIME Video" or self.m[d + 1] != 10:
                c.x, c.cc = FILE_NOT_FOUND, c.cc | 1
            else:
                self.m[d] = 0x20
                for i, v in enumerate(self.gvec):
                    self.put16(d + 4 + 2 * i, v)
                c.x, c.cc = 0, c.cc & 0xFE
                self.loads += 1
        else:
            if self.m[c.x] != 0xFF:
                self.m[c.x] = 0xFF
                if c.x == lsym_v("v_kd"):
                    self.dfrees += 1
                elif c.x == lsym_v("dl_desc"):
                    self.ffrees += 1
                elif c.x == lsym_v("v_sd"):
                    self.sfrees += 1
                else:
                    self.frees += 1
        c.pc = self.w16(c.s)
        c.s += 2

    def vmcall(self, c):
        """VRead / VWrite / VFlush on stream register X (v1 here): r0, r1;
        r2-r4 changed, as the VM Manager may"""
        self.vmcalls += 1
        if c.pc != VFLUSH:
            x = c.x
            h, pos = self.m[x], (self.m[x + 1] << 16) | self.w16(x + 2)
            mem, n = self.w16(0), self.w16(2)
            buf = self.vm.get(h)
            if buf is None or pos + n > len(buf):
                c.x, c.cc = INV_RECORD, c.cc | 1
            else:
                if c.pc == VREAD:
                    self.m[mem:mem + n] = buf[pos:pos + n]
                else:
                    buf[pos:pos + n] = self.m[mem:mem + n]
                pos += n
                self.m[x + 1] = pos >> 16
                self.put16(x + 2, pos & 0xFFFF)
                self.put16(0, mem + n)
                self.put16(2, 0)
                c.cc &= 0xFE
            for k in (4, 6, 8):
                self.put16(k, 0xA5A5)
        c.pc = self.w16(c.s)
        c.s += 2

    def loaded(self):
        return self.m[lsym_v("v_gd")] != 0xFF

    def sb_used(self):
        return [s for s in range(self.m[MOOHN]) if self.m[VM_SB + s // 8] & (0x80 >> (s % 8))]

    def scr(self, row, xb, page=None):
        """where a screen byte is: (memory, address)"""
        ppg, ibpr = self.m[V["v_ppg"]], self.m[V["v_ibpr"]]
        if page is None:
            page = self.m[V["v_draw"]]
        off = row * ibpr + xb
        if ppg == 0:
            return self.m, 0x0400 + off
        return self.phys, (self.m[V["v_b0"]] + page * ppg) * 8192 + off

    def peek_row(self, row, xb, n, page=None):
        mem, a = self.scr(row, xb, page)
        return bytes(mem[a:a + n])


def modes_list(bus):
    x = bus.call(2, b=200, x=SRC).x     # (2026-12-28) a buffer, its size
    n = bus.m[x]
    out = []
    for i in range(n):
        e = x + 1 + 6 * i
        out.append((bus.m[e], bus.w16(e + 1), bus.m[e + 3], bus.m[e + 4], bus.m[e + 5]))
    return out


def expand1(src, lb, fg, bg):
    """format 1: one source byte -> its screen bytes"""
    bits = 1 << lb
    out = 0
    for i in range(7, -1, -1):
        out = (out << bits) | (fg if src >> i & 1 else bg)
    return out.to_bytes(bits, "big")


def art(src):
    out = []
    for nib in (src >> 4, src & 15):
        p1, p2 = nib >> 2, nib & 3
        out.append((p1 * 5) << 4 | p2 * 5)
    return bytes(out)


def blit_checks(bus, tag, w, lines, cols, bpr):
    lb = LB[cols]
    ok = True
    rnd = random.Random(w * 1000 + lines + cols)
    # format 0: 3 rows of up to 5 bytes at byte 2, line 7
    data = bytes(rnd.randrange(256) for _ in range(15))
    bus.m[SRC:SRC + 15] = data
    n = min(5, bpr - 2)
    c = bus.call(9, a=0, regs={0: SRC, 1: 5, 2: n * (8 >> lb), 3: 3, 4: 2 * (8 >> lb), 5: 7})
    ok &= check(tag + ": DvBlit format 0", not (c.cc & 1)
                and all(bus.peek_row(7 + r, 2, n) == data[5 * r:5 * r + n] for r in range(3)),
                (bus.peek_row(7, 2, n).hex(), data[:n].hex()))
    # format 1: 2 rows of 2 source bytes at x 8, line 20
    fg, bg = (1, 0) if cols == 2 else (3, 2)
    src = bytes([0xA5, 0x3C, 0x0F, 0xF0])
    bus.m[SRC:SRC + 4] = src
    c = bus.call(9, a=1, b=fg << 4 | bg, regs={0: SRC, 1: 2, 2: 16, 3: 2, 4: 8, 5: 20})
    want = [b"".join(expand1(s, lb, fg, bg) for s in src[2 * r:2 * r + 2]) for r in range(2)]
    xb = 8 >> (3 - lb)
    m = min(len(want[0]), bpr - xb)
    ok &= check(tag + ": DvBlit format 1", not (c.cc & 1)
                and all(bus.peek_row(20 + r, xb, m) == want[r][:m] for r in range(2)),
                (bus.peek_row(20, xb, m).hex(), want[0][:m].hex()))
    bus.m[SRC:SRC + 2] = bytes([0x5A, 0xC3])
    c = bus.call(9, a=2, regs={0: SRC, 1: 2, 2: 16, 3: 1, 4: 0, 5: 30})
    if cols == 4:
        m = min(4, bpr)
        ok &= check(tag + ": DvBlit format 2 (pairs)", not (c.cc & 1)
                    and bus.peek_row(30, 0, m) == (art(0x5A) + art(0xC3))[:m], bus.peek_row(30, 0, 4).hex())
    else:
        ok &= check(tag + ": DvBlit format 2 refused", c.cc & 1)
    # clipped at the right edge and the foot
    bus.m[SRC:SRC + 8] = b"\xEE" * 8
    c = bus.call(9, a=0, regs={0: SRC, 1: 4, 2: 4 * (8 >> lb), 3: 2, 4: (bpr - 2) * (8 >> lb), 5: lines - 1})
    ok &= check(tag + ": DvBlit clipped", not (c.cc & 1) and bus.peek_row(lines - 1, bpr - 2, 2) == b"\xEE\xEE",
                bus.peek_row(lines - 1, bpr - 2, 2).hex())
    # DvFill: solid colour 1, then a pattern (set colour 1, clear colour 0)
    c = bus.call(10, a=1, x=0, regs={2: w, 3: 2, 4: 0, 5: 40})
    one = expand1(0xFF, lb, 1, 0)[:1]
    ok &= check(tag + ": DvFill solid", not (c.cc & 1) and bus.peek_row(41, 0, bpr) == one * bpr,
                bus.peek_row(41, 0, 4).hex())
    pat = bytes([0x81, 0x42, 0x24, 0x18, 0x18, 0x24, 0x42, 0x81])
    bus.m[SRC + 0x100:SRC + 0x108] = pat
    c = bus.call(10, a=0x01, x=SRC + 0x100, regs={2: 16, 3: 3, 4: 0, 5: 50})
    ok &= check(tag + ": DvFill pattern", not (c.cc & 1) and all(
        bus.peek_row(50 + r, 0, 1) == expand1(pat[(50 + r) & 7], lb, 1, 0)[:1] for r in range(3)),
        bus.peek_row(50, 0, 2).hex())
    # DvScroll: lines 60-69 numbered, up 3 (cleared), then down 2 (left)
    for r in range(10):
        bus.m[SRC + r] = 0x10 + r
        bus.call(9, a=0, regs={0: SRC + r, 1: 1, 2: 8 >> lb, 3: 1, 4: 0, 5: 60 + r})
    c = bus.call(11, a=3, b=0, regs={2: 8 >> lb, 3: 10, 4: 0, 5: 60})
    got = [bus.peek_row(60 + r, 0, 1)[0] for r in range(10)]
    ok &= check(tag + ": DvScroll up 3", not (c.cc & 1) and got == [0x13 + r for r in range(7)] + [0, 0, 0], got)
    c = bus.call(11, a=(-2) & 0xFF, b=1, regs={2: 8 >> lb, 3: 10, 4: 0, 5: 60})
    got = [bus.peek_row(60 + r, 0, 1)[0] for r in range(10)]
    ok &= check(tag + ": DvScroll down 2", not (c.cc & 1)
                and got == [0x13, 0x14] + [0x13 + r for r in range(7)] + [0], got)
    return ok


def every_mode(ram, monitor):
    bus = Bus(2, ram, monitor)
    print(" a %dK Color Computer 3, %s:" % (ram, "composite" if monitor else "RGB"))
    lst = modes_list(bus)
    check("VidModes: the GUI, the VDG modes 0-4, 21 GIME modes, the four-colour desk",
          len(lst) == 28 and lst[27] == (0x81, 256, 192, 4, 0xA0), (len(lst), lst[-1]))
    check("VidModes: RG6 flagged as pairs to colours",
          lst[5][:4] == (4, 256, 192, 2) and lst[5][4] == 0x20, lst[5])
    check("VidModes: the GIME modes", [(w, c) for (_, w, _, c, _) in lst[6:27]] == MODES
          and [n for (n, _, _, _, _) in lst[6:27]] == list(range(0x10, 0x25))
          and all(ln == 225 and f == 0x10 for (_, _, ln, _, f) in lst[6:27]), lst[6:8])
    check("the full part: Display.GIME, opened by name, let go after", bus.opened == "Display.GIME" and bus.ffrees == 1)
    c = bus.call(0, a=1, b=0x68, x=SRC)
    tab = bytes(bus.m[c.x:c.x + 400])
    check("VidSettings: the GIME's features, the pages' names after them", not (c.cc & 1) and c.x == SRC
          and b"Composite" in tab and b"640 x 225" in tab and bytes(bus.m[c.y:c.y + 7]) == b"Screen\0")
    check("VidSettings: too small a buffer", bus.call(0, b=20, x=SRC).cc & 1)
    bus.info_on = 2
    c = bus.call(0, a=1, b=0x68, x=SRC)
    bus.info_on = 0
    r = bytes(bus.m[c.x:c.x + 300])
    pl = lambda i: (r[i] << 8) | r[i + 1]
    check("the full part's INFO: name, maker, a line, a 24 x 18 icon, no page of its own", not (c.cc & 1)
          and r[pl(0):].startswith(b"GIME video\0") and r[pl(2):].startswith(b"Tandy\0") and r[pl(6)] == 3
          and r[pl(6) + 1] == 18 and pl(8) == 0 and r[12] == 0 and pl(6) + 2 + 54 == c.a * 256 + c.b, r[:16])
    for cfg, size in ((0, b"256 x 192"), (3, b"640 x 225"), (4, b"320 x 225")):
        old, bus.m[VIDCFG] = bus.m[VIDCFG], cfg
        bus.info_on = 4
        c = bus.call(0, a=1, b=0x68, x=SRC)
        bus.info_on, bus.m[VIDCFG] = 0, old
        check("the full part's STATUS: the screen now, %s" % size.decode(), not (c.cc & 1)
              and bytes(bus.m[c.x:c.x + 22]) == b"Screen now\0" + size + b"\0\0")
    bus.info_on = 5
    check("no buttons: ACTION refused", bus.call(0, a=1, b=0x68, x=SRC).cc & 1)
    bus.info_on = 0
    bus.swap = "Display.VDG"
    check("another driver's full part under the name: refused", bus.call(0, a=1, b=0x68, x=SRC).cc & 1)
    bus.swap = None
    cmp = [bus.m[V["v_cmp"] + i] for i in range(64)]
    bus.m[VM_SB] = 0x80                 # (the VM Manager's lowest slot in use)
    done = 0
    for i, (w, cols) in enumerate(MODES):
        for lsel, (lines, lpf) in enumerate(LINES):
            bpr = w * {2: 1, 4: 2, 16: 4}[cols] // 8
            size = bpr * lines
            blks = 0 if size <= 6144 else (size + 8191) // 8192
            tag = "%dx%dx%d" % (w, lines, cols)
            bus.gime.clear()
            bus.m[0x0400:0x1C00] = b"\x55" * 6144
            bus.phys[:] = b"\x55" * len(bus.phys)
            c = bus.call(3, a=0x10 + i, b=lsel)
            if not check(tag + ": VidFull", not (c.cc & 1), (c.cc, hex(c.x))):
                continue
            r = c.x
            ok = check(tag + ": the record",
                       (bus.m[r], bus.w16(r + 1), bus.w16(r + 3), bus.m[r + 5], bus.w16(r + 6),
                        bus.w16(r + 8)) == (0x10 + i, w, lines, cols, bpr, size),
                       [bus.m[r + k] for k in range(10)])
            hres = {16: 0, 20: 1, 32: 2, 40: 3, 64: 4, 80: 5, 128: 6, 160: 7}[bpr]
            g = bus.gime
            ok &= check(tag + ": INIT0, VMODE, VRES, border",
                        g.get(0xFF90) == 0x4C and g.get(0xFF98) == 0x80
                        and g.get(0xFF99) == lpf | hres << 2 | LB[cols] and g.get(0xFF9A) == 0,
                        {hex(k): hex(v) for k, v in g.items()})
            voff = (g.get(0xFF9D, 0) << 11) | (g.get(0xFF9E, 0) << 3)
            if blks:
                b0 = bus.m[V["v_b0"]]
                s0 = b0 - bus.m[MOOHB0]
                ok &= check(tag + ": blocks from the top, next to each other",
                            bus.sb_used() == [0] + list(range(s0, s0 + blks)) and s0 + blks == bus.m[MOOHN],
                            bus.sb_used())
                ok &= check(tag + ": the GIME shows them", voff == b0 * 8192, hex(voff))
                ok &= check(tag + ": cleared", bus.phys[b0 * 8192:b0 * 8192 + size] == bytes(size))
            else:
                ok &= check(tag + ": the GUI screen's memory, nothing taken",
                            voff == 0x70400 and bus.sb_used() == [0], hex(voff))
                ok &= check(tag + ": cleared", bus.m[0x0400:0x1C00] == bytes(6144))
            want = [cmp[k] if monitor else k for k in TIGER16]
            ok &= check(tag + ": the program's colours", list(bus.m[0xFFB0:0xFFC0]) == want)
            ok &= blit_checks(bus, tag, w, lines, cols, bpr)
            c = bus.call(8)
            ok &= check(tag + ": DvInfo", not (c.cc & 1) and c.x == r)
            cg = bus.call(4)
            g = bus.gime
            ok &= check(tag + ": VidGUI: the GIME's own 256 x 192 x 2 (2026-12-27)",
                        not (cg.cc & 1) and native(bus),
                        {hex(k): hex(v) for k, v in g.items()})
            ok &= check(tag + ": VidGUI: the GUI's colours, window, blocks",
                        list(bus.m[0xFFB0:0xFFC0]) == gui_pal(monitor)
                        and bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39
                        and bus.sb_used() == [0] and bus.m[VIDFULL] == 0)
            ok &= check(tag + ": VidGUI: GIME Video let go", not bus.loaded() and bus.loads == bus.frees,
                        (bus.loads, bus.frees))
            done += ok
    check("the palette never read back", bus.pal_reads == 0, bus.pal_reads)
    print("  %d of %d modes x lines right" % (done, len(MODES) * 3))


def specials():
    print(" two screens, mode 4, the palette, the edges:")
    bus = Bus(2, 512)
    # two screens, 320 x 200 x 16 (32,000 bytes: 4 blocks each)
    c = bus.call(3, a=0x24, b=0x81)
    ppg, b0 = bus.m[V["v_ppg"]], bus.m[V["v_b0"]]
    check("two screens: 8 blocks, the first shown, the second drawn", not (c.cc & 1) and ppg == 4
          and len(bus.sb_used()) == 8 and bus.m[V["v_show"]] == 0 and bus.m[V["v_draw"]] == 1
          and (bus.gime[0xFF9D] << 11) == b0 * 8192, (ppg, bus.sb_used()))
    bus.m[SRC] = 0x77
    bus.call(9, a=0, regs={0: SRC, 1: 1, 2: 2, 3: 1, 4: 0, 5: 0})
    check("two screens: DvBlit draws on the hidden one",
          bus.peek_row(0, 0, 1, page=1) == b"\x77" and bus.peek_row(0, 0, 1, page=0) == b"\x00")
    # (2026-12-26; 2026-12-29: through the driver's buffer) VidMap (export 7), for the
    # Display Manager: the drawn screen, the window as it was after it
    keep = bus.m[WIN3]
    bus.m[WIN3] = bus.m[WIN_TR] = 0x22                   # (the caller's own code is there)
    ok = True
    for at, n in ((0x4010, 32), (0x1FF0, 32), (0x3FFF, 2), (0, 1), (32000 - 32, 32), (0x5FE0, 32)):
        was = [bus.phys[(b0 + 4) * 8192 + at + k] for k in range(-1, n + 1)]
        c = bus.call(7, a=at >> 8, b=at & 255, x=n, y=0)
        ok &= not c.cc & 1 and list(bus.m[c.y:c.y + n]) == was[1:-1] and (c.x, c.a << 8 | c.b) == (n, at)
        new = [(at + 7 * k + 1) & 255 for k in range(n)]
        bus.m[c.y:c.y + n] = bytes(new)
        c = bus.call(7, a=0x55, b=0xAA, x=0x99, y=1)
        now = [bus.phys[(b0 + 4) * 8192 + at + k] for k in range(-1, n + 1)]
        ok &= not c.cc & 1 and now == [was[0]] + new + [was[-1]] and bus.m[WIN3] == bus.m[WIN_TR] == 0x22
    check("VidMap: read and written, over an 8K's end too, only those bytes, the window kept", ok)
    bus.m[WIN3] = bus.m[WIN_TR] = keep
    check("VidMap: 32 bytes at a time", bus.call(7, x=160, y=0).x == 32)
    check("VidMap: past the end refused", bus.call(7, a=0x7C, b=0xF8, x=9, y=0).cc & 1
          and not bus.call(7, a=0x7C, b=0xF8, x=8, y=0).cc & 1)
    c = bus.call(12)
    check("DvFlip: the drawn one shown, drawing to the other", not (c.cc & 1)
          and (bus.gime[0xFF9D] << 11) == (b0 + 4) * 8192 and bus.m[V["v_draw"]] == 0)
    bus.call(4)
    check("two screens: VidGUI gives all 8 back", bus.sb_used() == [])
    bus.call(3, a=0x24, b=1)                             # (2026-12-28) a program in banks: other code there now
    keep = bus.m[WIN3]
    bus.m[WIN3] = bus.m[WIN_TR] = 0x22
    bus.call(4)
    check("VidGUI: the window left as the caller has it", bus.m[WIN3] == 0x22 and bus.m[WIN_TR] == 0x22)
    bus.m[WIN3] = bus.m[WIN_TR] = keep
    c = bus.call(3, a=0x10, b=0x80)
    check("two small screens go into blocks", not (c.cc & 1) and bus.m[V["v_ppg"]] == 1
          and len(bus.sb_used()) == 2)
    bus.call(4)
    check("DvFlip with no full-screen mode: carry set", bus.call(12).cc & 1)
    check("VidMap with no GIME screen: carry set", bus.call(7).cc & 1)
    c = bus.call(3, a=0x10, b=0)                         # 128 x 192 x 2: the GUI screen's memory
    bus.m[0x500:0x504] = b"\x12\x34\x56\x78"
    c = bus.call(7, a=0x01, b=0x00, x=3, y=0)
    got = bytes(bus.m[c.y:c.y + 3])
    bus.m[c.y:c.y + 3] = b"abc"
    c = bus.call(7, y=1)
    check("VidMap: a screen in the GUI's memory: $0400 + D",
          not (c.cc & 1) and got == b"\x12\x34\x56" and bytes(bus.m[0x500:0x504]) == b"abc\x78", got)
    bus.call(4)
    # mode 4 on a Color Computer 3
    bus.gime.clear()
    c = bus.call(3, a=4, b=0)
    r = c.x
    check("mode 4: an RG6 record", not (c.cc & 1) and (
        bus.m[r], bus.w16(r + 1), bus.w16(r + 3), bus.m[r + 5], bus.w16(r + 6), bus.w16(r + 8))
        == (4, 256, 192, 2, 32, 6144), [bus.m[r + k] for k in range(10)])
    check("mode 4: the GIME's 256 x 192 x 4", bus.gime.get(0xFF99) == 0x11 and bus.gime.get(0xFF90) == 0x4C
          and bus.m[VIDFULL] == 5 and len(bus.sb_used()) == 2)
    check("mode 4: black, blue, orange, white", list(bus.m[0xFFB0:0xFFB4]) == [0x00, 0x0B, 0x26, 0x3F])
    bus.m[SRC:SRC + 64] = bytes(range(64))
    c = bus.call(9, a=0, regs={0: SRC, 1: 32, 2: 256, 3: 2, 4: 0, 5: 100})
    check("mode 4: a 1-bit buffer's pairs turned into colours", not (c.cc & 1)
          and bus.peek_row(100, 0, 64) == b"".join(art(v) for v in range(32))
          and bus.peek_row(101, 0, 64) == b"".join(art(v) for v in range(32, 64)),
          bus.peek_row(100, 0, 8).hex())
    bus.call(10, a=1, x=0, regs={2: 256, 3: 1, 4: 0, 5: 5})
    check("mode 4: DvFill colour 1 is white", bus.peek_row(5, 0, 64) == b"\xFF" * 64)
    bus.call(4)
    # VidPalette
    bus.call(3, a=0x1B, b=0)
    bus.call(6, a=5, b=0x3F)
    check("VidPalette: one colour", bus.m[0xFFB5] == 0x3F)
    bus.m[SRC:SRC + 16] = bytes(range(16, 32))
    bus.call(6, a=0xFF, x=SRC)
    check("VidPalette: all 16", list(bus.m[0xFFB0:0xFFC0]) == list(range(16, 32)))
    bus.call(6, a=0xFE, x=SRC + 0x40)
    check("VidPalette: read out from the shadows", list(bus.m[SRC + 0x40:SRC + 0x50]) == list(range(16, 32)))
    bus.m[VIDCFG + 6] = 1
    bus.call(1, a=6)
    cmp = [bus.m[V["v_cmp"] + i] for i in range(64)]
    check("VidApply 6: the program's colours again, as composite",
          list(bus.m[0xFFB0:0xFFC0]) == [cmp[k] for k in range(16, 32)])
    bus.call(4)
    check("VidGUI: the GUI's composite colours", list(bus.m[0xFFB0:0xFFC0]) == gui_pal(1))
    bus.m[VIDCFG + 6] = 0
    bus.call(1, a=6)
    check("VidApply 6 in the GUI: the GUI's RGB colours", list(bus.m[0xFFB0:0xFFC0]) == gui_pal(0))
    check("VidPalette in the GUI: refused", bus.call(6, a=1, b=1).cc & 1)
    for n, name in ((7, "VidMap (7)"), (14, "DvDirty"), (15, "DvSave"), (16, "DvRestore")):
        check(name + ": carry set", bus.call(n).cc & 1)
    for n in (8, 9, 10, 11):
        check("Dv call %d with no screen: carry set" % n, bus.call(n).cc & 1)
    check("a mode past $24 refused", bus.call(3, a=0x25).cc & 1)
    check("a line count past 2 refused", bus.call(3, a=0x10, b=3).cc & 1)
    check("mode 5 refused", bus.call(3, a=5).cc & 1)
    bus.call(3, a=0x1D, b=2)
    check("a second VidFull refused", bus.call(3, a=0x10).cc & 1)
    check("DvBlit from VM (not yet): carry set",
          bus.call(9, a=0x80, regs={0: SRC, 1: 1, 2: 8, 3: 1, 4: 0, 5: 0}).cc & 1)
    bus.call(4)
    bus = Bus(2, 128)
    bus.m[VM_SB] = 0xFC
    c = bus.call(3, a=0x1D, b=2)
    check("128K, 6 blocks in use: no room for 5, nothing taken",
          c.cc & 1 and c.x == 3 and bus.m[VM_SB] == 0xFC and bus.m[VIDFULL] == 0)
    check("128K, no room: GIME Video let go again", not bus.loaded() and bus.loads == 1 and bus.frees == 1,
          (bus.loads, bus.frees))
    bus.m[VM_SB] = 0
    c = bus.call(3, a=0x1D, b=2)
    check("128K: 640 x 225 x 4 in blocks $33-$37", not (c.cc & 1) and bus.m[V["v_b0"]] == 0x33)
    bus.call(4)
    bus.m[TICKRATE] = 50
    bus.call(3, a=0x12, b=0)
    check("PAL: VMODE's 50 Hz bit", bus.gime.get(0xFF98) == 0x88)
    bus.call(4)
    bus.gime.clear()
    c = bus.call(3, a=3, b=1)
    check("CG6 on a Color Computer 3: the VDG's, a record, the Color Computer 2 mode",
          not (c.cc & 1) and bus.m[VIDFULL] == 4 and bus.w16(c.x + 6) == 32
          and bus.m[0xFF90] == 0xCC and bus.w16(0xFF98) == 0)
    check("a GIME mode while a VDG mode is on refused", bus.call(3, a=0x10).cc & 1)
    check("Dv calls in a VDG mode: refused", bus.call(9, a=0).cc & 1)
    check("a VDG mode: GIME Video not loaded", not bus.loaded())
    bus.call(4)
    bus = Bus(2, 512)
    bus.gfail = True
    c = bus.call(3, a=0x12, b=0)
    check("no GIME Video on the disk: VidFull refused, its error, nothing changed",
          c.cc & 1 and c.x == FILE_NOT_FOUND and bus.m[VIDFULL] == 0 and not bus.gime
          and not bus.loaded() and bus.sb_used() == [])
    check("no GIME Video: the Dv calls refused", bus.call(9, a=0).cc & 1 and bus.call(8).cc & 1)
    bus.gfail = False
    c = bus.call(3, a=0x12, b=0)
    check("then there: loaded once, VidFull works", not (c.cc & 1) and bus.loaded() and bus.loads == 1)
    bus.call(4)
    for kind, name in ((0, "a Color Computer 2"), (1, "a MOOH")):
        bus = Bus(kind)
        lst = modes_list(bus)
        check(name + ": VidModes lists the GUI and the VDG modes 0-4", len(lst) == 6 and lst[5][4] == 0, lst)
        c = bus.call(0, a=1, b=0x68, x=SRC)
        tab = bytes(bus.m[c.x:c.x + 400])
        check(name + ": Display.VDG's settings, none of the GIME's", not (c.cc & 1) and bus.opened == "Display.VDG"
              and b"Green" in tab and b"Composite" not in tab and b"640" not in tab)
        check(name + ": a GIME mode refused", bus.call(3, a=0x12).cc & 1 and bus.m[VIDFULL] == 0)
        c = bus.call(3, a=4, b=1)
        check(name + ": RG6 through the VDG", not (c.cc & 1) and bus.m[VIDFULL] == 5
              and bus.m[0xFF22] & 0xF8 == 0xF8, hex(bus.m[0xFF22]))
        check(name + ": two screens refused in a VDG mode", bus.call(3, a=1, b=0x80).cc & 1)
        check(name + ": the Dv calls refused", bus.call(9).cc & 1 and bus.call(12).cc & 1)
        bus.call(4)
        check(name + ": GIME Video never loaded", bus.loads == 0)


def screen_put(bus, rows):
    for r, data in enumerate(rows):
        mem, a = bus.scr(r, 0)
        mem[a:a + len(data)] = data


def screen_get(bus, lines, bpr):
    return [bus.peek_row(r, 0, bpr) for r in range(lines)]


def content(rnd, lines, bpr):
    rows, prev = [], bytes(bpr)
    for r in range(lines):
        k = r % 7
        if k == 0:
            row = bytes([rnd.randrange(256)]) * bpr               # one colour
        elif k in (1, 2):
            row = prev                                            # as above
        elif k == 3:
            row = bytes(rnd.randrange(256) for _ in range(bpr))   # all literal
        elif k == 4:
            row = b"".join(bytes([rnd.randrange(4)]) * rnd.randrange(1, 9) for _ in range(bpr))[:bpr]
        else:
            row = bytes((i // 5) & 0xFF for i in range(bpr))      # runs of 5
        rows.append(row)
        prev = row
    return rows


SAVE, ROOM = 0xC400, 0x2C00                 # (clear of the Kernal's variables)


def save_tests():
    print(" DvSave, DvRestore, DvBlit from VM:")
    rnd = random.Random(7)
    for mode, (w, cols) in ((0x1D, (640, 4)), (0x24, (320, 16)), (0x10, (128, 2)), (0x1A, (256, 4))):
        bus = Bus(2, 512)
        c = bus.call(3, a=mode, b=2)
        lines, bpr = 225, w * {2: 1, 4: 2, 16: 4}[cols] // 8
        tag = "%dx225x%d" % (w, cols)
        rows = content(rnd, lines, bpr)
        screen_put(bus, rows)
        bus.m[SAVE:SAVE + ROOM] = b"\xEE" * ROOM
        c = bus.call(15, x=SAVE, y=ROOM, regs={2: w, 3: lines, 4: 0, 5: 0})
        size = (c.a << 8) | c.b
        ok = check(tag + ": DvSave, the whole screen", not (c.cc & 1) and bus.w16(SAVE) == size
                   and bytes(bus.m[SAVE + 2:SAVE + 6]) == bytes([0, bpr, 0, lines]), (c.cc, size))
        ok &= check(tag + ": packed smaller (%d of %d)" % (size, lines * bpr), size < lines * bpr // 2)
        ok &= check(tag + ": nothing written past it", bus.m[SAVE + size] == 0xEE)
        screen_put(bus, [bytes(bpr)] * lines)
        c = bus.call(16, x=SAVE, regs={2: w, 3: lines, 4: 0, 5: 0})
        ok &= check(tag + ": DvRestore puts it back", not (c.cc & 1) and screen_get(bus, lines, bpr) == rows,
                    c.cc)
        # a part: x 3 bytes in, lines 10-49, 20 bytes wide; the rest left alone
        dpb = 8 // {2: 1, 4: 2, 16: 4}[cols]
        reg = {2: 20 * dpb, 3: 40, 4: 3 * dpb, 5: 10}
        c = bus.call(15, x=SAVE, y=ROOM, regs=reg)
        screen_put(bus, [b"\x11" * bpr] * lines)
        c = bus.call(16, x=SAVE, regs=reg)
        got = screen_get(bus, lines, bpr)
        want = [b"\x11" * 3 + rows[r][3:23] + b"\x11" * (bpr - 23) if 10 <= r < 50
                else b"\x11" * bpr for r in range(lines)]
        ok &= check(tag + ": a part saved and put back, the rest untouched", not (c.cc & 1) and got == want)
        # too little room: refused, the size it needs, nothing past the room
        bus.m[SAVE:SAVE + 64] = b"\xEE" * 64
        c = bus.call(15, x=SAVE, y=10, regs={2: w, 3: lines, 4: 0, 5: 0})
        ok &= check(tag + ": no room: carry, INSUFF_SPACE, the size needed",
                    c.cc & 1 and c.x == 3 and (c.a << 8 | c.b) > 10 and bus.m[SAVE + 10] == 0xEE,
                    (c.cc, hex(c.x), c.a << 8 | c.b))
        # a VM handle; r0-r1 and v1 as they were
        bus.vm[5] = bytearray(0x10000)
        screen_put(bus, rows)
        for k in range(6):
            bus.put16(2 * k, 0x1000 + k)
        bus.m[V1:V1 + 4] = b"\x09\x00\x12\x34"
        keep = bytes(bus.m[0:12])
        c = bus.call(15, a=0x80, x=5, y=0xFFFF, regs={2: w, 3: lines, 4: 0, 5: 0})
        vsize = (c.a << 8) | c.b
        ok &= check(tag + ": DvSave into a VM handle", not (c.cc & 1) and vsize == size
                    and bus.vm[5][0:2] == bytes([size >> 8, size & 255]), (c.cc, vsize, size))
        screen_put(bus, [bytes(bpr)] * lines)
        for k in range(6):
            bus.put16(2 * k, 0x1000 + k)
        c = bus.call(16, a=0x80, x=5, regs={2: w, 3: lines, 4: 0, 5: 0})
        ok &= check(tag + ": DvRestore from it", not (c.cc & 1) and screen_get(bus, lines, bpr) == rows)
        ok &= check(tag + ": r0-r1 and v1 kept over VM calls",
                    bytes(bus.m[0:4]) == keep[0:4] and bytes(bus.m[V1:V1 + 4]) == b"\x09\x00\x12\x34",
                    (bytes(bus.m[0:12]).hex(), bytes(bus.m[V1:V1 + 4]).hex()))
        c = bus.call(16, x=SAVE, regs={2: w, 3: lines - 1, 4: 0, 5: 0})
        ok &= check(tag + ": DvRestore, another rectangle: refused", c.cc & 1 and c.x == 17, hex(c.x))
        ok &= check(tag + ": GIME Save loaded for each DvSave and DvRestore, let go after",
                    bus.sloads > 0 and bus.sloads == bus.sfrees and bus.m[lsym_v("v_sd")] == 0xFF
                    and bus.loaded(), (bus.sloads, bus.sfrees))
        # DvBlit from VM: format 0 and format 1, as from base memory
        src = bytes(rnd.randrange(256) for _ in range(4 * 30))
        bus.vm[7] = bytearray(256) + bytearray(src) + bytearray(256)
        c = bus.call(9, a=0x80, x=7, regs={0: 256, 1: 30, 2: 12 * dpb, 3: 4, 4: 0, 5: 100})
        ok &= check(tag + ": DvBlit format 0 from VM", not (c.cc & 1) and all(
            bus.peek_row(100 + r, 0, 12) == src[30 * r:30 * r + 12] for r in range(4)), c.cc)
        fg, bg = (1, 0) if cols == 2 else (3, 2)
        lb = LB[cols]
        c = bus.call(9, a=0x81, b=fg << 4 | bg, x=7, regs={0: 256, 1: 30, 2: 16, 3: 2, 4: 0, 5: 110})
        want1 = [b"".join(expand1(v, lb, fg, bg) for v in src[30 * r:30 * r + 2]) for r in range(2)]
        ok &= check(tag + ": DvBlit format 1 from VM", not (c.cc & 1) and all(
            bus.peek_row(110 + r, 0, len(want1[r])) == want1[r] for r in range(2)), c.cc)
        c = bus.call(9, a=0x80, x=9, regs={0: 0, 1: 30, 2: 8, 3: 2, 4: 0, 5: 0})
        ok &= check(tag + ": DvBlit from a missing handle: its error", c.cc & 1 and c.x == INV_RECORD, hex(c.x))
        bus.call(4)
        ok &= check(tag + ": the window as the caller had it", bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39)
        if ok:
            print("  %s: all right" % tag)


TART = [((n >> 2) * 5) << 4 | (n & 3) * 5 for n in range(16)]


def desk_word(b):
    return TART[b >> 4] << 8 | TART[b & 15]



def wide_tests():
    print(" the GIME's own 640 x 225 x 2 and 320 x 225 x 2 desks (Screen 3, 4):")
    for cfg, vres, bpr, nb in ((3, 0x74, 80, 3), (4, 0x6C, 40, 2)):
        bus = Bus(2, 512)
        tag = "Screen %d" % cfg
        rnd = random.Random(cfg)
        bus.m[0x0400:0x0400 + 6144] = bytes(rnd.randrange(256) for _ in range(6144))
        bus.m[VIDCFG] = cfg
        c = bus.call(1, a=0)
        irq = bus.w16(SV_IRQ + 1)
        b0 = bus.m[POOL + 8]
        sb = bus.sb_used()
        ok = check(tag + ": on, %d blocks next to each other" % nb,
                   not (c.cc & 1) and bus.m[G_DIRTY] == 0x7E and len(sb) == nb
                   and sb == list(range(sb[0], sb[0] + nb)) and b0 - bus.m[MOOHB0] == sb[0], (c.cc, sb))
        ok &= check(tag + ": the GIME: VRES, the border, its colours",
                    bus.m[0xFF99] == vres and bus.m[0xFF9A] == 0x00
                    and list(bus.m[0xFFB0:0xFFB3]) == [0x00, 0x3F, 0x00], (hex(bus.m[0xFF99]), list(bus.m[0xFFB0:0xFFB4])))
        base = b0 * 8192
        ok &= check(tag + ": the border's index everywhere outside the desk",
                    not any(bus.phys[base:base + 16 * bpr + bpr // 10])
                    and not any(bus.phys[base + 208 * bpr:base + 225 * bpr]))
        n = 0
        while bus.m[POOL + 14] and n < 20:
            bus.call_at(irq)
            n += 1

        def want(r):
            out = bytearray()
            for v in bus.m[0x0400 + 32 * r:0x0400 + 32 * r + 32]:
                if bpr == 40:
                    out.append(v)
                else:                           # each dot twice
                    out += sum(3 << 2 * i for i in range(8) if v >> i & 1).to_bytes(2, "big")
            return bytes(out)

        def got(r):
            o = base + (r + 16) * bpr + bpr // 10
            return bytes(bus.phys[o:o + bpr * 8 // 10])

        bad = [r for r in range(192) if got(r) != want(r)]
        ok &= check(tag + ": every row, across the blocks' ends too", not bad, bad[:8])
        for _ in range(192):
            bus.call_at(irq)
        o = base + (60 + 16) * bpr + bpr // 10
        bus.phys[o] ^= 0xFF                     # (the GIME's copy only: the same hash)
        bus.m[0x0400 + 32 * 70] ^= 0x0F         # (a write without g_dirty)
        for _ in range(192):
            bus.call_at(irq)
        ok &= check(tag + ": the sweep: a changed row turned, one the same left alone",
                    got(70) == want(70) and got(60) != want(60))
        for _ in range(192 * 16):
            bus.call_at(irq)
        ok &= check(tag + ": every 16th round, every row turned", got(60) == want(60))
        ok &= check(tag + ": the window as it was", bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39)
        bus.m[VIDCFG] = 0
        c = bus.call(1, a=0)
        ok &= check(tag + ": off: the blocks and pages back", bus.sb_used() == [] and bus.rels == 1
                    and bus.m[G_DIRTY] == 0x39, (bus.sb_used(), bus.rels))
        if ok:
            print("  %s: all right" % tag)


def full_tests():
    print(" stage C part 2's driver side: 640 x 225 x 4 and 320 x 225 x 16 at full resolution (kinds 4, 5):")
    for cfg, vres, bits, sb in ((5, 0x7D, 2, 80), (6, 0x7E, 4, 40)):
        bus = Bus(2, 512)
        tag = "kind %d" % (cfg - 1)
        bus.m[VIDCFG] = cfg                     # (Video: vidCfg - 1 is the kind)
        c = bus.call(1, a=0)
        irq = bus.w16(SV_IRQ + 1)
        b0, s0 = bus.m[POOL + 8], bus.m[POOL + 58]
        sb_ = bus.sb_used()
        ok = check(tag + ": on, nine blocks next to each other (5 GIME, 4 the 1-bit screen)",
                   not (c.cc & 1) and len(sb_) == 9 and sb_ == list(range(sb_[0], sb_[0] + 9))
                   and s0 == b0 + 5 and bus.m[POOL + 54] == 5, (c.cc, sb_, b0, s0))
        ok &= check(tag + ": VRES, 225 rows, its row bytes",
                    bus.m[0xFF99] == vres and bus.m[POOL + 56] == 224 and bus.m[POOL + 57] == 29
                    and bus.m[POOL + 59] == sb, (hex(bus.m[0xFF99]), bus.m[POOL + 56], bus.m[POOL + 59]))
        src = s0 * 8192
        ok &= check(tag + ": the 1-bit screen white at first",
                    bus.phys[src] == 0xFF and bus.phys[src + 4 * 8192 - 1] == 0xFF)
        rnd = random.Random(cfg)
        for r in range(225):                    # (as the Kernal would draw: rows of 128 bytes)
            o = src + r * 128
            bus.phys[o:o + sb] = bytes(rnd.randrange(256) for _ in range(sb))
        bus.call_at(G_DIRTY, a=0, b=224)
        n = 0
        while bus.m[POOL + 14] and n < 30:
            bus.call_at(irq)
            n += 1

        def want(r):
            out, acc, nb = bytearray(), 0, 0
            for v in bus.phys[src + r * 128:src + r * 128 + sb]:
                for i in range(8):
                    acc = (acc << bits) | (1 if v & (0x80 >> i) else 0)
                    nb += bits
                    if nb == 8:
                        out.append(acc)
                        acc, nb = 0, 0
            return bytes(out)

        def got(r):
            o = b0 * 8192 + r * 160
            return bytes(bus.phys[o:o + 160])

        bad = [r for r in range(225) if got(r) != want(r)]
        ok &= check(tag + ": all 225 rows turned (%d 60ths), across the blocks' ends" % n, not bad and n in (23, 24), (bad[:8], n))
        ok &= check(tag + ": the window as it was", bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39)
        for _ in range(225):
            bus.call_at(irq)
        bus.phys[b0 * 8192 + 200 * 160] ^= 0xFF                 # (the GIME's copy only)
        bus.phys[src + 210 * 128] ^= 0x0F                       # (a write without g_dirty)
        for _ in range(225):
            bus.call_at(irq)
        ok &= check(tag + ": the sweep: row 210 changed, turned; row 200 the same, left",
                    got(210) == want(210) and got(200) != want(200), (got(210) == want(210), got(200) != want(200)))
        bus.m[VIDCFG] = 0
        c = bus.call(1, a=0)
        ok &= check(tag + ": off: all nine blocks and the pages back",
                    bus.sb_used() == [] and bus.rels == 1 and bus.m[G_DIRTY] == 0x39, (bus.sb_used(), bus.rels))
        if ok:
            print("  %s: all right" % tag)

def desk_tests():
    print(" the four-colour desk (Screen: Colour):")
    for ram in (512, 128):
        bus = Bus(2, ram)
        tag = "%dK" % ram
        rnd = random.Random(ram)
        scr = bytes(rnd.randrange(256) for _ in range(6144))
        bus.m[0x0400:0x0400 + 6144] = scr
        bus.m[VIDCFG] = 2
        c = bus.call(1, a=0)                    # VidApply 0
        jmp = bus.w16(G_DIRTY + 1)
        ok = check(tag + ": VidApply 0: g_dirty a JMP into its pages",
                   not (c.cc & 1) and bus.m[G_DIRTY] == 0x7E and POOL <= jmp < POOL + 256, (c.cc, hex(jmp)))
        irq = bus.w16(SV_IRQ + 1)
        ok &= check(tag + ": the IRQ chained in front, the old one kept",
                    POOL <= irq < POOL + 256 and bus.w16(POOL + 6) == IRQ_RTS, hex(irq))
        b0 = bus.m[POOL + 8]
        ok &= check(tag + ": two blocks of VM's, contiguous", bus.sb_used() == [b0 - bus.m[MOOHB0], b0 - bus.m[MOOHB0] + 1],
                    (b0, bus.sb_used()))
        ok &= check(tag + ": the GIME: 256 x 192 x 4 on its blocks, the colours",
                    bus.m[0xFF90] == 0x4C and bus.m[0xFF98] == 0x80 and bus.m[0xFF99] == 0x11
                    and bus.m[0xFF9D] == (b0 * 4) & 255 and bus.m[0xFF9E] == 0
                    and list(bus.m[0xFFB0:0xFFB4]) == [0x00, 0x0B, 0x26, 0x3F], (hex(bus.m[0xFF99]), list(bus.m[0xFFB0:0xFFB4])))
        ok &= check(tag + ": GIME Desk let go after (the desk's own part stays), GIME Video not loaded",
                    not bus.loaded() and bus.loads == 0 and bus.dloads == 1 and bus.dfrees == 1
                    and bus.m[lsym_v("v_kd")] == 0xFF and bus.allocs == 1, (bus.loads, bus.dloads, bus.dfrees))

        def gime_row(r):
            base = (b0 + (r >> 7)) * 8192 + (r & 127) * 64
            return bytes(bus.phys[base:base + 64])

        def want_row(r):
            return b"".join(desk_word(v).to_bytes(2, "big") for v in bus.m[0x0400 + 32 * r:0x0400 + 32 * r + 32])

        n = 0
        while bus.m[POOL + 14] and n < 20:      # DK_ANY
            bus.call_at(irq)
            n += 1
        ok &= check(tag + ": every row turned in %d 60ths" % n,
                    n in (19, 20, 21) and all(gime_row(r) == want_row(r) for r in range(192)), n)
        ok &= check(tag + ": the window as it was", bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39)
        # a write: g_dirty names rows 50-52 (every register kept), the next 60th turns them
        for r in (50, 51, 52):
            bus.m[0x0400 + 32 * r:0x0400 + 32 * r + 32] = bytes([0x5A ^ r]) * 32
        c = bus.call_at(G_DIRTY, a=50, b=52)
        ok &= check(tag + ": g_dirty keeps A, B, X, Y and CC", c.a == 50 and c.b == 52 and c.cc == 0x50
                    and c.x == 0 and c.y == 0, (c.a, c.b, hex(c.cc)))
        bus.m[DK_LIVE] = 1
        bus.call_at(irq)
        ok &= check(tag + ": not while a disk waits (dk_live)", gime_row(51) != want_row(51))
        bus.m[DK_LIVE] = 0
        bus.call_at(irq)
        ok &= check(tag + ": the rows named, turned at the next 60th",
                    all(gime_row(r) == want_row(r) for r in (50, 51, 52)) and bus.m[POOL + 14] == 0)
        # (2026-12-22) the sweep turns a row only when its hash changed; every
        # 16th round whatever the hash
        for _ in range(192):
            bus.call_at(irq)
        g = gime_row(100)
        bus.phys[(b0 + (100 >> 7)) * 8192 + (100 & 127) * 64] ^= 0xFF    # (the GIME's copy only)
        bus.m[0x0400 + 32 * 120] ^= 0xFF                                 # (a write without g_dirty)
        rnd = None
        for _ in range(192):
            bus.call_at(irq)
        ok &= check(tag + ": the sweep: a changed row turned, one the same left alone",
                    gime_row(120) == want_row(120) and gime_row(100) != g)
        for _ in range(192 * 16):
            bus.call_at(irq)
        ok &= check(tag + ": every 16th round, every row turned whatever its hash",
                    all(gime_row(r) == want_row(r) for r in range(192)))
        ok &= check(tag + ": the window as it was (the hashes' block put back)",
                    bus.m[WIN_TR] == 0x39 and bus.m[WIN3] == 0x39)
        # a full-screen GIME mode: other blocks; the desk paused; VidGUI shows it again
        c = bus.call(3, a=0x1D, b=2)
        ok &= check(tag + ": a full-screen mode meanwhile", not (c.cc & 1) and bus.m[0xFF99] == 0x7D, hex(c.x))
        bus.m[0x0400] ^= 0xFF
        bus.call_at(G_DIRTY, a=0, b=0)
        bus.call_at(irq)
        ok &= check(tag + ": not turned while it shows", gime_row(0) != want_row(0))
        bus.call(4)
        ok &= check(tag + ": VidGUI: the desk again, every row marked",
                    bus.m[0xFF99] == 0x11 and bus.m[0xFF9D] == (b0 * 4) & 255 and bus.m[POOL + 9] == 1
                    and all(bus.m[POOL + 16 + i] == 0xFF for i in range(24)) and not bus.loaded())
        while bus.m[POOL + 14]:
            bus.call_at(irq)
        ok &= check(tag + ": and turned", gime_row(0) == want_row(0))
        # a VDG mode: the GIME as the Color Computer 2 mode has it, the GUI's colours
        c = bus.call(3, a=3, b=0)
        ok &= check(tag + ": a VDG mode (CG6): the Color Computer 2 mode, the desk paused",
                    not (c.cc & 1) and bus.m[0xFF90] == 0xCC and bus.m[0xFF99] == 0 and bus.m[POOL + 9] == 0
                    and list(bus.m[0xFFB0:0xFFB4]) == [18, 36, 11, 7], list(bus.m[0xFFB0:0xFFB4]))
        bus.call(4)
        ok &= check(tag + ": VidGUI: the desk again", bus.m[0xFF99] == 0x11 and bus.m[POOL + 9] == 1)
        # the monitor, the phase
        bus.m[VIDCFG + 6] = 1
        bus.call(1, a=6)
        cmp = [bus.m[V["v_cmp"] + i] for i in range(64)]
        ok &= check(tag + ": composite: its codes", list(bus.m[0xFFB0:0xFFB4]) == [cmp[v] for v in (0x00, 0x0B, 0x26, 0x3F)],
                    list(bus.m[0xFFB0:0xFFB4]))
        bus.m[VIDCFG + 6] = 0
        bus.call(1, a=6)
        bus.call(5, a=1)                        # VidPhase 1
        ok &= check(tag + ": the phase swapped: orange and blue", list(bus.m[0xFFB0:0xFFB4]) == [0x00, 0x26, 0x0B, 0x3F],
                    list(bus.m[0xFFB0:0xFFB4]))
        bus.call(5, a=0)
        # off
        bus.m[VIDCFG] = 0
        bus.call(1, a=0)
        ok &= check(tag + ": VidApply 0, Black and white: off, all given back",
                    bus.m[G_DIRTY] == 0x39 and bus.w16(SV_IRQ + 1) == IRQ_RTS and bus.sb_used() == []
                    and bus.rels == 1 and native(bus), (bus.rels, bus.sb_used()))
        if ok:
            print("  %s: all right" % tag)
    # (2026-12-27) black and white, green: the GIME's own 256 x 192 x 2
    bus = Bus(2, 128)
    before = bytes(bus.m[0x0400:0x1C00])
    bus.call(1, a=0)
    check("Screen: Black and white: the GIME's own 256 x 192 x 2, nothing taken",
          native(bus) and bus.sb_used() == [] and bus.allocs == 0 and not bus.loads
          and bytes(bus.m[0x0400:0x1C00]) == before)
    bus.m[VIDCFG] = 1
    bus.call(1, a=0)
    check("Screen: Green: the same, green", native(bus, 18))
    bus.m[VIDCFG] = 0
    bus.m[TICKRATE] = 50
    bus.call(1, a=0)
    check("50 Hz: VMODE's bit 3", bus.m[0xFF98] == 0x88)
    bus.m[TICKRATE] = 60
    c = bus.call(3, a=3, b=0)
    check("CG6 from it: the VDG's, the Color Computer 2 mode told",
          not (c.cc & 1) and bus.m[c.x] == 3 and bus.m[0xFF90] == 0xCC and bus.w16(0xFF98) == 0
          and bus.w16(0xFF9D) == 0xE000 and bus.m[GIMENAT] == 0
          and list(bus.m[0xFFB0:0xFFC0]) == GPAL_RGB)
    bus.call(1, a=6)
    check("the monitor in a VDG mode: the VDG's mode kept", bus.m[0xFF90] == 0xCC)
    bus.call(4)
    check("VidGUI: the GIME's own again", native(bus))
    for kind in (0, 1):
        bus = Bus(kind)
        bus.call(1, a=0)
        check("no GIME (kind %d): its registers left alone" % kind, bus.gime == {})
    # (2026-12-28) a desk on, GIME Desk not to be loaded: the desk stays, and the
    # setting says which it is, whatever was asked for
    for want in (0, 3, 4):
        bus = Bus(2, 512)
        bus.m[VIDCFG] = 4
        bus.call(1, a=0)
        on = bus.m[0xFF99]
        bus.kfail = True
        bus.m[VIDCFG] = want
        bus.call(1, a=0)
        check("320 x 225 on, %d asked for, GIME Desk not loaded: 320 x 225 stays, vidCfg 4" % want,
              bus.m[VIDCFG] == 4 and bus.m[0xFF99] == on and bus.m[0xFF90] == 0x4C, bus.m[VIDCFG])
    bus = Bus(2, 512)
    bus.nopool = True
    bus.m[VIDCFG] = 2
    bus.call(1, a=0)
    check("no pool pages: the setting back to black and white, the blocks back",
          bus.m[VIDCFG] == 0 and bus.m[G_DIRTY] == 0x39 and bus.sb_used() == [])
    bus = Bus(0)
    bus.m[VIDCFG] = 2
    bus.call(1, a=0)
    check("a Color Computer 2: nothing (no GIME Video or GIME Desk, no hook)",
          bus.loads == 0 and bus.dloads == 0 and bus.m[G_DIRTY] == 0x39)


def sizes():
    v = os.path.getsize(os.path.join(BUILD, "video.mod"))
    check("Video, the part every machine loads, 6 pages at most", v <= 6 * 256, v)
    g = os.path.getsize(os.path.join(BUILD, "video3.mod"))
    k = os.path.getsize(os.path.join(BUILD, "desk3.mod"))
    sv = os.path.getsize(os.path.join(BUILD, "save3.mod"))
    check("GIME Video, loaded beside a program for a GIME mode, 14 pages at most", g <= 14 * 256, g)
    check("GIME Desk, loaded only to put a desk on or off, 9 pages at most", k <= 9 * 256, k)
    check("GIME Save, loaded only for DvSave and DvRestore, 6 pages at most", sv <= 6 * 256, sv)
    print(" Video %d bytes, GIME Video %d, GIME Desk %d, GIME Save %d" % (v, g, k, sv))


H6309 = [False]


def main():
    sizes()
    every_mode(512, 0)
    every_mode(128, 1)
    specials()
    save_tests()
    desk_tests()
    wide_tests()
    full_tests()
    print(" again on a 6309 (rows and desk fills by TFM, W kept):")
    H6309[0] = True
    every_mode(512, 0)
    save_tests()
    wide_tests()
    full_tests()
    print("test_video3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
