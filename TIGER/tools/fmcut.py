#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""fmcut.py FIRST LAST NAME [NOSTUB...] - move deskTop code to the File Manager
(docs/desktop-split.md, 0.650).

FIRST, LAST: the first and last label of the range in apps/desktop/desktop.asm
(the range ends at the line before the next column-0 label after LAST, or
LAST's last line). Its code moves to apps/fm/NAME.asm (made File Manager code
by tools/fmmove.py); its data (fcb, fdb, fcc, fcn, zmb, rmb, equ and their
labels) stays in the deskTop, so dialog tables keep their offsets from the
deskTop's base (appBase is the deskTop's while the File Manager runs). Each
moved label the rest of the deskTop (its .asm and .inc files) still names
gets a stub in the deskTop where the code was: "label ldb #FM_n / lbra
fm_call" (B is the routine: a routine given B must not be an entry). The
routines are numbered after the File Manager's last (apps/filemgr.asm fm_tab)
and added there, with their FM_ equates in the deskTop."""
import os, re, subprocess, sys
first, last, name = sys.argv[1:4]
nostub = set(sys.argv[4:])
VER = re.search(r'fcc\s+"(\d+\.\d+)"', open("include/version.inc").read()).group(1)
D = os.environ.get("FMCUT_SRC", "apps/desktop/desktop.asm")  # (0.737) another deskTop file
DT = "apps/desktop/desktop.asm"
src = open(D).read().split("\n")
lab = lambda l: (re.match(r"([A-Za-z_][A-Za-z_0-9]*)\b", l) or [None, None])[1]
i0 = next(i for i, l in enumerate(src) if lab(l) == first)
iL = next(i for i, l in enumerate(src) if lab(l) == last)
i1 = iL + 1
while i1 < len(src) and not lab(src[i1]):
    i1 += 1
DATA = re.compile(r"\s+(fcb|fdb|fcc|fcn|fcs|zmb|rmb|equ)\b", re.I)
code, data, moved = [], [], set()
for l in src[i0:i1]:
    body = l.split(";")[0]
    isdata = bool(DATA.match(body[len(lab(l) or ""):])) if body.strip() else None
    if isdata is None:                  # a comment or a blank line: with
        (data if data and data[-1] is not None and not code else code).append(l)
        continue
    if isdata:
        data.append(l)
    else:
        code.append(l)
        if lab(l):
            moved.add(lab(l))
# (0.741) the range must not end in the middle of a routine: its last
# instruction ends it (rts, a jump, puls ...pc), or the moved code runs off
# its end (dt_ftypes lost its loop: LAST must be the routine's last label)
lastop = [l.split(";")[0].split() for l in code if l.split(";")[0].strip()]
lastop = lastop[-1] if lastop else []
ops = [w.lower() for w in lastop]
if not any(o in ("rts", "rti", "jmp", "bra", "lbra") for o in ops) and not (
        "puls" in ops and ops[-1].endswith("pc")):
    sys.exit("fmcut: the range ends with %r, which falls through: give the "
             "routine's last label as LAST" % " ".join(lastop))
# who outside the range names a moved label
rest = src[:i0] + src[i1:]
others = "\n".join(rest)
for f in os.listdir("apps/desktop"):
    if os.path.join("apps/desktop", f) == D:
        continue
    if f.endswith(".inc") or f.endswith(".asm"):
        others += "\n" + open(os.path.join("apps/desktop", f)).read()
others += "\n" + open("apps/desktop.asm").read()
entries = [m for m in sorted(moved) if m not in nostub and re.search(r"\b%s\b" % re.escape(m), others)]
# number them after fm_tab's last
F = "apps/filemgr.asm"
fm = open(F).read()
n = 1 + max(int(x) for x in re.findall(r"^\S*\s+fdb\s+\S+\s+;\s*(\d+) FM_", fm, re.M))
stubs, eq, tab = [], [], []
for k, e in enumerate(entries):
    num = n + k
    sym = "FM_" + e.upper()
    eq.append("%-15s equ     %d               ; (%s) %s" % (sym, num, VER, name))
    stubs += ["%-15s ldb     #%s" % (e, sym), "                lbra    fm_call"]
    tab.append("                fdb     %-15s ; %d %s (%s)" % (e, num, sym, name))
# the deskTop: data and stubs where the range was
new = ["; (%s) moved to the File Manager: apps/fm/%s.asm (tools/fmcut.py)" % (VER, name)] + stubs + data
src = src[:i0] + new + src[i1:]
t = "\n".join(src)
open(D, "w").write(t)
# the new FM_ equates just before fm_call, in desktop.asm
if eq:
    t = open(DT).read()
    k = t.index("\nfm_call ")
    t = t[:k] + "\n" + "\n".join(eq) + t[k:]
    open(DT, "w").write(t)
# the File Manager: the code, its table entries, the include
tmp = "/tmp/fmcut_%s.in" % name
open(tmp, "w").write("\n".join(code) + "\n")
subprocess.run([sys.executable, "tools/fmmove.py", tmp, "apps/fm/%s.asm" % name], check=True)
lastfdb = list(re.finditer(r"^\S*\s+fdb\s+\S+\s+;\s*\d+ FM_.*$", fm, re.M))[-1]
fm = fm[:lastfdb.end()] + "\n" + "\n".join(tab) + fm[lastfdb.end():]
inc = list(re.finditer(r'^\s+include\s+"fm/\S+".*$', fm, re.M))[-1]
fm = fm[:inc.end()] + '\n                include "fm/%s.asm" ; (%s)' % (name, VER) + fm[inc.end():]
open(F, "w").write(fm)
print("fmcut: %d code lines moved, %d data lines kept, entries: %s" % (len(code), len(data), " ".join(entries)))
