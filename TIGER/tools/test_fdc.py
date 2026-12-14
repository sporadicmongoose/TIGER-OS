#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_fdc.py - check the floppy controller model in tools/wd1793.py.

Two halves. First the model on its own, register by register, over a
synthetic disk: commands, status, seeking, Record Not Found, write
protect, the drive not ready, Lost Data, the HALT line and the timing.
Then the same model driven by real 6809 code (tools/test_fdc.asm, built to
build/coco2/test_fdc.bin) over the built tiger.dsk, with the CPU held by
the controller's HALT line - which is how the Kernal's own driver will
have to work once the boot loader has switched to all-RAM mode and the
ROM's DSKCON is gone.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
from wd1793 import (WD1793, CPU_HZ, REV_CYCLES, SECTOR,      # noqa: E402
                    S_LOST, S_RNF, S_WPROT, S_NOTRDY, S_TRK0)

BUILD = os.path.join(HERE, "..", "build", "coco2")
SPT = 18
DR_ON, DR_HALT = 0x29, 0xA9          # drive 0 + motor + double density (+ HALT)

fails = []


def check(name, ok, detail=""):
    print("%-56s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


def make_image(tracks=35):
    img = bytearray(tracks * SPT * SECTOR)
    for t in range(tracks):
        for s in range(1, SPT + 1):
            off = (t * SPT + s - 1) * SECTOR
            for i in range(SECTOR):
                img[off + i] = (t * 7 + s * 3 + i) & 0xFF
    return img


def sector_of(img, t, s):
    off = (t * SPT + s - 1) * SECTOR
    return bytes(img[off:off + SECTOR])


def new_fdc(img=None, **kw):
    fdc = WD1793(img if img is not None else make_image(), **kw)
    fdc.dskreg_write(DR_HALT, 0)
    return fdc


def advance(fdc, now):
    """Jump to the next time the controller changes its mind."""
    times = [t for t in (
        fdc.done_at if (fdc.busy and fdc.cmd_type == 1) else None,
        fdc._crc_at,
        fdc.first_at if fdc._pending_rnf else None,
        fdc.intrq_at,
        (fdc.first_at + fdc.idx * fdc.byte_cycles)
        if (fdc.busy and fdc.cmd_type == 2 and not fdc._pending_rnf
            and fdc._crc_at is None) else None,
    ) if t is not None and t > now]
    now = min(times) if times else now + 1
    fdc.tick(now)
    return now


def seek(fdc, now, track, cmd=0x10):
    fdc.write(3, track, now)                 # data register = target
    fdc.write(0, cmd, now)
    while fdc.busy:
        now = advance(fdc, now)
    fdc.read(0, now)                         # clear INTRQ
    return now


def transfer(fdc, now, sec, cmd, data=None):
    """Run one Type II command, taking or giving a byte at every DRQ, which
    is what the HALT line buys a driver. Returns (bytes, status, now)."""
    fdc.write(2, sec, now)
    fdc.write(0, cmd, now)
    out, src = bytearray(), list(data or ())
    for _ in range(500000):
        if not fdc.busy:
            break
        if fdc.drq:
            if data is None:
                out.append(fdc.read(3, now))
            else:
                fdc.write(3, src.pop(0) if src else 0, now)
        else:
            now = advance(fdc, now)
    return bytes(out), fdc.read(0, now), now


# ---------------------------------------------------------------- model
def test_model():
    img = make_image()
    fdc = new_fdc(img)

    now = seek(fdc, 0, 0, cmd=0x00)                      # restore
    check("restore leaves the head on track 0 (status bit 2)",
          fdc.head == 0 and fdc.read(0, now) & S_TRK0)
    now = seek(fdc, now, 17)
    check("seek 17 moves the head and the track register",
          fdc.head == 17 and fdc.track == 17 and
          not fdc.read(0, now) & S_TRK0, (fdc.head, fdc.track))

    got, st, now = transfer(fdc, now, 5, 0x80)
    check("read sector: 256 bytes, the right ones, no error bits",
          got == sector_of(img, 17, 5) and st == 0,
          "%d bytes, status $%02X" % (len(got), st))

    pattern = bytes((i * 3 + 1) & 0xFF for i in range(SECTOR))
    got, st, now = transfer(fdc, now, 6, 0xA0, pattern)
    check("write sector: lands on the disk, no error bits",
          sector_of(img, 17, 6) == pattern and st == 0, "status $%02X" % st)
    check("the write left its neighbours alone",
          sector_of(img, 17, 5) == sector_of(make_image(), 17, 5) and
          sector_of(img, 17, 7) == sector_of(make_image(), 17, 7))
    got, st, now = transfer(fdc, now, 6, 0x80)
    check("the written sector reads back", got == pattern and st == 0)

    got, st, now = transfer(fdc, now, 19, 0x80)
    check("sector 19 does not exist: Record Not Found",
          st & S_RNF and not got, "status $%02X" % st)

    fdc.track = 3                                        # a driver that forgot
    got, st, now = transfer(fdc, now, 5, 0x80)
    check("track register not where the head is: Record Not Found",
          st & S_RNF and not got, "status $%02X" % st)
    fdc.track = fdc.head

    got, st, now = transfer(fdc, now, 17, 0x90)          # multiple records
    check("read multiple takes every sector to the end of the track",
          len(got) == 2 * SECTOR and
          got[:SECTOR] == sector_of(img, 17, 17) and
          got[SECTOR:] == sector_of(img, 17, 18), "%d bytes" % len(got))

    # a sector read costs the rotational wait plus the data, under two turns
    t0 = now
    got, st, now = transfer(fdc, now, 1, 0x80)
    cost = now - t0
    check("a sector read takes between the data time and two revolutions",
          SECTOR * fdc.byte_cycles < cost < 2 * REV_CYCLES,
          "%d cycles (%.1f ms)" % (cost, 1000.0 * cost / CPU_HZ))

    # Lost Data: read without waiting for DRQ
    fdc.write(2, 2, now)
    fdc.write(0, 0x80, now)
    for _ in range(SECTOR):
        fdc.read(3, now)                                 # no DRQ, no waiting
    check("reading with no DRQ sets Lost Data",
          fdc.read(0, now) & S_LOST, "status $%02X" % fdc.read(0, now))
    fdc.write(0, 0xD0, now)                              # force interrupt
    check("force interrupt clears Busy", not fdc.busy)

    # the HALT line: the gate is HALT ENABLE and not DRQ and not INTRQ,
    # with no term for whether a command is running
    idle = new_fdc(make_image())
    idle.dskreg_write(DR_HALT, 0)
    check("arming HALT with the chip idle freezes the CPU (what froze "
          "the real machine)", idle.halted(0))
    idle.dskreg_write(DR_ON, 0)
    check("and it is only the bit 7 that does it", not idle.halted(0))
    n7 = seek(idle, 0, 2)                        # leaves INTRQ cleared
    idle.dskreg_write(DR_HALT, n7)
    idle.write(2, 1, n7)
    idle.write(0, 0x80, n7)                      # command first, then HALT
    check("command first, then HALT: held until the first byte",
          idle.halted(n7))
    while idle.busy:
        n7 = advance(idle, n7)
    check("INTRQ at the end of the command releases it",
          not idle.halted(n7))
    idle.read(0, n7)                             # the status read clears INTRQ
    check("but reading the status re-arms it, so HALT must come off first",
          idle.halted(n7))

    fdc.dskreg_write(DR_HALT, now)
    fdc.write(2, 3, now)
    fdc.write(0, 0x80, now)
    check("HALT is asserted while the controller has no byte ready",
          fdc.halted(now))
    fdc.dskreg_write(DR_ON, now)
    check("HALT is not asserted with DSKREG bit 7 clear", not fdc.halted(now))
    while fdc.busy:
        now = advance(fdc, now)
    check("a transfer nobody serviced ends with Lost Data",
          fdc.read(0, now) & S_LOST)

    # NMI is off unless it was asked for
    fdc.dskreg_write(DR_HALT, now)
    now = seek(fdc, now, 16)
    check("INTRQ does not reach NMI by default", not fdc.nmi(now))
    hot = new_fdc(make_image(), nmi_on_intrq=True)
    n2 = seek(hot, 0, 5)
    hot.write(0, 0x10, n2)                               # seek again, no poll
    while hot.busy:
        n2 = advance(hot, n2)
    check("with nmi_on_intrq, INTRQ raises NMI", hot.nmi(n2))

    # write protect and the drive not ready
    img2 = make_image()
    wp = new_fdc(img2, write_protect=True)
    n3 = seek(wp, 0, 4)
    got, st, n3 = transfer(wp, n3, 2, 0xA0, pattern)
    check("a protected disk refuses a write and keeps its data",
          st & S_WPROT and sector_of(img2, 4, 2) == sector_of(make_image(), 4, 2),
          "status $%02X" % st)

    off = new_fdc(make_image())
    off.dskreg_write(0x00, 0)                            # motor off
    got, st, n4 = transfer(off, 0, 1, 0x80)
    check("with the motor off: Not Ready, and the command does not run",
          st & S_NOTRDY and not got, "status $%02X" % st)

    # stepping
    st1 = new_fdc(make_image())
    n5 = seek(st1, 0, 10)
    st1.write(0, 0x50, n5)                               # step in, update
    while st1.busy:
        n5 = advance(st1, n5)
    check("step in with the update bit moves head and track register",
          st1.head == 11 and st1.track == 11, (st1.head, st1.track))
    st1.write(0, 0x60, n5)                               # step out, no update
    while st1.busy:
        n5 = advance(st1, n5)
    check("step out without the update bit leaves the track register",
          st1.head == 10 and st1.track == 11, (st1.head, st1.track))

    # read address gives the ID field of the track the head is on
    ra = new_fdc(make_image())
    n6 = seek(ra, 0, 7)
    got, stt, n6 = transfer(ra, n6, 1, 0xC0)
    check("read address reports the physical track",
          got[:1] == bytes([7]), got[:6].hex() if got else "nothing")

    # the data rate, and DSKREG being write only
    d = new_fdc(make_image())
    d.dskreg_write(DR_HALT, 0)
    dd = d.byte_cycles
    d.dskreg_write(DR_HALT & ~0x20, 0)
    check("double density is 32 us a byte, single density twice that",
          dd == 28 and d.byte_cycles == 57, (dd, d.byte_cycles))
    check("DSKREG reads back as $FF, as a write-only latch does",
          d.dskreg_read() == 0xFF)


# ------------------------------------------------------------ 6809 code
class Bus:
    def __init__(self, disk, prog):
        self.m = bytearray(65536)
        self.m[0x1000:0x1000 + len(prog)] = prog
        self.fdc = WD1793(disk)
        self.cpu = None

    def read(self, a):
        if 0xFF40 <= a <= 0xFF4B:
            if a == 0xFF40:
                return self.fdc.dskreg_read()
            if a >= 0xFF48:
                return self.fdc.read(a - 0xFF48, self.cpu.cycles)
            return 0xFF
        return self.m[a]

    def write(self, a, v):
        if 0xFF40 <= a <= 0xFF4B:
            if a == 0xFF40:
                self.fdc.dskreg_write(v, self.cpu.cycles)
            elif a >= 0xFF48:
                self.fdc.write(a - 0xFF48, v, self.cpu.cycles)
            return
        self.m[a] = v


def test_program():
    disk = bytearray(open(os.path.join(BUILD, "tiger156.dsk"), "rb").read())
    pristine = bytes(disk)
    prog = open(os.path.join(BUILD, "test_fdc.bin"), "rb").read()
    bus = Bus(disk, prog)
    cpu = CPU(bus)
    bus.cpu = cpu
    cpu.halt_check = lambda: bus.fdc.halted(cpu.cycles)
    cpu.pc, cpu.cc, cpu.s = 0x1000, 0x50, 0x1F00

    for _ in range(30000000):
        if bus.m[cpu.pc] == 0x3F and not cpu.halt_check():   # SWI: done
            break
        bus.fdc.tick(cpu.cycles)
        cpu.step()
    else:
        check("the test program reaches its SWI", False, "ran away")
        return
    check("the test program reaches its SWI", True)
    print("    %.0f ms of simulated time, %s" %
          (1000.0 * cpu.cycles / CPU_HZ, bus.fdc.summary()))

    r = bus.m[0x1F00:0x1F0A]
    want = sector_of(pristine, 34, 5)
    check("6809 HALT-paced read: the whole sector, no error bits",
          bytes(bus.m[0x2000:0x2100]) == want and r[0] == 0,
          "status $%02X" % r[0])
    check("6809 HALT-paced read: X ended one past the buffer",
          (r[6] << 8 | r[7]) == 0x2100, "$%04X" % (r[6] << 8 | r[7]))
    check("the track register survived the seek", r[4] == 34, r[4])

    check("the same loop with HALT off reports Lost Data",
          r[1] & S_LOST, "status $%02X" % r[1])
    check("and did not get the sector", bytes(bus.m[0x2200:0x2300]) != want)

    pattern = bytes(range(256))
    check("6809 write: the pattern is on the disk, no error bits",
          sector_of(disk, 20, 6) == pattern and r[2] == 0,
          "status $%02X" % r[2])
    check("6809 write: X ended one past the buffer",
          (r[8] << 8 | r[9]) == 0x2500, "$%04X" % (r[8] << 8 | r[9]))
    check("6809 read-back matches what was written",
          bytes(bus.m[0x2600:0x2700]) == pattern and r[3] == 0,
          "status $%02X" % r[3])
    check("nothing else on the disk changed",
          sum(a != b for a, b in zip(disk, pristine)) ==
          sum(a != b for a, b in zip(sector_of(disk, 20, 6),
                                     sector_of(pristine, 20, 6))))
    check("asking for sector 30 comes back Record Not Found",
          r[5] & S_RNF, "status $%02X" % r[5])


# ------------------------------------------------------- the simboot bus
def test_simboot_bus():
    """The addresses and the arming, through simboot's own bus - the path
    the Kernal's driver will actually take."""
    import simboot
    img = make_image()
    bus = simboot.CoCo2Bus()
    bus.disk = img
    bus.fdc = WD1793(img)
    cpu = CPU(bus)
    bus.cpu = cpu
    bus.ty = 1                                   # all-RAM mode, as the Kernal

    check("DSKREG reads $FF through the bus", bus.read(0xFF40) == 0xFF)
    bus.write(0xFF40, DR_HALT)
    check("DSKREG bit 7 arms the CPU's HALT line and the run loop",
          cpu.halt_check is not None and bus.fdc_watch)
    bus.write(0xFF40, DR_ON)
    check("clearing bit 7 disarms both",
          cpu.halt_check is None and not bus.fdc_watch)
    check("$FF41-$FF47 are the controller's, not the PIAs'",
          all(bus.read(a) == 0xFF for a in range(0xFF41, 0xFF48)))

    bus.write(0xFF40, DR_HALT)
    bus.write(0xFF49, 0)                         # track register
    bus.write(0xFF48, 0x00)                      # restore
    while bus.fdc.busy:
        cpu.cycles = advance(bus.fdc, cpu.cycles)
    bus.write(0xFF4B, 9)                         # data register = the target
    bus.write(0xFF48, 0x10)                      # seek track 9
    while bus.fdc.busy:
        cpu.cycles = advance(bus.fdc, cpu.cycles)
    check("seek through the bus lands on the track",
          bus.read(0xFF49) == 9 and bus.fdc.head == 9)

    bus.write(0xFF4A, 4)                         # sector register
    bus.write(0xFF48, 0x80)                      # read sector
    got = bytearray()
    for _ in range(100000):
        if not bus.fdc.busy:
            break
        if bus.fdc.halted(cpu.cycles):
            cpu.cycles = advance(bus.fdc, cpu.cycles)
        else:
            got.append(bus.read(0xFF4B))
    check("a sector read through $FF48-$FF4B gives the right bytes",
          bytes(got) == sector_of(img, 9, 4), "%d bytes" % len(got))
    check("the controller shows up in the run's summary", bus.fdc_active)


if __name__ == "__main__":
    print("== the controller model")
    test_model()
    print("== simboot's bus")
    test_simboot_bus()
    print("== 6809 code driving it")
    test_program()
    print("%d checks, %d failed" % (len(fails) + 0, len(fails)) if fails
          else "all checks passed")
    sys.exit(1 if fails else 0)
