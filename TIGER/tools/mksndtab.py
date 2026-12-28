#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mksndtab.py - the Sound Library's note tables (0.606), as an include file:
(each assembled only where SND_INC or SND_GMC is defined)
  snd_inc   piano keys 1-88 (A0-C8): the software synthesis' phase step, a
            16-bit phase each voice, its top bit the square wave, one step a
            sample; a sample every 101 cycles of a 0.894886 MHz CoCo 2
            (apps/snd_soft.asm's loops are exactly 101 cycles each).
  snd_gmc   the Games Master Cartridge's SN76489 (a 4 MHz clock): its tone
            period, 125000 / Hz, 10 bits; notes below its range (under 123
            Hz) an octave up, as often as needed.
Usage: mksndtab.py OUT.inc"""
import sys

CPU = 14318180 / 16
FS = CPU / 101


def hz(k):
    return 27.5 * 2 ** ((k - 1) / 12)


def main():
    out = ["; snd_tab.inc - made by tools/mksndtab.py: do not edit",
           "; the sample rate: %.1f Hz (101 cycles at %.0f Hz)" % (FS, CPU)]
    inc = [round(hz(k) * 65536 / FS) for k in range(1, 89)]
    gmc = []
    for k in range(1, 89):
        n = 125000 / hz(k)
        while n > 1023:
            n /= 2
        gmc.append(round(n))
    for name, t in (("snd_inc", inc), ("snd_gmc", gmc)):
        out += ["                ifdef   " + name.upper(), name]
        for i in range(0, 88, 8):
            out.append("                fdb     " + ",".join(str(v) for v in t[i:i + 8]))
        out.append("                endc")
    open(sys.argv[1], "w").write("\n".join(out) + "\n")


main()
