#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkdsk.py - build a TIGER boot disk: an RBF volume with the Kernal on it.

TIGER disks are RBF volumes, not RS-DOS disks (progress notes, "File system:
OS-9 RBF underneath, GEOS on top"), so this formats one with tools/mkrbf.py
and adds the Kernal to the root directory as a file named KERNAL. The boot
image goes on track 34, where Disk BASIC 1.1's DOS command finds it, and that
track is reserved in the allocation bitmap so RBF never writes over it - the
same arrangement OS-9 uses for its own boot track.

boot/boot.asm then finds the Kernal **by name**: it reads the identification
sector for DD.SPT and the root directory's descriptor, walks that to the
directory data, scans it for KERNAL, and follows that file's segment list.
The descriptor at offset 4 of the boot image carries only what the file
system cannot say:

    +4 count (BE)  +6 load  +8 entry  +10 checksum

The Kernal checksum is the 16-bit sum of the Kernal padded to whole sectors,
skipping $BFE0-$BFFF, which is the bus hole and not readable RAM.

The boot image is padded to a full track (18 x 256 = 4608 bytes). Its last
two bytes are replaced by a 16-bit big-endian checksum (sum of all the
preceding bytes), so the boot code can confirm the whole track was loaded.

Usage: mkdsk.py --boot BOOT.BIN [--kernal KERNAL.BIN] [--load 0x9800]
                 [--tracks 35] OUT.DSK
"""
import argparse
import datetime
import hashlib
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkrbf                                            # noqa: E402

SECTOR = 256
SPT = 18
BOOT_TRACK = 34
BOOT_DRIVERS = ("Floppy", "Dragon Floppy", "DriveWire Boot", "DriveWire Boot Dragon",
                "Becker Boot", "Becker Boot Dragon", "SDC Boot")   # (0.718)
KERNAL_NAME = ".KERNAL"                 # must match f_name in boot/boot.asm (hidden:
                                        #   a dot name; 2026-11-03)

# The stamp written into the volume's and the files' dates. Fixed, so the
# image does not change just because the clock did; a disk formatted on a
# real machine gets the clock and a random ID, which is mkrbf.py's default.
BUILD_STAMP = datetime.datetime(2026, 1, 1, 0, 0)


# (0.591) an application whose class is its documents': the deskTop opens a
# document with the application of the same class (TigerWRITE: geoWrite's)
APP_CLASS = {"TigerWRITE": "Write Image V2.1"}

def make_app_code(title):
    import subprocess
    # The calls go through TIGER's jump table by name (geosapi.inc), never
    # by C64 address: TIGER's table is not at $C100, and a test app that
    # jumped to $C256 ran into data and crashed (seen in XRoar 2026-10-31).
    asm = f'''
                include "geosapi.inc"
                include "memmap.inc"
                org     $4050
app_entry       leax    dlg_app,pcr
                stx     <0
                tst     dataFileName
                beq     ae_show
                ldx     #dataFileName
                leay    s_doc_nm,pcr
ae_cp           lda     ,x+
                beq     ae_doc_done
                sta     ,y+
                bra     ae_cp
ae_doc_done     clr     ,y
ae_show         jsr     DoDlgBox
                jmp     EnterDeskTop
dlg_app         fcb     $81
                fcb     11,20,20
                fdb     s_title
                fcb     11,20,34
                fdb     s_doc
                fcb     11,20,48
                fdb     s_info
                fcb     1,10,62
                fcb     0
s_title         fcc     "{title}"
                fcb     0
s_doc           fcc     "Document: "
s_doc_nm        fcc     "(none)"
                fcb     0,0,0,0,0,0,0,0,0,0
s_info          fcc     "Click OK to exit"
                fcb     0
'''
    try:
        # Through temporary files: not every lwasm 4.13 build reads source
        # from stdin ('-'), and a silent empty result breaks the test apps.
        import tempfile, os
        with tempfile.TemporaryDirectory() as td:
            src, out = os.path.join(td, 'app.asm'), os.path.join(td, 'app.bin')
            open(src, 'w').write(asm)
            inc = os.environ.get('TIGER_INC', os.path.join(
                os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'coco2'))
            p = subprocess.run([os.environ.get('LWASM', 'lwasm'), '--raw',
                                '-I', inc, '-I', os.path.join(os.path.dirname(
                                    os.path.abspath(__file__)), '..', 'include'),
                                '-o', out, src],
                               capture_output=True)
            if p.returncode == 0 and os.path.exists(out) and os.path.getsize(out) > 0:
                return open(out, 'rb').read()
        raise SystemExit('mkdsk: assembling the test app failed:\n' + p.stderr.decode(errors='replace'))
    except Exception:
        pass
    return b""


def header_icon(key):
    """GEOS header icon bytes (width 3, height 21, $BF, 63 bytes) from the
    deskTop's own drawings in art/icons.py; None for no icon"""
    if key is None:
        return None
    import importlib.util
    spec = importlib.util.spec_from_file_location(
        "tiger_icons", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "icons.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    out = bytearray([3, 21, 0xBF])
    for r in mod.ICONS[key]:
        v = int(r.replace("#", "1").replace(".", "0"), 2)
        out += bytes([v >> 16, v >> 8 & 255, v & 255])
    return bytes(out)


# (2026-12-30) what kind of program each is: the label in its information
# block, by which "Programs" groups them (include/progcat.inc has the numbers;
# docs/program-categories.md)
CATEGORY = {
    "Calculator": "UTIL", "Notepad": "UTIL", "Partitions": "UTIL", "Fonts": "UTIL", "Commander": "UTIL",
    "Install TIGER": "UTIL",
    "Chess": "GAMES", "Solitaire": "GAMES", "Minesweeper": "GAMES", "Zork": "GAMES", "Tora": "GAMES",
    "TigerWRITE": "OFFICE", "TigerPAINT": "GRAPH",
    "Music": "SOUND", "Say & Play": "SOUND", "DAF Player": "SOUND",
    "TigerSHELL": "SYSTEM", "Task Manager": "SYSTEM", "System Info": "SYSTEM",
    "TigerBASIC": "PROG",
    "Boing Ball": "DEMOS", "Boing Ball 3": "DEMOS", "Boing XL": "DEMOS", "3D Pipes": "DEMOS", "Shaded 3D": "DEMOS",
}


def category(name):
    """the label's number for a program, 0 for none"""
    if name not in CATEGORY:
        return 0
    inc = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "include", "progcat.inc")
    with open(inc) as f:
        return int(re.search(r"^PCAT_%s\s+equ\s+(\d+)" % CATEGORY[name], f.read(), re.M).group(1))


def make_geos_file(name, gtype=6, gstruct=0, start_addr=0x4000,
                   end_addr=0x4100, exec_vec=0x4050, class_name=b"TestApp V1.0",
                   data=b"GEOS File Data", module=None, icon=None):
    """A GEOS file: block 0 (directory entry), block 1 (GEOS header), then
    the data. With module= (a finished OS-9 program module, as built by
    tools/mkmod.py) the data is that module, whole: a TIGER application,
    loaded anywhere by LdApplic. Its header's load and start addresses are
    0, since a module has no fixed address."""
    b0 = bytearray(256)
    b0[0:3] = b"GEO"
    b0[3] = 1
    b0[4] = 1 if gstruct == 1 else 0
    de = bytearray(30)
    de[0] = 0x82
    nm = name.encode("ascii")[:16]
    de[3:3 + len(nm)] = nm
    for i in range(3 + len(nm), 19):
        de[i] = 0xA0
    de[21] = gstruct
    de[22] = gtype
    de[23:28] = bytes([126, 10, 30, 12, 0])
    body = len(module) if module is not None else max(256, len(data))
    blocks = 2 + -(-body // 256)            # (0.551: its real size in sectors,
    de[28:30] = bytes([blocks >> 8, blocks & 255])  # for view > by size)
    b0[5:35] = de

    b1 = bytearray(256)
    b1[0:2] = bytes([0, 0xFF])
    ic = header_icon(icon)                  # the header's icon, as GEOS's
    if ic:
        b1[2:2 + len(ic)] = ic
    b1[0x47:0x49] = bytes([start_addr & 0xFF, (start_addr >> 8) & 0xFF])
    b1[0x49:0x4B] = bytes([end_addr & 0xFF, (end_addr >> 8) & 0xFF])
    b1[0x4B:0x4D] = bytes([exec_vec & 0xFF, (exec_vec >> 8) & 0xFF])
    b1[0x4D:0x4D + len(class_name)] = class_name

    if gtype in (5, 6) and category(name):  # (an accessory, an application)
        b1[0x9D:0xA0] = b"CT" + bytes([category(name)])

    if module is not None:
        b1[0x47:0x4D] = bytes(6)            # no load, end or start address
        return bytes(b0 + b1) + bytes(module)

    b2 = bytearray(max(256, -(-len(data) // 256) * 256))  # whole sectors
    b2[0:len(data)] = data
    if gtype == 6:  # APPLICATION
        app_bin = make_app_code(name)
        if app_bin:
            offset = exec_vec - start_addr
            b2[offset:offset + len(app_bin)] = app_bin
    return bytes(b0 + b1 + b2)


SWAP_NAME = ".swap"


def swap_file(kbytes):
    """TIGER's swap file (docs/virtual-memory.md): a header sector ("TIGERSWP",
    version 1, slots as a big-endian word), then 8K slots. 0K is the stub
    every disk carries, so its size can be changed later."""
    slots = kbytes // 8
    hdr = bytearray(256)
    hdr[0:8] = b"TIGERSWP"
    hdr[8] = 1
    hdr[9:11] = slots.to_bytes(2, "big")
    return bytes(hdr) + bytes(slots * 8192)


def put_threeway(img, bootl, dgn):
    """(0.668; 2026-11-17/18) a 35-track TIGER disk that starts three
    ways: DOS (track 34, as every TIGER disk), RUN"TIGER" on Disk BASIC 1.0
    (an RS-DOS directory on track 17: TIGER.BAS, LOADM"BOOT":EXEC, and
    BOOT.BIN, boot/bootl.asm, which reads track 34 as DOS does) and a
    Dragon's BOOT (DragonDOS reads track 0, sectors 3-18, to $2600 and runs
    it at $2602 after "OS"). The RBF volume keeps tracks 16, 17 and 34 and
    LSNs 2-17 out of its map (the root folder after them). Every other RS-DOS
    granule is marked used, so BASIC cannot write over TIGER's files."""
    def put(track, sector, data):
        img.put(track * SPT + sector - 1, data)
    assert len(dgn) <= 16 * 256 and dgn[:2] == b"OS"
    put(0, 3, dgn)
    fat = [0xC9] * 68                   # all taken: chains' ends, 9 sectors
    dirents = []
    for g, (nm, ext, ftype, asc, data) in enumerate((
            ("BOOT", "BIN", 2, 0x00, bytes([0]) + len(bootl).to_bytes(2, "big")
             + (0x0E00).to_bytes(2, "big") + bootl + bytes([0xFF, 0, 0])
             + (0x0E00).to_bytes(2, "big")),
            ("TIGER", "BAS", 0, 0xFF, b'10 LOADM"BOOT":EXEC\r')), 32):
        nsec = max(1, -(-len(data) // 256))
        assert nsec <= 9
        put(16, (g - 32) * 9 + 1, data)
        fat[g] = 0xC0 + nsec
        e = bytearray(32)
        e[0:8] = nm.ljust(8).encode()
        e[8:11] = ext.ljust(3).encode()
        e[11], e[12], e[13] = ftype, asc, g
        e[14:16] = (len(data) - (nsec - 1) * 256).to_bytes(2, "big")
        dirents.append(bytes(e))
    t17 = bytearray(b"\xFF" * SPT * 256)  # (an unused entry starts $FF)
    t17[256:256 + 68] = bytes(fat)
    t17[256 + 68:512] = bytes(256 - 68)
    d = b"".join(dirents)
    t17[512:512 + len(d)] = d
    put(17, 1, bytes(t17))


def drv_area():
    """(0.718) DRV_AREA, where a boot driver goes: from dvsyms.inc"""
    import re
    inc = os.path.join(os.environ.get("TIGER_INC", "build/coco2"), "dvsyms.inc")
    for line in open(inc):
        m = re.match(r"DRV_AREA\s+equ\s+\$([0-9A-Fa-f]+)", line)
        if m:
            return int(m.group(1), 16)
    sys.exit("mkdsk: no DRV_AREA in " + inc)


def describe(boot, kernal, load, entry, drv=None):
    """(0.718) the loader's descriptor (bytes 4-37): the Kernal's sectors,
    load address, entry, the sum of the Kernal as it will stand in memory
    (with the boot driver in its area), and the boot driver's address and
    file name (drv: (name, bytes); 2026-12-07: drivers out of
    the Kernal file, in System/Drivers)"""
    count = (len(kernal) + SECTOR - 1) // SECTOR
    kdata = bytearray(kernal) + bytearray(count * SECTOR - len(kernal))
    mem = bytearray(kdata)
    dload, dname = 0, b""
    if drv is not None:
        dname, dbytes = drv[0].encode(), drv[1]
        dload = drv_area()
        o = dload - load
        if dload + len(dbytes) > 0xFEEE or o < 0 or o + len(dbytes) > len(mem):
            sys.exit("mkdsk: boot driver %s does not fit $%04X-$FEED" % (drv[0], dload))
        mem[o:o + len(dbytes)] = dbytes
        if len(dname) > 23:
            sys.exit("mkdsk: boot driver name too long: " + drv[0])
    hole = range(0xBFE0 - load, 0xC000 - load)     # not readable RAM
    kcsum = sum(b for i, b in enumerate(mem) if i not in hole) & 0xFFFF
    e = load if entry is None else entry
    boot[4:12] = bytes([count >> 8, count & 0xFF, load >> 8, load & 0xFF,
                        e >> 8, e & 0xFF, kcsum >> 8, kcsum & 0xFF])
    boot[12:14] = bytes([dload >> 8, dload & 0xFF])
    boot[14:38] = dname + bytes(24 - len(dname))
    return count, kcsum, kdata


def boot_track(boot, kernal=None, load=0x9800, entry=None, drv=None):
    """(0.694) the start-up track (18 sectors, its sum in the last two bytes)
    with the Kernal's descriptor filled in; and the Kernal padded to whole
    sectors (None without one). mkhdd.py makes a hard drive's the same way."""
    boot = bytearray(boot)
    if boot[:2] != b"OS" or len(boot) < 12:
        sys.exit("boot image has no descriptor")
    kdata = None
    if kernal is not None:
        count, kcsum, kdata = describe(boot, kernal, load, entry, drv)
        print("kernal: %d bytes, %d sectors, load $%04X, entry $%04X, "
              "checksum $%04X%s" % (len(kernal), count, load,
                                    load if entry is None else entry, kcsum,
                                    ", boot driver \"%s\"" % drv[0] if drv else ""))

    size = SPT * SECTOR                                 # pad to a whole track
    if len(boot) > size - 2:
        sys.exit("boot image is %d bytes; the track holds %d"
                 % (len(boot), size - 2))
    track = bytearray(boot) + bytearray(size - len(boot))
    csum = sum(track[:size - 2]) & 0xFFFF               # after the descriptor
    track[size - 2] = csum >> 8
    track[size - 1] = csum & 0xFF
    print("boot track: %d bytes used, checksum $%04X" % (len(boot), csum))

    return track, kdata


def build(boot, tracks, kernal=None, load=0x9800, entry=None, name="TIGER",
          apps=(), sides=1, swap_k=0, autostart=None, runtime=False, drives=None, mouse=False,
          notes=16, gwdoc=False, fonts=None, files=(), threeway=None, bootdrv=None,
          dbootdrv=None):
    if boot is None:
        sys.exit("a boot image is required")
    boot = bytearray(boot)
    if boot[:2] != b"OS" or len(boot) < 12:
        sys.exit("boot image has no descriptor")

    track, kdata = boot_track(boot, kernal, load, entry, bootdrv)

    # A build must be reproducible: two `make -B` runs have to give the same
    # image, or "is this the disk I think it is?" cannot be answered by a
    # checksum. mkrbf.py defaults to a random disk ID and the current time,
    # which is right when formatting a real disk and wrong for a build
    # artifact, so both are derived from the content here instead.
    digest = hashlib.sha256(bytes(track) + bytes(kdata or b"")).digest()
    disk_id = (digest[0] << 8 | digest[1]) or 1
    if threeway and (dbootdrv or (len(threeway) > 2 and threeway[2] is not None)):
        # (0.669) the Dragon's loader (boot/boot.asm -DDRAGON) and its Kernal
        # (.KERNALD: the Kernal with the Dragon's floppy driver): the same
        # descriptor as track 34's, the loader's 16 sectors summed as the
        # track is
        dk = threeway[2]
        dg = bytearray(threeway[1])
        if dbootdrv:                    # (0.718) the same .KERNAL, the Dragon's
            dcount, dsum, _ = describe(dg, kernal, load, entry, dbootdrv)  # driver
        else:                           #   apart (older: its own .KERNALD)
            dcount, dsum, _ = describe(dg, dk, load, entry)
        dsize = 16 * SECTOR
        assert len(dg) <= dsize - 2
        dg += bytearray(dsize - len(dg))
        c = sum(dg[:dsize - 2]) & 0xFFFF
        dg[dsize - 2], dg[dsize - 1] = c >> 8, c & 0xFF
        threeway = (threeway[0], bytes(dg), bytes(dk) if dk is not None else None)
        print("Dragon loader: %d sectors, checksum $%04X" % (dcount, dsum))
    if threeway:                        # (0.668) RS-DOS's track 17 and the
        assert tracks == 35 and sides == 1  #   granules on track 16; the
        img = mkrbf.RBFImage(tracks, SPT, name, disk_id,    # Dragon's track 0,
                             reserve_tracks=[BOOT_TRACK, 16, 17], when=BUILD_STAMP,
                             sides=1, dir_sectors=8, hold=range(2, 18))  # sectors 3-18
        put_threeway(img, threeway[0], threeway[1])
    else:
        img = mkrbf.RBFImage(tracks, SPT, name, disk_id,
                         reserve_tracks=[BOOT_TRACK], when=BUILD_STAMP, sides=sides,
                         dir_sectors=8)   # (33 files: 4 sectors were full)
    boot_lsn = BOOT_TRACK * sides * SPT             # cylinder 34, side 0
    img.put(boot_lsn, bytes(track))
    img.boot = (boot_lsn, len(boot))
    if kdata is not None:
        # the unpadded length, so FD.SIZ is the file's real size and an OS-9
        # tool extracting KERNAL gets the Kernal, not the Kernal plus padding
        if sides == 2:                  # all on side 0 for the boot loader
            fd, start, n, nseg = img.add_file_side0(KERNAL_NAME, bytes(kernal))
        else:
            fd, start, n = img.add_file(KERNAL_NAME, bytes(kernal))
            nseg = 1
        print("%s: %d sectors from LSN %d in %d segment(s), descriptor at LSN %d"
              % (KERNAL_NAME, n, start, nseg, fd))
    if threeway and len(threeway) > 2 and threeway[2] is not None and not dbootdrv:
        fd, start, n = img.add_file(KERNAL_NAME + "D", threeway[2])
        print("%sD: %d sectors from LSN %d, descriptor at LSN %d"
              % (KERNAL_NAME, n, start, fd))
    if True:                            # (0.607) the folders on every disk, a
        # disk with no Kernal too (the Productivity disk: not bootable)
        # The folders (2026-11-03): System (the deskTop, modules,
        # drivers, panels, utilities, TIGER Prefs, fonts), Storage (drivers
        # kept dormant, turned on from Settings), Applications (programs and
        # accessories; optional), USER (the accounts; samples: System/Examples).
        # The Trash is /.Trash, one per disk, hidden (2026-11-07: a
        # universal Trash; no Trash folder in USER). The Kernal's FindFile
        # looks in System and USER after the current folder; FindFTypes in System and Applications too. The
        # stub sample files are gone; VM Test is on the test disk only (0.614).
        system, applications, user = [], [], []
        # the settings (kernal cf_load): "T", version 2, numDrives,
        # driveType x 4 (1 drive; drive A: the boot disk's kind)
        prefs = (b"T\x02\x01" + bytes([(3 if tracks > 40 else 2 if tracks > 35 else 1)
                                       | (4 if sides == 2 else 0)
                                       | (8 if tracks > 40 else 0)])
                 + b"\x00\x00\x00" + bytes(25 + 32))   # 32-36: the time last set (Clock)
        if drives:                      # (0.544) --drives: numDrives and B-D's
            prefs = bytearray(prefs)    #   types, kinds (driveType bits 4-6:
            prefs[2] = drives[0]        #   their drivers, apps/drivers.asm)
            for i, v in enumerate(drives[1:4]):
                prefs[4 + i] = v
            prefs = bytes(prefs)
        port = os.environ.get("TPREFS_PORT")   # (2026-12-19, testing) the
        if mouse or port:               #   Joystick panel's port by number
            prefs = bytearray(prefs)    # (2026-12-15) --mouse: the Input
                                        #   settings (8-23) at the Kernal's
            prefs[8:24] = bytes([27, 28, 29, 30, 31, 2, 2, 2, 2, 30, 0, 0, 0,
                                 int(port) if port else 4, 2, ord("J")])   # defaults, the port "Right
            prefs = bytes(prefs)        #   mouse" (the TTGO VGA32 board)
        if os.environ.get("TPREFS_PRN"):  # (2026-12-21, testing) Prefs 48-51:
            prefs = bytearray(prefs)    #   the printer, its speed, busy line,
            prefs[48:52] = bytes(int(v) for v in os.environ["TPREFS_PRN"].split(","))
            prefs = bytes(prefs)        #   line ends (docs/printing.md)
        if os.environ.get("TPREFS_SCR"):  # (2026-12-22, testing) Display's
            prefs = bytearray(prefs)    #   Screen (Prefs 24, vidCfg): 2
            prefs[24] = int(os.environ["TPREFS_SCR"])   #   Colour on a Color
            prefs = bytes(prefs)        #   Computer 3 (the four-colour desk)
        if os.environ.get("TPREFS_WP"):  # (0.661, testing) a wallpaper set
            prefs = bytearray(prefs)
            prefs[29] = int(os.environ["TPREFS_WP"])
            prefs = bytes(prefs)
        if kdata is not None:           # (0.607: a disk with no Kernal has no
            system.append(("TIGER Prefs", make_geos_file("TIGER Prefs", gtype=4, gstruct=0,
                           class_name=b"TIGER Prefs V1.0", data=prefs, icon="doc")))
        # (0.565; 2026-11-10) the system font, out of the Kernal: the
        # Kernal reads it into $7D00 at start-up (tools/mkbsw.py's tiger8.bin)
        sf = os.path.join(os.environ.get('TIGER_INC', os.path.join(
            os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'coco2')), 'tiger8.bin')
        if kdata is not None:           #   settings or system font to start with)
            system.append(("System Font", make_geos_file("System Font", gtype=4, gstruct=0,
                           class_name=b"System Font V1.0", data=open(sf, 'rb').read(), icon="doc")))
        # Notepad's pages: 256 characters each, zero-terminated text (0.563:
        # --notes N pages, Notepad reads how many from the file's size)
        if not runtime:
          user.append(("Notepad Notes", make_geos_file("Notepad Notes", gtype=7, gstruct=0,
                     class_name=b"Notepad V1.0",
                     data=(lambda t: t + bytes(256 * notes - len(t)))(
                         b"Welcome to TIGER's Notepad.\r\rType on this page; turn the pages with the "
                         b"scroll bar at the right, or the up and down arrow keys. Your notes are saved when you close it."),
                     icon="notepad")))
        # (2026-11-11: TigerWRITE opens and saves first) a sample
        # geoWrite document (tools/gwdoc.py)
        if gwdoc:
            import gwdoc as _gw
            user.append(("Sample Letter", _gw.geos_file("Sample Letter")))
            if os.environ.get("TIGER_TEST_GWFULL"):   # (a test hook: the full page)
                user.append(("Full Page", _gw.geos_file("Full Page", _gw.full)))
                user.append(("Mixed Page", _gw.geos_file("Mixed Page", _gw.mixed)))
        # (0.601) plain files as they are (--file USER:NAME=PATH): a DeskMate
        # song for Music, say
        lib_files, examples = [], {}
        for f_nm, f_data in files:          # (TigerWRITE 0.032: SYSTEM:NAME
            if f_nm.startswith("\x00SYS:"):   #   puts it in System: "TW Code")
                system.append((f_nm[5:], f_data))
            elif f_nm.startswith("\x00LIB:"):   # (2026-12-31) a program's own data: System/Libraries
                lib_files.append((f_nm[5:], f_data))
            elif f_nm.startswith("\x00EXA:"):   # samples: System/Examples/<folder>; User is for the
                fo, f_nm = f_nm[5:].split("/", 1)   #   accounts alone (the owner, 2026-12-30)
                examples.setdefault(fo, []).append((f_nm, f_data))
            else:
                user.append((f_nm, f_data))
        # a test hook, not for disks handed out (the GEOS disks are their
        # owners'): TIGER_TEST_D64="DISK.d64:Name[,Name...]" puts those GEOS
        # files from a C64 disk image into USER (tools/d64geos.py)
        if os.environ.get("TIGER_TEST_D64"):
            import d64geos, geosfonts as _gf
            dpath, names = os.environ["TIGER_TEST_D64"].split(":")
            dimg = open(dpath, "rb").read()
            for nm in names.split(","):
                info, recs, gt = d64geos.read(dimg, nm)
                user.append((nm, _gf.vlir_file(nm, gt, recs, header=info,
                                               class_name=info[0x4D:0x4D + 20].split(b"\0")[0])))
        # TIGER's fonts (tools/geosfonts.py: GEOS font files made from the
        # Cronyx X11 bitmap fonts; left out if those are not on this machine)
        import geosfonts
        tf = geosfonts.tiger_fonts() if kdata is not None or fonts else None   # (0.607: none
                                        #   on a disk with no Kernal unless named)
        if tracks * sides <= 35 and not runtime:  # (the 156K system disk;
                                            #   TigerWRITE's 156K disk has them)
            tf = None                       #   no room, no fonts)
        if tf and fonts:                    # (--fonts: only those named)
            tf = [f for f in tf if f[0] in fonts]
        if tf:
            for f_nm, f_id, f_recs in tf:
                system.append((f_nm, geosfonts.font_file(f_nm, f_id, f_recs,
                                                         hdr_icon=header_icon("font"))))
                print("%s: font %d, sizes %s" % (f_nm, f_id, sorted(f_recs)))
        else:
            print("TIGER's fonts left out: the Cronyx X11 fonts are not here")
        # the fonts' licences, on the disk with them (Cronyx's terms and the
        # SIL OFL ask for it): a plain text file, carriage returns
        lic = geosfonts.licence_text() if tf else None
        if lic:
            system.append(("Font Licences", lic))
        mod_icons = {"DESK TOP": "desk", "Calculator": "calc", "Notepad": "notepad", "Drives": "drives", "Disk Copy": "diskcopy",
                     "Rename Disk": "rename", "Verify Disk": "verify", "Format": "format", "File Copy": "filecopy", "System Info": "sysinfo", "Swap Files": "swapset", "Clock": "clockset", "Display": "display", "Video": "display", "Keyboard Mouse": "kbdmouse",
                     "Clock Info": "clockset", "TIGER Info": "sysinfo", "Task Manager": "taskmgr", "User Manager": "sysinfo", "New Home": "sysinfo", "Settings": "system", "Joystick": "joystick", "Thistle": "system", "File Name": "rename", "Tora": "tora",
                     "Music": "music", "Say & Play": "sayplay", "Fonts": "font",   # (2026-12-27)
                     "TigerWRITE": "write", "TigerPAINT": "paint", "TigerSHELL": "term",
                     "TigerBASIC": "basic", "Solitaire": "solitaire", "Chess": "chess", "Commander": "commander",
                     "Minesweeper": "mines", "Disk Utilities": "diskutil", "Install TIGER": "install",   # (2026-12-28)
                     "Partitions": "drives",          # (2026-12-23) its own icon in Applications
                     # TIGER's own system modules (0.534; TIGER has its own
                     # system icons; "OS9" is for genuine OS-9 files)
                     "Toolkit": "system", "Text Box": "system", "File Tools": "system", "VM Manager": "system", "Disk Cache": "system",
                     "File Selector": "system", "Video": "system", "File Info": "system", "Trash": "system"}
        for a_nm, a_mod, a_t in apps:       # TIGER applications, accessories
            f = make_geos_file(a_nm, gtype=a_t, module=a_mod,
                               class_name=APP_CLASS.get(a_nm, a_nm + " V1.0").encode(),
                               icon=mod_icons.get(a_nm, "app"))
            to_sys = a_t == 4 or a_nm in ("DESK TOP", "System Info", "Task Manager")   # (2026-12-19: the Task Manager
            #   a desk accessory, opened by its icon, kept in System with the other system tools)
            (system if to_sys else applications).append((a_nm, f))
            print("%s: %s module, %d bytes, in %s" % (a_nm, {5: "desk accessory", 4: "system module"}.get(a_t, "application"),
                                              len(a_mod), "System" if to_sys else "Applications"))
        # (0.554; 2026-11-09) System's subfolders: Fonts, Libraries
        # (the shared code modules), Drivers; System keeps the deskTop, TIGER
        # Prefs and the panels. The Kernal's FindFile looks in each (kernal/
        # files.asm sp_get), so nothing that finds a file by name changes.
        libs = ("UI Library", "UI Drop-down", "Panels", "Toolkit", "Text Box", "File Selector", "Sprites")  # (File Tools in System: it finds the path)
        img.side0_names = {"System", "Drivers"} | {bd[0] for bd in (bootdrv, dbootdrv) if bd}
        for bd in (bootdrv, dbootdrv):      # (0.718) the boot drivers, files of
            if bd and all(nm != bd[0] for nm, f in system):   # their own
                system.append((bd[0], bytes(bd[1])))
        drvs = ("Video", "Disk Cache", "VM Manager", "Drivers", "DriveWire", "Becker", "IDE", "Virtual HD",
                "SDC", "MOOH SD", "Swap Windows", "Floppy Format", "I/O Manager", "HyFS", "HyFS Write", "HyFS Gate", "Scheduler", "Scheduler 3") + BOOT_DRIVERS   # (0.675: the Kernal's parts
        # (2026-12-15) Start-up in System itself, not System/Drivers: on a
        # launch disk's hard drive the search path is not yet built when the
        # Kernal looks for it (a 64K machine: no room for File Tools), and
        # without the path only System is searched: Start-up was skipped
        # (no theme, no pointer reader, no registry)
        # it reads at start-up: its drivers and modules, 2026-11-21)
        sub = {"Fonts": [], "Libraries": list(lib_files), "Drivers": []}
        rest = []
        for nm, f in system:
            if nm in libs:
                sub["Libraries"].append((nm, f))
            elif nm in drvs:
                sub["Drivers"].append((nm, f))
            elif isinstance(f, (bytes, bytearray)) and f[:3] == b"GEO" and f[5 + 22] == 8:
                sub["Fonts"].append((nm, f))      # (GEOS type 8: FONT)
            elif nm == "Font Licences":
                sub["Fonts"].append((nm, f))
            else:
                rest.append((nm, f))
        if examples:
            rest.append(("Examples", [(k, v) for k, v in examples.items()]))
            system = system + rest[-1:]
        if any(nm == "File Tools" for nm, f in system):   # (it finds the path: a
            system = rest + [(k, v) for k, v in sub.items() if v]  # disk without it, as
        # the launch disk, keeps everything in System, which the Kernal looks in then)
        elif lib_files:                 # (a disk of programs: their data, for the installer)
            system = system + [("Libraries", lib_files)]
        img.add_dir("System", system)
        if not runtime:                 # (a runtime disk: its program's own
            img.add_dir("Storage", [])  #   files only; 2026-11-08)
        if os.environ.get("TIGER_TEST_UAPP"):     # (a test: VM Test in USER's
            uapp = [x for x in applications if x[0] == "VM Test"]   #   own Applications)
            applications = [x for x in applications if x[0] != "VM Test"]
            user.append(("Applications", uapp))
        if os.environ.get("TIGER_TEST_APPDIR"):   # (0.685, a test: the launcher's
            fnm, names = os.environ["TIGER_TEST_APPDIR"].split(":")   # categories:
            names = names.split(",")             #   "Games:Minesweeper,Tora" puts
            moved = [x for x in applications if x[0] in names]   # those in
            applications = [x for x in applications if x[0] not in names]  # a folder
            applications.append((fnm, moved))   #   of Applications)
        if CMDS and not any(n == "Commands" for n, _ in applications):
            # (2026-12-28) TigerSHELL's commands, a plain file each
            # (the shell itself, whole and in banks, too: modules)
            cmds = []
            for n in sorted(os.listdir(CMDS)):
                with open(os.path.join(CMDS, n), "rb") as cf:
                    c = cf.read()
                if c[:2] == b"\x87\xcd":
                    c = make_geos_file(n, gtype=4, module=c, class_name=(n + " V1.0").encode(), icon="term")
                cmds.append((n, c))
            applications.append(("Commands", cmds))
        if applications or not runtime:
            img.add_dir("Applications", applications)
        nf = int(os.environ.get("TIGER_TEST_NFILES", "0"))  # (0.569, a test:
        for i in range(nf):             #   a folder past 64 files, named
            n = nf - i                  #   backwards, sizes mixed)
            user.append(("Item %03d" % n, bytes([n & 255]) * (256 * (1 + (n * 7) % 5))))
        img.add_dir("User", user)
        img.add_dir(".Trash", [])
        if autostart:                   # the program started instead of the
            img.add_file("Autostart", autostart.encode() + b"\r")   # deskTop
            print("Autostart: %s" % autostart)
    if swap_k >= 0:                 # (0.592: --swap -1: no swap file at all)
        img.add_file(SWAP_NAME, swap_file(swap_k))  # one contiguous segment
        print("%s: %dK" % (SWAP_NAME, swap_k))
    else:
        print("no swap file")
    return img.finish()


CMDS = None                             # --cmds


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--boot", help="raw boot image for track 34")
    ap.add_argument("--kernal", help="raw Kernal image, added as a file")
    ap.add_argument("--name", default="TIGER", help="volume name")
    ap.add_argument("--load", type=lambda v: int(v, 0), default=0x9500,
                    help="where the Kernal image loads (MM_BASE: the memory manager is first)")
    ap.add_argument("--entry", type=lambda v: int(v, 0), default=0x9800,
                    help="the Kernal's cold start (its jump table)")
    ap.add_argument("--tracks", type=int, default=35)
    ap.add_argument("--sides", type=int, default=1,
                    help="2: double sided; written with a 2-byte JVC header (18, 2)")
    ap.add_argument("--app", action="append", default=[],
                    help="NAME=FILE: add a TIGER application module")
    ap.add_argument("--da", action="append", default=[],
                    help="NAME=FILE: add a TIGER desk accessory module")
    ap.add_argument("--util", action="append", default=[],
                    help="NAME=FILE: add a utility (SYSTEM file, an application the deskTop runs)")
    ap.add_argument("--panel", action="append", default=[],
                    help="NAME=FILE: add a control panel (SYSTEM file, opened by Settings)")
    ap.add_argument("--swap", type=int, default=0,
                    help="the swap file's size in K (a multiple of 8; 0 = the stub; -1 = none)")
    ap.add_argument("--autostart", help="a program to start instead of the deskTop")
    ap.add_argument("--drives", help="TIGER Prefs' drives: N,B,C,D (driveType bytes, e.g. "
                    "3,0,0x33,0 : drive C an IDE hard drive)")
    ap.add_argument("--notes", type=int, default=16,
                    help="Notepad's pages in its notes file (0.563; 64 at most)")
    ap.add_argument("--fonts", help="only these fonts, by name, commas between (default: all)")
    ap.add_argument("--cmds", help="a folder of TigerSHELL's commands: Commands in Applications")
    ap.add_argument("--file", action="append", default=[],
                    help="USER:NAME=PATH, SYSTEM:NAME=PATH, LIBRARY:NAME=PATH (System/Libraries) or EXAMPLES:FOLDER/NAME=PATH (System/Examples): a plain file put there as it is")
    ap.add_argument("--gwdoc", action="store_true",
                    help="a sample geoWrite document in USER (tools/gwdoc.py)")
    ap.add_argument("--runtime", action="store_true",
                    help="a runtime disk: no deskTop's sample files or Storage")
    ap.add_argument("--threeway", nargs=2, metavar=("BOOTL", "DRAGON"),
                    help="(0.668) RUN\"TIGER\" and a Dragon's BOOT too: BOOT.BIN's code, the Dragon's")
    ap.add_argument("--dkernal", help="(0.669) the Dragon's Kernal image (.KERNALD), for "
                    "--threeway's Dragon loader (boot/boot.asm -DDRAGON)")
    ap.add_argument("--bootdrv", help="(0.718) NAME=FILE: the boot driver, a file in "
                    "System/Drivers, loaded by the boot loader into the driver area")
    ap.add_argument("--dbootdrv", help="(0.718) NAME=FILE: the Dragon loader's (--threeway)")
    ap.add_argument("--mouse", action="store_true", help="(2026-12-15) TIGER Prefs' Input "
                    "settings with the port \"Right mouse\" (a mouse that reports a position: the "
                    "TTGO VGA32 board)")
    ap.add_argument("out")
    a = ap.parse_args()
    global CMDS
    CMDS = a.cmds
    def nf(spec):
        if not spec:
            return None
        nm, path = spec.split("=", 1)
        return (nm, open(path, "rb").read())
    boot = open(a.boot, "rb").read() if a.boot else None
    kernal = open(a.kernal, "rb").read() if a.kernal else None
    apps = []
    for spec in a.app:
        nm, path = spec.split("=", 1)
        apps.append((nm, open(path, "rb").read(), 6))
    for spec in a.da:                       # GEOS type DESK_ACC (5)
        nm, path = spec.split("=", 1)
        apps.append((nm, open(path, "rb").read(), 5))
    for spec in a.util:                     # utilities: applications kept as
        nm, path = spec.split("=", 1)       #   SYSTEM (4), opened by the deskTop
        apps.append((nm, open(path, "rb").read(), 4))
    for spec in a.panel:                    # control panels: desk accessory
        nm, path = spec.split("=", 1)       #   modules kept as SYSTEM (4), so
        apps.append((nm, open(path, "rb").read(), 4))   # not in the DA menu
    if a.swap > 0 and a.swap % 8:
        sys.exit("--swap: a multiple of 8K")
    img = build(boot, a.tracks, kernal, a.load, entry=a.entry, name=a.name, apps=apps,
                sides=a.sides, swap_k=a.swap, autostart=a.autostart, runtime=a.runtime,
                drives=[int(v, 0) for v in a.drives.split(",")] if a.drives else None,
                mouse=a.mouse,
                notes=a.notes, gwdoc=a.gwdoc, fonts=a.fonts.split(',') if a.fonts else None,
                files=[({"SYSTEM": "\x00SYS:", "LIBRARY": "\x00LIB:", "EXAMPLES": "\x00EXA:"}
                        .get(sp.split(":", 1)[0].upper(), "")
                        + sp.split(":", 1)[1].split("=", 1)[0], open(sp.split("=", 1)[1], "rb").read())
                       for sp in a.file],
                threeway=([open(f, "rb").read() for f in a.threeway]
                          + [open(a.dkernal, "rb").read() if a.dkernal else None])
                if a.threeway else None,
                bootdrv=nf(a.bootdrv), dbootdrv=nf(a.dbootdrv))
    if a.sides == 2:            # JVC header: sectors a track, sides (emulators
        img = bytes([SPT, 2]) + img     # do not have to guess the geometry)
    open(a.out, "wb").write(img)
    print("%s: %d tracks, %d side(s), %d bytes" % (a.out, a.tracks, a.sides, len(img)))


if __name__ == "__main__":
    main()
