#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_disk.py - exercise the floppy driver in kernal/disk.asm.

Loads the built Kernal image at $9800 and calls each routine through its
real jump-table entry, over a copy of the built tiger.dsk on the floppy
controller model (tools/wd1793.py), with the CPU held by the controller's
HALT line exactly as on the machine. So this tests the jump-table wiring,
the driver, and - because a host that misses a byte deadline gets Lost
Data here - that the Kernal's transfer loop really does keep up at double
density.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
from wd1793 import WD1793, CPU_HZ                            # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
KERNAL, GEOS_JT, STACK_TOP, DONE = 0x9800, 0x9810, 0x0400, 0xDEAD
SPT, SECTOR = 18, 256
CURDRIVE, DRIVESTATUS = 0x0148, 0x0149
r1L, r1H, r4 = 0x03, 0x02, 0x08          # geosregs.inc: r1 = $02, r4 = $08

# GEOS error codes (include/geosconst.inc)
INV_TRACK, DEV_NOT_FOUND = 2, 13
HDR_NOT_THERE, DBLK_NOT_THERE = 0x20, 0x22
WR_VER_ERR, WR_PR_ON, BYTE_DEC_ERR = 0x25, 0x26, 0x2E

JT = {}
for line in open(os.path.join(HERE, "geos_jumptable.txt")):
    a, n = line.split()
    a = int(a[1:], 16)
    if a >= 0xC100:
        JT[n] = GEOS_JT + (a - 0xC100)

IMAGE = open(os.path.join(BUILD, "kernal.img"), "rb").read()
PRISTINE = open(os.path.join(BUILD, "tiger156.dsk"), "rb").read()

fails = []


def check(name, ok, detail=""):
    print("  %-52s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


def sector_of(img, t, s):
    off = (t * SPT + s - 1) * SECTOR
    return bytes(img[off:off + SECTOR])


NMI_HANDLER = 0x5000                     # a bare RTI, as hw_init's SV_NMI is


class Bus:
    def __init__(self, write_protect=False, disk=None, nmi=False):
        self.m = bytearray(65536)
        self.m[0x848D:0x8492] = bytes([2, 1, 1, 0, 0])   # cf_init: 2 drives, 35 tracks SS
        self.m[0x9500:0x9500 + len(IMAGE)] = IMAGE  # (the image starts at MM_BASE)
        self.disk = bytearray(PRISTINE if disk is None else disk)
        self.fdc = WD1793(self.disk, write_protect=write_protect,
                          nmi_on_intrq=nmi)
        self.nmi = nmi
        self.m[NMI_HANDLER] = 0x3B                       # RTI
        self.m[0xFFFC], self.m[0xFFFD] = NMI_HANDLER >> 8, NMI_HANDLER & 0xFF
        self.cpu = None
        self.iomgr()

    def iomgr(self):
        """(0.726) the I/O Manager, as the Kernal's dv_start loads it: copied
        in (at $7000 here) and started, which sets the Kernal's bk_vec"""
        mod = open(os.path.join(BUILD, "iomgr.mod"), "rb").read()
        base = 0x7000
        self.m[base:base + len(mod)] = mod
        exp = (mod[9] << 8) | mod[10]
        cpu = CPU(self)
        self.cpu = cpu
        cpu.dp, cpu.s = 0, STACK_TOP - 2
        self.m[cpu.s], self.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
        cpu.pc = base + ((mod[exp] << 8) | mod[exp + 1])
        for _ in range(100000):
            if cpu.pc == DONE:
                break
            cpu.step()
        else:
            raise RuntimeError("the I/O Manager's start did not return")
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


def call(name, bus=None, track=None, sector=None, buf=None, mem=None,
         drive=0, limit=30000000):
    """Run one Kernal call through its jump table; returns (bus, cpu)."""
    bus = bus if bus is not None else Bus()
    bus.m[CURDRIVE] = drive
    if track is not None:
        bus.m[r1L] = track
    if sector is not None:
        bus.m[r1H] = sector
    if buf is not None:
        bus.m[r4], bus.m[r4 + 1] = buf >> 8, buf & 0xFF
    for addr, data in (mem or {}).items():
        bus.m[addr:addr + len(data)] = data
    cpu = CPU(bus)
    bus.cpu = cpu
    cpu.halt_check = lambda: bus.fdc.halted(cpu.cycles)
    cpu.dp, cpu.cc, cpu.u = 0, 0x00, 0xBEEF
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = JT[name]
    was_nmi = False
    for _ in range(limit):
        if cpu.pc == DONE:
            return bus, cpu
        if bus.fdc.busy or bus.fdc.intrq_at is not None:
            bus.fdc.tick(cpu.cycles)
            if bus.nmi:
                now_nmi = bus.fdc.nmi(cpu.cycles)
                if now_nmi and not was_nmi:
                    cpu.nmi_pending = True
                was_nmi = now_nmi
        cpu.step()
    raise RuntimeError("%s did not return in %d steps" % (name, limit))


def err(cpu):
    """The GEOS error a call came back with: None when the carry was clear."""
    return (cpu.x & 0xFF) if cpu.cc & 0x01 else None


def buf_at(bus, addr, n=SECTOR):
    return bytes(bus.m[addr:addr + n])


BUF, BUF2 = 0x4000, 0x4100
PATTERN = bytes((i * 5 + 3) & 0xFF for i in range(SECTOR))


def lsn_of_phys(t, s):
    return t * SPT + (s - 1)


def lsn_to_geos(lsn):
    return (lsn // 256) + 1, lsn % 256


def phys_to_geos(t, s):
    return lsn_to_geos(lsn_of_phys(t, s))


def main():
    print("ReadBlock")
    gt, gs = phys_to_geos(34, 1)
    bus, cpu = call("ReadBlock", track=gt, sector=gs, buf=BUF)
    want = sector_of(PRISTINE, 34, 1)
    check("reads the sector it was asked for", buf_at(bus, BUF) == want)
    check("comes back with the carry clear and X = 0",
          err(cpu) is None and cpu.x == 0, "X=$%04X cc=$%02X" % (cpu.x, cpu.cc))
    check("the boot track starts with OS", buf_at(bus, BUF, 2) == b"OS",
          buf_at(bus, BUF, 2))
    check("no Lost Data: the transfer loop keeps up at double density",
          bus.fdc.lost_events == 0, "%d events" % bus.fdc.lost_events)
    check("interrupts are enabled again on return", not cpu.cc & 0x10,
          "cc=$%02X" % cpu.cc)
    check("r1 and r4 come back as they went in",
          bus.m[r1L] == gt and bus.m[r1H] == gs and
          (bus.m[r4] << 8 | bus.m[r4 + 1]) == BUF)
    check("U is preserved", cpu.u == 0xBEEF, "$%04X" % cpu.u)
    check("the head is on the track that was asked for",
          bus.fdc.head == 34 and bus.fdc.track == 34,
          (bus.fdc.head, bus.fdc.track))
    print("    %.0f ms of simulated time, %s"
          % (1000.0 * cpu.cycles / CPU_HZ, bus.fdc.summary()))

    gt, gs = phys_to_geos(0, 18)
    bus, cpu = call("ReadBlock", track=gt, sector=gs, buf=BUF)
    check("track 0 sector 18, the far end of the first track",
          buf_at(bus, BUF) == sector_of(PRISTINE, 0, 18) and err(cpu) is None)

    print("bad addresses")
    bus, cpu = call("ReadBlock", track=0, sector=1, buf=BUF)
    check("track 0 does not exist: INV_TRACK", err(cpu) == INV_TRACK,
          err(cpu))
    bus, cpu = call("ReadBlock", track=4, sector=1, buf=BUF)
    check("track 4 does not exist: INV_TRACK",
          err(cpu) == INV_TRACK, err(cpu))
    bus, cpu = call("ReadBlock", track=3, sector=118, buf=BUF)
    check("LSN 630 does not exist (CoCo disk has 630 sectors): INV_TRACK",
          err(cpu) == INV_TRACK, err(cpu))

    print("WriteBlock")
    gt, gs = phys_to_geos(20, 3)
    bus, cpu = call("WriteBlock", track=gt, sector=gs, buf=BUF,
                    mem={BUF: PATTERN})
    check("the pattern is on the disk", sector_of(bus.disk, 20, 3) == PATTERN)
    check("carry clear, X = 0", err(cpu) is None and cpu.x == 0)
    check("no Lost Data on the way out", bus.fdc.lost_events == 0)
    check("nothing else on the disk moved",
          sum(a != b for a, b in zip(bus.disk, PRISTINE)) ==
          sum(a != b for a, b in zip(PATTERN, sector_of(PRISTINE, 20, 3))))
    bus2, cpu2 = call("ReadBlock", bus=bus, track=gt, sector=gs, buf=BUF2)
    check("and reads back the same", buf_at(bus2, BUF2) == PATTERN)

    print("VerWriteBlock")
    gt, gs = phys_to_geos(20, 4)
    bus, cpu = call("VerWriteBlock", track=gt, sector=gs, buf=BUF,
                    mem={BUF: sector_of(PRISTINE, 20, 4)})
    check("a buffer that already matches verifies with no write",
          err(cpu) is None and bus.fdc.writes == 0,
          "%d writes, err %s" % (bus.fdc.writes, err(cpu)))
    bus, cpu = call("VerWriteBlock", track=gt, sector=gs, buf=BUF,
                    mem={BUF: PATTERN})
    check("a buffer that differs is written and then verifies",
          err(cpu) is None and sector_of(bus.disk, 20, 4) == PATTERN,
          "err %s, %d writes" % (err(cpu), bus.fdc.writes))
    check("r4 is put back after the read into diskBlkBuf",
          (bus.m[r4] << 8 | bus.m[r4 + 1]) == BUF,
          "$%04X" % (bus.m[r4] << 8 | bus.m[r4 + 1]))
    check("U is preserved", cpu.u == 0xBEEF, "$%04X" % cpu.u)

    print("GetBlock / PutBlock")
    gt, gs = phys_to_geos(34, 2)
    bus, cpu = call("GetBlock", track=gt, sector=gs, buf=BUF)
    check("GetBlock reads, and sets the drive running",
          buf_at(bus, BUF) == sector_of(PRISTINE, 34, 2) and err(cpu) is None
          and bus.m[DRIVESTATUS] == 0xC0, "status $%02X" % bus.m[DRIVESTATUS])
    gt, gs = phys_to_geos(20, 5)
    bus, cpu = call("PutBlock", track=gt, sector=gs, buf=BUF,
                    mem={BUF: PATTERN})
    check("PutBlock writes and verifies",
          err(cpu) is None and sector_of(bus.disk, 20, 5) == PATTERN,
          "err %s" % err(cpu))

    print("write protect")
    gt, gs = phys_to_geos(20, 6)
    bus, cpu = call("WriteBlock", bus=Bus(write_protect=True), track=gt,
                    sector=gs, buf=BUF, mem={BUF: PATTERN})
    check("a protected disk returns WR_PR_ON", err(cpu) == WR_PR_ON, err(cpu))
    check("and keeps its data",
          sector_of(bus.disk, 20, 6) == sector_of(PRISTINE, 20, 6))
    check("it is not retried five times over",
          bus.fdc.writes == 0 and bus.fdc.seeks < 2 * 35,
          "%d seeks" % bus.fdc.seeks)

    print("the drive")
    bus, cpu = call("EnterTurbo")
    check("EnterTurbo spins the drive up and marks it running",
          bus.fdc.motor and bus.m[DRIVESTATUS] == 0xC0,
          "motor %s status $%02X" % (bus.fdc.motor, bus.m[DRIVESTATUS]))
    bus, cpu = call("ExitTurbo", bus=bus)
    check("ExitTurbo stops the motor and clears the running bit",
          not bus.fdc.motor and bus.m[DRIVESTATUS] == 0x80,
          "motor %s status $%02X" % (bus.fdc.motor, bus.m[DRIVESTATUS]))
    bus, cpu = call("PurgeTurbo", bus=bus)
    check("PurgeTurbo clears the status byte altogether",
          bus.m[DRIVESTATUS] == 0, "$%02X" % bus.m[DRIVESTATUS])
    bus, cpu = call("InitForIO")
    check("InitForIO starts the drive", bus.fdc.motor)
    bus, cpu = call("DoneWithIO", bus=bus)
    check("DoneWithIO stops it", not bus.fdc.motor)

    bus, cpu = call("NewDisk", track=18, sector=1)
    check("NewDisk homes the head and puts it on the track asked for",
          bus.fdc.head == 17 and bus.fdc.track == 17 and err(cpu) is None,
          (bus.fdc.head, bus.fdc.track, err(cpu)))
    check("and marks the drive running", bus.m[DRIVESTATUS] == 0xC0)
    bus, cpu = call("NewDisk", track=36, sector=1)
    check("NewDisk past the last track: INV_TRACK", err(cpu) == INV_TRACK,
          err(cpu))

    print("the drive is not there")
    bus = Bus()
    bus.fdc.spt = 0                      # nothing the chip looks for exists
    gt, gs = phys_to_geos(5, 1)
    bus, cpu = call("ReadBlock", bus=bus, track=gt, sector=gs, buf=BUF)
    check("a sector that can never be found comes back HDR_NOT_THERE",
          err(cpu) == HDR_NOT_THERE, err(cpu))
    check("after DK_TRIES attempts, not forever",
          bus.fdc.reads == 0 and cpu.cycles < 40 * CPU_HZ,
          "%.1f s" % (cpu.cycles / CPU_HZ))

    print("with the controller raising NMI from INTRQ")
    # On the Tandy controller INTRQ may reach NMI while DSKREG bit 7 is set,
    # which tools/wd1793.py leaves off by default because the hardware detail
    # is unsettled (see its docstring). The driver must not care either way:
    # INTRQ comes after the last byte is in A but before the loop has stored
    # it, so the NMI lands on the pending STA, and hw_init's handler is a
    # bare RTI, which returns to that STA with A intact.
    gt, gs = phys_to_geos(34, 1)
    bus, cpu = call("ReadBlock", bus=Bus(nmi=True), track=gt, sector=gs,
                    buf=BUF)
    check("the read still gets every byte", buf_at(bus, BUF) == want,
          "%d bytes differ" % sum(a != b for a, b in zip(buf_at(bus, BUF),
                                                         want)))
    check("and still reports no error", err(cpu) is None, err(cpu))
    gt, gs = phys_to_geos(20, 7)
    bus, cpu = call("WriteBlock", bus=Bus(nmi=True), track=gt, sector=gs,
                    buf=BUF, mem={BUF: PATTERN})
    check("a write survives it too",
          sector_of(bus.disk, 20, 7) == PATTERN and err(cpu) is None,
          err(cpu))

    print("several sectors in a row")
    bus = Bus()
    bus, cpu = call("InitForIO", bus=bus)
    total = 0
    for sec in range(1, 6):
        gt, gs = phys_to_geos(28, sec)
        bus, cpu = call("ReadBlock", bus=bus, track=gt, sector=gs, buf=BUF)
        if buf_at(bus, BUF) != sector_of(PRISTINE, 28, sec):
            total = -1
            break
        total += 1
    check("five sectors of the Kernal's own track read correctly", total == 5)
    check("no Lost Data over all of them", bus.fdc.lost_events == 0,
          "%d events" % bus.fdc.lost_events)
    check("the drive was spun up once, not once a sector",
          bus.fdc.seeks <= 29, "%d steps" % bus.fdc.seeks)

    double_sided()


def ds_bus(dtype):
    """The sample disk as a double-sided 40-track disk: LSN order is the
    JVC double-sided order (track 0 side 0, track 0 side 1, ...), so the
    same bytes padded out, with DD.FMT bit 0 set in LSN 0."""
    img = bytearray(PRISTINE) + bytes(40 * 2 * SPT * SECTOR - len(PRISTINE))
    img[0x10] |= 1
    bus = Bus()
    bus.disk = img
    bus.fdc = WD1793(img, tracks=40, sides=2)
    bus.m[0x848E] = dtype
    return bus


def double_sided():
    print("Double-sided drives (the Drives control panel)")
    name, out = 0x5000, 0x4000
    find = {name: b"Notepad Notes\0", 0x0C: bytes([name >> 8, name & 0xFF])}
    bus = ds_bus(2 | 4)                  # 40 tracks, double sided
    bus, cpu = call("FindFile", bus=bus, mem=find)
    check("FindFile on a double-sided disk in a DS drive", err(cpu) is None, err(cpu))
    bus, cpu = call("ReadFile", bus=bus, mem={0x04: b"\x10\x00",
                                               0x0E: bytes([out >> 8, out & 0xFF])})
    check("ReadFile gets the file back across both sides",
          err(cpu) is None and bytes(bus.m[out:out + 16]) == b"Welcome to TIGER",
          bytes(bus.m[out:out + 16]))
    check("side 1 was used (DSKREG bit 6)", bus.fdc.side1 > 0, bus.fdc.side1)
    bus = ds_bus(1)                      # DRV_SS35: cannot read it
    bus, cpu = call("FindFile", bus=bus, mem=find)
    check("a single-sided drive refuses it: INCOMPATIBLE", err(cpu) == 14, err(cpu))

    print("A 40-track disk in an 80-track drive (double stepping)")
    bus = ds_bus(3 | 4 | 8)              # 80 tracks, double sided, 3 1/2"
    bus.fdc = WD1793(bus.disk, tracks=40, sides=2, drive_tracks=80)
    bus, cpu = call("FindFile", bus=bus, mem=find)
    check("FindFile finds it", err(cpu) is None, err(cpu))
    bus, cpu = call("ReadFile", bus=bus, mem={0x04: b"\x10\x00",
                                               0x0E: bytes([out >> 8, out & 0xFF])})
    check("ReadFile reads it, every other head position",
          err(cpu) is None and bytes(bus.m[out:out + 16]) == b"Welcome to TIGER",
          (err(cpu), bytes(bus.m[out:out + 16])))
    check("the head is at twice the disk's track (it double stepped)",
          bus.fdc.track > 0 and bus.fdc.head == 2 * bus.fdc.track,
          (bus.fdc.head, bus.fdc.track))
    bus = ds_bus(3 | 4)
    img = bytearray(80 * 2 * SPT * SECTOR)  # an 80-track disk: no double step
    img[:len(bus.disk)] = bus.disk
    img[0:3] = bytes([0, (80 * 2 * SPT) >> 8, (80 * 2 * SPT) & 0xFF])  # DD.TOT
    bus.disk = img
    bus.fdc = WD1793(img, tracks=80, sides=2)
    bus, cpu = call("FindFile", bus=bus, mem=find)
    bus, cpu = call("ReadFile", bus=bus, mem={0x04: b"\x10\x00",
                                               0x0E: bytes([out >> 8, out & 0xFF])})
    check("an 80-track disk in the same drive: single steps",
          err(cpu) is None and bytes(bus.m[out:out + 16]) == b"Welcome to TIGER",
          (err(cpu), bytes(bus.m[out:out + 16])))


if __name__ == "__main__":
    main()
    print("%d checks failed" % len(fails) if fails
          else "all floppy driver tests passed")
    sys.exit(1 if fails else 0)
