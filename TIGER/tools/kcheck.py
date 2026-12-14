#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""kcheck.py LISTING [IMAGE] - check the Kernal's two parts around the $BFE0 bus hole:
the low part must end at or below $BFE0, the high part must start at $C000
and end at or below $FF00. Also checks the $A027 reset landing pad."""
import re, sys
sym = {}
for line in open(sys.argv[1]):
    m = re.match(r"\s+([0-9A-F]{4})\s.*\b(kernal_lo_end|kernal_hi|kernal_end|landing_pad|BASIC_RESET)\s+equ", line)
    if m: sym[m.group(2)] = int(m.group(1), 16)
for k in ("kernal_lo_end", "kernal_hi", "kernal_end"):
    if k not in sym: sys.exit(f"{k} not found in the listing")
lo, hi, end = sym["kernal_lo_end"], sym["kernal_hi"], sym["kernal_end"]
if lo > 0xBFE0: sys.exit(f"low part ends at ${lo:04X}: past the $BFE0 bus hole (move a module above it)")
if hi != 0xC000: sys.exit(f"high part starts at ${hi:04X}, not $C000")
if end > 0xFF00: sys.exit(f"high part ends at ${end:04X}: past $FEFF")
pad, want = sym.get("landing_pad"), sym.get("BASIC_RESET")
if pad is None: sys.exit("landing_pad not found: the $A027 reset pad is missing")
if want is not None and pad != want:
    sys.exit(f"landing pad at ${pad:04X}, not ${want:04X} (BASIC_RESET)")
if len(sys.argv) > 2:                   # the image must hold every byte:
    import os                           #   rmb reserves addresses but emits
    n = os.path.getsize(sys.argv[2])    #   nothing in raw output, so the code
    if n != end - 0x9500:               #   after it would load in the wrong place
        sys.exit(f"image is {n} bytes, the listing spans {end - 0x9500}: "
                 f"an rmb (or similar) left a gap; use zmb")
mm = None
for line in open(sys.argv[1]):
    m = re.match(r"\s+([0-9A-F]{4})\s.*\bmm_code_end\s+equ", line)
    if m: mm = int(m.group(1), 16)
if mm is not None and mm > 0x9800: sys.exit(f"the memory manager ends at ${mm:04X}: past $9800")
# The workspace budget (2026-11-07): applications never get less
# than 19K; 22K since 0.525 (the back screen gave way to the 3K save-under
# area); the thin core's target is 24K or more (docs/boot-and-drivers.md);
# 21.25K since 0.565 (2026-11-10: the system font out of the
# Kernal, at the pool's top, 3 pages)
WORKSPACE_MIN = 85 * 256
pool = {}
vec = None
for line in open(sys.argv[1]):
    m = re.match(r"\s+([0-9A-F]{4})\s.*\b(FREE_POOL|FREE_POOL_END)\s+equ", line)
    if m: pool[m.group(2)] = int(m.group(1), 16)
    m = re.match(r"([0-9A-F]{4})\s.*\bfill\s+\$FF,\$FEEE", line)
    if m: vec = int(m.group(1), 16)
if len(pool) == 2:
    ws = pool["FREE_POOL_END"] - pool["FREE_POOL"]
    if ws < WORKSPACE_MIN:
        sys.exit(f"the workspace is {ws} bytes: under the {WORKSPACE_MIN}-byte budget (85 pages)")
hi_end = vec if vec is not None else end      # (the CoCo 3 vectors at $FEEE: not free room)
print(f"Workspace ${pool.get('FREE_POOL', 0):04X}-${pool.get('FREE_POOL_END', 0)-1:04X} "
      f"({(pool.get('FREE_POOL_END', 0)-pool.get('FREE_POOL', 0))//1024}K; budget 85 pages); "
      f"Memory manager $9500-${(mm or 0x9500)-1:04X} ({0x9800-(mm or 0x9800)} bytes free); "
      f"Kernal: low $9800-${lo-1:04X} ({0xBFE0-lo} bytes free below $BFE0), "
      f"high $C000-${hi_end-1:04X} ({(0xFEEE if vec is not None else 0xFF00)-hi_end} bytes free below "
      f"{'$FEEE' if vec is not None else '$FF00'}), "
      f"reset pad at ${pad:04X}")
