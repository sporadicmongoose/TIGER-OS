#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""d64.py - read Commodore 1541 .D64 images, with GEOS file support.

Usage:
  d64.py ls   IMAGE            directory, with GEOS type, structure and class
  d64.py info IMAGE NAME       GEOS header: icon, class, author, info text,
                               load/start addresses, VLIR record sizes
  d64.py get  IMAGE NAME OUT   extract a sequential file, or a VLIR file's
                               records as OUT.000, OUT.001, ...

Read-only. Written for TIGER research and for testing our own
1541-emulation partitions and .D64 import. Note that every multi-byte value
in these structures is low byte first (6502 order).
"""
import sys

SPT = [0] + [21]*17 + [19]*7 + [18]*6 + [17]*5      # tracks 1..35

GEOS_TYPES = {0: 'non-GEOS', 1: 'BASIC', 2: 'assembly', 3: 'data', 4: 'system',
              5: 'desk acc', 6: 'application', 7: 'appl data', 8: 'font',
              9: 'printer drv', 10: 'input drv', 11: 'disk drv', 12: 'boot',
              13: 'temporary', 14: 'auto-exec', 15: 'input 128'}
CBM = {0: 'DEL', 1: 'SEQ', 2: 'PRG', 3: 'USR', 4: 'REL'}

def petscii(b):
    return ''.join(chr(c) if 32 <= c < 127 else ('' if c == 0xA0 else '?')
                   for c in b).rstrip()

class D64:
    """Handles .D64 (1541, 35 tracks) and .D81 (1581, 80 tracks x 40 sectors)."""
    def __init__(self, path):
        self.d = open(path, 'rb').read()
        self.d81 = len(self.d) >= 819200
        self.dirtrack = 40 if self.d81 else 18

    def sec(self, t, s):
        off = (t - 1) * 40 + s if self.d81 else sum(SPT[1:t]) + s
        return self.d[off*256:(off+1)*256]

    def chain(self, t, s):
        out = bytearray()
        seen = set()
        while t:
            if (t, s) in seen: break
            seen.add((t, s))
            b = self.sec(t, s)
            if b[0] == 0:
                out += b[2:b[1]+1]; break
            out += b[2:]; t, s = b[0], b[1]
        return bytes(out)

    def disk_name(self):
        b = self.sec(self.dirtrack, 0)
        if self.d81:   # 1581 header: name at $04, ID at $16; GEOS ID string at $AD
            return petscii(b[0x04:0x14]), petscii(b[0x16:0x18]), petscii(b[0xAD:0xBD])
        return petscii(b[0x90:0xA0]), petscii(b[0xA2:0xA4]), petscii(b[0xAD:0xBD])

    def border(self):
        b = self.sec(self.dirtrack, 0)
        return b[0xAB], b[0xAC]

    def entries(self):
        t, s = self.sec(self.dirtrack, 0)[0], self.sec(self.dirtrack, 0)[1]
        while t:
            b = self.sec(t, s)
            for i in range(8):
                e = b[i*32:(i+1)*32]
                if e[2] & 0x07 == 0 and e[2] == 0: continue
                yield {'cbm': e[2], 'ts': (e[3], e[4]), 'name': petscii(e[5:21]),
                       'hdr': (e[21], e[22]), 'struct': e[23], 'gtype': e[24],
                       'date': tuple(e[25:30]), 'blocks': e[30] | e[31] << 8}
            t, s = b[0], b[1]

    def find(self, name):
        for e in self.entries():
            if e['name'].lower() == name.lower(): return e
        raise SystemExit('not found: ' + name)

    def header(self, e):
        if not e['hdr'][0]: return None
        h = self.sec(*e['hdr'])
        le = lambda o: h[o] | h[o+1] << 8
        return {'icon_w': h[2], 'icon_h': h[3], 'icon': h[5:68],
                'dos': h[68], 'gtype': h[69], 'struct': h[70],
                'load': le(71), 'end': le(73), 'start': le(75),
                'class': petscii(h[77:97]), 'author': petscii(h[97:117]),
                'info': petscii(h[160:256])}

    def records(self, e):
        idx = self.sec(*e['ts'])
        recs = []
        for i in range(2, 256, 2):
            t, s = idx[i], idx[i+1]
            if t == 0 and s == 0: break           # end of records
            recs.append(self.chain(t, s) if t else None)   # t=0,s=$FF: empty
        return recs

def icon_ascii(hd):
    rows = []
    w = hd['icon_w']
    for r in range(min(hd['icon_h'], 21)):
        bits = ''.join(format(x, '08b') for x in hd['icon'][r*w:(r+1)*w])
        rows.append(bits.replace('0', '.').replace('1', '#'))
    return '\n'.join(rows)

if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 2: raise SystemExit(__doc__)
    d = D64(a[1])
    if a[0] == 'ls':
        print('Disk: %s  ID: %s  %s  border block %d/%d' % (d.disk_name() + d.border()))
        for e in d.entries():
            if e['cbm'] == 0: continue
            hd = d.header(e)
            print('%-16s %-3s %4d %-4s %-12s %s' % (
                e['name'], CBM.get(e['cbm'] & 7, '?'), e['blocks'],
                'VLIR' if e['struct'] else 'SEQ', GEOS_TYPES.get(e['gtype'], e['gtype']),
                hd['class'] if hd else ''))
    elif a[0] == 'info':
        e = d.find(a[2]); hd = d.header(e)
        if not hd: raise SystemExit('not a GEOS file')
        for k in ('class', 'author', 'info'): print('%-7s %s' % (k, hd[k]))
        print('load $%04X end $%04X start $%04X  type %s  %s' % (
            hd['load'], hd['end'], hd['start'], GEOS_TYPES.get(hd['gtype']),
            'VLIR' if e['struct'] else 'SEQ'))
        print(icon_ascii(hd))
        if e['struct']:
            print('records:', [None if r is None else len(r) for r in d.records(e)])
    elif a[0] == 'get':
        e = d.find(a[2])
        if e['struct']:
            for i, r in enumerate(d.records(e)):
                if r is not None: open('%s.%03d' % (a[3], i), 'wb').write(r)
        else:
            open(a[3], 'wb').write(d.chain(*e['ts']))
