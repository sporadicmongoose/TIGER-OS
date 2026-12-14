#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_dw.py - the DriveWire bit banger (kernal/dwdisk.asm, DW=1, 0.537)
against a model of the serial line, cycle by cycle.

The Kernal built with -DDW=1 (build/coco2/kernaldw.img, 0.543: the Kernal and drivers/dw.asm) runs in the 6809
simulator. Its writes to $FF20 (bit 1, the line out) are decoded as a UART
would at 57,600 bps from the CPU's cycle count (0.894886 MHz); a server
answers on $FF22 (bit 0) at its own rate, its bytes back to back with one
stop bit (a FujiNet's or a DriveWire server's UART). A read and a write of
a sector go through dk_rw: the command, the 256 bytes, the checksum and the
status must all come through, with the server's clock off by up to +-1.5%,
its first byte at any phase, and pauses between its bytes."""
import os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
B = os.path.join(HERE, "..", "build", "coco2")
SYM = {}
for line in open(B + "/kernal.lst", errors="replace").readlines() + \
        open(B + "/dw.lst", errors="replace").readlines():   # (0.543: the driver apart)
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]+\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m and m.group(2) not in SYM:         # (code only: a line left out by
        SYM[m.group(2)] = int(m.group(1), 16)  # ifdef has an address, no bytes)
    m = re.match(r"^\s+([0-9A-F]{4})\s+\([^)]*\):\d+\s+(\w+)\s+equ\b", line)
    if m and m.group(2) not in SYM:
        SYM[m.group(2)] = int(m.group(1), 16)
CLK = 894886.0


class Line:
    """The serial line both ways, and a DriveWire server on its far end."""
    def __init__(self, disk, srv_err=0.0, gap=0, delay=3000, rnd=None, crc_once=False):
        self.disk = disk
        self.tbit = CLK / 57600                 # the CoCo's sender is cycle-timed;
        self.sbit = CLK / (57600 * (1 + srv_err))  # the server's UART its own
        self.gap, self.delay, self.rnd = gap, delay, rnd or random.Random(1)
        self.tx = [(-1e9, 1)]                   # (cycle, level) the CoCo wrote
        self.ti = 0                             # decoder: next write to look at
        self.got = []                           # bytes the server received
        self.frames = []                        # (start cycle, byte) it sends
        self.state, self.need = "cmd", 5
        self.crc_once = crc_once
        self.log = []

    def level_tx(self, t):
        lv = 1
        for (tw, v) in self.tx:                 # (short lists: fine for a test)
            if tw <= t:
                lv = v
            else:
                break
        return lv

    def decode(self, now):                      # the server's UART: every frame
        while True:                             #   whose stop bit is past
            k = self.ti
            while k < len(self.tx) and not (self.tx[k][1] == 0 and self.tx[k - 1][1] == 1):
                k += 1
            if k >= len(self.tx):
                return
            te = self.tx[k][0]
            if now < te + 9.5 * self.tbit + 1:
                return
            b = 0
            for i in range(8):
                b |= self.level_tx(te + (1.5 + i) * self.tbit) << i
            if not self.level_tx(te + 9.5 * self.tbit):
                raise SystemExit("framing error in the CoCo's byte %d" % len(self.got))
            # the next frame starts after this stop bit
            k2 = k + 1
            while k2 < len(self.tx) and self.tx[k2][0] < te + 9.5 * self.tbit:
                k2 += 1
            self.ti = k2
            self.got.append(b)
            self.received(b, te + 10 * self.tbit)

    def send(self, data, t0):
        t = t0
        for b in data:
            self.frames.append((t, b))
            t += 10 * self.sbit + (self.rnd.uniform(0, self.gap) if self.gap else 0)

    def received(self, b, t):
        self.need -= 1
        if self.need:
            return
        g = self.got
        if self.state == "cmd":
            op, drv, lsn = g[-5], g[-4], g[-3] << 16 | g[-2] << 8 | g[-1]
            self.op, self.lsn = op, lsn
            if op in (0xD2, 0xF2):
                self.sec = self.disk[lsn * 256:lsn * 256 + 256]
                self.send(self.sec, t + self.delay + self.rnd.uniform(0, 20))
                self.state, self.need = "rsum", 2
            elif op in (0x57, 0x77):
                self.state, self.need = "wdata", 258
            else:
                raise SystemExit("unknown op %02X" % op)
            self.log.append((op, lsn))
        elif self.state == "rsum":
            ck = g[-2] << 8 | g[-1]
            ok = ck == sum(self.sec) & 0xFFFF
            st = 0 if ok else 0xF3
            if self.crc_once and ok:
                st, self.crc_once = 0xF3, False
            self.send([st], t + 500 + self.rnd.uniform(0, 20))
            self.state, self.need = "cmd", 5
        elif self.state == "wdata":
            data = bytes(g[-258:-2])
            ck = g[-2] << 8 | g[-1]
            ok = ck == sum(data) & 0xFFFF
            st = 0 if ok else 0xF3
            if ok:
                self.disk[self.lsn * 256:self.lsn * 256 + 256] = data
            if self.crc_once and ok:
                st, self.crc_once = 0xF3, False
            self.send([st], t + 800 + self.rnd.uniform(0, 20))
            self.state, self.need = "cmd", 5

    def level_rx(self, t):
        for (ts, b) in self.frames[-300:]:
            if ts <= t < ts + 10 * self.sbit:
                i = int((t - ts) / self.sbit)
                return 0 if i == 0 else (1 if i == 9 else (b >> (i - 1)) & 1)
        return 1


class Bus:
    def __init__(self, line):
        self.m = bytearray(65536)
        img = open(B + "/kernaldw.img", "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.line, self.cpu = line, None

    def read(self, a):
        if a == 0xFF22:
            t = self.cpu.cycles - 1             # (a direct read: its last cycle)
            self.line.decode(t)
            return (self.m[a] & 0xFE) | self.line.level_rx(t)
        return self.m[a]

    def write(self, a, v):
        if a == 0xFF20:
            t = self.cpu.cycles - 1
            lv = (v >> 1) & 1
            if lv != self.line.tx[-1][1]:
                self.line.tx.append((t, lv))
        self.m[a] = v


def call(bus, name, max_steps=4000000):
    cpu = CPU(bus)
    bus.cpu = cpu
    cpu.dp, cpu.s = 0, 0x03FE
    bus.m[0x3FE], bus.m[0x3FF] = 0xDE, 0xAD
    cpu.pc = SYM[name]
    for _ in range(max_steps):
        if cpu.pc == 0xDEAD:
            return cpu
        cpu.step()
    raise SystemExit(name + " did not return")


def rw(disk, lsn, buf, write, **kw):
    line = Line(disk, **kw)
    bus = Bus(line)
    bus.m[0x0148] = 0                           # curDrive: A
    bus.m[0xFF20] = 0xFE
    bus.m[SYM["dv_lsn"]:SYM["dv_lsn"] + 2] = lsn.to_bytes(2, "big")
    bus.m[SYM["dk_wr"]] = 1 if write else 0
    bus.m[0x08:0x0A] = (0x4000).to_bytes(2, "big")   # r4: the buffer
    bus.m[0x4000:0x4100] = buf
    line.decode(0)
    cpu = call(bus, "dk_rw")
    line.decode(cpu.cycles + 10000)
    err = cpu.x if cpu.cc & 1 else 0
    return bytes(bus.m[0x4000:0x4100]), err, line, cpu


FAIL = []
def check(label, ok):
    print(f"  {label:<60} {'ok' if ok else 'FAIL'}")
    if not ok:
        FAIL.append(label)


rnd = random.Random(537)
disk = bytearray(rnd.randrange(256) for _ in range(256 * 20))
print("DriveWire bit banger, 57,600 bps on a CoCo 2 (kernaldw.img)")
n = 0
for err in (0.0, -0.015, -0.01, -0.005, 0.005, 0.01, 0.015):
    for trial in range(3):
        lsn = rnd.randrange(20)
        data, e, line, cpu = rw(disk, lsn, bytes(256), False, srv_err=err,
                                delay=rnd.randrange(800, 60000), rnd=random.Random(trial))
        ok = e == 0 and data == bytes(disk[lsn * 256:lsn * 256 + 256]) and line.log == [(0xD2, lsn)]
        n += ok
        if not ok:
            print(f"    read LSN {lsn}, server {err*100:+.1f}%: error {e}, ops {line.log}")
check(f"reads, server clock off by 0 to +-1.5% ({n} of 21)", n == 21)
data, e, line, cpu = rw(disk, 7, bytes(256), False, gap=40, rnd=random.Random(9))
check("a read with pauses (0-40 cycles) between the server's bytes",
      e == 0 and data == bytes(disk[7 * 256:8 * 256]))
print(f"    ({cpu.cycles / CLK * 1000:.0f} ms for a sector read)")
data, e, line, cpu = rw(disk, 3, bytes(256), False, crc_once=True)
check("a checksum error answered by REREADEX", e == 0 and [o for o, _ in line.log] == [0xD2, 0xF2]
      and data == bytes(disk[3 * 256:4 * 256]))
new = bytes(rnd.randrange(256) for _ in range(256))
n = 0
for err in (0.0, -0.015, 0.015):
    d2 = bytearray(disk)
    _, e, line, cpu = rw(d2, 11, new, True, srv_err=err)
    n += e == 0 and bytes(d2[11 * 256:12 * 256]) == new and line.log == [(0x57, 11)]
check(f"writes, the server's UART at 0 and +-1.5% ({n} of 3)", n == 3)
print(f"    ({cpu.cycles / CLK * 1000:.0f} ms for a sector written)")
d2 = bytearray(disk)
_, e, line, cpu = rw(d2, 5, new, True, crc_once=True)
check("a write's checksum error answered by REWRITE", e == 0 and [o for o, _ in line.log] == [0x57, 0x77]
      and bytes(d2[5 * 256:6 * 256]) == new)
print()
if FAIL:
    sys.exit("FAILED: " + ", ".join(FAIL))
print("all DriveWire bit banger tests passed")
