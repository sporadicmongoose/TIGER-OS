#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""svcheck.py - no window bigger than the save-under area (0.550).

2026-11-09: a box or window the GUI makes may not be bigger than
the save-under area (the 3K back buffer at $1C00): what it covers is kept
there and put back when it closes, with no redraw. DoDlgBox refuses a
bigger dialog box at run time (kernal/kernal.asm db_fits); this checks, at
build time, the windows desk accessories declare with "TW" (the 8 bytes
before their start: bottom and top rows, left and right x, the shadow in
them): its byte columns x rows.

Usage: svcheck.py SVFIT MODULE.mod ...   (SVFIT: the bytes allowed)
A module listed after --allow is reported but does not fail the build.

(0.561, 2026-11-10) Desk accessories open over the deskTop, which
redraws what is not kept (its recoverVector), or is read again if it was let
go: a window bigger than the area is reported, not refused. A runtime disk's
program with no recoverVector still has DoDlgBox's run-time check.

(0.699; the Kernal list item 3) "TM" in place of "TW": the window is
for a MOOH or CoCo 3 only, any size (the snapshot blocks keep what it
covers); not checked here, and LdDeskAcc does not start it on a stock
CoCo 2 (INSUFF_SPACE).
"""
import os
import sys


def tw(path):
    d = open(path, "rb").read()
    if d[:2] != b"\x87\xcd" or len(d) < 13:
        return None
    entry = d[9] << 8 | d[10]
    if entry < 8 or d[entry - 8:entry - 6] not in (b"TW", b"TM"):
        return None
    mooh = d[entry - 8:entry - 6] == b"TM"
    bot, top = d[entry - 6], d[entry - 5]
    left = d[entry - 4] << 8 | d[entry - 3]
    right = d[entry - 2] << 8 | d[entry - 1]
    cols = (right >> 3) - (left >> 3) + 1
    rows = bot - top + 1
    return cols, rows, cols * rows, mooh


def main():
    a = sys.argv[1:]
    fit = int(a.pop(0), 0)
    allow = set()
    if "--allow" in a:
        i = a.index("--allow")
        allow = {os.path.basename(x) for x in a[i + 1:]}
        a = a[:i]
    bad = []
    for p in a:
        r = tw(p)
        if r is None:
            continue
        cols, rows, n, mooh = r
        if mooh:                # (0.699) "TM": for a MOOH or CoCo 3 only
            if n > fit:         #   (the Kernal starts it on nothing else):
                print("svcheck: %s: %d bytes (%d x %d), for a MOOH or CoCo 3 only"
                      % (os.path.basename(p), n, cols, rows))
            continue
        if n > fit:
            name = os.path.basename(p)
            msg = "%s: its window is %d bytes (%d x %d), over %d" % (name, n, cols, rows, fit)
            print("svcheck: bigger than the area (kept in extended RAM or the pool, "
                  "else the deskTop redraws it) - " + msg)
            bad.append(msg)
    if not bad:
        print("svcheck: every window fits the save-under area (%d bytes)" % fit)


if __name__ == "__main__":
    main()
