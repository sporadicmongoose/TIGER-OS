#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""twovl.py LWASM BUILDDIR - "TW Overlays" (TigerWRITE 0.042): the ten
overlays (BUILDDIR/twov_a.bin .. twov_j.bin, tools/twov.py) as one VLIR
file, record n-1 for overlay n: its bytes padded to OV_MAX (768), then a
small position-independent copier at offset 768. TigerWRITE loads the
file into virtual memory once (VMLoadVLIR) and far-calls a record's
copier (swi3, Y = its overlay area) to bring an overlay in from memory
(apps/tigerwrite/twov.asm ov_load). Without virtual memory it reads the
"TW Ov x" files as before."""
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geosfonts                                               # noqa: E402

OV_MAX = 768
COPIER = f"""
        org     {OV_MAX}
cpy     pshs    u               ; Y = where to; the record's bytes from 0
        leax    rbase,pcr
        ldu     #{OV_MAX // 2}
cpl     ldd     ,x++
        std     ,y++
        leau    -1,u
        cmpu    #0
        bne     cpl
        puls    u,pc
rbase   equ     0
"""

lw, out = sys.argv[1], sys.argv[2]
with tempfile.TemporaryDirectory() as t:
    src, raw = os.path.join(t, "cp.asm"), os.path.join(t, "cp.bin")
    open(src, "w").write(COPIER)
    subprocess.check_call(lw.split() + ["--format=raw", "-o", raw, src])
    copier = open(raw, "rb").read()
recs = {}
for n, c in enumerate("abcdefghijklmno"):
    body = open(os.path.join(out, f"twov_{c}.bin"), "rb").read()
    assert len(body) <= OV_MAX, (c, len(body))
    recs[n] = body.ljust(OV_MAX, b"\0") + copier
name = os.path.join(out, "twovl.bin")
open(name, "wb").write(geosfonts.vlir_file("TW Overlays", 7, recs, class_name=b"TW Overlays"))
print(f"{name}: {len(recs)} records of {OV_MAX} + a {len(copier)}-byte copier")
