#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_files.py - exercise RBF file system and GEOS file calls in Kernal.

Tests OpenDisk, GetDirHead, PutDirHead, CalcBlksFree, FindFile, FindFTypes,
GetFHdrInfo, ReadFile, OpenRecordFile, PointRecord, and error handling over
tiger.dsk on the simulated 6809 CPU and WD1793 floppy controller model.
"""
import re
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
from wd1793 import WD1793, CPU_HZ                            # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
KERNAL, GEOS_JT, STACK_TOP, DONE = 0x9800, 0x9810, 0x0400, 0xFF1D
SPT, SECTOR = 18, 256
CURDRIVE, DRIVESTATUS = 0x0148, 0x0149

# GEOS pseudo-registers in direct page (6809 big-endian words)
r0, r1, r2, r3, r4 = 0x00, 0x02, 0x04, 0x06, 0x08
r5, r6, r7, r9, r10 = 0x0A, 0x0C, 0x0E, 0x12, 0x14

# GEOS memory buffers (memmap.inc)
diskBlkBuf   = 0x8000
fileHeader   = 0x8100
curDirHead   = 0x8200
fileTrScTab  = 0x8300
dirEntryBuf  = 0x8400
DrACurDkNm   = 0x841E
isGEOS       = 0x848B
curRecord    = 0x8496
usedRecords  = 0x8497
fileWritten  = 0x8498

# GEOS error codes
FILE_NOT_FOUND, UNOPENED_VLIR, INV_RECORD = 5, 7, 8
STRUCT_MISMAT = 10

JT = {}
for line in open(os.path.join(HERE, "geos_jumptable.txt")):
    a, n = line.split()
    a = int(a[1:], 16)
    if a >= 0xC100:
        JT[n] = GEOS_JT + (a - 0xC100)
_tn = [l.strip() for l in open(os.path.join(HERE, "tiger_jumptable.txt"))
       if l.strip() and not l.startswith("#")]
for _i, _n in enumerate(_tn):              # TIGER's own calls, at TIGER_JT
    JT[_n] = GEOS_JT + 0x200 + 3 * _i

IMAGE = open(os.path.join(BUILD, "kernal720.img"), "rb").read()
PRISTINE = open(os.path.join(BUILD, "tiger.dsk"), "rb").read()
PRISTINE = PRISTINE[len(PRISTINE) % 256:]   # (its JVC header off)   # (0.678: the 720K disk, 80 tracks, two sides: 2026-11-21)

fails = []


SV_BUF = int(re.search(r"^SV_BUF +equ +\$(\w+)", open("include/memmap.inc").read(), re.M)[1], 16)


def check(name, ok, detail=""):
    print("  %-56s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


K2 = {}                                 # (2026-12-28) the Kernal's second part
K2_AT = 0x7000


class Bus:
    def __init__(self, disk=None, parts=True):
        self.m = bytearray(65536)
        # (0.612) as start-up leaves it: the save-under stack empty (sv_sp =
        # SV_BUF, include/memmap.inc); LdApplic empties it, and with sv_sp 0
        # it never would
        self.m[0x1C00], self.m[0x1C01] = SV_BUF >> 8, SV_BUF & 255
        self.m[0x9500:0x9500 + len(IMAGE)] = IMAGE  # (the image starts at MM_BASE)
        if not K2:
            K2.update(kernal_symbols(["k2_src", "k2_adr", "k2_blk", "k2_cur", "k2_slt"]))
        if parts:                               # its piece 1 in the pool, as "Kernal
            p = open(os.path.join(BUILD, "kpart2.bin"), "rb").read()[2048:]
            for i in range(0, len(p), 2048):    # Part 2" leaves them on a floppy's start:
                at = K2_AT - i                  #   each somewhere in the 64K
                self.m[at:at + 2048] = p[i:i + 2048]
                self.m[K2["k2_slt"] + 2 + i // 1024:K2["k2_slt"] + 4 + i // 1024] = at.to_bytes(2, "big")
            self.m[K2["k2_src"]] = 2
            self.m[K2["k2_adr"]:K2["k2_adr"] + 2] = K2_AT.to_bytes(2, "big")
        self.disk = bytearray(PRISTINE if disk is None else disk)
        if len(self.disk) > 35 * 18 * 256:      # (0.678) the 720K system disk:
            self.m[0x848D:0x8492] = bytes([2, 0x0F, 0x0F, 0, 0])   # 80 tracks DS 3.5"
            self.fdc = WD1793(self.disk, tracks=80, sides=2)
        else:                                   # a 156K test volume made here
            self.m[0x848D:0x8492] = bytes([2, 1, 1, 0, 0])
            self.fdc = WD1793(self.disk)
        self.cpu = None

    def read(self, a):
        if 0xFF40 <= a <= 0xFF4B:
            if a == 0xFF40:
                return self.fdc.dskreg_read()
            if a >= 0xFF48:
                return self.fdc.read(a - 0xFF48, self.cpu.cycles)
            return 0xFF
        return self.m[a]

    def write(self, a, v):
        if 0xFF40 <= a <= 0xFF4B:
            if a == 0xFF40:
                self.fdc.dskreg_write(v, self.cpu.cycles)
            elif a >= 0xFF48:
                self.fdc.write(a - 0xFF48, v, self.cpu.cycles)
            return
        self.m[a] = v


def call(name, bus=None, regs=None, mem=None, a=None, b=None, limit=30000000):
    bus = bus if bus is not None else Bus()
    regs = regs or {}
    for r, val in regs.items():
        if isinstance(val, int):
            bus.m[r] = (val >> 8) & 0xFF
            bus.m[r + 1] = val & 0xFF
        elif isinstance(val, (bytes, bytearray)):
            bus.m[r:r + len(val)] = val
    for addr, data in (mem or {}).items():
        bus.m[addr:addr + len(data)] = data
    cpu = CPU(bus)
    bus.cpu = cpu
    cpu.halt_check = lambda: bus.fdc.halted(cpu.cycles)
    cpu.dp, cpu.cc, cpu.u = 0, 0x00, 0xBEEF
    if a is not None:
        cpu.a = a
    if b is not None:
        cpu.b = b
    cpu.s = STACK_TOP - 2
    bus.m[cpu.s], bus.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
    cpu.pc = JT[name]
    for _ in range(limit):
        if cpu.pc == DONE:
            return bus, cpu
        if bus.fdc.busy or bus.fdc.intrq_at is not None:
            bus.fdc.tick(cpu.cycles)
        cpu.step()
    raise RuntimeError("%s did not return in %d steps" % (name, limit))


def kernal_symbols(names):
    """Addresses of Kernal labels, from the build's listing."""
    import re
    out = {}
    for line in open(os.path.join(BUILD, "kernal.lst"), errors="replace"):
        m = re.match(r"([0-9A-F]{4}) \S*\s+\([^)]*\):\d+ {1,12}(\w+)\s", line)
        if m and m.group(2) in names and m.group(2) not in out:
            out[m.group(2)] = int(m.group(1), 16)
    missing = [n for n in names if n not in out]
    if missing:
        sys.exit("kernal.lst lacks %s" % missing)
    return out


def err(cpu):
    return (cpu.x & 0xFF) if cpu.cc & 0x01 else None


def reg16(bus, r):
    return (bus.m[r] << 8) | bus.m[r + 1]


def buf_at(bus, addr, n=SECTOR):
    return bytes(bus.m[addr:addr + n])


def make_geos_file(name, gtype=6, gstruct=0, start_addr=0x4000,
                   end_addr=0x4100, exec_vec=0x4050, class_name=b"TestApp V1.0",
                   data=b"GEOS File Data"):
    # Block 0: Container metadata
    b0 = bytearray(256)
    b0[0:3] = b"GEO"
    b0[3] = 1                         # version
    b0[4] = 1 if gstruct == 1 else 0  # flags

    # 30-byte GEOS directory entry at b0[5:35]
    de = bytearray(30)
    de[0] = 0x82                      # PRG
    nm = name.encode("ascii")[:16]
    de[3:3 + len(nm)] = nm
    for i in range(3 + len(nm), 19):
        de[i] = 0xA0
    de[21] = gstruct
    de[22] = gtype
    de[23:28] = bytes([126, 10, 30, 12, 0])  # date
    de[28:30] = bytes([0, 3])                # 3 blocks
    b0[5:35] = de

    # Block 1: GEOS Header Block
    b1 = bytearray(256)
    b1[0:2] = bytes([0, 0xFF])
    b1[0x47:0x49] = bytes([start_addr & 0xFF, (start_addr >> 8) & 0xFF])  # LE
    b1[0x49:0x4B] = bytes([end_addr & 0xFF, (end_addr >> 8) & 0xFF])      # LE
    b1[0x4B:0x4D] = bytes([exec_vec & 0xFF, (exec_vec >> 8) & 0xFF])      # LE
    b1[0x4D:0x4D + len(class_name)] = class_name

    if gstruct == 0:
        # Sequential: Block 2+ is file data
        ndata = max(256, ((len(data) + 255) // 256) * 256)
        bdata = data + bytes(ndata - len(data))
        return bytes(b0 + b1 + bdata)
    else:
        # VLIR file: Blocks 2 & 3 = record table (127 entries x 4 bytes)
        # Record 0: Block 4, len = 100
        # Record 1: Block 5, len = 200
        rec_tab = bytearray(512)
        rec_tab[0:2] = bytes([4, 0])     # Block 4
        rec_tab[2:4] = bytes([100, 0])   # 100 bytes
        rec_tab[4:6] = bytes([5, 0])     # Block 5
        rec_tab[6:8] = bytes([200, 0])   # 200 bytes

        r0_data = bytes((i * 3 + 1) & 0xFF for i in range(256))
        r1_data = bytes((i * 7 + 2) & 0xFF for i in range(256))
        return bytes(b0 + b1 + rec_tab + r0_data + r1_data)


def main():
    print("OpenDisk / GetDirHead / PutDirHead")
    bus, cpu = call("OpenDisk")
    check("OpenDisk returns carry clear and X = 0", err(cpu) is None and cpu.x == 0)
    check("OpenDisk marks isGEOS = $FF", bus.m[isGEOS] == 0xFF)
    dknm = bytes(bus.m[DrACurDkNm:DrACurDkNm + 5])
    check("volume name copied to DrACurDkNm ('TIGER')", dknm == b"TIGER", dknm)
    check("curDirHead contains RBF identification sector",
          bus.m[curDirHead + 0x11] == 0 and bus.m[curDirHead + 0x12] == 18)  # DD.SPT = 18

    print("the Kernal's second part")
    bus0 = Bus(parts=False)
    bus0, cpu = call("CalcBlksFree", bus=bus0)
    check("not known where it is: carry set, X = 5, nothing else happens",
          err(cpu) == 5 and cpu.s == STACK_TOP and bus0.m[K2["k2_cur"]] == 0, (err(cpu), hex(cpu.s), bus0.m[K2["k2_cur"]]))
    print("CalcBlksFree")
    bus, cpu = call("CalcBlksFree", bus=bus)
    free_blocks = reg16(bus, r4)
    check("CalcBlksFree returns carry clear", err(cpu) is None)
    total = reg16(bus, r3)
    check("CalcBlksFree reports free sectors (some, fewer than the 2880)",
          0 < free_blocks < 2880, free_blocks)
    check("CalcBlksFree reports the disk's total in r3 (2880: 720K)", total == 2880, total)

    print("FindFile")
    # The Kernal's file, .KERNAL (hidden), is on every bootable disk
    bus, cpu = call("FindFile", bus=bus, regs={r6: 0x4000},
                    mem={0x4000: b".KERNAL\x00"})
    check("FindFile for '.KERNAL' succeeds (carry clear, X=0)",
          err(cpu) is None and cpu.x == 0, err(cpu))
    check("r5 points to dirEntryBuf ($8400)", reg16(bus, r5) == dirEntryBuf,
          "$%04X" % reg16(bus, r5))
    kname = bytes(bus.m[dirEntryBuf + 3:dirEntryBuf + 10])
    check("dirEntryBuf has file name '.KERNAL'", kname == b".KERNAL", kname)
    fd_trk = bus.m[r1 + 1]   # r1L track
    fd_sec = bus.m[r1]       # r1H sector
    check("returns valid FD block in r1 (track > 0)", fd_trk > 0, (fd_trk, fd_sec))

    print("FindFile (not found)")
    bus, cpu = call("FindFile", bus=bus, regs={r6: 0x4000},
                    mem={0x4000: b"NO_SUCH_FILE\x00"})
    check("FindFile for non-existent file returns carry set",
          err(cpu) == FILE_NOT_FOUND, err(cpu))

    print("ReadFile")
    # Read the first 256 bytes of KERNAL into $5000 using FindFile's r1
    bus, cpu = call("FindFile", bus=bus, regs={r6: 0x4000},
                    mem={0x4000: b".KERNAL\x00"})
    fd_r1 = reg16(bus, r1)
    bus, cpu = call("ReadFile", bus=bus, regs={r1: fd_r1, r2: 256, r7: 0x5000})
    check("ReadFile returns carry clear and X = 0", err(cpu) is None and cpu.x == 0,
          err(cpu))
    # In tiger.dsk, KERNAL starts at $9800 with jump table / reset vector
    kbytes = buf_at(bus, 0x5000, 16)
    check("ReadFile transferred non-zero data into $5000",
          any(b != 0 for b in kbytes), kbytes[:8].hex())

    # Now create a disk image with GEOS files added via mkrbf
    import mkrbf
    rbf_vol = mkrbf.RBFImage(tracks=35, spt=18, name="GEOS_TEST", reserve_tracks=(34,))
    geos_seq = make_geos_file("AppTest", gtype=6, gstruct=0,
                              class_name=b"TestClass\x00",
                              data=b"GEOS sequential content 12345678")
    rbf_vol.add_file("AppTest", geos_seq)
    geos_vlir = make_geos_file("VlirTest", gtype=7, gstruct=1)
    rbf_vol.add_file("VlirTest", geos_vlir)
    # (0.612) the calls kept in modules since 0.544-0.600 (RenameFile, DupFile,
    # DeleteFile, FreeFile, FindFTypes: File Tools; DupFile through the
    # Toolkit's stub) need their modules on the disk, as every TIGER disk has
    import mkdsk
    for nm, f in (("File Tools", "filetools.mod"), ("Toolkit", "toolkit.mod")):
        rbf_vol.add_file(nm, mkdsk.make_geos_file(nm, gtype=4, gstruct=0,
                         data=open(os.path.join(BUILD, f), "rb").read()))
    test_disk_img = rbf_vol.finish()

    print("GEOS file detection and GetFHdrInfo")
    bus_g = Bus(disk=test_disk_img)
    bus_g, cpu = call("OpenDisk", bus=bus_g)
    check("OpenDisk on GEOS test volume succeeds", err(cpu) is None)

    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4000},
                      mem={0x4000: b"AppTest\x00"})
    check("FindFile found 'AppTest'", err(cpu) is None, err(cpu))
    check("AppTest recognized as GEOS file (gtype=6)",
          bus_g.m[dirEntryBuf + 22] == 6)
    hdr_trk = bus_g.m[dirEntryBuf + 19]
    check("AppTest has non-zero header block pointer", hdr_trk > 0)

    # GetFHdrInfo
    bus_g, cpu = call("GetFHdrInfo", bus=bus_g, regs={r9: dirEntryBuf})
    check("GetFHdrInfo succeeds", err(cpu) is None, err(cpu))
    check("fileHeader populated with GEOS header magic ($00, $FF)",
          bus_g.m[fileHeader] == 0 and bus_g.m[fileHeader + 1] == 0xFF)
    cls_str = bytes(bus_g.m[fileHeader + 0x4D:fileHeader + 0x56])
    check("fileHeader has class string 'TestClass'", cls_str == b"TestClass", cls_str)

    print("FindFTypes")
    # Search for files with GEOS type 6 (APPLICATION), max 10 entries (r7H=10, r7L=6)
    bus_g, cpu = call("FindFTypes", bus=bus_g,
                      regs={r6: 0x5000, r7: (10 << 8) | 6, r10: 0})
    check("FindFTypes finds AppTest (count = 1)", cpu.a == 1, cpu.a)
    found_nm = bytes(bus_g.m[0x5000:0x5007])
    check("FindFTypes returns 'AppTest'", found_nm == b"AppTest", found_nm)

    print("VLIR operations")
    bus_v = Bus(disk=test_disk_img)
    bus_v, cpu = call("OpenDisk", bus=bus_v)
    bus_v, cpu = call("OpenRecordFile", bus=bus_v, regs={r0: 0x4000},
                      mem={0x4000: b"VlirTest\x00"})
    check("OpenRecordFile succeeds", err(cpu) is None, err(cpu))
    check("OpenRecordFile sets usedRecords = 2", bus_v.m[usedRecords] == 2,
          bus_v.m[usedRecords])

    bus_v, cpu = call("PointRecord", bus=bus_v, a=0)
    check("PointRecord(0) succeeds", err(cpu) is None, err(cpu))
    check("curRecord = 0", bus_v.m[curRecord] == 0)

    # ReadRecord on record 0
    bus_v, cpu = call("ReadRecord", bus=bus_v, regs={r2: 100, r7: 0x6000})
    check("ReadRecord(0) succeeds", err(cpu) is None, err(cpu))
    r0_bytes = buf_at(bus_v, 0x6000, 10)
    expected_r0 = bytes((i * 3 + 1) & 0xFF for i in range(10))
    check("ReadRecord(0) content matches record 0 data", r0_bytes == expected_r0,
          (r0_bytes[:6].hex(), expected_r0[:6].hex()))

    bus_v, cpu = call("PointRecord", bus=bus_v, a=1)
    check("PointRecord(1) succeeds", err(cpu) is None, err(cpu))
    check("curRecord = 1", bus_v.m[curRecord] == 1)

    # ReadRecord on record 1
    bus_v, cpu = call("ReadRecord", bus=bus_v, regs={r2: 200, r7: 0x6100})
    check("ReadRecord(1) succeeds", err(cpu) is None, err(cpu))
    r1_bytes = buf_at(bus_v, 0x6100, 10)
    expected_r1 = bytes((i * 7 + 2) & 0xFF for i in range(10))
    check("ReadRecord(1) content matches record 1 data", r1_bytes == expected_r1,
          (r1_bytes[:6].hex(), expected_r1[:6].hex()))

    bus_v, cpu = call("PointRecord", bus=bus_v, a=100)
    check("PointRecord on empty record returns NULL / no error", err(cpu) is None)

    bus_v, cpu = call("CloseRecordFile", bus=bus_v)
    check("CloseRecordFile succeeds", err(cpu) is None)

    print("VLIR error handling")
    bus, cpu = call("PointRecord", bus=bus)
    check("PointRecord with unopened file returns UNOPENED_VLIR",
          err(cpu) == UNOPENED_VLIR, err(cpu))
    bus, cpu = call("CloseRecordFile", bus=bus)
    check("CloseRecordFile with unopened file returns UNOPENED_VLIR",
          err(cpu) == UNOPENED_VLIR, err(cpu))

    # DBGETFILES is the File Selector module now (apps/fsel.asm), loaded from
    # the system disk: tested in the simulator with the whole system
    # (tools/simboot.py), not here.

    print("RenameFile")
    # Rename 'AppTest' to 'RenamedApp' on GEOS test disk
    bus_g, cpu = call("RenameFile", bus=bus_g,
                      regs={r6: 0x4000, r0: 0x4020},
                      mem={0x4000: b"AppTest\x00", 0x4020: b"RenamedApp\x00"})
    check("RenameFile returns carry clear", err(cpu) is None, err(cpu))
    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4020},
                      mem={0x4020: b"RenamedApp\x00"})
    check("FindFile finds renamed file 'RenamedApp'", err(cpu) is None)
    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4000},
                      mem={0x4000: b"AppTest\x00"})
    check("FindFile fails for old name 'AppTest'", err(cpu) == FILE_NOT_FOUND)

    print("DupFile")
    # (2026-12-27) the names past the modules' pages: File Tools (a page bigger
    # now) and the Toolkit are loaded from the pool's start, over $4000
    bus_g, cpu_dup = call("DupFile", bus=bus_g, regs={r6: 0x5000, r7: 0x5020},
                          mem={0x5000: b"RenamedApp\x00", 0x5020: b"DupApp\x00"})
    check("DupFile succeeds (carry clear)", (cpu_dup.cc & 1) == 0)
    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4000},
                      mem={0x4000: b"DupApp\x00"})
    check("FindFile finds duplicate 'DupApp'", err(cpu) is None)
    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4000},
                      mem={0x4000: b"RenamedApp\x00"})
    check("FindFile still finds original 'RenamedApp'", err(cpu) is None)

    print("DeleteFile / FreeFile")
    bus_g, cpu = call("CalcBlksFree", bus=bus_g)
    free_before = reg16(bus_g, r4)

    bus_g, cpu = call("DeleteFile", bus=bus_g, regs={r0: 0x4000},
                      mem={0x4000: b"DupApp\x00"})
    check("DeleteFile returns carry clear", err(cpu) is None)
    bus_g, cpu = call("FindFile", bus=bus_g, regs={r6: 0x4000},
                      mem={0x4000: b"DupApp\x00"})
    check("FindFile confirms 'DupApp' is deleted", err(cpu) == FILE_NOT_FOUND)

    bus_g, cpu = call("CalcBlksFree", bus=bus_g)
    free_after = reg16(bus_g, r4)
    check("CalcBlksFree confirms freed blocks after deletion", free_after > free_before,
          (free_before, free_after))

    print("Application Loader (LdFile / LdApplic)")
    # (0.612) a disk of its own: a classic GEOS application at a fixed address
    # ("GeoWrite", its code at $4050: LEAX n,PCR first) and a TIGER module
    # application ("Hello"); the release disks carry neither any more
    import mkdsk
    ld_vol = mkrbf.RBFImage(tracks=35, spt=18, name="LOAD_TEST", reserve_tracks=(34,))
    gw_data = bytes(0x50) + bytes([0x30, 0x8D, 0x00, 0x10, 0x39]) + bytes(0x100 - 0x55)
    ld_vol.add_file("GeoWrite", mkdsk.make_geos_file("GeoWrite", gtype=6, gstruct=0,
                    start_addr=0x4000, end_addr=0x4100, exec_vec=0x4050, data=gw_data))
    ld_vol.add_file("Hello", mkdsk.make_geos_file("Hello", gtype=6, gstruct=0,
                    module=open(os.path.join(BUILD, "hello.mod"), "rb").read()))
    ld_img = ld_vol.finish()
    bus_app = Bus(disk=ld_img)
    bus_app, cpu = call("FindFile", bus=bus_app, regs={r6: 0x3000},
                        mem={0x3000: b"GeoWrite\x00"})
    check("FindFile found 'GeoWrite'", err(cpu) is None)
    bus_app, cpu = call("LdFile", bus=bus_app, regs={r9: dirEntryBuf})
    check("LdFile on GeoWrite succeeds", err(cpu) is None)
    # Check that executable code is present at $4050
    code_at_4050 = bytes(bus_app.m[0x4050:0x4058])
    # Should start with LEAX dlg_app,pcr ($30, $8D)
    check("GeoWrite binary loaded at $4050 with valid 6809 code",
          code_at_4050[0] == 0x30 and code_at_4050[1] in (0x8C, 0x8D),  # LEAX n,PCR (8- or 16-bit offset)
          code_at_4050.hex())

    print("Application modules (LdApplic: load anywhere, run with appBase)")
    sym = kernal_symbols(("appBase", "app_h"))
    mod = open(os.path.join(BUILD, "hello.mod"), "rb").read()
    bus_m = Bus(disk=ld_img)
    bus_m, cpu = call("FindFile", bus=bus_m, regs={r6: 0x3000},
                      mem={0x3000: b"Hello\x00"})
    check("FindFile found the 'Hello' module app", err(cpu) is None)
    if err(cpu) is not None:
        return                          # (LdApplic would run whatever r9 points at)
    # LdApplic never returns: it starts the app. Run until the CPU reaches
    # the module's entry, wherever the memory manager placed it.
    cpu = CPU(bus_m)
    bus_m.cpu = cpu
    cpu.halt_check = lambda: bus_m.fdc.halted(cpu.cycles)
    cpu.dp, cpu.cc, cpu.u = 0, 0x00, 0xBEEF
    cpu.s = STACK_TOP - 2
    bus_m.m[r9:r9 + 2] = bytes([dirEntryBuf >> 8, dirEntryBuf & 0xFF])
    cpu.pc = JT["LdApplic"]
    entry_off = (mod[9] << 8) | mod[10]
    reached = None
    for _ in range(30000000):
        base = (bus_m.m[sym["appBase"]] << 8) | bus_m.m[sym["appBase"] + 1]
        if base and cpu.pc == base + entry_off:
            reached = base
            break
        if bus_m.fdc.busy or bus_m.fdc.intrq_at is not None:
            bus_m.fdc.tick(cpu.cycles)
        cpu.step()
    check("LdApplic starts the app at its module entry (appBase + M$Exec)",
          reached is not None, "pc=$%04X" % cpu.pc)
    if reached is not None:
        check("the whole module is in memory at appBase",
              bytes(bus_m.m[reached:reached + len(mod)]) == mod, "$%04X" % reached)
        check("appBase is a page from the free pool (not a fixed address)",
              reached & 0xFF == 0 and 0x2800 <= reached < 0x7D00, "$%04X" % reached)  # FREE_POOL
        check("the app's pages are held by a handle",
              bus_m.m[sym["app_h"]] != 0xFF, bus_m.m[sym["app_h"]])



if __name__ == "__main__":
    main()
    print("%d checks failed" % len(fails) if fails
          else "all file operations tests passed")
    sys.exit(1 if fails else 0)
