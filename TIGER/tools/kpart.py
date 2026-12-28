#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""kpart.py - the Kernal in two parts (2026-12-27): which of its routines a
page-in, an interrupt or the main loop can reach, by the build's listing.
What is reached must stay in the 64K; the rest may go to 24-bit memory.
From TIGER/, after make:

  tools/kpart.py [-v] [ROOT ...]        (no ROOT: the two sets below)

It follows every label a line names (calls, branches, addresses taken), so
it errs on the side of staying. A jump through a register or a vector is not
seen: name its target as a root."""
import collections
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


# What a page-in or an interrupt runs: none of it may be in part 2.
MUST = """k_irq kb_mscan rbf_read_lsn rbf_write_lsn rrl_1 rwl_1 dk_rw dk_stx geos_to_phys k_SetDevice rbf_mount
          k_VMMap k_VMUnmap fc_swi3 mm_alloc mm_rel mm_free_pages mooh_xfer
          k_EnterTurbo dv_flags xc_wdk""".split()
# Ways out of it that are not taken during it: a program left for the
# deskTop after the interrupt's end, a module loaded that is resident (the
# VM Manager on a HyFS system drive), a box after a failure.
STOP = "vid_exit k_warm md_load md_unload_all k_ErrorBox DoDlgBox EnterDeskTop k_EnterDeskTop k_Panic".split()
# (kb_mscan: through kbDrvV.)
# The main loop and drawing only call these: a stub into part 2 will do.
CALLED = "k_LdDeskAcc k_FindFile k_ReadFile k_GetFile k_LdApplic k_RstrAppl".split()
# What is too often used to wait for: the pointer, menus, basic drawing.
WANT = """k_MainLoop ml_loop spr_draw k_DoMenu k_DoIcons k_PutString k_PutChar k_Rectangle k_FrameRectangle k_HorizontalLine
          k_VerticalLine k_InvertRectangle k_BitmapUp k_DrawLine k_GetString""".split()

if __name__ == "__main__":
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
