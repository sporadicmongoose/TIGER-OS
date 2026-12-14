#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""piccheck.py - is a module position-independent? (0.545)

A driver file in System is loaded wherever the Kernal finds pages for it
(apps/drivers.asm), so its code must run anywhere: branches to its own
labels relative, the Kernal's routines by jsr (absolute), its variables
by ,pcr. An lbsr to a Kernal routine assembles without complaint and jumps
to the wrong place once the module is moved (0.544: the Becker driver's
NewDisk ran into the dialog code).

The check: the same source assembled at two origins (DVORG 0 and $100)
must give the same bytes. Any difference is an address that moved with
the code - an absolute reference to the module's own labels, or a
relative one to something outside it.

Usage: piccheck.py A.raw B.raw NAME
"""
import sys


def main():
    a, b, name = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read(), sys.argv[3]
    if len(a) != len(b):
        sys.exit("%s: the two builds differ in size (%d, %d)" % (name, len(a), len(b)))
    bad = [i for i in range(len(a)) if a[i] != b[i]]
    if bad:
        sys.exit("%s: not position-independent: bytes differ at offsets %s"
                 % (name, ", ".join("$%04X" % i for i in bad[:12])))
    print("%s: position-independent (%d bytes)" % (name, len(a)))


if __name__ == "__main__":
    main()
