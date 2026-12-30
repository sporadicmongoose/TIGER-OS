#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""syspiece.py FIRST RAW... OUT - the system's own pieces, numbered from FIRST on
(how many the Kernal has of its own; SysPiece; docs/kernal-parts.md): each filled up to 2K, with its mark,
'K' and its number, at the end.

The build stops if a piece is over 2,046 bytes or doesn't begin with a table of
LBRAs, or if its listing (RAW with .lst) shows a variable (RMB, a store to a
label of its own) or a JSR with an offset or by a pointer (kernal/k2.asm,
k2_live)."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import k2split                                          # noqa: E402

SIZE = 2048


def check(raw, n):
    b, bad = open(raw, "rb").read(), []
    if len(b) > SIZE - 2:
        bad.append("%d bytes, %d too many" % (len(b), len(b) - SIZE + 2))
    if b[:1] != b"\x16":
        bad.append("it doesn't begin with a table of LBRAs")
    lst = raw[:-4] + ".lst"
    if os.path.exists(lst):
        rows = list(k2split.lines(lst))
        own = {r[3] for r in rows if r[3] and r[4] != "equ" and r[1]}
        for a, _, f, _, op, arg in rows:
            arg = arg.split(";")[0].strip()
            w = re.match(r"[<>]?(\w+)", arg)
            if op == "rmb" or (op in k2split.STORES and w and w[1] in own):
                bad.append("$%04X %s: %s %s: a variable" % (a, f, op.upper(), arg))
            if op == "jsr" and re.search(r"\[|[^abd ]\s*,", arg.lower()):
                bad.append("$%04X %s: JSR %s: a form k2_live can't tell" % (a, f, arg))
    if bad:
        sys.exit("\n".join("syspiece: %s: %s" % (os.path.basename(raw), x) for x in bad))
    print("System piece %d: %s, %d bytes, %d free" % (n, os.path.basename(raw), len(b), SIZE - 2 - len(b)))
    return b + bytes(SIZE - 2 - len(b)) + bytes((ord("K"), n))


def main(first, *more):
    out, b = more[-1], b""
    for n, raw in enumerate(more[:-1], int(first)):
        b += check(raw, n)
    open(out, "wb").write(b)


if __name__ == "__main__":
    main(*sys.argv[1:])
