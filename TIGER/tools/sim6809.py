#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""sim6809.py - a small Motorola 6809 CPU emulator for headless testing.

Cycle-exact per instruction (Motorola 6809 data sheet counts, indexed
modes and taken long branches included), so timings measured here match
the real CPU at the instruction level. It exists to
run TIGER code in tests here; MAME and XRoar remain the reference.

The CPU talks to a bus object with read(addr) and write(addr, value).
"""

C, V, Z, N, I, H, F, E = 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80


class CPUError(Exception):
    pass


class CPU:
    def __init__(self, bus):
        self.bus = bus
        self.a = self.b = 0
        self.x = self.y = self.u = self.s = 0
        self.pc = 0
        self.dp = 0
        self.cc = I | F
        self.cycles = 0
        self.irq_line = False
        self.h6309 = False          # (2026-12-22) a 6309, emulation mode: COMD,
        self.w = 0                  #   W (LDW/STW, PSHSW/PULSW), TFM, and
                                    #   (2026-12-22) the 16- and 32-bit sums
                                    #   (sums6309); no native mode
        self.firq_line = False
        self.nmi_pending = False
        self.waiting = False        # CWAI / SYNC
        self.halt_check = None      # bus callback: True while HALT is asserted
        self.trace = None

    # ---- registers -------------------------------------------------
    @property
    def d(self):
        return (self.a << 8) | self.b

    @d.setter
    def d(self, v):
        v &= 0xFFFF
        self.a, self.b = v >> 8, v & 0xFF

    # ---- memory helpers ---------------------------------------------
    def rd(self, a):
        return self.bus.read(a & 0xFFFF)

    def wr(self, a, v):
        self.bus.write(a & 0xFFFF, v & 0xFF)

    def rd16(self, a):
        return (self.rd(a) << 8) | self.rd(a + 1)

    def wr16(self, a, v):
        self.wr(a, v >> 8)
        self.wr(a + 1, v)

    def fetch(self):
        v = self.rd(self.pc)
        self.pc = (self.pc + 1) & 0xFFFF
        return v

    def fetch16(self):
        v = self.rd16(self.pc)
        self.pc = (self.pc + 2) & 0xFFFF
        return v

    # ---- flags -------------------------------------------------------
    def setf(self, mask, cond):
        if cond:
            self.cc |= mask
        else:
            self.cc &= ~mask & 0xFF

    def nz8(self, r):
        self.setf(N, r & 0x80)
        self.setf(Z, (r & 0xFF) == 0)

    def nz16(self, r):
        self.setf(N, r & 0x8000)
        self.setf(Z, (r & 0xFFFF) == 0)

    # ---- stack -------------------------------------------------------
    def push8(self, sp, v):
        val = (getattr(self, sp) - 1) & 0xFFFF
        setattr(self, sp, val)
        self.wr(val, v)

    def push16(self, sp, v):
        self.push8(sp, v & 0xFF)
        self.push8(sp, v >> 8)

    def pull8(self, sp):
        a = getattr(self, sp)
        setattr(self, sp, (a + 1) & 0xFFFF)
        return self.rd(a)

    def pull16(self, sp):
        hi = self.pull8(sp)
        return (hi << 8) | self.pull8(sp)

    # ---- addressing --------------------------------------------------
    IDXREG = ('x', 'y', 'u', 's')

    def ea_direct(self):
        return (self.dp << 8) | self.fetch()

    def ea_extended(self):
        return self.fetch16()

    def ea_indexed(self):
        pb = self.fetch()
        r = self.IDXREG[(pb >> 5) & 3]
        if not pb & 0x80:
            off = pb & 0x1F
            if off & 0x10:
                off -= 0x20
            self.cycles += 1
            return (getattr(self, r) + off) & 0xFFFF
        ind = pb & 0x10
        t = pb & 0x0F
        base = getattr(self, r)
        if t == 0x0:
            ea = base
            setattr(self, r, (base + 1) & 0xFFFF)
        elif t == 0x1:
            ea = base
            setattr(self, r, (base + 2) & 0xFFFF)
        elif t == 0x2:
            base = (base - 1) & 0xFFFF
            setattr(self, r, base)
            ea = base
        elif t == 0x3:
            base = (base - 2) & 0xFFFF
            setattr(self, r, base)
            ea = base
        elif t == 0x4:
            ea = base
        elif t == 0x5:
            ea = base + _s8(self.b)
        elif t == 0x6:
            ea = base + _s8(self.a)
        elif t == 0x8:
            ea = base + _s8(self.fetch())
        elif t == 0x9:
            ea = base + _s16(self.fetch16())
        elif t == 0xB:
            ea = base + _s16(self.d)
        elif t == 0xC:
            off = _s8(self.fetch())
            ea = self.pc + off
        elif t == 0xD:
            off = _s16(self.fetch16())
            ea = self.pc + off
        elif t == 0xF and ind:
            ea = self.fetch16()
        else:
            raise CPUError("illegal indexed postbyte $%02X at $%04X"
                           % (pb, self.pc))
        ea &= 0xFFFF
        self.cycles += IDX_EXTRA[t] + (3 if ind and t != 0xF else 0)
        if ind:
            ea = self.rd16(ea)
        return ea

    def ea(self, mode):
        if mode == 1:
            return self.ea_direct()
        if mode == 2:
            return self.ea_indexed()
        return self.ea_extended()

    # ---- ALU ---------------------------------------------------------
    def add8(self, a, b, carry=0):
        r = a + b + carry
        self.setf(H, (a ^ b ^ r) & 0x10)
        self.setf(V, (a ^ r) & (b ^ r) & 0x80)
        self.setf(C, r & 0x100)
        r &= 0xFF
        self.nz8(r)
        return r

    def sub8(self, a, b, carry=0):
        r = a - b - carry
        self.setf(V, (a ^ b) & (a ^ r) & 0x80)
        self.setf(C, r & 0x100)
        r &= 0xFF
        self.nz8(r)
        return r

    def add16(self, a, b):
        r = a + b
        self.setf(V, (a ^ r) & (b ^ r) & 0x8000)
        self.setf(C, r & 0x10000)
        r &= 0xFFFF
        self.nz16(r)
        return r

    def sub16(self, a, b):
        r = a - b
        self.setf(V, (a ^ b) & (a ^ r) & 0x8000)
        self.setf(C, r & 0x10000)
        r &= 0xFFFF
        self.nz16(r)
        return r

    def logic8(self, r):
        r &= 0xFF
        self.nz8(r)
        self.cc &= ~V & 0xFF
        return r

    # read-modify-write unary ops shared by memory and A/B forms
    def unary(self, op, v):
        if op == 0x0:      # NEG
            r = self.sub8(0, v)
        elif op == 0x3:    # COM
            r = (~v) & 0xFF
            self.nz8(r)
            self.cc = (self.cc & ~V & 0xFF) | C
        elif op == 0x4:    # LSR
            self.setf(C, v & 1)
            r = v >> 1
            self.nz8(r)
        elif op == 0x6:    # ROR
            c = self.cc & C
            self.setf(C, v & 1)
            r = (v >> 1) | (0x80 if c else 0)
            self.nz8(r)
        elif op == 0x7:    # ASR
            self.setf(C, v & 1)
            r = (v >> 1) | (v & 0x80)
            self.nz8(r)
        elif op == 0x8:    # ASL/LSL
            r = (v << 1) & 0xFF
            self.setf(C, v & 0x80)
            self.setf(V, (v ^ (v << 1)) & 0x80)
            self.nz8(r)
        elif op == 0x9:    # ROL
            c = self.cc & C
            r = ((v << 1) | (1 if c else 0)) & 0xFF
            self.setf(C, v & 0x80)
            self.setf(V, (v ^ (v << 1)) & 0x80)
            self.nz8(r)
        elif op == 0xA:    # DEC
            r = (v - 1) & 0xFF
            self.setf(V, v == 0x80)
            self.nz8(r)
        elif op == 0xC:    # INC
            r = (v + 1) & 0xFF
            self.setf(V, v == 0x7F)
            self.nz8(r)
        elif op == 0xD:    # TST
            self.nz8(v)
            self.cc &= ~V & 0xFF
            return None
        elif op == 0xF:    # CLR
            r = 0
            self.cc = (self.cc & ~(N | V | C)) | Z
        else:
            raise CPUError("illegal unary op %X" % op)
        return r

    # ---- branches ----------------------------------------------------
    def cond(self, c):
        cc = self.cc
        n, z, v, cr = bool(cc & N), bool(cc & Z), bool(cc & V), bool(cc & C)
        return [True, False, not (cr or z), cr or z, not cr, cr, not z, z,
                not v, v, not n, n, n == v, n != v,
                (n == v) and not z, (n != v) or z][c]

    # ---- register numbers for EXG/TFR -------------------------------
    def getreg(self, n):
        return {0: self.d, 1: self.x, 2: self.y, 3: self.u, 4: self.s,
                5: self.pc, 8: self.a, 9: self.b, 10: self.cc,
                11: self.dp}[n]

    def setreg(self, n, v):
        if n == 0:
            self.d = v
        elif n in (1, 2, 3, 4, 5):
            setattr(self, ('x', 'y', 'u', 's', 'pc')[n - 1], v & 0xFFFF)
        elif n in (8, 9, 10, 11):
            setattr(self, ('a', 'b', 'cc', 'dp')[n - 8], v & 0xFF)
        else:
            raise CPUError("bad register %d" % n)

    # ---- interrupts --------------------------------------------------
    def push_all(self):
        for r in ('pc', 'u', 'y', 'x'):
            self.push16('s', getattr(self, r))
        self.push8('s', self.dp)
        self.push8('s', self.b)
        self.push8('s', self.a)
        self.push8('s', self.cc)

    def interrupt(self, vector, entire, mask):
        if not self.waiting:
            if entire:
                self.cc |= E
                self.push_all()
            else:
                self.cc &= ~E & 0xFF
                self.push16('s', self.pc)
                self.push8('s', self.cc)
        self.waiting = False
        self.cc |= mask
        self.pc = self.rd16(vector)
        self.cycles += 19 if entire or vector == 0xFFFC else 10

    def check_interrupts(self):
        if self.nmi_pending:
            self.nmi_pending = False
            self.interrupt(0xFFFC, True, I | F)
            return
        if self.firq_line and not self.cc & F:
            self.interrupt(0xFFF6, False, I | F)
            return
        if self.irq_line and not self.cc & I:
            self.interrupt(0xFFF8, True, I)

    # ---- one instruction ---------------------------------------------
    def step(self):
        # HALT stops the processor at an instruction boundary and it does not
        # answer IRQ or FIRQ while held; NMI stays latched for later. The CoCo
        # floppy controller drives this line to pace a sector transfer.
        if self.halt_check is not None and self.halt_check():
            self.cycles += 1
            return
        self.check_interrupts()
        if self.waiting:
            self.cycles += 1
            return
        pc0 = self.pc
        op = self.fetch()
        if self.trace:
            self.trace(pc0, op)
        if op == 0x10:
            op = self.fetch()
            self.cycles += CYC2[op]
            self.page2(op)
        elif op == 0x11:
            op = self.fetch()
            self.cycles += CYC3[op]
            self.page3(op)
        else:
            self.cycles += CYC1[op]
            self.page1(op)

    def page1(self, op):
        hi, lo = op >> 4, op & 0x0F
        # memory unary ops: $0x direct, $6x indexed, $7x extended
        if hi in (0x0, 0x6, 0x7):
            mode = {0x0: 1, 0x6: 2, 0x7: 3}[hi]
            ea = self.ea(mode)
            if lo == 0xE:                       # JMP
                self.pc = ea
                return
            r = self.unary(lo, self.rd(ea))
            if r is not None:
                self.wr(ea, r)
            return
        if hi in (0x4, 0x5):                     # A / B inherent unary
            reg = 'a' if hi == 0x4 else 'b'
            r = self.unary(lo, getattr(self, reg))
            if r is not None:
                setattr(self, reg, r)
            return
        if hi == 0x2:                            # short branches
            off = _s8(self.fetch())
            if self.cond(lo):
                self.pc = (self.pc + off) & 0xFFFF
            return
        if hi >= 0x8:
            self.alu(op)
            return
        self.misc(op)

    def misc(self, op):
        if op == 0x12:                           # NOP
            return
        if op == 0x13:                           # SYNC
            self.waiting = True
            return
        if op == 0x16:                           # LBRA
            off = _s16(self.fetch16())
            self.pc = (self.pc + off) & 0xFFFF
            return
        if op == 0x17:                           # LBSR
            off = _s16(self.fetch16())
            self.push16('s', self.pc)
            self.pc = (self.pc + off) & 0xFFFF
            return
        if op == 0x19:                           # DAA
            a = self.a
            cf = 0
            lsn, msn = a & 0x0F, a >> 4
            if (self.cc & H) or lsn > 9:
                cf |= 0x06
            if (self.cc & C) or msn > 9 or (msn > 8 and lsn > 9):
                cf |= 0x60
            r = a + cf
            self.setf(C, (self.cc & C) or r > 0xFF)
            self.a = r & 0xFF
            self.nz8(self.a)
            return
        if op == 0x1A:                           # ORCC
            self.cc |= self.fetch()
            return
        if op == 0x1C:                           # ANDCC
            self.cc &= self.fetch()
            return
        if op == 0x1D:                           # SEX
            self.a = 0xFF if self.b & 0x80 else 0
            self.nz16(self.d)
            return
        if op in (0x1E, 0x1F):                   # EXG / TFR
            pb = self.fetch()
            r1, r2 = pb >> 4, pb & 0x0F
            v1, v2 = self.getreg(r1), self.getreg(r2)
            if op == 0x1F:
                self.setreg(r2, v1)
            else:
                self.setreg(r1, v2)
                self.setreg(r2, v1)
            return
        if 0x30 <= op <= 0x33:                   # LEAX/LEAY/LEAS/LEAU
            ea = self.ea_indexed()
            reg = ('x', 'y', 's', 'u')[op - 0x30]
            setattr(self, reg, ea)
            if op <= 0x31:
                self.setf(Z, ea == 0)
            return
        if 0x34 <= op <= 0x37:                   # PSHS/PULS/PSHU/PULU
            pb = self.fetch()
            sp = 's' if op in (0x34, 0x35) else 'u'
            other = 'u' if sp == 's' else 's'
            if op in (0x34, 0x36):
                if pb & 0x80: self.push16(sp, self.pc)
                if pb & 0x40: self.push16(sp, getattr(self, other))
                if pb & 0x20: self.push16(sp, self.y)
                if pb & 0x10: self.push16(sp, self.x)
                if pb & 0x08: self.push8(sp, self.dp)
                if pb & 0x04: self.push8(sp, self.b)
                if pb & 0x02: self.push8(sp, self.a)
                if pb & 0x01: self.push8(sp, self.cc)
            else:
                if pb & 0x01: self.cc = self.pull8(sp)
                if pb & 0x02: self.a = self.pull8(sp)
                if pb & 0x04: self.b = self.pull8(sp)
                if pb & 0x08: self.dp = self.pull8(sp)
                if pb & 0x10: self.x = self.pull16(sp)
                if pb & 0x20: self.y = self.pull16(sp)
                if pb & 0x40: setattr(self, other, self.pull16(sp))
                if pb & 0x80: self.pc = self.pull16(sp)
            self.cycles += bin(pb & 0x0F).count('1') + 2 * bin(pb & 0xF0).count('1')
            return
        if op == 0x39:                           # RTS
            self.pc = self.pull16('s')
            return
        if op == 0x3A:                           # ABX
            self.x = (self.x + self.b) & 0xFFFF
            return
        if op == 0x3B:                           # RTI
            self.cc = self.pull8('s')
            if self.cc & E:
                self.a = self.pull8('s')
                self.b = self.pull8('s')
                self.dp = self.pull8('s')
                self.x = self.pull16('s')
                self.y = self.pull16('s')
                self.u = self.pull16('s')
            self.pc = self.pull16('s')
            if self.cc & E:
                self.cycles += 9
            return
        if op == 0x3C:                           # CWAI
            self.cc &= self.fetch()
            self.cc |= E
            self.push_all()
            self.waiting = True
            return
        if op == 0x3D:                           # MUL
            r = self.a * self.b
            self.d = r
            self.setf(Z, r == 0)
            self.setf(C, r & 0x80)
            return
        if op == 0x3F:                           # SWI
            self.interrupt(0xFFFA, True, I | F)
            self.cycles -= 19
            return
        raise CPUError("illegal opcode $%02X at $%04X"
                       % (op, (self.pc - 1) & 0xFFFF))

    def operand8(self, mode):
        if mode == 0:
            return self.fetch()
        return self.rd(self.ea(mode))

    def operand16(self, mode):
        if mode == 0:
            return self.fetch16()
        return self.rd16(self.ea(mode))

    def alu(self, op):
        mode = (op >> 4) & 3          # 0 imm, 1 direct, 2 indexed, 3 ext
        lo = op & 0x0F
        reg = 'a' if op < 0xC0 else 'b'
        if lo == 0x3:                                   # SUBD / ADDD
            v = self.operand16(mode)
            if op < 0xC0:
                self.d = self.sub16(self.d, v)
            else:
                self.d = self.add16(self.d, v)
            return
        if lo == 0xC:
            if op < 0xC0:                               # CMPX
                self.sub16(self.x, self.operand16(mode))
            else:                                       # LDD
                self.d = self.operand16(mode)
                self.nz16(self.d)
                self.cc &= ~V & 0xFF
            return
        if lo == 0xD:
            if op < 0xC0:
                if mode == 0:                           # BSR
                    off = _s8(self.fetch())
                    self.push16('s', self.pc)
                    self.pc = (self.pc + off) & 0xFFFF
                else:                                   # JSR
                    ea = self.ea(mode)
                    self.push16('s', self.pc)
                    self.pc = ea
            else:                                       # STD
                ea = self.ea(mode)
                self.wr16(ea, self.d)
                self.nz16(self.d)
                self.cc &= ~V & 0xFF
            return
        if lo in (0xE, 0xF):                            # LDX/STX, LDU/STU
            r16 = 'x' if op < 0xC0 else 'u'
            if lo == 0xE:
                v = self.operand16(mode)
                setattr(self, r16, v)
            else:
                ea = self.ea(mode)
                v = getattr(self, r16)
                self.wr16(ea, v)
            self.nz16(v)
            self.cc &= ~V & 0xFF
            return
        if lo == 0x7:                                   # STA / STB
            if mode == 0:
                raise CPUError("store immediate at $%04X" % self.pc)
            ea = self.ea(mode)
            v = getattr(self, reg)
            self.wr(ea, v)
            self.logic8(v)
            return
        v = self.operand8(mode)
        r = getattr(self, reg)
        if lo == 0x0:
            setattr(self, reg, self.sub8(r, v))
        elif lo == 0x1:
            self.sub8(r, v)
        elif lo == 0x2:
            setattr(self, reg, self.sub8(r, v, self.cc & C))
        elif lo == 0x4:
            setattr(self, reg, self.logic8(r & v))
        elif lo == 0x5:
            self.logic8(r & v)
        elif lo == 0x6:
            setattr(self, reg, self.logic8(v))
        elif lo == 0x8:
            setattr(self, reg, self.logic8(r ^ v))
        elif lo == 0x9:
            setattr(self, reg, self.add8(r, v, self.cc & C))
        elif lo == 0xA:
            setattr(self, reg, self.logic8(r | v))
        elif lo == 0xB:
            setattr(self, reg, self.add8(r, v))
        else:
            raise CPUError("illegal opcode $%02X" % op)

    def page2(self, op):
        hi, lo = op >> 4, op & 0x0F
        if self.h6309 and op in (0x43, 0x38, 0x39, 0x86, 0xA6, 0xA7, 0xB6, 0xB7):
            if op == 0x43:                              # COMD
                d = ((self.a << 8) | self.b) ^ 0xFFFF
                self.a, self.b = d >> 8, d & 0xFF
                self.nz16(d)
                self.cc = (self.cc & ~V & 0xFF) | C
            elif op == 0x38:                            # PSHSW
                self.push16('s', self.w)
            elif op == 0x39:                            # PULSW
                self.w = self.pull16('s')
            elif op == 0x86:                            # LDW #
                self.w = self.fetch16()
                self.nz16(self.w)
            elif op in (0xA6, 0xB6):                    # LDW
                ea = self.ea_indexed() if op == 0xA6 else self.ea_extended()
                self.w = self.rd16(ea)
                self.nz16(self.w)
            else:                                       # STW
                ea = self.ea_indexed() if op == 0xA7 else self.ea_extended()
                self.wr16(ea, self.w)
                self.nz16(self.w)
            self.cycles += {0x43: 3, 0x86: 4, 0xB6: 7, 0xB7: 7}.get(op, 6) - CYC2[op]
            return
        if self.h6309 and self.sums6309(op):
            return
        if hi == 0x2:                                   # long branches
            off = _s16(self.fetch16())
            if self.cond(lo):
                self.pc = (self.pc + off) & 0xFFFF
                self.cycles += 1
            return
        if op == 0x3F:                                  # SWI2
            self.interrupt(0xFFF4, True, 0)
            self.cycles -= 19
            return
        mode = (op >> 4) & 3
        if lo == 0x3 and hi >= 0x8 and hi <= 0xB:       # CMPD
            self.sub16(self.d, self.operand16(mode))
            return
        if lo == 0xC and hi >= 0x8 and hi <= 0xB:       # CMPY
            self.sub16(self.y, self.operand16(mode))
            return
        if lo in (0xE, 0xF) and hi >= 0x8:
            r16 = 'y' if hi <= 0xB else 's'
            if lo == 0xE:
                v = self.operand16(mode)
                setattr(self, r16, v)
            else:
                ea = self.ea(mode)
                v = getattr(self, r16)
                self.wr16(ea, v)
            self.nz16(v)
            self.cc &= ~V & 0xFF
            return
        if hi < 0x8 and op not in (0x10, 0x11):        # a 6809 ignores a $10 before
            self.cycles += CYC1[op] - CYC2[op]          #   an inherent page-1 op (what
            self.page1(op)                              #   6309 tests rely on: $10 $43
            return                                      #   is COMA here, COMD on a 6309)
        raise CPUError("illegal opcode $10%02X at $%04X" % (op, self.pc))

    def sums6309(self, op):
        """(2026-12-22) the 6309's 16- and 32-bit instructions behind $10, in
        emulation mode; False: not one of them"""
        mode, was, c = (op >> 4) & 3, self.cycles - CYC2[op], self.cc & C
        inh = {0x44: 'd', 0x46: 'd', 0x49: 'd', 0x4C: 'd', 0x4D: 'd', 0x4F: 'd',
               0x54: 'w', 0x56: 'w', 0x59: 'w', 0x5C: 'w', 0x5D: 'w', 0x5F: 'w'}
        if op in inh:                                   # LSR ROR ROL INC TST CLR
            reg, lo = inh[op], op & 15
            v = getattr(self, reg)
            if lo in (4, 6):
                self.setf(C, v & 1)
                v = v >> 1 | (0x8000 if lo == 6 and c else 0)
            elif lo == 9:
                self.setf(C, v & 0x8000)
                n = (v << 1 | (1 if c else 0)) & 0xFFFF
                self.setf(V, (v ^ n) & 0x8000)
                v = n
            elif lo == 0xC:
                self.setf(V, v == 0x7FFF)
                v = (v + 1) & 0xFFFF
            else:
                self.cc &= ~V & 0xFF
                if lo == 0xF:
                    v = 0
                    self.cc &= ~C & 0xFF
            self.nz16(v)
            setattr(self, reg, v)
            self.cycles = was + 3
            return True
        lo, extra = op & 15, (0, 1, 1, 2)[mode]
        if 0x80 <= op <= 0xBF and lo in (0, 1, 2, 6, 9, 11):
            v = self.operand16(mode)
            if lo in (0, 1):                            # SUBW, CMPW
                n = self.sub16(self.w, v)
                self.w = self.w if lo else n
            elif lo == 2:                               # SBCD
                self.d = self.sum16(self.d, v ^ 0xFFFF, 0 if c else 1)
                self.cc ^= C
            elif lo == 6:                               # LDW
                self.w = v
                self.nz16(v)
                self.cc &= ~V & 0xFF
            elif lo == 9:                               # ADCD
                self.d = self.sum16(self.d, v, 1 if c else 0)
            else:                                       # ADDW
                self.w = self.sum16(self.w, v, 0)
            self.cycles += (4 if lo == 6 else 5) + extra + (0 if mode == 0 or lo == 6 else 1) \
                + (1 if lo == 6 and mode else 0) - CYC2[op]
            return True
        if op in (0x97, 0xDC, 0xDD, 0xEC, 0xED, 0xFC, 0xFD):
            ea = self.ea(mode)
            if op == 0x97:                              # STW
                self.wr16(ea, self.w)
                v = self.w << 16
            elif lo == 0xC:                             # LDQ
                self.d, self.w = self.rd16(ea), self.rd16(ea + 2)
                v = self.d << 16 | self.w
            else:                                       # STQ
                self.wr16(ea, self.d)
                self.wr16(ea + 2, self.w)
                v = self.d << 16 | self.w
            self.cc &= ~(N | Z | V) & 0xFF
            self.cc |= (N if v >> 31 else 0) | (0 if v else Z)
            self.cycles += (6 if op == 0x97 else 7 + extra) - CYC2[op]
            return True
        return False

    def sum16(self, a, b, c):
        r = a + b + c
        self.setf(V, ~(a ^ b) & (a ^ r) & 0x8000)
        self.setf(C, r & 0x10000)
        r &= 0xFFFF
        self.nz16(r)
        return r

    def page3(self, op):
        hi, lo = op >> 4, op & 0x0F
        if self.h6309 and 0x38 <= op <= 0x3B:          # TFM (all at once)
            pb = self.fetch()
            regs = ('d', 'x', 'y', 'u', 's')
            rs, rd = regs[pb >> 4], regs[pb & 15]
            step = {0x38: (1, 1), 0x39: (-1, -1), 0x3A: (1, 0), 0x3B: (0, 1)}[op]
            while self.w:
                sa, da = self.reg16(rs), self.reg16(rd)
                self.wr(da, self.rd(sa))
                self.set16(rs, (sa + step[0]) & 0xFFFF)
                self.set16(rd, (da + step[1]) & 0xFFFF)
                self.w -= 1
                self.cycles += 3
            self.cycles += 6
            return
        if self.h6309 and 0x8E <= op <= 0xBF and op & 15 in (14, 15):   # DIVQ, MULD
            m = _s16(self.operand16((op >> 4) & 3))
            if op & 15 == 15:
                q = (_s16(self.d) * m) & 0xFFFFFFFF
                self.d, self.w = q >> 16, q & 0xFFFF
                self.cc &= ~(N | Z) & 0xFF
                self.cc |= (N if q >> 31 else 0) | (0 if q else Z)
                self.cycles += (28, 30, 30, 31)[(op >> 4) & 3] - CYC3[op]
                return
            self.cycles += (34, 36, 36, 37)[(op >> 4) & 3] - CYC3[op]
            if m == 0:
                raise CPUError("DIVQ by 0 at $%04X" % self.pc)
            n = self.d << 16 | self.w
            n -= (n & 0x80000000) << 1
            q = abs(n) // abs(m)
            q = -q if (n < 0) != (m < 0) else q
            if not -65536 < q < 65536:                  # (nothing is stored)
                raise CPUError("DIVQ out of range at $%04X" % self.pc)
            self.d, self.w = (n - q * m) & 0xFFFF, q & 0xFFFF
            self.cc &= ~(N | Z | V | C) & 0xFF
            self.cc |= (N if q < 0 else 0) | (0 if self.w else Z) | (q & 1) * C
            self.cc |= 0 if -32768 <= q <= 32767 else V
            return
        if op == 0x3F:                                  # SWI3
            self.interrupt(0xFFF2, True, 0)
            self.cycles -= 19
            return
        mode = (op >> 4) & 3
        if lo == 0x3 and 0x8 <= hi <= 0xB:              # CMPU
            self.sub16(self.u, self.operand16(mode))
            return
        if lo == 0xC and 0x8 <= hi <= 0xB:              # CMPS
            self.sub16(self.s, self.operand16(mode))
            return
        raise CPUError("illegal opcode $11%02X at $%04X" % (op, self.pc))


def _s8(v):
    return v - 0x100 if v & 0x80 else v


def _s16(v):
    return v - 0x10000 if v & 0x8000 else v


# ---- cycle tables (6809 data sheet; indexed extras added in ea_indexed,
# PSH/PUL per register, taken long branches and full RTI added in code) ----
# indexed postbyte low nibble -> extra cycles (non-indirect); indirect +3
IDX_EXTRA = {0x0: 2, 0x1: 3, 0x2: 2, 0x3: 3, 0x4: 0, 0x5: 1, 0x6: 1, 0x8: 1,
             0x9: 4, 0xB: 4, 0xC: 1, 0xD: 5, 0xF: 5}


def _tables():
    c1 = [2] * 256
    for o in range(0x00, 0x10): c1[o] = 6
    for o in range(0x60, 0x70): c1[o] = 6
    for o in range(0x70, 0x80): c1[o] = 7
    c1[0x0E], c1[0x6E], c1[0x7E] = 3, 3, 4                 # JMP
    for o in range(0x20, 0x30): c1[o] = 3
    c1.__setitem__
    misc = {0x12: 2, 0x13: 4, 0x16: 5, 0x17: 9, 0x19: 2, 0x1A: 3, 0x1C: 3,
            0x1D: 2, 0x1E: 8, 0x1F: 6, 0x30: 4, 0x31: 4, 0x32: 4, 0x33: 4,
            0x34: 5, 0x35: 5, 0x36: 5, 0x37: 5, 0x39: 5, 0x3A: 3, 0x3B: 6,
            0x3C: 20, 0x3D: 11, 0x3F: 19}
    for o, v in misc.items(): c1[o] = v
    for o in range(0x80, 0x100):
        mode, lo = (o >> 4) & 3, o & 0xF
        b8 = (2, 4, 4, 5)[mode]
        if lo in (0x3,):                                   # SUBD/ADDD
            v = (4, 6, 6, 7)[mode]
        elif lo == 0xC:
            v = (4, 6, 6, 7)[mode] if o < 0xC0 else (3, 5, 5, 6)[mode]  # CMPX / LDD
        elif lo == 0xD:
            v = (7, 7, 7, 8)[mode] if o < 0xC0 else (2, 5, 5, 6)[mode]  # BSR,JSR / STD
        elif lo == 0xE:
            v = (3, 5, 5, 6)[mode]                         # LDX / LDU
        elif lo == 0xF:
            v = (2, 5, 5, 6)[mode]                         # STX / STU
        elif lo == 0x7:
            v = (2, 4, 4, 5)[mode]                         # STA / STB
        else:
            v = b8
        c1[o] = v
    c2 = [5] * 256
    for o in range(0x20, 0x30): c2[o] = 5                  # +1 if taken
    c2[0x3F] = 20
    for o in range(0x80, 0x100):
        mode, lo = (o >> 4) & 3, o & 0xF
        if lo == 0x3 or lo == 0xC:                         # CMPD / CMPY
            c2[o] = (5, 7, 7, 8)[mode]
        elif lo == 0xE:                                    # LDY / LDS
            c2[o] = (4, 6, 6, 7)[mode]
        elif lo == 0xF:                                    # STY / STS
            c2[o] = (4, 6, 6, 7)[mode]
    c3 = [5] * 256
    c3[0x3F] = 20
    for o in range(0x80, 0x100):
        mode = (o >> 4) & 3
        c3[o] = (5, 7, 7, 8)[mode]                         # CMPU / CMPS
    return c1, c2, c3


CYC1, CYC2, CYC3 = _tables()


def _reg16_get(self, r):
    return (self.a << 8) | self.b if r == 'd' else getattr(self, r)


def _reg16_set(self, r, v):
    if r == 'd':
        self.a, self.b = v >> 8, v & 0xFF
    else:
        setattr(self, r, v)


CPU.reg16 = _reg16_get
CPU.set16 = _reg16_set
