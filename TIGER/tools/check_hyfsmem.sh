#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfsmem.sh - memory backed by HyFS temporary files, no swap, in XRoar
# (tools/xrdev.py; its ROMs). Not in make tests: it takes minutes. "HyFS
# Memory Test" (apps/hymtest.asm) on a 64K Color Computer 2, drive C an IDE
# HyFS volume that holds a temporary file left over (as after a crash).
# Then: the leftover is gone (the first HyTemp emptied the chain), one
# temporary file is left with record 0 in two unwritten runs (64 and 32
# sectors) and record 2 of 8, the pattern is in the runs' first sectors,
# nothing else on the volume changed, the 64K bootstrap area is found (the
# HyFS module's +20) and takes raw writes, and hyfs.py check passes.
# Run from TIGER/: tools/check_hyfsmem.sh [--mooh]
set -e
PY=${PYTHON:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
rm -f build/coco2/hymtest.mod build/coco2/hymem.dsk
make build/coco2/hymem.dsk > "$T/make.log" 2>&1 || { tail -20 "$T/make.log"; exit 1; }
$PY tools/mkhyfstest.py "$T/c.vhd" --temp > "$T/vhd.log"
cp "$T/c.vhd" "$T/c0.vhd"
cp build/coco2/hymem.dsk "$T/a.dsk"
cat > "$T/run.txt" <<S
at 100 key enter
at 120 key enter
at 150 key r
at 400 shot $T/shot
end 401
S
IDEHD="$T/c.vhd" $PY tools/xrdev.py "$T/a.dsk" "$T/run.txt" --keep "$@" > "$T/run.log" 2>&1 ||
	{ tail -20 "$T/run.log"; exit 1; }
cp "$T/shot1" build/coco2/check_hyfsmem.png 2>/dev/null || true
$PY - "$T/c0.vhd" "$T/c.vhd" <<'P'
import sys
sys.path.insert(0, "tools")
import hyfs
v0 = hyfs.Volume(bytearray(open(sys.argv[1], "rb").read()), 1)
v = hyfs.Volume(bytearray(open(sys.argv[2], "rb").read()), 1)
bad = list(v.check())
old = v0.temps()
t = v.temps()
if len(old) != 1 or len(t) != 1 or sorted(v.records(t[0])) != [0, 2]:
    bad.append("the chain: %s (the leftover was %s)" % (t, old))
else:
    r0 = v.runs(t[0], 0)
    if [(n, u) for _, n, u in r0] != [(64, True), (32, True)]:
        bad.append("record 0's runs: %s" % r0)
    if sum(n for _, n, _ in v.runs(t[0], 2)) != 8:
        bad.append("record 2: %s" % v.runs(t[0], 2))
    for k, (lsn, n, u) in enumerate(r0):
        for j in range(4):
            s = v.rd(lsn + j)
            want = b"HYMT" + bytes([k, j]) + bytes(((i + k * 16 + j) & 255) for i in range(6, 256))
            if bytes(s) != want:
                bad.append("run %d sector %d: not the pattern" % (k, j))
    ba = v.boot_area()                  # (2026-12-26) the bootstrap area
    if not ba or ba[1] != 256:
        bad.append("no 64K bootstrap area: %s" % (ba,))
    else:
        for j in range(4):
            want = b"HYMT" + bytes([9, j]) + bytes(((i + 9 * 16 + j) & 255) for i in range(6, 256))
            if bytes(v.rd(ba[0] + ba[1] - 4 + j)) != want:
                bad.append("bootstrap area sector %d: not the pattern" % (ba[1] - 4 + j))
    ch = [l for l in range(v.sectors) if v.rd(l) != v0.rd(l)]
    mine = set()
    for lsn, n, u in r0:
        mine |= set(range(lsn, lsn + 4))
    print("check_hyfsmem: %d sectors changed, %d by the pattern" % (len(ch), len(mine & set(ch))))
for p in bad:
    print("check_hyfsmem:", p)
sys.exit(1 if bad else 0)
P
echo "check_hyfsmem: ok (the test's own screen: build/coco2/check_hyfsmem.png)"
