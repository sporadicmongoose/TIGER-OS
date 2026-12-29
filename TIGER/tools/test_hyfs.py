#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_hyfs.py - HyFS version 1's reference (tools/hyfs.py, docs/hyfs.md):
a volume made, filled, changed and checked."""
import os
import random
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import hyfs  # noqa: E402

n = 0


def ok(cond, what):
    global n
    if not cond:
        sys.exit("FAIL: " + what)
    n += 1


def sound(v, what):
    p = v.check()
    ok(not p, what + ": " + "; ".join(p[:3]))


ok(hyfs.crc16(b"123456789") == 0x29B1, "CRC-16/CCITT check value")
ok(hyfs.name_hash(b"Letter") == hyfs.name_hash(b"LETTER"), "the hash folds case")
ok(hyfs.same_name(b"caf\xe9", b"CAF\xc9"), "Latin-1 folds case")
ok(not hyfs.same_name(b"a", b"b"), "different names differ")

rnd = random.Random(7)
for shift in (0, 1, 3):
    img = bytearray()
    when = hyfs.fmt_time((2026, 12, 20, 12, 0, 0))
    v = hyfs.format_volume(img, 9000, b"Work", shift, offset=3, when=when, vid=1234)
    ok(len(img) == 9003 * 256, "the image grown to the volume")
    sound(v, "an empty volume (S=%d)" % shift)
    free0 = v.z_free
    v = hyfs.Volume(img, 3)
    ok(v.entries(v.root) == [], "the root empty")
    v.makedirs("/USER/Pete/Documents")
    v.mkdir("/System")
    ok(len(v.entries(v.root)) == 2, "two folders in the root")
    small = b"hello"
    v.put("/USER/Pete/hi.txt", small, gtype=0x07)
    ok(v.get("/user/pete/HI.TXT") == small, "a small file, found without case")
    d = v.rd_desc(v.walk("/USER/Pete/hi.txt"))
    ok(d[0x27] == (hyfs.T_INLINE if shift else hyfs.T_HERE),
       "a small file in its descriptor (S >= 1; S = 0 never: TIGER's view)")
    if shift == 0:
        ok(v.z_start % 8 == 0, "S = 0: the zone's first sector a multiple of 8")
    mid = bytes(rnd.randrange(256) for _ in range(3000))
    v.put("/USER/Pete/Documents/mid.bin", mid, tag=b"TEXT")
    ok(v.get("/USER/Pete/Documents/mid.bin") == mid, "a file of several clusters")
    ok(v.records(v.walk("/USER/Pete/Documents/mid.bin"))[0][0] == b"TEXT", "its type tag")
    recs = {r: (bytes(rnd.randrange(256) for _ in range(rnd.randrange(0, 900))), b"\0\0\0\0")
            for r in range(0, 40, 3)}
    recs[130] = (b"a thumbnail", b"THMB")
    a = v.put("/USER/Pete/Documents/vlir", b"", gtype=0x07, records=recs)
    for r, (dat, tg) in recs.items():
        ok(v.read_record(a, r) == dat, "VLIR record %d" % r)
    ok(set(v.records(a)) == set(recs), "the records listed")
    ok(v.rd_desc(a)[0x25] == 1, "a VLIR file")
    sound(v, "after files (S=%d)" % shift)
    for i in range(60):                 # a folder grows into blocks
        v.put("/System/file %02d with a longer name" % i, bytes([i]) * (i * 7))
    ok(len(v.entries(v.walk("/System"))) == 60, "sixty entries")
    ok(v.rd_desc(v.walk("/System"))[0x27] != hyfs.T_INLINE, "the folder in blocks")
    ok(v.get("/System/FILE 42 WITH A LONGER NAME") == bytes([42]) * 294, "found in a block")
    sound(v, "a large folder (S=%d)" % shift)
    v.write_record(a, 3, b"replaced")
    ok(v.read_record(a, 3) == b"replaced", "a record replaced")
    v.delete_record(a, 6)
    ok(6 not in v.records(a), "a record deleted")
    sound(v, "records changed (S=%d)" % shift)
    for i in range(60):
        v.remove("/System/file %02d with a longer name" % i)
    ok(v.rd_desc(v.walk("/System"))[0x27] == (hyfs.T_INLINE if shift else hyfs.T_HERE),
       "the folder back in its descriptor (S >= 1)")
    for p in ("/USER/Pete/Documents/vlir", "/USER/Pete/Documents/mid.bin", "/USER/Pete/hi.txt"):
        v.remove(p)
    for p in ("/USER/Pete/Documents", "/USER/Pete", "/USER", "/System"):
        v.remove(p)
    sound(v, "emptied (S=%d)" % shift)
    ok(v.z_free == free0, "every cluster back (S=%d)" % shift)

# fragmentation: a file across many runs uses extent blocks
img = bytearray()
v = hyfs.format_volume(img, 2048, b"Frag")
v.put("/fill", b"z" * (256 * 1060))      # (little room left: the free space in pieces)
for i in range(300):
    v.put("/f%03d" % i, b"x" * 256)
for i in range(0, 300, 2):
    v.remove("/f%03d" % i)
big = bytes(rnd.randrange(256) for _ in range(256 * 140))
a = v.put("/big", big)
d = v.rd_desc(a)
ents = [e for _, e, _ in v._entries(d)]
ok(ents[0][8] == 0x80, "a fragmented record's extents in a block")
ok(v.get("/big") == big, "a fragmented file read back")
sound(v, "fragmented")

# the check finds damage
img2 = bytearray(img)
w = hyfs.Volume(img2)
p = (w.c_lsn(a)) * 256
img2[p + 0x30] ^= 0xFF
ok(any("damaged" in x for x in w.check()), "a damaged descriptor found")
img3 = bytearray(img)
w = hyfs.Volume(img3)
w._mark(next(c for c in range(w.z_clusters) if not w.used(c)), 1, True)
w.write_header()
ok(any("in no file" in x for x in w.check()), "a lost cluster found")

# names
try:
    v.put("/a/b", b"")
    ok(False, "a missing folder refused")
except hyfs.HyFSError:
    ok(True, "")
try:
    v.put("/BIG", b"again")
    ok(v.get("/big") == b"again", "the same name, another case: replaced")
except hyfs.HyFSError:
    ok(False, "replace")
try:
    hyfs.Volume(bytearray(512 * 256))
    ok(False, "not HyFS refused")
except hyfs.HyFSError:
    ok(True, "")

# TIGER's RBF view's rules: the clusters after an RBF map of the volume;
# 8 entries a folder block at most
img = bytearray()
v = hyfs.format_volume(img, 65535, b"Big", 1)
ok(v.z_start >= 1 + (65535 + 2047) // 2048, "the clusters past an RBF map's room")
for i in range(30):
    v.put("/%d" % i, b"")
raw = v.read_record(v.root, 0)
for b in range(0, len(raw), 256):
    blk = raw[b:b + 256]
    o = k = 0
    while blk[o]:
        o += blk[o]
        k += 1
    ok(k <= 8, "8 entries a block at most")
sound(v, "a 16MB volume")

# (2026-12-26) temporary files: memory backed by the filesystem, no swap
img = bytearray()
v = hyfs.format_volume(img, 20000, b"Mem", 0, vid=9)
v.put("/keep", b"x" * 3000)
free0 = v.z_free
t1 = v.make_temp()
t2 = v.make_temp()
ok(v.temps() == [t2, t1], "the chain: newest first")
ok(v.entries(v.root) and all(e[1] not in (t1, t2) for e in v.entries(v.root)),
   "temporary files are in no folder")
v.grow(t1, 0, 64)
v.grow(t1, 0, 64)
r = v.runs(t1, 0)
ok(len(r) == 1 and r[0][1] == 128 and r[0][2], "grown twice: one unwritten run of 128")
ok(v.read_record(t1, 0) == bytes(128 * 256), "unwritten reads as zeros")
v.grow(t1, 3, 10)
v.grow(t2, 0, 32)
v.grow(t1, 3, 5)                       # t2's run is in the way: a second extent
ok(sum(x[1] for x in v.runs(t1, 3)) == 15, "record 3: 15 sectors")
sound(v, "temporary files grown")
for k in range(60):                    # many extents: extent blocks
    v.grow(t2, 1, 1)
    v.grow(t1, 1, 1)
ok(len(v.runs(t1, 1)) > 2 and sum(x[1] for x in v.runs(t1, 1)) == 60, "extent blocks")
sound(v, "temporary files with extent blocks")
v.delete_temp(t1)
ok(v.temps() == [t2], "deleted: out of the chain")
sound(v, "a temporary file deleted")
v.clear_temps()
ok(v.temps() == [] and v.z_free == free0, "emptied: every cluster back")
sound(v, "the temporary files emptied")
ok(v.get("/keep") == b"x" * 3000, "the other files untouched")

# (2026-12-26) the bootstrap area: 64K in one run, the file system's own
img = bytearray()
v = hyfs.format_volume(img, 8192, b"Boot", 0, vid=11)
ba = v.boot_area()
ok(ba is not None and ba[1] == 256, "a 2MB volume has a 64K bootstrap area")
sound(v, "the bootstrap area")
ok(all(e[1] != ba[0] for e in v.entries(v.root)), "it is in no folder")
v.put("/a", b"y" * 70000)
sound(v, "a file beside the bootstrap area")
r = v.read_record(v.entries(v.root)[0][1], 0) if v.entries(v.root) else b""
ok(v.add_boot() == ba, "reserving again keeps the same area")
# (2026-12-27) on every volume; the smallest is 512K
img2 = bytearray()
v2 = hyfs.format_volume(img2, 2048, b"Small", 0, vid=12)
ok(v2.boot_area() and v2.boot_area()[1] == 256, "the smallest volume (512K) has one")
sound(v2, "the smallest volume")
try:
    hyfs.format_volume(bytearray(), 2047, b"Less")
    ok(False, "under 512K refused")
except hyfs.HyFSError:
    ok(True, "")
v2._mark(struct.unpack(">I", v2.h[0x28:0x2C])[0], 256, False)
v2.h[0x28:0x2F] = bytes(7)              # an older volume, without
v2.write_header()
ok(any("bootstrap" in x for x in v2.check()), "one without is a fault")
v2.add_boot()
ok(v2.boot_area() and v2.boot_area()[1] == 256, "added later")
sound(v2, "a bootstrap area added later")

# (2026-12-29) the Kernal's banks: behind the volume, out of its reach
def pat(k):
    return bytes((k * 7 + i + (i >> 8)) & 255 for i in range(8192))


for off in (0, 7):
    img = bytearray()
    v = hyfs.format_partition(img, 4609, 16, off, name=b"Banks", vid=13)
    ok(v.sectors == 4096 and v.bank_area() == (4096, 512), "512 sectors right behind the volume")
    ok(len(img) == (off + 4609) * 256 and hyfs.banks_on(img, 4609, off) == 16, "and a marker at the very end")
    for k in range(16):
        v.bank(k, pat(k))
    sound(v, "a volume with banks")
    files = 0
    try:                                # the volume filled to its last cluster
        while True:
            v.put("/f%d" % files, bytes([0xEE]) * 60000)
            files += 1
    except hyfs.HyFSError:
        pass
    ok(files > 5, "files were written")
    v = hyfs.Volume(img, off)
    ok(all(v.bank(k) == pat(k) for k in range(16)), "a full volume leaves the banks alone")
    for i in range(files):
        v.remove("/f%d" % i)
    v.repair()
    ok(all(v.bank(k) == pat(k) for k in range(16)), "so do deleting and repair")
    sound(v, "after that")
    # formatting again: the banks stay, with what is in them
    img[off * 256:(off + 40) * 256] = bytes(40 * 256)      # (another system's format: the header gone)
    v = hyfs.format_partition(img, 4609, None, off, vid=14)
    ok(v.bank_area() == (4096, 512) and all(v.bank(k) == pat(k) for k in range(16)), "a format keeps the banks")
    sound(v, "a volume formatted again")
    for nb in (24, 5, 1, 255 if off == 0 else 40):          # another size: what fits is kept
        size = 4609 if nb < 80 else 12000
        im = bytearray(img) if size == 4609 else bytearray()
        w = hyfs.format_partition(im, size, nb, off if size == 4609 else 0, vid=15)
        ok(w.sectors == size - nb * 32 - 1 and hyfs.banks_on(im, size, off if size == 4609 else 0) == nb, "%d banks" % nb)
        if size == 4609:
            ok(all(w.bank(k) == pat(k) for k in range(min(nb, 16))), "%d banks: the first ones as they were" % nb)
        sound(w, "%d banks" % nb)
    w = hyfs.format_partition(img, 4609, 0, off, vid=16)
    ok(w.sectors == 4609 and w.bank_area() is None and not hyfs.banks_on(img, 4609, off), "turned off: the room is the volume's")
    sound(w, "a volume with the banks turned off")
    w = hyfs.format_partition(img, 4609, None, off, vid=17)
    ok(w.sectors == 4609, "and they stay off")
for bad in (-1, 16):
    try:
        hyfs.format_partition(bytearray(), 4609, 16, vid=1).bank(bad)
        ok(False, "bank %d refused" % bad)
    except hyfs.HyFSError:
        ok(True, "")

# (2026-12-29) the repair
def tree(v):
    """{path: (contents by record) or None for a folder}"""
    out = {}

    def go(a, path):
        for name, da, kind, *_ in v.entries(a):
            p = path + "/" + name.decode()
            out[p] = None if kind == hyfs.K_FOLDER else {r: v.read_record(da, r) for r in v.records(da)}
            if kind == hyfs.K_FOLDER:
                go(da, p)
    go(v.root, "")
    return out


def fresh(rnd, shift=0):
    v = hyfs.format_volume(bytearray(), 8192, b"Repair", shift, vid=7)
    for p in ("/A", "/A/B", "/A/B/C", "/.Trash", "/D"):
        v.makedirs(p)
    for k in range(40):
        p = rnd.choice(("", "/A", "/A/B", "/A/B/C", "/.Trash", "/D"))
        v.put("%s/f%02d" % (p, k), bytes(rnd.randrange(256) for _ in range(rnd.choice((0, 5, 300, 3000)))))
    return v


def set_entry(v, fa, i, da, kind):
    e = v.entries(fa)
    e[i] = (e[i][0], da, kind) + tuple(e[i][3:])
    v.repair_entries(fa, e)


rnd = random.Random(1229)
v = fresh(rnd)
was = tree(v)
ok(v.repair() == ([], []) and tree(v) == was, "a sound volume: nothing to do")
# Thistle's find: 0.8.58's Trash, its second entry the Trash itself, size 0
tr = v.walk("/.Trash")
gone = v.entries(tr)[1]
body = v.read_record(gone[1])
set_entry(v, tr, 1, tr, hyfs.K_FOLDER)
ok(any("is the same as" in x for x in v.check()), "a folder in itself is reported, not run round")
done, left = v.repair()
ok(not left, "nothing left: %s" % left)
sound(v, "the spoilt Trash repaired")
ok(v.get("/Lost Files/Found 1") == body, "the file that stood there is found")
now = tree(v)
ok(all(now[p] == was[p] for p in was if p != "/.Trash/" + gone[0].decode()), "every other file as it was")
# damage of every kind, several at once
for trial in range(300):
    v = fresh(rnd, trial % 7 == 6)
    was = tree(v)
    hurt = set()
    lost = []
    for _ in range(rnd.randrange(1, 6)):
        paths = [p for p in was if p not in hurt]
        files = [p for p in paths if was[p] is not None]
        what = rnd.randrange(9)
        if what == 0:                   # map bits
            for _ in range(20):
                g = rnd.randrange(v.z_groups)
                s = v.rd(v.z_map + g)
                s[rnd.randrange(min(256, (v.z_clusters - g * 2048) // 8))] ^= 1 << rnd.randrange(8)
                # (a file's own cluster marked free loses nothing by itself)
                v.wr(v.z_map + g, s)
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
            if what == 4:               # an entry naming nothing
                v.wr(v.c_lsn(e[i][1]), bytearray(256))
                hurt.add(p)
            elif what == 5:             # its folder address
                d = v.rd_desc(e[i][1])
                d[0x20:0x24] = bytes(4)
                v.wr_desc(e[i][1], d)
            elif what == 6:             # a count
                d = v.rd_desc(fa)
                d[0x38:0x3C] = b"\0\0\1\0"
                v.wr_desc(fa, d)
            elif what == 7:             # its entry made the folder's own
                set_entry(v, fa, i, fa, hyfs.K_FOLDER)
                hurt.add(p)
                lost.append(was[p])
            elif what == 8:             # its entry gone
                v.repair_entries(fa, e[:i] + e[i + 1:])
                hurt.add(p)
                lost.append(was[p])
    bits = {c for c in range(v.z_clusters) if v.used(c)}
    done, left = v.repair()
    p2 = v.check()
    ok(not p2, "trial %d sound after: %s" % (trial, p2[:3]))
    now = tree(v)
    ok(all(now.get(p, 0) == was[p] for p in was if p not in hurt), "trial %d: files not hurt are as they were" % trial)
    found = [now[p] for p in now if p.startswith("/Lost Files/")]
    # (a lost file whose own cluster a map fault marked free can't be told from a freed one)
    if len(found) < len(lost):
        ok(any("map" in x for x in done), "trial %d: a lost file not found without a map fault" % trial)
    ok(v.repair() == ([], []), "trial %d: a second time nothing to do" % trial)
print("test_hyfs: %d checks. All passed." % n)
