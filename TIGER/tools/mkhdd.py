#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkhdd.py - a TIGER hard drive image (0.545): an RBF volume on an IDE drive.

The drive keeps one 256-byte sector in each 512-byte IDE sector (drivers/
ide.asm); the image holds just those 256-byte halves, one after another,
which is XRoar's .vhd format (-load-hd0 FILE.vhd with the "ide" cartridge)
and what a compact-flash card's sectors hold when a CoCo tool writes it.
An LSN is 16 bits in the Kernal, so a volume is at most 65,536 sectors
(16MB); the default is 15MB.

The volume: the folders a TIGER disk has (Applications, USER, .Trash) and a
swap file (2026-11-09: with a hard drive, its swap file is the
only one used, at any size). It is not a boot disk: the floppy (or
DriveWire) boots, and the hard drive is drive C or D, its driver loaded
from System (Settings > Drives sets the drive's kind; mkdsk.py --drives
for a test disk).

(0.546) --system DISK copies a TIGER disk's System and Applications folders
onto it (an install, as Settings will do later), so TIGER runs from the hard
drive and the floppy only launches it; --drives N,B,C,D sets the copied TIGER
Prefs' drives as the launch disk's (the hard drive's kind among them, or
TIGER would find no hard drive in its own settings).

(0.694; 2026-11-22) --boot BOOT.BIN --kernal KERNAL.IMG make it a
boot disk too: on the CoCo SDC, the image in drive 0 and DOS typed, TIGER
starts from it with no floppy. SDC-DOS reads track 34 of drive 0; an image
not a floppy's size is a hard drive to the SDC, its sectors one after
another (18 a track, one side), so track 34 is LSN 612. The loader there
(boot/boot.asm -DSDCBOOT) reads the rest by LSN in the SDC's command mode,
and the Kernal's boot driver is the SDC's (drivers/sdc.asm -DSDCBOOT, drive
A its drive 0 while TIGER starts; 0.695: Drivers then letters it C, the hard
drive, as a launch floppy's hard drive is). The track is written at LSN 1224 as well (track 34 of a
double-sided image, as XRoar's SDC lays any large .dsk out), both reserved;
--bootdrives N,B,C,D the copied TIGER Prefs' drives then (TIGER started from
the hard drive; launched from a floppy, the launch disk's drives are kept).

Usage: mkhdd.py [--mb 15] [--swap 1024] [--name "Hard Disk"]
                [--system DISK.dsk --drives N,B,C,D]
                [--boot BOOT.BIN --kernal KERNAL.IMG] OUT.vhd
"""
import argparse
import datetime
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkrbf                                            # noqa: E402
import mkdsk                                            # noqa: E402

SPT = 18


def tree(disk, lsn):
    """a folder of an RBF disk as mkrbf's items: (name, data) and
    (name, [items])"""
    items = []
    for nm, fd in disk.dir(lsn):
        if disk.fd(fd)["att"] & 0x80:
            items.append((nm, tree(disk, fd)))
        else:
            items.append((nm, disk.read(fd)[0]))
    return items


def merge(items, more):
    """more's files and folders into items, but for those it has; a folder
    both have (2026-12-31: System/Examples, System/Libraries) is gone into"""
    have = {nm: it for nm, it in items}
    for nm, it in more:
        if nm not in have:
            items.append((nm, it))
        elif isinstance(it, list) and isinstance(have[nm], list):
            merge(have[nm], it)


BOOT_TRACKS = (34, 68)          # (0.694) LSN 612 (the SDC), 1224 (XRoar)
ANY_TRACK = 70                  # (2026-12-27) LSN 1260: every other drive's,
                                #   where DD.BT points (Thistle reads it there)


class HyImage:
    """(2026-12-26) the same volume as HyFS (docs/hyfs.md): the folders and
    files mkrbf would get, through tools/hyfs.py; no swap file (memory is
    backed by temporary files, made at run time: docs/hyfs.md). The
    files' bytes are copied as they are (their GEOS headers are in them), as
    the RBF image has them, so TIGER reads them the same through the view."""
    def __init__(self, sectors, name, banks=b"", pool=0):
        import hyfs
        self.hyfs = hyfs
        self.img = bytearray()
        self.when = hyfs.fmt_time((2026, 1, 1, 0, 0, 0))
        self.v = hyfs.format_partition(self.img, sectors, hyfs.BANKS + pool // 8 if banks or pool else 0, name=name.encode(), when=self.when)
        for k in range((len(banks) + 8191) // 8192):    # (2026-12-29) the Kernal's banks
            self.v.bank(k, banks[k * 8192:k * 8192 + 8192])

    def _file(self, fa, nm, data):
        """a file in the folder at fa by its name alone (names may hold "/":
        I/O Library), as hyfs.Volume.put makes one"""
        v = self.v
        da = v.new_desc(self.hyfs.K_FILE, fa, self.when, 0,       # (the registry: protected)
                        perms=0o440 if nm in ("TIGER Registry", "Clipboard") else 0o640)
        v.write_record(da, 0, data, b"\0\0\0\0", sync=False)
        size = len(data)
        v._add(fa, nm.encode("latin-1"), da, self.hyfs.K_FILE, 0, size)

    def _put(self, path, items):
        self.v.makedirs(path, self.when)
        fa = self.v.walk(path)
        for nm, it in items:
            if isinstance(it, list):
                self._put(path.rstrip("/") + "/" + nm, it)
            else:
                self._file(fa, nm, bytes(it))

    def add_dir(self, name, items):
        self._put("/" + name, items)

    def add_file(self, name, data):
        if name == mkdsk.SWAP_NAME:     # (2026-12-26) no swap on HyFS: memory
            return                      #   is backed by temporary files
        self._file(self.v.root, name, bytes(data))

    def start_file(self, track, body):
        """(2026-12-27) .KERNAL (tools/mkhystart.py), in one piece from sector
        612 (track 34 of 18: Thistle, SDC-DOS's and HDB-DOS's DOS look there)"""
        v, data = self.v, track + body
        c, n = BOOT_TRACKS[0] * SPT - v.z_start, len(data) // 256
        if any(v.used(c + i) for i in range(n)):
            sys.exit("mkhdd --hystart: sectors 612 on are not free")
        v._mark(c, n, True)
        for i in range(n):
            v.wr(v.c_lsn(c + i), data[i * 256:i * 256 + 256])
        da = v.new_desc(self.hyfs.K_FILE, v.root, self.when, 0, perms=0o640)
        v._set_extents(da, 0, [(c, n)], len(data), b"\0\0\0\0")
        v._add(v.root, mkdsk.KERNAL_NAME.encode(), da, self.hyfs.K_FILE, 0, len(data))

    def finish(self):
        p = self.v.check()
        if p:
            sys.exit("mkhdd --hyfs: " + "; ".join(p))
        return bytes(self.img)


def build(mb=15, swap_k=1024, name="Hard Disk", system=None, drives=None,
          boot=None, kernal=None, bootdrv=None, mouse=False, apps=None, hy=False,
          anytrack=None, hystart=None, banks=b"", pool=0):
    total = min(mb * 4096, 65536)                       # 256-byte sectors
    tracks = total // SPT                               # (RBF's tracks: the
    if hy:                              # (2026-12-26) HyFS: launched from a
        if boot:                        #   floppy for now (no boot track yet)
            sys.exit("mkhdd: --hyfs does not take --boot yet")
        img = HyImage(min(tracks * SPT, 65535), name, banks, pool)
        if hystart:
            img.start_file(*(open(f, "rb").read() for f in hystart))
    else:
        img = mkrbf.RBFImage(tracks, SPT, name, 0x4844,     #   Kernal reads LSNs)
                             when=datetime.datetime(2026, 1, 1), dir_sectors=8,
                             reserve_tracks=(BOOT_TRACKS if boot else ()) +
                             ((ANY_TRACK,) if anytrack else ()))
    if boot:                            # (0.694) a boot disk on the CoCo SDC
        track, _ = mkdsk.boot_track(bytearray(boot), kernal, load=0x9500, entry=0x9800,
                                    drv=bootdrv)   # (as mkdsk.py; 0.718: the driver apart)
        for t in BOOT_TRACKS:
            img.put(t * SPT, bytes(track))
        img.boot = (BOOT_TRACKS[0] * SPT, len(boot))
        if anytrack:                    # (2026-12-27) tools/mkboothd.py any
            img.put(ANY_TRACK * SPT, anytrack)
            img.boot = (ANY_TRACK * SPT, len(anytrack))
        fd, start, n = img.add_file(mkdsk.KERNAL_NAME, bytes(kernal))
        print("%s: %d sectors from LSN %d" % (mkdsk.KERNAL_NAME, n, start))
    note = (b"This is TIGER's hard drive: drive C, on the IDE interface.\r\r"
            b"Its driver is the IDE file in System/Drivers, loaded at start-up for the "
            b"drives whose kind is IDE (Settings > Drives).")
    if boot:                            # (0.694)
        if anytrack:
            note += (b"\r\rThe Thistle disk starts it: IDE, or an emulator's virtual hard disk.")
        note += (b"\r\rOn a CoCo SDC it starts TIGER by itself: the image in "
                 b"the SDC's drive 0, then DOS. It is drive C then, as from a floppy.")
    user = [("Notepad Notes", mkdsk.make_geos_file(
        "Notepad Notes", gtype=7, gstruct=0, class_name=b"Notepad V1.0",
        data=note + bytes(256 * 64 - len(note)), icon="notepad"))]   # (0.563: 64 pages)
    if system:                          # an install: System and Applications
        import rbf
        d = rbf.Disk(system)
        sys_items = tree(d, d.lookup("System"))
        if drives:                      # its TIGER Prefs: the launch disk's drives
            for i, (nm, data) in enumerate(sys_items):
                if nm == "TIGER Prefs":
                    data = bytearray(data)
                    o = data.find(b"T\x02", 512)
                    data[o + 2] = drives[0]
                    data[o + 4:o + 7] = bytes(drives[1:4])  # (A: the copy's)
                    sys_items[i] = (nm, bytes(data))
        if mouse:                       # (2026-12-15) --mouse: the Input
            for i, (nm, data) in enumerate(sys_items):     # settings, the port
                if nm == "TIGER Prefs":                     # "Right mouse"
                    data = bytearray(data)
                    o = data.find(b"T\x02", 512)
                    data[o + 8:o + 24] = bytes([27, 28, 29, 30, 31, 2, 2, 2, 2, 30,
                                                0, 0, 0, 4, 2, ord("J")])
                    sys_items[i] = (nm, bytes(data))
        if bootdrv:                     # (0.718) the boot driver in System/Drivers
            for i, (nm, it) in enumerate(sys_items):
                if nm == "Drivers" and isinstance(it, list):
                    sys_items[i] = (nm, [x for x in it if x[0] != bootdrv[0]]
                                    + [(bootdrv[0], bytes(bootdrv[1]))])
                    break
            else:
                sys_items.append(bootdrv)
        apps_items = tree(d, d.lookup("Applications"))
        samples = tree(d, d.lookup("USER"))
        if apps:                        # (2026-12-23) the Applications disk's
            a = rbf.Disk(apps)          #   too (TigerWRITE, the games...): the
            for items, folder in ((sys_items, "System"),    # hard drive had
                                  (apps_items, "Applications"),  # the system
                                  (samples, "User")):       #   disk's alone
                merge(items, tree(a, a.lookup(folder)))
        if hy and not any(nm == "TIGER Registry" for nm, _ in sys_items):
            # (2026-12-28) an empty registry (apps/iolreg.asm): a stock 64K
            # started from HyFS has no room for the writer that makes one
            sys_items.append(("TIGER Registry", b"TREG\x01\0\0\0" + bytes(2048 - 8)))
        if not any(nm == "Clipboard" for nm, _ in sys_items):
            # (2026-12-29) the clipboard's file (apps/clipbd.asm): rewritten in
            # its place, so it has to be there from the start, in one run
            sys_items.append(("Clipboard", b"TCLP\x02" + bytes(32768 - 5)))
        img.add_dir("System", sys_items)
        img.add_dir("Applications", apps_items)
        user += [it for it in samples                       # (0.667) the system
                 if it[0] != "Notepad Notes"]               #   disk's samples too
    else:
        img.add_dir("Applications", [])
    img.add_dir("User", user)
    img.add_dir(".Trash", [])
    img.add_file(mkdsk.SWAP_NAME, mkdsk.swap_file(swap_k))
    return img.finish(), tracks * SPT


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mb", type=int, default=15)
    ap.add_argument("--swap", type=int, default=1024, help="the swap file, K")
    ap.add_argument("--name", default="Hard Disk")
    ap.add_argument("--system", help="a TIGER disk whose System and Applications to copy")
    ap.add_argument("--apps", help="with --system: a TIGER Applications disk whose "
                    "programs to copy too")
    ap.add_argument("--drives", help="TIGER Prefs' drives for the copy: N,B,C,D (as mkdsk.py)")
    ap.add_argument("--boot", help="(0.694) the SDC's loader: boot/boot.asm -DSDCBOOT")
    ap.add_argument("--kernal", help="the Kernal")
    ap.add_argument("--bootdrv", help="(0.718) NAME=FILE: the boot driver (System/Drivers)")
    ap.add_argument("--mouse", action="store_true", help="(2026-12-15) the copied TIGER "
                    "Prefs' port \"Right mouse\" (the TTGO VGA32 board)")
    ap.add_argument("--hyfs", action="store_true", help="(2026-12-26) the volume as HyFS "
                    "(docs/hyfs.md), no swap file (memory backed by temporary files); "
                    "launched from a floppy")
    ap.add_argument("--anytrack", help="(2026-12-27) with --boot: a second start-up track, "
                    "for every other kind of drive (tools/mkboothd.py any), named in DD.BT")
    ap.add_argument("--hystart", nargs=2, metavar=("TRACK", "BODY"), help="(2026-12-27) with --hyfs: "
                    "the volume starts TIGER by itself (tools/mkhystart.py)")
    ap.add_argument("--banks", help="(2026-12-29) with --hyfs: 128K behind the volume for the "
                    "Kernal, filled with this file (tools/mkbanks.py)")
    ap.add_argument("--pool", type=int, default=0, metavar="K", help="(2026-12-29) with --hyfs: the "
                    "memory pool behind the Kernal's banks, in steps of 8K (640: TIGER's own choice)")
    ap.add_argument("out")
    a = ap.parse_args()
    drv = [int(v, 0) for v in a.drives.split(",")] if a.drives else None
    if bool(a.boot) != bool(a.kernal):
        sys.exit("mkhdd: --boot and --kernal go together")
    data, n = build(a.mb, a.swap, a.name, a.system, drv,
                    open(a.boot, "rb").read() if a.boot else None,
                    open(a.kernal, "rb").read() if a.kernal else None,
                    (a.bootdrv.split("=", 1)[0], open(a.bootdrv.split("=", 1)[1], "rb").read())
                    if a.bootdrv else None, a.mouse, a.apps, a.hyfs,
                    open(a.anytrack, "rb").read() if a.anytrack else None, a.hystart,
                    open(a.banks, "rb").read() if a.banks else b"", a.pool)
    open(a.out, "wb").write(data)
    print("%s: %d sectors (%dK), %s" % (a.out, n, n // 4,
                                       "HyFS, no swap" if a.hyfs else "swap %dK" % a.swap))


if __name__ == "__main__":
    main()
