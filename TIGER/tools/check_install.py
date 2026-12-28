#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_install.py - the install disks (build/coco2/install360*.dsk) in XRoar:
Install TIGER's window worked by its keys, disk 2 or 3 in the second drive;
every file compared with the disks', the allocation map with what is used,
the sectors outside the partition with what they were; then the drive is
started by TIGER's Thistle disk and the deskTop runs from it. From TIGER/.
Some minutes each.

  tools/check_install.py [ide] [part] [new] [again] [--machine coco3] [--shots DIR]

  ide    a blank drive, all of it          part   the TIGER partition of a table
  new    a blank drive, the table and the partition made with Partitions...
  again  as part, then TIGER put on it once more, the files kept (disk 3)
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import rbf                                              # noqa: E402

B = "build/coco2/"
DISK, DISK2, DISK3 = (B + "install360%s.dsk" % x for x in ("", "-2", "-3"))
BT = 612


def run(disk, steps, hd, mach, more=()):
    f = os.path.join(T, "s")
    open(f, "w").write("\n".join(steps) + "\n")
    subprocess.run([sys.executable, "tools/xrdev.py", disk, f, "--machine", mach, "--keep", "--"] + list(more),
                   env=dict(os.environ, IDEHD=hd), check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def files(path):
    d, r = rbf.Disk(path), {}
    raw = open(path, "rb").read()
    raw = raw[len(raw) % 256:]

    def walk(lsn, p):
        for n, f in d.dir(lsn):
            if d.fd(f)["att"] & 0x80:
                walk(f, p + n + "/")
            else:
                r[p + n] = d.read(f)[0]
    walk(int.from_bytes(raw[8:11], "big"), "")
    return r


def mapcheck(d):
    def sec(x):
        return d[x * 256:x * 256 + 256]
    tot, mb = int.from_bytes(d[0:3], "big"), int.from_bytes(d[4:6], "big")
    used, twice = set(range(1 + (mb + 255) // 256)), 0
    used |= set(range(BT, BT + 18)) | set(range(2 * BT, 2 * BT + 18))
    todo = [int.from_bytes(d[8:11], "big")]
    while todo:
        fd = todo.pop()
        f, l, o = sec(fd), [fd], 16
        while o < 252 and f[o + 3] << 8 | f[o + 4]:
            s = int.from_bytes(f[o:o + 3], "big")
            l += range(s, s + (f[o + 3] << 8 | f[o + 4]))
            o += 5
        twice += len(used & set(l))
        used |= set(l)
        if f[0] & 0x80:
            for s in l[1:]:
                for k in range(0, 256, 32):
                    e = sec(s)[k:k + 32]
                    if e[0] and e[0] & 0x7F != 0x2E or e[0] == 0x2E and e[1] & 0x7F != 0x2E and e[1]:
                        todo.append(int.from_bytes(e[29:32], "big"))
    m = {i for i in range(tot) if d[256 + (i >> 3)] & 0x80 >> (i & 7)}
    return twice, len(m ^ used)


def check(kind, mach):
    hd, base, size = os.path.join(T, "hd.vhd"), 0, 32768
    if kind in ("part", "again"):
        subprocess.run([sys.executable, "tools/mkpart.py", hd, "--part", "rsdos:640:OLD", "--part",
                        "tiger:5000:WORK", "--part", "swap:512"], check=True, stdout=subprocess.DEVNULL)
        base, size = 2561, 20000
    else:
        open(hd, "wb").write(b"\xE5" * (size * 256))
    was = open(hd, "rb").read()
    shot = os.path.join(SH, kind)
    start = ["at 64 key enter", "at 86 key enter", "at 116 key enter"]
    if kind == "new":
        start += ["at 136 key p", "at 166 key n", "at 186 key n", "at 200 key enter", "at 216 key enter",
                  "at 225 key a", "at 235 key enter", "at 272 key break"]
        base, size = 64, size - 64
    go = 315 if kind == "new" else 128
    d1 = os.path.join(T, "d1.dsk")
    shutil.copy(DISK, d1)
    second = DISK2

    def install(t0, mid, end, disk2, skip, tag):
        run(d1, start + ["at %d key enter" % t0, "at %d shot %s-%sready" % (t0 + 8, shot, tag),
                         "at %d key enter" % (t0 + 10), "at %d shot %s-%sdisk" % (mid, shot, tag)]
            + (["at %d key break" % (mid + 2)] if skip else []) + ["at %d key enter" % (mid + 10), "at %d shot %s-%snext" % (end - 24, shot, tag)]
            + ([] if skip else ["at %d key break" % (end - 22)])
            + ["at %d shot %s-%sfinish" % (end - 12, shot, tag), "end %d" % end], hd, mach, ["-load-fd1", disk2])
    install(go, 1000, 1700, DISK2, False, "")
    if kind == "again":                 # a file of the user's: kept
        start = start[:3]
        install(go, 1700, 2400, DISK3, True, "again-")
        second = DISK3
    now, bad = open(hd, "rb").read(), []
    if kind == "new":
        if now[:4] != b"TPT1" or now[0x20] != 0x54 or int.from_bytes(now[0x22:0x25], "big") != 64:
            return ["no table, or not the partition asked for"]
        size = int.from_bytes(now[0x25:0x28], "big")
    elif now[:base * 256] != was[:base * 256] or now[(base + size) * 256:] != was[(base + size) * 256:]:
        bad.append("sectors outside the volume changed")
    vol = os.path.join(T, "vol")
    open(vol, "wb").write(now[base * 256:(base + size) * 256])
    d = open(vol, "rb").read()
    if int.from_bytes(d[0:3], "big") != size & ~7:
        return ["no volume, or the wrong size"]
    a, b = files(DISK), files(vol)
    for x in {DISK2, second}:
        for k, v in files(x).items():
            a.setdefault(k, v)
    for k, v in a.items():
        if k in (".swap", "Autostart", "System/TIGER Prefs") or k.endswith(("Boot Tracks", "Install TIGER")):
            continue
        if b.get(k) != v:
            bad.append(("differs: " if k in b else "missing: ") + k)
    if mapcheck(d) != (0, 0):
        bad.append("the map: %d used twice, %d wrong" % mapcheck(d))
    ram = os.path.join(T, "ram")
    fd = os.path.join(T, "thistle.dsk")
    shutil.copy(B + "thistle.dsk", fd)
    run(fd, ["at %d key enter" % t for t in (75, 91, 107)] + ["at 200 shot %s-started" % shot,
                                                             "at 201 ram " + ram, "end 202"], hd, mach)
    r = open(ram, "rb").read()
    r = r[0x70000:] if len(r) > 0x70000 else r
    s = dict(re.findall(r"(\w+)\s+equ\s+\$(\w+)", subprocess.run(
        [sys.executable, "tools/ksyms.py", B + "kernal360.lst", "app_h", "dt_h"], capture_output=True, text=True).stdout))
    h = [r[int(s[k], 16)] for k in ("app_h", "dt_h")]
    if h[0] != h[1] or h[0] == 0xFF or r[0x85BA] != 2:
        bad.append("started by itself: no deskTop from the hard drive (%s, system drive %d)" % (h, r[0x85BA]))
    return bad


a = sys.argv[1:]
M = a[a.index("--machine") + 1] if "--machine" in a else "coco2bus"
T = tempfile.mkdtemp()
SH = a[a.index("--shots") + 1] if "--shots" in a else T
subprocess.run(["make", "-s", DISK, DISK2, DISK3, B + "thistle.dsk"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
rc = 0
for k in [x for x in a if x in ("ide", "part", "new", "again")] or ["ide", "part", "new"]:
    e = check(k, M)
    rc |= bool(e)
    print("check_install: %s, %s: %s" % (k, M, "; ".join(e) or "ok"))
sys.exit(rc)
