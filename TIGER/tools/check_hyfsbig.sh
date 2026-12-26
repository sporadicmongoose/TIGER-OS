#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfsbig.sh - big linear memory in XRoar: "Big Linear Test" keeps 3000K
# (1,500 pages of 2K; a handle past 128K lives in a HyFS temporary file's
# record) on a stock 64K Color Computer 2 whose drive C is an IDE HyFS volume
# (tools/mkhyfstest.py --sectors 32768). Its box must say every word came
# back, sectors on the volume must have changed (paged out to the temporary
# file), the temporary file must be gone once the handle is freed (the box comes after VMFree), and
# hyfs.py check must pass. Not in make tests: it takes minutes.
# Run from TIGER/: tools/check_hyfsbig.sh [--mooh]
set -e
PY=${PYTHON:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
make build/coco2/hyfsbig.dsk > "$T/make.log" 2>&1 || { tail -20 "$T/make.log"; exit 1; }
$PY tools/mkhyfstest.py "$T/c.vhd" --sectors 32768 > "$T/vhd.log"
cp "$T/c.vhd" "$T/c0.vhd"
cp build/coco2/hyfsbig.dsk "$T/a.dsk"
# ENTER: the Clock box; R: the colour box's Red (keys work with a MOOH too,
# where the harness's pointer pokes do not)
cat > "$T/run.txt" <<S
at 90 key enter
at 120 key r
at 1500 shot $T/shot
end 1501
S
IDEHD="$T/c.vhd" $PY tools/xrdev.py "$T/a.dsk" "$T/run.txt" --keep "$@" > "$T/run.log" 2>&1 ||
	{ tail -20 "$T/run.log"; exit 1; }
cp "$T/shot1" build/coco2/check_hyfsbig.png 2>/dev/null || true
$PY - "$T/c0.vhd" "$T/c.vhd" <<'P'
import struct, sys
sys.path.insert(0, "tools")
import hyfs
a = open(sys.argv[1], "rb").read()
b = open(sys.argv[2], "rb").read()
v = hyfs.Volume(bytearray(b), 1)
ch = [i // 256 for i in range(0, len(a), 256) if a[i:i + 256] != b[i:i + 256]]
print("check_hyfsbig: %d sectors changed on the volume" % len(ch))
bad = list(v.check())
if v.temps():
    bad.append("the handle was freed and its temporary file is still there: %s" % v.temps())
if len(ch) < 100:
    bad.append("nothing (or too little) was paged out to the temporary file")
for p in bad:
    print("check_hyfsbig:", p)
sys.exit(1 if bad else 0)
P
echo "check_hyfsbig: ok (the test's own box: build/coco2/check_hyfsbig.png)"
