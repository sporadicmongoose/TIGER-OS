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

**Licence:** the GNU General Public License, version 2 or later. It comes with
no warranty. Thistle is a project of its own, by the TIGER contributors; TIGER
is not part of it. Ask them for its source.

`thistle.dsk` is what Thistle's own build makes (version 0.1, 27 December 2026,
SHA-256 at the end). `tools/mkthistle.py` makes the hard drive the first choice
on TIGER's copy; nothing else is changed.

    f179efbabfb4dec1bfe0e5614e00a5ed0f6f30a8bfcff4989d534ba4c77e0bdd
