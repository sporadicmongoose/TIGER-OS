#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""decb.py - read Disk BASIC (RS-DOS) disk images (.DSK/JVC, 35-track SS).

Usage:
  decb.py ls  IMAGE              directory: name, type, ASCII flag, size,
                                 and LOADM segments for machine-code files
  decb.py get IMAGE NAME OUT     extract a file

Read-only. Directory on track 17 sectors 3-11, granule table in sector 2;
68 granules of 9 sectors (2 per track, track 17 skipped).
"""
import sys

TYPES = {0: 'BASIC', 1: 'data', 2: 'ML', 3: 'text'}

class DECB:
    def __init__(self, path):
        d = open(path, 'rb').read()
        self.d = d[len(d) % 256:]

    def sec(self, t, s):
        o = (t * 18 + s - 1) * 256
        return self.d[o:o+256]

    def entries(self):
        fat = self.sec(17, 2)[:68]
        for s in range(3, 12):
            b = self.sec(17, s)
            for i in range(0, 256, 32):
                e = b[i:i+32]
                if e[0] == 0xFF: return
                if e[0] == 0: continue
                name = e[:8].decode('latin1').rstrip() + '.' + e[8:11].decode('latin1').rstrip()
                g, last = e[13], e[14] << 8 | e[15]
                data = bytearray(); n = 0
                while n < 68:
                    n += 1
                    t = g // 2; t = t if t < 17 else t + 1
                    half = (g % 2) * 9
                    gr = b''.join(self.sec(t, half + k + 1) for k in range(9))
                    nx = fat[g]
                    if nx >= 0xC0:
                        data += gr[:((nx & 0x1F) - 1) * 256 + last]; break
                    data += gr; g = nx
                yield name, e[11], e[12], bytes(data)

def segments(data):
    """LOADM format: $00 len16 addr16 data... ; $FF 0000 exec16"""
    out, o = [], 0
    while o + 5 <= len(data):
        kind, ln, ad = data[o], data[o+1] << 8 | data[o+2], data[o+3] << 8 | data[o+4]
        if kind == 0xFF: out.append(('exec', ad)); break
        if kind != 0: out.append(('?', o)); break
        out.append((ad, ln)); o += 5 + ln
    return out

if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 2: raise SystemExit(__doc__)
    d = DECB(a[1])
    if a[0] == 'ls':
        for name, ty, asc, data in d.entries():
            seg = ''
            if ty == 2 and not asc:
                seg = ' '.join('exec=$%04X' % s[1] if s[0] == 'exec' else
                               ('$%04X+%d' % s if s[0] != '?' else '?')
                               for s in segments(data))
            print('%-12s %-5s %s %6d  %s' % (name, TYPES.get(ty, ty), 'A' if asc else 'B', len(data), seg))
    elif a[0] == 'get':
        for name, ty, asc, data in d.entries():
            if name.lower() == a[2].lower():
                open(a[3], 'wb').write(data); break
        else: raise SystemExit('not found')
