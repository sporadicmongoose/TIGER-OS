#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_romstart.py - a flash cartridge that starts by itself, in XRoar (the
CoCoPSG, tools/xroar-patches/0002): a setting written to its flash is there
after a power-off; and, given an installed IDE drive, TIGER starts from it at
power-on with no floppy and nothing typed. From TIGER/.

  tools/check_romstart.py [INSTALLED.vhd] [--shots DIR]
"""
import os
import shutil
import subprocess
import sys
import tempfile

X = os.environ.get("XRDEV", "/tmp/xrdev/bin/xroar-dev")
A = [a for a in sys.argv[1:]]
SHOTS = A[A.index("--shots") + 1] if "--shots" in A else None
HD = A[0] if A and A[0] != "--shots" else None
T = tempfile.mkdtemp(prefix="romstart")
bad = 0


def rom(name):
    b, r = os.path.join(T, name + ".bin"), os.path.join(T, name + ".rom")
    subprocess.run(["lwasm", "--raw", "-o", b, "tools/romstart/%s.asm" % name], check=True)
    d = open(b, "rb").read()
    open(r, "wb").write(d + b"\xff" * (0x80000 - len(d)))
    return r


def run(mach, r, more, flash=""):
    subprocess.run([X, "-headless", "-m", mach, "-ccr", "none", "-cart", "psg", "-cart-type", "cocopsg",
                    "-cart-rom", r, "-cart-autorun"] + more, env=dict(os.environ, PSGFLASH=flash),
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


for m in ("coco2bus", "coco3"):
    f = os.path.join(T, m + ".flash")
    got = []
    for i in range(3):                  # three power-ons, counted in the flash
        run(m, rom("flashtest"), ["-timeout", "7"], f)
        got.append(open(f, "rb").read()[0x7F000:0x7F003].hex())
    ok = got == ["005aff", "015aff", "025aff"]
    bad += not ok
    print(m, "flash", "ok" if ok else "FAILED: %s" % got)
    if HD:
        h, ram = os.path.join(T, m + ".vhd"), os.path.join(T, m + ".ram")
        shutil.copy(HD, h)
        s = ["-trap", "seconds=95", "-trap-screenshot", os.path.join(SHOTS, m + ".png")] if SHOTS else []
        run(m, rom("hdstart"), ["-cart", "mpi", "-mpi-load-cart", "0=psg", "-mpi-load-cart", "2=ide",
            "-mpi-slot", "0", "-load-hd0", h, "-trap", "seconds=90", "-trap-ram", ram, "-timeout", "100"] + s)
        ok = b"Make your account" in open(ram, "rb").read() or b"Welcome to TIGER" in open(ram, "rb").read()
        bad += not ok
        print(m, "start from the hard drive", "ok" if ok else "FAILED")
sys.exit(bad != 0)
