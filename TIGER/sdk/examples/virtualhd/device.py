# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: CC0-1.0
"""device.py - the virtual hard disk of the emulators, for drvtest.py."""


class Device:
    UNITS = 2               # drives it can have
    SECTORS = 1 << 24       # sectors a drive
    ADDRESSES = [(0xFF80, 0xFF86)]
    READONLY = True         # it can say that a disk is read-only

    def __init__(self, mem):
        self.mem = mem                  # the Color Computer's 64K
        self.disk = {}                  # (unit, sector) -> 256 bytes
        self.present = True             # the tests turn these
        self.readonly = False
        self.reg = [0] * 7
        self.status = 0xFF

    def read(self, a):
        if not self.present:
            return 0xFF
        return self.status if a == 0xFF83 else self.reg[a - 0xFF80]

    def write(self, a, v):
        if not self.present:
            return
        self.reg[a - 0xFF80] = v
        if a != 0xFF83:
            return
        r = self.reg
        sector, at = r[0] << 16 | r[1] << 8 | r[2], r[4] << 8 | r[5]
        if v == 0:
            self.mem[at:at + 256] = self.disk.get((r[6], sector), bytes(256))
            self.status = 0
        elif v == 1:
            self.status = 5 if self.readonly else 0
            if not self.readonly:
                self.disk[r[6], sector] = bytes(self.mem[at:at + 256])
        else:
            self.status = 0xFE
