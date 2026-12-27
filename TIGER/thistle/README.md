<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later
-->
# Thistle, on TIGER's disks

Thistle is a boot manager and setup program for the Color Computer 1, 2 and 3.
Its menu starts TIGER from a hard drive, and it gives TIGER the date, the time
and the machine's settings.

**Use:** put THISTLE.DSK in drive 0 and TIGERHD.VHD as the hard drive (IDE, or
an emulator's), then type `DOS`. TIGER starts by itself after ten seconds; ENTER
starts it at once, BREAK opens Setup.

**Licence:** the GNU General Public License, version 2 or later (LICENSE in
the source). It comes with no warranty. Thistle is a project of its own, by the
TIGER contributors.

**Source:** `thistle-0.1-source.tar.gz`, in TIGER's repository (TIGER/thistle)
and in each release; in the zips it is THISTLE.TGZ. With Python 3 and lwtools:

    tar -xzf thistle-0.1-source.tar.gz
    cd thistle-0.1
    python3 tools/build.py [path to lwasm]

makes build/thistle.dsk. TIGER's copy has the hard drive as the first choice in
the menu; nothing else is changed. TIGER's tools/mkthistle.py does that, and
`make build/coco2/thistle.dsk` in TIGER's source does both.
