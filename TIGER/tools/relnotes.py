#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Write each version's "What's new" notes into its release folder.

Reads docs/release-notes/whatsnew.md, splits it at its "### 0.7xx" headings
and writes releases/0.7xx/WHATSNEW.md for every release folder that exists.
Run it from anywhere inside the repository; run it again after the page changes.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SRC = ROOT / "TIGER/docs/release-notes/whatsnew.md"
LICENCE = ("This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 "
           "International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).")


def sections():
    out, cur = {}, None
    for line in SRC.read_text().splitlines():
        m = re.match(r"### (0\.\d{3})\b(.*)", line)
        if m:
            cur = m.group(1)
            out[cur] = [m.group(1) + m.group(2)]
            continue
        if line.startswith("## ") or line.startswith("This page is licensed"):
            cur = None
        if cur:
            out[cur].append(line)
    return {k: "\n".join(v[1:]).strip() + "\n" for k, v in out.items()}, \
           {k: v[0] for k, v in out.items()}


def main():
    body, head = sections()
    for ver in sorted(body):
        folder = ROOT / "releases" / ver
        if not folder.is_dir():
            print(f"no release folder for {ver}")
            continue
        (folder / "WHATSNEW.md").write_text(
            f"# What's new in TIGER {head[ver]}\n\n{body[ver]}\n{LICENCE}\n")
        print(f"wrote releases/{ver}/WHATSNEW.md")


main()
