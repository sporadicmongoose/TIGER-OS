#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkwdmap.py OUT LST... - (0.707) the watchdog's map of the Kernal
(apps/drivers.asm dr_wd): one bit for each 64-byte block from $9800 to
$FEFF, set when every byte of it, in every listing given, is an
instruction's (no FCB/FDB/FCC/ZMB/RMB data, no byte a store in the Kernal
writes, nothing outside the listing such as a driver put after it) and it
lies past the jump table ($9B00 on: the upper-area gate patches it). Those
blocks are the Kernal's code that nothing should change while TIGER runs;
the watchdog sums them a block a tick and compares.
"""
import re
import sys

BASE, END, FIRST = 0x9800, 0xFF00, 0x9B00
STX = {0xB7: 1, 0xF7: 1, 0xFD: 2, 0xBF: 2, 0xFF: 2, 0x7F: 1, 0x7C: 1, 0x7A: 1,
       0x73: 1, 0x70: 1, 0x78: 1, 0x77: 1, 0x74: 1, 0x76: 1, 0x79: 1}
STI = {0xA7: 1, 0xE7: 1, 0xED: 2, 0xAF: 2, 0xEF: 2, 0x6F: 1, 0x6C: 1, 0x6A: 1,
       0x63: 1, 0x60: 1, 0x68: 1, 0x67: 1, 0x64: 1, 0x66: 1, 0x69: 1}


def scan(path):
    code, bad = set(), set()
    for line in open(path, errors="replace"):
        m = re.match(r"^([0-9A-F]{4}) ((?:[0-9A-F]{2})+)\s+(.*)$", line)
        if not m:
            continue
        a, b, t = int(m.group(1), 16), bytes.fromhex(m.group(2)), m.group(3).upper()
        if re.search(r"\b(FCB|FDB|FCC|FCN|FCS|ZMB|RMB|FILL|BSZ)\b", t):
            bad.update(range(a, a + len(b)))
            continue
        code.update(range(a, a + len(b)))
        op, rest = b[0], b[1:]
        pre = 0
        if op in (0x10, 0x11) and len(b) > 1:
            pre, op, rest = op, b[1], b[2:]
        n = tgt = None
        if (pre == 0 and op in STX) or (pre == 0x10 and op in (0xBF, 0xFF)):
            if len(rest) >= 2:
                n, tgt = STX.get(op, 2), (rest[0] << 8) | rest[1]
        elif (pre == 0 and op in STI) or (pre == 0x10 and op in (0xAF, 0xEF)):
            n = STI.get(op, 2)
            if rest and rest[0] == 0x8D and len(rest) >= 3:
                off = (rest[1] << 8) | rest[2]
                off -= 0x10000 if off & 0x8000 else 0
                tgt = (a + len(b) + off) & 0xFFFF
            elif rest and rest[0] == 0x8C and len(rest) >= 2:
                off = rest[1] - (256 if rest[1] & 0x80 else 0)
                tgt = (a + len(b) + off) & 0xFFFF
            else:
                n = None
        if n:
            bad.update(range(tgt - 1, tgt + n + 1))
    return code, bad


def main():
    out, lsts = sys.argv[1], sys.argv[2:]
    sets = [scan(p) for p in lsts]
    bits = []
    for s in range(BASE, END, 64):
        r = range(s, s + 64)
        ok = s >= FIRST and all(all(x in c and x not in b for x in r) for c, b in sets)
        bits.append(ok)
    with open(out, "w") as f:
        f.write("; made by tools/mkwdmap.py: the watchdog's Kernal blocks (%d of %d)\n"
                % (sum(bits), len(bits)))
        f.write("WD_NB           equ     %d\n" % len(bits))
        f.write("wd_map\n")
        for i in range(0, len(bits), 8):
            v = sum(1 << (7 - j) for j in range(8) if i + j < len(bits) and bits[i + j])
            f.write("                fcb     $%02X\n" % v)
    print("%s: %d of %d blocks watched" % (out, sum(bits), len(bits)))


if __name__ == "__main__":
    main()
