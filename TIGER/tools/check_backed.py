#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_backed.py [--mooh] - backed pages (apps/vmmgr.asm) in XRoar: fill
three runs of free sectors on a copy of the test disk, run "Backed Test",
then check the disk: pages 1, 2 and 4 changed, every other byte as it was.
Run from TIGER/ (it builds build/coco2/bktest.dsk). The screenshot (the
test's own box) is the path printed."""
import os
import shutil
import subprocess
import sys
import tempfile

DSK = "build/coco2/bktest.dsk"
S0, HEAD = 2560, 2                      # (2026-12-29: 2300 until files grew over it)
# past TIGER's start-up box (the disk starts the test by itself)
BOOT = ("at 100 key enter;at 140 key enter;"
        "at 700 shot SHOT;end 701")
RUNS = [(S0, 40), (S0 + 100, 50), (S0 + 200, 102)]
SECTORS = [s + i for s, n in RUNS for i in range(n)]


def pattern(k):
    b = bytearray((k + i) & 255 for i in range(256))
    b[0], b[1] = k >> 8, k & 255
    return b


def main():
    subprocess.run(["make", "-s", DSK], check=True, stdout=subprocess.DEVNULL)  # (never an old one)
    d = tempfile.mkdtemp()
    disk, shot, script = (os.path.join(d, n) for n in ("t.dsk", "shot.png", "s.txt"))
    img = bytearray(open(DSK, "rb").read())
    bmap = img[HEAD + 256:]
    if any(bmap[n >> 3] >> (7 - n % 8) & 1 for n in SECTORS):
        sys.exit("check_backed: the sectors from %d on are not all free: move S0 (here and in apps/bktest.asm)" % S0)
    for k, lsn in enumerate(SECTORS):
        img[HEAD + lsn * 256:HEAD + lsn * 256 + 256] = pattern(k)
    open(disk, "wb").write(img)
    open(script, "w").write(os.environ.get("BKSCRIPT", BOOT).replace(";", "\n")
                            .replace("SHOT", shot))
    subprocess.run([sys.executable, "tools/xrdev.py", disk, script, "--keep"]
                   + sys.argv[1:], check=True, stdout=subprocess.DEVNULL)
    out = open(disk, "rb").read()
    bad = []
    for k, lsn in enumerate(SECTORS):
        want = pattern(k)
        if k // 32 in (1, 4) or k == 64:    # (page 2: one byte, by VMFlush)
            want[2] = 0xA5
        if out[HEAD + lsn * 256:HEAD + lsn * 256 + 256] != want:
            bad.append(k)
    print("shot:", shot)
    print("sectors wrong on the disk:", len(bad), bad[:8])
    # nothing written between the runs
    between = set(range(S0, S0 + 302)) - set(SECTORS)
    print("sectors between the runs touched:",
          sum(out[HEAD + s * 256:HEAD + s * 256 + 256] != img[HEAD + s * 256:HEAD + s * 256 + 256]
              for s in between))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
