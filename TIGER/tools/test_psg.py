#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_psg.py - RAM0, the CoCoPSG's RAM disk (drivers/psgram.asm, 0.746),
over the built Kernal, against a model of the hardware:

  - the SAM's map type ($FFDE ROM mode, $FFDF all-RAM): in ROM mode a read of
    $C000-$FEFF is the cartridge's (the selected CTS slot) and a write there
    reaches the cartridge, not the RAM under it; in all-RAM mode a write
    there reaches the RAM and, as a '783 SAM still selects the cartridge,
    the cartridge too (so the PSG's writes must be off then);
  - a Multi-Pak ($FF7F: CTS bits 4-5, SCS bits 0-1) with the PSG in slot 2
    and the floppy controller in slot 4 (its sector and track registers
    answer at $FF5A and $FF5D, its ROM is Disk BASIC's);
  - the PSG: bank register 0 at $FF5A (bit 7 the RAM, bits 0-5 the bank),
    control at $FF5D (bit 3 writes allowed), 512K of RAM.

Checked: the slot found and the controller's registers left as they were;
the empty volume written (an RBF volume, tools/rbf.py reads it: RAM0, its
.swap); a sector written from $8000 (hidden in ROM mode) and read back;
past the volume INV_TRACK; no PSG: DEV_NOT_FOUND; afterwards all-RAM mode,
the Multi-Pak's selection, interrupts and the PSG's writes off."""
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
import rbf                                                   # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
STACK_TOP, DONE, BASE = 0x0400, 0xDEAD, 0x7000
DRK_PSG = 0x80
PSG_SLOT, FDC_SLOT = 1, 3

syms = {}
for line in open(os.path.join(BUILD, "dvsyms.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)
for line in [l for f in (os.path.join(BUILD, "geosvars.inc"), os.path.join(HERE, "..", "include", "memmap.inc")) for l in open(f)]:
    m = re.match(r"(curDrive|driveType|diskBlkBuf)\s+equ\s+\$([0-9A-F]+)", line)
    if m:
        syms[m.group(1)] = int(m.group(2), 16)

fails = []


def check(name, ok, detail=""):
    print("  %-56s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


class Bus:
    def __init__(self, psg=True):
        self.m = bytearray(65536)
        img = open(os.path.join(BUILD, "kernal.img"), "rb").read()
        self.m[0x9500:0x9500 + len(img)] = img
        self.cpu = CPU(self)
        self.ty = 1                         # all-RAM (TIGER's)
        self.mpi = (FDC_SLOT << 4) | FDC_SLOT
        self.psg = psg
        self.sram = bytearray(0x80000)
        self.bank = 0
        self.ctrl = 0
        self.fdc_sec, self.fdc_trk = 0x07, 0x22
        self.stray = 0                      # PSG writes while all-RAM

    def scs(self):
        return self.mpi & 3

    def cts(self):
        return (self.mpi >> 4) & 3

    def psg_addr(self, a):
        return ((self.bank & 0x3F) << 13) | (a & 0x1FFF)

    def read(self, a):
        if a == 0xFF7F:
            return self.mpi
        if a in (0xFF5A, 0xFF5D):
            if self.scs() == PSG_SLOT and self.psg:
                return self.bank if a == 0xFF5A else 0   # (control: write only)
            if self.scs() == FDC_SLOT:
                return self.fdc_sec if a == 0xFF5A else self.fdc_trk
            return 0xFF
        if 0xC000 <= a <= 0xFEFF and not self.ty:
            if self.cts() == PSG_SLOT and self.psg:
                if a < 0xE000 and self.bank & 0x80:
                    return self.sram[self.psg_addr(a)]
                return 0xFF
            if self.cts() == FDC_SLOT:
                return 0x44                 # Disk BASIC's ROM
            return 0xFF
        return self.m[a]

    def write(self, a, v):
        v &= 0xFF
        if a == 0xFFDE:
            self.ty = 0
            return
        if a == 0xFFDF:
            self.ty = 1
            return
        if a == 0xFF7F:
            self.mpi = v
            return
        if a in (0xFF5A, 0xFF5D):
            if self.scs() == PSG_SLOT and self.psg:
                if a == 0xFF5A:
                    self.bank = v
                else:
                    self.ctrl = v
            elif self.scs() == FDC_SLOT:
                if a == 0xFF5A:
                    self.fdc_sec = v
                else:
                    self.fdc_trk = v
            return
        if 0xC000 <= a <= 0xFEFF:
            if (self.cts() == PSG_SLOT and self.psg and self.ctrl & 8
                    and a < 0xE000 and self.bank & 0x80):
                self.sram[self.psg_addr(a)] = v
                if self.ty:
                    self.stray += 1
            if not self.ty:
                return                      # (no RAM write in ROM mode)
        self.m[a] = v

    def call(self, pc, steps=3000000):
        c = self.cpu
        c.dp, c.s = 0, STACK_TOP - 2
        self.m[c.s], self.m[c.s + 1] = DONE >> 8, DONE & 0xFF
        c.pc, c.cc = pc, 0x00               # (interrupts on: put back after)
        for _ in range(steps):
            if c.pc == DONE:
                return c
            c.step()
        raise RuntimeError("did not return")


def load(bus):
    mod = open(os.path.join(BUILD, "psgdrv.mod"), "rb").read()
    bus.m[BASE:BASE + len(mod)] = mod
    exp = (mod[9] << 8) | mod[10]
    head = BASE + ((mod[exp] << 8) | mod[exp + 1])
    bus.m[syms["xc_wdk"]] = 0x39                # (the cache: nothing to forget)
    dt = syms["driveType"]
    bus.m[dt:dt + 4] = bytes([0x0F, 0x01, DRK_PSG | 3, 0])
    bus.m[syms["curDrive"]] = 2
    return head


def rw(bus, head, lsn, buf, write):
    bus.m[syms["dv_lsn"]], bus.m[syms["dv_lsn"] + 1] = lsn >> 8, lsn & 0xFF
    al = syms["dv_alsn"]                        # (0.747: as the Kernal's dk_rw
    bus.m[al:al + 3] = bytes([0, lsn >> 8, lsn & 0xFF])   #   sets it, partition 0)
    bus.m[syms["dk_wr"]] = 1 if write else 0
    bus.m[0x08], bus.m[0x09] = buf >> 8, buf & 0xFF   # r4
    c = bus.call(head + 4 * 3)
    return c.cc & 1, c.x, c.cc


def main():
    bus = Bus()
    head = load(bus)
    c = bus.call(head)                          # DV_INIT
    after = (bus.ty, bus.mpi, bus.ctrl & 8, c.cc & 0x50)
    check("start-up: all-RAM, Multi-Pak, writes off, interrupts", after == (1, 0x33, 0, 0), after)
    check("start-up: the controller's registers untouched", (bus.fdc_sec, bus.fdc_trk) == (0x07, 0x22),
          (hex(bus.fdc_sec), hex(bus.fdc_trk)))
    vol = bytes(bus.sram[:2034 * 256])
    with tempfile.NamedTemporaryFile(suffix=".dsk", delete=False) as f:
        f.write(vol)
    try:
        d = rbf.Disk(f.name)
        names = [n for n, _ in d.dir(d.lookup(""))] if hasattr(d, "lookup") else []
        info = d.info()
        check("the empty volume: RAM0, 2034 sectors, .swap",
              info.get("DD.NAM volume name") == "RAM0" and info.get("DD.TOT total sectors") == 2034
              and ".swap" in names, (info.get("DD.NAM volume name"), names))
    finally:
        os.unlink(f.name)

    dbb = syms["diskBlkBuf"]
    pat = bytes((i * 7 + 3) & 0xFF for i in range(256))
    bus.m[dbb:dbb + 256] = pat
    cy, x, cc = rw(bus, head, 1500, dbb, True)
    check("write LSN 1500 from $8000", not cy and bytes(bus.sram[1500 * 256:1501 * 256]) == pat, (cy, x))
    bus.m[0x3000:0x3100] = bytes(256)
    cy, x, cc = rw(bus, head, 1500, 0x3000, False)
    check("read it back to $3000", not cy and bytes(bus.m[0x3000:0x3100]) == pat, (cy, x))
    cy, x, cc = rw(bus, head, 0x7F2, 0x3000, False)
    check("LSN 2034 (past the volume): INV_TRACK", cy and x == 2, (cy, x))
    check("no stray writes into the PSG while all-RAM", bus.stray == 0, bus.stray)
    rw(bus, head, 0, dbb, False)                # (dv_lsn, dk_wr as they will be)
    kern = bytes(bus.m[0xC000:0xE000])
    rw(bus, head, 0, dbb, False)
    check("the Kernal's RAM at $C000 untouched", bytes(bus.m[0xC000:0xE000]) == kern)

    bus = Bus(psg=False)
    head = load(bus)
    bus.call(head)
    check("no PSG: the controller's registers untouched", (bus.fdc_sec, bus.fdc_trk) == (0x07, 0x22),
          (hex(bus.fdc_sec), hex(bus.fdc_trk)))
    cy, x, cc = rw(bus, head, 5, 0x3000, False)
    check("no PSG: DEV_NOT_FOUND", cy and x == 13, (cy, x))
    print("test_psg: %d failed" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
