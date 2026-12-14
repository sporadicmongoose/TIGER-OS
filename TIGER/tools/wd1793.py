#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""wd1793.py - the CoCo floppy controller: DSKREG ($FF40) and the WD1793.

A test-aid model, like the rest of tools/: faithful where a driver can
notice, simplified where it cannot.

Addresses (include/hw.inc): DSKREG $FF40, FDC_CMD/status $FF48,
FDC_TRK $FF49, FDC_SEC $FF4A, FDC_DAT $FF4B.

DSKREG is write only on the real Tandy controller, so a read here returns
$FF; RS-DOS keeps a shadow copy in RAM for the same reason, and a driver
that tries to read-modify-write $FF40 is a driver with a bug. Bits:
  0-2 drive select 0-2   3 motor on   4 write precompensation
  5 density (1 = double, which is what a 18 x 256 CoCo disk is)
  6 drive select 3       7 HALT enable

Timing is modelled because the driver's design depends on it. A CoCo disk
is double density (18 x 256 bytes a track only fits in MFM), so the data
rate is 250 kbit/s: a byte every 32 us, which is 28 cycles at 0.895 MHz.
A bare `LDA FDC_DAT / STA ,X+` pair is 11 of those cycles, a DRQ poll
costs about 10 more and a loop counter about 8, so the budget is real but
not hopeless - which is exactly why the controller can halt the CPU and
raise NMI at the end of the record: with HALT enabled the 6809 is frozen
until DRQ, so the transfer loop needs neither the poll nor the counter.
`halted()` reports that line and `nmi()` the end of the record. A host
that misses a byte deadline gets bytes skipped and Lost Data set, as the
chip does, so a driver that is too slow fails here the way it would fail
on the machine.

INTRQ comes two byte times after the last data byte, when the CRC has
gone by; Busy stands until then, so HALT keeps holding the CPU and the
transfer loop cannot run off the end of its buffer.

HALT is a plain gate - `HALT ENABLE and not DRQ and not INTRQ` - with no
term for whether a command is running, so arming it while the chip is
idle freezes the machine until reset. `halted()` says more about what
that costs a driver.

RS-DOS instead terminates its transfer from NMI, which the Tandy
controller raises from INTRQ. That is off by default here
(`nmi_on_intrq`, simboot's --fdc-nmi) for two reasons: which DSKREG bit
arms it differs between controllers, and at the end of a record HALT is
released and INTRQ asserted in the same instant, so whether the loop gets
to store the byte it is holding before NMI is taken is a hardware detail
this model cannot settle (it resolves it as NMI first, losing that byte).
A driver that pairs HALT with a counted loop and then polls Busy needs
none of that and is correct either way; check the NMI-terminated loop
against MAME or the real machine before relying on it.

Modelled: Restore, Seek, Step/In/Out (with and without track update),
Read Sector, Write Sector (both single and multiple), Read Address, Force
Interrupt; the track, sector and data registers; Type I and Type II
status; DRQ, INTRQ, Busy, Not Ready, Write Protect, Record Not Found,
Lost Data; rotational latency from the sector's position on the track,
step rate from the command's rate bits, and the 15 ms head settle of the
E flag.

Not modelled: the chip's Record Not Found at the end of a Read Multiple
that runs off the track (it stops cleanly on the last sector here),
CRC errors, deleted data address marks, Read/Write Track,
side selection only as DSKREG bit 6 on a double-sided image (sides=2), the write gate's exact
relationship to the first DRQ of a write (the first byte may be supplied
before DRQ, as on hardware, but the data is timed from the rotational
position either way), and the controller's NMI latch (INTRQ is exposed as
a flag for the caller to wire up as it likes).
"""

CPU_HZ = 894886
REV_CYCLES = int(CPU_HZ * 0.200)        # 300 rpm
STEP_MS = (6, 12, 20, 30)               # Type I rate bits r1 r0, 1 MHz clock
SETTLE_MS = 15                          # Type II/III E flag head settle
RNF_REVS = 5                            # index pulses searched before RNF
SECTOR = 256

# Type II / III status bits
S_BUSY, S_DRQ, S_LOST, S_CRC = 0x01, 0x02, 0x04, 0x08
S_RNF, S_WFAULT, S_WPROT, S_NOTRDY = 0x10, 0x20, 0x40, 0x80
# Type I status bits that differ
S_INDEX, S_TRK0, S_HEADLOADED, S_SEEKERR = 0x02, 0x04, 0x20, 0x10


def ms(n):
    return int(CPU_HZ * n / 1000.0)


class WD1793:
    def __init__(self, image, spt=18, tracks=35, write_protect=False,
                 trace=None, nmi_on_intrq=False, sides=1, drive_tracks=None):
        self.drives = {}                # by drive (0-2): its disk and head
        self.add_drive(0, image, sides, tracks, drive_tracks)
        self.side1 = 0
        self.spt = spt
        self.write_protect = write_protect
        self.trace = trace
        self.nmi_on_intrq = nmi_on_intrq

        self.dskreg = 0
        self.track = 0                  # track register
        self.sector = 1
        self.data = 0
        self.status = 0                 # the latched Type II/III error bits
        self.cmd = 0
        self.cmd_type = None
        self.busy = False
        self.intrq = False
        self.drq = False

        self.done_at = 0                # Type I: when busy clears
        self.intrq_at = None            # Type II: INTRQ after the CRC
        self._crc_at = None             # Type II: when the CRC has gone by
        self.first_at = 0               # Type II: when byte 0 is on the head
        self.idx = 0
        self.buf = bytearray()
        self.writing = False
        self.multiple = False
        self.reclen = SECTOR            # 6 for Read Address
        self._pending_rnf = False
        self._last_dir = 1

        self.reads = self.writes = self.seeks = 0
        self.formats = 0
        self.formatting = False
        self.order = {}                 # (head, side) -> sector order (Write Track)
        self.lost_events = 0

    # ---- helpers ----------------------------------------------------
    @property
    def motor(self):
        return bool(self.dskreg & 0x08)

    @property
    def drive_lines(self):
        """The drive select lines, as a bit per drive (0-3)."""
        return (self.dskreg & 0x07) | ((self.dskreg >> 3) & 0x08)

    @property
    def ready(self):
        return self.motor and self.drive_lines != 0

    @property
    def halt_enable(self):
        return bool(self.dskreg & 0x80)

    @property
    def byte_cycles(self):
        # 250 kbit/s MFM = 32 us a byte; FM is half the rate
        return ms(0.032) if self.dskreg & 0x20 else ms(0.064)

    def _log(self, fmt, *args):
        if self.trace:
            line = "fdc: " + (fmt % args)
            if callable(self.trace):
                self.trace(line)
            else:
                print(line)

    def _offset(self, track, sector):
        if self.sides == 2:
            side = 1 if self.dskreg & 0x40 else 0
            self.side1 += side
            return ((track * 2 + side) * self.spt + sector - 1) * SECTOR
        return (track * self.spt + sector - 1) * SECTOR

    def add_drive(self, d, image, sides=1, tracks=35, drive_tracks=None):
        """A drive: its disk (bytearray, JVC order: track 0 side 0, track 0
        side 1 ... when sides=2, side 1 by DSKREG bit 6), the disk's tracks,
        and the drive's own (80 with a 40-track disk: its tracks lie on every
        other head position, as a PC reads it), and its own head."""
        dt = drive_tracks or tracks
        if image is None:                       # an empty drive
            tracks = 40
        self.drives[d] = {"image": image, "sides": sides, "tracks": tracks,
                          "drive_tracks": dt, "head": 0,
                          "dstep": dt // tracks if dt >= 2 * tracks else 1}

    @property
    def _drv(self):
        d = 1 if self.dskreg & 0x02 else 2 if self.dskreg & 0x04 else 0
        return self.drives.get(d, self.drives[0])

    image = property(lambda self: self._drv["image"])
    sides = property(lambda self: self._drv["sides"])
    tracks = property(lambda self: self._drv["tracks"])
    drive_tracks = property(lambda self: self._drv["drive_tracks"])
    dstep = property(lambda self: self._drv["dstep"])

    @property
    def head(self):
        return self._drv["head"]

    @head.setter
    def head(self, v):
        self._drv["head"] = v

    def _side(self):
        return 1 if self.sides == 2 and self.dskreg & 0x40 else 0

    def _rotational_wait(self, now, sector):
        """Cycles until this sector's data passes under the head: its place
        on the track, as Write Track laid it out (interleave), else in order."""
        slot = REV_CYCLES // self.spt
        order = self.order.get((self.head, self._side()))
        pos = order.index(sector) if order and sector in order else sector - 1
        return (pos * slot - now % REV_CYCLES) % REV_CYCLES

    def _format(self):
        """Write Track has gone round once: find its ID fields (A1 A1 A1 FE:
        track, side, sector, size) and data fields (A1 A1 A1 FB, 256 bytes)
        and put the sectors on the image, in the order they lie."""
        b, n, i, order = self.buf, len(self.buf), 0, []
        idm, dam = bytes([0xF5, 0xF5, 0xF5, 0xFE]), bytes([0xF5, 0xF5, 0xF5, 0xFB])
        while True:
            i = b.find(idm, i)
            if i < 0 or i + 8 > n:
                break
            sec = b[i + 6]
            k = b.find(dam, i + 8)
            if k < 0 or k + 4 + SECTOR > n:
                break
            if 1 <= sec <= self.spt and self.head < self.tracks * self.dstep:
                off = self._offset(self.head // self.dstep, sec)
                self.image[off:off + SECTOR] = b[k + 4:k + 4 + SECTOR]
                order.append(sec)
            i = k + 4 + SECTOR
        self.order[(self.head, self._side())] = order
        self.formats += 1
        self._log("formatted track %d side %d: %d sectors %s", self.head,
                  self._side(), len(order), order)

    # ---- the state machine ------------------------------------------
    def _finish(self, now=0, flags=0, delay=0):
        """End the command. A data transfer raises INTRQ two byte times
        later, when the CRC has passed; an error raises it at once."""
        self.busy = False
        self.drq = False
        self.writing = False
        self._crc_at = None
        self.status |= flags
        if delay:
            self.intrq_at = now + delay
        else:
            self.intrq = True
            self.intrq_at = None

    def _sync(self, now):
        """Bring the state up to `now`. Everything is derived from the clock,
        not from how often this is called."""
        if self.intrq_at is not None and now >= self.intrq_at:
            self.intrq = True
            self.intrq_at = None
        if not self.busy:
            return
        if self.cmd_type == 1:
            if now >= self.done_at:
                self.busy = False
                self.intrq = True
            return
        if self._crc_at is not None:
            self.drq = False
            if now >= self._crc_at:
                self._crc_at = None
                self._commit(now)
            return
        if self._pending_rnf:
            if now >= self.first_at:
                self._log("record not found: track %d (track reg %d) sector %d",
                          self.head, self.track, self.sector)
                self._finish(now, S_RNF)
            return
        # Type II transfer. Bytes 0..arrived-1 have passed under the head;
        # DRQ stands while the one the host owes us is among them, and any
        # byte that went by unread is lost, as the chip loses it.
        while True:
            if now < self.first_at:
                self.drq = False
                return
            arrived = (now - self.first_at) // self.byte_cycles + 1
            if self.idx + 1 >= arrived:
                self.drq = self.idx < arrived
                return
            self.lost_events += 1
            self.status |= S_LOST
            if self.writing:
                self.buf[self.idx] = 0xFF
            self.idx += 1
            if self._end_of_record(now):
                return

    def _end_of_record(self, now):
        """Called with self.idx just past a byte; True when the data phase of
        this record is over. The chip stays Busy for the two byte times the
        CRC takes, which is what keeps a HALT-paced loop from running on."""
        if self.idx < self.reclen:
            return False
        self._crc_at = now + 2 * self.byte_cycles
        self.drq = False
        return True

    def _commit(self, now):
        """The CRC has gone by: the record is done."""
        if self.formatting:
            self.formatting = False
            self._format()
            self._finish(now)
            return
        if self.writing:
            off = self._offset(self.head, self.sector)
            self.image[off:off + SECTOR] = self.buf
            self.writes += 1
            self._log("wrote track %d sector %d", self.head, self.sector)
        elif self.reclen == SECTOR:
            self.reads += 1
        if self.multiple and self.sector < self.spt:
            self.sector += 1
            self._start_record(now)
        else:
            self._finish(now)

    def _start_record(self, now):
        """Set up one sector's transfer, or start the search that ends in
        Record Not Found. The ID field on the disk carries the physical
        track, and the chip compares it with the track register, so a driver
        that forgets to seek is caught here."""
        self.idx = 0
        self.drq = False
        self._crc_at = None
        self.reclen = SECTOR
        if self.image is None:                   # an empty drive: no index
            self._pending_rnf = True             #   pulses, so the chip never
            self.buf = bytearray(SECTOR)         #   gives up (HALT for good)
            self.first_at = float("inf")
            return
        on = self.head % self.dstep == 0         # over a recorded track?
        dtrk = self.head // self.dstep
        bad = (not 1 <= self.sector <= self.spt or not on
               or dtrk >= self.tracks or self.track != dtrk)
        self._pending_rnf = bad
        if bad:
            self.buf = bytearray(SECTOR)
            self.first_at = now + RNF_REVS * REV_CYCLES
            return
        off = self._offset(dtrk, self.sector)
        self.buf = (bytearray(SECTOR) if self.writing
                    else bytearray(self.image[off:off + SECTOR]))
        self.first_at = now + self._rotational_wait(now, self.sector)

    # ---- the bus ----------------------------------------------------
    def dskreg_read(self):
        return 0xFF                     # write only on the real controller

    def dskreg_write(self, v, now):
        self._sync(now)
        if v != self.dskreg:
            sel = (v & 0x07) | ((v >> 3) & 0x08)
            who = ("none" if not sel else
                   ",".join(str(d) for d in range(4) if sel & (1 << d)))
            self._log("DSKREG $%02X (drive %s, motor %s, %s density, HALT %s)",
                      v, who, "on" if v & 8 else "off",
                      "double" if v & 0x20 else "single",
                      "on" if v & 0x80 else "off")
        self.dskreg = v

    def read(self, reg, now):
        self._sync(now)
        if reg == 0:                    # $FF48 status
            self.intrq = False
            return self._status(now)
        if reg == 1:
            return self.track
        if reg == 2:
            return self.sector
        return self._read_data(now)

    def write(self, reg, v, now):
        self._sync(now)
        if reg == 0:
            self._command(v, now)
        elif reg == 1:
            self.track = v
        elif reg == 2:
            self.sector = v
        else:
            self._write_data(v, now)

    def _status(self, now):
        if self.cmd_type == 1 or self.cmd_type is None:
            s = 0
            if self.busy:
                s |= S_BUSY
            if self.head == 0:
                s |= S_TRK0
            if now % REV_CYCLES < ms(2) and self.image is not None:
                s |= S_INDEX                    # (no disk: no index pulses)
            if self.motor:
                s |= S_HEADLOADED
            if self.write_protect:
                s |= S_WPROT
            if not self.ready:
                s |= S_NOTRDY
            return s | (self.status & S_SEEKERR)
        s = self.status
        if self.busy:
            s |= S_BUSY
        if self.drq:
            s |= S_DRQ
        if not self.ready:
            s |= S_NOTRDY
        return s

    def _read_data(self, now):
        if not self.busy or self.writing:
            return self.data
        if self._pending_rnf:
            return 0xFF
        if not self.drq:
            self.status |= S_LOST       # read without DRQ: nothing is there
            self.lost_events += 1
            return 0xFF
        self.data = self.buf[self.idx]
        self.idx += 1
        self.drq = False
        self._end_of_record(now)
        return self.data

    def _write_data(self, v, now):
        self.data = v
        if not self.busy or not self.writing:
            return
        if self._pending_rnf:
            return
        if not self.drq and self.idx > 0:
            self.status |= S_LOST
            self.lost_events += 1
            return
        self.buf[self.idx] = v          # the first byte may precede DRQ
        self.idx += 1
        self.drq = False
        self._end_of_record(now)

    def _command(self, v, now):
        self.cmd = v
        hi = v >> 4
        if hi == 0x0D:                  # force interrupt
            self._log("force interrupt $%02X", v)
            self.busy = False
            self.drq = False
            self.writing = False
            self.cmd_type = 1
            self.status &= ~(S_BUSY | S_DRQ)
            self.intrq_at = None
            if v & 0x0F:
                self.intrq = True
            return
        if hi <= 0x07:                  # Type I
            self.cmd_type = 1
            self.status = 0
            self.intrq = False
            rate = ms(STEP_MS[v & 3])
            if hi <= 0x01:
                target = 0 if hi == 0 else self.data
                steps = abs(target - self.head)
                self._log("%s to track %d (from %d)",
                          "restore" if hi == 0 else "seek", target, self.head)
                self.head = max(0, min(target, self.drive_tracks - 1))
                self.track = 0 if hi == 0 else self.data
            else:
                direction = {0x02: 0, 0x03: 0, 0x04: 1, 0x05: 1,
                             0x06: -1, 0x07: -1}[hi]
                if direction == 0:
                    direction = getattr(self, "_last_dir", 1)
                self._last_dir = direction
                self.head = max(0, min(self.head + direction, self.drive_tracks - 1))
                if v & 0x10:            # u: update the track register
                    self.track = (self.track + direction) & 0xFF
                steps = 1
                self._log("step %s to track %d%s",
                          "in" if direction > 0 else "out", self.head,
                          " (track reg %d)" % self.track if v & 0x10 else "")
            self.seeks += steps
            self.busy = True
            self.done_at = now + max(steps, 1) * rate
            if v & 0x04:                # V: verify after the seek
                self.done_at += ms(SETTLE_MS)
            return
        if hi in (0x08, 0x09, 0x0A, 0x0B, 0x0C):
            self.cmd_type = 2
            self.status = 0
            self.intrq = False
            self.drq = False
            if not self.ready:
                self._log("command $%02X with the drive not ready", v)
                self._finish(now)
                return
            self.writing = hi in (0x0A, 0x0B)
            if self.writing and self.write_protect:
                self._log("write to a protected disk")
                self._finish(now, S_WPROT)
                return
            if hi == 0x0C:              # read address: give the ID field
                self.multiple = False
                self.writing = False
                self.buf = bytearray([self.head, 0, self.sector, 1, 0, 0])
                self.sector = self.head
                self.idx = 0
                self.reclen = len(self.buf)
                self.busy = True
                self._pending_rnf = False
                self.first_at = now + self._rotational_wait(now, 1)
                self._log("read address, track %d", self.head)
                return
            self.multiple = bool(hi in (0x09, 0x0B))
            self.busy = True
            self._log("%s track %d side %d sector %d%s",
                      "write" if self.writing else "read", self.head,
                      1 if self.dskreg & 0x40 else 0,
                      self.sector, " (multiple)" if self.multiple else "")
            start = now + (ms(SETTLE_MS) if v & 0x04 else 0)
            self._start_record(start)
            return
        if hi == 0x0F:                  # write track (formatting)
            self.cmd_type = 2
            self.status = 0
            self.intrq = False
            self.drq = False
            if not self.ready:
                self._finish(now)
                return
            if self.write_protect:
                self._finish(now, S_WPROT)
                return
            self.writing = self.formatting = True
            self.multiple = False
            self.reclen = REV_CYCLES // self.byte_cycles    # one revolution
            self.buf = bytearray(self.reclen)
            self.idx = 0
            self._pending_rnf = False
            self.busy = True
            start = now + (ms(SETTLE_MS) if v & 0x04 else 0)
            self.first_at = start + (-start) % REV_CYCLES   # from the index
            self._log("write track %d", self.head)
            return
        self._log("unsupported command $%02X", v)
        self.cmd_type = 2
        self._finish(now, S_RNF)

    # ---- for the caller ---------------------------------------------
    def halted(self, now):
        """The controller's HALT line, as the circuit computes it:

            HALT = HALT ENABLE and not DRQ and not INTRQ

        and nothing else. In particular there is no "a command is running"
        term, so DSKREG bit 7 set with the chip idle freezes the CPU for
        good - it cannot even reach the instruction that would issue the
        command, and only a reset (which clears DSKREG) gets the machine
        back. A driver must therefore write the command FIRST and arm HALT
        after it, and must drop HALT before it reads the status register,
        since that read clears INTRQ and would re-assert HALT.

        This was modelled as "halted only while a Type II command is busy"
        until 2026-10-29, which is a software-level abstraction rather than
        the gate, and it let kernal/disk.asm arm HALT three instructions
        before issuing its command. That ran fine here and froze the real
        machine. The plain gate is also the conservative choice: a driver
        that satisfies it is correct on a controller that happens to gate
        on Busy as well, so nothing is lost by being strict."""
        # the cheap test first: this is asked before every instruction
        if not self.halt_enable:
            return False
        self._sync(now)
        return not self.drq and not self.intrq

    def nmi(self, now):
        """The controller's NMI line: INTRQ, armed by DSKREG's HALT ENABLE.
        Off unless the model was built with nmi_on_intrq; see the module
        docstring for why."""
        self._sync(now)
        return bool(self.nmi_on_intrq and self.intrq and self.halt_enable)

    def tick(self, now):
        """Let a finished command or a Record Not Found land without the host
        touching a register; call it from the run loop."""
        if self.busy or self.intrq_at is not None:
            self._sync(now)

    def reset(self, now):
        """The reset line: DSKREG is cleared (motor off, HALT disabled) and
        the chip performs a Restore."""
        self._log("reset")
        self.dskreg = 0
        self.busy = False
        self.drq = False
        self.intrq = False
        self.writing = False
        self._pending_rnf = False
        self.intrq_at = None
        self._crc_at = None
        self.cmd_type = None
        self.status = 0
        self.head = self.track = 0
        self.sector = 1

    def summary(self):
        return ("FDC: %d sector reads, %d sector writes, %d steps, "
                "%d lost-data events%s" % (self.reads, self.writes, self.seeks,
                                           self.lost_events,
                                           ", %d tracks formatted" % self.formats
                                           if self.formats else ""))
