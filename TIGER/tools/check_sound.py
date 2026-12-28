#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_sound.py - the Sound Library in XRoar (apps/sndtest.asm, Sound Test,
started by itself): what SN_CAPS says, SN_TONE and SN_BEEP come back, a song
plays on a sound device until a key stops it, and the computer's own sound
refuses it with NO_SOUND_DEV. (The ssc runs
need an XRoar with that cartridge, and its two ROMs.) Nobody listens: that is a person's to do.
From TIGER/. A minute each.
  tools/check_sound.py [NAME ...] [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

B = "build/coco2/"
a = sys.argv[1:]
S = None
if "--shots" in a:
    i = a.index("--shots")
    S = a[i + 1]
    del a[i:i + 2]
# name: the emulator's arguments, sndCfg poked (the device, its slot), what is wanted: device, kind, voices, flags, step
RUNS = {
    "stock": ([], None, (4, 0, 0, 0x80), 3),
    "coco3": (["--machine", "coco3"], None, (4, 0, 0, 0x80), 3),
    "mooh": (["--mooh"], None, (4, 0, 0, 0x80), 3),
    "ssc": (["--ssc"], None, (1, 1, 3, 0xC7), 2),
    "ssc-coco3": (["--ssc", "--machine", "coco3"], None, (1, 1, 3, 0xC7), 2),
    "ssc-mooh": (["--ssc", "--mooh"], None, (1, 1, 3, 0xC7), 2),
    "o90": (["--o90"], "2 0", (2, 2, 3, 0xDB), 2),
    "o90-coco3": (["--o90", "--machine", "coco3"], "2 0", (2, 2, 3, 0xDB), 2),
    "gmc": (["--gmc"], "3 2", (3, 1, 3, 0xC6), 2),
}
T = tempfile.mkdtemp(prefix="chksnd")
S = S or T
subprocess.run(["make", "-s", B + "system.dsk", B + "sndtest.mod"], check=True, stdout=subprocess.DEVNULL)
D = os.path.join(T, "d.dsk")
shutil.copy(B + "system.dsk", D)
for c in (["put", D, B + "sndtest.mod", "Sound Test"], ["start", D, "Sound Test"]):
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py"] + c, check=True, stdout=subprocess.DEVNULL)
bad = 0
for n in a or RUNS:
    args, cfg, want, step = RUNS[n]
    s = ["at 95 key enter", "at 115 key enter"]
    if cfg:
        s.append("at 112 poke 0x84A1 " + cfg)
    s += ["at 145 shot %s/%s-play" % (S, n), "at 146 ram %s/%s.a" % (T, n)]
    if step == 2:
        s.append("at 147 key x")
    s += ["at 154 shot %s/%s-end" % (S, n), "at 154 ram %s/%s.b" % (T, n), "end 155"]
    f = os.path.join(T, n + ".s")
    open(f, "w").write("\n".join(sorted(s, key=lambda q: float(q.split()[1]))) + "\n")
    subprocess.run([sys.executable, "tools/xrdev.py", D, f] + args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    got = []
    for x in "ab":
        r = open(os.path.join(T, n + "." + x), "rb").read()
        i, hits = r.find(b"SNDT"), []
        while i >= 0:                   # (the disk's buffers may have parts of the file: the live one has caps)
            if r[i + 5]:
                hits.append(tuple(r[i + 5:i + 9]) + (r[i + 4],))
            i = r.find(b"SNDT", i + 1)
        got.append(hits[-1] if hits else None)
    ok = got[0] == want + (3 if step == 3 else 1,) and got[1] == want + (step,)
    bad += not ok
    print("check_sound: %-10s %s" % (n, "ok" if ok else "FAILED: %s, wanted %s, step %d" % (got, want, step)))
sys.exit(bad != 0)
