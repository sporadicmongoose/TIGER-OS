#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_fdlib.py - files by handles (apps/fdlib.asm, include/tty.inc, file.inc)
in sim6809: the real Kernal, its loader, File Tools and a floppy. Random opens,
reads, writes, seeks, truncations, renames, folders, each answer compared with a
model here; at the end the disk itself, read by tools/rbf.py: every file's bytes,
and its map against the sectors the files have.
  test_fdlib.py [CALLS] [SEED]"""
import contextlib
import io
import os
import random
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(os.path.join(HERE, ".."))
import mkdsk                                                 # noqa: E402
import mkrbf                                                 # noqa: E402
import rbf                                                   # noqa: E402
import test_files as T                                       # noqa: E402

N = {}
for f in ("tty.inc", "file.inc"):
    for ln in open("include/" + f):
        m = re.match(r"(\w+)\s+equ\s+(\$?)(\w+)", ln)
        if m:
            N[m.group(1)] = int(m.group(3), 16 if m.group(2) else 10)
V = mkrbf.RBFImage(tracks=35, spt=18, name="HANDLES", reserve_tracks=(34,))
for nm, f in (("File Tools", "filetools.mod"), ("Handles", "fdlib.mod")):
    V.add_file(nm, mkdsk.make_geos_file(nm, gtype=4, gstruct=0, data=open(os.path.join(T.BUILD, f), "rb").read()))
bus = T.Bus(disk=V.finish())
m = bus.m
bus, cpu = T.call("OpenDisk", bus=bus)
m[0x2800:0x6000] = b"\xFF" * 0x3800               # (the pool as real memory may be)
bad, calls = [], int(sys.argv[1]) if len(sys.argv) > 1 else 150
R = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
CODE, P1, P2, REC, DATA = 0x0600, 0x0620, 0x0680, 0x0700, 0x0900     # (the screen: below the pool)
KEEP = bytes(range(32))


def tty(name, a=0, b=0, x=0, y=0):
    """one call -> (error or None, A, B, X, Y)"""
    m[CODE:CODE + 4] = bytes((0xBD, T.JT["TTYCall"] >> 8, T.JT["TTYCall"] & 255, N[name]))
    c = T.CPU(bus)
    bus.cpu = c
    c.halt_check = lambda: bus.fdc.halted(c.cycles)
    c.dp, c.cc, c.a, c.b, c.x, c.y, c.u, c.s = 0, 0, a, b, x, y, 0x1234, T.STACK_TOP - 2
    m[0:32] = KEEP
    c.pc = CODE
    for _ in range(60000000):
        if c.pc == CODE + 4:
            break
        if bus.fdc.busy or bus.fdc.intrq_at is not None:
            bus.fdc.tick(c.cycles)
        c.step()
    else:
        raise SystemExit(name + " did not return")
    e = c.x if c.cc & 1 else None
    if bytes(m[0:32]) != KEEP or c.u != 0x1234 or c.s != T.STACK_TOP - 2:
        bad.append("%s: r0-r15, U or S changed" % name)
    return e, c.a, c.b, c.x, c.y


def s(at, text):
    m[at:at + len(text) + 1] = text.encode() + b"\0"
    return at


def path(name, at=P1):
    return s(at, name)


def is_(what, got, want):
    if got != want:
        bad.append("%s: %r, not %r" % (what, got, want))


def op(name, flags):
    e, a, _, _, _ = tty("TTY_OPEN", b=sum(N[f] for f in flags.split()), x=path(name))
    return -e if e else a


def wr(h, data):
    m[DATA:DATA + len(data)] = data
    e, _, _, _, y = tty("TTY_WRITE", a=h, x=DATA, y=len(data))
    return -e if e else y


def rd(h, n):
    m[DATA:DATA + n + 1] = b"\xEE" * (n + 1)
    e, _, _, _, y = tty("TTY_READ", a=h, x=DATA, y=n)
    if e:
        return -e
    is_("read past what it said", bytes(m[DATA + y:DATA + n + 1]), b"\xEE" * (n + 1 - y))
    return bytes(m[DATA:DATA + y])


def seek(h, off, how):
    m[REC:REC + 4] = (off & 0xFFFFFFFF).to_bytes(4, "big")
    e = tty("FD_LSEEK", a=h, b=how, x=REC)[0]
    return -e if e else int.from_bytes(m[REC:REC + 4], "big")


def simple(name, *p):
    e = tty(name, x=path(p[0]), y=path(p[1], P2) if len(p) > 1 else 0)[0]
    return e


def names(p):
    e, h, _, _, _ = tty("FD_OPENDIR", x=path(p))
    if e:
        return -e
    out = []
    while True:
        e, _, _, _, y = tty("FD_READDIR", a=h, x=REC)
        if e or not y:
            break
        out.append((bytes(m[REC:REC + 30]).split(b"\0")[0].decode(), m[REC + 30]))
    is_("readdir", e, None)
    tty("TTY_CLOSE", a=h)
    return sorted(out)


# the plain cases, one by one
RW, NEW = "O_RDWR", "O_RDWR O_CREAT"
is_("open, not there", op("none", "O_RDONLY"), -N["ENOENT"])
h = op("one", NEW)
is_("the first handle", h, 3)
is_("write", wr(h, b"Hello, handles.\r"), 16)
is_("lseek", seek(h, 0, 0), 0)
is_("read", rd(h, 100), b"Hello, handles.\r")
is_("read at the end", rd(h, 100), b"")
is_("lseek from the end", seek(h, -9, 2), 7)
is_("dup", tty("FD_DUP", a=h)[1], 4)
is_("dup shares the place", rd(4, 7), b"handles")
is_("... both ways", rd(3, 9), b".\r")
is_("lseek before the start", seek(h, -1, 0), -N["EINVAL"])
is_("dup2", tty("TTY_DUP2", a=3, b=1)[0], None)
is_("close", [tty("TTY_CLOSE", a=i)[0] for i in (3, 4, 1, 1, 9, 77)], [None] * 3 + [N["EBADF"]] * 3)
is_("excl", op("one", NEW + " O_EXCL"), -N["EEXIST"])
is_("no flags", op("one", "O_CREAT"), -N["EINVAL"])
h = op("one", "O_RDONLY")
is_("write to a read-only handle", wr(h, b"x"), -N["EBADF"])
is_("unlink while open", simple("FD_UNLINK", "one"), N["EBUSY"])
is_("getattr of a file", tty("TTY_GETATTR", a=h, x=REC)[0], N["ENOTTY"])
m[REC] = N["ST_BYTES"]
is_("fstat", (tty("FD_FSTAT", a=h, y=REC)[0], bytes(m[REC + 1:REC + 7])), (None, bytes((0x81, 0xA4, 0, 0, 0, 16))))
tty("TTY_CLOSE", a=h)
h = op("one", RW + " O_TRUNC")
is_("truncated", rd(h, 9), b"")
tty("TTY_CLOSE", a=h)
is_("mkdir", [simple("FD_MKDIR", p) for p in ("Folder", "Folder", "Folder/In", "no/In")], [None, N["EEXIST"], None, N["ENOENT"]])
is_("through a file", simple("FD_MKDIR", "one/x"), N["ENOTDIR"])
is_("open a folder", op("Folder", "O_RDONLY"), -N["EISDIR"])
is_("rmdir, not empty", simple("FD_RMDIR", "Folder"), N["ENOTEMPTY"])
is_("rmdir a file", simple("FD_RMDIR", "one"), N["ENOTDIR"])
is_("unlink a folder", simple("FD_UNLINK", "Folder"), N["EISDIR"])
is_("chdir", simple("FD_CHDIR", "Folder/./In/../In"), None)
e, _, _, _, _ = tty("FD_GETCWD", x=REC, y=40)
is_("getcwd", (e, bytes(m[REC:REC + 40]).split(b"\0")[0]), (None, b"/Folder/In"))
is_("getcwd, too small", tty("FD_GETCWD", x=REC, y=10)[0], N["EINVAL"])
h = op("deep", NEW)
wr(h, b"down here")
tty("TTY_CLOSE", a=h)
is_("chdir ..", simple("FD_CHDIR", "../.."), None)
h = op("/Folder/In/deep", "O_RDONLY")
is_("a path", rd(h, 20), b"down here")
tty("TTY_CLOSE", a=h)
is_("rename into another folder", simple("FD_RENAME", "Folder/In/deep", "Folder/up"), None)
is_("readdir", names("Folder"), [(".", 0x40), ("..", 0x40), ("In", 0x40), ("up", 0x80)])
is_("rmdir", simple("FD_RMDIR", "Folder/In"), None)
is_("unlink", simple("FD_UNLINK", "Folder/up"), None)
is_("rmdir, now empty", simple("FD_RMDIR", "Folder"), None)
is_("null", (op("/dev/null", RW), wr(3, b"abc"), rd(3, 5), tty("TTY_CLOSE", a=3)[0]), (3, 3, b"", None))
hs = [op("one", "O_RDONLY") for _ in range(14)]
is_("all handles", hs, list(range(3, 16)) + [-N["EMFILE"]])
for i in range(3, 16):
    tty("TTY_CLOSE", a=i)
m[REC:REC + 3] = bytes((9, 1, 0))
is_("not built", tty("TTY_OPENPTY")[0], 255)


# pipes (2026-12-29)
def pipe():
    e, a, b, _, _ = tty("FD_PIPE")
    return -e if e else (a, b)


def poll(*hs):
    for i, h in enumerate(hs):
        m[REC + 40 + i * 3:REC + 43 + i * 3] = bytes((h, N["POLLIN"] | N["POLLOUT"], 0))
    e, _, _, _, y = tty("TTY_POLL", x=REC + 40, y=len(hs))
    return e, y, [m[REC + 42 + i * 3] for i in range(len(hs))]


def fionread(h):
    e = tty("TTY_IOCTL", a=h, b=N["FIONREAD"], x=REC)[0]
    return -e if e else int.from_bytes(m[REC:REC + 2], "big")


is_("pipe", pipe(), (3, 4))
is_("empty, a writer there", rd(3, 5), -N["EAGAIN"])
is_("wrong ends", (wr(3, b"x"), rd(4, 1)), (-N["EBADF"], -N["EBADF"]))
is_("no seeking", seek(3, 0, 0), -N["ESPIPE"])
is_("no fsync", tty("FD_FSYNC", a=4)[0], N["EINVAL"])
is_("poll, empty", poll(3, 4), (None, 1, [0, N["POLLOUT"]]))
is_("into the pipe", wr(4, b"through"), 7)
is_("FIONREAD", (fionread(3), fionread(4)), (7, 7))
m[REC] = N["ST_BYTES"]
is_("fstat a pipe", (tty("FD_FSTAT", a=3, y=REC)[0], bytes(m[REC + 1:REC + 7])), (None, bytes((0x11, 0x80, 0, 0, 0, 7))))
is_("out of it", rd(3, 3), b"thr")
is_("... the rest", rd(3, 99), b"ough")
is_("full: what fits", wr(4, bytes(range(200)) * 2), 256)
is_("full", wr(4, b"x"), -N["EAGAIN"])
is_("poll, full", poll(3, 4), (None, 1, [N["POLLIN"], 0]))
is_("all of it", rd(3, 300), (bytes(range(200)) * 2)[:256])
wr(4, b"last")
tty("TTY_CLOSE", a=4)
is_("poll, writer gone", poll(3), (None, 1, [N["POLLIN"] | N["POLLHUP"]]))
is_("what was left", rd(3, 9), b"last")
is_("then the end", rd(3, 9), b"")
tty("TTY_CLOSE", a=3)
pipe()
tty("TTY_CLOSE", a=3)
is_("reader gone", wr(4, b"x"), -N["EPIPE"])
is_("poll, reader gone", poll(4), (None, 1, [N["POLLOUT"] | N["POLLERR"]]))
tty("TTY_CLOSE", a=4)
is_("two pipes, no third", (pipe(), pipe(), pipe()), ((3, 4), (5, 6), -N["EMFILE"]))
tty("TTY_DUP2", a=4, b=1)
tty("TTY_CLOSE", a=4)
is_("a pipe as standard output", (wr(1, b"ls"), rd(3, 9)), (2, b"ls"))
for i in (1, 3, 5, 6):
    tty("TTY_CLOSE", a=i)
hs = [op("one", "O_RDONLY") for _ in range(12)]
is_("one handle left: no pipe", pipe(), -N["EMFILE"])
is_("... and none lost", op("one", "O_RDONLY"), 15)
for i in range(3, 16):
    tty("TTY_CLOSE", a=i)

# a pipe at random against a queue
P = random.Random(7)
pr, pw = pipe()
q = bytearray()
for i in range(400):
    n = P.choice((0, 1, 2, P.randrange(1, 90), P.randrange(200, 400)))
    if P.random() < .5:
        data = bytes(P.randrange(256) for _ in range(n))
        got = wr(pw, data)
        if n and len(q) == 256:
            is_("random write %d" % i, got, -N["EAGAIN"])
        else:
            is_("random write %d" % i, got, min(n, 256 - len(q)))
            q += data[:256 - len(q)]
    else:
        got = rd(pr, n)
        if n and not q:
            is_("random read %d" % i, got, -N["EAGAIN"])
        else:
            is_("random read %d" % i, got, bytes(q[:n]))
            del q[:n]
tty("TTY_CLOSE", a=pr)
tty("TTY_CLOSE", a=pw)

# at random
files = {"one": bytearray()}
hd = {}                                             # handle: [name, place, flags]
NAMES = ["one", "two", "a longer name of a file", "d", "e"]
for i in range(calls):
    k = R.choice("oocrrrrwwwwwwstund" if hd else "ooooun")
    nm = R.choice(NAMES)
    what = "%d %s" % (i, k)
    if k == "o" and len(hd) < 6:
        fl = R.choice((RW, "O_RDONLY", NEW, NEW, NEW + " O_TRUNC", "O_WRONLY O_CREAT O_APPEND"))
        h = op(nm, fl)
        if nm not in files and "CREAT" not in fl:
            is_(what, h, -N["ENOENT"])
            continue
        is_(what, h, next(x for x in range(3, 16) if x not in hd))
        if h < 0:
            break
        files.setdefault(nm, bytearray())
        if "TRUNC" in fl:
            del files[nm][:]
        hd[h] = [nm, 0, fl]
    elif k in "cd" and hd:
        h = R.choice(list(hd))
        if k == "c":
            is_(what, tty("TTY_CLOSE", a=h)[0], None)
            del hd[h]
        else:
            is_(what, tty("FD_FSYNC", a=h)[0], None)
    elif k in "rwst" and hd:
        h = R.choice(list(hd))
        nm, at, fl = hd[h]
        f = files[nm]
        n = R.choice((R.randrange(20), R.randrange(700), 256, 512, R.randrange(1500)))
        if k == "r":
            want = -N["EBADF"] if "WRONLY" in fl else bytes(f[at:at + n])
            is_(what + " %s %d at %d of %d" % (nm, n, at, len(f)), rd(h, n), want)
            if "WRONLY" not in fl:
                hd[h][1] += len(want)
        elif k == "w":
            d = bytes(R.randrange(256) for _ in range(n))
            if "RDONLY" in fl:
                is_(what, wr(h, d), -N["EBADF"])
                continue
            if at > 20000 or len(f) > 16000:
                continue
            is_(what + " %s %d at %d of %d" % (nm, n, at, len(f)), wr(h, d), n)
            if not n:
                continue
            if "APPEND" in fl:
                at = len(f)
            f.extend(bytes(max(0, at - len(f))))
            f[at:at + n] = d
            hd[h][1] = at + n
        elif k == "s":
            how, off = R.choice(((0, R.randrange(9000)), (1, R.randrange(-300, 300)), (2, R.randrange(-600, 1500))))
            to = off + (0, at, len(f))[how]
            is_(what, seek(h, off, how), to if to >= 0 else -N["EINVAL"])
            hd[h][1] = to if to >= 0 else at
        elif "RDONLY" not in fl:
            n = R.randrange(4000)
            m[REC:REC + 4] = n.to_bytes(4, "big")
            is_(what + " %s to %d of %d" % (nm, n, len(f)), tty("FD_FTRUNCATE", a=h, x=REC)[0], None)
            f.extend(bytes(max(0, n - len(f))))
            del f[n:]
    elif k == "u":
        busy = any(v[0] == nm for v in hd.values())
        is_(what, simple("FD_UNLINK", nm), N["ENOENT"] if nm not in files else N["EBUSY"] if busy else None)
        if not busy:
            files.pop(nm, None)
    elif k == "n":
        to = R.choice(NAMES)
        if any(v[0] in (nm, to) for v in hd.values()):
            continue
        is_(what, simple("FD_RENAME", nm, to), None if nm in files else N["ENOENT"])
        if nm in files:
            files[to] = files.pop(nm)
    if len(bad) > 4:
        break
tty("TTY_READ")                                     # (N has no name for the Kernal's own)
N["END"] = 102
tty("END")
is_("the end closes all", op("one" if "one" in files else "two", "O_RDONLY O_CREAT"), 3)
tty("END")
# the disk
t = tempfile.NamedTemporaryFile(suffix=".dsk")
t.write(bus.disk)
t.flush()
D = rbf.Disk(t.name)
root = rbf.u24(D.s0, 8)
got = {n: D.read(l)[0] for n, l in D.dir(root)}
for n in set(files) | set(got):
    if n in ("File Tools", "Handles", "two", "one") and n not in files:
        continue
    if got.get(n) != bytes(files.get(n, b"-")):
        bad.append("on the disk, %s: %s bytes, not %s" % (n, len(got.get(n, b"")), len(files.get(n, b""))))
used = {0, root}
for i in range((rbf.u16(D.s0, 4) + 255) // 256):
    used.add(1 + i)


def own(l):
    f = D.fd(l)
    mine = [l] + [x for a, c in f["segs"] for x in range(a, a + c)]
    if used & set(mine) - {root}:
        bad.append("sectors of two files: %s" % sorted(used & set(mine))[:5])
    used.update(mine)
    if f["att"] & 0x80:
        for _, x in D.dir(l):
            own(x)
    elif len(mine) - 1 != (f["size"] + 255) // 256:
        bad.append("a file of %d bytes has %d sectors" % (f["size"], len(mine) - 1))


own(root)
tot = rbf.u24(D.s0, 0)
mp = {i for i in range(tot) if D.sector(1 + (i >> 11))[(i >> 3) & 255] >> (7 - (i & 7)) & 1}
extra = {x for x in mp - used if x < 33 * 18}
if used - mp:
    bad.append("in use, but free in the map: %s" % sorted(used - mp)[:8])
if extra:
    bad.append("lost sectors: %s" % sorted(extra)[:8])
print("test_fdlib: %d calls, %d bytes, %d failed" % (calls, os.path.getsize(T.BUILD + "/fdlib.mod"), len(bad)))
for e in bad[:12]:
    print("  " + e[:300])
sys.exit(bool(bad))
