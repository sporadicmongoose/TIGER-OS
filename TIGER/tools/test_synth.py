#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_synth.py - the Sound Library, its drivers and the synth (0.679,
apps/snd_soft.asm) in sim6809.py: the library's module run as the Kernal calls it (IOCall $C0 up: tkIx =
the call's offset), every byte it writes to the DAC kept with its cycle.

  - the computer's own sound (2026-12-28): a tone and a beep, nothing else;
    SN_CAPS on it, the Orchestra-90, the Games Master and the Speech/Sound
    Cartridges; the drivers loaded and let go
  - the square loop (no SN_VOICE): samples 101 cycles apart, 0 or $40 for
    one voice, its pitch right
  - the synth loop: 196 cycles apart
  - a sawtooth, a triangle and a pulse 64 wide alone: their pitch, their
    shape (the sawtooth rising, the triangle up and down, the pulse a
    quarter of the time on)
  - the noise: many values, all 0 or its level
  - the master volume and mute (2026-12-30): on every device, its bits beside
    the voice's, the notes sounding, the squares' quieter loop
  - an envelope: the level rising through the attack, held, then falling
    after the note is let go
  - the phases kept across the 60ths (no click: a voice's period the same
    each side of sm_tick's pause)

  test_synth.py [--wav FILE]   (FILE: a little tune, played by the library's
                                own code, as the DAC would sound)
"""
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
AT = 0x3000
DONE = 0xDEAD
STACK = 0x2F00
VSYNC = 14915                # cycles a 60th at 0.89 MHz
CLK = 894886

SYM = {}
for f in ("geosapi.inc", "aksyms.inc"):
    for line in open(os.path.join(BUILD, f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line, re.I)
        if m: SYM[m.group(1)] = int(m.group(2), 16)
MM = {}
for line in open(os.path.join(HERE, "..", "include", "memmap.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: MM[m.group(1)] = int(m.group(2), 16)
INC = {}
for line in open(os.path.join(HERE, "..", "include", "soundlib.inc")):
    m = re.match(r"(\w+)\s+equ\s+(\$?)([0-9A-Fa-f]+)", line)
    if m: INC[m.group(1)] = int(m.group(3), 16 if m.group(2) else 10)

OPEN, CLOSE, NOTE, QUIET, RUN, PLAY, VOICE, TONE, BEEP, CAPS, VOLUME = 0, 3, 9, 12, 18, 24, 33, 42, 45, 48, 51
POOL = 0x5000                # a driver's pages
MODS = {b"Sound SSC": "sndssc", b"Sound O90": "sndo90", b"Sound GMC": "sndgmc"}


class Bus:
    def __init__(self, ref):
        self.m = bytearray(65536)
        self.cpu = ref
        self.dac = []
        self.lastvs = 0
        self.ssc = False
        self.psg = []
        self.speed = []
        self.irq = None

    def read(self, a):
        if a == 0xFF03:
            c = self.cpu[0].cycles
            return 0x80 if c - self.lastvs >= VSYNC else 0
        if a == 0xFF02:
            c = self.cpu[0].cycles
            if c - self.lastvs >= VSYNC:
                self.lastvs += VSYNC * ((c - self.lastvs) // VSYNC)
            return 0xFF
        if a == 0xFF00:
            return 0xFF                 # no key, no button
        if a == 0xFF7E:
            return 0xC0 if self.ssc else 0  # the cartridge: ready, quiet
        if a == 0xFF49:
            return 0xFF                 # no floppy controller there
        return self.m[a]

    def write(self, a, v):
        if a in (0xFF20, 0xFF7A, 0xFF7B):
            self.dac.append((self.cpu[0].cycles, a, v))
        if a in (0xFFD8, 0xFFD9):
            self.speed.append(a & 1)
        if a in (0xFF41, 0xFF7E):
            self.psg.append((a, v))
        self.m[a] = v


class Lib:
    def __init__(self, dev=2, ssc=False, load=True):
        ref = [None]
        self.bus = Bus(ref)
        self.bus.ssc = ssc
        self.load, self.loads, self.frees = load, [], 0
        self.cpu = CPU(self.bus)
        ref[0] = self.cpu
        raw = open(os.path.join(BUILD, "soundlib.mod"), "rb").read()
        m = self.bus.m
        m[AT:AT + len(raw)] = raw
        for n in ("AddTicks", "MouseOff", "MouseUp", "md_load", "md_free", "GetNextChar"):
            m[SYM[n]] = 0x39                             # RTS
        m[MM["mmuKind"]] = 0
        m[MM["tickRate"]] = 60
        m[MM["sndCfg"]] = dev
        exp = (raw[9] << 8) | raw[10]
        self.entry = AT + ((raw[exp] << 8) | raw[exp + 1])
        self.end = AT + len(raw)
        self.call(OPEN)

    def call(self, ix, a=0, b=0, x=0, d=None):
        cpu, m = self.cpu, self.bus.m
        m[MM["tkIx"]] = ix
        cpu.s = STACK - 2
        m[cpu.s], m[cpu.s + 1] = DONE >> 8, DONE & 255
        cpu.pc = self.entry
        if d is not None: a, b = d >> 8, d & 255
        cpu.a, cpu.b, cpu.x, cpu.dp = a, b, x, 0
        n = 0
        tick = cpu.cycles
        while cpu.pc != DONE:
            if cpu.pc == SYM["md_load"]:
                self.md_load()
            elif cpu.pc == SYM["md_free"]:
                self.frees += 1
                m[cpu.x] = 0xFF
            cpu.step()
            if cpu.cycles - tick >= VSYNC:      # the frame's interrupt: k_ticks
                tick += VSYNC
                t = (m[0x40] << 8 | m[0x40 + 1]) + 1 & 0xFFFF
                m[0x40], m[0x40 + 1] = t >> 8, t & 255
            n += 1
            if n > 80_000_000: raise SystemExit("did not end")
        return cpu

    def md_load(self):
        cpu, m = self.cpu, self.bus.m
        x = cpu.x
        a, name = m[x + 2] << 8 | m[x + 3], b""
        while m[a]:
            name += bytes([m[a]])
            a += 1
        self.loads.append(name)
        if not self.load or name not in MODS:
            cpu.cc |= 1
            return
        raw = open(os.path.join(BUILD, MODS[name] + ".mod"), "rb").read()
        m[POOL:POOL + len(raw)] = raw
        e = raw[9] << 8 | raw[10]
        t = POOL + (raw[e] << 8 | raw[e + 1])
        m[x], m[x + 4], m[x + 5] = POOL >> 8, t >> 8, t & 255
        cpu.cc &= 0xFE

    def caps(self):
        self.call(CAPS, x=0x0800)
        c = self.bus.m[0x0800:0x0800 + INC["SC_SIZE"]]
        return tuple(c[:6]) + (bytes(c[6:]).split(b"\0")[0].decode(),)

    def note(self, v, k): self.call(NOTE, v, k)
    def voice(self, v, what, val): self.call(VOICE, v, INC[what], val)

    def run(self, ticks):
        i = len(self.bus.dac)
        c0 = self.cpu.cycles
        self.call(RUN, d=ticks)
        return self.bus.dac[i:], c0


L90 = 0xFF7A                 # the Orchestra-90's left side: voice 0


def gaps(dac, port=L90):
    cyc = [c for (c, a, v) in dac if a == port]
    g = {}
    for i in range(len(cyc) - 1):
        d = cyc[i + 1] - cyc[i]
        g[d] = g.get(d, 0) + 1
    return g


def vals(dac, port=L90):
    return [v for (c, a, v) in dac if a == port]


def hz_of(dac, port=L90):
    """the fundamental from the crossings of the middle, by the cycles,
    between sm_tick's pauses only (across one the phase jumps on)"""
    d = [(c, v) for (c, a, v) in dac if a == port][1:-1]
    v = [x for (c, x) in d]
    mid = (max(v) + min(v)) / 2
    step = min(d[i + 1][0] - d[i][0] for i in range(len(d) - 1))
    per = []
    last = None
    for i in range(1, len(d)):
        if d[i][0] - d[i - 1][0] > step:
            last = None
            continue
        if v[i - 1] < mid <= v[i]:
            if last is not None: per.append(d[i][0] - last)
            last = d[i][0]
    if not per: return 0
    return CLK * len(per) / sum(per)


def pitch(v):
    """the period in samples (between pauses)"""
    mid = (max(v) + min(v)) / 2
    ups = [i for i in range(1, len(v)) if v[i - 1] < mid <= v[i]]
    if len(ups) < 3: return None
    return (ups[-1] - ups[0]) / (len(ups) - 1)


def key_hz(k): return 27.5 * 2 ** ((k - 1) / 12)


fails = 0


def ok(cond, what):
    global fails
    print("%s  %s" % ("ok  " if cond else "FAIL", what))
    if not cond: fails += 1


def device_checks():
    L = Lib(0)                                      # nothing there
    c = L.cpu
    ok(L.caps() == (4, 0, 0, 0x80, 1, 88, "built in") and L.loads == [], "no device: the computer's own sound, a tone only: %s" % (L.caps(),))
    for what, ix, kw in (("SN_NOTE", NOTE, dict(b=40)), ("SN_VOICE", VOICE, {}), ("SN_RUN", RUN, dict(d=5)), ("SN_SAY", 6, {})):
        L.call(ix, **kw)
        ok(c.cc & 1 and c.x == 0x70, "%s there: carry set, NO_SOUND_DEV" % what)
    L.call(QUIET)
    ok(not c.cc & 1, "SN_QUIET there: nothing to do")
    for cc3 in (0, 2):
        L.bus.m[MM["mmuKind"]] = cc3
        L.bus.dac = []
        t0 = c.cycles
        L.call(TONE, a=49, b=63, x=30)
        d = [q for q in L.bus.dac if q[1] == 0xFF20]
        g = gaps(d[1:-1], 0xFF20)
        ok(set(g) <= {101, 116} and g[101] > 4200, "SN_TONE: 101 cycles a sample %s" % g)
        hz = hz_of(d, 0xFF20) * (2 if cc3 else 1)
        ok(abs(hz / 440 - 1) < 0.01, "SN_TONE, A4: %.1f Hz%s" % (hz, " (a Color Computer 3)" if cc3 else ""))
        ok(max(v for _, _, v in d) == 252 and d[-1][2] == 0, "SN_TONE: full volume, then quiet")
        ok(28 < (c.cycles - t0) / VSYNC < 32 and not c.cc & 1, "SN_TONE: %.1f 60ths" % ((c.cycles - t0) / VSYNC))
    L.call(TONE, a=0, b=63, x=30)
    ok(c.cc & 1 and c.x == 17, "SN_TONE: pitch 0 refused")
    t0 = c.cycles
    L.call(BEEP)
    ok(L.bus.m[SYM["bp_n"]] == 6 and c.cycles - t0 < 150, "SN_BEEP: set going, back in %d cycles" % (c.cycles - t0))
    L = Lib(5)
    ok(L.caps()[0] == 4, "Settings' old Ad-hoc: the computer's own")
    L = Lib(0, ssc=True)
    ok(L.caps() == (1, 1, 3, 0xC7, 1, 88, "Speech/Sound Pak") and L.loads == [b"Sound SSC"], "the cartridge found: %s" % (L.caps(),))
    L.call(TONE, a=49, b=63, x=10)
    ok(not L.cpu.cc & 1 and any(a == 0xFF7E for a, v in L.bus.psg), "SN_TONE on it: its own voice")
    L.bus.psg = []
    L.note(1, 49)
    v = [v for a, v in L.bus.psg if a == 0xFF7E]
    v = v[1:] if v and v[0] == 0xAF else v
    ok(v == [2, 254, 3, 0, 9, 13] or v == [2, 254, 9, 13], "SN_NOTE on it: A4 on its second tone %s" % v)
    L.call(PLAY, x=0x0900, d=100)
    ok(L.cpu.cc & 1, "SN_PLAY: not a song, refused")
    L.bus.m[MM["mmuKind"]] = 2
    L.note(1, 0)
    L.bus.psg = []
    L.note(2, 49)
    v = [v for a, v in L.bus.psg if a == 0xFF7E]
    ok(v == [4, 508 & 255, 5, 1, 10, 13], "on a Color Computer 3: twice the period, the same pitch %s" % v)
    L.note(2, 0)
    ok(L.caps()[4] == 13, "on a Color Computer 3: its lowest key 13")
    for k, per in ((13, 4068), (12, 2155)):         # (12 bits: below, an octave up)
        L.bus.psg = []
        L.note(2, k)
        v = [v for a, v in L.bus.psg if a == 0xFF7E]
        ok(v[:4] == [4, per & 255, 5, per >> 8], "key %d there: period %d %s" % (k, per, v))
    ok(L.bus.speed == [], "the computer's speed never touched")
    L.bus.m[MM["mmuKind"]] = 0
    L.call(CLOSE)
    ok(L.frees == 1, "SN_CLOSE: its driver let go")
    L = Lib(3)
    ok(L.caps()[:6] == (3, 1, 3, 0xC6, 27, 88), "the Games Master Cartridge: %s" % (L.caps(),))
    L = Lib(3, load=False)
    ok(L.caps()[0] == 4, "its driver not on the disk: the computer's own")
    ok(Lib(2).caps() == (2, 2, 3, 0xDB, 1, 88, "Orchestra-90"), "the Orchestra-90: %s" % (Lib(2).caps(),))


def volume_checks():
    ask, mute, sound, flip = (INC["SNV_" + q] for q in ("ASK", "MUTE", "SOUND", "FLIP"))
    cfg = MM["sndCfg"]
    L = Lib(0)                                      # the setting's bits
    c, m = L.cpu, L.bus.m
    m[cfg + 2], m[cfg + 3] = 1, 2                   # an older system's: a female voice, faster

    def vol(a):
        L.call(VOLUME, a=a)
        return (c.a, c.b, c.cc & 1)
    ok(vol(ask) == (63, 0, 0), "SN_VOLUME: an older system's setting is full, not muted")
    good = all(vol(v) == (v, 0, 0) and m[cfg + 2] == 1 and m[cfg + 3] & 3 == 2 for v in range(64))
    ok(good, "SN_VOLUME: 0-63 as set, the voice's bits kept")
    vol(20)
    r = [vol(q) for q in (mute, ask, 30, sound, flip, flip)]
    ok(r == [(20, 1, 0), (20, 1, 0), (30, 1, 0), (30, 0, 0), (30, 1, 0), (30, 0, 0)], "SN_VOLUME: muted, the volume kept; sounding again; the other: %s" % r)
    vol(64)
    ok(c.cc & 1 and c.x == 17, "SN_VOLUME: 64 refused")
    for v, a, on in ((40, sound, 1), (40, mute, 0), (0, sound, 0)):
        vol(v)
        vol(a)
        m[SYM["bp_n"]] = 0
        L.call(BEEP)
        ok((m[SYM["bp_n"]] != 0) == bool(on), "SN_BEEP at %d%s: %s" % (v, ", muted" if a == mute else "", "heard" if on else "none"))
    tops = []
    for v in range(64):                             # the tone: louder with each step, as long
        vol(v)
        L.bus.dac = []
        t0 = c.cycles
        L.call(TONE, a=49, b=63, x=3)
        d = [q[2] for q in L.bus.dac if q[1] == 0xFF20]
        tops.append(max(d))
        if any(x & 3 for x in d) or not 1.9 < (c.cycles - t0) / VSYNC < 4: tops.append(-1)
    ok(tops == sorted(tops) and tops[0] == 0 and tops[63] == 252 and tops[1] > 0, "SN_TONE: silent at 0, louder with each step, 252 at 63 (%d levels)" % len(set(tops)))

    for dev, name in ((3, "Games Master"), (1, "Speech/Sound")):
        L = Lib(dev, ssc=dev == 1)
        c, m = L.cpu, L.bus.m
        ok((L.caps(), m[0x0800 + INC["SC_VOL"]])[1] == (16 if dev == 3 else 11), "%s: SN_CAPS says its steps" % name)

        def level(voice):                           # the last volume written for a voice
            r = None
            if dev == 3:
                for a, v in L.bus.psg:
                    if a == 0xFF41 and v & 0xF0 == 0x90 + 32 * voice: r = 15 - (v & 15)
            else:
                b = [v for a, v in L.bus.psg if a == 0xFF7E]
                for i in range(len(b) - 1):
                    if b[i] == 8 + voice and b[i + 1] <= 13: r = b[i + 1]
            return r
        got = []
        for v in range(64):
            L.call(VOLUME, a=v)
            L.note(1, 0)
            L.bus.psg = []
            L.note(1, 49)
            got.append(level(1) or 0)
        full = 15 if dev == 3 else 13
        ok(got == sorted(got) and got[0] == 0 and got[1] > 0 and got[63] == full, "%s: a note silent at 0, louder with each step, %d at 63 (%d levels)" % (name, full, len(set(got))))
        L.bus.psg = []
        L.call(VOLUME, a=mute)
        ok(level(1) == 0 and level(0) in (None, 0) and level(2) in (None, 0), "%s: a note sounding stops at mute" % name)
        L.bus.psg = []
        L.call(VOLUME, a=sound)
        ok(level(1) == full and not level(0) and not level(2), "%s: and sounds again, that one only" % name)

    amp = {}
    for v in (63, 43, 23, 3, 0):                    # the Orchestra-90, each loop
        for wave in (None, "VW_SAW", "VW_PULSE"):
            L = Lib(2)
            L.call(VOLUME, a=v)
            if wave: L.voice(0, "VS_WAVE", INC[wave])
            L.note(0, 49)
            d, _ = L.run(20)
            g = gaps(d)
            top = max(g, key=g.get)
            want = 196 if wave else 101 if v == 63 else 111
            amp[wave, v] = max(vals(d))
            hz = hz_of(d) if v > 3 else 440
            if top != want or abs(hz / 440 - 1) > 0.012:
                ok(False, "Orchestra-90 at %d, %s: %d cycles, %.1f Hz" % (v, wave, top, hz))
    for wave in (None, "VW_SAW", "VW_PULSE"):
        a = [amp[wave, v] for v in (63, 43, 23, 3, 0)]
        w = [a[0] * x for x in (1, 10 ** -.5, .1, 0)]
        ok(a[4] == 0 and all(abs(x - y) <= max(2, y * .1) for x, y in zip(a, w[:3])) and a[2] > a[3], "Orchestra-90, %s: 10 dB for 21 of the 63, in tune: %s" % (wave or "squares", a))
    L = Lib(2)                                      # three voices at once, half loud: the sums
    L.call(VOLUME, a=43)
    for q, k in enumerate((49, 53, 56)): L.note(q, k)
    d, _ = L.run(30)
    s = (sorted(set(vals(d, 0xFF7A))), sorted(set(vals(d, 0xFF7B))))
    ok(s[0] == s[1] and len(s[0]) == 4, "Orchestra-90, squares: a side's four levels %s" % (s[0],))
    L.call(VOLUME, a=63)                            # full again: the noise's page as it was
    L.note(3, 60)
    d, _ = L.run(10)
    ok(max(vals(d)) > 150, "Orchestra-90: full again")


def main():
    device_checks()
    volume_checks()
    # the square loop, as before
    L = Lib()
    L.note(0, 49)                                   # A4
    d, _ = L.run(20)
    g = gaps(d)
    top = max(g, key=g.get)
    ok(top == 101, "square loop: samples %d cycles apart (%d of %d)" % (top, g[top], sum(g.values())))
    v = vals(d)[2:-1]
    ok(set(v) <= {0, 0x80}, "square loop: one voice 0 or $80 (%s)" % sorted(set(v))[:6])
    p = pitch(v)
    hz = hz_of(d)
    ok(abs(hz / 440 - 1) < 0.01, "square loop: A4 at %.1f Hz" % hz)

    # the synth: each wave alone
    rate = CLK / 196
    for wave, name in ((INC["VW_SAW"], "sawtooth"), (INC["VW_TRI"], "triangle"), (INC["VW_PULSE"], "pulse 64")):
        L = Lib()
        L.voice(0, "VS_WAVE", wave)
        if name.startswith("pulse"): L.voice(0, "VS_WIDTH", 64)
        L.note(0, 37)                               # A3, 220 Hz
        d, _ = L.run(20)
        g = gaps(d)
        top = max(g, key=g.get)
        ok(top == 196, "%s: samples %d cycles apart (%d of %d)" % (name, top, g[top], sum(g.values())))
        v = [x for x in vals(d)[1:-1]]
        p = pitch(v)
        hz = hz_of(d)
        ok(abs(hz / 220 - 1) < 0.01, "%s: A3 at %.1f Hz" % (name, hz))
        n = int(round(p * 4))
        seg = v[200:200 + n]
        if name == "sawtooth":
            rises = sum(1 for i in range(1, len(seg)) if seg[i] > seg[i - 1])
            falls = sum(1 for i in range(1, len(seg)) if seg[i] < seg[i - 1])
            ok(rises > 3 * falls and max(v) >= 56, "sawtooth: rising, falling once a period (%d up, %d down, top %d)" % (rises, falls, max(v)))
        elif name == "triangle":
            rises = sum(1 for i in range(1, len(seg)) if seg[i] > seg[i - 1])
            falls = sum(1 for i in range(1, len(seg)) if seg[i] < seg[i - 1])
            ok(abs(rises - falls) <= 4 and max(v) >= 52, "triangle: up as much as down (%d, %d, top %d)" % (rises, falls, max(v)))
        else:
            on = sum(1 for x in v if x) / len(v)
            ok(abs(on - 0.25) < 0.02, "pulse 64: on %.3f of the time" % on)

    # a pulse swept: its width changing
    L = Lib()
    L.voice(0, "VS_SWEEP", 4)
    L.note(0, 25)
    d, _ = L.run(60)
    v = vals(d)
    per = int(round(rate / key_hz(25)))
    duty = [sum(1 for x in v[i:i + per * 4] if x) / (per * 4) for i in range(0, len(v) - per * 4, rate // 6 if False else int(rate / 6))]
    ok(max(duty) - min(duty) > 0.3, "sweep: the width moving (on %.2f to %.2f)" % (min(duty), max(duty)))

    # the noise alone
    L = Lib()
    L.note(3, 60)
    d, _ = L.run(20)
    v = vals(d)[1:-1]
    lv = max(v)
    lvl = 63
    most = sum(1 for x in v if x in (0, lvl)) / len(v)
    ok(most > 0.7 and lv >= 56, "noise: 0 or its level 63 (%.2f of the samples; the rest the state's bytes)" % most)
    flips = sum(1 for i in range(1, len(v)) if v[i] != v[i - 1]) / len(v)
    ok(0.2 < flips < 0.8, "noise: changing %.2f of the samples" % flips)

    # an envelope: attack 9, decay 0, sustain 8, release 9
    L = Lib()
    L.voice(0, "VS_ENV", 0x9089)
    L.voice(0, "VS_WAVE", INC["VW_SAW"])
    L.note(0, 37)
    d1, _ = L.run(60)
    L.note(0, 0)
    d2, _ = L.run(90)
    v1, v2 = vals(d1), vals(d2)
    w = int(rate / 60)
    pk = [max(v1[i:i + w]) for i in range(0, len(v1) - w, w)]
    ok(pk[1] < pk[20] and pk[20] <= 37, "envelope: rising, held at its sustain (%d, %d, %d)" % (pk[1], pk[20], pk[-1]))
    pk2 = [max(v2[i:i + w]) for i in range(0, len(v2) - w, w)]
    ok(pk2[0] > 0 and pk2[-1] == 0 and pk2[5] < pk2[0], "envelope: released to silence (%d, %d, %d)" % (pk2[0], pk2[5], pk2[-1]))

    # the Orchestra-90
    L = Lib(2)
    L.voice(1, "VS_WAVE", INC["VW_TRI"])
    L.note(1, 49)
    d, _ = L.run(10)
    g = gaps(d, 0xFF7B)
    top = max(g, key=g.get)
    ok(top == 196, "Orchestra-90: samples %d cycles apart" % top)
    v = vals(d, 0xFF7B)[1:-1]
    hz = hz_of(d, 0xFF7B)
    ok(abs(hz / 440 - 1) < 0.01, "Orchestra-90: A4 at %.1f Hz on the right" % hz)
    ok(max(vals(d, 0xFF7A)) == 0, "Orchestra-90: voice 1 on the right only")

    # the phase kept across the pause: a sawtooth's falls, over 30 60ths,
    # all on one grid of its period (within a sample)
    L = Lib()
    L.voice(0, "VS_WAVE", INC["VW_SAW"])
    L.note(0, 37)
    d, _ = L.run(30)
    cyc = [c for (c, a, v) in d if a == L90]
    v = vals(d)
    falls = [cyc[i] for i in range(1, len(v))
             if v[i] < v[i - 1] - 20 and cyc[i] - cyc[i - 1] == 196]
    # the falls' times against their count: a line (no jump at a pause),
    # its slope the period
    n = [round((t - falls[0]) / (CLK / key_hz(37))) for t in falls]
    k = len(falls)
    mx, my = sum(n) / k, sum(falls) / k
    sl = sum((a - mx) * (b - my) for a, b in zip(n, falls)) / sum((a - mx) ** 2 for a in n)
    err = max(abs(b - (my + sl * (a - mx))) for a, b in zip(n, falls))
    hz = CLK / sl
    ok(err <= 196 * 2.5 and abs(hz / 220 - 1) < 0.006,
       "the phase across the 60ths: %d falls, within %d cycles of a line; %.2f Hz" % (k, err, hz))

    if "--wav" in sys.argv:
        tune(sys.argv[sys.argv.index("--wav") + 1])
    print("%d failed" % fails)
    sys.exit(1 if fails else 0)


def tune(path):
    """the mock-up's tune, played by the library's code"""
    import wave
    L = Lib()
    L.voice(0, "VS_WAVE", INC["VW_TRI"])
    L.voice(1, "VS_SWEEP", 3)
    L.voice(1, "VS_ENV", 0x0090 | 0xB)
    L.voice(2, "VS_WAVE", INC["VW_SAW"])
    L.voice(2, "VS_ENV", 0x0360)
    L.voice(2, "VS_VOL", 9)
    L.voice(3, "VS_ENV", 0x00F6)
    lead = [49, 0, 52, 0, 56, 0, 54, 52, 51, 0, 52, 54, 0, 0, 0, 0,
            52, 0, 51, 0, 49, 0, 47, 0, 49, 0, 0, 0, 0, 0, 0, 0]
    bass = [25, 0, 25, 37, 25, 0, 25, 37]
    chords = [[37, 40, 44], [37, 40, 44], [33, 37, 40], [35, 39, 42]]
    allv = []
    for bar in range(4):
        for i in range(16):
            ln = lead[(bar % 2) * 16 + i]
            if ln: L.note(1, ln)
            elif i % 4 == 3: L.note(1, 0)
            b = bass[i % 8]
            L.note(0, b if b else 0)
            L.note(2, chords[bar][i % 3] + 12)
            if i % 4 == 0: L.note(3, 4)
            elif i % 2 == 0: L.note(3, 80)
            else: L.note(3, 0)
            d, _ = L.run(8)
            allv += d
    rate = 22050
    cyc = [c for (c, a, v) in allv]
    vv = [v for (c, a, v) in allv]
    t0 = cyc[0]
    n = int((cyc[-1] - t0) / CLK * rate)
    out = bytearray()
    j = 0
    prev = 0.0; y = 0.0
    for k in range(n):
        tc = t0 + k * CLK / rate
        while j + 1 < len(cyc) and cyc[j + 1] <= tc: j += 1
        x = vv[j] / 255.0 - 0.5
        y = 0.995 * y + x - prev; prev = x
        s = max(-32767, min(32767, int(y * 44000)))
        out += s.to_bytes(2, "little", signed=True)
    f = wave.open(path, "wb")
    f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate); f.writeframes(bytes(out)); f.close()
    print("the tune: %s" % path)


if __name__ == "__main__":
    main()
