#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sched3.py - the Color Computer 3's Scheduler (drivers/sched3.asm and
ctxsw.inc) over the built Kernal, with a model of the 60 Hz frame IRQ (its
handler a short one that counts the tick and spoils every register) and, for
GIME Sound, of the GIME's timer and FIRQ. Checks:
- the same calls as sched.asm's, and the program's r0-r15 kept;
- a task that never gives the processor back gives way when the frame ends
  and goes on where it was, its registers, r0-r15 and window its own;
- two such tasks take the frames in turn; one that yields costs nothing;
- never stopped inside a jump-table call: not in the Kernal, not in its own
  routine called back from it, not with bytes after the JSR half read; it
  goes when the call returns, all registers and CC as the call left them;
- a return left over on the stack doesn't stop the scheduler for good;
- the IRQ's handler runs on the main loop's stack, and SV_IRQ is as it was
  after a pass; a busy program isn't halved in speed by busy tasks;
- a task spawned with +$80 is never stopped; the 6309's W; GIME Sound
  undisturbed; End from inside a task; no MMU: cooperative, no IRQ taken."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, TICKS = 0x0400, 0xFF1D, 0x40
MOD_BASE = 0x7000
MMUKIND, WIN_TR, SV_FIRQ, SV_IRQ = 0x85F9, 0xFFA1, 0x010F, 0x010C
FC_CUR, FC_BASE, VM_PT, MOOHN, MOOHB0, WIN3 = 0x91FB, 0x91FC, 0x9028, 0x85F8, 0x85FA, 0x84A0
CYC_LINE = 114                       # a line at 1.79 MHz
FRAME = 262 * CYC_LINE
HANDLER = 0x0130
TR = dict(STATE=0, LEVEL=1, CPU=4, SP=8, REGS=10, WIN=42, FLG=43, NPRE=44, TOP=45, LO=47, HI=49, RET=51)

syms = {}
for line in open(os.path.join(BUILD, "scsyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)
for line in open(os.path.join(BUILD, "tigerjt.inc")):
    if line.startswith("Sched "):
        syms["Sched"] = int(line.split("$")[-1], 16)
lst = open(os.path.join(BUILD, "sched3.lst")).read()


def lsym(name):
    return MOD_BASE + int(re.search(r"^([0-9A-F]{4}) .*\):\d+\s+%s\s" % name, lst, re.M).group(1), 16)


SC_SW = lsym("sc_sw")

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
        # the frame's handler: lda $FF02; ldd <$40; addd #1; std <$40; every register spoilt; rti
        code = [0xB6, 0xFF, 0x02, 0xDC, 0x40, 0xC3, 0, 1, 0xDD, 0x40, 0x8E, 0xAA, 0xAA, 0x33, 0x84, 0x31, 0x84, 0x3B]
        self.m[HANDLER:HANDLER + len(code)] = bytes(code)
        self.m[0xFFF8], self.m[0xFFF9] = SV_IRQ >> 8, SV_IRQ & 0xFF
        self.m[SV_IRQ:SV_IRQ + 3] = bytes([0x7E, HANDLER >> 8, HANDLER & 0xFF])
        self.frame, self.irqs, self.irq_s = FRAME, 0, []
        self.m[WIN_TR] = self.m[WIN3] = 0x39
        self.m[FC_CUR] = 0xFF               # (no piece of 24-bit code runs)
        self.blocks = {}                    # (2026-12-28) blocks the window shows
        self.init0, self.fen_src, self.pending = 0x4C, 0, 0
        self.m[0x8ECC] = 0x80           # (2026-12-27) gimeNat: a GIME screen on, its mode kept
        self.tmr, self.count, self.lines_left = 0, 0, 0
        self.tins = False
        self.dac = []
        self.timer_writes = 0
        self.fired = 0
        self.outs = []
        self.cpu = CPU(self)

    def read(self, a):
        if a == 0xFF02:
            self.cpu.irq_line = False
        if a == 0xFF93:
            v, self.pending = self.pending, 0
            self.cpu.firq_line = False
            return v
        if WIN_TR == a:
            return self.m[a] | 0xC0                 # (the top bits float)
        if 0x2000 <= a < 0x4000 and self.m[WIN_TR] & 0x3F in self.blocks:
            return self.blocks[self.m[WIN_TR] & 0x3F][a - 0x2000]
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
        self.frame -= cycles
        if self.frame <= 0:
            self.frame += FRAME
            self.cpu.irq_line = True
        if self.tmr == 0:
            return
        self.count -= cycles
        if self.count <= 0:
            self.count += self.period()
            if self.fen_src & 0x20:
                self.pending = 0x20
                self.fired += 1
        self.cpu.firq_line = bool(self.pending and self.init0 & 0x10)

    def call(self, pc, a=0, b=0, x=0, y=0, steps=4000000, cc=0x40):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.a, c.b, c.x, c.y, c.pc = a, b, x, y, pc
        c.cc = cc                               # (IRQs on, FIRQ held, as TIGER runs)
        for _ in range(steps):
            if c.pc == DONE:
                return c
            if c.pc == SC_SW:
                self.outs.append(self.w16(c.s + 10))
            if c.pc == HANDLER:
                self.irqs += 1
                self.irq_s.append(c.s)
            before = c.cycles
            c.step()
            self.tick(c.cycles - before)
        raise RuntimeError("did not return from $%04X" % pc)

    def pass_(self, cc=0x40):
        return self.call(self.w16(syms["sc_lpv"]), cc=cc)


def asm(bus, at, code):
    bus.m[at:at + len(code)] = bytes(code)


def load(bus):
    mod = open(os.path.join(BUILD, "sched3.mod"), "rb").read()
    bus.m[MOD_BASE:MOD_BASE + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    bus.call(MOD_BASE + ((mod[exp] << 8) | mod[exp + 1]))


HDR = [0x87, 0xCD, 0x01, 0x00]          # a module's: $3000-$30FF


def bra(at, to):
    return [0x20, (to - at - 2) & 0xFF]


def fresh(kind=2):
    bus = Bus(kind)
    load(bus)
    asm(bus, 0x3000, HDR)
    asm(bus, 0x30C0, b"A\0")
    return bus, syms["Sched"]


def spawn(bus, at, lvl=2):
    c = bus.call(syms["Sched"], a=0, b=lvl, x=at, y=0x30C0)
    return c.b


def table(bus):
    c = bus.call(syms["Sched"], a=4)
    return c.x, c.a, c.b


def basics():
    print(" a Color Computer 3 (the frame's IRQ):")
    bus, S = fresh()
    hi, lo = S >> 8, S & 0xFF
    c = bus.call(S, a=6)
    check("Caps: preemptive, a window a task, a slice of a frame",
          not (c.cc & 1) and c.a == 3 and c.b == 1, (c.a, c.b))
    # A: X+1 -> $3104 and r0; window $3A; never gives the processor back
    asm(bus, 0x3010, [0x86, 0x3A, 0xB7, 0xFF, 0xA1, 0x30, 0x01, 0xBF, 0x31, 0x04, 0x9F, 0x00, 0x20, 0xF7])
    # B: inc $3102; Yield; again
    asm(bus, 0x3030, [0x7C, 0x31, 0x02, 0x86, 0x01, 0xBD, hi, lo, 0x20, 0xF6])
    # C: Y+1 -> $3106, never gives it back
    asm(bus, 0x3050, [0x31, 0x21, 0x10, 0xBF, 0x31, 0x06, 0x20, 0xF8])
    # D (+$80): some 2 frames of a loop, then $3108 := 1, Exit
    asm(bus, 0x3070, [0x8E, 0x1F, 0xA0, 0x30, 0x1F, 0x26, 0xFC, 0x86, 0x01, 0xB7, 0x31, 0x08, 0x86, 0x02, 0xBD, hi, lo])
    for n, (e, lvl) in enumerate([(0x3010, 2), (0x3030, 1), (0x3050, 2), (0x3070, 0x82)]):
        check("Spawn %s: task %d" % ("ABCD"[n], n), spawn(bus, e, lvl) == n)
    tab, size, n = table(bus)
    f = lambda t, k: bus.m[tab + t * size + TR[k]]
    w = lambda t, k: bus.w16(tab + t * size + TR[k])
    check("List: 6 entries of 62", n == 6 and size == 62, (n, size))
    check("A, B, C preemptible, D not (its level without the flag)",
          [f(i, "FLG") for i in range(4)] == [1, 1, 1, 0] and f(3, "LEVEL") == 2)
    check("A's module found: $3000-$3100", w(0, "LO") == 0x3000 and w(0, "HI") == 0x3100)
    bus.m[0:32] = bytes(range(32))
    vec = bus.w16(SV_IRQ + 1)
    c = bus.call(bus.w16(syms["sc_lpv"]), a=1, b=2, x=0x1234, y=0x5678)
    a1 = bus.w16(0x3104)
    check("pass 1: A alone, stopped when the frame ended", a1 > 0 and bus.irqs == 1 and bus.m[0x3102] == 0,
          (a1, bus.irqs, bus.m[0x3102]))
    check("  in its own code", len(bus.outs) == 1 and 0x3010 <= bus.outs[0] < 0x3020, [hex(p) for p in bus.outs])
    check("  the handler ran on the main loop's stack", all(0x0300 < p < STACK_TOP for p in bus.irq_s), bus.irq_s)
    check("  the program's r0-r15 and window back, A's own kept",
          bytes(bus.m[0:32]) == bytes(range(32)) and bus.m[WIN_TR] == 0x39 and f(0, "WIN") == 0x3A
          and abs(w(0, "REGS") - a1) <= 1, (bus.m[WIN_TR], f(0, "WIN"), w(0, "REGS"), a1))
    check("  SV_IRQ as it was", bus.w16(SV_IRQ + 1) == vec)
    bus.pass_()
    check("pass 2: from the next: B yields, C has the rest of the frame",
          bus.m[0x3102] == 1 and bus.w16(0x3106) > 0 and bus.w16(0x3104) == a1)
    bus.pass_()
    check("pass 3: D (never preempted) ran on over the frames and ended, then A or B",
          bus.m[0x3108] == 1 and f(3, "STATE") == 0)
    for _ in range(6):
        bus.pass_()
    check("A went on where it was; A and C turn about",
          bus.w16(0x3104) > a1 and 0.5 < bus.w16(0x3104) / bus.w16(0x3106) / 0.8 < 2,
          (bus.w16(0x3104), bus.w16(0x3106)))
    check("counted as preempted", f(0, "NPRE") >= 3 and f(2, "NPRE") >= 3)
    check("their CPU ticks counted", w(0, "CPU") >= 3 and w(1, "CPU") <= 1, (w(0, "CPU"), w(1, "CPU")))
    a2 = bus.w16(0x3104)
    bus.call(S, a=5, b=0)
    bus.pass_()
    bus.pass_()
    check("Kill A: it runs no more", bus.w16(0x3104) == a2 and f(0, "STATE") == 0)
    c = bus.call(S, a=1)
    check("Yield from the program: returns", not (c.cc & 1))
    c = bus.call(S, a=9)
    check("an unknown function: carry set", c.cc & 1)
    asm(bus, 0x5000, [0x7C, 0x31, 0x0A, 0x39])
    n = spawn(bus, 0x5000)
    check("an entry in no module: cooperative only", f(n, "FLG") == 0)


def hold():
    print(" a busy program and a task that never stops:")
    bus, S = fresh()
    asm(bus, 0x3010, [0x30, 0x01, 0xBF, 0x31, 0x04, 0x20, 0xF9])
    # the program: 1.5 frames of work before each pass
    asm(bus, 0x5000, [0x8E, 0x16, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    spawn(bus, 0x3010)

    def turns(n):
        t = bus.cpu.cycles
        for _ in range(n):
            bus.call(0x5000)
            bus.pass_()
        return bus.cpu.cycles - t

    busy = turns(40)
    ran = bus.w16(0x3104)
    bus.call(S, a=5, b=0)
    alone = turns(40)
    check("the program at %d%% of its speed, and the task still runs" % (100 * alone // busy),
          alone / busy > 0.7 and ran > 0, (busy, alone, ran))


def calls():
    S = syms["Sched"]
    JT, UIC, IRECT = 0x9897, 0x9AB5, 0x98AF
    print(" inside jump-table calls:")
    bus, _ = fresh()
    # a Kernal routine of 1.3 frames that returns A = $77, C and V set
    asm(bus, JT, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0x34, 0x10, 0x8E, 0x13, 0x80, 0x30, 0x1F, 0x26, 0xFC, 0x35, 0x10, 0x86, 0x77, 0x1A, 0x03, 0x39])
    # E: ldx #$3010; pshs x; jsr JT; tfr cc,b; std $3106; puls x; stx $3104; inc $3102; bra
    asm(bus, 0x3010, [0x8E, 0x30, 0x10, 0x34, 0x10, 0xBD, JT >> 8, JT & 0xFF, 0x1F, 0xA9, 0xFD, 0x31, 0x06,
                      0x35, 0x10, 0xBF, 0x31, 0x04, 0x7C, 0x31, 0x02, 0x20, 0xE9])
    spawn(bus, 0x3010)
    bus.pass_()
    check("stopped at the call's return, not inside it", bus.outs == [0x3018], [hex(p) for p in bus.outs])
    for _ in range(8):
        bus.pass_()
    check("it goes on: A and CC as the call left them, its stack untouched",
          bus.m[0x3102] >= 3 and bus.m[0x3106] == 0x77 and bus.m[0x3107] & 3 == 3 and bus.w16(0x3104) == 0x3010,
          (bus.m[0x3102], hex(bus.w16(0x3106)), hex(bus.w16(0x3104))))

    # (2026-12-29) the calls with a byte after the JSR: the return is past it
    ent = {}
    for l in open(os.path.join(BUILD, "tigerjt.inc")):
        m = re.match(r"(\w+)\s+jmp\s.*; \$([0-9A-F]{4})", l)
        if m:
            ent[m[1]] = int(m[2], 16)
    for name in ("UICall", "IOCall", "MACall", "TTYCall"):
        e = ent[name]
        bus, _ = fresh()
        asm(bus, e, [0x7E, 0x40, 0x00])
        # as the Kernal's: ldx ,s++; leax 1,x; pshs x; 1.3 frames; rts
        asm(bus, 0x4000, [0xAE, 0xE1, 0x30, 0x01, 0x34, 0x10, 0x8E, 0x13, 0x80, 0x30, 0x1F, 0x26, 0xFC, 0x39])
        asm(bus, 0x3010, [0xBD, e >> 8, e & 0xFF, 0x03, 0x7C, 0x31, 0x02, 0x20, 0xF7])
        spawn(bus, 0x3010)
        for _ in range(6):
            bus.pass_()
        check("%s: stopped at its return, past its byte" % name, set(bus.outs) == {0x3014} and bus.m[0x3102] >= 2,
              ([hex(p) for p in bus.outs], bus.m[0x3102]))
    check("the table's end is the one the Scheduler knows", max(ent.values()) == 0x9B00, hex(max(ent.values())))

    bus, _ = fresh()
    # a call that calls the task's own routine back ($3040, 1.5 frames in the task's code)
    asm(bus, JT, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0x7C, 0x31, 0x0E, 0xBD, 0x30, 0x40, 0x7A, 0x31, 0x0E, 0x39])     # inc $310E; jsr $3040; dec; rts
    asm(bus, 0x3010, [0xBD, JT >> 8, JT & 0xFF, 0x7C, 0x31, 0x02, 0x20, 0xF8])
    asm(bus, 0x3040, [0x8E, 0x16, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    spawn(bus, 0x3010)
    inside = []
    for _ in range(10):
        bus.pass_()
        inside.append(bus.m[0x310E])
    check("in its own routine called back from the Kernal: never stopped there",
          inside == [0] * 10 and set(bus.outs) == {0x3013} and bus.m[0x3102] >= 5,
          (inside, [hex(p) for p in set(bus.outs)], bus.m[0x3102]))

    bus, _ = fresh()
    # UICall's way: the return moved past the byte, then 1.3 frames of work
    asm(bus, UIC, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0xEE, 0xE4, 0xE6, 0xC0, 0xEF, 0xE4, 0xF7, 0x31, 0x0C,             # ldu ,s; ldb ,u+; stu ,s; stb
                      0x8E, 0x13, 0x80, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    asm(bus, 0x3010, [0xBD, UIC >> 8, UIC & 0xFF, 0x2A, 0x7C, 0x31, 0x02, 0x20, 0xF7])
    spawn(bus, 0x3010)
    for _ in range(6):
        bus.pass_()
    check("UICall: its byte read, stopped at the return past it",
          set(bus.outs) == {0x3014} and bus.m[0x310C] == 0x2A and bus.m[0x3102] >= 4,
          ([hex(p) for p in set(bus.outs)], bus.m[0x3102]))
    # the same, stopped before it has read its byte: left alone
    asm(bus, 0x4000, [0x8E, 0x08, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0xEE, 0xE4, 0xE6, 0xC0, 0xEF, 0xE4, 0xF7, 0x31, 0x0C,
                      0x8E, 0x08, 0x40, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    bus.m[0x310C] = 0
    n0 = bus.m[0x3102]
    for _ in range(6):
        bus.pass_()
    check("  before it has: its return left alone, the byte right", bus.m[0x310C] == 0x2A and bus.m[0x3102] > n0
          and all(0x3010 <= p <= 0x3019 for p in bus.outs), (hex(bus.m[0x310C]), bus.m[0x3102] - n0))

    bus, _ = fresh()
    asm(bus, IRECT, [0x7E, 0x40, 0x00])
    # i_Rectangle's way: 0.6 frame of work, then the return moved past 6 bytes
    asm(bus, 0x4000, [0x8E, 0x08, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0xEE, 0xE4, 0x33, 0x46, 0xEF, 0xE4, 0x39])
    asm(bus, 0x3010, [0xBD, IRECT >> 8, IRECT & 0xFF, 1, 2, 3, 4, 5, 6, 0x7C, 0x31, 0x02]
        + [0x8E, 0x04, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0x20, 0xEB])
    spawn(bus, 0x3010)
    for _ in range(12):
        bus.pass_()
    check("an i_ call: never trapped, stopped in its own code only",
          bus.m[0x3102] >= 5 and all(0x3010 <= p < 0x3030 for p in bus.outs), ([hex(p) for p in bus.outs], bus.m[0x3102]))

    bus, _ = fresh()
    # a return left over: jsr JT once (quick), its return still in a local
    # (leas -4,s over it); then a loop in its own code for good
    asm(bus, JT, [0x39])
    asm(bus, 0x3010, [0xBD, JT >> 8, JT & 0xFF, 0x32, 0x7E, 0x30, 0x01, 0xBF, 0x31, 0x04, 0x20, 0xF9])
    spawn(bus, 0x3010)
    bus.pass_()
    bus.pass_()
    check("an old return left in a local: the task gives way all the same", len(bus.outs) == 2)


def pieces():
    """tasks whose code is in 24-bit memory: 8K banks seen in the window"""
    S = syms["Sched"]
    JT, UIC = 0x9897, 0x9AB5
    print(" code in 24-bit memory (a piece in the window, fc_cur):")

    def win(blk):                                           # lda #blk; sta win3; sta WIN_TR
        return [0x86, blk, 0xB7, WIN3 >> 8, WIN3 & 0xFF, 0xB7, 0xFF, 0xA1]

    def cur(pg):                                            # ldb #pg; stb fc_cur
        return [0xC6, pg, 0xF7, FC_CUR >> 8, FC_CUR & 0xFF]

    def setup():
        bus = Bus(2)
        load(bus)
        bus.m[MOOHN], bus.m[MOOHB0] = 40, 0x10
        for pg, blk in ((5, 0x15), (6, 0x16), (7, 0x17)):   # the program's, the tasks'
            bus.blocks[blk] = bytearray([0x3F] * 8192)
            bus.m[VM_PT + 2 * pg], bus.m[VM_PT + 2 * pg + 1] = 0xA0, blk - 0x10
        bus.blocks[0x1A] = bytearray([0x3F] * 8192)         # a library's
        asm(bus, 0x5000, HDR)
        asm(bus, 0x50C0, b"A\0")
        # the resident part: a far call into page 6 (or 7) at $2010, as "Far Calls" leaves things
        for at, pg in ((0x5010, 6), (0x5040, 7)):
            asm(bus, at, win(0x10 + pg) + cur(pg) + [0x8E, 0x20, 0x00, 0xBF, FC_BASE >> 8, FC_BASE & 0xFF,
                                                     0xBD, 0x20, 0x10, 0x20, 0xFE])
        # the program: its own piece runs (page 5) while the main loop does
        bus.m[WIN3] = bus.m[WIN_TR] = 0x15
        bus.m[FC_CUR], bus.m[FC_BASE], bus.m[FC_BASE + 1] = 5, 0x20, 0
        return bus

    def spawn5(bus, at):
        return bus.call(S, a=0, b=2, x=at, y=0x50C0).b

    def main_ok(bus):
        return (bus.m[FC_CUR], bus.w16(FC_BASE), bus.m[WIN3], bus.m[WIN_TR] & 0x3F) == (5, 0x2000, 0x15, 0x15)

    def put(bus, blk, at, code):
        bus.blocks[blk][at - 0x2000:at - 0x2000 + len(code)] = bytes(code)

    bus = setup()
    put(bus, 0x16, 0x2010, [0x30, 0x01, 0xBF, 0x51, 0x04, 0x20, 0xF9])      # leax 1,x; stx $5104; bra
    put(bus, 0x17, 0x2010, [0x30, 0x01, 0xBF, 0x51, 0x06, 0x20, 0xF9])
    a, b = spawn5(bus, 0x5010), spawn5(bus, 0x5040)
    good = True
    for _ in range(8):
        bus.pass_()
        good &= main_ok(bus)
    n1, n2 = bus.w16(0x5104), bus.w16(0x5106)
    tab, size, _ = table(bus)
    check("two that never yield, a piece each: stopped in the window, turn about",
          len(bus.outs) == 8 and all(0x2010 <= p < 0x2017 for p in bus.outs) and n2 and 0.5 < n1 / n2 < 2,
          ([hex(p) for p in bus.outs], n1, n2))
    check("the program's own piece and window back after each", good)
    check("each task's piece kept", [bus.m[tab + t * size + 59] for t in (a, b)] == [6, 7])

    # a Kernal call from the piece: stopped at its return into the piece
    bus = setup()
    asm(bus, JT, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0x8E, 0x13, 0x80, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    put(bus, 0x16, 0x2010, [0xBD, JT >> 8, JT & 0xFF, 0x7C, 0x51, 0x02, 0x20, 0xF8])
    spawn5(bus, 0x5010)
    for _ in range(8):
        bus.pass_()
    check("a Kernal call from a piece: stopped as it returns", set(bus.outs) == {0x2013} and bus.m[0x5102] >= 5,
          ([hex(p) for p in bus.outs], bus.m[0x5102]))

    # a library's call, its own block in the window while it works
    bus = setup()
    asm(bus, UIC, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0xEE, 0xE4, 0xE6, 0xC0, 0xEF, 0xE4] + win(0x1A) + [0xBD, 0x20, 0x10] + win(0x16) + [0x39])
    put(bus, 0x1A, 0x2010, [0x7C, 0x51, 0x0E, 0x8E, 0x13, 0x80, 0x30, 0x1F, 0x26, 0xFC, 0x7A, 0x51, 0x0E, 0x39])
    put(bus, 0x16, 0x2010, [0xBD, UIC >> 8, UIC & 0xFF, 0x2A, 0x7C, 0x51, 0x02, 0x20, 0xF7])
    spawn5(bus, 0x5010)
    inside = 0
    for _ in range(8):
        bus.pass_()
        inside |= bus.m[0x510E]
    check("a library in the window meanwhile: never stopped in it", not inside and set(bus.outs) == {0x2014}
          and bus.m[0x5102] >= 5 and main_ok(bus), ([hex(p) for p in bus.outs], bus.m[0x5102], inside))

    # the Kernal calls the program back, and that far calls another piece (page 7), which works there;
    # between the calls the first piece works a while on its own, and there it may be stopped
    bus = setup()
    asm(bus, JT, [0x7E, 0x40, 0x00])
    asm(bus, 0x4000, [0x7C, 0x51, 0x0E, 0xBD, 0x50, 0x70, 0x7A, 0x51, 0x0E, 0x39])
    asm(bus, 0x5070, win(0x17) + cur(7) + [0xBD, 0x20, 0x20] + win(0x16) + cur(6) + [0x39])
    put(bus, 0x17, 0x2020, [0x8E, 0x16, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0x39])
    put(bus, 0x16, 0x2010, [0xBD, JT >> 8, JT & 0xFF, 0x7C, 0x51, 0x02, 0x8E, 0x0D, 0x00, 0x30, 0x1F, 0x26, 0xFC, 0x20, 0xF1])
    spawn5(bus, 0x5010)
    inside = 0
    for _ in range(12):
        bus.pass_()
        inside |= bus.m[0x510E]
    check("called back into another piece: never stopped inside the Kernal's call",
          not inside and bus.m[0x5102] >= 6 and len(bus.outs) == 12 and main_ok(bus),
          ([hex(p) for p in bus.outs], bus.m[0x5102], inside))


def ending():
    print(" a program that ends inside a task (End, the Kernal's stack put back):")
    bus, S = fresh()
    vec = bus.w16(SV_IRQ + 1)
    # T: lds #$0380; lda #7; jsr Sched (End); jmp DONE
    asm(bus, 0x3010, [0x10, 0xCE, 0x03, 0x80, 0x86, 0x07, 0xBD, S >> 8, S & 0xFF, 0x7E, DONE >> 8, DONE & 0xFF])
    spawn(bus, 0x3010)
    bus.pass_()
    check("the IRQ and the window as they were", bus.w16(SV_IRQ + 1) == vec and bus.m[WIN_TR] == 0x39)
    # and with the IRQ coming while the Kernal's stack is back but End not yet called
    bus, S = fresh()
    asm(bus, 0x3010, [0x10, 0xCE, 0x03, 0x80, 0x8E, 0x20, 0x00, 0x30, 0x1F, 0x26, 0xFC,
                      0x86, 0x07, 0xBD, S >> 8, S & 0xFF, 0x7E, DONE >> 8, DONE & 0xFF])
    spawn(bus, 0x3010)
    bus.pass_()
    check("IRQs in between go straight to the handler",
          bus.irqs >= 2 and bus.outs == [] and all(s < 0x0380 for s in bus.irq_s) and bus.w16(SV_IRQ + 1) == vec)


def h6309():
    print(" a 6309: each task's W its own, the main loop's kept:")
    bus = Bus(2)
    bus.cpu.h6309 = True
    load(bus)
    asm(bus, 0x3000, HDR)
    asm(bus, 0x3010, [0x10, 0x86, 0x12, 0x34, 0x10, 0xB7, 0x31, 0x04, 0x7C, 0x31, 0x08, 0x20, 0xF7])
    asm(bus, 0x3020, [0x10, 0x86, 0x56, 0x78, 0x10, 0xB7, 0x31, 0x06, 0x7C, 0x31, 0x09, 0x20, 0xF7])
    spawn(bus, 0x3010)
    spawn(bus, 0x3020)
    good = True
    for i in range(8):
        bus.cpu.w = 0xABCD
        bus.pass_()
        good &= bus.cpu.w == 0xABCD
        if i > 1:
            good &= bus.w16(0x3104) == 0x1234 and bus.w16(0x3106) == 0x5678
    check("eight passes, both stopped in their loops: W never mixed", good and len(bus.outs) == 8,
          (hex(bus.cpu.w), hex(bus.w16(0x3104)), hex(bus.w16(0x3106)), len(bus.outs)))


SND_BASE, STEP_RTS = 0x6000, 0x0121


def with_sound():
    print(" GIME Sound playing (its FIRQ, the tasks on the IRQ):")
    bus, S = fresh()
    bus.m[STEP_RTS] = 0x39                      # (the library's step: nothing)
    g = open(os.path.join(BUILD, "sound3.mod"), "rb").read()
    bus.m[SND_BASE:SND_BASE + len(g)] = g
    gexp = (g[9] << 8) | g[10]
    ev = [SND_BASE + ((g[gexp + 2 * i] << 8) | g[gexp + 2 * i + 1]) for i in range(3)]
    c = bus.call(ev[0], a=0, x=STEP_RTS)        # e_init
    bus.m[c.x] = 0                              # (the library not busy)
    bus.m[0x0200:0x0206] = bytes([0x0B, 0x00, 0x00, 0x00, 0x00, 0x00])
    bus.call(ev[1], x=0x0200, b=0)              # e_steps: one voice
    vec, tmr = bus.w16(SV_FIRQ + 1), bus.tmr
    asm(bus, 0x3010, [0x30, 0x01, 0xBF, 0x31, 0x04, 0x20, 0xF9])
    asm(bus, 0x3030, [0x31, 0x21, 0x10, 0xBF, 0x31, 0x06, 0x20, 0xF8])
    spawn(bus, 0x3010)
    spawn(bus, 0x3030)
    bus.dac.clear()
    for _ in range(4):
        bus.pass_(cc=0)
    gaps = [b - a for a, b in zip(bus.dac, bus.dac[1:])]
    check("both tasks ran, stopped by the frame", bus.w16(0x3104) > 0 and bus.w16(0x3106) > 0 and len(bus.outs) == 4)
    late = sorted(gaps)[len(gaps) // 2]
    check("%d samples, none late by much (the longest gap %d of %d cycles)" % (len(bus.dac), max(gaps), late),
          len(gaps) > 200 and max(gaps) < late * 1.6, sorted(gaps)[-5:])
    check("the timer, the vector and INIT0 still GIME Sound's",
          bus.w16(SV_FIRQ + 1) == vec and bus.tmr == tmr and bus.init0 & 0x10)


def coco2():
    print(" a Color Computer 2 (no GIME):")
    bus, S = fresh(0)
    c = bus.call(S, a=6)
    check("Caps: cooperative, no slice", c.a == 0 and c.b == 0, (c.a, c.b))
    # runs over two frames, looks at SV_IRQ, ends
    asm(bus, 0x3040, [0x8E, 0x1F, 0xA0, 0x30, 0x1F, 0x26, 0xFC, 0xBE, 0x01, 0x0D, 0xBF, 0x31, 0x04, 0x7C, 0x31, 0x02, 0x39])
    spawn(bus, 0x3040)
    vec = bus.w16(SV_IRQ + 1)
    bus.pass_()
    check("a task runs to its end, the IRQ never taken", bus.m[0x3102] == 1 and bus.w16(0x3104) == vec and bus.irqs >= 1)
    check("the GIME left alone", bus.timer_writes == 0 and bus.init0 == 0x4C)


def main():
    basics()
    hold()
    calls()
    pieces()
    ending()
    h6309()
    with_sound()
    coco2()
    print("test_sched3: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
