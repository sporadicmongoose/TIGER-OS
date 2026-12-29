#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_hycheck.py - Verify Disk's check and repair of a HyFS drive
(apps/hycheck.inc) in sim6809, on volumes damaged at random: tools/hyfs.py
must find them sound after it, every file that was not hurt the same, the
lost ones in Lost Files, and a second run nothing to do. The drive's raw
sectors, the dialog boxes and the Kernal's folder calls are answered here.
  test_hycheck.py [VOLUMES] [SEED]"""
import os
import random
import re
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import hyfs                                             # noqa: E402
from sim6809 import CPU                                 # noqa: E402

ROOT = os.path.join(HERE, "..")
raw = os.path.join(tempfile.mkdtemp(), "v.raw")
subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2", "-I", "apps",
                "-DTARGET=2", "--format=raw", "--list=" + raw[:-3] + "lst", "-o", raw, "apps/verify.asm"], cwd=ROOT, check=True)
CODE = open(raw, "rb").read()
L = {}
for line in open(raw[:-3] + "lst", errors="replace"):
    m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
    if m:
        L.setdefault(m.group(2), int(m.group(1), 16))
S = {}
for f in ("build/coco2/geosapi.inc", "build/coco2/geosvars.inc", "build/coco2/aksyms.inc", "include/memmap.inc", "include/geosconst.inc"):
    for line in open(os.path.join(ROOT, f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
        if m:
            S.setdefault(m.group(1), int(m.group(2), 16))
for line in open(os.path.join(ROOT, "include/geosregs.inc")):
    m = re.match(r"(\w+)\s+equ\s+\$([0-9A-Fa-f]+)", line)
    if m:
        S.setdefault(m.group(1), int(m.group(2), 16))
BASE, SEEN, TAB, STOP, STACK = 0x2800, 0x5000, 0xC000, 0xFF1D, 0x03F0


class Bus:
    def __init__(self):
        self.m = bytearray(65536)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        if not (a < 0x400 or BASE + L["v_s1"] <= a < BASE + L["v_q"] or BASE + L["s_lost2"] <= a < SEEN + 0x1000
                or 0x8000 <= a < 0xC000):
            raise SystemExit("a write at %04X, pc %04X" % (a, cpu.pc - BASE))
        self.m[a] = v


def verify(v, yes=True):
    """Verify Disk on this volume -> (the boxes shown, their numbers, sectors written, cycles)"""
    global cpu
    bus = Bus()
    m = bus.m
    m[BASE:BASE + len(CODE)] = CODE
    m[BASE + len(CODE):BASE + len(CODE) + 2048] = bytes(random.randrange(256) for _ in range(2048))
    m[S["bv_fs"]:S["bv_fs"] + 2] = struct.pack(">H", TAB)
    cpu = CPU(bus)
    cpu.pc, cpu.s = BASE + L["hycheck"], STACK
    boxes, nums, wrote = [], [], []
    dlg = {BASE + a: n for n, a in L.items() if n.startswith("dlg_") and n != "dlg_x"}
    # (hc_is reads the header first)
    m[BASE + len(CODE) + 1280:BASE + len(CODE) + 1536] = v.rd(0)
    pool = {}
    mine = lambda n: S.get(n, -1)       # noqa: E731
    at = {S[n]: n for n in ("DoDlgBox", "RstrAppl", "RoundBox", "PutString", "OpenDisk", "SetCurDir", "MakeSubDir", "FindFile",
                            "mm_alloc", "mm_rel", "ErrorBox")}
    at[TAB + 11], at[TAB + 14] = "rd", "wr"
    folder = None
    n = 0
    while True:
        n += 1
        if n > 400_000_000:
            raise SystemExit("it doesn't end: pc %04X" % (cpu.pc - BASE))
        k = at.get(cpu.pc)
        if k is None:
            if not BASE <= cpu.pc < BASE + len(CODE):
                raise SystemExit("ran away to %04X" % cpu.pc)
            cpu.step()
            continue
        cy = 0
        if k in ("rd", "wr"):
            if cpu.b or cpu.u != 1 or cpu.x >= v.sectors:
                raise SystemExit("raw: B %d, U %d, X %d" % (cpu.b, cpu.u, cpu.x))
            if k == "rd":
                m[cpu.y:cpu.y + 256] = v.rd(cpu.x)
            else:
                wrote.append(cpu.x)
                v.wr(cpu.x, bytearray(m[cpu.y:cpu.y + 256]))
        elif k == "RstrAppl":
            if cpu.s != STACK or pool:
                raise SystemExit("the end: S %04X, pages kept %s" % (cpu.s, pool))
            return boxes, nums, wrote, cpu.cycles
        elif k == "DoDlgBox":
            p = m[S["r0"]] << 8 | m[S["r0"] + 1]
            boxes.append(dlg[p])
            if dlg[p] == "dlg_hbad":
                nums[:] = [int(bytes(m[a:a + 16]).split(b"\0")[0].split(b":")[1])
                           for a in (m[S[r]] << 8 | m[S[r] + 1] for r in ("a2", "a3", "a4"))]
                m[S["r0L"] if "r0L" in S else S["r0"] + 1] = S.get("YES", 3) if yes else S.get("NO", 4)
        elif k == "mm_alloc":
            pool[SEEN] = cpu.b
            m[SEEN:SEEN + cpu.b * 256] = b"\xA5" * (cpu.b * 256)
            cpu.x = SEEN
        elif k == "mm_rel":
            if pool.pop(cpu.x, None) != cpu.b:
                raise SystemExit("mm_rel: %04X, %d" % (cpu.x, cpu.b))
        elif k == "ErrorBox":
            boxes.append("error %d" % cpu.x)
        elif k in ("MakeSubDir", "FindFile"):
            p = S["r0"] if k == "MakeSubDir" else S["r6"]
            p = m[p] << 8 | m[p + 1]
            name = bytes(m[p:p + 32]).split(b"\0")[0]
            w = hyfs.Volume(v.img)      # (as the Kernal finds it now)
            if k == "MakeSubDir":
                cy = w.find(w.root, name) is not None
                if not cy:
                    w.mkdir("/" + name.decode())
            else:
                lsn = w.c_lsn(w.find(w.root, name)[1])
                e = S["dirEntryBuf"] + S.get("OFF_DE_TR_SC", 1)
                m[e], m[e + 1] = (lsn >> 8) + 1, lsn & 255
        cpu.cc = cpu.cc & ~1 | cy
        cpu.pc = m[cpu.s] << 8 | m[cpu.s + 1]
        cpu.s += 2


def tree(v):
    out = {}

    def go(a, path):
        for name, da, kind, *_ in v.entries(a):
            p = path + "/" + name.decode()
            try:
                out[p] = None if kind == hyfs.K_FOLDER else {r: v.read_record(da, r) for r in v.records(da)}
            except hyfs.HyFSError:
                out[p] = "damaged"
            if kind == hyfs.K_FOLDER:
                go(da, p)
    go(v.root, "")
    return out


def fresh(rnd):
    v = hyfs.format_volume(bytearray(), rnd.choice((2048, 4096, 9000)), b"Check", 0, vid=7)
    dirs = ["", "/A", "/A/B", "/A/B/C", "/.Trash", "/D"]
    for p in dirs[1:]:
        v.makedirs(p)
    if rnd.random() < .3:
        v.makedirs("/" + "/".join("deep%d" % k for k in range(9)))
    for k in range(rnd.randrange(5, 60)):
        p = "%s/f%02d" % (rnd.choice(dirs), k)
        body = lambda: bytes(rnd.randrange(256) for _ in range(rnd.choice((0, 5, 300, 3000))))     # noqa: E731
        if rnd.random() < .15:          # records, past seven: index blocks
            v.put(p, b"", records={r: (body(), b"\0\0\0\0") for r in rnd.sample(range(30), 9)})
        else:
            v.put(p, body())
    for k in range(3):                  # files in pieces
        a = v.find(v.root, b"grow%d" % k)
        if a is None and rnd.random() < .5:
            v.put("/grow%d" % k, b"x" * 700)
    if rnd.random() < .3:
        t = v.make_temp()
        v.grow(t, 0, 5)
        v.grow(t, 1, 3)
    return v


def set_entry(v, fa, i, da, kind):
    e = v.entries(fa)
    e[i] = (e[i][0], da, kind) + tuple(e[i][3:])
    v.repair_entries(fa, e)


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 8
    rnd = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1229)
    random.seed(1)
    bad = 0
    slow = 0

    def ok(c, what):
        nonlocal bad
        if not c:
            bad += 1
            print("FAIL:", what)

    for trial in range(count):
        v = fresh(rnd)
        ok(not v.check(), "%d: the volume made is not sound: %s" % (trial, v.check()[:2]))
        was = tree(v)
        hurt, lost, did, spoilt = set(), [], [], {}
        for _ in range(rnd.randrange(0, 6) if trial else 0):
            files = [p for p in was if p not in hurt and was[p] is not None and p not in spoilt]
            what = rnd.randrange(11)
            did.append(what)
            if what == 0:               # clusters marked used that nothing has
                for _ in range(20):
                    c = rnd.randrange(v.z_clusters)
                    s = v.rd(v.z_map + c // 2048)
                    s[c % 2048 >> 3] |= 0x80 >> (c & 7)
                    v.wr(v.z_map + c // 2048, s)
            elif what == 1:
                v.wr(v.z_map + v.z_groups, bytearray(256))
            elif what == 2:
                v.wr(v.sectors - 1, bytearray(256))
            elif what == 3:
                v.z_free = 77
                v.write_header()
            elif files:
                p = rnd.choice(files)
                fa, name = v._parent(p)
                e = v.entries(fa)
                i = [x[0] for x in e].index(name)
                a = e[i][1]
                if what == 4:
                    v.wr(v.c_lsn(a), bytearray(256))
                    hurt.add(p)
                elif what == 5:
                    d = v.rd_desc(a)
                    d[0x20:0x24] = bytes(4)
                    v.wr_desc(a, d)
                elif what == 6:
                    d = v.rd_desc(fa)
                    d[0x38:0x3C] = b"\0\0\1\0"
                    v.wr_desc(fa, d)
                elif what == 7:         # Thistle's: the entry made the folder's own
                    set_entry(v, fa, i, fa, hyfs.K_FOLDER)
                    hurt.add(p)
                    lost.append(was[p])
                elif what == 8:
                    v.repair_entries(fa, e[:i] + e[i + 1:])
                    hurt.add(p)
                    lost.append(was[p])
                elif what == 9:         # a file's cluster marked free
                    c = rnd.choice(v.all_clusters(a)[1:] or [(a, 1)])[0]
                    s = v.rd(v.z_map + c // 2048)
                    s[c % 2048 >> 3] &= ~(0x80 >> (c & 7))
                    v.wr(v.z_map + c // 2048, s)
                elif what == 10:        # a descriptor spoilt but marked: stays as it is
                    s = v.rd(v.c_lsn(a))
                    s[0xF0] ^= 0x55
                    v.wr(v.c_lsn(a), s)
                    hurt.add(p)
                    spoilt[p] = (a, bytes(s))
        spoilt = {p: x for p, x in spoilt.items() if bytes(v.rd(v.c_lsn(x[0]))) == x[1]}
        tag = "%d %s" % (trial, did)
        need = bool(v.check())
        before = bytes(v.img)
        boxes, nums, wrote, cyc = verify(v, False)
        ok(not wrote and bytes(v.img) == before, tag + ": it wrote when only asked to look")
        if spoilt:                      # (check() names it: the boxes say if there is more)
            need = boxes == ["dlg_hbad"]
            ok(need or boxes == ["dlg_hleft"], tag + ": %s" % boxes)
        else:
            ok(boxes == (["dlg_hbad"] if need else ["dlg_ok"]), tag + ": %s, %s" % (boxes, v.check()[:3]))
        slow = max(slow, cyc)
        if not need:
            continue
        boxes, nums, wrote, cyc = verify(v)
        ok(boxes == ["dlg_hbad", "dlg_hleft" if spoilt else "dlg_hdone"], tag + ": %s" % boxes)
        v = hyfs.Volume(v.img)
        for p, (a, x) in spoilt.items():
            ok(bytes(v.rd(v.c_lsn(a))) == x, tag + ": %s, damaged, was written" % p)
            fa, name = v._parent(p)
            ok(v.find(fa, name) is not None, tag + ": %s, damaged, is gone" % p)
        done, left = v.repair()         # the reference finds nothing more to do
        ok(not done, tag + ": the reference still does %s" % done[:3])
        p2 = [] if spoilt else v.check()
        ok(not p2, tag + ": not sound after: %s" % p2[:3])
        now = tree(v)
        for p in was:
            ok(p in hurt or now.get(p, 0) == was[p], tag + ": %s is not as it was" % p)
        found = [now[p] for p in now if p.startswith("/Lost Files/")]
        ok(len(found) == nums[1], tag + ": %d found, the box said %d" % (len(found), nums[1]))
        if 9 not in did:                # (its cluster marked free: not to be told from a freed file)
            ok(all(x in found for x in lost), tag + ": %d lost, %d found" % (len(lost), len(found)))
        boxes, nums, wrote, cyc = verify(v)
        ok(boxes == ["dlg_hleft" if spoilt else "dlg_ok"] and not wrote, tag + ": again: %s %s" % (boxes, nums))
    # folders deeper than it goes: left alone, and what is in them is not "lost"
    v = fresh(rnd)
    deep = "/" + "/".join("d%d" % k for k in range(22))
    v.makedirs(deep)
    v.put(deep + "/far", b"away" * 200)
    was = tree(v)
    boxes, nums, wrote, cyc = verify(v)
    ok(boxes == ["dlg_hleft"] and not wrote, "deep: %s" % boxes)
    v.wr(v.sectors - 1, bytearray(256))
    boxes, nums, wrote, cyc = verify(v)
    v = hyfs.Volume(v.img)
    ok(boxes == ["dlg_hbad", "dlg_hleft"] and tree(v) == was and not v.check(), "deep, repaired: %s %s" % (boxes, v.check()[:3]))
    print("test_hycheck: %d volumes, %d failed; the longest look %.1f million cycles" % (count, bad, slow / 1e6))
    sys.exit(bad != 0)


if __name__ == "__main__":
    main()
