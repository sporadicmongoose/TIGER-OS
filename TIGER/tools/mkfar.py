#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkfar.py - build a program's far segments (docs/virtual-memory.md).
(2026-12-23: far calls written by name, no segment numbers or offsets by hand)

  mkfar.py --name "Prog Data" --out prog.bin --inc prog.inc seg0.asm seg1.asm ...

Each source is one segment, numbered in the order given. In a source:
        farcall label       call label, in whatever segment has it
        export  label       let the main program call label: the .inc gets
                            label_SEG and label_OFF
The output is the VLIR file for VMLoadVLIR. A segment must be position
independent and at most 8K; both are checked.

  mkfar.py --auto --name "Prog Data" --out prog.bin --inc prog.inc prog.asm

--auto takes one source and cuts it into segments itself (tools/farsplit.py).
Write it as one program: plain lbsr, bsr and jsr; those that end up crossing
segments become far calls. export the routines the main program calls."""
import argparse, os, re, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import farsplit
import geosfonts

SEG_MAX, SEGS = 8192, 64
FAR = re.compile(r"^(\w*)[ \t]+farcall[ \t]+(\w+)[ \t]*(;.*)?$")
EXP = re.compile(r"^[ \t]+export[ \t]+(\w+)[ \t]*(;.*)?$")
LAB = re.compile(r"^([A-Za-z_]\w*)(?![\w])(?![ \t]+(?:equ|set|macro)\b)")


def assemble(a, text, org, tmp):
    src, out, lst = (os.path.join(tmp, "s." + e) for e in ("asm", "bin", "lst"))
    with open(src, "w") as f:
        f.write(" org $%04X\n" % org + text)
    cmd = [a.lwasm, "--raw", "--list=" + lst, "--symbols", "-o", out, src]
    cmd += ["-I" + d for d in a.include + [tmp]]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stderr.strip())
    with open(out, "rb") as f:
        code = f.read()
    syms = {}
    with open(lst) as f:
        for line in f:
            m = re.match(r"\[\s*[A-Za-z]*\s*\]\s+(\w+)\s+([0-9A-F]{4})\b", line)
            if m:
                syms[m.group(1)] = int(m.group(2), 16)
    return code, syms


def split(a, tmp):
    """the one source cut into segment sources in tmp -> their paths"""
    if len(a.sources) != 1:
        sys.exit("mkfar: --auto takes one source")
    with open(a.sources[0]) as f:
        text = f.read().split("\n")
    exports = []
    for i, line in enumerate(text):
        m = EXP.match(line)
        if m:
            exports.append(m.group(1))
            text[i] = ""
    shared, pieces, where = farsplit.cut(text)
    if not exports:
        sys.exit("mkfar: --auto needs an 'export label' for the main program to call")
    for name in exports:
        if name not in where:
            sys.exit("mkfar: export: %s is not a label" % name)
    head = [ln.text for ln in shared]
    groups = farsplit.group(pieces, where, exports)

    def source(ps, seg_of):
        """the lines of a segment holding pieces ps"""
        out = list(head)
        for p in ps:
            for ln in pieces[p]:
                name = ln.call_to()
                if name in where and seg_of(p) != seg_of(where[name]):
                    out.append("%s farcall %s" % (ln.label, name))
                elif name in where and ln.op == "jsr":
                    out.append("%s lbsr %s" % (ln.label, name))
                else:
                    out.append(ln.text)
        return out

    owner = {p: g for g, ps in enumerate(groups) for p in ps}
    sizes = []
    for ps in groups:
        probe = [FAR.sub(lambda m: m.group(1) + " swi3\n fcb 0\n fdb 0", x)
                 for x in source(ps, owner.get)]
        sizes.append(len(assemble(a, "\n".join(probe) + "\n", 0, tmp)[0]))
        if sizes[-1] > a.seg_max:
            names = [ln.label for p in ps for ln in pieces[p] if ln.label]
            sys.exit("mkfar: %d bytes must share a segment, which holds %d: %s ... "
                     "(they branch to or take addresses in each other)"
                     % (sizes[-1], a.seg_max, ", ".join(names[:8])))
    segs = farsplit.pack(groups, sizes, pieces, where, a.seg_max)
    at = {p: n for n, ps in enumerate(segs) for p in ps}
    crossing = set(exports)
    for p, lines in enumerate(pieces):
        for ln in lines:
            name = ln.call_to()
            if name in where and at[p] != at[where[name]]:
                crossing.add(name)
    for name in sorted(crossing):
        farsplit.stack_check(pieces, where, name)
    paths = []
    for n, ps in enumerate(segs):
        paths.append(os.path.join(tmp, "auto%d.asm" % n))
        out = source(ps, at.get)
        out += [" export %s" % e for e in exports if at[where[e]] == n]
        with open(paths[-1], "w") as f:
            f.write("\n".join(out) + "\n")
    return paths


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--name", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--inc", required=True)
    p.add_argument("--lwasm", default=os.environ.get("LWASM", "lwasm"))
    p.add_argument("-I", dest="include", action="append", default=[])
    p.add_argument("--auto", action="store_true")
    p.add_argument("--seg-max", type=int, default=SEG_MAX, help="(tests: smaller segments)")
    p.add_argument("sources", nargs="+")
    a = p.parse_args()
    with tempfile.TemporaryDirectory() as auto:
        if a.auto:
            a.include.append(os.path.dirname(os.path.abspath(a.sources[0])))
            a.sources = split(a, auto)
        link(a)


def link(a):
    if len(a.sources) > SEGS:
        sys.exit("mkfar: more than %d segments" % SEGS)

    lines, where, exports, calls = [], {}, [], []
    for n, path in enumerate(a.sources):
        with open(path) as f:
            text = f.read().split("\n")
        for i, line in enumerate(text):
            m = LAB.match(line)
            if m:
                where.setdefault(m.group(1), []).append(n)
            m = EXP.match(line)
            if m:
                exports.append(("%s:%d" % (path, i + 1), m.group(1)))
                text[i] = ""
            m = FAR.match(line)
            if m:
                calls.append((n, i, m.group(1), m.group(2)))
        lines.append(text)

    def target(label, at):
        segs = where.get(label, [])
        if len(segs) != 1:
            sys.exit("mkfar: %s: %s is %s" % (at, label,
                     "in no segment" if not segs else "in more than one segment"))
        return segs[0]

    def build(tmp, offs, org):
        for n, i, label, name in calls:
            seg = target(name, "%s:%d" % (a.sources[n], i + 1))
            lines[n][i] = "%s swi3\n fcb %d\n fdb %d" % (label, seg, offs.get(name, 0))
        return [assemble(a, "\n".join(t) + "\n", org, tmp) for t in lines]

    with tempfile.TemporaryDirectory() as tmp:
        offs = {}
        for at, name in exports:
            target(name, at)
        first = build(tmp, offs, 0)
        for name, segs in where.items():
            if len(segs) == 1 and name in first[segs[0]][1]:
                offs[name] = first[segs[0]][1][name]
        for name in [c[3] for c in calls] + [e[1] for e in exports]:
            if name not in offs:
                sys.exit("mkfar: no offset found for " + name)
        low = build(tmp, offs, 0)
        high = build(tmp, offs, 0x4000)

    for n, ((code, _), (moved, _)) in enumerate(zip(low, high)):
        if len(code) > a.seg_max:
            sys.exit("mkfar: %s is %d bytes: a segment holds %d"
                     % (a.sources[n], len(code), a.seg_max))
        if code != moved:
            at = next((i for i, (x, y) in enumerate(zip(code, moved)) if x != y), 0)
            sys.exit("mkfar: %s is not position independent (near offset $%04X)"
                     % (a.sources[n], at))

    recs = {n: code for n, (code, _) in enumerate(low)}
    name = a.name.encode("ascii")
    with open(a.out, "wb") as f:
        f.write(geosfonts.vlir_file(a.name, 7, recs, class_name=name))
    with open(a.inc, "w") as f:
        f.write("FAR_SEGS        equ     %d\n" % len(recs))
        for _, label in exports:
            f.write("%-15s equ     %d\n%-15s equ     $%04X\n"
                    % (label + "_SEG", where[label][0], label + "_OFF", offs[label]))
    print("mkfar: %d segments, %d bytes, %d far calls"
          % (len(recs), sum(map(len, recs.values())), len(calls)))


if __name__ == "__main__":
    main()
