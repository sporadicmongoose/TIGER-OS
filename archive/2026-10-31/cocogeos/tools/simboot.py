#!/usr/bin/env python3
"""simboot.py - run a CoCo GEOS boot disk headless and render the screen.

Emulates just enough of a 64K CoCo 2 to check boot code here:
  - SAM: map type (ROM/all-RAM), video mode and display offset; vector
    fetches from $FFF2-$FFFF come from $BFF2-$BFFF
  - PIAs: registers held, VSYNC flag on PIA0 CB1 cleared by reading $FF02,
    VDG mode bits in $FF22
  - no ROMs: in map type 0, $8000-$FEFF reads as $39 (RTS) as a stand-in,
    while writes go to the RAM underneath
  - Disk BASIC's DOS command is imitated: track 34 is copied to $2600,
    "OS" is checked and execution starts at $2602 (confirmed on an
    emulator in Phase 0)
  - DSKCON: in map type 0, the vector at $C004 points at $C100; a call
    there reads the sector named by $EA-$EF from the disk image into RAM
    and returns with status 0 in $F0. This is the boot loader's path, which
    borrows Disk BASIC's ROM while it is still mapped; it is not the
    Kernal's.
  - the floppy controller the Kernal has to drive itself once the ROM is
    gone: DSKREG $FF40 and the WD1793 at $FF48-$FF4B (tools/wd1793.py),
    including the HALT line that paces a sector transfer. The CPU is held
    by it exactly as on the machine, so a driver that tries to poll at
    double density loses data here too.
  - PIA data direction registers (control bit 2) and the keyboard matrix,
    driven by --keys
  - the reset button (--reset-at): PIAs reset; the SAM is reset too unless
    --no-sam-reset. With the SAM reset, Color BASIC's reset routine is
    imitated: it jumps to [$72] if $71 = $55 and that routine starts with
    a NOP, otherwise the run stops ("BASIC cold start")

It is a test aid, not an emulator; MAME and XRoar are the references.

Usage: simboot.py DISK.DSK [--seconds 2] [--png OUT.png]
                  [--keys "1.0:hello{ENTER}"] [--reset-at 3.0]
                  [--text-dump]
"""
import argparse
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sim6809 import CPU, CPUError          # noqa: E402
from wd1793 import WD1793                  # noqa: E402

CPU_HZ = 894886
FRAME_CYCLES = CPU_HZ // 60


class CoCo2Bus:
    # Color BASIC's ROM vectors point at the secondary vectors in RAM
    ROM_VECTORS = {0xFFF2: 0x0100, 0xFFF4: 0x0103, 0xFFF6: 0x010F,
                   0xFFF8: 0x010C, 0xFFFA: 0x0106, 0xFFFC: 0x0109,
                   0xFFFE: 0xA027}

    def __init__(self, vectors="rom"):
        self.vectors = vectors      # "rom": always from BASIC ROM; "ram": $BFF2 RAM in map type 1
        self.ram = bytearray(65536)
        self.ty = 0                 # SAM map type
        self.sam_v = 0
        self.sam_f = 2               # BASIC: text screen at $0400
        self.pia = {a: 0 for a in range(0xFF00, 0xFF40)}   # output regs + ctrl
        self.ddr = {0xFF00: 0x00, 0xFF02: 0xFF, 0xFF20: 0xFE, 0xFF22: 0xFA}
        for c in (0xFF01, 0xFF03, 0xFF21, 0xFF23):
            self.pia[c] = 0x34              # as Color BASIC leaves them
        self.pia[0xFF02] = 0xFF
        self.vsync_flag = False
        self.keys = set()                   # (row, column) held down
        self.joy_buttons = 0                # rows pulled low by fire buttons
        self.joy = [32, 32, 32, 32]         # right X, right Y, left X, left Y (0-63)
        self.dskcon_calls = 0
        self.disk = None
        self.fdc = None
        self.fdc_active = False     # set by the first $FF40/$FF48 access
        self.fdc_watch = False      # the run loop only looks while HALT is armed
        self.fdc_nmi = False
        self.cpu = None

    def reset_pias(self):
        for a in (0xFF00, 0xFF01, 0xFF02, 0xFF03,
                  0xFF20, 0xFF21, 0xFF22, 0xFF23):
            self.pia[a] = 0
        for a in self.ddr:
            self.ddr[a] = 0
        self.vsync_flag = False
        self.update_irq()

    def kbd_rows(self):
        strobe = self.pia[0xFF02] | (~self.ddr[0xFF02] & 0xFF)
        rows = 0x7F & ~self.joy_buttons
        for r, c in self.keys:
            if not strobe & (1 << c):
                rows &= ~(1 << r)
        # joystick comparator (MAME: bit 7 set when the stick >= the DAC)
        mux = ((self.pia[0xFF03] >> 3) & 1) << 1 | ((self.pia[0xFF01] >> 3) & 1)
        dac = self.pia[0xFF20] >> 2
        return rows | (0x80 if self.joy[mux] >= dac else 0)

    def read(self, a):
        if a >= 0xFFF0:
            if self.ty == 1 and self.vectors == "ram":
                return self.ram[0xBFF0 | (a & 0x0F)]
            v = self.ROM_VECTORS.get(a & 0xFFFE, 0)
            return (v >> 8) if not a & 1 else (v & 0xFF)
        if a >= 0xFF00:
            return self.io_read(a)
        if 0x8000 <= a and self.ty == 0:
            if a == 0xC004:
                return 0xC1             # DSKCON vector -> $C100
            if a == 0xC005:
                return 0x00
            return 0x39
        return self.ram[a]

    def write(self, a, v):
        if 0xFFC0 <= a <= 0xFFDF:
            self.sam_write(a)
            return
        if a >= 0xFF00:
            self.io_write(a, v)
            return
        self.ram[a] = v                         # ROM area writes reach RAM

    def sam_write(self, a):
        n = a - 0xFFC0
        bit, setbit = n >> 1, n & 1
        if bit <= 2:
            self.sam_v = (self.sam_v & ~(1 << bit)) | (setbit << bit)
        elif bit <= 9:
            b = bit - 3
            self.sam_f = (self.sam_f & ~(1 << b)) | (setbit << b)
        elif bit == 15:
            self.ty = setbit

    def fdc_arm(self, halt):
        """The CPU and the run loop only pay for the controller while its
        HALT line can actually be asserted, which is while DSKREG bit 7 is
        set. The Kernal clears DSKREG at start-up, so an ordinary run costs
        nothing. --fdc-nmi keeps the run loop watching either way, since it
        has to catch the INTRQ edge."""
        self.fdc_active = True
        self.fdc_watch = halt or self.fdc_nmi
        self.cpu.halt_check = ((lambda: self.fdc.halted(self.cpu.cycles))
                               if halt else None)

    def io_read(self, a):
        if self.fdc and 0xFF40 <= a <= 0xFF4B:
            self.fdc_active = True
            if a == 0xFF40:
                return self.fdc.dskreg_read()
            if a >= 0xFF48:
                return self.fdc.read(a - 0xFF48, self.cpu.cycles)
            return 0xFF
        base = 0xFF00 + ((a - 0xFF00) & 0x23) if a < 0xFF40 else a
        if base in self.ddr and not self.pia[base + 1] & 0x04:
            return self.ddr[base]
        if base == 0xFF02:
            self.vsync_flag = False
            self.update_irq()
            return self.pia[0xFF02]
        if base == 0xFF03:
            return (self.pia[0xFF03] & 0x3F) | (0x80 if self.vsync_flag else 0)
        if base == 0xFF00:
            return self.kbd_rows()
        return self.pia.get(base, 0xFF)

    def io_write(self, a, v):
        if self.fdc and 0xFF40 <= a <= 0xFF4B:
            if a == 0xFF40:
                self.fdc_arm(bool(v & 0x80))
                self.fdc.dskreg_write(v, self.cpu.cycles)
            elif a >= 0xFF48:
                self.fdc_active = True
                self.fdc.write(a - 0xFF48, v, self.cpu.cycles)
            return
        base = 0xFF00 + ((a - 0xFF00) & 0x23) if a < 0xFF40 else a
        if base in self.ddr and not self.pia[base + 1] & 0x04:
            self.ddr[base] = v
            return
        self.pia[base] = v
        if base == 0xFF03:
            self.update_irq()

    def dskcon(self):
        """Imitate Disk BASIC's DSKCON read (operation 2) at $C100."""
        op, drv, trk, sec = (self.ram[0xEA], self.ram[0xEB],
                             self.ram[0xEC], self.ram[0xED])
        buf = (self.ram[0xEE] << 8) | self.ram[0xEF]
        self.dskcon_calls += 1
        if op != 2 or drv != 0 or not 1 <= sec <= 18 or trk > 34:
            self.ram[0xF0] = 0x80               # not ready / bad request
            return
        off = (trk * 18 + sec - 1) * 256
        for i in range(256):
            self.write((buf + i) & 0xFFFF, self.disk[off + i])
        self.ram[0xF0] = 0

    def frame(self):
        self.vsync_flag = True
        self.update_irq()

    def update_irq(self):
        if self.cpu:
            self.cpu.irq_line = bool(self.vsync_flag and
                                     (self.pia[0xFF03] & 0x01))


MATRIX = {}
for _r, _row in enumerate(["@ABCDEFG", "HIJKLMNO", "PQRSTUVW",
                           "XYZ\x01\x02\x03\x04 ", "01234567", "89:;,-./"]):
    for _c, _ch in enumerate(_row):
        MATRIX[_ch] = (_r, _c)
SPECIAL = {"UP": (3, 3), "DOWN": (3, 4), "LEFT": (3, 5), "RIGHT": (3, 6),
           "ENTER": (6, 0), "CLEAR": (6, 1), "BREAK": (6, 2)}
SHIFT = (6, 7)
SHIFTED = {"!": "1", '"': "2", "#": "3", "$": "4", "%": "5", "&": "6",
           "'": "7", "(": "8", ")": "9", "*": ":", "+": ";", "<": ",",
           "=": "-", ">": ".", "?": "/"}

SPECIAL["ZERO"] = MATRIX["0"]          # {S-ZERO} = SHIFT+0 (caps lock)

def key_events(spec):
    """'T:text' -> list of (cycle, keys-down set); {NAME} for special keys.
    Lower case letters are typed plain, upper case with SHIFT (GEOS-style
    keyboard: unshifted letters are lower case)."""
    t, text = spec.split(":", 1)
    cyc = int(float(t) * CPU_HZ)
    hold = 4 * FRAME_CYCLES
    ev = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == "{":
            j = text.index("}", i)
            name = text[i + 1:j]
            if name.startswith("H") and ":" in name:      # {H90:x} hold x 90 frames
                frames, ch = name[1:].split(":", 1)
                down = {MATRIX[ch.upper()]} | ({SHIFT} if ch.isupper() else set())
                ev.append((cyc, down))
                ev.append((cyc + int(frames) * FRAME_CYCLES, set()))
                cyc += int(frames) * FRAME_CYCLES + hold
                i = j + 1
                continue
            shift = name.startswith("S-")
            down = {SPECIAL[name[2:] if shift else name]}
            if shift:
                down.add(SHIFT)
            i = j + 1
        else:
            i += 1
            if ch in SHIFTED:
                down = {MATRIX[SHIFTED[ch]], SHIFT}
            elif ch.isalpha() and ch.isupper():
                down = {MATRIX[ch], SHIFT}
            else:
                down = {MATRIX[ch.upper()]}
        ev.append((cyc, down))
        ev.append((cyc + hold, set()))
        cyc += 2 * hold
    return ev


def load_dos(bus, disk):
    track = disk[34 * 18 * 256:35 * 18 * 256]
    bus.ram[0x2600:0x2600 + len(track)] = track
    if track[:2] != b"OS":
        sys.exit("boot track does not start with 'OS'")


def render(bus, path, artifact=False):
    from PIL import Image
    start = bus.sam_f * 512
    css = bool(bus.pia[0xFF22] & 0x08)
    img = Image.new("RGB", (256, 192))
    px = img.load()
    white = (255, 255, 240) if css else (0, 255, 0)
    black = (0, 0, 0)
    orange, blue = (255, 136, 32), (42, 82, 212)
    for y in range(192):
        row = bus.ram[start + y * 32:start + y * 32 + 32]
        bits = []
        for b in row:
            bits += [(b >> (7 - i)) & 1 for i in range(8)]
        for x in range(0, 256, 2):
            p0, p1 = bits[x], bits[x + 1]
            if artifact and p0 != p1:
                c = orange if p0 else blue
                px[x, y] = px[x + 1, y] = c
            else:
                px[x, y] = white if p0 else black
                px[x + 1, y] = white if p1 else black
    img = img.resize((768, 576), Image.NEAREST)
    img.save(path)


def text_screen(bus):
    """Read the 32x16 VDG text screen at the SAM display address."""
    start = bus.sam_f * 512
    rows = []
    for r in range(16):
        line = ""
        for c in range(32):
            v = bus.ram[start + r * 32 + c] & 0x7F
            ch = v & 0x3F
            line += chr(ch + 0x40) if ch < 0x20 else chr(ch)
        rows.append(line.rstrip())
    return rows


def load_font():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                        "..", "build", "coco2", "font8.inc")
    glyphs = {}
    code = 32
    for line in open(path):
        line = line.strip()
        if line.startswith("fcb"):
            vals = tuple(int(v.strip().lstrip("$"), 16)
                         for v in line.split(";")[0][3:].split(","))
            glyphs[vals] = chr(code)
            code += 1
    return glyphs


def pmode4_text(bus):
    """Read the 32x24 grid of 8x8 characters back off the PMODE 4 screen."""
    glyphs = load_font()
    start = bus.sam_f * 512
    lines = []
    for r in range(24):
        line = ""
        for c in range(32):
            cell = tuple(bus.ram[start + r * 256 + y * 32 + c] for y in range(8))
            inv = tuple(v ^ 0xFF for v in cell)
            line += glyphs.get(inv, glyphs.get(cell, "#"))
        lines.append(line.rstrip())
    return lines


class Profiler:
    """Charge each instruction's cycles to the nearest Kernal label."""
    def __init__(self, span, listing, cpu, timed=()):
        t0, t1 = (float(v) for v in span.split('-'))
        self.c0, self.c1 = int(t0 * CPU_HZ), int(t1 * CPU_HZ)
        self.cpu = cpu
        self.last_pc = None
        self.last_c = 0
        self.hits = {}
        import re, bisect
        labs = {}
        for l in open(listing, errors='replace'):
            m = re.match(r'([0-9A-F]{4}) \S*\s+\(\s*([^)]+?)\):\d+ {1,12}([A-Za-z_]\w*)\s', l)
            if m:
                labs.setdefault(int(m.group(1), 16), (m.group(3), m.group(2)))
        self.addrs = sorted(labs)
        byname = {v[0]: k for k, v in labs.items()}
        self.timed = {byname[n]: n for n in timed}
        self.active = []                 # (label, entry S, entry cycles)
        self.labs = labs
        self.bisect = bisect.bisect_right

    def tick(self):
        c = self.cpu.cycles
        if self.timed:
            pc, sp = self.cpu.pc, self.cpu.s
            while self.active and sp > self.active[-1][1]:
                n, s0, c0 = self.active.pop()
                print("time %-14s %7d cycles  %6.1f ms  (at %.2f s)"
                      % (n, c - c0, 1000.0 * (c - c0) / CPU_HZ, c0 / CPU_HZ))
            if pc in self.timed and not any(x[0] == self.timed[pc] for x in self.active):
                self.active.append((self.timed[pc], sp, c))
        if self.last_pc is not None and self.c0 <= c <= self.c1:
            self.hits[self.last_pc] = self.hits.get(self.last_pc, 0) + c - self.last_c
        self.last_pc, self.last_c = self.cpu.pc, c

    def name(self, pc):
        i = self.bisect(self.addrs, pc) - 1
        if i < 0 or pc >= 0xFF00:
            return ('$%04X' % pc, 'rom/other')
        return self.labs[self.addrs[i]]

    def report(self):
        by, byf = {}, {}
        tot = sum(self.hits.values())
        for pc, n in self.hits.items():
            lab, f = self.name(pc)
            by[lab] = by.get(lab, 0) + n
            byf[f] = byf.get(f, 0) + n
        print("profile: %d cycles (%.3f s)" % (tot, tot / CPU_HZ))
        for k, n in sorted(byf.items(), key=lambda x: -x[1])[:12]:
            print("  %-16s %9d  %5.1f%%" % (k, n, 100.0 * n / max(tot, 1)))
        for k, n in sorted(by.items(), key=lambda x: -x[1])[:30]:
            print("    %-16s %9d  %5.1f%%" % (k, n, 100.0 * n / max(tot, 1)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("disk")
    ap.add_argument("--seconds", type=float, default=2.0)
    ap.add_argument("--png")
    ap.add_argument("--artifact-png")
    ap.add_argument("--text-at", type=float,
                    help="print the text screen at this time (seconds)")
    ap.add_argument("--vectors", choices=("rom", "ram"), default="rom",
                    help="where the CPU takes vectors from in all-RAM mode")
    ap.add_argument("--keys", action="append", default=[],
                    help="T:TEXT types TEXT starting at T seconds")
    ap.add_argument("--dump", help="LO-HI hex: print memory LO..HI at the end")
    ap.add_argument("--stick", action="append", default=[],
                    help="T:X,Y moves the right joystick to X,Y (0-63) at T seconds")
    ap.add_argument("--poke", action="append", default=[],
                    help="T:ADDR=BYTE,BYTE... writes memory at T seconds (hex)")
    ap.add_argument("--click", type=float, action="append", default=[],
                    help="press the right joystick button at T seconds for 6 frames")
    ap.add_argument("--joy-at", type=float,
                    help="hold the right joystick button from this time on")
    ap.add_argument("--reset-at", type=float, action="append", default=[],
                    help="press the reset button at this time (seconds)")
    ap.add_argument("--no-sam-reset", action="store_true",
                    help="the SAM keeps its state through a reset")
    ap.add_argument("--text-dump", action="store_true",
                    help="print the PMODE 4 screen as text at the end")
    ap.add_argument("--profile", default=None,
                    help="T0-T1: cycle profile by Kernal label between these times")
    ap.add_argument("--listing", default="build/coco2/kernal.lst")
    ap.add_argument("--time", action="append", default=[],
                    help="LABEL: print the cycles of every call to it (entry to return)")
    ap.add_argument("--fdc-trace", action="store_true",
                    help="print every DSKREG write and WD1793 command")
    ap.add_argument("--fdc-nmi", action="store_true",
                    help="the controller raises NMI from INTRQ when DSKREG's "
                         "HALT ENABLE is set (RS-DOS's scheme; see wd1793.py)")
    ap.add_argument("--write-protect", action="store_true",
                    help="the disk in drive 0 is write protected")
    ap.add_argument("--disk-out",
                    help="write the disk image back out at the end "
                         "(the run's sector writes go into it)")
    a = ap.parse_args()

    disk = bytearray(open(a.disk, "rb").read())
    bus = CoCo2Bus(a.vectors)
    bus.disk = disk
    bus.fdc_nmi = a.fdc_nmi
    bus.fdc = WD1793(disk, write_protect=a.write_protect,
                     trace=a.fdc_trace or None, nmi_on_intrq=a.fdc_nmi)
    events = []
    for k in a.keys:
        events += key_events(k)
    events.sort(key=lambda e: e[0])
    resets = sorted(int(t * CPU_HZ) for t in a.reset_at)
    cpu = CPU(bus)
    prof = Profiler(a.profile or "0-0", a.listing, cpu, a.time) if (a.profile or a.time) else None
    bus.cpu = cpu
    load_dos(bus, disk)
    cpu.pc = 0x2602
    cpu.s = 0x7F00
    cpu.cc = 0x50

    total = int(a.seconds * CPU_HZ)
    text_at = int(a.text_at * CPU_HZ) if a.text_at is not None else None
    next_frame = FRAME_CYCLES
    joy_at = int(a.joy_at * CPU_HZ) if a.joy_at is not None else None
    pokes = sorted((int(float(t) * CPU_HZ), int(a_, 16), [int(v, 16) for v in vs.split(',')])
                   for t, rest in (p.split(':') for p in a.poke)
                   for a_, vs in [rest.split('=')])
    clicks = sorted(c for t in a.click for c in ((int(t * CPU_HZ), 1),
                    (int(t * CPU_HZ) + 6 * FRAME_CYCLES, 0)))
    sticks = sorted((int(float(t) * CPU_HZ), [int(v) for v in xy.split(',')])
                    for t, xy in (k.split(':') for k in a.stick))
    fdc_nmi = False
    try:
        while cpu.cycles < total:
            if events and cpu.cycles >= events[0][0]:
                bus.keys = events.pop(0)[1]
            while pokes and cpu.cycles >= pokes[0][0]:
                _, addr, vals = pokes.pop(0)
                for k, v in enumerate(vals):
                    bus.ram[addr + k] = v
            while clicks and cpu.cycles >= clicks[0][0]:
                bus.joy_buttons = clicks.pop(0)[1]
            while sticks and cpu.cycles >= sticks[0][0]:
                bus.joy[0], bus.joy[1] = sticks.pop(0)[1]
            if joy_at is not None and cpu.cycles >= joy_at:
                bus.joy_buttons = 0x01
                joy_at = None
            if resets and cpu.cycles >= resets[0]:
                resets.pop(0)
                bus.reset_pias()
                bus.fdc.reset(cpu.cycles)
                bus.fdc_watch = bus.fdc_nmi
                cpu.halt_check = None
                if not a.no_sam_reset:
                    bus.ty = bus.sam_v = bus.sam_f = 0
                cpu.cc = 0x50
                cpu.pc = 0xA027
                print("reset at %.2f s (SAM %s)" % (cpu.cycles / CPU_HZ,
                      "kept" if a.no_sam_reset else "reset"))
            if bus.ty == 0 and cpu.pc == 0xA027:
                hook = (bus.ram[0x72] << 8) | bus.ram[0x73]
                if bus.ram[0x71] == 0x55 and bus.ram[hook] == 0x12:
                    cpu.pc = hook
                    cpu.s = 0x03D7
                else:
                    print("BASIC cold start: reset hook not set")
                    break
            if bus.ty == 0 and cpu.pc == 0xC100:
                bus.dskcon()
            if bus.fdc_watch:
                bus.fdc.tick(cpu.cycles)
                if bus.fdc_nmi:
                    nmi = bus.fdc.nmi(cpu.cycles)
                    if nmi and not fdc_nmi:
                        cpu.nmi_pending = True
                    fdc_nmi = nmi
            if prof:
                prof.tick()
            cpu.step()
            if text_at is not None and cpu.cycles >= text_at:
                text_at = None
                print("text screen (SAM mode %d, VDG $%02X):"
                      % (bus.sam_v, bus.pia[0xFF22] & 0xF8))
                for line in text_screen(bus)[:4]:
                    print("  |" + line)
            if cpu.cycles >= next_frame:
                next_frame += FRAME_CYCLES
                bus.frame()
    except CPUError as e:
        print("CPU error:", e, "PC=$%04X" % cpu.pc)
        sys.exit(1)

    print("ran %.2f s (%d cycles), PC=$%04X"
          % (cpu.cycles / CPU_HZ, cpu.cycles, cpu.pc))
    print("SAM map type %d, video mode %d, display at $%04X, VDG $%02X"
          % (bus.ty, bus.sam_v, bus.sam_f * 512, bus.pia[0xFF22] & 0xF8))
    print("vector model: %s" % a.vectors)
    if bus.fdc.reads or bus.fdc.writes or bus.fdc.seeks:
        print(bus.fdc.summary())
    if bus.fdc_active:
        # HALT with a command still Busy is the normal way a sector
        # transfer paces the CPU, so a run that simply ends mid-transfer
        # is not a fault. The case worth warning about is HALT asserted
        # with the chip idle, which freezes the machine until reset (see
        # wd1793.halted); that is what this reports.
        status = bus.fdc.read(0, cpu.cycles)
        if bus.fdc.halted(cpu.cycles) and not status & 0x01:
            print("WARNING: the run ended with the CPU halted by the "
                  "controller and no command running - on real hardware "
                  "this freezes until reset (DSKREG $%02X, status $%02X)"
                  % (bus.fdc.dskreg, status))
    if a.disk_out:
        open(a.disk_out, "wb").write(bytes(disk))
        print("disk image written to", a.disk_out)
    if prof and a.profile:
        prof.report()
    if bus.ram[0x65] == 0xA5:                   # a Kernal is running
        if a.dump:
            lo, hi = (int(v, 16) for v in a.dump.split('-'))
            print("mem $%04X: %s" % (lo, ' '.join('%02X' % bus.ram[x] for x in range(lo, hi + 1))))
        print("Kernal: DSKCON calls %d, frames %d, resets %d, start kind %d, "
              "last key $%02X"
              % (bus.dskcon_calls, (bus.ram[0x40] << 8) | bus.ram[0x41],
                 (bus.ram[0x42] << 8) | bus.ram[0x43], bus.ram[0x6B],
                 bus.ram[0x6A]))
    else:
        via_ram = (bus.ram[0x40] << 8) | bus.ram[0x41]
        via_rom = (bus.ram[0x4B] << 8) | bus.ram[0x4C]
        print("boot ok flag %d, RAM errors %d, IRQs via RAM $BFF8: %d, "
              "via $010C: %d"
              % (bus.ram[0x49], bus.ram[0x4A], via_ram, via_rom))
    if a.text_dump:
        if bus.sam_v == 6:
            for line in pmode4_text(bus):
                print("  |" + line)
        else:
            for line in text_screen(bus):
                print("  |" + line)
    if a.png:
        render(bus, a.png)
        print("screen saved to", a.png)
    if a.artifact_png:
        render(bus, a.artifact_png, artifact=True)
        print("artifact-colour screen saved to", a.artifact_png)


if __name__ == "__main__":
    main()
