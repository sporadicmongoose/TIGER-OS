#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""hwcheck.py [--strict] [--list] - where the source touches the hardware
directly (2026-12-22: the platform layer's first step).

The rule: only kernal/hw*.asm and the drivers (drivers/) name the PIAs, the
SAM, the disk controller, the MMU or the GIME, or use a literal $FF00-$FFDF
address. Everywhere else goes through the Kernal's calls and the platform
services. This lists every other file with its count of such uses.

  (no option)  report only, exit 0
  --list       also print each use (file:line: text)
  --strict     exit 1 if a file has more uses than tools/hwcheck.allow lets it
               (one "path count" per line; a file not listed has 0). The list
               is the ratchet: lower a count as a leak is moved, never raise.
"""
import os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DIRS = ("kernal", "apps", "drivers", "boot")
# files and directories that may touch the hardware
HOME = ("kernal/hw.asm",)
HOME_DIRS = ("drivers/", "boot/")
SYM = re.compile(r"\b(PIA[01]_[A-Z]+|SAM_[A-Z0-9]+|FDC_(CMD|TRK|SEC|DAT)|DSKREG|MPI_SLOT|"
                 r"MOOH_(TR0|INIT0|TASK)|GIME_(PAL0|INIT0)|WIN_TR)\b")
LIT = re.compile(r"(?<![\w$#])\$FF(?:[0-9A-D][0-9A-F]|E0)\b", re.I)   # $FF00-$FFE0: I/O,
                                    # not an immediate (#$FF00 is a number)
DATA = ("fdb", "fcb", "fcc", "fcs", "zmb", "rmb", "equ", "set")


def code_part(line):
    """the line without its comment (a ; outside quotes)"""
    q = None
    for i, c in enumerate(line):
        if q:
            if c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == ";":
            return line[:i]
    return line


def is_home(rel):
    # (2026-12-22: kernal/hw_*.asm too, the Kernal's hardware code by part)
    return rel in HOME or rel.startswith(HOME_DIRS) or rel.startswith("kernal/hw_")


def main():
    strict = "--strict" in sys.argv
    show = "--list" in sys.argv
    allow = {}
    p = os.path.join(ROOT, "tools", "hwcheck.allow")
    if os.path.exists(p):
        for l in open(p):
            l = l.split("#")[0].split()
            if len(l) == 2:
                allow[l[0]] = int(l[1])
    rows, bad = [], []
    for d in DIRS:
        top = os.path.join(ROOT, d)
        for dp, _, fs in os.walk(top):
            for f in sorted(fs):
                if not f.endswith((".asm", ".inc")):
                    continue
                path = os.path.join(dp, f)
                rel = os.path.relpath(path, ROOT)
                if is_home(rel) or rel.startswith("include/"):
                    continue
                hits = []
                for n, l in enumerate(open(path, errors="replace"), 1):
                    c = code_part(l)
                    if re.match(r"\w+\s+equ\b", c):      # a definition, not a use
                        continue
                    t = c.split()
                    mn = (t[1] if len(t) > 1 and not c[:1].isspace() else t[0] if t else "").lower()
                    if SYM.search(c) or (mn not in DATA and LIT.search(c)):
                        hits.append((n, l.rstrip()))
                if hits:
                    rows.append((rel, hits))
                    if len(hits) > allow.get(rel, 0):
                        bad.append((rel, len(hits), allow.get(rel, 0)))
    rows.sort(key=lambda r: -len(r[1]))
    total = sum(len(h) for _, h in rows)
    print("hardware used outside the hardware files and drivers/: %d uses in %d files" % (total, len(rows)))
    for rel, h in rows:
        print("%5d  %s" % (len(h), rel))
        if show:
            for n, l in h:
                print("         %s:%d: %s" % (rel, n, l.strip()[:90]))
    if strict and bad:
        print("\nover the allowance (tools/hwcheck.allow):")
        for rel, n, a in bad:
            print("  %s: %d uses, %d allowed" % (rel, n, a))
        sys.exit(1)


main()
