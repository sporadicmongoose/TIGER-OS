#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkpub.py - tigerpub.inc, the part of the memory map programs may use.

Usage: mkpub.py OUT.inc

memmap.inc is the whole system's; most of it may move from one version to
the next. The names below are promised to programs. Their addresses come from
memmap.inc (and hw.inc, for values only), as mkvars.py takes the Kernal's
variables from kvars.inc: one source, so the two cannot differ. A name goes
in here only when it is meant to stay.
"""
import os
import re
import sys

INC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "include")
PUBLIC = [
    ("The screen", [
        ("scrWidth", "(2) its width in dots: never assume 256"),
        ("scrHeight", "its height in rows: never assume 192"),
        ("recoverVector", "(2) your routine that draws r2-r4 again (0: none)")]),
    ("The machine: ask for what it can do, not which one it is", [
        ("platCaps", "what it can do: the PC_ bits"),
        ("PC_MMU", "memory mapped in 8K blocks"),
        ("PC_TWO_TASKS", "two maps, switched by one register"),
        ("PC_CONST_RAM", "$E000-$FEFF the same RAM in every map"),
        ("PC_GIME_VIDEO", "the GIME's video modes"),
        ("PC_PALETTE", "colours that can be changed"),
        ("PC_FAST_CLOCK", "it runs at 1.79 MHz"),
        ("PC_CPU_6309", "a 6309 (the processor, not the machine)"),
        ("PC_RAM_BANKS", "RAM past the 64K for virtual memory"),
        ("tickRate", "frames a second, 60 or 50: k_ticks counts them")]),
    ("The document to open (dataFileName empty: none)", [
        ("dataFileName", "(17) its name"),
        ("dataDiskName", "(18) its disk's")]),
    ("GEOS's disk buffers, as the file calls leave them", [
        ("diskBlkBuf", "(256) a sector"),
        ("fileHeader", "(256) a file's header, or its record index"),
        ("curDirHead", "(256) the volume's header"),
        ("fileTrScTab", "(256) the track and sector table"),
        ("dirEntryBuf", "(30) a directory entry (FindFile)"),
        ("curRecord", "the record in use"),
        ("usedRecords", "how many there are"),
        ("fileWritten", "not 0: the record file was changed"),
        ("fileSize", "(2) its size in blocks"),
        ("numDrives", "drives; new programs: IO_DEVLIST"),
        ("driveType", "(4) each one's type; new programs: IO_DEVINFO")]),
    ("The user's choices (Settings): read, never write", [
        ("clkFmt", "the clock's and the date's form: the CLK_ bits"),
        ("CLK_24H", "24 hours"),
        ("CLK_DMY", "DD/MM/YY"),
        ("CLK_YMD", "YY-MM-DD (neither: MM/DD/YY)"),
        ("dblClkTime", "frames between a double-click's two")]),
]


def equates():
    val = {}
    for f in ("hw.inc", "memmap.inc"):
        for line in open(os.path.join(INC, f)):
            m = re.match(r"^(\w+)\s+equ\s+([^;\s]+)", line)
            if m:
                val[m[1]] = m[2]
    return val


def resolve(val, v, depth=0):
    if depth > 8:
        raise SystemExit("mkpub: %s goes round in circles" % v)
    total = 0
    for part in v.split("+"):
        if part.startswith("$"):
            total += int(part[1:], 16)
        elif part.isdigit():
            total += int(part)
        elif part in val:
            total += resolve(val, val[part], depth + 1)
        else:
            raise SystemExit("mkpub: cannot work out %s" % v)
    return total


def text():
    val = equates()
    out = ["; SPDX-FileCopyrightText: 2026 The TIGER contributors",
           "; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception",
           "; tigerpub.inc - the system's memory a program may use, by name only.",
           "; Made by tools/mkpub.py from TIGER's memory map: do not edit. A number in",
           "; brackets is a size in bytes; none, one byte."]
    for title, names in PUBLIC:
        out += [";", "; " + title]
        for n, what in names:
            if n not in val:
                raise SystemExit("mkpub: no %s in memmap.inc or hw.inc" % n)
            v = resolve(val, val[n])
            out.append("%-15s equ     %-15s ; %s" % (n, "$%04X" % v if v > 255 else "$%02X" % v, what))
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    open(sys.argv[1], "w").write(text())
