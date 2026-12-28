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


DEVT = 0x7E00                           # the device table's page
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
        m[MM["sndCfg"]] = 5                # (Ad-hoc: only when chosen)
        m[0xFFF6], m[0xFFF7] = 0x01, 0x0F       # FIRQ -> $010F: JMP the handler
        m[0x010F], m[0x0110], m[0x0111] = 0x7E, RTI >> 8, RTI & 255
        m[RTI] = 0x3B
        m[LOOP:LOOP + 5] = bytes([0x7C, COUNT >> 8, COUNT & 255, 0x20, 0xFB])  # inc COUNT / bra
        self.devices([(3, 0)])                  # (an IDE drive, its size not read)
        self.window(PRGBLK)
        self.loads = self.frees = 0

    def window(self, blk):
        self.bus.m[0xFFA1] = blk
        self.bus.m[MM["win3"]] = blk

    def devices(self, drives):
        """the I/O manager's device table: (driver's kind, sectors) each"""
        m = self.bus.m
        m[MM["devTab"]] = DEVT >> 8
        m[DEVT:DEVT + 256] = bytes(256)
        for i, (k, tot) in enumerate(drives):
            d = DEVT + 32 + 32 * i
            m[d], m[d + 3] = 1, k
            m[d + 19:d + 22] = tot.to_bytes(3, "big")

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
        self.loops = 0
        while c.cycles - c0 < cycles or c.pc != LOOP:
            self.step()
            if c.pc == LOOP:
                self.loops += 1
                wins.add((self.bus.m[0xFFA1], self.bus.m[MM["win3"]]))
        return wins

    fail_load = False


def pitch(dac, rate_cyc):
    """the fundamental of one square voice from its rising edges"""
    edges = [c for (c, v), (c0, v0) in zip(dac[1:], dac[:-1]) if v & 0xFC > v0 & 0xFC]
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
    check("SN_NOTE: back at once (%d cycles)" % n, n < 6000)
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
    check("the program ran on meanwhile", r.loops > 1000, r.loops)
    # what it costs: the program's own cycles in 30 60ths, with and without
    def cost():
        r.run(TICK * 4)
        r.run(TICK * 30)
        return r.loops
    chord = {}
    chord["middle C"] = cost()
    r.call("SN_NOTE", a=1, b=44)
    r.call("SN_NOTE", a=2, b=47)
    chord["C E G"] = cost()
    for v, n in ((0, 64), (1, 68), (2, 71)):
        r.call("SN_NOTE", a=v, b=n)
    chord["C E G, two octaves up"] = cost()
    for v in (1, 2):
        r.call("SN_NOTE", a=v, b=0)
    r.call("SN_NOTE", a=0, b=40)
    r.run(TICK * 4)
    r.bus.dac.clear()
    r.run(TICK * 20)
    hz = pitch(r.bus.dac, 359)
    check("two voices let go: the first goes on (%.1f Hz), two levels" % hz,
          abs(hz - 261.6) < 4 and len(set(v & 0xFC for _, v in r.bus.dac)) == 2)
    c, n = r.call("SN_NOTE", a=0, b=0)
    free = cost()
    for k, v in chord.items():
        print("    %-24s %.0f%% of the processor" % (k, 100 - 100 * v / free))
    check("the sound's cost: a third of the processor, high chords 45%", chord["C E G"] > free * 0.66
          and chord["C E G, two octaves up"] > free * 0.55,
          (chord, free))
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
    print("    %-24s %.0f%% of the processor" % ("the song", 100 - 100 * (r.loops / 6) / free))
    check("the program ran on meanwhile", r.loops / 6 > free * 0.6, (r.loops, free))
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
    # (2026-12-28) Ad-hoc is never taken by itself: not by "found by TIGER", nor for the computer's own sound
    for cfg in (0, 4):
        r = Rig()
        m2 = r.bus.m
        m2[MM["sndCfg"]] = cfg
        c, n = r.call("SN_OPEN")
        check("Settings %d on a Color Computer 3: the DAC only while a program waits, no FIRQ" % cfg,
              not (c.cc & 1) and r.loads == 0 and not c.b & (INC["SNF_BGSONG"] | INC["SNF_BACKGND"])
              and c.b & INC["SNF_SOFT"] and r.bus.tmr == 0, (c.cc, c.b, r.loads))
    # (2026-12-27) only with a hard drive: floppies and RAM disks don't count
    for name, drives, want in (("two floppies", [(0, 1440), (0, 0)], False), ("no drives", [], False),
                               ("a RAM disk", [(0, 0), (8, 2048)], False),
                               ("a 2 MB image", [(5, 8192)], False), ("a 2.1 MB image", [(5, 8400)], True),
                               ("a floppy and a 128 MB drive", [(0, 1440), (3, 524288)], True)):
        r = Rig()
        r.devices(drives)
        c, n = r.call("SN_OPEN")
        check("%s: %s" % (name, "GIME Sound" if want else "the program's own sound, no FIRQ"),
              not (c.cc & 1) and (r.loads == 1) == want and bool(c.b & INC["SNF_BGSONG"]) == want
              and (want or r.bus.tmr == 0), (c.cc, c.b, r.loads))
    print("test_sound3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
