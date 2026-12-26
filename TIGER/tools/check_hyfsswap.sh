#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfsswap.sh - memory paged to a HyFS volume, in XRoar (tools/xrdev.py;
# its ROMs). Not in make tests: it takes minutes. "Linear Test" (40K of linear
# memory in 2K pages) runs on a stock 64K Color Computer 2 whose drive C is an
# IDE HyFS volume holding /.swap (tools/mkhyfstest.py --swap 48). Then: its
# box must say every byte came back, every sector changed on the volume must be
# inside the swap file's run, and hyfs.py check must pass.
# Run from TIGER/: tools/check_hyfsswap.sh [--mooh]
set -e
PY=${PYTHON:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
make build/coco2/hyfslin.dsk > "$T/make.log" 2>&1 || { tail -20 "$T/make.log"; exit 1; }
$PY tools/mkhyfstest.py "$T/c.vhd" --swap 48 > "$T/vhd.log"
cp "$T/c.vhd" "$T/c0.vhd"
cp build/coco2/hyfslin.dsk "$T/a.dsk"
# ENTER: the Clock box; R: the colour box's Red (keys work with a MOOH too,
# where the harness's pointer pokes do not)
cat > "$T/run.txt" <<S
at 90 key enter
at 120 key r
at 900 shot $T/shot
end 901
S
IDEHD="$T/c.vhd" $PY tools/xrdev.py "$T/a.dsk" "$T/run.txt" --keep "$@" > "$T/run.log" 2>&1 ||
	{ tail -20 "$T/run.log"; exit 1; }
cp "$T/shot1" build/coco2/check_hyfsswap.png 2>/dev/null || true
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
print("check_hyfsswap: %d sectors paged out to /.swap, %d elsewhere" % (len(ch) - len(out), len(out)))
bad = list(v.check())
if not ch:
    bad.append("nothing was paged out to the HyFS swap file")
if out:
    bad.append("sectors outside the swap file changed: %s" % out[:8])
for p in bad:
    print("check_hyfsswap:", p)
sys.exit(1 if bad else 0)
P
echo "check_hyfsswap: ok (the test's own box: build/coco2/check_hyfsswap.png)"
