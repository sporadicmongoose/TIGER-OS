#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-3.0-or-later
# (a transcription of VCC's FD502/wd1793.cpp (GPL-3.0))
"""vccfdc.py - VCC's FD-502 controller model, for testing TIGER's floppy
driver against it (0.654; 2026-11-17: TIGER never booted in VCC
with its FD-502, only with a controller ported from XRoar).

A transcription of the parts of VCC's FD502/wd1793.cpp (github.com/VCCE/VCC)
that the driver meets, kept to VCC's own rules even where a WD1793 differs:

- PingFdc() runs once a scan line (57 cycles here); the command steps there.
- HALT is not modelled: DRQ is up from the command on, data always ready.
- A sector read or write ends only on one more access of the data register
  after the last byte (Disk BASIC's NMI-ended loop makes one). Otherwise,
  5 scan lines (WAITTIME) after the last access the model makes that access
  itself, with Lost Data: the status then says LOSTDATA (a write is written).
- The index pulse shows in the status only while the motor runs and no
  Type II/III command is in progress.
- INTRQ is an NMI when DSKREG's density bit is set (CommandDone).

The interface is tools/wd1793.py's (for tools/test_disk.py's Bus): read,
write, dskreg_read, dskreg_write, tick, halted, nmi, busy, intrq_at, head,
track, lost_events, summary. One drive, a JVC image of 35 x 18 x 256.
"""

LINE = 57                                   # cycles a scan line
WAITTIME = 5
STEPTIME, SETTLETIME = 15, 10
INDEXTIME = 262 * 60 // 5
IDLE = 255
READY, BUSY, DRQ, INDEXPULSE, TRACK_ZERO, LOSTDATA = 0, 1, 2, 2, 4, 4
RECNOTFOUND, WRITEPROTECT = 0x10, 0x40
STEPTIMES = (6, 12, 20, 30)


class VccFD502:
    def __init__(self, image, spt=18, tracks=35, write_protect=False,
                 nmi_on_intrq=False):
        self.disk = image
        self.spt, self.tracks = spt, tracks
        self.wp = write_protect
        self.status = READY
        self.data = self.trk = self.sec = 0
        self.cmd = IDLE
        self.motor = False
        self.drive = None
        self.ienable = False
        self.head = 0
        self.exec_wait = 0
        self.io_wait = 0
        self.lost_flag = False
        self.buf = b""
        self.bidx = 0
        self.bsize = 0
        self.writing = False
        self.step_ms = 6
        self.step_dir = 1
        self.index_counter = 0
        self.index_pulse = False
        self.lines = 0
        self._nmi = False
        self.intrq_at = None
        self.lost_events = 0
        self.reads = self.writes = 0

    # --- the harness's view
    @property
    def busy(self):
        return self.motor or self.cmd != IDLE

    @property
    def track(self):
        return self.trk

    def halted(self, now):
        return False                         # VCC has no HALT

    def nmi(self, now):
        n, self._nmi = self._nmi, False
        return n

    def summary(self):
        return "VCC FD-502: %d sector reads, %d writes, %d lost-data" % (
            self.reads, self.writes, self.lost_events)

    def dskreg_read(self):
        return 0                             # "can't be read"

    def dskreg_write(self, v, now):
        self.tick(now)
        self.drive = None
        for d in range(3):
            if v & (1 << d):
                self.drive = d
        side = bool(v & 0x40)
        if side and self.drive is None:
            self.drive = 3
        self.motor = bool(v & 0x08)
        self.ienable = bool(v & 0x20)

    def _ok(self):
        return self.drive == 0               # the one image, drive 0

    # --- registers
    def read(self, reg, now):
        self.tick(now)
        if reg == 0:
            return self.status
        if reg == 1:
            return self.trk
        if reg == 2:
            return self.sec
        if self.cmd == IDLE:
            return self.data
        return self._get_byte()

    def write(self, reg, v, now):
        self.tick(now)
        if reg == 0:
            self._dispatch(v)
        elif reg == 1:
            self.trk = v
        elif reg == 2:
            self.sec = v
        elif self.cmd == IDLE:
            self.data = v
        else:
            self._put_byte(v)

    # --- commands
    def _done(self):
        if self.ienable:
            self._nmi = True
        self.bsize = 0
        self.cmd = IDLE

    def _dispatch(self, v):
        c = v >> 4
        if self.cmd != IDLE and c != 13:
            return
        self.cmd = c
        if c <= 7:
            self.step_ms = STEPTIMES[v & 3]
            self.exec_wait = SETTLETIME + STEPTIME * self.step_ms
            self.status = BUSY
            if c == 1:
                self.trk = self.data
                self.step_dir = 0 if self.head > self.data else 1
        elif c in (8, 9):
            self.bidx = 0
            self.bsize = 0
            self.status = BUSY | DRQ
            self.exec_wait = 1
            self.io_wait = 0
            self.writing = False
        elif c in (10, 11):
            self.bidx = 0
            self.bsize = 0
            self.status = BUSY
            self.exec_wait = 5
            self.io_wait = 0
            self.writing = True
        elif c == 13:
            self.cmd = IDLE
            self.bsize = 0
            self.status = READY
            self.exec_wait = 1
            if v & 15:
                self._nmi = True
        else:
            raise NotImplementedError("VCC model: command $%02X" % v)

    def _offset(self):
        return (self.head * self.spt + self.sec - 1) * 256

    def _get_byte(self):
        if self.bsize == 0:
            if (self._ok() and self.trk == self.head and
                    1 <= self.sec <= self.spt):
                o = self._offset()
                self.buf = bytes(self.disk[o:o + 256])
                self.bsize = 256
                self.reads += 1
        if self.bsize == 0:
            self._done()
            self.status = RECNOTFOUND
            return 0
        if self.bidx < self.bsize:
            b = self.buf[self.bidx]
            self.bidx += 1
            self.status = BUSY | DRQ
            self.io_wait = 0
            return b
        self.status = READY
        self._done()
        if self.lost_flag:
            self.status = LOSTDATA
            self.lost_flag = False
        self.sec += 1
        return 0

    def _put_byte(self, v):
        if self.bsize == 0:
            self.bsize = 256
            if (not self._ok() or self.trk != self.head or
                    self.sec > self.spt):
                self.status = RECNOTFOUND
                self._done()
                return
            self.buf = bytearray(256)
        if self.bidx >= self.bsize:
            if self.wp:
                self.status = WRITEPROTECT
            else:
                o = self._offset()
                self.disk[o:o + 256] = self.buf
                self.writes += 1
                self.status = READY
                if self.lost_flag:
                    self.status = LOSTDATA
            self.lost_flag = False
            self._done()
            self.sec += 1
            return
        self.buf[self.bidx] = v
        self.bidx += 1
        self.status = BUSY | DRQ
        self.io_wait = 0

    # --- PingFdc, once a scan line
    def tick(self, now):
        target = now // LINE
        while self.lines < target:
            self.lines += 1
            self._ping()

    def _ping(self):
        if not self.motor:
            return
        self.index_counter += 1
        if self.index_counter > INDEXTIME - 30:
            self.index_pulse = True
        if self.index_counter > INDEXTIME:
            self.index_pulse = False
            self.index_counter = 0
        if (self.cmd <= 7 or self.cmd == IDLE) and self._ok():
            if self.index_pulse:
                self.status |= INDEXPULSE
            else:
                self.status &= ~INDEXPULSE
        if self.cmd == IDLE:
            return
        self.exec_wait -= 1
        if self.exec_wait > 0:
            return
        self.exec_wait = 1
        self.io_wait += 1
        c = self.cmd
        if c == 0:
            if self.head:
                self.head -= 1
                self.exec_wait = STEPTIME * self.step_ms
            else:
                self.trk = 0
                self.status = READY | TRACK_ZERO
                if self.wp:
                    self.status |= WRITEPROTECT
                self._done()
        elif c == 1:
            if self.head != self.data:
                self.head += 1 if self.step_dir else -1
                self.exec_wait = STEPTIME * self.step_ms
            else:
                self.head = self.trk
                self.status = READY
                if self.head == 0:
                    self.status |= TRACK_ZERO
                if self.wp:
                    self.status |= WRITEPROTECT
                self._done()
        elif c in (4, 5):
            self.step_dir = 1
            self.head += 1
            if c & 1:
                self.trk += 1
            self.status = READY
            self._done()
        elif c in (6, 7):
            self.step_dir = 0
            self.head = max(0, self.head - 1)
            if c & 1:
                self.trk -= 1
            self.status = READY
            self._done()
        elif c in (8, 9):
            if self.io_wait > WAITTIME:
                self.lost_flag = True
                self.lost_events += 1
                self._get_byte()
        elif c in (10, 11):
            self.status |= DRQ
            if self.io_wait > WAITTIME:
                self.lost_flag = True
                self.lost_events += 1
                self._put_byte(0)
