#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""relcheck.py - no test program on a release image (2026-12-23).

Usage: relcheck.py Makefile IMAGE-or-ZIP...  (a .zip: its images are checked)

The test programs are the names in the Makefile's TESTAPPS (the in-house
test disk's). Every folder of every image is walked; a file of one of those
names, or any name ending in " Test" but Print Test (Settings' printer test
page, a feature), fails the release. Images that aren't plain TIGER volumes
(the MOOH SD image is the hard drive image again) are skipped.
"""
import os
import re
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sdk", "tools"))
import tigerdisk                                        # noqa: E402

KEEP = {"Print Test"}


def test_names(makefile):
    text = open(makefile).read().replace("\\\n", " ")
    m = re.search(r"^TESTAPPS\s*:=(.*)$", text, re.M)
    names = set(re.findall(r'--(?:app|da|util|panel)\s+"([^"=]+)=', m.group(1))) if m else set()
    names |= set(re.findall(r'--file\s+"[A-Z]+:([^"=]+)=', m.group(1))) if m else set()
    return names


def walk(v, fd, path, out, depth=0):
    for _, name, f in v.entries(fd):
        if name in (".", ".."):
            continue
        if v.sec(f)[0] & 0x80:
            if depth < 8:
                walk(v, f, path + "/" + name, out, depth + 1)
        else:
            out.append((path + "/" + name, name))


def main():
    banned = test_names(sys.argv[1])
    bad = []
    imgs, tmp = [], tempfile.mkdtemp(prefix="relcheck")
    for a in sys.argv[2:]:
        if a.lower().endswith(".zip"):
            with zipfile.ZipFile(a) as z:
                for n in z.namelist():
                    if n.upper().endswith((".DSK", ".VHD", ".IMG")):
                        imgs.append(z.extract(n, os.path.join(tmp, os.path.basename(a))))
        else:
            imgs.append(a)
    for img in imgs:
        try:
            v = tigerdisk.Volume(img)
        except SystemExit:
            continue
        files = []
        walk(v, v.root, "", files)
        for path, name in files:
            if name not in KEEP and (name in banned or name.endswith(" Test")):
                bad.append("%s: %s" % (os.path.basename(img), path))
    for b in bad:
        print("relcheck: a test program on a release image:", b)
    if bad:
        sys.exit(1)
    print("relcheck: %d images, no test programs" % len(imgs))


if __name__ == "__main__":
    main()
