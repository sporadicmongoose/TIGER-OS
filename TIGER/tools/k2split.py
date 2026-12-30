#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""k2split.py ALL.bin LISTING KERNAL.bin PIECES.bin - the Kernal in two parts
(2026-12-28; kernal/k2.asm, docs/kernal-parts.md): the assembled file is the
Kernal's image (piece 0 in its frame), then part 2's other pieces, each made
for the same frame. The image and all pieces, 0 first, are written apart; the
image gets their sum (k2_id), by which "Kernal Part 2" knows they belong.

The build stops here if
- code outside a piece names a label inside one (it must call the stub), or a
  piece one of another;
- a piece writes to itself (it is read again: what it kept would be lost), or
  has a variable (RMB, or a store to a label of its own);
- a piece has a JSR with an offset or by a pointer (k2_live looks for a BSR,
  LBSR, JSR ,X or JSR label before a return address);
- what an interrupt or reading a sector runs has got into a piece
  (kernal/stem.txt);
- there is more in the 64K than kernal/stem.txt allows: neither the stem's nor
  used all the time, so it belongs in a piece."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kpart                                            # noqa: E402

BASE, END = 0x9500, 0xFF00
STORES = "sta stb std stx sty stu sts clr inc dec neg com lsl asl lsr asr rol ror".split()


def lines(lst):
    """(address, bytes, file, label, op, argument) of each line of the listing"""
    for l in open(lst, errors="replace"):
        m = re.match(r"^\s+[0-9A-F]{4}\s.*?\):\d+\s+(K2_FRAME|k2_end0|kernal_end)\s+equ\b", l)
        if m:                                           # (the marks between the parts)
            yield (0, 0, "", m[1], "equ", "")
        m = kpart.LIN.match(l.rstrip("\n"))
        if not m or m[5][:1] in (";", "*"):
            continue
        t = re.match(r"^([^\s;*]*)(?:\s+([^\s;]+)(?:\s+(.*))?)?$", m[5])
        if t:
            yield (int(m[1], 16), len(m[2]) // 2, m[3], t[1].rstrip(":"), (t[2] or "").lower(), t[3] or "")


def main(all_, lst, kout, pout):
    eq = {}
    for l in open(lst, errors="replace"):
        m = re.match(r"^\s+([0-9A-F]{4})\s.*?\):\d+\s+(\w+)\s+equ\b", l)
        if m:
            eq[m[2]] = int(m[1], 16)
    frame, size = eq["K2_FRAME"], eq["K2_SIZE"]
    b = open(all_, "rb").read()
    n = END - BASE
    if (len(b) - n) % size or len(b) < n:
        sys.exit("k2split: %d bytes: not the image and whole pieces" % len(b))
    more = (len(b) - n) // size
    img, o = b[:n], frame - BASE
    pieces = [img[o:o + size]] + [b[n + i * size:n + (i + 1) * size] for i in range(more)]
    for i, p in enumerate(pieces):
        if p[-2:] != bytes((ord("K"), i)):
            sys.exit("k2split: piece %d doesn't end with its mark" % i)
    # which piece each line is in: -1 the part that stays
    at, home, rows, past, stubs = -1, {}, [], False, set()
    low, marks = 0, []
    for a, k, f, lab, op, arg in lines(lst):
        if op == "equ":
            if lab not in ("K2_FRAME", "k2_end0", "kernal_end"):
                continue
            at = {"K2_FRAME": 0, "k2_end0": -1}.get(lab, at)
            past = past or lab == "kernal_end"
            marks.append(lab)
            continue
        if past:                                        # (one after the other, each
            if a < low or at < 1:                       #   from the frame's start on)
                at = max(at, 0) + 1
            low = a
        if lab and not re.search(r"[@?$]", lab) and op != "equ":
            home[lab] = at
            if op == "bsr" and arg.split(";")[0].strip() == "k2_go":
                stubs.add(lab)
        rows.append((a, f, at, op, arg))
        if lab == "k2_id":
            idat = a
    if marks != ["K2_FRAME", "k2_end0", "kernal_end"] or home.get("d_Rstr") != 0 or home.get("p_DirSeek") != 1 \
            or home.get("p_LdApplic") != 2:
        sys.exit("k2split: the parts aren't where the listing should show them: %s" % marks)
    bad = []
    for a, f, at, op, arg in rows:
        if op in ("fcc", "fcn", "fcs", "equ", "include"):
            continue
        arg = re.sub(r"'.|\"[^\"]*\"|\$[0-9A-Fa-f]+", " ", arg.split(";")[0])
        for w in kpart.NAME.findall(arg):
            h = home.get(w, -1)
            if h >= 0 and h != at:
                bad.append("$%04X %s: %s is in piece %d" % (a, f, w, h))
            if h >= 0 and h == at and op in STORES and not arg.strip().startswith("["):
                bad.append("$%04X %s: %s is written, in piece %d" % (a, f, w, h))
        if at >= 0 and op == "jsr" and re.search(r"\[|[^abd ]\s*,", arg.strip().lower()):
            bad.append("$%04X %s: JSR %s: a form k2_live (kernal/k2.asm) can't tell" % (a, f, arg.strip()))
        if at >= 0 and op == "rmb":
            bad.append("$%04X %s: RMB in piece %d" % (a, f, at))
    kpart.K = lst
    P, W = kpart.load()
    seen = kpart.reach(P, W, kpart.MUST, kpart.STOP)
    for i in seen:
        for w in P[i]["labs"]:
            if home.get(w, -1) >= 0 or w in stubs:
                bad.append("%s is in part 2, and an interrupt or a sector's reading may run it (from %s)" % (w, seen[i]))
    bad += kpart.check()
    if bad:
        sys.exit("k2split: " + "\nk2split: ".join(bad))
    s, i = sum(sum(p) for p in pieces) & 0xFFFF, idat - BASE
    if img[i:i + 2] != b"\0\0":
        sys.exit("k2split: k2_id isn't where the listing says")
    open(kout, "wb").write(img[:i] + s.to_bytes(2, "big") + img[i + 2:])
    open(pout, "wb").write(b"".join(pieces))
    used = [len(p[:-2].rstrip(b"\0")) for p in pieces]
    print("Part 2: frame $%04X-$%04X; %s" % (frame, frame + size - 1, ", ".join(
        "piece %d: %d bytes, %d free" % (i, u, size - 2 - u) for i, u in enumerate(used))))


if __name__ == "__main__":
    main(*sys.argv[1:5])
