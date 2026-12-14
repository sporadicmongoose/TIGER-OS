#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_vcc.py - TIGER's floppy driver against VCC's FD-502 model
(tools/vccfdc.py; 0.654, 2026-11-17: TIGER never booted in VCC).
Reads and writes through the Kernal's jump table, as tools/test_disk.py
does with the WD1793 model, with test_disk's harness and VCC's controller.

Usage: test_vcc.py [KERNAL.IMG]   (default build/coco2/kernal.img)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
if len(sys.argv) > 1:
    os.environ["TIGER_KIMG"] = sys.argv[1]
import test_disk as td                      # noqa: E402
from vccfdc import VccFD502                 # noqa: E402

if os.environ.get("TIGER_KIMG"):
    td.IMAGE = open(os.environ["TIGER_KIMG"], "rb").read()
td.WD1793 = VccFD502


def main():
    fails = []

    def check(name, ok, detail=""):
        print("  %-52s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
        if not ok:
            fails.append(name)

    for nmi in (False, True):
        print("VCC FD-502, %s" % ("its NMI at each command's end" if nmi
                                  else "no NMI"))
        bus = td.Bus(nmi=nmi)
        for t, s in ((34, 1), (0, 18), (17, 5), (20, 3)):
            gt, gs = td.phys_to_geos(t, s)
            bus, cpu = td.call("ReadBlock", bus=bus, track=gt, sector=gs,
                               buf=td.BUF)
            check("ReadBlock track %d sector %d" % (t, s),
                  td.err(cpu) is None and
                  td.buf_at(bus, td.BUF) == td.sector_of(td.PRISTINE, t, s),
                  "error %s, %s" % (td.err(cpu), bus.fdc.summary()))
        gt, gs = td.phys_to_geos(20, 3)
        bus, cpu = td.call("WriteBlock", bus=bus, track=gt, sector=gs,
                           buf=td.BUF, mem={td.BUF: td.PATTERN})
        check("WriteBlock track 20 sector 3", td.err(cpu) is None and
              td.sector_of(bus.disk, 20, 3) == td.PATTERN,
              "error %s, %s" % (td.err(cpu), bus.fdc.summary()))
        bus, cpu = td.call("ReadBlock", bus=bus, track=gt, sector=gs,
                           buf=td.BUF2)
        check("and read back", td.err(cpu) is None and
              td.buf_at(bus, td.BUF2) == td.PATTERN, td.err(cpu))
        check("no Lost Data from VCC's time-out", bus.fdc.lost_events == 0,
              bus.fdc.summary())
        print("    " + bus.fdc.summary())
    print("FAILED: " + ", ".join(fails) if fails
          else "all VCC FD-502 tests passed")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
