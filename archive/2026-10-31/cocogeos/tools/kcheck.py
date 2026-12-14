#!/usr/bin/env python3
"""kcheck.py LISTING - check the Kernal's two parts around the $BFE0 bus hole:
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
print(f"Kernal: low $9800-${lo-1:04X} ({0xBFE0-lo} bytes free below $BFE0), "
      f"high $C000-${end-1:04X} ({0xFF00-end} bytes free below $FF00), "
      f"reset pad at ${pad:04X}")
