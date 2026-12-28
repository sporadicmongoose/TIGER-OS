#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# check_hyfs64.sh - HyFS writing on a 64K Color Computer 2, in XRoar
# (tools/xrdev.py; its ROMs). Not in make tests: it takes minutes. "HyFS Test"
# writes on an IDE HyFS volume; then the volume must hold the folder, the
# record as written and the folder made after the read back, and pass
# hyfs.py check. Run from TIGER/: tools/check_hyfs64.sh [--mooh]
set -e
PY=${PYTHON:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
rm -f build/coco2/hytest.mod build/coco2/hyfs64.dsk
make build/coco2/hyfs64.dsk > "$T/make.log" 2>&1 || { tail -20 "$T/make.log"; exit 1; }
$PY tools/mkhyfstest.py "$T/c.vhd" > "$T/vhd.log"
cp build/coco2/hyfs64.dsk "$T/a.dsk"
cat > "$T/run.txt" <<S
at 125 key enter
at 155 key enter
at 230 key b
at 380 shot $T/shot
end 381
S
IDEHD="$T/c.vhd" $PY tools/xrdev.py "$T/a.dsk" "$T/run.txt" --keep "$@" > "$T/run.log" 2>&1 ||
	{ tail -20 "$T/run.log"; exit 1; }
cp "$T/shot1" build/coco2/check_hyfs64.png 2>/dev/null || true
$PY - "$T/c.vhd" <<'P'
import sys
sys.path.insert(0, "tools")
import hyfs
want = b"Written on HyFS by TIGER. " * 12
v = hyfs.Volume(bytearray(open(sys.argv[1], "rb").read()), 1)
bad = list(v.check())
try:
    if want not in v.get("/Made here/Paper", 0):
        bad.append("Paper's record 0 isn't what was written")
except Exception as e:
    bad.append("no /Made here/Paper: %s" % e)
for p in bad:
    print("check_hyfs64:", p)
sys.exit(1 if bad else 0)
P
$PY tools/hyfs.py ls "$T/c.vhd" "/Made here" --offset 1 > "$T/ls.log"
cat "$T/ls.log"
grep -q "Read back" "$T/ls.log" || { echo "check_hyfs64: FAIL: the record was not read back (build/coco2/check_hyfs64.png)"; exit 1; }
$PY tools/hyfs.py check "$T/c.vhd" --offset 1
echo "check_hyfs64: ok"
