#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mksdk.py - the SDK (sdk/) packed for people who write programs.

Usage: mksdk.py BUILD OUT.zip

The kit is sdk/ as it stands, the public headers (HEADERS, and the two the
build makes: geosapi.inc and geosvars.inc), tigerpub.inc (mkpub.py), the libraries a program includes (LIBRARIES), mkmod.py, a list of the calls
made from the jump tables (docs/calls.md) and the licences. It is built from
the same files the system is, so it cannot fall behind them.
"""
import os
import re
import sys
import zipfile

import mkpub

HERE = os.path.dirname(os.path.abspath(__file__))
TOP = os.path.dirname(HERE)
HEADERS = ["geosregs", "geosconst", "module", "displib", "draw", "tty", "file", "clip", "winlib",
           "uilib", "scroll",
           "iolib", "devtab", "drvif", "mathlib", "fontlib", "soundlib", "sprites"]
# (2026-12-27) source a program includes: it becomes part of the program
LIBRARIES = ["linmem.asm", "clipstub.asm", "scrlib.asm"]
DOCS = ["drop-down-lists.md", "scrolling.md"]
LICENCES = ["LGPL-2.1-or-later.txt", "GPL-2.0-or-later.txt", "CC0-1.0.txt", "CC-BY-SA-4.0.txt",
            "LicenseRef-TIGER-program-exception.txt",
            "LicenseRef-TIGER-static-linking-exception.txt"]
SKIP = (".mod", ".raw", ".lst", ".dsk", ".vhd", ".pyc")
STAMP = (2026, 1, 1, 0, 0, 0)           # fixed: two builds give the same zip


def version():
    t = open(os.path.join(TOP, "include", "version.inc")).read()
    return re.search(r'VER_TIGER\s+macro\s+fcc\s+"([\d.]+)"', t).group(1)


# (2026-12-23) GEOS 128 calls TIGER does not plan to have. Their places in the
# jump table stay, and answer NOT_AVAILABLE
UNLISTED = {"SetNewMode", "NormalizeX", "AccessCache", "SetColorMode",
            "ColorCard", "ColorRectangle"}


def calls(build):
    """docs/calls.md, from geosapi.inc and the jump tables"""
    undone = set()
    for f in ("geosjt.inc", "tigerjt.inc"):
        undone |= {l.split()[0] for l in open(os.path.join(build, f)) if "k_unimpl" in l}
    geos, own = [], []
    for l in open(os.path.join(build, "geosapi.inc")):
        m = re.match(r"(\w+)\s+equ\s+(\$[0-9A-F]{4})(?:\s+; C64 (\$[0-9A-F]{4}))?", l)
        if m and not m.group(1).startswith("JT_") and m.group(1) not in UNLISTED:
            (geos if m.group(3) else own).append(m.groups())
    out = ["# TIGER %s: the calls" % version(), "",
           "Call each by name (`jsr DoDlgBox`), never by address. What each one takes and",
           "returns is in Part 4 of the TIGER manual. *Not yet* means TIGER answers with",
           "carry set and X = `NOT_AVAILABLE`.", "",
           "## GEOS's calls", "", "| Call | TIGER | C64 GEOS | |", "|---|---|---|---|"]
    out += ["| %s | %s | %s | %s |" % (n, a, c, "not yet" if n in undone else "")
            for n, a, c in geos]
    out += ["", "## TIGER's own", "", "| Call | TIGER | |", "|---|---|---|"]
    out += ["| %s | %s | %s |" % (n, a, "not yet" if n in undone else "") for n, a, _ in own]
    return "\n".join(out) + "\n"


def main():
    build, out = sys.argv[1:3]
    root = "tiger-sdk-" + version()
    files = {}
    sdk = os.path.join(TOP, "sdk")
    for d, _, names in os.walk(sdk):
        for n in names:
            p = os.path.join(d, n)
            if not n.endswith(SKIP) and "__pycache__" not in d:
                files[os.path.relpath(p, sdk)] = open(p, "rb").read()
    for h in HEADERS:
        files["include/%s.inc" % h] = open(os.path.join(TOP, "include", h + ".inc"), "rb").read()
    for h in ("geosapi", "geosvars"):
        files["include/%s.inc" % h] = open(os.path.join(build, h + ".inc"), "rb").read()
    files["include/tigerpub.inc"] = mkpub.text().encode()
    for t in ("mkmod.py", "sim6809.py"):
        files["tools/" + t] = open(os.path.join(HERE, t), "rb").read()
    for h in LIBRARIES:
        files["include/" + h] = open(os.path.join(TOP, "apps", h), "rb").read()
    files["docs/calls.md"] = calls(build).encode()
    for d in DOCS:
        files["docs/" + d] = open(os.path.join(TOP, "docs", d), "rb").read()
    files["VERSION"] = (version() + "\n").encode()
    for l in LICENCES:
        files["LICENSES/" + l] = open(os.path.join(TOP, "..", "LICENSES", l), "rb").read()
    readme = ("TIGER SDK %s\r\n\r\nEverything needed to write programs for TIGER on a PC.\r\n"
              "Unpack it anywhere, then read %s/README.md.\r\n\r\n"
              "https://github.com/sporadicmongoose/TIGER-OS\r\n" % (version(), root))
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        files = {root + "/" + n.replace(os.sep, "/"): d for n, d in files.items()}
        files["README.TXT"] = readme.encode()
        for n in sorted(files):
            i = zipfile.ZipInfo(n, STAMP)
            i.compress_type = zipfile.ZIP_DEFLATED
            i.external_attr = 0o644 << 16
            z.writestr(i, files[n])
    print("%s: %d files, %d bytes" % (out, len(files), os.path.getsize(out)))


if __name__ == "__main__":
    main()
