#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_install.py - the install disk (build/coco2/install360.dsk) in XRoar:
a blank IDE drive, or the TIGER partition of a partitioned one, installed on;
every file compared with the disk's, the allocation map with what is used,
the sectors outside the partition with what they were; then the drive starts
by itself, from a floppy with nothing on it but the drive's own boot track (as
a boot manager loads it), and the deskTop runs. From TIGER/. About 2 minutes.

  tools/check_install.py [ide] [part] [--machine coco3] [--shots DIR]
"""
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import rbf                                              # noqa: E402

B = "build/coco2/"
DISK = B + "install360.dsk"
BT = 612


def run(disk, steps, hd, mach):
    f = os.path.join(T, "s")
    open(f, "w").write("\n".join(steps) + "\n")
    subprocess.run([sys.executable, "tools/xrdev.py", disk, f, "--machine", mach, "--keep"],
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
    if kind == "part":
        subprocess.run([sys.executable, "tools/mkpart.py", hd, "--part", "rsdos:640:OLD", "--part",
                        "tiger:5000:WORK", "--part", "swap:512"], check=True, stdout=subprocess.DEVNULL)
        base, size = 2561, 20000
    else:
        open(hd, "wb").write(b"\xE5" * (size * 256))
    was = open(hd, "rb").read()
    shot = os.path.join(SH, kind)
    run(DISK, ["at 60 key enter", "at 90 key enter", "at 115 key r", "at 151 key y", "at 160 key y",
               "at 172 key enter", "at 900 shot %s-installed" % shot, "end 902"], hd, mach)
    now, bad = open(hd, "rb").read(), []
    if now[:base * 256] != was[:base * 256] or now[(base + size) * 256:] != was[(base + size) * 256:]:
        bad.append("sectors outside the volume changed")
    vol = os.path.join(T, "vol")
    open(vol, "wb").write(now[base * 256:(base + size) * 256])
    d = open(vol, "rb").read()
    if int.from_bytes(d[0:3], "big") != size & ~7:
        return ["no volume, or the wrong size"]
    a, b = files(DISK), files(vol)
    for k, v in a.items():
        if k in (".swap", "Autostart", "System/TIGER Prefs") or k.endswith(("Boot Tracks", "Install TIGER")):
            continue
        if b.get(k) != v:
            bad.append(("differs: " if k in b else "missing: ") + k)
    if mapcheck(d) != (0, 0):
        bad.append("the map: %d used twice, %d wrong" % mapcheck(d))
    fl = bytearray(b"\xFF" * (35 * 18 * 256))
    fl[BT * 256:(BT + 18) * 256] = d[BT * 256:(BT + 18) * 256]
    fd = os.path.join(T, "track.dsk")
    open(fd, "wb").write(fl)
    ram = os.path.join(T, "ram")
    run(fd, ["at %d key enter" % t for t in (60, 90, 130)] + ["at 160 key r", "at 200 shot %s-started" % shot,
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
subprocess.run(["make", "-s", DISK], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
rc = 0
for k in [x for x in a if x in ("ide", "part")] or ["ide", "part"]:
    e = check(k, M)
    rc |= bool(e)
    print("check_install: %s, %s: %s" % (k, M, "; ".join(e) or "ok"))
sys.exit(rc)
