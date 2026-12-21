#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""Write each release folder's WHATSNEW.md and FIXES.md.

Reads docs/release-notes/whatsnew.md, splits it at its "### 0.7xx" headings
and, inside each version, at its "#### Added", "#### Changed", "#### Fixed"
and "#### Known issue" headings. A release folder (releases/0.NNN/) covers
every version after the folder before it, up to its own number:
- WHATSNEW.md: each version's Added, Changed and Known issue lists;
- FIXES.md: each version's Fixed list ("No fixes" if there were none).
(2026-12-21: FIXES.md added; a folder covers the versions since the last.)
Run it from anywhere inside the repository; run it again after the page changes.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SRC = ROOT / "TIGER/docs/release-notes/whatsnew.md"
LICENCE = ("This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 "
           "International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).")


def versions():
    """{"0.7xx": (heading, {part: [lines]})}"""
    out, cur, part = {}, None, None
    for line in SRC.read_text().splitlines():
        m = re.match(r"### (0\.\d{3})\b(.*)", line)
        if m:
            cur, part = m.group(1), "Changed"
            out[cur] = (m.group(1) + m.group(2), {})
            continue
        if line.startswith("## ") or line.startswith("This page is licensed"):
            cur = None
            continue
        if not cur:
            continue
        m = re.match(r"#### (.+)", line)
        if m:
            part = m.group(1).strip()
            continue
        if line.strip():
            out[cur][1].setdefault(part, []).append(line)
    return out


def page(title, vers, notes, parts, empty):
    body = [f"# {title}", ""]
    if len(vers) > 1:
        body += [f"This release covers {vers[-1]} to {vers[0]}.", ""]
    for v in vers:
        head, p = notes[v]
        body += [f"## {head}", ""]
        got = False
        for name in parts:
            if p.get(name):
                if len(parts) > 1:
                    body += [f"### {name}", ""]
                body += p[name] + [""]
                got = True
        if not got:
            body += [empty, ""]
    body += [LICENCE, ""]
    return "\n".join(body)


def main():
    notes = versions()
    folders = sorted(d.name for d in (ROOT / "releases").iterdir()
                     if d.is_dir() and re.fullmatch(r"0\.\d{3}", d.name))
    prev = None
    for f in folders:
        vers = sorted((v for v in notes if (prev is None or v > prev) and v <= f), reverse=True)
        prev = f
        if not vers:
            print(f"no notes for releases/{f}")
            continue
        d = ROOT / "releases" / f
        (d / "WHATSNEW.md").write_text(page(f"What's new in TIGER {f}", vers, notes,
                                            ["Added", "Changed", "Known issue"],
                                            "Fixes only (see FIXES.md)."))
        (d / "FIXES.md").write_text(page(f"Fixes in TIGER {f}", vers, notes, ["Fixed"],
                                         "No fixes."))
        print(f"wrote releases/{f}/WHATSNEW.md and FIXES.md ({len(vers)} version(s))")


main()
