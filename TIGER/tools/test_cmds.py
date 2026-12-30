#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_cmds.py - TigerSHELL's Unix commands (apps/cmds) beside the real ones.

Each runs in tools/sim6809.py with the shell's calls (include/shellcmd.inc)
done here, on files made up at random; the same is asked of this computer's
own cut, tr, uniq, od, cmp, diff, find and du (or of Python: cal), and the two
answers must be the same. diff: its answer, applied to the first file, must
give the second. The files that a command reads by itself (ReadLSN) are in
pieces on a made-up HyFS drive.

  test_cmds.py [runs of each]      (default 40)
"""
import calendar
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sim6809 import CPU                                             # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, 'build', 'coco2')
RUNS = int(sys.argv[1]) if sys.argv[1:2] and sys.argv[1].isdigit() else 40
CALLS = ('PUTCHAR PUTS PUTN NL TAB ARGF GETCHAR CREAT AT CHDIR BACK STAT '
         'READDIR ISATTY KEY ERRX PERROR EXIT CHK').split()


def symbols():
    s = {}
    for f in ('include/geosconst.inc', 'include/memmap.inc',
              'build/coco2/geosapi.inc', 'build/coco2/geosvars.inc'):
        for l in open(os.path.join(ROOT, f)):
            m = re.match(r'^(\w+)\s+equ\s+(\$[0-9A-Fa-f]+|\d+)\b', l)
            if m:
                v = m[2]
                s[m[1]] = int(v[1:], 16) if v[0] == '$' else int(v)
    return s


SYM = symbols()
API, ARGS, BASE, STACK = 0x1000, 0x1100, 0x2000, 0x0F00


class Leave(Exception):
    pass


class Folder(dict):
    pass


class Shell:
    """the shell's side: a tree of folders {name: bytes or Folder}"""

    def __init__(self, tree=None, cols=0):
        self.mem = bytearray(65536)
        self.tree = tree if tree is not None else Folder()
        self.cols = cols
        self.disk = {}
        self.lsn = {}
        self.where = {}
        self.next = 100

    def read(self, a):
        return self.mem[a]

    def write(self, a, v):
        if API <= a < ARGS or a in range(self.end, self.end + 64):
            raise AssertionError('wrote at %04X' % a)
        self.mem[a] = v

    # the drive: each file in pieces of 1 to 5 sectors
    def place(self, data):
        k = id(data)
        if k in self.lsn:
            return self.lsn[k]
        fd = self.next
        self.next += 1
        d = bytearray(256)
        d[9:13] = len(data).to_bytes(4, 'big')
        n, at = (len(data) + 255) // 256, 16
        i = 0
        while i < n:
            c = min(n - i, random.randint(1, 5)) if at < 230 else n - i
            self.next += random.randint(0, 3)
            d[at:at + 5] = self.next.to_bytes(3, 'big') + c.to_bytes(2, 'big')
            for j in range(c):
                p = data[(i + j) * 256:(i + j + 1) * 256]
                self.disk[self.next + j] = bytes(p) + b'\xAA' * (256 - len(p))
            self.next += c
            i += c
            at += 5
        self.disk[fd] = bytes(d)
        self.lsn[k] = fd
        self.keep = getattr(self, 'keep', []) + [data]
        return fd

    def text(self, a):
        e = self.mem.index(0, a)
        return bytes(self.mem[a:e]).decode('latin-1')

    def folder(self, path, at):
        """a path's folder and the name left"""
        at = list(at)
        if path.startswith('/'):
            at, path = [], path[1:]
        parts = path.split('/')
        last = parts.pop()
        if last in ('.', '..'):
            parts.append(last)
            last = ''
        for p in parts:
            if p == '..':
                at = at[:-1]
            elif p not in ('', '.'):
                f = self.dir(at)
                k = next((n for n in f if n.lower() == p.lower()), None)
                if k is None or not isinstance(f[k], Folder):
                    raise Leave('no folder ' + p)
                at.append(k)
        return at, last

    def dir(self, at):
        f = self.tree
        for p in at:
            f = f[p]
        return f

    def entry(self, f, name):
        """name's entry into dirEntryBuf -> its type"""
        k = next((n for n in f if n.lower() == name.lower()), None)
        if k is None:
            return None
        v = f[k]
        e = SYM['dirEntryBuf']
        t = SYM['FOLDER'] if isinstance(v, Folder) else SYM['NOT_GEOS']
        self.mem[e:e + 30] = bytes(30)
        if t == SYM['NOT_GEOS']:
            fd = self.place(v) + 0x100      # (its high byte is one more)
            self.mem[e + 1:e + 3] = fd.to_bytes(2, 'big')
        self.mem[e + SYM['OFF_GFILE_TYPE']] = t
        n = 1 if t == SYM['FOLDER'] else (len(v) + 255) // 256
        self.mem[e + SYM['OFF_SIZE']:e + SYM['OFF_SIZE'] + 2] = \
            n.to_bytes(2, 'big')
        return t

    def run(self, name, *args, stdin=b'', junk=True, date=(12, 26)):
        code = open(os.path.join(BUILD, 'cmds', name), 'rb').read()
        assert len(code) <= 768
        self.end = BASE + len(code)
        self.mem[0x20:0x40] = bytes(random.randrange(256) for _ in range(32))
        self.mem[BASE - 256:BASE] = bytes([0x5A] * 256)
        self.mem[BASE:self.end] = code
        self.mem[SYM['month']], self.mem[SYM['year']] = date
        self.mem[SYM['curDrive']] = self.drive = 1
        p, t = ARGS, ARGS + 64
        for a in (name,) + args:
            b = a.encode('latin-1') + b'\0'
            self.mem[p:p + 2] = t.to_bytes(2, 'big')
            self.mem[t:t + len(b)] = b
            p, t = p + 2, t + len(b)
        self.args = (name,) + args
        self.stdin = stdin
        self.at, self.snap, self.scan = [], None, None
        self.out, self.col, self.err, self.status = bytearray(), 0, '', 0
        self.inp, self.files, self.low = None, 0, STACK
        c = self.cpu = CPU(self)
        c.pc, c.s, c.u, c.y, c.b = BASE + 4, STACK - 2, API, ARGS, len(args) + 1
        self.mem[STACK - 2:STACK] = b'\xFF\xF0'
        steps = 0
        try:
            while c.pc != 0xFFF0:
                pc = c.pc
                if API <= pc < API + 57:
                    assert c.u == API and (pc - API) % 3 == 0
                    getattr(self, 'c_' + CALLS[(pc - API) // 3])(c)
                    c.pc = c.pull16('s') if False else self.rts(c)
                elif pc in (SYM['SetDevice'], SYM['OpenDisk'],
                            SYM['SetCurDir']):
                    if pc == SYM['SetCurDir']:
                        assert c.d == 0 and self.snap is not None
                        self.at = []
                    c.x = c.y = c.u = 0x7777
                    c.cc &= ~1
                    c.pc = self.rts(c)
                elif pc == SYM['ReadLSN']:
                    assert self.mem[SYM['curDrive']] == 1
                    self.mem[c.x:c.x + 256] = self.disk[c.d]
                    c.cc &= ~1
                    c.a = c.b = 0x77
                    c.u = c.y = 0x7777
                    c.pc = self.rts(c)
                else:
                    if not BASE <= pc < self.end:
                        raise AssertionError('ran away to %04X' % pc)
                    c.step()
                    self.low = min(self.low, c.s)
                    steps += 1
                    if steps > 60000000:
                        raise AssertionError('never ends')
            assert c.s == STACK, 'the stack'
        except Leave as e:
            if e.args:
                self.err, self.status = e.args[0], 1
        self.steps = steps
        return bytes(self.out)

    def rts(self, c):
        v = self.mem[c.s] << 8 | self.mem[c.s + 1]
        c.s += 2
        return v

    @staticmethod
    def carry(c, on):
        c.cc = c.cc & ~1 | (1 if on else 0)

    # the calls
    def put(self, b):
        for x in b:
            self.out.append(x)
            self.col = 0 if x == 13 else self.col + 1
            if len(self.out) % 256 == 0:    # (a pipe's block written: the
                for n in ('fileHeader', 'fileTrScTab'):     # Kernal's buffers
                    self.mem[SYM[n]:SYM[n] + 256] = b'\x99' * 256   # used)

    def c_PUTCHAR(self, c):
        self.put([c.a])

    def c_PUTS(self, c):
        self.put(self.text(c.x).encode('latin-1'))

    def c_PUTN(self, c):
        self.put(b'%d' % c.d)

    def c_NL(self, c):
        self.put(b'\r')

    def c_TAB(self, c):
        self.put(b' ' * (c.a - self.col))
        c.x = 0x7777                        # (the shell's does not keep X)

    def c_ISATTY(self, c):
        c.a = self.cols

    def c_ERRX(self, c):
        raise Leave(self.text(c.x))

    def c_PERROR(self, c):
        raise Leave('error %d' % c.x)

    def c_EXIT(self, c):
        self.status = c.a
        raise Leave()

    def c_ARGF(self, c):
        a = c.a
        names = self.args[a & 127:]
        if a & 128:
            names = [self.text(self.mem[ARGS + 2 * (a & 127)] << 8 |
                               self.mem[ARGS + 2 * (a & 127) + 1])]
        if names:
            self.inp = b''
            for n in names:
                at, last = self.folder(n, self.at)
                self.inp += self.dir(at)[last]
        else:
            self.inp = self.stdin
        self.pos = 0

    def c_GETCHAR(self, c):
        end = self.pos >= len(self.inp)
        self.carry(c, end)
        if not end:
            c.a = self.inp[self.pos]
            self.pos += 1

    def c_AT(self, c):
        p = self.text(c.x)
        self.snap = self.snap or self.at
        self.at, last = self.folder(p, self.at)
        self.mem[0x1800:0x1800 + len(last) + 1] = last.encode() + b'\0'
        c.x = 0x1800

    def c_CHDIR(self, c):
        self.snap = self.snap or self.at
        self.at, _ = self.folder(self.text(c.x) + '/', self.at)
        self.scan = None

    def c_BACK(self, c):
        if self.snap is not None:
            self.at, self.snap = self.snap, None

    def c_STAT(self, c):
        t = self.entry(self.dir(self.at), self.text(c.x))
        self.carry(c, t is None)
        if t is not None:
            c.a = t

    def c_READDIR(self, c):
        if c.a == 0:
            self.scan = ['.', '..'] * (self.at != []) + list(self.dir(self.at))
            self.scan = iter(self.scan)
        n = next(self.scan, None)
        self.carry(c, n is None)
        if n is None:
            return
        if n in ('.', '..'):
            self.mem[SYM['dirEntryBuf'] + SYM['OFF_GFILE_TYPE']] = SYM['FOLDER']
        else:
            self.entry(self.dir(self.at), n)
        self.mem[0x1900:0x1900 + len(n) + 1] = n.encode() + b'\0'
        c.x = 0x1900


def unix(*args, stdin=None, cwd=None):
    r = subprocess.run(args, input=stdin, cwd=cwd, stdout=subprocess.PIPE,
                       stderr=subprocess.DEVNULL, env={'LC_ALL': 'C',
                                                       'PATH': os.environ['PATH']})
    return r.stdout, r.returncode


def cr(b):
    return b.replace(b'\n', b'\r')


bad = 0
low = STACK


def check(what, got, want, sh=None):
    global bad, low
    if sh:
        low = min(low, sh.low)
    if got != want:
        bad += 1
        if bad < 12:
            print('WRONG', what, '\n  got ', got[:300], '\n  want', want[:300],
                  sh.err if sh else '')


WORDS = [b'tiger', b'color', b'a', b'', b'Zork', b'x:y', b'one two', b'\tq',
         b'1:22:333', b'aabbcc', b'--', b':', b'six  spaces', b'b' * 30]


def lines(n, end=True, few=False):
    w = WORDS[:4] if few else WORDS
    t = b''.join(random.choice(w) + (random.choice((b'', b':', b' ')) +
                 random.choice(w) if not few and random.random() < .6 else b'')
                 + b'\n' for _ in range(n))
    return t if end or not t else t.rstrip(b'\n')


def t_uniq():
    for i in range(RUNS):
        t = lines(random.randint(0, 40), random.random() < .7, True)
        o = random.choice([[], ['-c'], ['-d'], ['-u'], ['-c', '-d']])
        sh = Shell()
        want = unix('uniq', *o, stdin=t)[0]
        if '-c' in o:
            want = re.sub(rb'(?m)^ {3}', b'', want)
        check(('uniq', o, t), sh.run('uniq', *o, stdin=cr(t)), cr(want), sh)


def t_tr():
    sets = ['a-z', 'A-Z', 'abc', ':', ' ', '\\n', '\\t', 'a', 'a-cx-z', '0-9',
            '-', 'e-g:', 'xyz', '\\\\', 'ab', 'A']
    for i in range(RUNS * 2):
        t = lines(random.randint(0, 20), random.random() < .7)
        a, b = random.choice(sets), random.choice(sets)
        o = random.choice([[a, b], ['-d', a], ['-s', a], ['-s', a, b],
                           ['-d', '-s', a, b]])
        sh = Shell()
        check(('tr', o, t), sh.run('tr', *o, stdin=cr(t)),
              cr(unix('tr', *o, stdin=t)[0]), sh)


def t_cut():
    for i in range(RUNS * 2):
        t = lines(random.randint(0, 20), random.random() < .7)
        r = []
        for _ in range(random.randint(1, 4)):
            x = random.randint(1, 9)
            y = random.randint(x, 14)
            r.append(random.choice(['%d' % x, '%d-%d' % (x, y), '-%d' % x,
                                    '%d-' % x]))
        r = ','.join(r)
        o = random.choice([['-c', r], ['-c' + r], ['-f', r, '-d', ':'],
                           ['-f' + r, '-d:', '-s'], ['-f', r], ['-d ', '-f', r]])
        sh = Shell()
        check(('cut', o, t), sh.run('cut', *o, stdin=cr(t)),
              cr(unix('cut', *o, stdin=t)[0]), sh)


def t_od():
    for i in range(RUNS):
        n = random.choice([0, 1, 7, 15, 16, 17, 32, 33, 100, 300])
        t = bytes(random.choice(b'\0\0\0ab\r\n\t\x7f\xff z\x07')
                  for _ in range(n))
        if random.random() < .4:
            t = (t[:16] * 9 + t)
        o = random.choice([[], ['-b'], ['-c'], ['-x'], ['-x', '-v']])
        cols, w = random.choice([(0, 16), (80, 16), (64, 0), (51, 8), (32, 8)])
        if not w:
            w = 8 if o and o[0] in ('-b', '-c') else 16
        # (words as the 6809 has them, high byte first; \n is 13 here)
        u = {'-b': ['-to1'], '-c': ['-c'], '-x': ['-tx2'], '': ['-to2']}
        want = unix('od', '--endian=big', '-w%d' % w,
                    *(['-v'] if '-v' in o else []),
                    *u[o[0] if o else ''], stdin=t)[0]
        sh = Shell(cols=cols)
        got = sh.run('od', *o, stdin=t)
        check(('od', o, cols, t), got, cr(want), sh)


def t_cal():
    c = calendar.TextCalendar(6)

    def clean(s):
        return [l.rstrip() for l in s.split('\n') if l.strip()]
    ask = [(random.randint(1, 12), random.randint(1753, 9999))
           for _ in range(RUNS * 2)] + [(2, 1900), (2, 2000), (12, 1753),
                                        (1, 9999), (2, 2028)]
    for m, y in ask:
        sh = Shell()
        got = sh.run('cal', str(m), str(y)).decode().replace('\r', '\n')
        want = clean(c.formatmonth(y, m))
        g = clean(got)
        check(('cal', m, y), [g[0].strip()] + g[1:],
              [want[0].strip()] + want[1:], sh)
    sh = Shell()
    g = clean(sh.run('cal', date=(12, 26)).decode().replace('\r', '\n'))
    check('cal', g[1:], clean(c.formatmonth(2026, 12))[1:], sh)
    sh = Shell()
    g = clean(sh.run('cal', date=(7, 85)).decode().replace('\r', '\n'))
    check('cal', g[1:], clean(c.formatmonth(1985, 7))[1:], sh)
    for y in (1984, 2026, 2100):
        for cols, k in ((64, 3), (80, 3), (32, 1), (0, 1)):
            sh = Shell(cols=cols)
            g = clean(sh.run('cal', str(y)).decode().replace('\r', '\n'))
            w = clean(c.formatyear(y, 2, 1, 1, k))
            f = (lambda L: [' '.join(l.split()) for l in L])
            check(('cal', y, cols), f(g), f(w), sh)
            if cols:
                assert max(map(len, g)) <= cols
    for a in (['13', '2026'], ['0'], ['x'], ['1', '2', '3'], ['1752']):
        sh = Shell()
        sh.run('cal', *a)
        check(('cal', a), sh.status, 1)


def two(few):
    a = lines(random.randint(0, 90), True, few).split(b'\n')[:-1]
    b = list(a)
    for _ in range(random.randint(0, 6)):
        i = random.randint(0, len(b))
        n = random.randint(0, 5)
        b[i:i + n] = lines(random.randint(0, 5), True, few).split(b'\n')[:-1]
    if random.random() < .1:
        b = []
    if random.random() < .15:               # (more than fits its windows)
        b[len(b) // 2:len(b) // 2] = [b'new %d' % i for i in range(120)]
    return [b''.join(l + b'\n' for l in x) for x in (a, b)]


def t_cmp():
    for i in range(RUNS):
        a, b = two(False)
        if random.random() < .3:
            b = a
        if random.random() < .3:
            b = a[:random.randint(0, len(a))]
        with tempfile.TemporaryDirectory() as d:
            for n, t in (('a', a), ('b', b)):
                open(os.path.join(d, n), 'wb').write(t)
            o = random.choice([[], ['-l'], ['-s']])
            want, st = unix('cmp', *o, 'a', 'b', cwd=d)
        # (the end of one: on stderr there)
        want = want.replace(b'byte', b'char')
        want = re.sub(rb'(?m)^ +|(?<= ) +', b'', want)
        if o == ['-l']:
            want = re.sub(rb'(?<= )12\b', b'15', want)
        sh = Shell(Folder(a=cr(a), b=cr(b)))
        got = sh.run('cmp', *o, 'a', 'b')
        got = re.sub(rb'(?m)cmp: EOF on [ab]\r', b'', got)
        if o == ['-l']:
            got = re.sub(rb'(?<= )0+(?=\d)', b'', got)     # (%3o there)
        check(('cmp', o, a, b), got, cr(want), sh)
        check(('cmp', o, a, b, 'status'), sh.status, st)


def patched(a, d):
    """a (lines) with a normal diff applied"""
    out, at, d = [], 0, d.split('\n')[:-1]
    i = 0
    while i < len(d):
        m = re.match(r'^(\d+)(?:,(\d+))?([acd])(\d+)(?:,(\d+))?$', d[i])
        i += 1
        f, t, k, g, h = int(m[1]), int(m[2] or m[1]), m[3], int(m[4]), \
            int(m[5] or m[4])
        if k == 'a':
            out += a[at:f]
            at = f
        else:
            out += a[at:f - 1]
            at = f - 1
            for j in range(f, t + 1):
                assert d[i] == '< ' + a[at], (d[i], a[at])
                i += 1
                at += 1
        if k == 'c':
            assert d[i] == '---'
            i += 1
        if k == 'd':
            assert g == len(out), 'line numbers'
        else:
            assert g == len(out) + 1, 'line numbers'
            for j in range(g, h + 1):
                assert d[i][:2] == '> '
                out.append(d[i][2:])
                i += 1
    return out + a[at:]


def t_diff():
    global bad
    big = same = 0
    for i in range(RUNS * 2):
        a, b = two(random.random() < .5)
        if i == 0:
            a = b'x' * 500 + b'\nsame\nsame2\n'
            b = b'x' * 499 + b'y\nsame\nsame2\n'
        sh = Shell(Folder(sub=Folder(a=cr(a)), b=cr(b)))
        got = sh.run('diff', 'sub/a', 'b').decode('latin-1').replace('\r', '\n')
        la, lb = [x.decode('latin-1').split('\n')[:-1] for x in (a, b)]
        try:
            check(('diff', a, b, got), patched(la, got), lb, sh)
        except Exception as e:
            bad += 1
            print('WRONG diff', repr(e), a, b, got)
        check(('diff status', a, b), sh.status, int(a != b))
        with tempfile.TemporaryDirectory() as d:
            for n, t in (('a', a), ('b', b)):
                open(os.path.join(d, n), 'wb').write(t)
            u = unix('diff', 'a', 'b', cwd=d)[0].decode('latin-1')
        same += got == u
        big += len(got) - len(u)
    print('diff: %d of %d word for word as this computer\'s; %d bytes longer '
          'in all' % (same, RUNS * 2, big))


def tree(d, deep=0):
    f = Folder()
    for i in range(random.randint(0, 5)):
        n = random.choice(['note', 'Song', 'x', 'read', 'TIGER']) + str(i) + \
            random.choice(['', '.txt', '.asm', '.TXT'])
        p = os.path.join(d, n)
        if random.random() < .45 and deep < 4:
            os.mkdir(p)
            f[n] = tree(p, deep + 1)
        else:
            f[n] = bytes(random.choice([0, 1, 255, 256, 257, 3000]))
            open(p, 'wb').write(f[n])
    return f


def t_find():
    for i in range(RUNS):
        d = tempfile.mkdtemp()
        t = tree(d)
        subs = [n for n in t if isinstance(t[n], Folder)]
        top = random.choice([[], ['.']] + [[n] for n in subs] +
                            [['./' + n] for n in subs])
        o = random.choice([[], ['-type', 'f'], ['-type', 'd'],
                           ['-name', '*.txt'], ['-name', '*o*'],
                           ['-name', 'n???[0-9]'][:0] + ['-name', '????1*'],
                           ['-name', '*', '-type', 'f'], ['-name', '*x*t*']])
        want = unix('find', *(top or ['.']),
                    *[{'-name': '-iname'}.get(x, x) for x in o], cwd=d)[0]
        sh = Shell(t)
        got = sh.run('find', *top, *o)
        check(('find', top, o), sorted(got.split(b'\r')),
              sorted(want.split(b'\n')), sh)

        def size(f):
            return sum(1 + size(v) if isinstance(v, Folder) else
                       (len(v) + 255) // 256 for v in f.values())

        def all_(f, p):
            for n, v in f.items():
                if isinstance(v, Folder):
                    yield from all_(v, p + '/' + n)
            yield '%-7d %s' % ((size(f) + (p != '.') + 3) // 4, p)
        s = random.choice([[], ['-s']])
        sh = Shell(t)
        got = sh.run('du', *s).decode().split('\r')[:-1]
        want = list(all_(t, '.'))
        check(('du', s), got, want[-1:] if s else want, sh)
        shutil.rmtree(d)
    sh = Shell(Folder(a=bytes(5000)))
    check('du a', sh.run('du', 'a'), b'5       a\r', sh)


def t_man():
    m = open(os.path.join(BUILD, 'cmds', 'manual'), 'rb').read()
    pages, now = {}, None
    for l in m.decode().split('\r')[:-1]:
        assert len(l) <= 50, l
        if l[0] == '.':
            now = []
            for n in l[1:].split():
                pages[n] = now
        else:
            now.append(l)
    for f in os.listdir(os.path.join(BUILD, 'cmds')):
        if f != 'manual' and not f.startswith('shell.'):
            assert f in pages, f + ': no page in apps/manual.txt'
    for where in ('Applications', 'System'):
        t = Folder({'Applications': Folder(), 'System': Folder()})
        t[where]['Commands'] = Folder(manual=m)
        for a in [[n] for n in pages] + [['LS', 'cat']]:
            sh = Shell(t)
            want = [l for n in a for l in pages[n.lower()]]
            check(('man', a), sh.run('man', *a).decode().split('\r')[:-1],
                  want, sh)
        sh = Shell(t)
        check('man', sh.run('man').decode().split(), list(pages), sh)
        sh = Shell(t)
        sh.run('man', 'cu')
        check('man cu', (sh.status, sh.err), (1, 'no page'), sh)


def main():
    for f in (t_uniq, t_tr, t_cut, t_od, t_cal, t_cmp, t_diff, t_find,
              t_man):
        b = bad
        f()
        print('%-5s %s' % (f.__name__[2:], 'ok' if bad == b else
                           '%d wrong' % (bad - b)))
    print('stack: %d bytes at most' % (STACK - low))
    print('test_cmds: %d failed' % bad)
    return 1 if bad else 0


if __name__ == '__main__':
    random.seed(6809)
    sys.exit(main())
