#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_rbflaunch.py - a stock 64K started by the launch floppy with its
system on an RBF hard drive, in XRoar (apps/drivers.asm, dr_up). From TIGER/.
  room   the free pool beside the deskTop in no more than two pieces, the drive's
         driver out of it, and the menu bar's clock drawn
  files  one dropped on a folder, one on the Trash, both read back; a new
         folder in 15 seconds; the drive's map right
  swap   Free Test (apps/lftest.asm) with the drive's swap file
  tools/check_rbflaunch.py [room] [files] [swap] [--shots DIR]"""
import os
import subprocess
import sys
import tempfile

sys.path[:0] = ["tools", "sdk/tools"]
import rbf                                              # noqa: E402
import tigerdisk                                        # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
subprocess.run(["make", "-s"] + [B + n for n in ("system.dsk", "tigerhdlaunch720.dsk", "lftest.dsk")], **Q)
CC, BB, USER, TRASH = (28, 83), (171, 51), (123, 51), (235, 167)
START = ["at 130 type AL"] + ["at %d key enter" % n for n in (134, 165, 190)]


def drag(t, a, b):
    out = ["at %.2f mdown" % (t + 0.4), "at %.2f mup" % (t + 4)]
    for k in range(115):
        f = min(1, max(0, (k * 0.04 - 1.2) / 1.8))
        out.append("at %.2f point %d %d" % (t + k * 0.04, a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    return out


def go(what, system, steps, end, change=None):
    t = tempfile.mkdtemp(prefix="rbfl")
    hd = os.path.join(t, "h.vhd")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--system", system, "--drives", "1,0,0,0", hd], **Q)
    if change:
        change(hd)
    s = sorted((x.replace("@", (SH or t) + "/" + what) for x in steps), key=lambda x: float(x.split()[1]))
    open(t + "/s", "w").write("\n".join(s + ["end %d" % end, ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", t + "/s", "--keep"],
                   env=dict(os.environ, IDEHD=hd), **Q)
    return (SH or t) + "/" + what, hd


def room():
    from PIL import Image
    f, _ = go("room", B + "system.dsk", START + ["at 260 shot @.png", "at 261 ram @.ram"], 262)
    m = subprocess.run([sys.executable, "tools/memmap.py", f + ".ram"], capture_output=True, text=True).stdout
    im = Image.open(f + "1.png").convert("L")
    w, h = im.size                      # (the bar's right third, above the desk)
    ink = sum(im.getpixel((x, y)) < 100 for x in range(w * 65 // 100, w * 88 // 100) for y in range(h * 11 // 100, h * 14 // 100))
    bad = []
    if "idedrv" in m or m.count("-- free --") > 2:
        bad.append("the pool:\n" + m)
    if ink < 50:
        bad.append("no clock in the menu bar")
    return bad


def files():
    two = {"BB": b"a small file\r" * 8, "CC": b"another\r" * 40}

    def change(hd):
        v = tigerdisk.Volume(hd)
        for n, data in two.items():
            v.write(v.root, n, data)
        v.save()
    _, hd = go("files", B + "system.dsk", START + ["at 225 key enter"] + drag(258, CC, USER) + drag(310, BB, TRASH) +
               ["at %d shot @%d.png" % (n, n) for n in (250, 305, 360, 400)] +
               ["at 365 ckey n", "at 385 type STUFF", "at 387 key enter"], 402, change)
    d = rbf.Disk(hd)

    def names(p):
        return dict(d.dir(d.lookup(p)))
    bad = ["%s is still in the top folder" % n for n in two if n in names("")]
    for n, p in (("CC", "User"), ("BB", ".Trash")):
        if n not in names(p):
            bad.append("no %s in %s" % (n, p))
        elif d.read(names(p)[n])[0] != two[n]:
            bad.append("%s is changed" % n)
    if "STUFF" not in names(""):         # (40 seconds and more until 0.8.80)
        bad.append("no new folder after 15 seconds")
    return bad + sound(d)


def sound(d):
    """every sector of a file or folder in use, and by one alone"""
    seen, bad, todo = {}, [], [("/", rbf.u24(d.s0, 8))]
    while todo:
        name, fd = todo.pop()
        f = d.fd(fd)
        for n in [fd] + [x for a, c in f["segs"] for x in range(a, a + c)]:
            c = n // rbf.u16(d.s0, 6)
            if not d.d[256 + c // 8] & 0x80 >> c % 8:
                bad.append("%s: sector %d is marked free" % (name, n))
            if n in seen and seen[n] != fd:
                bad.append("%s: sector %d has two owners" % (name, n))
            seen[n] = fd
        if f["att"] & 0x80:
            todo += [(name + n + "/", x) for n, x in d.dir(fd)]
    return bad[:5]


def swap():
    def change(hd):
        v = tigerdisk.Volume(hd)
        v.write(v.root, "Autostart", b"Free Test\r")
        v.save()
    at = range(300, 1501, 100)
    f, _ = go("swap", B + "lftest.dsk", START + ["at 1499 shot @.png"] + ["at %d ram @%d" % (n, n) for n in at],
              1502, change)
    r = None
    for n in at:                        # (as check_vmfree.py reads it)
        d = open(f + str(n), "rb").read() if os.path.exists(f + str(n)) else b""
        i = d.find(b"LFT!")
        if i >= 0:
            r = "result %d after %d rounds, error %d" % (d[i + 4], d[i + 5], d[i + 6] << 8 | d[i + 7])
            if d[i + 4]:
                return [] if d[i + 4] == 1 else [r]
    return ["no end: " + (r or "Free Test did not start")]


rc = 0
for n in [x for x in sys.argv[1:] if x in ("room", "files", "swap")] or ["room", "files", "swap"]:
    e = globals()[n]()
    rc |= bool(e)
    print("check_rbflaunch: %s: %s" % (n, "; ".join(e) or "ok"))
sys.exit(rc)
