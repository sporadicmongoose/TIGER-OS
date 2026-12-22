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
(2026-12-22: versions are MAJOR.MINOR.REVISION from 0.8.1 on, each series
in a folder of its own: releases/0.8/0.8.1/. The old 0.NNN numbers sort as
0.N.NN, so 0.798 is before 0.800 = 0.8.0 and 0.8.1.)
Run it from anywhere inside the repository; run it again after the page changes.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SRC = ROOT / "TIGER/docs/release-notes/whatsnew.md"
LICENCE = ("This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 "
           "International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).")


VER_RE = r"0\.\d{3}|\d+\.\d+\.\d+"


def vkey(v):
    """a version's place in order: 0.798 -> (0, 7, 98), 0.8.1 -> (0, 8, 1)"""
    p = v.split(".")
    if len(p) == 2:
        n = int(p[1])
        return (int(p[0]), n // 100, n % 100)
    return tuple(int(x) for x in p)


def versions():
    """{"0.7xx": (heading, {part: [lines]})}"""
    out, cur, part = {}, None, None
    for line in SRC.read_text().splitlines():
        m = re.match(r"### (" + VER_RE + r")\b(.*)", line)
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
    found = {}                          # version -> its folder
    for d in (ROOT / "releases").iterdir():
        if not d.is_dir():
            continue
        if re.fullmatch(r"0\.\d{3}", d.name):
            found[d.name] = d
        elif re.fullmatch(r"\d+\.\d+", d.name):      # a series' folder
            for e in d.iterdir():
                if e.is_dir() and re.fullmatch(r"\d+\.\d+\.\d+", e.name):
                    found[e.name] = e
    folders = sorted(found, key=vkey)
    prev = None
    for f in folders:
        vers = sorted((v for v in notes if (prev is None or vkey(v) > vkey(prev)) and vkey(v) <= vkey(f)),
                      key=vkey, reverse=True)
        prev = f
        if not vers:
            print(f"no notes for {found[f].relative_to(ROOT)}")
            continue
        d = found[f]
        (d / "WHATSNEW.md").write_text(page(f"What's new in TIGER {f}", vers, notes,
                                            ["Added", "Changed", "Known issue"],
                                            "Fixes only (see FIXES.md)."))
        (d / "FIXES.md").write_text(page(f"Fixes in TIGER {f}", vers, notes, ["Fixed"],
                                         "No fixes."))
        print(f"wrote {found[f].relative_to(ROOT)}/WHATSNEW.md and FIXES.md ({len(vers)} version(s))")


main()
