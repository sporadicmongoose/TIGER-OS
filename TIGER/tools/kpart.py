#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""kpart.py - the Kernal in two parts (2026-12-27): which of its routines a
page-in, an interrupt or the main loop can reach, by the build's listing.
What is reached must stay in the 64K; the rest may go to 24-bit memory.
From TIGER/, after make:

  tools/kpart.py [-v] [ROOT ...]        (no ROOT: the lists of kernal/stem.txt)
  tools/kpart.py waiting                what waits for the cap, routine by routine

It follows every label a line names (calls, branches, addresses taken), so
it errs on the side of staying. A jump through a register or a vector is not
seen: name its target as a root."""
import collections
import os
import re
import sys

K = "build/coco2/kernal720.lst"
LIN = re.compile(r"^([0-9A-F]{4}) ([0-9A-F]*)\s*\(\s*(.*?)\):(\d+)(?: {9}|\s)(.*)$")
NAME = re.compile(r"(?<![\w$@?.'])([A-Za-z_][\w$@?.]*)")
ENDS = ("rts", "rti", "jmp", "bra", "lbra")
DATA = ("fcb", "fdb", "fqb", "fcc", "fcn", "fcs", "rmb", "zmb", "zmd", "fill")


def load():
    pieces, where, cur, ended, call = [], {}, None, True, False
    for l in open(K, errors="replace"):
        m = LIN.match(l.rstrip("\n"))
        if not m:
            continue
        addr, code, f, _, text = m.groups()
        m = re.match(r"^([^\s;*]*)(?:\s+([^\s;]+)(?:\s+(.*))?)?$", text)
        if not m or text[:1] in ";*":
            continue
        lab, op, arg = m[1].rstrip(":"), (m[2] or "").lower(), m[3] or ""
        if op in ("equ", "set", "include", "macro", "endm", "pragma", "setdp", "org"):
            continue
        if lab and not re.search(r"[@?$]", lab):
            if ended or cur is None or f != cur["f"]:
                if cur and not ended:       # it runs on into this one
                    cur["refs"].add(lab)
                cur = {"f": f, "n": 0, "refs": set(), "labs": [], "a": int(addr, 16)}
                pieces.append(cur)
            cur["labs"].append(lab)
            where[lab] = len(pieces) - 1
        if cur is None:
            continue
        cur["n"] += len(code) // 2
        if op in ("fcc", "fcn", "fcs"):
            arg = ""
        else:
            arg = re.sub(r"'.|\"[^\"]*\"|\$[0-9A-Fa-f]+", " ", arg.split(";")[0])
        cur["refs"] |= set(NAME.findall(arg))
        if op:
            # (2026-12-28) data right after a call, with no label, is the
            # call's (jsr k_IOCall / fcb n): the code goes on after it
            call = op in ("jsr", "bsr", "lbsr") or (call and op in DATA and not lab)
            ended = op in ENDS or (op == "puls" and "pc" in arg.lower()) or (op in DATA and not call)
    return pieces, where


def reach(pieces, where, roots, stops=()):
    todo, seen = [where[r] for r in roots if r in where], {}
    for r in roots:
        if r in where:
            seen[where[r]] = r
    while todo:
        p = todo.pop()
        for n in pieces[p]["refs"]:
            q = where.get(n)
            if q is not None and q not in seen and n not in stops:
                seen[q] = pieces[p]["labs"][0]
                todo.append(q)
    return seen


# The lists are in kernal/stem.txt (2026-12-30), with a reason for each.
def stem(path=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "kernal", "stem.txt")):
    """{section: {name: number or reason}} of kernal/stem.txt"""
    out, sec = {}, None
    for i, l in enumerate(open(path)):
        l = l.split("#")[0].split()
        if not l:
            continue
        if l[0][0] == "[":
            sec = out.setdefault(l[0].strip("[]"), {})
        elif sec is None or l[0] in sec:
            sys.exit("%s, line %d: no section, or %s twice" % (path, i + 1, l[0]))
        else:
            sec[l[0]] = " ".join(l[1:])
    return out


LISTS = stem()
MUST, STOP, CALLED, WANT = (list(LISTS[k]) for k in ("stem", "not-followed", "called", "often"))
LEEWAY = 24             # bytes a file may grow by before the list has to be changed


def parts(cap=("dlgbox.asm", "dirs.asm", "progs.asm")):
    """Each routine near and of which kind: {kind: {file: [(bytes, name)]}}"""
    P, W = load()
    s = reach(P, W, MUST, STOP)
    o = reach(P, W, MUST + WANT, STOP + CALLED)
    out = {k: collections.defaultdict(list) for k in ("tables", "stem", "often", "waiting", "cap")}
    for i, p in enumerate(P):
        f = os.path.basename(p["f"])
        k = "tables" if f.endswith("jt.inc") else "cap" if f in cap else "stem" if i in s else "often" if i in o else "waiting"
        out[k][f].append((p["n"], p["labs"][0]))
    return out, W


def check(lists=None, quiet=False):
    """What is near and has no business there: a list of complaints (make
    stops on them). Called for each Kernal by tools/k2split.py."""
    lists = lists or LISTS
    now, W = parts()
    bad = ["kernal/stem.txt names %s: there is no such label" % r
           for k in ("stem", "often", "called") for r in lists[k] if r not in W]
    sums = {k: sum(n for l in v.values() for n, _ in l) for k, v in now.items()}
    for k in ("stem", "often"):
        most = int(lists["at-most"][k])
        if sums[k] > most:
            bad.append("the part '%s' is %d bytes, at most %d: something new is reached from it" % (k, sums[k], most))
    for f, l in now["waiting"].items():
        n, most = sum(a for a, _ in l), int(lists["waiting"].get(f, 0))
        if n > most + LEEWAY:
            bad.append("kernal/%s: %d bytes in the 64K that are neither the stem's nor used all the time, %d are allowed. "
                       "New code goes into a piece of the cap (docs/kernal-parts.md)" % (f, n, most))
    if not quiet:
        print("Kernal: jump tables %(tables)d, stem %(stem)d, used all the time %(often)d, still waiting for the cap %(waiting)d, "
              "in the cap %(cap)d bytes" % sums)
        low = [f for f, m in lists["waiting"].items() if sum(a for a, _ in now["waiting"].get(f, [])) < int(m) - 2 * LEEWAY]
        if low:
            print("kernal/stem.txt can be lowered: %s" % ", ".join(low))
    return bad


if __name__ == "__main__":
    if sys.argv[1:] == ["waiting"]:
        for f, l in sorted(parts()[0]["waiting"].items(), key=lambda x: -sum(n for n, _ in x[1])):
            print("%-14s %5d  %s" % (f, sum(n for n, _ in l), " ".join("%s:%d" % (b, a) for a, b in l)))
        sys.exit()
    P, W = load()
    tot = sum(p["n"] for p in P)
    a = [x for x in sys.argv[1:] if x != "-v"]
    sets = [("asked for", a)] if a else [("cannot leave", MUST), ("... and too often used", MUST + WANT)]
    for what, roots in sets:
        miss = [r for r in roots if r not in W]
        if miss:
            print("kpart: (no such label: %s)" % " ".join(miss))
        s = reach(P, W, roots, STOP + (CALLED if len(roots) > len(MUST) else []))
        by, all_ = collections.Counter(), collections.Counter()
        for i, p in enumerate(P):
            all_[p["f"]] += p["n"]      # (the jump tables' addresses are fixed)
            by[p["f"]] += p["n"] if i in s or p["f"].endswith("jt.inc") else 0
        n = sum(by.values())
        print("%s: %d bytes of %d stay, %d may go" % (what, n, tot, tot - n))
        for f, k in all_.most_common():
            print("  %-18s %5d stay %5d go" % (f, by[f], k - by[f]))
        if "-v" in sys.argv:
            for p in sorted(s, key=lambda p: P[p]["a"]):
                print("  %04X %4d %-14s from %-14s %s" % (P[p]["a"], P[p]["n"], P[p]["labs"][0], s[p], P[p]["f"]))
