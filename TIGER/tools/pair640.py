#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""pair640.py METRICS.txt WIDE.txt OUT.txt - the 640 screen's letters on the 320 one's
widths: every character exactly twice as many dots across as METRICS has places, so that
a program that measures its text by METRICS fits to the dot. Only the space after a
letter changes; a character whose own dots don't fit is METRICS' own, two dots to one."""
import sys


def load(p):
    L = open(p).read().split("\n"); h = int(L[0].split()[1]); g = {}; i = 1
    while i < len(L) and L[i].startswith("char"):
        g[int(L[i].split()[1])] = L[i + 1:i + 1 + h]; i += 1 + h
    return L[0], g


head, m = load(sys.argv[1]); head2, w = load(sys.argv[2])
assert head == head2
out = head + "\n"
for c in sorted(m):
    n = 2 * len(m[c][0]); r = w.get(c)
    if r is None or max([x.rfind("#") for x in r]) >= n:
        r = ["".join(q * 2 for q in x) for x in m[c]]
        print("two dots to one:", c, repr(chr(c)))
    r = [(x + "." * n)[:n] for x in r]
    out += "char %d %r\n%s\n" % (c, chr(c), "\n".join(r))
open(sys.argv[3], "w").write(out)
