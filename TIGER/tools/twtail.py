#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""twtail.py MODULE.mod LISTING OUT - TigerWRITE's drawing and editing code
(TigerWRITE 0.032): the module's bytes from tw_tail (a page boundary) to its
end, written as the plain file "TW Code" that TigerWRITE reads back after
giving those pages to the File Selector (apps/tigerwrite/tigerwrite.asm,
tw_out/tw_in). The bytes are the module's own, CRC included."""
import re
import sys

mod, lst, out = sys.argv[1:4]
off = None
for line in open(lst):
    m = re.match(r"^\s+([0-9A-F]{4})\s.*\btw_tail\s+equ\b", line)
    if m:
        off = int(m.group(1), 16)
if off is None or off % 256:
    sys.exit("twtail: tw_tail not found, or not on a page boundary")
data = open(mod, "rb").read()
open(out, "wb").write(data[off:])
print("%s: %d bytes from $%04X of %s" % (out, len(data) - off, off, mod))
