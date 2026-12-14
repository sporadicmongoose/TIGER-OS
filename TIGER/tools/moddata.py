#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""moddata.py - a module and its data sectors in one file (0.559, Tora's frames).

  moddata.py MODULE DATA OUT

OUT is the module padded to whole sectors, then DATA. The loader reads only
the module (LdDeskAcc and LdApplic read M_SIZE bytes), so the data stays on
the disk until the program reads it: the program finds the data's sectors from
its own file descriptor, past the file's two GEOS blocks and its module's
sectors.
"""
import sys


def main():
    mod, data, out = sys.argv[1:4]
    m = open(mod, "rb").read()
    d = open(data, "rb").read()
    if len(d) % 256:
        sys.exit("moddata: %s is not whole sectors" % data)
    m += bytes(-len(m) % 256)
    open(out, "wb").write(m + d)
    print("%s: module %d sectors, data %d sectors" % (out, len(m) // 256, len(d) // 256))


if __name__ == "__main__":
    main()
