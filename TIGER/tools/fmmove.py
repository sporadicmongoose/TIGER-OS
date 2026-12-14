#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""fmmove.py IN OUT - deskTop code made File Manager code (docs/desktop-split.md,
0.645). The File Manager is assembled apart from the deskTop and linked to it
at run time (tools/fmsyms.py, tools/fmlink.py), so a deskTop label in moved
code is reached absolutely: X,pcr -> X (LEAx X,pcr -> LDx #X), [X,pcr] -> [X],
BSR/LBSR X -> JSR X, BRA/LBRA X -> JMP X, a conditional branch to X -> the
opposite branch over a JMP X. Labels the moved code defines itself stay
PC-relative. Prints the lines it changed."""
import glob, os, re, sys
src, out = sys.argv[1], sys.argv[2]
lines = open(src).read().split("\n")
own = set()
# the File Manager's other code is its own too: a call to it stays PC-relative
# (made absolute, it would jump to the module offset)
fm = [f for f in glob.glob("apps/fm/*.asm") + ["apps/filemgr.asm"]
      if os.path.abspath(f) != os.path.abspath(out)]
for f in fm:
    for l in open(f):
        m = re.match(r"([A-Za-z_][A-Za-z_0-9]*)\b", l)
        if m:
            own.add(m.group(1))
for l in lines:
    m = re.match(r"([A-Za-z_][A-Za-z_0-9]*)\b", l)
    if m:
        own.add(m.group(1))
INV = {"beq": "bne", "bne": "beq", "bcs": "bcc", "bcc": "bcs", "blo": "bhs", "bhs": "blo",
       "bhi": "bls", "bls": "bhi", "bmi": "bpl", "bpl": "bmi", "bvs": "bvc", "bvc": "bvs",
       "bgt": "ble", "ble": "bgt", "bge": "blt", "blt": "bge"}
res, n = [], 0
for l in lines:
    m = re.match(r"(\S*)(\s+)([a-zA-Z]+)(\s+)([^;\s]+)(.*)$", l)
    if not m or l.startswith(";") or not m.group(3):
        res.append(l)
        continue
    lab, sp1, op, sp2, arg, rest = m.groups()
    o = op.lower()
    new = None
    sym = re.match(r"\[?([A-Za-z_][A-Za-z_0-9]*)", arg)
    name = sym.group(1) if sym else None
    if name and name not in own:
        if o in ("bsr", "lbsr"):
            new = [(lab, "jsr", arg)]
        elif o in ("bra", "lbra"):
            new = [(lab, "jmp", arg)]
        elif o.lstrip("l") in INV and (o.startswith("b") or o.startswith("lb")) and o not in ("bsr", "lbsr"):
            b = o[1:] if o.startswith("lb") else o
            new = [(lab, INV[b], "*+5"), ("", "jmp", arg)]
        elif arg.endswith(",pcr") or arg.endswith(",pcr]"):
            if o in ("leax", "leay", "leau", "leas") and not arg.startswith("["):
                new = [(lab, "ld" + o[3], "#" + arg[:-4])]  # (0.741: the whole
                                        # expression; "name+7,pcr" lost its +7)
            else:
                new = [(lab, op, arg.replace(",pcr", ""))]
    if new:
        n += 1
        for i, (lb, op2, a2) in enumerate(new):
            res.append("%-15s %-7s %-15s%s" % (lb, op2, a2, rest if i == 0 else ""))
    else:
        res.append(l)
open(out, "w").write("\n".join(res))
print("fmmove: %d lines changed" % n)
