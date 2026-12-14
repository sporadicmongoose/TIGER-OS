#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""dwserve.py - a small DriveWire server for testing TIGER's DriveWire
driver (kernal/dwdisk.asm, 0.537) in XRoar's Becker port (-cart becker),
the way a FujiNet or a DriveWire 4 server answers a CoCo.

  dwserve.py [--port 65504] [--log FILE] DISK0 [DISK1 ...]

Disk images are flat 256-byte sectors (a .dsk); writes go to the file.
Handles what HDB-DOS and TIGER send: NOP, INIT, TERM, DWINIT, TIME,
READEX/REREADEX, WRITE/REWRITE, READ (DW3), GETSTAT/SETSTAT, the resets."""
import socket
import sys
import time

OP_NOP, OP_INIT, OP_TERM, OP_DWINIT, OP_TIME = 0x00, 0x49, 0x54, 0x5A, 0x23
OP_READ, OP_REREAD, OP_READEX, OP_REREADEX = 0x52, 0x72, 0xD2, 0xF2
OP_WRITE, OP_REWRIT, OP_GETSTA, OP_SETSTA = 0x57, 0x77, 0x47, 0x53
RESETS = (0xFE, 0xFF, 0xF8)
E_CRC, E_NOTRDY, E_UNIT = 0xF3, 0xF6, 0xF0


def main():
    a = sys.argv[1:]
    port, log = 65504, None
    if "--port" in a:
        i = a.index("--port"); port = int(a[i + 1]); del a[i:i + 2]
    if "--log" in a:
        i = a.index("--log"); log = open(a[i + 1], "w", buffering=1); del a[i:i + 2]
    disks = a

    def say(*x):
        if log:
            log.write(" ".join(str(v) for v in x) + "\n")

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port))
    srv.listen(1)
    say("listening", port, disks)
    while True:
        c, _ = srv.accept()
        say("connected")
        try:
            serve(c, disks, say)
        except (ConnectionError, EOFError) as e:
            say("closed", e)
        c.close()


def serve(c, disks, say):
    def get(n):
        b = b""
        while len(b) < n:
            d = c.recv(n - len(b))
            if not d:
                raise EOFError
            b += d
        return b

    def sector(drv, lsn):
        if drv >= len(disks):
            return None
        with open(disks[drv], "rb") as f:
            f.seek(lsn * 256)
            s = f.read(256)
        return s.ljust(256, b"\0") if s else None

    while True:
        op = get(1)[0]
        if op in (OP_NOP,) + RESETS:
            say("nop/reset", hex(op))
            continue
        if op in (OP_INIT, OP_TERM):
            say("init/term", hex(op))
            continue
        if op == OP_DWINIT:
            v = get(1)[0]
            say("dwinit", v)
            c.sendall(b"\x00")
            continue
        if op == OP_TIME:
            t = time.localtime()
            c.sendall(bytes([t.tm_year - 1900, t.tm_mon, t.tm_mday, t.tm_hour, t.tm_min, t.tm_sec]))
            continue
        if op in (OP_GETSTA, OP_SETSTA):
            get(2)
            continue
        if op in (OP_READEX, OP_REREADEX, OP_READ, OP_REREAD):
            d = get(4)
            drv, lsn = d[0], d[1] << 16 | d[2] << 8 | d[3]
            s = sector(drv, lsn)
            err = 0 if s is not None else E_NOTRDY
            s = s or bytes(256)
            if op in (OP_READ, OP_REREAD):            # DW3's READ: an error byte
                if err:                               #   first, then the sector
                    c.sendall(bytes([err]))           #   and its sum
                    say("read", drv, lsn, "err", hex(err))
                    continue
                c.sendall(b"\0" + s + (sum(s) & 0xFFFF).to_bytes(2, "big"))
                say("read", drv, lsn)
                continue
            c.sendall(s)
            ck = int.from_bytes(get(2), "big")
            if not err and ck != sum(s) & 0xFFFF:
                err = E_CRC
            c.sendall(bytes([err]))
            say("readex" if op == OP_READEX else "rereadex", drv, lsn, "err" if err else "", hex(err) if err else "")
            continue
        if op in (OP_WRITE, OP_REWRIT):
            d = get(4)
            drv, lsn = d[0], d[1] << 16 | d[2] << 8 | d[3]
            s = get(256)
            ck = int.from_bytes(get(2), "big")
            err = 0
            if ck != sum(s) & 0xFFFF:
                err = E_CRC
            elif drv >= len(disks):
                err = E_NOTRDY
            else:
                with open(disks[drv], "r+b") as f:
                    f.seek(lsn * 256)
                    f.write(s)
            c.sendall(bytes([err]))
            say("write", drv, lsn, hex(err) if err else "")
            continue
        say("unknown op", hex(op))


if __name__ == "__main__":
    main()
