#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_speech.py - the Speech Library (apps/speech.asm) against its model
(tools/mkspeech.py), sample for sample, in sim6809.py.

The module is run as the Kernal would call it (UICall $E0: r0 = the text,
A = the output, B = the voice); every byte it writes to the DAC is kept
with the cycle it was written in. The model's samples must be the same
bytes in the same order (the library writes each sample twice: the second
is the Orchestra-90's right side, the same address on the CoCo's DAC), and
the samples must come 76 cycles apart inside a burst. (Before and after
them, 32 steps each: the output ramped up to its middle and down.)

  test_speech.py [--wav DIR]   (DIR: the library's own sound as .wav files)
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
import mkspeech as M                                          # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
AT = 0x3000
DONE = 0xDEAD
STACK = 0x2F00
TEXTAT = 0x0600
VSYNC = 14915                # cycles a 60th at 0.89 MHz

SYM = {}
for line in open(os.path.join(BUILD, "geosapi.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: SYM[m.group(1)] = int(m.group(2), 16)
MM = {}
for line in open(os.path.join(HERE, "..", "include", "memmap.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: MM[m.group(1)] = int(m.group(2), 16)


class Bus:
    def __init__(self, cpu_ref):
        self.m = bytearray(65536)
        self.cpu = cpu_ref
        self.dac = []
        self.ticks = 0
        self.lastvs = 0
        self.slow = []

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
        return self.m[a]

    def write(self, a, v):
        if a in (0xFF20, 0xFF7A, 0xFF7B):
            self.dac.append((self.cpu[0].cycles, a, v))
        elif a in (0xFFD8, 0xFFD9):
            self.slow.append(a)
        self.m[a] = v


AKS = {}
for line in open(os.path.join(BUILD, "aksyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m: AKS[m.group(1)] = int(m.group(2), 16)


def run(text, out=0, voice=0):
    ref = [None]
    bus = Bus(ref)
    cpu = CPU(bus)
    ref[0] = cpu
    raw = open(os.path.join(BUILD, "speech.mod"), "rb").read()
    bus.m[AT:AT + len(raw)] = raw
    bus.m[SYM["AddTicks"]] = 0x39                         # RTS
    # (0.698) its working space from mm_alloc (the pool, a stock CoCo 2):
    # X = the first whole page after the module, carry clear; mm_rel: RTS
    ws = (AT + len(raw) + 255) & 0xFF00
    ma, mr = AKS["mm_alloc"], AKS["mm_rel"]
    bus.m[ma:ma + 5] = bytes([0x8E, ws >> 8, ws & 255, 0x1C, 0xFE])  # ldx #ws, andcc #$FE
    bus.m[ma + 5] = 0x39
    bus.m[mr] = 0x39
    bus.m[MM["tkIx"]] = 0
    bus.m[MM["mmuKind"]] = 0
    t = text.encode() + b"\0"
    bus.m[TEXTAT:TEXTAT + len(t)] = t
    bus.m[0], bus.m[1] = TEXTAT >> 8, TEXTAT & 255         # r0
    exp = (raw[9] << 8) | raw[10]
    entry = AT + ((raw[exp] << 8) | raw[exp + 1])
    cpu.s = STACK
    cpu.s -= 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 255
    cpu.pc = entry
    cpu.a, cpu.b, cpu.dp = out, voice, 0
    n = 0
    while cpu.pc != DONE:
        cpu.step()
        n += 1
        if n > 60_000_000: raise SystemExit("did not end")
    return bus, cpu


def check(text, voice=0, out=0, wavdir=None, tag="t"):
    bus, cpu = run(text, out, voice)
    ramp = 2 * 32                      # (the ramps up and down: 32 steps)
    dac = bus.dac[ramp:-ramp]
    w = [v for (c, a, v) in dac]
    cyc = [c for (c, a, v) in dac]
    got = w[0::2] if out == 0 else [v for (c, a, v) in dac if a == 0xFF7A]
    vo = M.FEMALE if voice & 1 else M.MALE
    sp = M.SPEEDS[(voice >> 1) & 3]
    want = M.render(M.frames(M.text(text, M.parse()), vo, sp))
    ok = got == want
    first = next((i for i in range(min(len(got), len(want))) if got[i] != want[i]), None)
    gaps = [cyc[i + 2] - cyc[i] for i in range(0, len(cyc) - 3, 2)]
    inner = sum(1 for g in gaps if g == M.CYC)
    print("%-44s %s  samples %d/%d%s  76-cycle steps %d of %d  %.2f s" % (
        repr(text)[:44], "ok  " if ok else "DIFF", len(got), len(want),
        "" if ok else " (first at %s)" % first, inner, len(gaps), cpu.cycles / M.CPU))
    if wavdir:
        # the sound as heard: each written value held until the next
        import numpy as np
        rate = 16000
        t0 = cyc[0]
        n = int((cyc[-1] - t0) / M.CPU * rate) + 1
        y = np.zeros(n)
        j = 0
        vals = [(c, v) for (c, a, v) in dac if a != 0xFF7B]
        for k in range(n):
            tc = t0 + k * M.CPU / rate
            while j + 1 < len(vals) and vals[j + 1][0] <= tc: j += 1
            y[k] = vals[j][1]
        import wave
        y = np.clip((y - 3 * M.BIAS) * 200, -32000, 32000).astype("<i2")
        f = wave.open(os.path.join(wavdir, tag + ".wav"), "wb")
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate); f.writeframes(y.tobytes()); f.close()
    return ok


if __name__ == "__main__":
    wd = sys.argv[sys.argv.index("--wav") + 1] if "--wav" in sys.argv else None
    tests = [("Hello world.", 0, 0), ("TIGER can speak, on any sound device!", 0, 0),
             ("Please insert disk 2.", 1, 0), ("The quick brown fox jumps over the lazy dog.", 2, 1)]
    good = 0
    for i, (t, v, o) in enumerate(tests):
        good += check(t, v, o, wd, "s%d" % i)
    print("%d of %d" % (good, len(tests)))
    sys.exit(0 if good == len(tests) else 1)
