#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkvlirt.py OUT - "VLIR Test", the test VLIR file for VM Test's in-memory
VLIR case (0.684; apps/vmtest.asm vlirt): record 0 INCA, a far call to
record 1 (SWI3 / 1 / 0), INCA, RTS; record 1 INCA x 3, RTS; record 2 300
bytes, byte i = i AND 255. On the test disk only."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geosfonts
recs = {0: bytes([0x4C, 0x11, 0x3F, 0x01, 0x00, 0x00, 0x4C, 0x39]),
        1: bytes([0x4C, 0x4C, 0x4C, 0x39]),
        2: bytes(i & 255 for i in range(300))}
open(sys.argv[1], "wb").write(geosfonts.vlir_file("VLIR Test", 7, recs, class_name=b"VLIR Test"))
