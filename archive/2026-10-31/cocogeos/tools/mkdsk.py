#!/usr/bin/env python3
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
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkrbf                                            # noqa: E402

SECTOR = 256
SPT = 18
BOOT_TRACK = 34
KERNAL_NAME = "KERNAL"                  # must match f_name in boot/boot.asm

# The stamp written into the volume's and the files' dates. Fixed, so the
# image does not change just because the clock did; a disk formatted on a
# real machine gets the clock and a random ID, which is mkrbf.py's default.
BUILD_STAMP = datetime.datetime(2026, 1, 1, 0, 0)


def make_app_code(title):
    import subprocess
    asm = f'''
                org     $4050
app_entry       leax    dlg_app,pcr
                stx     <0
                tst     $8442
                beq     ae_show
                ldx     #$8442
                leay    s_doc_nm,pcr
ae_cp           lda     ,x+
                beq     ae_doc_done
                sta     ,y+
                bra     ae_cp
ae_doc_done     clr     ,y
ae_show         jsr     $C256
                jmp     $C22C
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
        p = subprocess.run(['lwasm', '--raw', '-o', '/dev/stdout', '-'],
                           input=asm.encode('ascii'), capture_output=True)
        if p.returncode == 0 and len(p.stdout) > 0:
            return p.stdout
    except Exception:
        pass
    return b""


def make_geos_file(name, gtype=6, gstruct=0, start_addr=0x4000,
                   end_addr=0x4100, exec_vec=0x4050, class_name=b"TestApp V1.0",
                   data=b"GEOS File Data"):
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
    de[28:30] = bytes([0, 3])
    b0[5:35] = de

    b1 = bytearray(256)
    b1[0:2] = bytes([0, 0xFF])
    b1[0x47:0x49] = bytes([start_addr & 0xFF, (start_addr >> 8) & 0xFF])
    b1[0x49:0x4B] = bytes([end_addr & 0xFF, (end_addr >> 8) & 0xFF])
    b1[0x4B:0x4D] = bytes([exec_vec & 0xFF, (exec_vec >> 8) & 0xFF])
    b1[0x4D:0x4D + len(class_name)] = class_name

    b2 = bytearray(256)
    b2[0:len(data)] = data
    if gtype == 6:  # APPLICATION
        app_bin = make_app_code(name)
        if app_bin:
            offset = exec_vec - start_addr
            b2[offset:offset + len(app_bin)] = app_bin
    return bytes(b0 + b1 + b2)


def build(boot, tracks, kernal=None, load=0x9800, entry=None, name="TIGER"):
    if boot is None:
        sys.exit("a boot image is required")
    boot = bytearray(boot)
    if boot[:2] != b"OS" or len(boot) < 12:
        sys.exit("boot image has no descriptor")

    kdata = None
    if kernal is not None:
        count = (len(kernal) + SECTOR - 1) // SECTOR
        kdata = bytearray(kernal) + bytearray(count * SECTOR - len(kernal))
        hole = range(0xBFE0 - load, 0xC000 - load)     # not readable RAM
        kcsum = sum(b for i, b in enumerate(kdata) if i not in hole) & 0xFFFF
        e = load if entry is None else entry
        boot[4:12] = bytes([count >> 8, count & 0xFF,
                            load >> 8, load & 0xFF,
                            e >> 8, e & 0xFF,
                            kcsum >> 8, kcsum & 0xFF])
        print("kernal: %d bytes, %d sectors, load $%04X, entry $%04X, "
              "checksum $%04X" % (len(kernal), count, load, e, kcsum))

    size = SPT * SECTOR                                 # pad to a whole track
    if len(boot) > size - 2:
        sys.exit("boot image is %d bytes; the track holds %d"
                 % (len(boot), size - 2))
    track = bytearray(boot) + bytearray(size - len(boot))
    csum = sum(track[:size - 2]) & 0xFFFF               # after the descriptor
    track[size - 2] = csum >> 8
    track[size - 1] = csum & 0xFF
    print("boot track: %d bytes used, checksum $%04X" % (len(boot), csum))

    # A build must be reproducible: two `make -B` runs have to give the same
    # image, or "is this the disk I think it is?" cannot be answered by a
    # checksum. mkrbf.py defaults to a random disk ID and the current time,
    # which is right when formatting a real disk and wrong for a build
    # artifact, so both are derived from the content here instead.
    digest = hashlib.sha256(bytes(track) + bytes(kdata or b"")).digest()
    disk_id = (digest[0] << 8 | digest[1]) or 1
    img = mkrbf.RBFImage(tracks, SPT, name, disk_id,
                         reserve_tracks=[BOOT_TRACK], when=BUILD_STAMP)
    img.put(BOOT_TRACK * SPT, bytes(track))
    img.boot = (BOOT_TRACK * SPT, len(boot))
    if kdata is not None:
        # the unpadded length, so FD.SIZ is the file's real size and an OS-9
        # tool extracting KERNAL gets the Kernal, not the Kernal plus padding
        fd, start, n = img.add_file(KERNAL_NAME, bytes(kernal))
        print("%s: %d sectors from LSN %d, descriptor at LSN %d"
              % (KERNAL_NAME, n, start, fd))
        # Add sample GEOS files for file picker dialog
        sample_geos_files = [
            ("GeoWrite", 6, 0, b"GeoWrite V2.1", b"GeoWrite word processor"),
            ("GeoPaint", 6, 0, b"GeoPaint V2.0", b"GeoPaint graphics editor"),
            ("TIGER Guide", 9, 0, b"GeoWrite V2.1", b"Welcome to TIGER (GS-09)"),
            ("Calc09", 6, 0, b"Calc09 V1.0", b"Spreadsheet application"),
            ("Terminal", 6, 0, b"Terminal V1.0", b"Serial communications"),
            ("SampleDoc", 9, 0, b"GeoWrite V2.1", b"Sample text document"),
            ("Notes", 9, 0, b"GeoWrite V2.1", b"User scratch notes"),
            # Past the eighth file so the deskTop's second page is testable
            ("Letter", 9, 0, b"GeoWrite V2.1", b"A letter to Grandma"),
            ("Budget", 6, 0, b"Calc09 V1.0", b"Household budget"),
            ("Photo", 6, 0, b"GeoPaint V2.0", b"A photo scrap"),
            ("ReadMe", 9, 0, b"GeoWrite V2.1", b"Read me first"),
        ]
        for s_nm, s_gt, s_gs, s_cl, s_dt in sample_geos_files:
            gcontent = make_geos_file(s_nm, gtype=s_gt, gstruct=s_gs,
                                      class_name=s_cl, data=s_dt)
            img.add_file(s_nm, gcontent)
    return img.finish()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--boot", help="raw boot image for track 34")
    ap.add_argument("--kernal", help="raw Kernal image, added as a file")
    ap.add_argument("--name", default="TIGER", help="volume name")
    ap.add_argument("--load", type=lambda v: int(v, 0), default=0x9800)
    ap.add_argument("--tracks", type=int, default=35)
    ap.add_argument("out")
    a = ap.parse_args()
    boot = open(a.boot, "rb").read() if a.boot else None
    kernal = open(a.kernal, "rb").read() if a.kernal else None
    img = build(boot, a.tracks, kernal, a.load, name=a.name)
    open(a.out, "wb").write(img)
    print("%s: %d tracks, %d bytes" % (a.out, a.tracks, len(img)))


if __name__ == "__main__":
    main()
