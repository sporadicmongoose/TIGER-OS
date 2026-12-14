#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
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
                 reserve_tracks=(), when=None, dir_sectors=4, sides=1, hold=()):
        self.spt = spt
        self.sides = sides                  # 2: OS-9's order, logical track t
        self.total = tracks * spt * sides   #   = cylinder t // 2, side t % 2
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
        for lsn in hold:                                 # (0.668) sectors kept
            self._take(lsn)                              #   for another system
        self.dir_fd = 1 + self.map_sectors               # root directory FD
        while self.alloc[self.dir_fd]:                   #   (after them)
            self.dir_fd += 1
        self._take(self.dir_fd)
        self.dir_data = self.dir_fd + 1                  # its first data sector
        for i in range(self.dir_sectors):
            self._take(self.dir_data + i)
        for t in reserve_tracks:                         # the boot track
            for s in range(spt):                         #   (cylinder t, side 0)
                self._take(t * sides * spt + s)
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
        if os.environ.get("MKRBF_DEBUG"):
            print("mkrbf: no run of %d; %d sectors free" % (n, self.total - sum(self.alloc)), file=sys.stderr)
        return None

    # ---- files ------------------------------------------------------
    def side0(self, lsn):
        return (lsn // self.spt) % self.sides == 0

    def add_file_side0(self, name, data, attr=ATT_FILE):
        """A file wholly on side 0 (in as few segments as that allows), for
        what the boot loader reads: Disk BASIC's DSKCON cannot select side 1."""
        nsec = max(1, -(-len(data) // SEC))
        fd = next(l for l in range(self.total) if not self.alloc[l] and self.side0(l))
        self._take(fd)
        segs, got, lsn = [], 0, 0
        while got < nsec:
            if lsn >= self.total:
                raise SystemExit('no room on side 0 for %s' % name)
            if not self.alloc[lsn] and self.side0(lsn):
                self._take(lsn)
                if segs and segs[-1][0] + segs[-1][1] == lsn:
                    segs[-1] = (segs[-1][0], segs[-1][1] + 1)
                else:
                    segs.append((lsn, 1))
                got += 1
            lsn += 1
        blob = data + bytes(nsec * SEC - len(data))
        i = 0
        for start, n in segs:
            self.put(start, blob[i * SEC:(i + n) * SEC])
            i += n
        self.put(fd, self._fd(attr, len(data), segs))
        self.entries.append((name, fd))
        return fd, segs[0][0], nsec, len(segs)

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

    def free_run_side0(self, n):
        """(0.718) first run of n free sectors all on side 0"""
        run = 0
        for lsn in range(self.total):
            run = run + 1 if not self.alloc[lsn] and self.side0(lsn) else 0
            if run == n:
                return lsn - n + 1
        raise SystemExit('no run of %d sectors on side 0' % n)

    def add_dir(self, name, items, parent=None, dir_sectors=4):
        """A folder: items are (name, data) files or (name, [items])
        folders inside it; '..' is the parent's descriptor (the root's).
        (0.718) Names in side0_names (a double-sided disk: what the boot
        loader walks to the boot driver) are kept on side 0."""
        dir_sectors = max(dir_sectors, -(-(len(items) + 2 + 4) * 32 // SEC))  # (room for 4 more)
        s0 = self.sides == 2 and name in getattr(self, "side0_names", ())
        run = self.free_run_side0 if s0 else self.free_run
        fd = run(1)
        self._take(fd)
        start = run(dir_sectors)
        for i in range(dir_sectors):
            self._take(start + i)
        saved, self.entries = self.entries, []
        for nm, it in items:
            if isinstance(it, list):
                self.add_dir(nm, it, parent=fd)
            elif self.sides == 2 and nm in getattr(self, "side0_names", ()):
                self.add_file_side0(nm, it)
            else:
                self.add_file(nm, it)
        sub, self.entries = self.entries, saved
        ents = [('.', fd), ('..', self.dir_fd if parent is None else parent)] + sub
        data = b''.join(os9name(n, 29) + u24(f) for n, f in ents)
        if len(data) > dir_sectors * SEC:
            raise SystemExit('folder %s is too full' % name)
        self.put(start, data + bytes(dir_sectors * SEC - len(data)))
        self.put(fd, self._fd(ATT_DIR, len(data), [(start, dir_sectors)]))
        self.entries.append((name, fd))
        return fd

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
        b[0x10] = (0x02 | (1 if self.sides == 2 else 0)  # DD.FMT: MFM, sides,
                   | (4 if self.tracks > 40 else 0))     #   96 tpi (80 tracks)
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
