#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sound3.py - the Color Computer 3's sound in the background
(2026-12-20): the Sound Library's driver (apps/snd_c3.asm) and GIME Sound
(drivers/sound3.asm) in sim6809.py, with a model of the GIME's timer and
FIRQ, the paging window (the library in a block of its own, as on a real
Color Computer 3) and the 60 Hz tick count.

  - SN_OPEN: GIME Sound loaded (md_load), the device's flags SNF_BACKGND
    and SNF_BGSONG
  - SN_NOTE: back at once; the program runs on (a counter counting) while
    the FIRQ makes the samples: 4986 a second, middle C's pitch; the
    caller's FIRQ on
  - the note let go: the timer stopped, the vector as it was, no FIRQ
  - SN_BGPLAY (songs/BACH.SNG): back at once; the song moves on by itself
    (several pitches over a few seconds) while the program runs; SN_STAT
    bit 1; each 60th's step maps the library's block into the window and
    puts the program's back
  - SN_QUIET: the song stopped, the timer too
  - SN_RUN: the old rate (8860) while it waits
  - SN_CLOSE: GIME Sound let go
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
DONE, STACK, LOOP, COUNT, RTI = 0xDEAD, 0x1F00, 0x0700, 0x0710, 0x0720
POOL = 0x6000                        # GIME Sound's pages
LIBBLK, PRGBLK = 0x30, 0x31          # the library's block, the program's
TICK = 1789773 // 60                 # cycles a 60th at 1.79 MHz


def syms(path, pat=r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)"):
    out = {}
    for line in open(path):
        m = re.match(pat, line)
        if m:
            out[m.group(1)] = int(m.group(2), 16)
    return out


MM = syms(os.path.join(HERE, "..", "include", "memmap.inc"))
KS = syms(os.path.join(BUILD, "aksyms.inc"))
INC = {}
for line in open(os.path.join(HERE, "..", "include", "soundlib.inc")):
    m = re.match(r"(\w+)\s+equ\s+(\$|%)?([0-9A-Fa-f]+)", line)
    if m:
        INC[m.group(1)] = int(m.group(3), {"$": 16, "%": 2, None: 10}[m.group(2)])
IX = {n: INC[n] - 0xC0 for n in ("SN_OPEN", "SN_CLOSE", "SN_NOTE", "SN_QUIET", "SN_STAT", "SN_RUN",
                                 "SN_BGPLAY")}
SONG = 0x5000

fails = []


def check(name, ok, detail=""):
    print("  %-64s %s %s" % (name, "ok" if ok else "FAIL", "" if ok else detail))
    if not ok:
        fails.append(name)
    return bool(ok)


GIMENAT = 0x8ECC                        # include/memmap.inc


class Bus:
    def __init__(self):
        self.init0s = []
        self.m = bytearray(65536)
        self.phys = bytearray(512 * 1024)
        self.cpu = None
        self.tmr, self.tins, self.fen, self.fsrc = 0, False, False, 0
        self.due = None
        self.pend = 0
        self.dac = []
        self.next_tick = TICK
        self.firqs = 0

    def read(self, a):
        if 0x2000 <= a < 0x4000:
            return self.phys[(self.m[0xFFA1] & 0x3F) * 8192 + a - 0x2000]
        if a == 0xFF93:
            v, self.pend = self.pend, 0
            self.cpu.firq_line = False
            return v
        if a in (0xFF00, 0xFF02):
            return 0xFF                     # no key, no button
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if 0x2000 <= a < 0x4000:
            self.phys[(self.m[0xFFA1] & 0x3F) * 8192 + a - 0x2000] = v
            return
        self.m[a] = v
        if a == 0xFF20:
            self.dac.append((self.cpu.cycles, v))
        elif a == 0xFF90:
            self.fen = bool(v & 0x10)
            self.init0s.append(v)
        elif a == 0xFF91:
            self.tins = bool(v & 0x20)
        elif a == 0xFF93:
            self.fsrc = v
        elif a == 0xFF94:
            self.tmr = ((v & 15) << 8) | self.m[0xFF95]
            self.due = self.cpu.cycles + (self.tmr + 1) / 2 if self.tmr else None

    def clock(self):
        c = self.cpu
        if self.due is not None and c.cycles >= self.due:
            period = (self.tmr + 1) / 2 if self.tins else (self.tmr + 1) * 113.6
            self.due += period
            if self.fsrc & 0x20:
                self.pend |= 0x20
                if self.fen:
                    c.firq_line = True
        if c.cycles >= self.next_tick:
            self.next_tick += TICK
            t = ((self.m[0x40] << 8) | self.m[0x41]) + 1
            self.m[0x40], self.m[0x41] = (t >> 8) & 255, t & 255


class Rig:
    def __init__(self):
        self.bus = Bus()
        self.cpu = CPU(self.bus)
        self.bus.cpu = self.cpu
        m = self.bus.m
        lib = open(os.path.join(BUILD, "soundlib.mod"), "rb").read()
        base = LIBBLK * 8192
        self.bus.phys[base:base + len(lib)] = lib
        exp = (lib[9] << 8) | lib[10]
        self.entry = 0x2000 + ((lib[exp] << 8) | lib[exp + 1])
        self.g = open(os.path.join(BUILD, "sound3.mod"), "rb").read()
        m[MM["mmuKind"]] = 2
        m[MM["tickRate"]] = 60
        m[MM["sndCfg"]] = 4                # (the CoCo's own: on a Color Computer 3, its driver)
        m[0xFFF6], m[0xFFF7] = 0x01, 0x0F       # FIRQ -> $010F: JMP the handler
        m[0x010F], m[0x0110], m[0x0111] = 0x7E, RTI >> 8, RTI & 255
        m[RTI] = 0x3B
        m[LOOP:LOOP + 5] = bytes([0x7C, COUNT >> 8, COUNT & 255, 0x20, 0xFB])  # inc COUNT / bra
        self.window(PRGBLK)
        self.loads = self.frees = 0

    def window(self, blk):
        self.bus.m[0xFFA1] = blk
        self.bus.m[MM["win3"]] = blk

    def kernal(self):
        c, m = self.cpu, self.bus.m
        if c.pc == KS["md_load"]:
            d = (m[KS["mdl_d"]] << 8) | m[KS["mdl_d"] + 1]
            rd = self.bus.read
            nm = (rd(d + 2) << 8) | rd(d + 3)
            name = bytes(self.bus.read(nm + i) for i in range(10))
            if name != b"GIME Sound" or self.fail_load:
                c.x, c.cc = 5, c.cc | 1
            else:
                g = self.g
                m[POOL:POOL + len(g)] = g
                exp = (g[9] << 8) | g[10]
                self.bus.write(d, 0x20)
                for i in range(3):
                    v = POOL + ((g[exp + 2 * i] << 8) | g[exp + 2 * i + 1])
                    self.bus.write(d + 4 + 2 * i, v >> 8)
                    self.bus.write(d + 5 + 2 * i, v & 255)
                c.x, c.cc = 0, c.cc & 0xFE
                self.loads += 1
        else:
            if self.bus.read(c.x) != 0xFF:
                self.bus.write(c.x, 0xFF)
                self.frees += 1
        c.pc = (m[c.s] << 8) | m[c.s + 1]
        c.s += 2

    def step(self):
        c = self.cpu
        if c.pc in (KS["md_load"], KS["md_free"]):
            self.kernal()
            return
        c.step()
        self.bus.clock()

    def call(self, name, a=0, b=0, x=0, y=0, d=None):
        """the library through its gate: its block in the window as win3,
        the program's back after (wl_go)"""
        c, m = self.cpu, self.bus.m
        m[MM["tkIx"]] = IX[name]
        self.window(LIBBLK)
        c.s = STACK - 2
        m[c.s], m[c.s + 1] = DONE >> 8, DONE & 255
        if d is not None:
            a, b = d >> 8, d & 255
        c.a, c.b, c.x, c.y, c.dp, c.pc = a, b, x, y, 0, self.entry
        c.cc = 0x50                     # (IRQ and FIRQ held, as TIGER has them)
        c0 = c.cycles
        while c.pc != DONE:
            self.step()
            if c.cycles - c0 > 60_000_000:
                raise SystemExit("call %s did not end" % name)
        self.window(PRGBLK)
        return c, c.cycles - c0

    def run(self, cycles):
        """the program: a loop counting, with the CC the last call left"""
        c = self.cpu
        c.pc = LOOP
        c.s = STACK - 2
        c0 = c.cycles
        wins = set()
        while c.cycles - c0 < cycles:
            self.step()
            if c.pc == LOOP:
                wins.add((self.bus.m[0xFFA1], self.bus.m[MM["win3"]]))
        return wins

    fail_load = False


def pitch(dac, rate_cyc):
    """the fundamental of one square voice from its rising edges"""
    edges = [c for (c, v), (c0, v0) in zip(dac[1:], dac[:-1]) if v > v0]
    if len(edges) < 3:
        return 0
    per = (edges[-1] - edges[0]) / (len(edges) - 1)
    return 1789773 / per


def main():
    print("test_sound3: a Color Computer 3's sound in the background")
    r = Rig()
    r.bus.m[GIMENAT] = 0x80             # (2026-12-27) a GIME screen on: its mode kept
    c, n = r.call("SN_OPEN")
    ok = not (c.cc & 1) and c.a == 3
    check("SN_OPEN: 3 voices, GIME Sound loaded", ok and r.loads == 1, (c.cc, c.a, r.loads))
    check("SN_OPEN: SNF_BACKGND and SNF_BGSONG", c.b & INC["SNF_BACKGND"] and c.b & INC["SNF_BGSONG"],
          bin(c.b))
    c, n = r.call("SN_NOTE", a=0, b=40)
    check("SN_NOTE: back at once (%d cycles)" % n, n < 3000)
    check("SN_NOTE: the caller's FIRQ on", not (c.cc & 0x40), hex(c.cc))
    check("the GIME's timer at 4986 a second", r.bus.tmr == 717 and r.bus.tins and r.bus.fen, r.bus.tmr)
    m = r.bus.m
    m[COUNT] = 0
    r.bus.dac.clear()
    r.run(TICK * 30)
    dac = list(r.bus.dac)
    gaps = [b[0] - a[0] for a, b in zip(dac, dac[1:])]
    avg = sum(gaps) / max(1, len(gaps))
    check("samples about 359 cycles apart (%.1f)" % avg, 350 < avg < 368)
    hz = pitch(dac, 359)
    check("middle C (%.1f Hz)" % hz, abs(hz - 261.6) < 4)
    check("the program ran on meanwhile", m[COUNT] > 50, m[COUNT])
    c, n = r.call("SN_NOTE", a=0, b=0)
    check("the note let go: the timer stopped", r.bus.tmr == 0)
    check("  the FIRQ's vector as it was", (m[0x0110] << 8 | m[0x0111]) == RTI)
    # a song in the background
    song = open(os.path.join(HERE, "..", "songs", "BACH.SNG"), "rb").read()
    m[SONG:SONG + len(song)] = song
    c, n = r.call("SN_BGPLAY", x=SONG, d=len(song), y=64)
    check("SN_BGPLAY: back at once (%d cycles)" % n, not (c.cc & 1) and n < TICK * 6, (c.cc, hex(c.x)))
    c, n = r.call("SN_STAT")
    check("SN_STAT: bit 1, a song plays", c.a & 2, c.a)
    r.bus.dac.clear()
    m[COUNT] = 0
    wins = r.run(TICK * 180)
    dac = list(r.bus.dac)
    pitches = set()
    for i in range(0, len(dac) - 600, 600):
        hz = pitch(dac[i:i + 600], 359)
        if hz:
            pitches.add(round(hz / 10))
    check("the song moves on by itself (%d pitches in 3 s)" % len(pitches), len(pitches) >= 4, pitches)
    check("the program ran on meanwhile", m[COUNT] > 100, m[COUNT])
    check("the program's window as it had it, each time", wins == {(PRGBLK, PRGBLK)}, wins)
    c, n = r.call("SN_QUIET")
    c, n = r.call("SN_STAT")
    check("SN_QUIET: the song stopped, the timer too", not (c.a & 2) and r.bus.tmr == 0, (c.a, r.bus.tmr))
    # SN_RUN waits, at the old rate
    r.call("SN_NOTE", a=1, b=52)
    r.bus.dac.clear()
    c, n = r.call("SN_RUN", d=10)
    dac = list(r.bus.dac)
    gaps = [b[0] - a[0] for a, b in zip(dac, dac[1:])]
    avg = sum(gaps) / max(1, len(gaps))
    check("SN_RUN: waits its 10 60ths at 8860 a second (%.1f cycles)" % avg,
          TICK * 9 < n < TICK * 12 and 195 < avg < 210)
    check("after it: 4986 a second again, the note still on", r.bus.tmr == 717)
    r.call("SN_QUIET")
    c, n = r.call("SN_CLOSE")
    check("SN_CLOSE: GIME Sound let go, the timer stopped", r.frees == 1 and r.bus.tmr == 0, (r.frees,))
    check("INIT0: the GIME's own video mode kept, the FIRQs on, then off",
          r.bus.init0s and set(r.bus.init0s) == {0x4C, 0x5C} and r.bus.init0s[-1] == 0x4C
          and r.bus.m[GIMENAT] == 0x80, [hex(v) for v in r.bus.init0s])
    print("test_sound3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
