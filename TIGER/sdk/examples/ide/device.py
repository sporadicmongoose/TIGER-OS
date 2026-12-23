# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: CC0-1.0
"""device.py - an IDE interface in slot 2 of a Multi-Pak, with a floppy
controller in slot 4, for drvtest.py."""


class Device:
    UNITS = 1
    SECTORS = 1 << 24
    ADDRESSES = [(0xFF50, 0xFF58), (0xFF7F, 0xFF7F)]
    READONLY = False

    def __init__(self, mem):
        self.disk = {}
        self.present = True
        self.readonly = False
        self.broken = False             # it stays busy for ever
        self.bad = False                # every sector is reported bad
        self.slot = self.boot_slot = 0x33
        self.reg = [0] * 9
        self.buf, self.pos, self.busy, self.err, self.job = b"", 0, 0, 0, None
        self.wait = 3                   # busy for so many looks

    def idle(self):
        """drvtest: the Multi-Pak is back as it was"""
        return self.slot == self.boot_slot

    def read(self, a):
        if a == 0xFF7F:
            return self.slot | 0xCC
        if self.slot & 3 != 1 or not self.present:
            return 0xFF
        if a == 0xFF57:
            if self.broken:
                return 0x80
            if self.busy:
                self.busy -= 1
                return 0x80 | 0x01      # (busy: the other bits mean nothing)
            return 0x50 | self.err | (0x08 if self.job else 0)
        if a == 0xFF50 and self.job == "read":
            even, self.odd = self.buf[self.pos], self.buf[self.pos + 1]
            self.step()
            return even
        if a == 0xFF58:
            return self.odd
        return self.reg[a - 0xFF50]

    def step(self):
        self.pos += 2
        if self.pos == 512:
            if self.job == "write":
                self.disk[0, self.sector] = bytes(self.buf[:256])
            self.job, self.busy = None, self.wait

    def write(self, a, v):
        if a == 0xFF7F:
            self.slot = v & 0x33
            return
        if self.slot & 3 != 1 or not self.present:
            return
        self.reg[a - 0xFF50] = v
        if a == 0xFF57:
            r = self.reg
            assert r[2] == 1 and r[6] & 0xF0 == 0xE0, "one sector, by number, drive 0"
            self.sector = r[5] << 16 | r[4] << 8 | r[3]
            self.busy, self.pos, self.err = self.wait, 0, int(self.bad)
            self.job = None if self.bad else {0x20: "read", 0x30: "write"}[v]
            self.buf = bytearray(self.disk.get((0, self.sector), bytes(256)) + bytes(256))
        elif a == 0xFF50 and self.job == "write":
            self.buf[self.pos:self.pos + 2] = bytes((v, self.reg[8]))
            self.step()
