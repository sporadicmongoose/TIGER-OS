#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_clip.py - (2026-12-29) the clipboard (apps/clipbd.asm, clipstub.asm)
against a model, in sim6809. The drives are stood in for here: RBF and HyFS,
the file missing, short or whole, its folder in several runs, another drive
the current one. The module goes away and comes back at any time; the computer is started again now and then. No sector but
the file's may be written, and on HyFS only past the view."""
import os, random, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU
ROOT = os.path.join(HERE, "..")
tmp = tempfile.mkdtemp()


def asm(src, name):
    raw = os.path.join(tmp, name)
    subprocess.run([os.environ.get("LWASM", "lwasm"), "--6809", "--pragma=forwardrefmax", "-I", "include", "-I",
                    "build/coco2", "-I", "apps", "-DTARGET=2", "--format=raw", "-o", raw, src], cwd=ROOT, check=True)
    return open(raw, "rb").read()


SYM = {}
for f in ("build/coco2/aksyms.inc", "build/coco2/ksyms.inc", "build/coco2/geosapi.inc", "build/coco2/geosvars.inc",
          "include/memmap.inc", "include/geosregs.inc", "include/geosconst.inc", "include/clip.inc", "include/tty.inc"):
    for line in open(os.path.join(ROOT, f)):
        m = re.match(r"(\w+)\s+equ\s+(\$[0-9A-Fa-f]+|\d+)\b(?![+])", line)
        if m:
            v = m.group(2)
            SYM.setdefault(m.group(1), int(v[1:], 16) if v[0] == "$" else int(v))
MOD = asm("apps/clipbd.asm", "clipbd")
PROG, MODAT, BUF, REC, DONE, BV = 0x4000, 0x5000, 0x6000, 0x3F00, 0xFF1D, 0x7000
NAMES = ["put", "get", "CLEAR", "PUT", "KINDS", "GET"]
with open(os.path.join(tmp, "p.asm"), "w") as f:
    f.write(' include "geosapi.inc"\n include "geosconst.inc"\n include "clip.inc"\n org $%X\n' % PROG)
    f.write(" lbra clip_put\n lbra clip_get\n")
    for n in NAMES[2:6]:
        f.write(" CLIP CB_%s\n rts\n" % n)
    f.write(' include "clipstub.asm"\n')
prog = asm(os.path.join(tmp, "p.asm"), "p")
ENT = dict(zip(NAMES, [PROG, PROG + 3] + [PROG + 6 + 5 * i for i in range(4)]))
FULL, NONE, BAD = SYM["INSUFF_SPACE"], SYM["FILE_NOT_FOUND"], SYM["INV_PARAM"]
FAIL = []
rnd = random.Random(1229)


class M:
    def __init__(s, hyfs, sectors, cur):
        s.m = bytearray(rnd.randbytes(65536))
        s.m[PROG:PROG + len(prog)] = prog
        s.hy, s.cur, s.loaded = hyfs, cur, False
        s.m[SYM["curDrive"]], s.m[SYM["sysDrv"]] = cur, 2
        s.w(SYM["rbf_dir"], 0xABCD)
        s.w(SYM["bv_fs"], BV if hyfs is not None else 0)
        s.w(SYM["cbSeq"], 0)
        s.disk, s.file = {}, 9000
        s.pool = rnd.random() < .5              # read again for each call
        put = lambda n, b, at=0: s.disk.__setitem__(n, bytes(at) + b + bytes(256 - at - len(b)))
        put(0, (77).to_bytes(3, "big"), 8)
        ent = lambda nm, fd: (nm[:-1] + bytes([nm[-1] | 128])).ljust(29, b"\0") + fd.to_bytes(3, "big")

        def folder(fd, items, at):
            items = items + [bytes(32)] * (-len(items) % 8)
            secs = [b"".join(items[i:i + 8]) for i in range(0, len(items), 8)]
            seg, i = b"", 0
            while i < len(secs):                        # in runs, apart
                n = rnd.randrange(1, 4)
                n = min(n, len(secs) - i)
                seg += at.to_bytes(3, "big") + n.to_bytes(2, "big")
                for k in range(n):
                    put(at + k, secs[i + k])
                at, i = at + n + 5, i + n
            put(fd, seg, 0x10)
        junk = lambda n: [ent(rnd.choice((b"Clip", b"Clipboards", b"Clip Library", b"Sys", b"Systems", b"clipboard")), 5)
                          if rnd.random() < .7 else bytes(32) for _ in range(n)]
        folder(77, junk(3) + [ent(b"System", 300)] + junk(2), 400)
        folder(300, junk(rnd.randrange(70)) + ([ent(b"Clipboard", 700)] if sectors else []) + junk(3), 1000)
        put(700, s.file.to_bytes(3, "big") + sectors.to_bytes(2, "big"), 0x10)
        for k in range(sectors):
            s.disk[s.file + k] = rnd.randbytes(256)
        if sectors and rnd.random() < .7:
            s.disk[s.file] = b"TCLP\2\0\1\1\1\0\5" + bytes(245)      # one from before
        s.n, s.cap = sectors, max(0, min(sectors, 256) - 1) * 256
        # the file missing: made on a hard drive (1), or that fails (2, the
        # drive full); never on a floppy (0)
        s.make, s.open, s.mode = folder, False, rnd.randrange(3)
        s.m[SYM["driveType"] + 2] = 0x30 if s.mode else 0
        s.ent = ent
        s.fh = rnd.choice((5, 0xFF, 0xE3))
        s.m[SYM["fh_desc"]] = s.fh

    def w(s, a, v):
        s.m[a], s.m[a + 1] = v >> 8 & 255, v & 255

    def r(s, a):
        return s.m[a] << 8 | s.m[a + 1]

    def read(s, a):
        return s.m[a]

    def write(s, a, v):
        s.m[a] = v

    def call(s, name, a=0, b=0, x=0, y=0):
        if name == "free":
            s.m[MODAT:MODAT + len(MOD)] = rnd.randbytes(len(MOD))
            s.loaded = False
            return
        c = CPU(s)
        c.dp, c.a, c.b, c.x, c.y, c.u, c.s, c.cc = 0, a, b, x, y, 0x3333, 0x3E00, 0
        s.w(0x3E00, DONE)
        c.pc = ENT[name]
        for _ in range(9000000):
            pc = c.pc
            if pc == DONE:
                break
            if pc == SYM["IOCall"]:                 # the Kernal: the library, tkIx
                ret = s.r(c.s)
                n = s.m[ret] - 58
                if not 0 <= n < 4:
                    FAIL.append("IOCall %d" % (n + 58))
                s.w(c.s, ret + 1)
                if not s.loaded or s.pool:
                    s.m[MODAT:MODAT + len(MOD)] = MOD
                    s.loaded = True
                s.m[SYM["tkIx"]] = n
                c.pc = MODAT + s.r(MODAT + s.r(MODAT + 9))
                continue
            if False:
                pass
            elif pc == SYM["TTYCall"]:              # "Handles"
                ret = s.r(c.s)
                n = s.m[ret]
                s.w(c.s, ret + 1)
                s.m[SYM["fh_desc"]] = 5 if s.fh == 0xFF else s.fh
                s.w(SYM["rbf_dir"], 0x2222)
                s.m[0x8000:0x8100] = rnd.randbytes(256)
                c.cc &= 0xFE
                if s.n >= 2 and n != 3 or not s.mode or s.m[SYM["curDrive"]] != 2 or MODAT <= c.x < MODAT + len(MOD) and n != 3:
                    FAIL.append("the file made for nothing, or a name in the library")
                if n == 0:
                    if s.m[c.x:c.x + 18] != b"/System/Clipboard\0" or c.b != 0x13 or s.open:
                        FAIL.append("TTY_OPEN")
                    s.open, c.a = True, 7
                    s.made = True
                elif n == 81:
                    if c.a != 7 or s.m[c.x:c.x + 4] != b"\0\0\x80\0":
                        FAIL.append("FD_FTRUNCATE")
                    if s.mode == 2:
                        c.cc |= 1
                        c.x = FULL
                    else:
                        s.n = 128
                        s.make(300, [s.ent(b"Clipboard", 700)], 1000)
                        s.disk[700] = bytes(16) + s.file.to_bytes(3, "big") + (128).to_bytes(2, "big") + bytes(235)
                        for k in range(128):
                            s.disk[s.file + k] = rnd.randbytes(256)
                elif n == 3:
                    if c.a != 7 or not s.open:
                        FAIL.append("TTY_CLOSE")
                    s.open = False
                else:
                    FAIL.append("TTYCall %d" % n)
            elif pc == SYM["md_free"]:
                if c.x != SYM["fh_desc"] or s.fh != 0xFF:
                    FAIL.append("md_free")
                s.m[c.x] = 0xFF
            elif pc in (SYM["ReadLSN"], SYM["WriteLSN"]):
                n = c.a << 8 | c.b
                if s.m[SYM["curDrive"]] != 2:
                    FAIL.append("a sector of another drive")
                if pc == SYM["ReadLSN"]:
                    s.m[c.x:c.x + 256] = s.disk[n]
                else:
                    s.save(n, c.x, s.hy)
                c.cc &= 0xFE
                c.a = c.b = 0x99
            elif pc in (SYM["SetDevice"], SYM["OpenDisk"]):
                if pc == SYM["SetDevice"]:
                    s.m[SYM["curDrive"]] = c.a - 8
                s.w(SYM["rbf_dir"], 0x1111)
                c.a = c.b = 0x99
                c.x = 0x9999
                c.cc &= 0xFE
            elif pc in (BV + 11, BV + 14) and s.hy is not None:
                if c.a != 2 or c.b or c.u != 1:
                    FAIL.append("a raw sector's registers")
                if pc == BV + 14:
                    s.save(c.x, c.y, not s.hy)
                elif c.x:
                    s.m[c.y:c.y + 256] = s.disk[c.x]
                else:
                    s.m[c.y:c.y + 256] = (b"HyFS" if s.hy else b"\0\1\2\3") + bytes(252)
                c.a = c.b = 0x99
                c.x = c.y = c.u = 0x9999
                c.cc &= 0xFE
            elif not (PROG <= pc < PROG + len(prog) or MODAT <= pc < MODAT + len(MOD)):
                raise SystemExit("ran away: %04X in %s" % (pc, name))
            else:
                c.step()
                continue
            c.pc = s.r(c.s)
            c.s += 2
        else:
            raise SystemExit(name + " did not return")
        if s.m[SYM["curDrive"]] != s.cur or s.r(SYM["rbf_dir"]) != 0xABCD:
            FAIL.append(name + ": the drive or folder")
        if s.open or s.m[SYM["fh_desc"]] != s.fh:
            FAIL.append(name + ": a handle, or Handles, left")
        if c.u != 0x3333 or c.s != 0x3E02:
            FAIL.append(name + ": U or S")
        return c

    def save(s, n, at, wrong):
        if wrong or not s.file <= n < s.file + s.n:
            FAIL.append("sector %d written%s" % (n, " the wrong way" if wrong else ""))
        s.disk[n] = bytes(s.m[at:at + 256])


steps = 0
LONG = "-l" in sys.argv
for case in range(400 if LONG else 40):
    hyfs = (None, True, False)[case % 3]            # no HyFS module; on HyFS; module there, an RBF drive
    v = M(hyfs, (128, 128, 0, 128, 3, 300, 2, 1)[case % 8], rnd.choice((2, 0)))
    if v.n < 2:
        v.cap = 127 * 256 if v.mode == 1 else -1
    have, seq = [], None                            # (kind, bytes), in order

    def rec(k, ln, pos, cnt):
        v.m[REC:REC + 12] = bytes((12, k)) + ln.to_bytes(3, "big") + pos.to_bytes(3, "big") + cnt.to_bytes(2, "big") + BUF.to_bytes(2, "big")

    def put(k, d):
        """a kind put in pieces -> its error or None"""
        p, big = 0, len(d) > 3000
        while True:
            n = min(len(d) - p, rnd.choice((1, 100, 256, 700, 4000)) if not big else rnd.choice((256, 4096, 5000)))
            rec(k, len(d), 0, n)
            v.m[BUF:BUF + n] = d[p:p + n]
            c = v.call("PUT", a=1, b=2, x=REC, y=3)
            if c.cc & 1:
                return c.x
            if (c.a, c.b, c.x, c.y) != (1, 2, REC, 3):
                FAIL.append("PUT's registers")
            p += n
            if rnd.random() < .3:
                v.call("free")
            if rnd.random() < .1 and have:              # (something read in between)
                q, e = rnd.choice(have)
                w = v.call("get", a=q, x=BUF, y=300)
                if w.a << 8 | w.b != min(300, len(e)) or v.m[BUF:BUF + min(300, len(e))] != e[:300]:
                    FAIL.append("clip_get between two pieces")
            if p >= len(d):
                return None
    for step in range(30):
        before = list(have)
        op = rnd.choice(("clear", "copy", "copy", "copy", "more", "clip_put", "bad", "boot"))
        room = v.cap - sum(len(d) for _, d in have)
        size = lambda: rnd.choice((0, 1, 200, 255, 256, 257, 512, 1446, 6000))
        if op == "boot" and rnd.random() < .5:
            v.call("free")
            v.w(SYM["cbSeq"], 0)
            have = []
        elif op in ("clear", "copy"):
            ks = rnd.sample(range(1, 256), rnd.randrange(1, 5)) if op == "copy" else []
            new = [(k, rnd.randbytes(size())) for k in ks]
            need = rnd.choice((sum(len(d) for _, d in new), 0)) if ks else rnd.choice((0, max(v.cap, 0), v.cap + 1, 70000, 1 << 23))
            c = v.call("CLEAR", b=need >> 16, x=need & 0xFFFF)
            if c.cc & 1:
                if need <= v.cap or c.x != FULL:
                    FAIL.append("CLEAR %d refused, room %d" % (need, v.cap))
            else:
                if need > max(v.cap, 0):
                    FAIL.append("CLEAR %d taken, room %d" % (need, v.cap))
                have = []
                for k, d in new:
                    if rnd.random() < .3:
                        v.call("free")
                    e, ok = put(k, d), len(d) <= v.cap - sum(len(q) for _, q in have)
                    if (e is None) != ok or e not in (None, FULL):
                        FAIL.append("PUT %d: %s, room %d" % (len(d), e, v.cap))
                    if ok:
                        have.append((k, d))
        elif op == "more":                          # one more kind, or the same again
            k = rnd.choice([k for k, _ in have] + [rnd.randrange(1, 256)])
            d = rnd.randbytes(size())
            e = put(k, d)
            if any(k == q for q, _ in have):
                want = BAD if v.cap >= 0 else FULL
            else:
                want = None if len(d) <= room and len(have) < 8 else FULL
            if e != want:
                FAIL.append("one more: %s, not %s" % (e, want))
            elif e is None:
                have.append((k, d))
        elif op == "clip_put":
            d, k = rnd.randbytes(size()), rnd.randrange(1, 256)
            v.m[BUF:BUF + len(d)] = d
            c = v.call("put", a=k, x=BUF, y=len(d))
            if (c.cc & 1) != (len(d) > v.cap):
                FAIL.append("clip_put %d" % len(d))
            elif not c.cc & 1:
                have = [(k, d)]
                if (c.a, c.x, c.y) != (k, BUF, len(d)):
                    FAIL.append("clip_put's registers")
        elif op == "bad" and v.cap >= 600 and not any(k == 99 for k, _ in have) and len(have) < 6 and room > 600:
            if any(k == 97 for k, _ in have):
                continue
            rec(97, 0, 0, 0)                        # (one half there from before goes)
            v.call("PUT", x=REC)
            have.append((97, b""))
            rec(99, 300, 0, 200)                    # begun, then too much, or another in between
            if v.call("PUT", x=REC).cc & 1:
                FAIL.append("a first piece")
            if rnd.random() < .5:
                c = v.call("PUT", x=REC)
                if not c.cc & 1 or c.x != BAD:
                    FAIL.append("more than was said")
            elif not any(k == 98 for k, _ in have):
                d = rnd.randbytes(70)
                if put(98, d) is not None:
                    FAIL.append("another in between")
                have.append((98, d))
            v.call("free")
        if rnd.random() < .5:
            v.call("free")
        big = rnd.choice((0, 2, 8, 20))
        v.m[BUF:BUF + 21] = bytes([0xEE]) * 21
        c = v.call("KINDS", a=big, b=7, x=BUF)
        ks = bytes(k for k, _ in have)[:big]
        if c.cc & 1 or c.a != len(have) or v.m[BUF:BUF + 21] != ks + bytes([0xEE]) * (21 - len(ks)) or (c.b, c.x) != (7, BUF):
            FAIL.append("KINDS after %s: %d, not %d" % (op, c.a, len(have)))
        if c.y != v.r(SYM["cbSeq"]) or (have and not c.y):
            FAIL.append("the number")
        if have != before and have and c.y == seq:
            FAIL.append("the same number after a change")
        if have == before and op in ("clip_put", "clear", "more") and have and c.y != seq and seq is not None:
            FAIL.append("another number, nothing changed")
        seq = c.y
        for k, d in have + [(0, None), (next(k for k in range(1, 256) if all(k != q for q, _ in have)), None)]:
            p = 0 if d is None else rnd.choice((0, len(d), len(d) + 9, rnd.randrange(len(d) + 1), 0x20000))
            n = rnd.choice((0, 1, 256, 300, 4000, 9000))
            rec(k, 0xABCDEF, p, n)
            v.m[BUF - 1], v.m[BUF + n] = 0x5A, 0xA5
            c = v.call("GET", x=REC)
            if d is None:
                if not c.cc & 1 or c.x != NONE:
                    FAIL.append("GET of a kind that isn't there")
                continue
            want = d[p:p + n]
            r = v.m[REC:REC + 12]
            if c.cc & 1 or c.a << 8 | c.b != len(want) or v.m[BUF - 1:BUF + len(want)] != b"\x5a" + want or v.m[BUF + n] != 0xA5:
                FAIL.append("GET %d at %d of %d" % (n, p, len(d)))
            if int.from_bytes(r[2:5], "big") != len(d) or int.from_bytes(r[5:8], "big") != p + len(want):
                FAIL.append("GET: the record")
        if have and rnd.random() < .3:
            k, d = rnd.choice(have)
            c = v.call("get", a=k, x=BUF, y=500)
            if c.cc & 1 or c.a << 8 | c.b != min(500, len(d)) or v.m[BUF:BUF + min(500, len(d))] != d[:500]:
                FAIL.append("clip_get")
        elif not have:
            c = v.call("get", a=1, x=BUF, y=500)
            if c.cc & 1 or c.a or c.b or c.x != BUF:
                FAIL.append("clip_get of nothing")
        steps += 1
    if FAIL:
        break
for f in FAIL[:12]:
    print("FAIL", f)
print("test_clip: %d steps, %d failures; the module %d bytes, the stub %d" % (steps, len(FAIL), len(MOD), len(prog) - 26))
sys.exit(1 if FAIL else 0)
