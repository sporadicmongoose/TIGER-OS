#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_sdk.py - the SDK's package, used as a stranger would: unpacked away
from the source tree, its examples built with what is in it and nothing
else, put on a disk image, and the disk read back with tools/rbf.py (a
separate reader)."""
import glob
import os
import random
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mkdsk                                            # noqa: E402
import mkpub                                            # noqa: E402
import mkmod                                            # noqa: E402
import mkrbf                                            # noqa: E402
import rbf                                              # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
checks = 0


def check(ok, what):
    global checks
    checks += 1
    if not ok:
        sys.exit("FAILED: " + what)


def run(*a, cwd=None, fails=False):
    p = subprocess.run(a, cwd=cwd, capture_output=True, text=True)
    check((p.returncode != 0) == fails, "%s\n%s%s" % (" ".join(a), p.stdout, p.stderr))
    return p.stdout + p.stderr


def sound(path):
    """every sector of every file in the map, none used twice, and nothing
    in the map that no file has"""
    d = rbf.Disk(path)
    seen = {}

    def take(s, n, who):
        for i in range(s, s + n):
            check(i not in seen, "%s: sector %d in %s and %s" % (path, i, seen.get(i), who))
            seen[i] = who

    def walk(fd, who):
        take(fd, 1, who)
        for s, n in d.fd(fd)["segs"]:
            take(s, n, who)
        if d.fd(fd)["att"] & 0x80:
            for nm, f in d.dir(fd):
                walk(f, who + "/" + nm)
    walk(rbf.u24(d.s0, 8), "")
    total, maplen = rbf.u24(d.s0, 0), rbf.u16(d.s0, 4)
    m = d.d[256:256 + maplen]
    used = {i for i in range(total) if m[i >> 3] & 0x80 >> (i & 7)}
    check(set(seen) <= used, "%s: files on sectors marked free" % path)
    return len(used - set(seen))


def main():
    tmp = tempfile.mkdtemp(prefix="tigersdk")
    try:
        z = os.path.join(tmp, "sdk.zip")
        run(sys.executable, os.path.join(HERE, "mksdk.py"), BUILD, z)
        zipfile.ZipFile(z).extractall(tmp)
        kit = glob.glob(os.path.join(tmp, "tiger-sdk-*"))[0]
        tdisk = os.path.join(kit, "tools", "tigerdisk.py")

        # every header in one program, no name defined twice
        t = os.path.join(tmp, "all.asm")
        inc = os.listdir(os.path.join(kit, "include"))
        check("tigerpub.inc" in inc and not {"memmap.inc", "hw.inc"} & set(inc), "private headers in the kit")
        check(os.path.exists(os.path.join(tmp, "README.TXT")), "no README.TXT at the top")
        extra = ("devtab", "drvif", "fontlib", "mathlib", "soundlib", "sprites")
        open(t, "w").write('                include "tiger.inc"\n' + "".join(
            '                include "%s.inc"\n' % h for h in extra) + "                rts\n")
        run(os.environ.get("LWASM", "lwasm"), "--6809", "--raw", "-I", os.path.join(kit, "include"),
            "-o", os.path.join(tmp, "all.bin"), t)
        check(open(os.path.join(tmp, "all.bin"), "rb").read() == b"\x39", "the headers make code")

        # tigerpub.inc against memmap.inc and hw.inc, as lwasm works them out
        names = [n for _, g in mkpub.PUBLIC for n, _ in g]
        for f, i in (("pub", ["tigerpub.inc"]), ("sys", ["hw.inc", "memmap.inc"])):
            open(t, "w").write("".join('                include "%s"\n' % x for x in i)
                               + "".join("                fdb     %s\n" % n for n in names))
            run(os.environ.get("LWASM", "lwasm"), "--6809", "--raw", "-I", os.path.join(kit, "include"),
                "-I", os.path.join(HERE, "..", "include"), "-o", os.path.join(tmp, f), t)
        check(open(os.path.join(tmp, "pub"), "rb").read() == open(os.path.join(tmp, "sys"), "rb").read(),
              "tigerpub.inc differs from the system's")

        src = os.path.join(tmp, "a disk.dsk")           # (a space in its name)
        shutil.copy(os.path.join(BUILD, "tigeros.dsk"), src)
        # (2026-12-27) the libraries a program includes: as the system builds them
        check(open(os.path.join(kit, "include", "linmem.asm"), "rb").read()
              == open(os.path.join(HERE, "..", "apps", "linmem.asm"), "rb").read(), "linmem.asm")
        for ex, name, gtype in (("hello", "Hello", 6), ("counter", "Counter", 6), ("today", "Today", 5),
                                ("bigmem", "Big Memory", 6), ("draw", "Drawing", 6)):
            d = os.path.join(kit, "examples", ex)
            run("make", "disk", "DISK=" + src, cwd=d)
            mod = open(os.path.join(d, ex + ".mod"), "rb").read()
            check(mkmod.os9_crc(mod) == (0x80, 0x0F, 0xE3), ex + ": CRC")
            out = os.path.join(d, ex + ".dsk")
            check(sound(out) == sound(src), ex + ": the map keeps lost sectors")
            disk = rbf.Disk(out)
            got, _ = disk.read(disk.lookup("Applications/" + name))
            check(got[512:] == mod and got[5 + 22] == gtype, ex + ": the file on the disk")
            # the same file mkdsk.py makes, but for its date, icon and text
            ref = bytearray(mkdsk.make_geos_file(name, gtype=gtype, module=mod,
                                                 class_name=(name + " V1.0").encode()))
            g = bytearray(got)
            for a, b in ((28, 33), (256 + 2, 256 + 68), (256 + 0xA0, 512)):
                ref[a:b] = g[a:b] = bytes(b - a)
            check(g == ref, ex + ": not as mkdsk.py's")

        # the driver template: both examples pass their test, go where TIGER
        # looks for them, and a broken driver is caught
        for ex, name in (("virtualhd", "Virtual HD"), ("ide", "IDE")):
            d = os.path.join(kit, "examples", ex)
            check("All passed" in run("make", "test", cwd=d), ex + ": drvtest")
            mod = open(os.path.join(d, ex + ".mod"), "rb").read()
            for img, folder in (("tigerhdlaunch720.dsk", "System"), ("tigeros.dsk", "System/Drivers")):
                if not os.path.exists(os.path.join(BUILD, img)):
                    continue
                run("make", "disk", "DISK=" + os.path.join(BUILD, img), cwd=d)
                out = os.path.join(d, ex + ".dsk")
                sound(out)
                disk = rbf.Disk(out)
                got, _ = disk.read(disk.lookup(folder + "/" + name))
                check(got[512:] == mod and got[5 + 22] == 4, "%s: not in %s" % (ex, folder))
        glue = os.path.join(kit, "include", "diskdrv.inc")
        good = open(glue).read()
        for what, old, new in (
                ("an address of its own", "leax    trk,pcr", "ldx     #trk"),
                ("no DA_WDK", "jsr     [a_wdk,pcr]", "nop"),
                ("interrupts left on", "rw_2            orcc    #$50", "rw_2            nop"),
                ("the partition ignored", "lda     ,u\n", "clra\n"),
                ("no look at the table", "cmpd    #DA_MAGIC2\n                bne     di_x", "nop"),
                ("the stack out", "leas    2,s", "leas    1,s")):
            check(old in good, "diskdrv.inc has changed: " + what)
            open(glue, "w").write(good.replace(old, new))
            run("make", "-B", "test", cwd=os.path.join(kit, "examples", "virtualhd"), fails=True)
        open(glue, "w").write(good)

        # files put, replaced (bigger, smaller) and a folder that grows
        img = mkrbf.RBFImage(40, 18, "T", 1, sides=2)
        img.add_dir("USER", [])
        vol = os.path.join(tmp, "v.dsk")
        open(vol, "wb").write(bytes([18, 2]) + img.finish())
        lost, rnd, want = sound(vol), random.Random(1), {}
        for i in range(90):
            nm = "File %d" % rnd.randrange(60)
            want[nm] = rnd.randbytes(rnd.randrange(1, 3000))
            f = os.path.join(tmp, "f")
            open(f, "wb").write(want[nm])
            run(sys.executable, tdisk, "copy", vol, f, nm)
        check(sound(vol) == lost, "sectors lost after replacing files")
        for nm in ("Counter", "Hello", ""):             # Autostart set and gone
            run(sys.executable, tdisk, "start", vol, nm)
            check(sound(vol) == lost, "start: sectors lost")
            top = dict(rbf.Disk(vol).dir(rbf.u24(rbf.Disk(vol).s0, 8)))
            check(("Autostart" in top) == bool(nm), "start " + nm)
            check(not nm or rbf.Disk(vol).read(top["Autostart"])[0] == nm.encode() + b"\r", "its name")
        d = rbf.Disk(vol)
        have = {n: d.read(f)[0] for n, f in d.dir(d.lookup("USER"))}
        check(have == want, "the files read back")

        # refused, and the image left as it was
        before = open(vol, "rb").read()
        open(f, "wb").write(bytes(400000))
        run(sys.executable, tdisk, "copy", vol, f, "Too big", fails=True)
        run(sys.executable, tdisk, "put", vol, f, "Not a module", "--folder", "USER", fails=True)
        run(sys.executable, tdisk, "copy", vol, f, "A name that is too long", fails=True)
        check(open(vol, "rb").read() == before, "a refused file changed the image")
        open(f, "wb").write(bytes(161280))
        run(sys.executable, tdisk, "ls", f, fails=True)
    finally:
        shutil.rmtree(tmp)
    print("test_sdk: %d checks passed" % checks)


if __name__ == "__main__":
    main()
