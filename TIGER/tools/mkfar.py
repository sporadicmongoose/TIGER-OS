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
independent and at most 8K; both are checked."""
import argparse, os, re, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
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


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--name", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--inc", required=True)
    p.add_argument("--lwasm", default=os.environ.get("LWASM", "lwasm"))
    p.add_argument("-I", dest="include", action="append", default=[])
    p.add_argument("sources", nargs="+")
    a = p.parse_args()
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
        if len(code) > SEG_MAX:
            sys.exit("mkfar: %s is %d bytes: a segment holds %d"
                     % (a.sources[n], len(code), SEG_MAX))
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
