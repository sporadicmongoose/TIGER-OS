#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkprog.py - an ordinary application source made into a program that runs
from 24-bit memory (docs/virtual-memory.md, "Programs in banks"). (2026-12-27)

  mkprog.py -I include ... app.asm app.mod

The source is a normal module (org 0, header, mod_end), unchanged. Out comes
one file: a module, the program's resident part, and after it, from the next
whole sector, its banks of 8K, each four pieces of 2K. The resident part maps
them from the file as it starts (VMLoadVLIR, r0 = 0); far calls bring them in.

Resident: all data, and code that cannot move: it reads its caller's stack,
changes itself, or branches with things of its own on the stack to code that
is resident. A routine whose address is taken (menus, dialog boxes, vectors)
gets a stub there. Everything else goes to the banks. A source can say
        resident label[,label]
for more (code an interrupt runs; something called very often).

A piece holds 2K. When code that must stay together is longer the program is
made of whole 8K banks instead (or --banks): a stock machine then needs 8K in
one run for each. --report lists what is resident and why."""
import argparse
import os
import re
import subprocess
import sys
import tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import farsplit                                         # noqa: E402
import mkmod                                            # noqa: E402

DATA = farsplit.DATA
SHORT = {c: c for c in "beq bne bcs bcc blo bhs bmi bpl bvs bvc bhi bls bge blt bgt ble".split()}
COND = set(SHORT) | {"l" + c for c in SHORT}
NOT = dict(zip("eq ne cs cc lo hs mi pl vs vc hi ls ge lt gt le".split(),
               "ne eq cc cs hs lo pl mi vc vs ls hi lt ge le gt".split()))
JUMP = {"bra", "lbra", "jmp"}
SIZE = farsplit.SIZE
WORD = re.compile(r"^(ld|st|cmp|add|sub|jsr|jmp)(d|x|y|u|s)?$")
LEA = {"leax": "ldx", "leay": "ldy", "leau": "ldu"}
BASE = 0x4000
FAR = " swi3\n fcb %s\n fdb %s"


class Again(Exception):
    pass


def run(a, text, tmp, name):
    src, out, lst = (os.path.join(tmp, name + e) for e in (".asm", ".bin", ".lst"))
    with open(src, "w") as f:
        f.write(text)
    r = subprocess.run([a.lwasm, "--6809", "--pragma=forwardrefmax", "--raw", "--list=" + lst, "--symbols", "-o", out, src],
                       capture_output=True, text=True)
    if r.returncode:
        if a.keep:
            os.replace(src, a.keep)
        sys.exit("mkprog: %s\n%s" % (name, r.stderr.strip()[:3000]))
    syms = {}
    with open(lst) as f:
        for line in f:
            m = re.match(r"\[\s*[A-Za-z]*\s*\]\s+(\S+)\s+([0-9A-F]{4})\b", line)
            if m:
                syms[m.group(1)] = int(m.group(2), 16)
    with open(out, "rb") as f:
        return f.read(), syms


class Prog:
    def __init__(self, a, tmp):
        self.a, self.tmp = a, tmp
        source = self.unlabel()
        cmd = [a.lwasm, "-P", "--6809", "--pragma=forwardrefmax"] + ["-I" + d for d in [tmp] + a.include] + ["-D" + d for d in a.define]
        r = subprocess.run(cmd + [source], capture_output=True, text=True)
        if r.returncode:
            sys.exit(r.stderr)
        self.forced, text = {}, []
        for line in r.stdout.split("\n"):
            m = re.match(r"^\s+resident\s+(\S+)", line)
            if m:
                for n in m.group(1).split(","):
                    self.forced[n] = "said so"
            else:
                text.append(line)
        # a program that calls virtual memory itself (or the Toolkit, whose long
        # texts use it) needs the whole VM Manager; else a stock 64K gets by
        # with "VM Core", 8 pages instead of 30
        vm = re.compile(r"\b(VM(?!Info\b)[A-Z]\w*|V(Get|Put)Byte|V(Read|Write|Flush)|SW(Open|Read|Insert|Delete|Pack|Load)|Tk[A-Z]\w*)\b")
        self.vmuse = sorted({m.group(1) for ln in text if " equ " not in ln for m in vm.finditer(ln.split(";")[0])})
        self.codeonly = not self.vmuse and not a.full_vm
        # a desk accessory ends with RstrAppl. Its "TW" mark (what is under its
        # window kept in the pool) becomes "Tw": only if the program under it
        # cannot redraw (recoverVector), for its code needs those pages
        self.acc = any(re.search(r"\s(jmp|jsr|lbra|bra)\s+RstrAppl\b", ln) for ln in text)
        if self.acc:
            text = [re.sub(r"\sfcc\s+(\"TW\"|'TW'|/TW/)", ' fcc "Tw"', ln) for ln in text]
        self.cut(text)
        probe = [ln.text for ln in self.shared]
        for i, p in enumerate(self.pieces):
            probe.append("__p%d equ *" % i)
            probe += [ln.text for ln in p]
        probe.append("__p%d equ *" % len(self.pieces))
        self.orig, self.syms = run(a, "\n".join(probe) + "\n", tmp, "whole")
        n = len(self.pieces)
        self.size = [self.syms["__p%d" % (i + 1)] - self.syms["__p%d" % i] for i in range(n)]
        self.code = [any(ln.op and ln.op not in DATA and ln.op not in ("equ", "set", "org") for ln in p)
                     for p in self.pieces]
        entry = self.orig[9] << 8 | self.orig[10]
        self.entry = next(k for k in self.where if self.syms.get(k) == entry and self.code[self.where[k]])
        self.why = {}
        self.stack()
        self.classify()

    def unlabel(self):
        """lwasm -P drops the label of a line that is a macro: put on a line
        of its own first, in the source and the .inc files beside it -> its copy"""
        here, macros = os.path.dirname(os.path.abspath(self.a.source)), set()
        files = [os.path.join(d, f) for d in [here] + self.a.include if os.path.isdir(d)
                 for f in sorted(os.listdir(d)) if f.endswith(".inc")]
        texts = {}
        for path in [self.a.source] + files:
            with open(path, errors="replace") as f:
                texts.setdefault(os.path.basename(path), f.read())
        for t in texts.values():
            macros |= set(re.findall(r"^(\w+)\s+macro\b", t, re.M | re.I))
        if macros:
            pat = re.compile(r"^(\w+)([ \t]+(?:%s)\b)" % "|".join(sorted(macros)), re.M)
        for name, t in texts.items():
            new = pat.sub(r"\1\n\2", t) if macros else t
            if new != t or name == os.path.basename(self.a.source):
                with open(os.path.join(self.tmp, name), "w") as f:
                    f.write(new)
        return os.path.join(self.tmp, os.path.basename(self.a.source))

    def cut(self, text):
        """the constants, and the pieces: cut only where control cannot run on"""
        self.shared, self.pieces, self.where, self.names = [], [[]], {}, set()
        text = [t if t[:1] in ";* \t" else re.sub(r"^([^\s;*]+)\s*[;*].*$", r"\1", t) for t in text]
        lines = [farsplit.Line(n, t) for n, t in enumerate(text, 1)]
        self.names = {ln.label for ln in lines if ln.label and ln.op not in ("equ", "set", "macro")}
        more = True
        while more:                         # the constants that are places in it
            more = {ln.label for ln in lines if ln.op in ("equ", "set") and ln.label not in self.names
                    and ("*" in re.sub(r"\w\s*\*\s*[\w(]|\)\s*\*", "", ln.arg)
                         or any(r in self.names for r in ln.refs()))}
            self.names |= more
        ended = True
        for n, raw in enumerate(text, 1):
            ln = farsplit.Line(n, raw)
            if not ln.op and not ln.label:
                continue
            if ln.op in ("setdp", "pragma"):
                self.shared.append(ln)
                continue
            if ln.op in ("equ", "set"):
                if ln.label not in self.names:
                    self.shared.append(ln)
                    continue
                self.pieces[-1].append(ln)
                continue
            if ln.op in ("end", "section", "ends", "endsection"):
                farsplit.die(ln, "'%s' cannot be split" % ln.op)
            if ln.label and not re.search(r"[@?$]", ln.label):
                if ended and self.pieces[-1]:
                    self.pieces.append([])
                self.where[ln.label] = len(self.pieces) - 1
            self.pieces[-1].append(ln)
            if ln.op:
                ended = ln.ends_flow() or ln.op in DATA
        self.flat, self.at = [], {}
        for p, lines in enumerate(self.pieces):
            for ln in lines:
                if ln.label in self.where and self.where[ln.label] == p:
                    self.at[ln.label] = len(self.flat)
                self.flat.append((p, ln))

    def value(self, expr):
        e = re.sub(r"\$([0-9A-Fa-f]+)", r"0x\1", expr) or "0"
        e = re.sub(r"(?<![\w$])([A-Za-z_][\w]*)", lambda m: str(self.syms.get(m.group(1), "?"))
                   if not m.group(1).startswith("0x") else m.group(1), e)
        try:
            return int(eval(e.replace("/", "//"), {"__builtins__": {}}))
        except Exception:
            return None

    def branch(self, ln):
        """the program's label a branch or a jump goes to"""
        if ln.op in COND or ln.op in JUMP:
            m = re.match(r"^>?([A-Za-z_]\w*)(,pcr)?$", ln.arg, re.I)
            if m and m.group(1) in self.where:
                return m.group(1)
        return None

    # -- the stack: how far into its caller's each routine looks
    def walk(self, label):
        """-> (reach, [(label called, depth)]); notes the depth at each branch.
        reach >= 0: it touches its return address or what is above it"""
        reach, calls, seen, todo = -99, [], set(), [(self.at[label], 0)]
        while todo:
            i, d = todo.pop()
            while i < len(self.flat):
                if (i, d) in seen:
                    break
                if len(seen) > 20000 or d > 1000:
                    return 99, calls
                seen.add((i, d))
                p, ln = self.flat[i]
                op, arg = ln.op, ln.arg
                low = arg.lower()
                if not op or op in DATA or op in ("equ", "set"):
                    i += 1
                    continue
                regs = low.split(",")
                m = re.match(r"^\[?([^\[\],]*),(-{0,2})s(\+{0,2})\]?$", arg, re.I)
                if op == "pshs":
                    d += sum(SIZE.get(r, 0) for r in regs)
                elif op == "puls":
                    n = sum(SIZE.get(r, 0) for r in regs)
                    if "pc" in regs:
                        if n != d + 2:
                            reach = 99
                        break
                    d -= n
                    reach = max(reach, -d - 1 if d < 0 else -99)
                elif op == "leas":
                    n = self.value(m.group(1)) if m else None
                    if n is None:
                        return 99, calls
                    d -= n
                    reach = max(reach, -d - 1 if d < 0 else -99)
                elif op in ("lds", "sts") or (op in ("tfr", "exg") and "s" in regs):
                    return 99, calls
                elif m:
                    if m.group(1).lower() in ("a", "b", "d"):
                        return 99, calls
                    n = self.value(m.group(1))
                    if n is None:
                        return 99, calls
                    d += len(m.group(2))
                    wide = 1 if re.search(r"[dxyus]$", op) and op not in ("cmps", "subs") else 0
                    reach = max(reach, n - d + wide)
                    d -= len(m.group(3))
                if op in ("rti", "cwai"):
                    return 99, calls
                if op == "rts":
                    if d:
                        reach = 99
                    break
                call = ln.call_to()
                if call in self.where:
                    if not self.code[self.where[call]]:
                        return 99, calls
                    calls.append((call, d))
                to = self.branch(ln)
                if to:
                    self.depth.setdefault((p, id(ln)), set()).add(d)
                    if self.code[self.where[to]]:
                        todo.append((self.at[to], d))
                if op in JUMP:
                    if not to and d and "EnterDeskTop" not in arg:
                        reach = 99
                    break
                i += 1
        return reach, calls

    def stack(self):
        self.depth, self.reach, calls = {}, {}, {}
        for label, p in self.where.items():
            if self.code[p]:
                self.reach[label], calls[label] = self.walk(label)
        moved = True
        while moved:
            moved = False
            for label, cs in calls.items():
                for to, d in cs:
                    r = self.reach[to]
                    if r < 99 and r - 2 - d > self.reach[label]:
                        self.reach[label], moved = r - 2 - d, True
        self.calls = calls
        # (a walk from every label over-notes: keep what real entries see)
        entries = {self.entry}
        for p, ln in self.flat:
            c = ln.call_to()
            if c in self.where:
                entries.add(c)
            elif not self.branch(ln):
                entries |= {r for r in ln.refs() if r in self.where and self.code[self.where[r]]}
        self.depth = {}
        for label in entries:
            if self.code[self.where[label]]:
                self.walk(label)

    def keep(self, p, why):
        if p not in self.why:
            self.why[p] = why
            return True
        return False

    def classify(self):
        """the resident pieces"""
        for p, c in enumerate(self.code):
            if not c:
                self.keep(p, "")
        for name, why in self.forced.items():
            if name not in self.where:
                sys.exit("mkprog: resident: %s is not a label" % name)
            self.keep(self.where[name], why)
        for p, ln in self.flat:
            if not self.code[p]:
                continue
            if ln.op in ("equ", "set", "org"):
                self.keep(p, "an address in it is a constant (%s)" % ln.label)
            if ln.op in ("lds", "rti") or re.search(r"intTopVector|intBotVector|SV_\w+", ln.arg):
                self.keep(p, "stack pointer or interrupts (%s %s)" % (ln.op, ln.arg))
            if ln.call_to() in self.where or self.branch(ln):
                continue
            for r in ln.refs():
                if r in self.where and self.code[self.where[r]] and ln.op[:3] != "lea" \
                        and "#" not in ln.arg and ln.op not in DATA:
                    self.keep(self.where[r], "%s %s reads or changes it" % (ln.op, ln.arg))
        for p, lines in enumerate(self.pieces):     # jmp a,x tables: lbra after lbra
            if self.code[p]:
                ops = [ln.op for ln in lines if ln.op]
                if len(ops) > 1 and all(o in ("bra", "lbra") for o in ops):
                    self.keep(p, "a table of branches")
        for p, ln in self.flat:
            c = ln.call_to()
            if c in self.where and self.where[c] != p and self.reach.get(c, -99) >= 0:
                self.keep(self.where[c], "%s uses its caller's stack" % c)
        moved = True
        while moved:                                # a branch with a stack of its own
            moved = False
            for p, ln in self.flat:
                to = self.branch(ln)
                if to and p in self.why and self.where[to] not in self.why and self.hard(p, ln):
                    moved |= self.keep(self.where[to], "%s goes on in it" % self.first(p))

    def first(self, p):
        return next((ln.label for ln in self.pieces[p] if ln.label), "?")

    def hard(self, p, ln):
        return self.depth.get((p, id(ln)), {-1}) != {0}

    # -- the units
    def groups(self):
        top = {p: p for p in range(len(self.pieces)) if p not in self.why}

        def find(i):
            while top[i] != i:
                i = top[i]
            return i
        for p, ln in self.flat:
            to = self.branch(ln)
            if to and p in top and self.where[to] in top and self.hard(p, ln):
                top[find(p)] = find(self.where[to])
        out = {}
        for p in top:
            out.setdefault(find(p), []).append(p)
        return [sorted(g) for g in out.values()]

    def cost(self, ps):
        n = 0
        for p in ps:
            n += self.size[p]
            for ln in self.pieces[p]:
                c, b = ln.call_to(), self.branch(ln)
                if c in self.where:
                    n += 0 if self.where[c] in ps else 3
                elif b:
                    n += 0 if self.where[b] in ps else 7
                elif any(r in self.names for r in ln.refs()):
                    n += 1
        return n

    def pack(self, limit):
        gs = sorted(self.groups())
        size = {i: self.cost(g) for i, g in enumerate(gs)}
        for i, g in enumerate(gs):
            if size[i] > limit:
                raise Again((size[i], g))
        owner = {p: i for i, g in enumerate(gs) for p in g}
        w = {}
        for p, ln in self.flat:
            t = ln.call_to() or self.branch(ln)
            if t in self.where and p in owner and self.where[t] in owner:
                i, j = owner[p], owner[self.where[t]]
                if i != j:
                    k = (min(i, j), max(i, j))
                    w[k] = w.get(k, 0) + 1
        unit, inu = {i: [i] for i in size}, {i: i for i in size}
        for (i, j), _ in sorted(w.items(), key=lambda kv: (-kv[1], kv[0])):
            x, y = inu[i], inu[j]
            if x != y and size[x] + size[y] <= limit:
                unit[x] += unit.pop(y)
                size[x] += size.pop(y)
                for g in unit[x]:
                    inu[g] = x
        bins = []
        for x in sorted(unit, key=lambda x: (-size[x], x)):
            fits = [b for b in bins if b[0] + size[x] <= limit]
            if fits:
                fits[0][0] += size[x]
                fits[0][1] += unit[x]
            else:
                bins.append([size[x], list(unit[x])])
        left, order = [set(b[1]) for b in bins], []
        while left:                                 # units that call each other: one bank
            bank = set().union(*order[len(order) // 4 * 4:]) if len(order) % 4 else set()
            best = max(range(len(left)), key=lambda k: sum(
                n for (i, j), n in w.items() if (i in left[k]) != (j in left[k]) and (i in bank or j in bank)))
            order.append(left.pop(best))
        return [sorted(p for g in b for p in gs[g]) for b in order]

    # -- the text of a unit, and of the resident part
    def line(self, ln, here, stubs, far):
        """a line of a bank"""
        lab, op, arg = ln.label, ln.op, ln.arg
        c, b = ln.call_to(), self.branch(ln)
        if c in self.where:
            t = self.where[c]
            if t in here:
                return "%s lbsr %s" % (lab, c)
            if t in self.why:
                self.used.add(c)
                return "%s jsr >%s__a" % (lab, c)
            far.add(c)
            return lab + FAR % (c + "__s", c + "__o")
        if b:
            t = self.where[b]
            if t in here:
                return "%s %s %s" % (lab, op if op != "jmp" else "lbra", arg.replace(",pcr", "")) if t == \
                    self.where.get(b) and self.near(ln, b) else "%s %s %s" % (lab, self.long(op), b)
            if t in self.why:
                self.used.add(b)
                go = " jmp >%s__a" % b
            else:
                far.add(b)
                go = FAR % (b + "__s", b + "__o") + "\n rts"
            if op in JUMP:
                return lab + go
            self.n += 1
            return "%s lb%s __k%d\n%s\n__k%d" % (lab, NOT[op.lstrip("l")[1:] if op[0] == "l" else op[1:]], self.n,
                                               go, self.n)
        if op == "jmp" and re.match(r"^>?MainLoop$", arg):
            return "%s rts" % lab                   # (the same: a handler's end)
        refs = [r for r in ln.refs() if r in self.names]
        if not refs:
            return ln.text
        codes = [r for r in refs if r in self.where and self.code[self.where[r]] and self.where[r] not in self.why]
        if codes:
            if len(refs) > 1:
                raise Again(("two addresses", ln, here))
            stubs.add(codes[0])
            arg = arg.replace(codes[0], codes[0] + "__stub")
            refs = [codes[0] + "__stub"]
        m = re.match(r"^(\[?)(.+),pcr(\]?)$", arg, re.I)
        self.used.update(refs)
        if not m:
            return "%s %s %s" % (lab, op, arg)      # (#, fdb: from the program's start)
        if len(refs) > 1:
            raise Again(("two addresses", ln, here))
        e = re.sub(r"\b%s\b" % re.escape(refs[0]), refs[0] + "__a", m.group(2))
        if op in LEA and not m.group(1):
            t = "%s #%s" % (LEA[op], e)
            if op == "leau" or self.flags(ln):
                return "%s pshs cc\n %s\n puls cc" % (lab, t) if self.flags(ln) else "%s %s" % (lab, t)
            return "%s %s" % (lab, t)
        if m.group(1):
            return "%s %s [%s]" % (lab, op, e)
        return "%s %s >%s" % (lab, op, e)

    def flags(self, ln):
        """LDx sets flags LEAx leaves: does what follows look at them?"""
        i = next(k for k, (_, x) in enumerate(self.flat) if x is ln) + 1
        while i < len(self.flat) and not self.flat[i][1].op:
            i += 1
        n = self.flat[i][1] if i < len(self.flat) else None
        if n is None:
            return False
        if ln.op != "leau" and n.op.lstrip("l") in ("beq", "bne", "bcs", "bcc", "blo", "bhs"):
            return False
        return n.op in COND or n.op in ("rts", "pshs", "puls", "leax", "leay", "leau", "leas", "andcc", "orcc",
                                        "jmp", "bra", "lbra") and ln.op == "leau" or n.op in COND

    def near(self, ln, b):
        return ln.op[0] == "l" or self.where[b] == next(p for p, x in self.flat if x is ln)

    @staticmethod
    def long(op):
        return "lbra" if op in JUMP else op if op[0] == "l" else "l" + op

    def build(self, mult, units):
        a, tmp, where = self.a, self.tmp, self.where
        head = "\n".join(ln.text for ln in self.shared) + "\n"
        self.used, self.n, stubs, fars, texts, needs = set(), 0, {self.entry}, set(), [], []
        for ps in units:
            self.used, far = set(), set()
            texts.append("\n".join(self.line(ln, ps, stubs, far) for p in ps for ln in self.pieces[p]) + "\n")
            needs.append((self.used, far))
            fars |= far
        stubs = {s for s in stubs if where[s] not in self.why}
        banked = {n: u for u, ps in enumerate(units) for p in ps for n in
                  [ln.label for ln in self.pieces[p] if ln.label in where]}
        # the resident part
        res, start = [], False
        for p, lines in enumerate(self.pieces):
            if p == where[self.entry]:
                res.append("__GLUE__")
            if p not in self.why:
                continue
            for ln in lines:
                t = ln.call_to() or self.branch(ln)
                if t in banked:
                    stubs.add(t)
                    op = "lbsr" if ln.call_to() else self.long(ln.op)
                    res.append("%s %s %s__stub" % (ln.label, op, t))
                    continue
                text = ln.text
                hits = [r for r in ln.refs() if r in banked]
                if hits:
                    text = "%s %s %s" % (ln.label, ln.op, ln.arg)
                    for r in set(hits):
                        if r == self.entry and not start and ln.op == "fdb":
                            text, start = re.sub(r"\b%s\b" % r, "__start", text), True
                        else:
                            stubs.add(r)
                            text = re.sub(r"\b%s\b" % r, r + "__stub", text)
                elif not start and ln.op == "fdb" and self.entry in ln.refs():
                    text, start = re.sub(r"\b%s\b" % self.entry, "__start", ln.text), True
                res.append(text)
        if not start:
            sys.exit("mkprog: the header's start (fdb %s) was not found" % self.entry)
        ent = self.entry + ("__stub" if self.entry in banked else "")
        glue = ["__start ldx #0", " stx <r0", " lda #%d" % ((mult == 1) + 2 * self.codeonly), " jsr VMLoadVLIR", " lbcc " + ent,
                " leax __dlg,pcr", " stx <r0", " jsr DoDlgBox", " jmp " + ("RstrAppl" if self.acc else "EnterDeskTop"),
                "__dlg fcb DEF_DB_POS|1", " fcb DBTXTSTR,16,24", " fdb __txt", " fcb OK,16,70,0",
                '__txt fcn "Not enough memory for it."']
        for s in sorted(stubs):
            glue.append("%s__stub%s\n rts" % (s, FAR % ("%s__s" % s, "%s__o" % s)))
        restext = "\n".join(res).replace("__GLUE__", "\n".join(glue)) + "\n"

        def places(off):
            return "".join("%s__s equ %d\n%s__o equ %d\n" % (n, banked[n] * mult, n, off.get(n, 0))
                           for n in sorted(fars | stubs))
        code, rs = run(a, head + places({}) + restext, tmp, "resident")
        off, outs = {}, None
        for _ in range(2):
            outs = []
            for u, text in enumerate(texts):
                used, _far = needs[u]
                def one(base, org):
                    eq = "".join("%s equ %d\n%s__a equ %d\n" % (n, rs[n], n, base + rs[n]) for n in sorted(used))
                    return run(a, head + places(off) + eq + " org %d\n" % org + text, tmp, "unit%d" % u)
                low, syms = one(0, 0)
                outs.append((low, one(BASE, 0)[0], one(0, 0x2000)[0]))
                off_new = {n: syms[n] for n in banked if banked[n] == u}
                off.update(off_new)
        full = mult == 1 and 2048 or 8192
        out = []
        for u, (low, high, moved) in enumerate(outs):
            if low != moved:
                sys.exit("mkprog: unit %d is not position independent" % u)
            tab, at = bytearray(), -1
            for i, (x, y) in enumerate(zip(low, high)):
                if x != y:
                    if (x + BASE // 256) & 255 != y:
                        sys.exit("mkprog: unit %d: an address at $%04X cannot be corrected" % (u, i))
                    while i - at > 254:
                        tab.append(255)
                        at += 255
                    if i == at:
                        sys.exit("mkprog: unit %d: list" % u)
                    tab.append(i - at)
                    at = i
            body = bytearray(low)
            if tab:
                tab.append(0)
                end = len(body).to_bytes(2, "big")
            else:
                end = b"\0\0"
            if len(body) + len(tab) + 2 > full:
                raise Again(("full", len(body) + len(tab) + 2 - full))
            body += tab
            body += bytes(full - 2 - len(body)) + end
            out.append(bytes(body))
            self.fixes += max(0, len(tab) - 1)
        code, rs2 = run(a, head + places(off) + restext, tmp, "resident")
        assert rs2["mod_end"] == rs["mod_end"]
        mod = mkmod.finish(code)
        data = b"".join(out)
        data += bytes(-len(data) % 8192)
        self.stubs = len(stubs)
        return mod + bytes(-len(mod) % 256) + data, len(mod)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--lwasm", default=os.environ.get("LWASM", "lwasm"))
    p.add_argument("-I", dest="include", action="append", default=[])
    p.add_argument("-D", dest="define", action="append", default=[])
    p.add_argument("--banks", action="store_true", help="whole 8K banks, not 2K pieces")
    p.add_argument("--full-vm", action="store_true", help="the whole VM Manager on a stock 64K too")
    p.add_argument("--report", action="store_true")
    p.add_argument("--keep", help="(a source that did not assemble goes here)")
    p.add_argument("source")
    p.add_argument("out")
    a = p.parse_args()
    a.include.append(os.path.dirname(os.path.abspath(a.source)))
    with tempfile.TemporaryDirectory() as tmp:
        g = Prog(a, tmp)
        mult, spare = 4 if a.banks else 1, 0
        for _ in range(200):
            g.fixes = 0
            try:
                units = g.pack((2046 if mult == 1 else 8190) - spare)
                data, res = g.build(mult, units)
                break
            except Again as e:
                w = e.args[0]
                if w[0] == "full":
                    spare += w[1]
                elif w[0] == "two addresses":
                    q = next(q for q, ln in g.flat if ln is w[1])
                    g.keep(q, "line: %s" % w[1].text.strip())
                    g.classify()
                elif mult == 1:
                    mult, spare = 4, 0
                    print("mkprog: %d bytes must stay together (%s): whole 8K banks"
                          % (w[0], g.first(w[1][0])))
                else:
                    sys.exit("mkprog: %d bytes must stay together (%s): more than a bank"
                             % (w[0], g.first(w[1][0])))
        else:
            sys.exit("mkprog: no way found to divide it")
    if a.report:
        for q, why in sorted(g.why.items()):
            if why:
                print("  %5d  %-16s %s" % (g.size[q], g.first(q), why))
    with open(a.out, "wb") as f:
        f.write(data)
    was = len(g.orig)
    kept = sum(g.size[q] for q in g.why if g.code[q])
    print("mkprog: %s: %d bytes; resident now %d (%d of code, %d stubs), %d %s, %d addresses corrected"
          % (os.path.basename(a.out), was, res, kept, g.stubs, len(units),
             "pieces of 2K" if mult == 1 else "banks of 8K", g.fixes))
    print("mkprog: %s; on a stock 64K: %s" % ("a desk accessory" if g.acc else "an application", "VM Core" if g.codeonly else
          "the whole VM Manager (%s)" % (", ".join(g.vmuse) or "--full-vm")))


if __name__ == "__main__":
    main()
