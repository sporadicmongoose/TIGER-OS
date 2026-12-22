#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""profile.py DISK SCRIPT [--top N] [--machine M] [--skip-driver] [-- xroar args]
(2026-12-22: where the CPU's time goes, for the Kernal's speed work.)

Runs the scripted session of tools/xrdev.py with XRoar-dev's exact profiler
(-profile-hist: every instruction's cycles, not a sample a frame) and adds
the cycles up by routine. A Kernal address is named from build/coco2/
kernal.lst, a boot driver's (from DRV_AREA up) from its listing; an address below
the Kernal is a module or program (named by its 256-byte page: the listing of
a module is relative to its load address). The profiler counts the 14.3 MHz
master clock: 16 to a CPU cycle, divided here.

--skip-driver leaves out the floppy driver's time (a boot reads the disk:
that is not what the desktop spends)."""
import bisect, os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
B = os.path.join(HERE, "..", "build", "coco2")


def labels(path):
    out = []
    for l in open(path, errors="replace"):
        m = re.match(r"^([0-9A-F]{4})\s+[0-9A-F]*\s*\(\s*([^)]*?)\):\d+ {9}([A-Za-z_]\w*)", l)
        if m:
            out.append((int(m.group(1), 16), m.group(3), m.group(2)))
    out.sort()
    return out


def name(tab, pc):
    i = bisect.bisect_right([a for a, _, _ in tab], pc) - 1
    return (tab[i][1], tab[i][2]) if i >= 0 else ("?", "")


def main():
    a = sys.argv[1:]
    if len(a) < 2:
        sys.exit(__doc__)
    top, machine, skip, extra = 40, None, False, []
    if "--" in a:
        i = a.index("--")
        a, extra = a[:i], a[i + 1:]
    if "--top" in a:
        i = a.index("--top")
        top = int(a[i + 1])
        del a[i:i + 2]
    if "--machine" in a:
        i = a.index("--machine")
        machine = a[i + 1]
        del a[i:i + 2]
    if "--skip-driver" in a:
        a.remove("--skip-driver")
        skip = True
    out = tempfile.mktemp(suffix=".prof")
    cmd = [sys.executable, os.path.join(HERE, "xrdev.py"), a[0], a[1]] + (["--machine", machine] if machine else []) + \
          ["--", "-profile-hist", "100000", "-profile-out", out] + extra
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    K = labels(os.path.join(B, "kernal.lst"))
    D = labels(os.path.join(B, "floppy.lst"))
    kend = 0xFF00
    for l in open(os.path.join(B, "floppy.lst"), errors="replace"):
        m = re.match(r"^\s+([0-9A-F]{4})\s+\(.*\):\d+ {9}DRV_AREA\s+equ", l)
        if m:
            kend = int(m.group(1), 16)
    agg, total = {}, 0
    for l in open(out):
        m = re.match(r"profile: 0x([0-9A-F]+)\s+(\d+)\s+(\d+)", l)
        if not m:
            continue
        pc, cyc = int(m.group(1), 16), int(m.group(3)) / 16
        total += cyc
        if pc >= kend and pc < 0xFF00:
            if skip:
                continue
            key = ("driver " + name(D, pc)[0], "boot driver")
        elif pc >= 0x9800:
            key = name(K, pc)
        else:
            key = ("workspace $%04X (module or program)" % (pc & 0xFF00), "")
        agg[key] = agg.get(key, 0) + cyc
    shown = sum(agg.values())
    print("cycles counted: %.0f (%.1f s at 894,886 a second); %d routines" % (shown, shown / 894886, len(agg)))
    for (n, f), c in sorted(agg.items(), key=lambda x: -x[1])[:top]:
        print("%6.2f%%  %12.0f  %-34s %s" % (100 * c / shown, c, n, f))


main()
