#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sched3.py - the Color Computer 3's Scheduler (drivers/sched3.asm)
over the built Kernal, with a model of the GIME's timer and FIRQ (INIT0's
FEN, the FIRQ enable and status register $FF93, the 12-bit timer counting
lines of 63.5 us). Checks:
- the same calls as sched.asm's (Spawn, Yield, Sleep, Exit, List, Kill)
  and the program's r0-r15 kept;
- a task that never gives the processor back is stopped when its slice
  ends and goes on where it was on the next pass, its registers, r0-r15
  and paging window its own;
- a task is stopped only in its own code, never inside a routine outside
  its module (the Kernal's, a library's);
- a task spawned with +$80 is never stopped;
- the FIRQ's vector, INIT0 and the timer are as they were after a pass;
- Caps; and on a machine without the GIME (mmuKind 0), no timer at all;
- (2026-12-20) with GIME Sound (drivers/sound3.asm) playing: the timer and
  the vector left to it, the slices counted in its samples, tasks stopped
  in their own code as before, no sample late by more than a fraction of
  its period while tasks are switched, and GIME Sound still playing after
  the pass."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, TICKS = 0x0400, 0xDEAD, 0x40
MOD_BASE = 0x7000
MMUKIND, WIN_TR, SV_FIRQ = 0x85F9, 0xFFA1, 0x010F
CYC_LINE = 114                       # a line at 1.79 MHz

syms = {}
for line in open(os.path.join(BUILD, "scsyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)
for line in open(os.path.join(BUILD, "tigerjt.inc")):
    if line.startswith("Sched "):
        syms["Sched"] = int(line.split("$")[-1], 16)
lst = open(os.path.join(BUILD, "sched3.lst")).read()
S3_SW = int(re.search(r"^([0-9A-F]{4}) \S+\s+\(.*?\):\d+\s+s3_sw\s", lst, re.M).group(1), 16)

fails = []


def check(name, ok, detail=""):
    print("  %-58s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


class Bus:
    def __init__(self, kind):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.m[MMUKIND] = kind
        self.m[0xFFF6], self.m[0xFFF7] = SV_FIRQ >> 8, SV_FIRQ & 0xFF
        self.m[SV_FIRQ] = 0x7E                      # JMP to the Kernal's rti
        self.m[SV_FIRQ + 1], self.m[SV_FIRQ + 2] = 0x01, 0x20
        self.m[0x0120] = 0x3B
        self.m[WIN_TR] = 0x39
        self.init0, self.fen_src, self.pending = 0x4C, 0, 0
        self.m[0x8ECC] = 0x80           # (2026-12-27) gimeNat: a GIME screen on, its mode kept
        self.tmr, self.count, self.lines_left = 0, 0, 0
        self.tins = False
        self.dac = []
        self.timer_writes = 0
        self.fired = 0
        self.preempt_pcs = []
        self.cpu = CPU(self)

    def read(self, a):
        if a == 0xFF93:
            v, self.pending = self.pending, 0
            self.cpu.firq_line = False
            return v
        if WIN_TR == a:
            return self.m[a] | 0xC0                 # (the top bits float)
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if a == 0xFF90:
            self.init0 = v
        elif a == 0xFF91:
            self.tins = bool(v & 0x20)
        elif a == 0xFF20:
            self.dac.append(self.cpu.cycles)
        elif a == 0xFF93:
            self.fen_src = v
        elif a == 0xFF95:
            self.tmr = (self.tmr & 0xF00) | v
            self.timer_writes += 1
        elif a == 0xFF94:
            self.tmr = (self.tmr & 0xFF) | ((v & 0xF) << 8)
            self.count = self.period()              # the MSB's write starts it
            self.timer_writes += 1
        self.m[a] = v

    def period(self):
        return (self.tmr + 1) / 2 if self.tins else self.tmr * CYC_LINE

    def w16(self, a):
        return (self.m[a] << 8) | self.m[a + 1]

    def tick(self, cycles):
        if self.tmr == 0:
            return
        self.count -= cycles
        if self.count <= 0:
            self.count += self.period()
            if self.fen_src & 0x20:
                self.pending = 0x20
                self.fired += 1
        self.cpu.firq_line = bool(self.pending and self.init0 & 0x10)

    def call(self, pc, a=0, b=0, x=0, y=0, steps=400000, cc=0x50):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.a, c.b, c.x, c.y, c.pc = a, b, x, y, pc
        c.cc = cc                               # (interrupts masked, as TIGER runs)
        for _ in range(steps):
            if c.pc == DONE:
                return c
            if c.pc == MOD_BASE + S3_SW:
                self.preempt_pcs.append(self.w16(c.s + 10))
            before = c.cycles
            c.step()
            self.tick(c.cycles - before)
        raise RuntimeError("did not return from $%04X" % pc)

    def pass_(self, cc=0x50):
        return self.call(self.w16(syms["sc_lpv"]), cc=cc)


def asm(bus, at, code):
    bus.m[at:at + len(code)] = bytes(code)


def load(bus):
    mod = open(os.path.join(BUILD, "sched3.mod"), "rb").read()
    bus.m[MOD_BASE:MOD_BASE + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    bus.call(MOD_BASE + ((mod[exp] << 8) | mod[exp + 1]))


def coco3():
    print(" a Color Computer 3 (the GIME's timer):")
    bus = Bus(2)
    load(bus)
    S = syms["Sched"]
    hi, lo = S >> 8, S & 0xFF
    c = bus.call(S, a=6)
    check("Caps: preemptive, a window a task, a 63-line slice",
          not (c.cc & 1) and c.a == 3 and c.b == 63, (c.a, c.b))
    # the tasks' module: $3000-$30FF, a header at its start
    asm(bus, 0x3000, [0x87, 0xCD, 0x01, 0x00])
    # A ($3010): X+1 -> $3104 and r0; window $3A; never gives the processor back
    asm(bus, 0x3010, [0x86, 0x3A, 0xB7, 0xFF, 0xA1,            # lda #$3A; sta $FFA1
                      0x30, 0x01, 0xBF, 0x31, 0x04,            # leax 1,x; stx $3104
                      0x9F, 0x00, 0x20, 0xF7])                 # stx <r0; bra
    # B ($3030): inc $3102; Yield; again
    asm(bus, 0x3030, [0x7C, 0x31, 0x02, 0x86, 0x01, 0xBD, hi, lo, 0x20, 0xF6])
    # C ($3050): jsr $4000 (outside the module: some 40 lines there, so slices
    # end inside it); inc $3106; again
    asm(bus, 0x3050, [0xBD, 0x40, 0x00, 0x7C, 0x31, 0x06, 0x20, 0xF8])
    asm(bus, 0x4000, [0x8E, 0x02, 0x58, 0x30, 0x1F, 0x26, 0xFC, 0x39])  # ldx #600; leax -1,x; bne; rts
    # D ($3070, spawned +$80): 4000 turns of a loop, then $3108 := 1, Exit
    asm(bus, 0x3070, [0x8E, 0x0F, 0xA0, 0x30, 0x1F, 0x26, 0xFC,
                      0x86, 0x01, 0xB7, 0x31, 0x08, 0x86, 0x02, 0xBD, hi, lo])
    asm(bus, 0x30C0, b"A\0B\0C\0D\0")
    for n, (e, nm, lvl) in enumerate([(0x3010, 0x30C0, 2), (0x3030, 0x30C2, 1),
                                      (0x3050, 0x30C4, 2), (0x3070, 0x30C6, 0x82)]):
        c = bus.call(S, a=0, b=lvl, x=e, y=nm)
        check("Spawn %s: task %d" % ("ABCD"[n], n), not (c.cc & 1) and c.b == n, (c.cc, c.b))
    c = bus.call(S, a=4)
    tab, size = c.x, c.a
    check("List: 6 entries of 55", c.b == 6 and size == 55, (c.b, size))
    check("A, B, C preemptible, D not (its level without the flag)",
          [bus.m[tab + i * size + 14] for i in range(4)] == [1, 1, 1, 0]
          and bus.m[tab + 3 * size + 1] == 2)
    check("A's module found: $3000-$3100",
          bus.w16(tab + 10) == 0x3000 and bus.w16(tab + 12) == 0x3100)
    bus.m[0:32] = bytes(range(32))
    bus.m[TICKS], bus.m[TICKS + 1] = 0, 100
    vec = bus.w16(SV_FIRQ + 1)
    bus.pass_()
    a1 = bus.w16(0x3104)
    check("pass 1 returned: A stopped by the timer", a1 > 0 and bus.fired > 0, (a1, bus.fired))
    check("pass 1: B, C and D ran too",
          bus.m[0x3102] == 1 and bus.m[0x3106] >= 1 and bus.m[0x3108] == 1,
          (bus.m[0x3102], bus.m[0x3106], bus.m[0x3108]))
    check("D (never preempted) ran its 4000 turns in one go and ended",
          bus.m[tab + 3 * size] == 0)
    check("C's slice ended inside $4000: looked at again, not stopped there",
          bus.fired > len(bus.preempt_pcs), (bus.fired, len(bus.preempt_pcs)))
    check("stopped only in a task's own code ($3000-$30FF)",
          bus.preempt_pcs and all(0x3000 <= p < 0x3100 for p in bus.preempt_pcs),
          ["%04X" % p for p in bus.preempt_pcs])
    check("the program's r0-r15 kept", bytes(bus.m[0:32]) == bytes(range(32)), bytes(bus.m[0:4]).hex())
    check("the main loop's window back ($39), A's kept ($3A)",
          bus.m[WIN_TR] == 0x39 and bus.m[tab + 16] == 0x3A, (bus.m[WIN_TR], bus.m[tab + 16]))
    check("after the pass: the vector, INIT0 and the timer as they were",
          bus.w16(SV_FIRQ + 1) == vec and bus.init0 == 0x4C and bus.tmr == 0
          and not bus.fen_src, (hex(bus.w16(SV_FIRQ + 1)), hex(bus.init0), bus.tmr))
    check("A's r0 is its own (its X)", bus.w16(tab + 17) == a1, (bus.w16(tab + 17), a1))
    bus.pass_()
    a2 = bus.w16(0x3104)
    check("pass 2: A went on where it was (X not started again)", a2 > a1, (a1, a2))
    check("pass 2: B again", bus.m[0x3102] == 2)
    check("A counted as preempted", bus.m[tab + 15] >= 2, bus.m[tab + 15])
    c = bus.call(S, a=5, b=0)
    bus.pass_()
    check("Kill A: it runs no more", bus.w16(0x3104) == a2 and bus.m[tab] == 0)
    c = bus.call(S, a=1)
    check("Yield from the program: returns", not (c.cc & 1))
    c = bus.call(S, a=9)
    check("an unknown function: carry set", c.cc & 1)
    # a task whose entry is in no module: cooperative only
    asm(bus, 0x5000, [0x7C, 0x31, 0x0A, 0x39])
    c = bus.call(S, a=0, b=2, x=0x5000, y=0x30C0)
    check("an entry in no module: cooperative only",
          bus.m[tab + c.b * size + 14] == 0, bus.m[tab + c.b * size + 14])


def trap():
    print(" a Color Computer 3, a task in a jump-table call (the return trap):")
    bus = Bus(2)
    load(bus)
    S = syms["Sched"]
    JT = 0x9897                                 # (GetRandom's entry: a JMP to a
    asm(bus, JT, [0x7E, 0x40, 0x00])            #   slow routine at $4000 here)
    asm(bus, 0x4000, [0x34, 0x10, 0x8E, 0x02, 0x58, 0x30, 0x1F, 0x26, 0xFC,
                      0x35, 0x10, 0x39])        # pshs x; ldx #600; loop; puls x; rts
    asm(bus, 0x3000, [0x87, 0xCD, 0x01, 0x00])
    # E ($3010): ldx #$3010 (a word in the module on its stack, not a return);
    # pshs x; jsr JT; puls x; stx $3104; inc $3102; bra
    asm(bus, 0x3010, [0x8E, 0x30, 0x10, 0x34, 0x10, 0xBD, JT >> 8, JT & 0xFF,
                      0x35, 0x10, 0xBF, 0x31, 0x04, 0x7C, 0x31, 0x02, 0x20, 0xEE])
    asm(bus, 0x30C0, b"E\0")
    bus.call(S, a=0, b=2, x=0x3010, y=0x30C0)
    tab = bus.call(S, a=4).x
    bus.pass_()
    n1 = bus.m[0x3102]
    check("the pass returned; E stopped at its call's return ($3018)",
          bus.preempt_pcs == [] and bus.m[tab + 15] >= 1, (bus.preempt_pcs, bus.m[tab + 15]))
    check("few FIRQs: no looking again every 2 lines", bus.fired <= 3, bus.fired)
    stk = bus.w16(tab + 8)
    check("its frame's PC: s3_ret's, the trap's return kept ($3018)",
          bus.w16(tab + 51) == 0 and bus.w16(stk + 10) == 0x3018, (hex(bus.w16(stk + 10)), hex(bus.w16(tab + 51))))
    bus.pass_()
    bus.pass_()
    check("it goes on: the call's return taken, its count up", bus.m[0x3102] > n1, (n1, bus.m[0x3102]))
    check("its pushed X (a module address, not a return) untouched",
          bus.w16(0x3104) == 0x3010, hex(bus.w16(0x3104)))


def h6309():
    print(" a Color Computer 3 with a 6309: each task's W its own, the main loop's kept:")
    bus = Bus(2)
    bus.cpu.h6309 = True
    load(bus)
    S = syms["Sched"]
    asm(bus, 0x3000, [0x87, 0xCD, 0x01, 0x00])
    # P ($3010): LDW #$1234; loop: STW $3104; inc $3108; bra loop
    asm(bus, 0x3010, [0x10, 0x86, 0x12, 0x34, 0x10, 0xB7, 0x31, 0x04, 0x7C, 0x31, 0x08, 0x20, 0xF7])
    # Q ($3020): LDW #$5678; loop: STW $3106; inc $3109; bra loop
    asm(bus, 0x3020, [0x10, 0x86, 0x56, 0x78, 0x10, 0xB7, 0x31, 0x06, 0x7C, 0x31, 0x09, 0x20, 0xF7])
    asm(bus, 0x30C0, b"P\0")
    bus.call(S, a=0, b=2, x=0x3010, y=0x30C0)
    bus.call(S, a=0, b=2, x=0x3020, y=0x30C0)
    good = True
    for i in range(6):
        bus.cpu.w = 0xABCD
        bus.m[0x3104:0x3108] = bytes(4)
        bus.pass_()
        good &= bus.cpu.w == 0xABCD
        if i:
            good &= bus.w16(0x3104) == 0x1234 and bus.w16(0x3106) == 0x5678
    check("six passes, both tasks stopped in their loops: W never mixed",
          good and bus.m[0x3108] > 1 and bus.m[0x3109] > 1,
          (hex(bus.cpu.w), hex(bus.w16(0x3104)), hex(bus.w16(0x3106)), bus.m[0x3108], bus.m[0x3109]))


SND_BASE, STEP_RTS = 0x6000, 0x0121


def with_sound():
    print(" a Color Computer 3 with GIME Sound playing:")
    bus = Bus(2)
    load(bus)
    bus.m[STEP_RTS] = 0x39                      # (the library's step: nothing)
    g = open(os.path.join(BUILD, "sound3.mod"), "rb").read()
    bus.m[SND_BASE:SND_BASE + len(g)] = g
    gexp = (g[9] << 8) | g[10]
    ev = [SND_BASE + ((g[gexp + 2 * i] << 8) | g[gexp + 2 * i + 1]) for i in range(3)]
    c = bus.call(ev[0], a=0, x=STEP_RTS)        # e_init
    bus.m[c.x] = 0                              # (the library not busy)
    bus.m[0x0200:0x0206] = bytes([0x0B, 0x00, 0x00, 0x00, 0x00, 0x00])
    bus.call(ev[1], x=0x0200, b=0)              # e_steps: one voice
    vec = bus.w16(SV_FIRQ + 1)
    check("GIME Sound has the timer (4986 a second) and the vector",
          bus.tins and bus.tmr == 717 and bus.init0 & 0x10 and vec != 0x0120, (bus.tmr, hex(vec)))
    S = syms["Sched"]
    hi, lo = S >> 8, S & 0xFF
    asm(bus, 0x3000, [0x87, 0xCD, 0x01, 0x00])
    asm(bus, 0x3010, [0x30, 0x01, 0xBF, 0x31, 0x04, 0x20, 0xF9])        # A: X+1 forever
    asm(bus, 0x3030, [0x7C, 0x31, 0x02, 0x86, 0x01, 0xBD, hi, lo, 0x20, 0xF6])   # B: yields
    asm(bus, 0x3050, [0x10, 0x8E, 0x00, 0x00, 0x31, 0x21, 0x10, 0xBF, 0x31, 0x0C, 0x20, 0xF8])
    asm(bus, 0x30C0, b"A\0B\0C\0")
    for e, nm in ((0x3010, 0x30C0), (0x3030, 0x30C2), (0x3050, 0x30C4)):
        bus.call(S, a=0, b=2, x=e, y=nm)
    bus.dac.clear()
    bus.fired = 0
    bus.pass_(cc=0x10)                          # (the main loop's FIRQ on: the
                                                #   Sound Library gives it so)
    check("pass 1: A stopped (by GIME Sound's count), B and C ran",
          bus.w16(0x3104) > 0 and bus.m[0x3102] == 1 and bus.preempt_pcs,
          (bus.w16(0x3104), bus.m[0x3102], len(bus.preempt_pcs)))
    check("stopped only in a task's own code",
          all(0x3000 <= p < 0x3100 for p in bus.preempt_pcs), ["%04X" % p for p in bus.preempt_pcs])
    gaps = [b - a for a, b in zip(bus.dac, bus.dac[1:])]
    check("%d samples, none late by much (the longest gap %d of 359 cycles)"
          % (len(bus.dac), max(gaps) if gaps else 0),
          len(gaps) > 20 and max(gaps) < 359 * 1.6, gaps[:8])
    check("slices of about 20 samples each (%d samples, %d stops)" % (len(bus.dac), len(bus.preempt_pcs)),
          bus.preempt_pcs and 10 <= len(bus.dac) / (len(bus.preempt_pcs) + 1) <= 40)
    check("after the pass: GIME Sound still has the timer and the vector, still playing",
          bus.w16(SV_FIRQ + 1) == vec and bus.tmr == 717 and bus.tins and bus.init0 & 0x10,
          (hex(bus.w16(SV_FIRQ + 1)), bus.tmr, bus.tins, hex(bus.init0)))
    check("  and no slice asked of it", bus.m[vec - 2] == 0 and bus.w16(vec - 4) == 0)
    a1 = bus.w16(0x3104)
    bus.pass_()
    check("pass 2: A went on where it was", bus.w16(0x3104) > a1, (a1, bus.w16(0x3104)))
    bus.call(ev[2])                             # e_stop
    bus.preempt_pcs.clear()
    bus.pass_()
    check("GIME Sound stopped: the Scheduler's own timer again, the vector back after",
          bus.preempt_pcs and bus.w16(SV_FIRQ + 1) == 0x0120 and bus.tmr == 0, len(bus.preempt_pcs))


def coco2():
    print(" a Color Computer 2 (no GIME):")
    bus = Bus(0)
    load(bus)
    S = syms["Sched"]
    c = bus.call(S, a=6)
    check("Caps: cooperative, no slice", c.a == 0 and c.b == 0, (c.a, c.b))
    asm(bus, 0x3040, [0x7C, 0x31, 0x02, 0x39])
    bus.call(S, a=0, b=2, x=0x3040, y=0x30C0)
    vec = bus.w16(SV_FIRQ + 1)
    bus.pass_()
    check("a task runs", bus.m[0x3102] == 1)
    check("the GIME left alone", bus.timer_writes == 0 and bus.init0 == 0x4C
          and bus.w16(SV_FIRQ + 1) == vec)


def main():
    coco3()
    trap()
    h6309()
    with_sound()
    coco2()
    print("test_sched3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
