#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""pic_convert.py - one-off: make the deskTop sources position-independent
(2026-10-31, moving the deskTop out of the Kernal into an OS-9 module).

Rewrites references to the files' own labels: extended operands get ,pcr,
#label loads become LEA ...,pcr, JSR/JMP to own code become LBSR/LBRA.
Prints what it could not convert, for hand-fixing. Kept for the record.
"""
import re, sys
files = sys.argv[1:]
labels = set()
src = {}
for f in files:
    L = open(f).read().split('\n'); src[f] = L
    for l in L:
        m = re.match(r'^([A-Za-z_]\w*)', l)
        if m: labels.add(m.group(1))
DATA = ('fdb', 'fcb', 'fcc', 'fcn', 'fcs', 'zmb', 'rmb', 'equ', 'fill', 'include')
todo = []
for f in files:
    out = []
    for i, l in enumerate(src[f]):
        code, sep, com = l.partition(';')
        m = re.match(r'^([A-Za-z_]\w*)?(\s+)(\w+)(\s*)(.*?)(\s*)$', code)
        if not m or m.group(3).lower() in DATA:
            out.append(l); continue
        lab, sp1, op, sp2, arg, trail = m.groups()
        lab = lab or ''
        opl = op.lower()
        syms = [s for s in re.findall(r'[A-Za-z_]\w*', arg) if s in labels]
        new = None
        if syms:
            if opl in ('jsr', 'jmp') and re.fullmatch(r'[A-Za-z_]\w*', arg):
                new = [(lab, 'lbsr' if opl == 'jsr' else 'lbra', arg)]
            elif opl.startswith(('b', 'lb')) and opl not in ('bita', 'bitb'):
                pass                                    # relative already
            elif ',pcr' in arg.lower():
                pass
            elif arg.startswith('#'):
                e = arg[1:]
                if opl in ('ldx', 'ldy', 'ldu', 'lds'):
                    new = [(lab, 'lea' + opl[2], e + ',pcr')]
                elif opl == 'ldd':
                    new = [(lab, 'pshs', 'x'), ('', 'leax', e + ',pcr'),
                           ('', 'tfr', 'x,d'), ('', 'puls', 'x')]
                else:
                    todo.append(f'{f}:{i+1}: {l.strip()}')
            elif ',' in arg or arg.startswith('<') or arg.startswith('['):
                todo.append(f'{f}:{i+1}: {l.strip()}')
            else:
                new = [(lab, op, arg + ',pcr')]
        if new:
            first = True
            for nl, no, na in new:
                line = f'{nl:<16}{no:<8}{na}'
                if first and com:
                    line = f'{line:<39} ' + sep + com
                first = False
                out.append(line)
        else:
            out.append(l)
    open(f, 'w').write('\n'.join(out))
print('\n'.join(todo) or 'nothing left by hand')
