#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""gb2tbas.py - export a geoBASIC program from a .D64 image to plain-text .BAS
for TigerBASIC's LOAD command.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gblist


def main():
    if len(sys.argv) != 4:
        print("Usage: gb2tbas.py IMAGE.D64 PROGNAME OUT.BAS", file=sys.stderr)
        sys.exit(2)
    img_path, prog_name, out_path = sys.argv[1:4]
    d = gblist.D64(img_path)
    e = d.find(prog_name)
    if not e:
        sys.exit(f"Program not found in {img_path}: {prog_name}")
    recs = d.records(e)
    if len(recs) <= 13 or not recs[13]:
        sys.exit(f"No program record (13) in {prog_name}")
    lines = gblist.listing(recs[13])
    out = []
    for ln in lines:
        s = ln.rstrip("\r\n").strip()
        if not s:
            continue
        # Skip bare line numbers with no code
        parts = s.split(None, 1)
        if len(parts) < 2 and parts[0].isdigit():
            continue
        out.append(s)
    with open(out_path, "wb") as f:
        f.write(("\r".join(out) + "\r").encode("ascii", errors="replace"))


if __name__ == "__main__":
    main()
