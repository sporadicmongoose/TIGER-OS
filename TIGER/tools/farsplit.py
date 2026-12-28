# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""farsplit.py - one assembly source cut into far segments, for mkfar.py
--auto (docs/virtual-memory.md). (2026-12-23)

The source is cut only where control cannot run on. Two pieces stay together
if one branches to the other, takes an address in it, or both are data next
to each other. So only lbsr, bsr and jsr cross segments, as far calls."""
import re, sys

LINE = re.compile(r"^([^\s;*]*)(?:\s+([^\s;]+)(?:\s+(.*))?)?$")
NAME = re.compile(r"(?<![\w$@?.'])([A-Za-z_][\w$@?.]*)")
CALLS = ("lbsr", "bsr", "jsr")
ENDS = ("rts", "rti", "jmp", "bra", "lbra")
DATA = ("fcb", "fdb", "fqb", "fcc", "fcn", "fcs", "rmb", "zmb", "zmd", "fill")
SHARED = ("equ", "set", "include", "setdp", "pragma")
REFUSED = ("org", "end", "section", "ends", "endsection")
SIZE = {"a": 1, "b": 1, "cc": 1, "dp": 1, "d": 2, "x": 2, "y": 2, "u": 2, "s": 2, "pc": 2}


class Line:
    def __init__(self, n, text):
        self.n, self.text = n, text.rstrip()
        self.label = self.op = self.arg = ""
        if self.text and self.text.lstrip()[0] not in ";*":
            m = LINE.match(self.text)
            if m:
                self.label = m.group(1).rstrip(":")
                self.op = (m.group(2) or "").lower()
                rest = self.text[m.start(2):].split(None, 1) if m.group(2) else []
                self.arg = rest[1] if len(rest) > 1 else ""
                if self.op not in ("fcc", "fcn", "fcs"):
                    self.arg = self.arg.split()[0] if self.arg.split() else ""

    def refs(self):
        if self.op in ("fcc", "fcn", "fcs", "include", "pragma"):
            return []
        return NAME.findall(re.sub(r"'.|\"[^\"]*\"|\$[0-9A-Fa-f]+", " ", self.arg))

    def ends_flow(self):
        return self.op in ENDS or (self.op == "puls" and "pc" in self.arg.lower().split(","))

    def call_to(self):
        if self.op in CALLS:
            m = re.match(r"^>?([A-Za-z_]\w*)(,pcr)?$", self.arg, re.I)
            if m:
                return m.group(1)
        return None


def die(line, why):
    sys.exit("mkfar: line %d: %s" % (line.n, why))


def cut(text):
    """-> the shared lines, the pieces (lists of lines), label -> piece"""
    shared, pieces, where = [], [[]], {}
    macro, ended, last, inline, called = False, True, "", False, False
    for n, raw in enumerate(text, 1):
        ln = Line(n, raw)
        if macro or ln.op == "macro":
            shared.append(ln)
            macro = ln.op != "endm"
            continue
        if ln.op in SHARED:
            shared.append(ln)
            continue
        if ln.op in REFUSED:
            die(ln, "'%s' cannot be split" % ln.op)
        if ln.label and not re.search(r"[@?$]", ln.label):
            if ended and pieces[-1]:
                pieces.append([])
            where[ln.label] = len(pieces) - 1
        pieces[-1].append(ln)
        if ln.op:
            inline = not ln.label and ln.op in DATA and (inline or called)   # a call's own data
            called = ln.op in CALLS
            ended = ln.ends_flow() or (ln.op in DATA and not inline)
            last = ln.op
    for ln in shared:
        for name in ln.refs():
            if name in where:
                die(ln, "a shared line uses the label %s, which has one segment only" % name)
    return shared, pieces, where


def group(pieces, where, exports):
    """pieces that must share a segment -> a list of sorted piece lists"""
    top = list(range(len(pieces)))

    def find(i):
        while top[i] != i:
            top[i] = top[top[i]]
            i = top[i]
        return i

    def join(i, j):
        top[find(i)] = find(j)

    def is_data(p):
        return all(ln.op in DATA or not ln.op for ln in pieces[p])

    for p, lines in enumerate(pieces):
        for ln in lines:
            call = ln.call_to()
            for name in ln.refs():
                if name in where and name != call:
                    join(p, where[name])
        if p and is_data(p) and is_data(p - 1):
            join(p, p - 1)
    groups = {}
    for p in range(len(pieces)):
        groups.setdefault(find(p), []).append(p)
    return sorted(groups.values())


def pack(groups, sizes, pieces, where, limit):
    """groups that call each other most go together; then first fit"""
    owner = {p: g for g, ps in enumerate(groups) for p in ps}
    weight = {}
    for p, lines in enumerate(pieces):
        for ln in lines:
            name = ln.call_to()
            if name in where and owner[p] != owner[where[name]]:
                key = tuple(sorted((owner[p], owner[where[name]])))
                weight[key] = weight.get(key, 0) + 1
    seg = {g: [g] for g in range(len(groups))}
    size = dict(enumerate(sizes))
    at = {g: g for g in range(len(groups))}
    for (i, j), _ in sorted(weight.items(), key=lambda kv: (-kv[1], kv[0])):
        a, b = at[i], at[j]
        if a != b and size[a] + size[b] <= limit:
            seg[a] += seg.pop(b)
            size[a] += size.pop(b)
            for g in seg[a]:
                at[g] = a
    bins = []
    for s in sorted(seg, key=lambda s: min(seg[s])):
        for b in bins:
            if b[0] + size[s] <= limit:
                b[0] += size[s]
                b[1] += seg[s]
                break
        else:
            bins.append([size[s], list(seg[s])])
    return [sorted(p for g in b[1] for p in groups[g]) for b in sorted(bins, key=lambda b: min(b[1]))]


def stack_check(pieces, where, name):
    """a far-called routine must not reach the stack under its own pushes: a
    far call puts other bytes there (arguments, the return address)"""
    lines = pieces[where[name]]
    i = next(i for i, ln in enumerate(lines) if ln.label == name)
    depth = 0
    for ln in lines[i:]:
        regs = [SIZE.get(r, 0) for r in ln.arg.lower().split(",")]
        m = re.match(r"^\[?(-?\w*),s(\+*)\]?$", ln.arg, re.I)
        if ln.op == "pshs":
            depth += sum(regs)
        elif ln.op == "puls":
            used = sum(regs) - (2 if "pc" in ln.arg.lower().split(",") else 0)
            if used > depth:
                die(ln, "%s is called from another segment and pulls what it did not push" % name)
            depth -= used
        elif ln.op == "leas" and re.match(r"^-?\d+,s$", ln.arg, re.I):
            depth -= int(ln.arg.split(",")[0])
            if depth < 0:
                die(ln, "%s is called from another segment and drops the caller's stack" % name)
        elif m:
            off = m.group(1)
            if off.lstrip("-").isdigit() or not off:
                if int(off or 0) >= depth or (m.group(2) and len(m.group(2)) > depth):
                    die(ln, "%s is called from another segment and reads the caller's stack" % name)
        if ln.ends_flow():
            break
