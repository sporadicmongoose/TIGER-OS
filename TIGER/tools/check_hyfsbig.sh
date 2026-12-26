#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfsbig.sh - big linear memory in XRoar: "Big Linear Test" keeps 3000K
# (1,500 pages of 2K; a handle past 128K lives in the swap file's big region)
# on a stock 64K Color Computer 2 whose drive C is an IDE HyFS volume holding a
# 6MB /.swap (tools/mkhyfstest.py --swap 768 --sectors 32768). Its box must say every word came
# back, every sector changed on the volume must be inside the swap file's run,
# and hyfs.py check must pass. Not in make tests: it takes minutes.
# Run from TIGER/: tools/check_hyfsbig.sh [--mooh]
set -e
PY=${PYTHON:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
make build/coco2/hyfsbig.dsk > "$T/make.log" 2>&1 || { tail -20 "$T/make.log"; exit 1; }
$PY tools/mkhyfstest.py "$T/c.vhd" --swap 768 --sectors 32768 > "$T/vhd.log"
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
d = v.rd_desc(struct.unpack(">I", v.h[0x10:0x14])[0])
s0 = 1 + v.c_lsn(hyfs.u24(d[0x4A:0x4D]))            # the partition at LSN 1
n = hyfs.u24(d[0x4D:0x50])
ch = [i // 256 for i in range(0, len(a), 256) if a[i:i + 256] != b[i:i + 256]]
out = [c for c in ch if not s0 <= c < s0 + n]
print("check_hyfsbig: %d sectors paged out to /.swap, %d elsewhere" % (len(ch) - len(out), len(out)))
bad = list(v.check())
if not ch:
    bad.append("nothing was paged out to the HyFS swap file")
if out:
    bad.append("sectors outside the swap file changed: %s" % out[:8])
for p in bad:
    print("check_hyfsbig:", p)
sys.exit(1 if bad else 0)
P
echo "check_hyfsbig: ok (the test's own box: build/coco2/check_hyfsbig.png)"
