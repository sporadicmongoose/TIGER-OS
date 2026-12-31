#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_format.py - the drives TIGER runs from are safe (context: 2026-12-29's
rules for formatting), in XRoar on a HyFS system drive without a partition
table. From TIGER/, about a minute each.
  format      Format on the start floppy, the name confirmed: the second box
              ("This is a TIGER system disk") stops it, and No leaves the disk
              as it was
  yes         the same, answered with Yes: the disk in FD0 is formatted, the
              one in FD1 is as it was. Before 2026-12-30 the box never came
              and the drive that was formatted was not the one it named
  partitions  Partitions on the system drive: New is not offered (no Disk ID
              comes), and the drive's first sector stays. Before 2026-12-30
              New and Apply were taken, and the write failed ("may be partly
              done")
  tools/check_format.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

os.environ.setdefault("XRLATE", "161:30")            # (the first start: the account's folders are made)
B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
START = "100 type AL|104 key enter|135 key enter|160 key enter|"
UTIL = "%d point 118 5|%d.3 click|%d point 124 54|%d.7 click|"
FORMAT = START + "196 point 234 26|196.3 click|" + UTIL % (245, 245, 249, 249) + \
    "285 point 160 53|285.3 click|335 shot ask|336 key enter|385 shot system|387 point 178 116|387.5 click|430 shot after"
YES = FORMAT.replace("387 point 178", "387 point 80").replace("430 shot", "640 shot")
PARTS = START + "228 shot desk|" + UTIL % (232, 232, 238, 238) + \
    "275 point 44 90|275.3 click|330 shot parts|331 point 25 178|331.3 click|342 shot new|" \
    "343 point 196 178|343.3 click|360 shot apply|361 point 80 120|361.3 click|395 shot after"


def with_bar(st):
    """(2026-12-31) the task bar's deskTop: Disk Utilities is in the start menu, the drives 13 rows higher"""
    for n in (245, 232):
        m = n + (4 if n == 245 else 6)
        st = st.replace(UTIL % (n, n, m, m), "%d point 8 186|%d.3 click|%d point 40 125|%d.7 click|" % (n, n, m + 3, m + 3))
    return st.replace("point 234 26", "point 234 13")


def run(mach, what, steps):
    t = tempfile.mkdtemp(prefix="format")
    hd, fd = os.path.join(t, "h.vhd"), os.path.join(t, "f.dsk")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk",
                    "--drives", "1,0,0,0", hd], **Q)
    f1 = os.path.join(t, "f1.dsk")
    shutil.copy(B + "tigerhdlaunch720.dsk", f1)
    head = open(hd, "rb").read(512)
    shutil.copy(B + "tigerhdlaunch720.dsk", fd)
    was = open(fd, "rb").read()
    s = ["at " + x + (".png" if " shot " in x else "") for x in
         steps.replace("shot ", "shot " + os.path.join(SH or t, mach + "_" + what + "_")).split("|")]
    with open(os.path.join(t, "s"), "w") as f:
        f.write("\n".join(s) + "\nend %d\n" % (float(s[-1].split()[1]) + 2))
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", fd, os.path.join(t, "s"), "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd, FD1=f1), **Q)
    now = open(fd, "rb").read()
    n = sum(a != b for a, b in zip(was, now))
    m = sum(a != b for a, b in zip(was, open(f1, "rb").read()))
    bad = ["%d bytes of the disk in FD1 have changed" % m] if m else []
    if what == "yes":
        if b"TIGER DAT" + bytes([ord("A") | 128]) not in now or b"TIGER DAT" + bytes([ord("A") | 128]) in was:
            bad.append("the disk in FD0 was not formatted")
    elif n > 4096:
        bad.append("%d bytes of the disk in FD0 have changed" % n)
    if what == "partitions":
        from PIL import Image

        def part(shot, *box):           # a piece of a picture, in dots
            im = Image.open(os.path.join(SH or t, "%s_%s_%s1.png" % (mach, what, shot))).convert("L")
            return im.crop([(o + v * 1.65) * im.size[i % 2] / (529, 398)[i % 2]
                            for i, (o, v) in enumerate(zip((53, 40, 53, 40), box))]).tobytes()
        if part("desk", 15, 6, 90, 14) == part("parts", 15, 6, 90, 14):
            bad.append("Partitions did not open")
        elif part("parts", 115, 19, 220, 28) != part("new", 115, 19, 220, 28):
            bad.append("New was taken on the drive TIGER runs from")
    if open(hd, "rb").read(16) != head[:16]:
        return bad + ["the hard drive's first sector was written over"]
    return bad + list(hyfs.Volume(bytearray(open(hd, "rb").read())).check())[:3]


rc = 0
for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
    for w, st in (("format", FORMAT), ("yes", YES), ("partitions", PARTS)):
        b = run(m, w, with_bar(st))
        print("check_format: %s, %s: %s" % (m, w, "ok" if not b else "; ".join(b)))
        rc |= bool(b)
sys.exit(rc)
