#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_barstyle.py - task bar or menu bar (include/barstyle.inc), in XRoar
from a HyFS hard drive that starts Window Test (2026-12-30): barStyle by the
machine and by the user's choice in TIGER Prefs, the same in the registry, and
the bar's rows kept or not. From TIGER/, after make. A minute or two each.
  tools/check_barstyle.py [stock|mooh|coco3] ... [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
STYLE, ROWS, ASK = 0x8ECE, 0x8EFD, 0x91FF
# the choice (TIGER Prefs 46): barStyle, the bar's rows over Window Test
CASES = {"none": (0, None, 13), "menu": (0x40, 0, 0), "task": (0x80, 2, 13)}


def keys(r):
    """the registry's keys and values"""
    out = {}
    for k in range(len(r) // 256):
        b, i = r[k * 256:k * 256 + 256], (8 if k == 0 else 0)
        while i < 254 and b[i]:
            j = b.index(0, i)
            out[b[i:j].decode("latin-1")] = b[j + 2:j + 2 + b[j + 1]]
            i = j + 2 + b[j + 1]
    return out


def one(m, c):
    pref, style, rows = CASES[c]
    if style is None:
        style = 1 if m == "stock" else 2
    if m == "stock" and style == 2:             # (no room for it on the deskTop there yet)
        style = 1
    t = tempfile.mkdtemp(prefix="bar")
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", B + "system.dsk", "--apps",
                    B + "tigertest.dsk", "--drives", "1,0,0,0", t + "/h.vhd"], check=True, stdout=subprocess.DEVNULL)
    v = hyfs.Volume(bytearray(open(t + "/h.vhd", "rb").read()))
    v.put("/Autostart", b"Window Test\r")
    open(t + "/h.vhd", "wb").write(v.img)
    d = bytearray(open(B + "tigerhdlaunch720.dsk", "rb").read())
    h = bytearray(open(t + "/h.vhd", "rb").read())
    for i in (d, h):                                    # TIGER Prefs on both, as Settings saves them
        at = [k for k in range(len(i) % 256, len(i), 256) if i[k:k + 2] == b"T\2" and i[k + 2] in (1, 2, 3, 4)]
        assert len(at) == 1, "TIGER Prefs: %s" % at
        i[at[0] + 46] |= pref
    open(t + "/t.dsk", "wb").write(d)
    open(t + "/h.vhd", "wb").write(h)
    open(t + "/s", "w").write("at 130 type AL\nat 134 key enter\nat 165 key enter\nat 190 key enter\n"
                              "at 290 shot %s/w\nat 291 ram %s/r\nend 293\n" % (t, t))
    subprocess.run([sys.executable, "tools/xrdev.py", t + "/t.dsk", t + "/s", "--keep"] + M[m], check=True,
                   env=dict(os.environ, IDEHD=t + "/h.vhd"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r = open(t + "/r", "rb").read()
    r = r[-65536:]
    k = keys(bytes(hyfs.Volume(bytearray(open(t + "/h.vhd", "rb").read())).get("/System/TIGER Registry")))
    bad = []
    if r[STYLE] != style:
        bad.append("barStyle %d, wanted %d" % (r[STYLE], style))
    if r[ASK] & 0xC0 != pref:
        bad.append("the choice is $%02X" % r[ASK])
    if k.get("Taskbar/Style") != bytes([style]):
        bad.append("the registry has %s" % k.get("Taskbar/Style"))
    if r[ROWS] != rows:
        bad.append("%d rows for the bar, wanted %d" % (r[ROWS], rows))
    for f in (t + "/w1", t + "/w"):
        if SH and os.path.exists(f):
            shutil.copy(f, "%s/%s-%s.png" % (SH, m, c))
    shutil.rmtree(t)
    print("check_barstyle: %-6s %-5s %s" % (m, c, "; ".join(bad) or "ok"), flush=True)
    return bool(bad)


sys.exit(any([one(m, c) for m in [a for a in sys.argv[1:] if a in M] or M for c in CASES]))
