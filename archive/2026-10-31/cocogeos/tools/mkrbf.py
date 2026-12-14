#!/usr/bin/env python3
"""mkrbf.py - build an OS-9 / NitrOS-9 RBF disk image (JVC, 256-byte sectors).

TIGER disks are RBF volumes, so that NitrOS-9 and the existing CoCo tools can
read our file area and we can read theirs (progress notes, "File system: OS-9
RBF underneath, GEOS on top"). This writes one; tools/rbf.py reads them and is
kept read-only so it stays an independent check on what this produces.

Structures are from the NitrOS-9 source, refs/nitros9/rbf.d:
  LSN 0  identification sector
         $00 DD.TOT(3) $03 DD.TKS(1) $04 DD.MAP(2) $06 DD.BIT(2) $08 DD.DIR(3)
         $0B DD.OWN(2) $0D DD.ATT(1) $0E DD.DSK(2) $10 DD.FMT(1) $11 DD.SPT(2)
         $13 DD.RES(2) $15 DD.BT(3)  $18 DD.BSZ(2) $1A DD.DAT(5) $1F DD.NAM(32)
         $3F DD.OPT(32), ending $5E
  file descriptor
         FD.ATT(1) FD.OWN(2) FD.DAT(5) FD.LNK(1) FD.SIZ(4) FD.Creat(3) = 16,
         then the segment list from $10: 3-byte starting LSN + 2-byte sector
         count, 48 entries to a sector, ended by a zero entry
  directory entry
         29-byte name + 3-byte FD sector = 32 bytes

Two conventions worth stating, because getting them wrong corrupts a disk
quietly:
  * **DD.MAP** is ceil(DD.TOT / (8 * DD.BIT)) - every sector of the disk gets
    a bit. A 40-track reference disk does exactly this; one 35-track NitrOS-9
    boot disk rounds down and leaves six sectors uncovered, which is the
    outlier and not worth copying. Bits past the end of the disk are set, so
    nothing can be allocated into sectors that do not exist.
  * **Names** are OS-9 style: bit 7 is set on the LAST character, not a
    terminator, and the rest of the field is zero.

Usage:
  mkrbf.py OUT.DSK [--tracks 35] [--spt 18] [--name TIGER]
           [--reserve-track N ...] [--boot BOOT.BIN] [--id HEX]
           [--add NAME=FILE ...]
"""
import argparse
import datetime
import os
import random
import sys

SEC = 256
DIR_ENT = 32
FD_SEG = 0x10
SEG_SZ = 5
ATT_DIR = 0xBF                  # D + public r/w/x + owner r/w/x
ATT_FILE = 0x03                 # owner read and write


def u24(v):
    return bytes(((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF))


def u16(v):
    return bytes(((v >> 8) & 0xFF, v & 0xFF))


def os9name(s, width):
    """OS-9 name: bit 7 on the last character, zero fill."""
    b = bytearray(s.encode('ascii')[:width])
    if not b:
        raise ValueError('empty name')
    b[-1] |= 0x80
    return bytes(b) + bytes(width - len(b))


def os9date(dt=None):
    dt = dt or datetime.datetime.now()
    return bytes((dt.year - 1900, dt.month, dt.day, dt.hour, dt.minute))


class RBFImage:
    def __init__(self, tracks=35, spt=18, name='TIGER', disk_id=None,
                 reserve_tracks=(), when=None, dir_sectors=2):
        self.spt = spt
        self.total = tracks * spt
        self.tracks = tracks
        self.name = name
        self.when = when or datetime.datetime.now()
        self.disk_id = disk_id if disk_id is not None else random.randint(1, 0xFFFF)
        self.d = bytearray(self.total * SEC)
        self.map_bytes = -(-self.total // 8)            # one bit a sector
        self.map_sectors = -(-self.map_bytes // SEC)
        self.alloc = bytearray(self.total)              # 1 = in use
        self.dir_sectors = dir_sectors

        self._take(0)                                   # identification sector
        for i in range(self.map_sectors):
            self._take(1 + i)
        self.dir_fd = 1 + self.map_sectors               # root directory FD
        self._take(self.dir_fd)
        self.dir_data = self.dir_fd + 1                  # its first data sector
        for i in range(self.dir_sectors):
            self._take(self.dir_data + i)
        for t in reserve_tracks:                         # the boot track
            for s in range(spt):
                self._take(t * spt + s)
        self.entries = []                                # (name, fd_lsn)
        self.boot = None                                 # (lsn, size)

    # ---- sectors ----------------------------------------------------
    def _take(self, lsn):
        if not 0 <= lsn < self.total:
            raise ValueError('sector %d is off the disk' % lsn)
        self.alloc[lsn] = 1

    def put(self, lsn, data):
        self.d[lsn * SEC:lsn * SEC + len(data)] = data

    def free_run(self, n):
        """First run of n free sectors. Files are kept in one segment where
        they fit, which is what makes RBF worth having."""
        run = 0
        for lsn in range(self.total):
            run = run + 1 if not self.alloc[lsn] else 0
            if run == n:
                return lsn - n + 1
        return None

    # ---- files ------------------------------------------------------
    def add_file(self, name, data, attr=ATT_FILE):
        nsec = max(1, -(-len(data) // SEC))
        start = self.free_run(nsec)
        if start is None:
            raise SystemExit('no room for %s (%d sectors)' % (name, nsec))
        for i in range(nsec):
            self._take(start + i)
        self.put(start, data + bytes(nsec * SEC - len(data)))
        fd = self.free_run(1)
        self._take(fd)
        self.put(fd, self._fd(attr, len(data), [(start, nsec)]))
        self.entries.append((name, fd))
        return fd, start, nsec

    def _fd(self, attr, size, segs):
        b = bytearray(SEC)
        b[0] = attr
        b[1:3] = u16(0)                                  # FD.OWN
        b[3:8] = os9date(self.when)                      # FD.DAT
        b[8] = 1                                         # FD.LNK
        b[9:13] = bytes((size >> 24 & 0xFF, size >> 16 & 0xFF,
                         size >> 8 & 0xFF, size & 0xFF))  # FD.SIZ
        b[13:16] = bytes((self.when.year - 1900, self.when.month,
                          self.when.day))                # FD.Creat
        o = FD_SEG
        for lsn, n in segs:
            b[o:o + 3] = u24(lsn)
            b[o + 3:o + 5] = u16(n)
            o += SEG_SZ
        return bytes(b)

    # ---- putting it together ----------------------------------------
    def _dir_data(self):
        ents = [('.', self.dir_fd), ('..', self.dir_fd)] + self.entries
        b = bytearray()
        for name, fd in ents:
            b += os9name(name, 29) + u24(fd)
        return bytes(b)

    def _bitmap(self):
        b = bytearray(self.map_sectors * SEC)
        for lsn in range(self.total):
            if self.alloc[lsn]:
                b[lsn >> 3] |= 0x80 >> (lsn & 7)
        for lsn in range(self.total, self.map_bytes * 8):
            b[lsn >> 3] |= 0x80 >> (lsn & 7)             # past the end: in use
        for i in range(self.map_bytes, len(b)):
            b[i] = 0xFF                                  # past the map too
        return bytes(b)

    def _ident(self):
        b = bytearray(SEC)
        b[0x00:0x03] = u24(self.total)
        b[0x03] = self.spt                               # DD.TKS
        b[0x04:0x06] = u16(self.map_bytes)
        b[0x06:0x08] = u16(1)                            # DD.BIT
        b[0x08:0x0B] = u24(self.dir_fd)
        b[0x0B:0x0D] = u16(0)                            # DD.OWN
        b[0x0D] = 0xFF                                   # DD.ATT
        b[0x0E:0x10] = u16(self.disk_id)
        b[0x10] = 0x02                                   # DD.FMT: 1 side, MFM
        b[0x11:0x13] = u16(self.spt)
        b[0x13:0x15] = u16(0)                            # DD.RES
        if self.boot:
            b[0x15:0x18] = u24(self.boot[0])
            b[0x18:0x1A] = u16(self.boot[1])
        b[0x1A:0x1F] = os9date(self.when)
        b[0x1F:0x3F] = os9name(self.name, 32)
        return bytes(b)

    def finish(self):
        """Write the directory, its descriptor, the bitmap and sector 0."""
        data = self._dir_data()
        nsec = max(self.dir_sectors, -(-len(data) // SEC))
        if nsec > self.dir_sectors:
            raise SystemExit('directory exceeded allocated sectors (%d > %d)'
                             % (nsec, self.dir_sectors))
        self.put(self.dir_data, data + bytes(self.dir_sectors * SEC - len(data)))
        self.put(self.dir_fd, self._fd(ATT_DIR, len(data),
                                       [(self.dir_data, self.dir_sectors)]))
        for i, s in enumerate(range(0, len(self._bitmap()), SEC)):
            self.put(1 + i, self._bitmap()[s:s + SEC])
        self.put(0, self._ident())
        return bytes(self.d)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('out')
    ap.add_argument('--tracks', type=int, default=35)
    ap.add_argument('--spt', type=int, default=18)
    ap.add_argument('--name', default='TIGER')
    ap.add_argument('--id', help='disk ID, hex')
    ap.add_argument('--reserve-track', type=int, action='append', default=[],
                    help='mark every sector of this track in use')
    ap.add_argument('--boot', help='image to place on the reserved boot track')
    ap.add_argument('--boot-track', type=int, default=34)
    ap.add_argument('--add', action='append', default=[],
                    help='NAME=FILE, added to the root directory')
    a = ap.parse_args()

    reserve = set(a.reserve_track)
    if a.boot:
        reserve.add(a.boot_track)
    img = RBFImage(a.tracks, a.spt, a.name,
                   int(a.id, 16) if a.id else None, sorted(reserve))
    if a.boot:
        boot = open(a.boot, 'rb').read()
        if len(boot) > a.spt * SEC:
            raise SystemExit('boot image is larger than a track')
        img.put(a.boot_track * a.spt, boot)
        img.boot = (a.boot_track * a.spt, len(boot))
    for spec in a.add:
        name, _, path = spec.partition('=')
        data = open(path, 'rb').read()
        fd, start, n = img.add_file(name, data)
        print('%-12s %6d bytes, %3d sectors from LSN %d, FD at LSN %d'
              % (name, len(data), n, start, fd))
    open(a.out, 'wb').write(img.finish())
    print('%s: %d tracks, %d sectors, bitmap %d bytes, root FD LSN %d'
          % (a.out, a.tracks, img.total, img.map_bytes, img.dir_fd))


if __name__ == '__main__':
    main()
