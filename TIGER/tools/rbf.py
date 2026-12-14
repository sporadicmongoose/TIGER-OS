#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""rbf.py - read OS-9 / NitrOS-9 RBF disk images (JVC/.DSK, 256-byte sectors).

Usage:
  rbf.py info  IMAGE                 sector 0 fields
  rbf.py ls    IMAGE [PATH]          list a directory (default root), recursive with -r
  rbf.py get   IMAGE PATH OUT        extract a file
  rbf.py mods  IMAGE PATH            list the OS-9 modules inside a file

Read-only. Written for TIGER research and for testing our own
RBF code against disks made by NitrOS-9.
"""
import sys, struct

SEC = 256

def u24(b, o): return (b[o] << 16) | (b[o+1] << 8) | b[o+2]
def u16(b, o): return (b[o] << 8) | b[o+1]

def os9name(b):
    s = []
    for c in b:
        if c == 0: break
        s.append(chr(c & 0x7F))
        if c & 0x80: break
    return ''.join(s)

class Disk:
    def __init__(self, path):
        data = open(path, 'rb').read()
        hdr = len(data) % SEC          # JVC images may carry a short header
        self.d = data[hdr:]
        self.s0 = self.sector(0)

    def sector(self, lsn):
        return self.d[lsn*SEC:(lsn+1)*SEC]

    def info(self):
        b = self.s0
        return {
            'DD.TOT total sectors': u24(b, 0x00),
            'DD.TKS track size': b[0x03],
            'DD.MAP bitmap bytes': u16(b, 0x04),
            'DD.BIT sectors/cluster': u16(b, 0x06),
            'DD.DIR root dir FD': u24(b, 0x08),
            'DD.OWN owner': u16(b, 0x0B),
            'DD.ATT attributes': '$%02X' % b[0x0D],
            'DD.DSK disk ID': '$%04X' % u16(b, 0x0E),
            'DD.FMT format': '$%02X' % b[0x10],
            'DD.SPT sectors/track': u16(b, 0x11),
            'DD.RES reserved': u16(b, 0x13),
            'DD.BT boot file LSN': u24(b, 0x15),
            'DD.BSZ boot file size': u16(b, 0x18),
            'DD.DAT created': tuple(b[0x1A:0x1F]),
            'DD.NAM volume name': os9name(b[0x1F:0x3F]),
            'bytes $60-$FF all zero': all(x == 0 for x in b[0x60:]),
        }

    def fd(self, lsn):
        b = self.sector(lsn)
        segs = []
        for o in range(0x10, 0x100, 5):
            start, n = u24(b, o), u16(b, o+3)
            if n == 0: break
            segs.append((start, n))
        return {'att': b[0], 'size': struct.unpack('>I', b[9:13])[0],
                'date': tuple(b[3:8]), 'links': b[8], 'segs': segs}

    def read(self, lsn):
        f = self.fd(lsn)
        out = bytearray()
        for start, n in f['segs']:
            out += self.d[start*SEC:(start+n)*SEC]
        return bytes(out[:f['size']]), f

    def dir(self, lsn):
        data, _ = self.read(lsn)
        ents = []
        for o in range(0, len(data), 32):
            e = data[o:o+32]
            if len(e) < 32 or e[0] == 0: continue
            name = os9name(e[:29])
            if name in ('.', '..'): continue
            ents.append((name, u24(e, 29)))
        return ents

    def lookup(self, path):
        lsn = u24(self.s0, 0x08)
        for part in [p for p in path.split('/') if p]:
            for name, f in self.dir(lsn):
                if name.lower() == part.lower():
                    lsn = f; break
            else:
                raise SystemExit('not found: ' + path)
        return lsn

def ls(disk, lsn, prefix='', rec=False):
    for name, f in disk.dir(lsn):
        fd = disk.fd(f)
        isdir = fd['att'] & 0x80
        print('%-32s %s %7d  segs=%d' % (prefix + name + ('/' if isdir else ''),
              'd' if isdir else '-', fd['size'], len(fd['segs'])))
        if isdir and rec:
            ls(disk, f, prefix + name + '/', True)

TYPES = {1: 'Prgrm', 2: 'Sbrtn', 3: 'Multi', 4: 'Data', 0xC: 'Systm',
         0xD: 'FlMgr', 0xE: 'Drivr', 0xF: 'Devic'}

def mods(data):
    o = 0
    while o + 9 <= len(data):
        if data[o] != 0x87 or data[o+1] != 0xCD:
            o += 1; continue
        size = u16(data, o+2)
        name = os9name(data[o + u16(data, o+4):])
        ty = data[o+6] >> 4
        extra = ''
        if ty in (1, 0xC, 0xE, 0xD) and o + 13 <= len(data):
            extra = 'exec=$%04X mem=%d' % (u16(data, o+9), u16(data, o+11))
        print('%-12s %-5s size=%5d  rev=%d  %s' % (name, TYPES.get(ty, '?%X' % ty),
              size, data[o+7] & 0x0F, extra))
        o += max(size, 1)

if __name__ == '__main__':
    a = sys.argv[1:]
    rec = '-r' in a
    a = [x for x in a if x != '-r']
    if len(a) < 2: raise SystemExit(__doc__)
    d = Disk(a[1])
    if a[0] == 'info':
        for k, v in d.info().items(): print('%-26s %s' % (k, v))
    elif a[0] == 'ls':
        ls(d, d.lookup(a[2]) if len(a) > 2 else u24(d.s0, 8), rec=rec)
    elif a[0] == 'get':
        data, _ = d.read(d.lookup(a[2])); open(a[3], 'wb').write(data)
    elif a[0] == 'mods':
        mods(d.read(d.lookup(a[2]))[0])
