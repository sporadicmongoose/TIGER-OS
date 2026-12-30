#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_cmds.py - TigerSHELL's Unix commands in XRoar: a script on a hard
drive (HyFS, RBF) runs each, what it writes in a file; the files are then read
from the drive and must be what tools/test_cmds.py's shell gives for the same.
Files written over and added to as well. Half a minute each. From TIGER/.
  tools/check_cmds.py [stock] [mooh] [coco3] [hyfs] [rbf] [--shots DIR]"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path[:0] = ["tools", "sdk/tools"]
import hyfs                                             # noqa: E402
import rbf                                              # noqa: E402
import test_cmds as tc                                  # noqa: E402
import tigerdisk                                        # noqa: E402

B = "build/coco2/"
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}
S = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
Q = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
ONE = b"".join(b"line %d of the first\r" % i for i in range(1, 60))
TWO = ONE.replace(b"line 7 of", b"line seven of").replace(b"line 20 of the first\r", b"") \
    .replace(b"line 41 ", b"put in\rand this\rline 41 ")
TREE = tc.Folder(one=ONE, two=TWO, names=b"tiger:1:cat\rlion:2:cat\rlion:2:cat\rno colon\rwolf:3:dog\r",
                 bytes=bytes(range(256)) + bytes(100),
                 Sub=tc.Folder({"a.txt": b"a\r", "Deep": tc.Folder({"b.TXT": bytes(3000), "c": b""}), "z": b"z" * 700}))
# what is run: the words (a "|" between two commands)
RUN = [("cut", "-f", "1,3", "-d", ":", "names"), ("cut", "-c", "1-3,8-", "names"),
       ("cat", "names", "|", "tr", "a-z", "A-Z"), ("cat", "names", "|", "tr", "-d", "aeiou"),
       ("uniq", "-c", "names"), ("cat", "names", "|", "cut", "-f", "3", "-d", ":", "-s", "|", "uniq"),
       ("cal", "2", "2028"), ("od", "-x", "names"), ("od", "bytes"), ("od", "-c", "names"),
       ("cmp", "one", "two"), ("cmp", "one", "one"), ("cmp", "-l", "names", "Sub/a.txt"),
       ("diff", "one", "two"), ("diff", "Sub/a.txt", "names"), ("diff", "one", "one"),
       ("find",), ("find", "Sub", "-name", '"*.txt"'), ("find", ".", "-type", "d"),
       ("du", "-s", "Sub/Deep"), ("du",), ("man", "cmp"), ("man",)]


subprocess.run(["make", "-s"] + [B + n for n in ("system.dsk", "applications.dsk", "tigerhdlaunch720.dsk")],
               check=True, stdout=subprocess.DEVNULL)     # (never old ones)


# after them: /o/a written twice, /o/b added to
MORE = b"cat one > /o/a\rcat names > /o/a\rcat names > /o/b\rcat Sub/a.txt >> /o/b\r"


def told():
    """what each should write"""
    for r in RUN:
        t, i = b"", 0
        for c in " ".join(r).split(" | "):
            w = [x.strip('"') for x in c.split()]
            if w[0] == "cat":
                t = TREE[w[1]]
                continue
            tree = TREE
            if w[0] == "man":
                tree = tc.Folder({"Applications": tc.Folder(Commands=tc.Folder(
                    manual=open(B + "cmds/manual", "rb").read()))})
            t = tc.Shell(tree).run(w[0], *w[1:], stdin=t)
            i += 1
        yield t


def one(m, fs):
    t = tempfile.mkdtemp(prefix="cmds")
    dsk, hd, bad = t + "/d.dsk", t + "/h.vhd", []
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8"] + ["--hyfs"] * (fs == "hyfs") +
                   ["--system", B + "system.dsk", "--apps", B + "applications.dsk", "--drives", "1,0,0,0", hd],
                   check=True, **Q)
    run = [(i, r) for i, r in enumerate(RUN) if fs == "hyfs" or not (r[0] in ("find", "du") or "Sub/a.txt" in r)]
    script = b"cd /w\r" * (fs == "hyfs") + b"mkdir /o\r" + \
        b"".join(b"%s > /o/%d\r" % (" ".join(r).encode(), i) for i, r in run) + \
        (MORE if fs == "hyfs" else MORE.replace(b"Sub/a.txt", b"names")) + b"cd /\recho done > /o/done\r"
    if fs == "hyfs":
        v = hyfs.Volume(bytearray(open(hd, "rb").read()))

        def put(at, f):
            v.mkdir(at)
            for n, d in f.items():
                put(at + "/" + n, d) if isinstance(d, tc.Folder) else v.put(at + "/" + n, d)
        put("/w", TREE)
        v.put("/Autostart", b"TigerSHELL\r")
        v.put("/all", script)
        open(hd, "wb").write(v.img)
    else:
        v = tigerdisk.Volume(hd)
        for n, d in dict(TREE, Autostart=b"TigerSHELL\r", all=script).items():
            if not isinstance(d, tc.Folder):
                v.write(v.root, n, d)
        v.save()
    shutil.copy(B + "tigerhdlaunch720.dsk", dsk)
    end = 900 if m == "stock" and fs == "hyfs" else 520
    open(t + "/s", "w").write("\n".join(
        ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)] +
        ["at 240 shot %s/p0" % t, "at 241 type sh all", "at 245 key enter", "at %d shot %s/p" % (end - 1, t), "end %d" % end, ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", dsk, t + "/s", "--keep"] + M[m],
                   env=dict(os.environ, IDEHD=hd), check=True, **Q)
    if S:
        for n in os.listdir(t):
            if re.match(r"p0?1$", n):
                shutil.copy(t + "/" + n, os.path.join(S, "cmds-%s-%s-%s.png" % (m, fs, n)))
    if fs == "hyfs":
        v = hyfs.Volume(bytearray(open(hd, "rb").read()))
        bad += v.check()[:4]
        get = v.get
    else:
        d = rbf.Disk(hd)
        get = lambda p: d.read(d.lookup(p))[0]           # noqa: E731
    want = dict(enumerate(told()))
    names = TREE["names"]
    for i, r, w in [(i, r, want[i]) for i, r in run] + \
            [("a", ("written over",), names), ("b", ("added to",), names + (TREE["Sub"]["a.txt"] if fs == "hyfs" else names))]:
        try:
            g = bytes(get("/o/%s" % i))
        except (SystemExit, Exception) as e:             # noqa: B014
            if not w and str(e) == "no record 0":       # (an empty file, as it should be)
                continue
            bad.append("%s: %s" % (" ".join(r), e or type(e).__name__))
            continue
        if r[0] in ("find", "du"):          # (any order; the drive's own sizes of folders)
            g, w = [sorted(re.sub(rb"^\d+ +", b"", x) for x in y.split(b"\r")) for y in (g, w)]
        if g != w:
            bad.append("%s:\n   %r, not\n   %r" % (" ".join(r), g, w))
    try:
        get("/o/done")
    except (SystemExit, Exception):                      # noqa: B014
        bad.append("not at the script's end")
    if not bad:
        shutil.rmtree(t)
    print("check_cmds: %-6s %-5s %s" % (m, fs, "\n  ".join(bad) + "\n  (" + t + ")" if bad else "ok, %d lines" % len(run)), flush=True)
    return bool(bad)


ms = [a for a in sys.argv[1:] if a in M] or list(M)
fss = [a for a in sys.argv[1:] if a in ("hyfs", "rbf")] or ["hyfs", "rbf"]
sys.exit(any([one(m, f) for m in ms for f in fss]))
