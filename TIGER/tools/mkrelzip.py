#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkrelzip.py ZIP VERSION (FILE NAME83 DESCRIPTION)... - the release zip
(0.717; 2026-12-07: the CoCo SDC reads 8.3 names only). Each file
goes in under its 8.3 name; README.TXT lists them with what they are."""
import sys
import zipfile

out, ver, rest = sys.argv[1], sys.argv[2], sys.argv[3:]
items = [rest[i:i + 3] for i in range(0, len(rest), 3)]
for _, n, _ in items:
    base, _, ext = n.partition(".")
    if len(base) > 8 or len(ext) > 3 or n != n.upper():
        sys.exit("mkrelzip: %s is not an 8.3 name" % n)
lines = ["TIGER %s" % ver, "",
         "File names are 8.3 (the CoCo SDC reads no longer names).", ""]
lines += ["%-13s %s" % (n, d) for _, n, d in items]
lines += ["", "Files beginning with TW in System are parts of TigerWRITE.",
          "Do not delete, rename or move them."]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("README.TXT", "\r\n".join(lines) + "\r\n")
    for f, n, _ in items:
        z.write(f, n)
print("\n".join(lines))
