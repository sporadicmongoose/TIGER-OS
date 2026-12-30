#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_stem.py - the check of kernal/stem.txt (tools/kpart.py) says yes to the
Kernal as it is, and no to each thing it is there for. Run after make."""
import copy
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kpart                                            # noqa: E402

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
real = open(kpart.K, errors="replace").read()
TMP = "build/coco2/test_stem.lst"


def run(lst=real, lists=None):
    open(TMP, "w").write(lst)
    kpart.K = TMP
    try:
        return kpart.check(lists, quiet=True)
    finally:
        os.remove(TMP)


assert not run(), run()

# a routine of 60 bytes more in the main loop's file, called by nobody of the stem
last = [l for l in real.splitlines() if re.match(r"^[0-9A-F]{4} \S+ *\( *mainloop\.asm\)", l)][-1]
head = last[:last.index("mainloop.asm")] + "mainloop.asm):09999 "
head = "FFF0 " + "12" * 60 + head[head.index("("):].rjust(0)
extra = head.replace("12(", "12     (") + "new_thing       fill    $12,60\n"
bad = run(real + extra)
assert len(bad) == 1 and "mainloop.asm" in bad[0], bad

# a new file with code of its own
bad = run(real + extra.replace("mainloop.asm", "newfile.asm"))
assert len(bad) == 1 and "newfile.asm" in bad[0], bad

# a name that is gone
l = copy.deepcopy(kpart.LISTS)
l["stem"]["no_such_label"] = "?"
assert any("no_such_label" in b for b in run(lists=l))

# the stem grown over its limit
l = copy.deepcopy(kpart.LISTS)
l["at-most"]["stem"] = "1000"
assert any("'stem'" in b for b in run(lists=l))

# a driver behind the Kernal: no longer than what apps/kpart2.asm leaves it
top = int(re.search(r"^DRV_MAX\s+equ\s+(\d+)", open("include/drvif.inc").read(), re.M)[1])
long_ = [f for f in glob.glob("build/coco2/*.drv") if os.path.getsize(f) > top]
assert not long_, long_
print("stem: ok")
