#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_volume.py - the master volume on Settings > Sound, in XRoar from a
HyFS hard drive (2026-12-30): each of its buttons in effect at once, "Off"
keeping the volume, Cancel putting the old one back, OK keeping it in TIGER
Prefs and the registry beside the voice, and the next start having it. The
page is the device's own (drivers/sndfull.asm): another device chosen, its slot
on its second page, Cancel and OK.
From TIGER/, after make. About four minutes a machine.
  tools/check_volume.py [stock|mooh|coco3|coco3-128] ... [--shots DIR]"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
M = {"stock": [], "mooh": ["--mooh"], "coco3": ["--machine", "coco3"],
     "coco3-128": ["--machine", "coco3", "--", "-ram", "128"]}
CFG = 0x84A1
OK, CANCEL, SOUND = (226, 182), (178, 182), (28, 68)
PLAY, GMC, TAB2, SLOT2 = (200, 91), (170, 141), (126, 76), (92, 122)  # "Play on:", its fourth, the page's second tab
subprocess.run(["make", "-s", B + "tigerhy.vhd", B + "thistle.dsk"], check=True, stdout=subprocess.DEVNULL)


def button(n): return (155 + 16 * n, 117)               # 0 Off .. 5 Loud


def cfg(f):
    """sndCfg in a RAM dump (a Color Computer 3's: the block at $8000)"""
    r = open(f, "rb").read()
    a = CFG if len(r) == 65536 else len(r) - 65536 + CFG
    return tuple(r[a:a + 4])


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


def lit(t, q):
    """the volume's radio buttons that are on (a dot in the middle)"""
    f = [p for p in (t + "/" + q + "1.png", t + "/" + q + ".png", t + "/" + q + ".png1") if os.path.exists(p)][0]
    i = Image.open(f).convert("L")
    w, h = i.size
    x0, y0 = (64, 48)
    if h != 480:
        i = i.resize((640, 480))
    r = []
    for n in range(6):
        x, y = x0 + 2 * (button(n)[0]), y0 + 2 * (button(n)[1])
        c = [i.getpixel((x + a, y + b)) for a in range(-14, 16) for b in range(-12, 12)]
        r.append(sum(1 for z in c if z < 100))
    return [n for n in range(6) if r[n] > min(r) + 20]


def run(m, t, steps, first, late=0):
    """steps: (what, a place to click or a name to dump the RAM to)"""
    s = ["at 95 type AL", "at 99 key enter", "at 125 key enter", "at 150 key enter"] if first else ["at 110 key enter", "at 140 key enter"]
    n = (225 if first else 200) + late           # (a restart asks for the date)

    def click(x, y, n):
        return ["at %.2f point %d %d" % (n + d, x, y) for d in (0, .25, .29)] + ["at %.2f click" % (n + .3)]
    for q in steps:
        if q == "settings":
            s += (click(8, 5, n) + click(10, 50, n + 9) if m == "stock" else click(8, 186, n) + click(40, 114, n + 9)) + click(*SOUND, n + 38)
            n += 70
        elif isinstance(q, tuple):
            s += click(*q, n)
            n += 30 if q in (OK, CANCEL) else 12 if q in (GMC, SLOT2) else 6
        else:
            s += ["at %g ram %s/%s" % (n, t, q), "at %g shot %s/%s.png" % (n, t, q)]
            n += 2
    open(t + "/s", "w").write("\n".join(s + ["end %g" % n, ""]))
    subprocess.run([sys.executable, "tools/xrdev.py", t + "/t.dsk", t + "/s", "--keep"] + M[m], check=True,
                   env=dict(os.environ, IDEHD=t + "/h.vhd"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def one(m):
    t = tempfile.mkdtemp(prefix="vol")
    shutil.copy(B + "thistle.dsk", t + "/t.dsk")
    for steps, name, good in ((["desk", "settings", button(0), "off", button(3), "three", CANCEL, "cancel"], "three", (0, 0, 0, 80)),
                              (["settings", button(2), button(0), OK, "kept"], "kept", (0, 0, 0x80, 120))):
        for late in (0, 4.13, 7.27, 2.4):       # (a poked pointer's click is missed now and then: tried again)
            shutil.copy(B + "tigerhy.vhd", t + "/h.vhd")
            run(m, t, steps, True, late)
            if cfg(t + "/" + name) == good:
                break
    for late in (0, 4, 7, 2.4):
        run(m, t, ["again", "settings", "page"], False, late)
        if lit(t, "page") == [0]:
            break
    for steps, name, good in ((["settings", PLAY, GMC, "gmc", TAB2, SLOT2, "slot", CANCEL, "back"], "slot", (3, 2, 0x80, 120)),
                              (["settings", PLAY, GMC, "gmc2", TAB2, SLOT2, OK, "gmcok"], "gmcok", (3, 2, 0x80, 120))):
        for late in (0, 4.13, 7.27, 2.4):
            run(m, t, steps, False, late)
            if cfg(t + "/" + name) == good:
                break
    got = {k: cfg(t + "/" + k) for k in ("gmc", "slot", "back", "gmcok", "desk", "off", "three", "cancel", "kept", "again", "page")}
    want = {"gmc": (3, 0, 0x80, 120), "slot": (3, 2, 0x80, 120), "back": (0, 0, 0x80, 120), "gmcok": (3, 2, 0x80, 120),
            "desk": (0, 0, 0, 0), "off": (0, 0, 0x80, 0), "three": (0, 0, 0, 80), "cancel": (0, 0, 0, 0),
            "kept": (0, 0, 0x80, 120), "again": (0, 0, 0x80, 120), "page": (0, 0, 0x80, 120)}
    bad = ["%s: %s, wanted %s" % (k, got[k], want[k]) for k in want if got[k] != want[k]]
    for q, b in (("off", 0), ("three", 3), ("page", 0)):    # the buttons as they are seen
        on = lit(t, q)
        if on != [b]:
            bad.append("%s: the page has buttons %s on, not %d" % (q, on, b))
    v = hyfs.Volume(bytearray(open(t + "/h.vhd", "rb").read()))
    bad += list(v.check())
    k = keys(bytes(v.get("/System/TIGER Registry")))
    if k.get("Speech/Voice") != b"\x80\x78":
        bad.append("the registry has %s" % k.get("Speech/Voice"))
    if SH:
        for q in got:
            for f in (t + "/" + q + ".png", t + "/" + q + "1.png"):
                if os.path.exists(f):
                    shutil.copy(f, "%s/%s-%s.png" % (SH, m, q))
    shutil.rmtree(t)
    print("check_volume: %-6s %s" % (m, "; ".join(bad) or "ok"), flush=True)
    return bool(bad)


sys.exit(any([one(m) for m in [a for a in sys.argv[1:] if a in M] or M]))
