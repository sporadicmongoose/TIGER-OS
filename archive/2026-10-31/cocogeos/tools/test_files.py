#!/usr/bin/env python3
"""test_files.py - exercise RBF file system and GEOS file calls in Kernal.

Tests OpenDisk, GetDirHead, PutDirHead, CalcBlksFree, FindFile, FindFTypes,
GetFHdrInfo, ReadFile, OpenRecordFile, PointRecord, and error handling over
geos.dsk on the simulated 6809 CPU and WD1793 floppy controller model.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402
from wd1793 import WD1793, CPU_HZ                            # noqa: E402

BUILD = os.path.join(HERE, "..", "build", "coco2")
KERNAL, GEOS_JT, STACK_TOP, DONE = 0x9800, 0x9810, 0x0400, 0xDEAD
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

IMAGE = open(os.path.join(BUILD, "kernal.bin"), "rb").read()
PRISTINE = open(os.path.join(BUILD, "geos.dsk"), "rb").read()

fails = []


def check(name, ok, detail=""):
    print("  %-56s %s" % (name, "ok" if ok else "FAIL  " + str(detail)))
    if not ok:
        fails.append(name)


class Bus:
    def __init__(self, disk=None):
        self.m = bytearray(65536)
        self.m[KERNAL:KERNAL + len(IMAGE)] = IMAGE
        self.disk = bytearray(PRISTINE if disk is None else disk)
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

    print("CalcBlksFree")
    bus, cpu = call("CalcBlksFree", bus=bus)
    free_blocks = reg16(bus, r4)
    check("CalcBlksFree returns carry clear", err(cpu) is None)
    check("CalcBlksFree reports free sectors (approx 500-600)",
          450 <= free_blocks <= 630, free_blocks)

    print("FindFile")
    # File KERNAL is present on geos.dsk
    bus, cpu = call("FindFile", bus=bus, regs={r6: 0x4000},
                    mem={0x4000: b"KERNAL\x00"})
    check("FindFile for 'KERNAL' succeeds (carry clear, X=0)",
          err(cpu) is None and cpu.x == 0, err(cpu))
    check("r5 points to dirEntryBuf ($8400)", reg16(bus, r5) == dirEntryBuf,
          "$%04X" % reg16(bus, r5))
    kname = bytes(bus.m[dirEntryBuf + 3:dirEntryBuf + 9])
    check("dirEntryBuf has file name 'KERNAL'", kname == b"KERNAL", kname)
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
                    mem={0x4000: b"KERNAL\x00"})
    fd_r1 = reg16(bus, r1)
    bus, cpu = call("ReadFile", bus=bus, regs={r1: fd_r1, r2: 256, r7: 0x5000})
    check("ReadFile returns carry clear and X = 0", err(cpu) is None and cpu.x == 0,
          err(cpu))
    # In geos.dsk, KERNAL starts at $9800 with jump table / reset vector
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

    print("DBGETFILES Interactive File Picker")
    bus_db = Bus()
    desc = bytes([
        0x81,        # DEF_DB_POS | 1
        16, 4, 4,    # DBGETFILES, 4, 4
        5, 17, 8,    # OPEN, 17, 8
        2, 17, 40,   # CANCEL, 17, 40
        0
    ])
    bus_db.m[0x4000:0x4000 + len(desc)] = desc
    bus_db.m[0x5000:0x5020] = b"\x00" * 32

    cpu_db = CPU(bus_db)
    bus_db.cpu = cpu_db
    cpu_db.halt_check = lambda: bus_db.fdc.halted(cpu_db.cycles)
    cpu_db.dp, cpu_db.cc, cpu_db.u = 0, 0x00, 0xBEEF
    cpu_db.s = 0x03FE
    bus_db.m[cpu_db.s], bus_db.m[cpu_db.s + 1] = (DONE >> 8), (DONE & 0xFF)

    # Set r0=0x4000, r5=0x5000, r7=0x0F00 (max=15, type=0), r10=0
    bus_db.m[r0], bus_db.m[r0 + 1] = 0x40, 0x00
    bus_db.m[r5], bus_db.m[r5 + 1] = 0x50, 0x00
    bus_db.m[r7], bus_db.m[r7 + 1] = 0x0F, 0x00
    bus_db.m[r10], bus_db.m[r10 + 1] = 0x00, 0x00

    # Find db_loop address dynamically from kernal.lst
    db_loop_addr = None
    for line in open(os.path.join(BUILD, "kernal.lst")):
        if "db_loop" in line and "ldx" in line and "db_ptr" in line:
            db_loop_addr = int(line.split()[0], 16)
            break

    cpu_db.s = STACK_TOP
    bus_db.m[STACK_TOP], bus_db.m[STACK_TOP + 1] = (DONE >> 8), (DONE & 0xFF)
    cpu_db.pc = JT["DoDlgBox"]
    for _ in range(30000000):
        if bus_db.m[0x016A] != 0:
            if db_loop_addr is not None and cpu_db.pc == db_loop_addr:
                break
            elif 0xD800 <= cpu_db.pc <= 0xE000:
                break
        if bus_db.fdc.busy or bus_db.fdc.intrq_at is not None:
            bus_db.fdc.tick(cpu_db.cycles)
        cpu_db.step()

    dbgf_click_vec = (bus_db.m[0x016A] << 8) | bus_db.m[0x016B]
    check("DoDlgBox registered dbgf_click in otherPressVec", dbgf_click_vec != 0)

    # Find dbgf_top address dynamically from kernal.lst
    dbgf_top_addr = None
    for line in open(os.path.join(BUILD, "kernal.lst")):
        if "dbgf_top" in line and line.strip().endswith("fcb     0"):
            dbgf_top_addr = int(line.split()[0], 16)
            break
    if dbgf_top_addr is None:
        dbgf_top_addr = 0xE353

    # Inspect fileTrScTab
    files = []
    for i in range(7):
        ent = bytes(bus_db.m[fileTrScTab + i * 17:fileTrScTab + (i + 1) * 17])
        clean = ent.split(b"\x00")[0].split(b"\xa0")[0].decode("ascii", "replace")
        files.append(clean)
    check("DBGETFILES populated 7 files in fileTrScTab",
          files == ['GeoWrite', 'GeoPaint', 'TIGER Guide', 'Calc09', 'Terminal', 'SampleDoc', 'Notes'],
          files)

    # Check initial selection at 0x5000
    sel_0 = bytes(bus_db.m[0x5000:0x5020]).split(b"\x00")[0].decode("ascii", "replace")
    check("Initial selection copied to r5 is 'GeoWrite'", sel_0 == "GeoWrite", sel_0)

    # Click row 1 (GeoPaint): x=56, y=55
    mouseXPos, mouseYPos, mouseData = 0xD4, 0xD6, 0xD7
    bus_db.m[mouseXPos], bus_db.m[mouseXPos + 1] = 0, 56
    bus_db.m[mouseYPos] = 55
    bus_db.m[mouseData] = 0

    cpu_db.pc = dbgf_click_vec
    cpu_db.s = 0x03FE
    bus_db.m[cpu_db.s], bus_db.m[cpu_db.s + 1] = (DONE >> 8), (DONE & 0xFF)
    for _ in range(100000):
        if cpu_db.pc == DONE:
            break
        cpu_db.step()

    sel_1 = bytes(bus_db.m[0x5000:0x5020]).split(b"\x00")[0].decode("ascii", "replace")
    check("Clicking row 1 updates selection to 'GeoPaint'", sel_1 == "GeoPaint", sel_1)

    # Scroll Down: click Down arrow in side scroll bar at x=127, y=102
    bus_db.m[mouseXPos], bus_db.m[mouseXPos + 1] = 0, 127
    bus_db.m[mouseYPos] = 102
    bus_db.m[mouseData] = 0

    cpu_db.pc = dbgf_click_vec
    cpu_db.s = 0x03FE
    bus_db.m[cpu_db.s], bus_db.m[cpu_db.s + 1] = (DONE >> 8), (DONE & 0xFF)
    for _ in range(100000):
        if cpu_db.pc == DONE:
            break
        cpu_db.step()

    check("Clicking Down arrow increments dbgf_top to 1", bus_db.m[dbgf_top_addr] == 1, bus_db.m[dbgf_top_addr])

    # Scroll Up: click Up arrow in side scroll bar at x=127, y=42
    bus_db.m[mouseXPos], bus_db.m[mouseXPos + 1] = 0, 127
    bus_db.m[mouseYPos] = 42
    bus_db.m[mouseData] = 0

    cpu_db.pc = dbgf_click_vec
    cpu_db.s = 0x03FE
    bus_db.m[cpu_db.s], bus_db.m[cpu_db.s + 1] = (DONE >> 8), (DONE & 0xFF)
    for _ in range(100000):
        if cpu_db.pc == DONE:
            break
        cpu_db.step()

    check("Clicking Up arrow decrements dbgf_top to 0", bus_db.m[dbgf_top_addr] == 0, bus_db.m[dbgf_top_addr])

    # Double click on row 1 (GeoPaint): click again on row 1 (dblClickCount > 0)
    bus_db.m[mouseXPos], bus_db.m[mouseXPos + 1] = 0, 56
    bus_db.m[mouseYPos] = 55
    bus_db.m[mouseData] = 0
    bus_db.m[0x016F] = 30           # ensure dblClickCount > 0
    cpu_db.pc = dbgf_click_vec
    for _ in range(100000):
        if cpu_db.pc == DONE:
            break
        cpu_db.step()

    check("Double click closes dialog and returns to caller", cpu_db.pc == DONE)
    check("DoDlgBox returns OPEN (5) in r0L", bus_db.m[r0 + 1] == 5, bus_db.m[r0 + 1])
    sel_dbl = bytes(bus_db.m[0x5000:0x5020]).split(b"\x00")[0].decode("ascii", "replace")
    check("Selected file after double-click is 'GeoPaint'", sel_dbl == "GeoPaint", sel_dbl)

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

    # Find symbols dynamically from kernal.lst
    syms = {}
    for line in open(os.path.join(BUILD, "kernal.lst")):
        if "):" in line:
            prefix, rest = line.split("):", 1)
            tokens = rest.split()
            if len(tokens) >= 2:
                label = tokens[1]
                if label in ("dt_duplicate_file", "dt_name_buf", "nm_buf"):
                    try:
                        addr = int(line.split()[0], 16)
                        syms[label] = addr
                    except ValueError:
                        pass

    print("dt_duplicate_file")
    dt_dup_addr = syms.get("dt_duplicate_file", 0xB843)
    dt_name_addr = syms.get("dt_name_buf", 0xECE4)
    nm_addr = syms.get("nm_buf", 0xFA91)

    # Setup memory with source 'RenamedApp' and dest 'DupApp'
    bus_g.m[dt_name_addr:dt_name_addr + 12] = b"RenamedApp\x00\x00"
    bus_g.m[nm_addr:nm_addr + 8] = b"DupApp\x00\x00"

    cpu_dup = CPU(bus_g)
    bus_g.cpu = cpu_dup
    cpu_dup.halt_check = lambda: bus_g.fdc.halted(cpu_dup.cycles)
    cpu_dup.dp, cpu_dup.cc, cpu_dup.u = 0, 0x00, 0xBEEF
    cpu_dup.s = STACK_TOP
    bus_g.m[STACK_TOP], bus_g.m[STACK_TOP + 1] = (DONE >> 8), (DONE & 0xFF)
    cpu_dup.pc = dt_dup_addr
    for _ in range(30000000):
        if cpu_dup.pc == DONE:
            break
        if bus_g.fdc.busy or bus_g.fdc.intrq_at is not None:
            bus_g.fdc.tick(cpu_dup.cycles)
        cpu_dup.step()

    check("dt_duplicate_file succeeds (carry clear)", (cpu_dup.cc & 1) == 0)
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
    # Load GeoWrite from geos.dsk into application memory ($4000)
    bus_app = Bus()
    bus_app, cpu = call("FindFile", bus=bus_app, regs={r6: 0x3000},
                        mem={0x3000: b"GeoWrite\x00"})
    check("FindFile found 'GeoWrite'", err(cpu) is None)
    bus_app, cpu = call("LdFile", bus=bus_app, regs={r9: dirEntryBuf})
    check("LdFile on GeoWrite succeeds", err(cpu) is None)
    # Check that executable code is present at $4050
    code_at_4050 = bytes(bus_app.m[0x4050:0x4058])
    # Should start with LEAX dlg_app,pcr ($30, $8D)
    check("GeoWrite binary loaded at $4050 with valid 6809 code",
          code_at_4050[0] == 0x30 and code_at_4050[1] == 0x8D,
          code_at_4050.hex())



if __name__ == "__main__":
    main()
    print("%d checks failed" % len(fails) if fails
          else "all file operations tests passed")
    sys.exit(1 if fails else 0)
