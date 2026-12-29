#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""hyfs.py - HyFS version 1 (docs/hyfs.md), the reference implementation:
make a volume, folders, files of records, read them back, check a volume.

  hyfs.py format IMAGE SECTORS [--name NAME] [--shift S] [--offset LSN]
  hyfs.py mkdir IMAGE /PATH [--offset LSN]
  hyfs.py put IMAGE /PATH HOSTFILE [--type GEOSTYPE] [--tag TAG] [--offset LSN]
  hyfs.py get IMAGE /PATH HOSTFILE [--offset LSN]
  hyfs.py ls IMAGE [/PATH] [--offset LSN]
  hyfs.py check IMAGE [--offset LSN]
  hyfs.py repair IMAGE [--offset LSN]
  hyfs.py temp IMAGE [RECORD:CLUSTERS ...] [--offset LSN]
  hyfs.py cleartemp IMAGE [--offset LSN]
  hyfs.py boot IMAGE [--offset LSN]   (reserve the 64K bootstrap area)

--offset: the volume's first sector in the image (a partition's start)."""
import random
import struct
import sys

SECT = 256
GROUP = 2048                    # clusters a map sector covers
HDR_MAGIC = b"HyFS"
BANKS, BANK = 16, 32                    # (2026-12-29) the Kernal's banks, behind the volume:
                                        #   16 (128K) unless asked, 32 sectors each
BANK_MAGIC = b"KBNK"                    # the partition's last sector: this, how many, a CRC
POOL_MAGIC = b"POOL"                    # the memory pool, behind them
BOOT_SECTORS = 256                      # (2026-12-26) the bootstrap area: 64K,
                                        #   on every volume (2026-12-27)
VOL_MIN = 2048                          # (2026-12-27) the smallest volume: 512K
K_FILE, K_FOLDER, K_SWAP, K_TEMP, K_SYSTEM = 1, 2, 3, 4, 5
T_HERE, T_INDEX, T_INLINE = 0, 1, 2
INLINE_MAX = 190
REC_HERE = 7
REC_PER_INDEX = 10
EXT_PER_BLOCK = 41
UNWRITTEN = 0x800000
BLOCK_ENTS = 8                  # entries a folder block (or inline) holds at most


class HyFSError(Exception):
    pass


def crc16(data, crc=0xFFFF):
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) if crc & 0x8000 else (crc << 1)
            crc &= 0xFFFF
    return crc


def seal(sec):
    """the CRC into a sector's last two bytes"""
    sec[0xFE:0x100] = struct.pack(">H", crc16(sec[:0xFE]))
    return sec


def sound(sec):
    return struct.unpack(">H", bytes(sec[0xFE:0x100]))[0] == crc16(sec[:0xFE])


def fold(b):
    if 0x61 <= b <= 0x7A:
        return b - 0x20
    if 0xE0 <= b <= 0xFE and b != 0xF7:
        return b - 0x20
    return b


def name_hash(name):
    h = 0
    for b in name:
        h = ((h << 5) | (h >> 11)) & 0xFFFF
        h ^= fold(b)
    return h


def same_name(a, b):
    return len(a) == len(b) and all(fold(x) == fold(y) for x, y in zip(a, b))


def u24(b):
    return (b[0] << 16) | (b[1] << 8) | b[2]


def p24(v):
    return bytes(((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF))


class Volume:
    def __init__(self, img, offset=0):
        self.img = img                  # a bytearray (the whole image)
        self.off = offset
        self.read_header()

    # -- sectors
    def rd(self, lsn):
        p = (self.off + lsn) * SECT
        if p + SECT > len(self.img):
            raise HyFSError("sector %d past the image" % lsn)
        return bytearray(self.img[p:p + SECT])

    def wr(self, lsn, sec):
        assert len(sec) == SECT
        p = (self.off + lsn) * SECT
        self.img[p:p + SECT] = sec

    # -- the header
    def read_header(self):
        h = self.rd(0)
        if bytes(h[0:4]) != HDR_MAGIC:
            raise HyFSError("not a HyFS volume")
        if h[4] != 1:
            raise HyFSError("HyFS version %d: this reads version 1" % h[4])
        if not sound(h):
            raise HyFSError("the volume header's CRC is wrong")
        self.h = h
        self.shift = h[6]
        self.spc = 1 << self.shift
        self.sectors = struct.unpack(">I", h[8:12])[0]
        self.root = struct.unpack(">I", h[12:16])[0]
        z = h[0x80:0x90]
        self.z_start = struct.unpack(">I", z[0:4])[0]
        self.z_clusters = u24(z[4:7])
        self.z_free = u24(z[7:10])
        self.z_map = struct.unpack(">I", z[10:14])[0]
        self.z_groups = struct.unpack(">H", z[14:16])[0]

    def write_header(self):
        h = self.h
        h[0x80 + 7:0x80 + 10] = p24(self.z_free)
        seal(h)
        self.wr(0, h)
        self.wr(self.sectors - 1, h)

    # -- clusters
    def c_lsn(self, c):
        return self.z_start + (c << self.shift)

    def addr(self, c):
        return c                        # zone 0: the address is the number

    def used(self, c):
        s = self.rd(self.z_map + c // GROUP)
        i = c % GROUP
        return bool(s[i >> 3] & (0x80 >> (i & 7)))

    def _mark(self, c, n, on):
        g_touched = set()
        while n:
            g = c // GROUP
            s = self.rd(self.z_map + g)
            while n and c // GROUP == g:
                i = c % GROUP
                bit = 0x80 >> (i & 7)
                was = bool(s[i >> 3] & bit)
                if was == on:
                    raise HyFSError("cluster %d already %s" % (c, "used" if on else "free"))
                s[i >> 3] = (s[i >> 3] | bit) if on else (s[i >> 3] & ~bit)
                self.z_free += -1 if on else 1
                c += 1
                n -= 1
            self.wr(self.z_map + g, s)
            g_touched.add(g)
        for g in g_touched:
            self.summarise(g)
        self.write_header()             # (its free count)

    def summarise(self, g):
        """a group's free count and longest free run, from its map sector"""
        s = self.rd(self.z_map + g)
        free = run = best = 0
        for i in range(GROUP):
            if s[i >> 3] & (0x80 >> (i & 7)):
                run = 0
            else:
                free += 1
                run += 1
                best = max(best, run)
        gt = self.z_map + self.z_groups + (g * 4) // SECT
        t = self.rd(gt)
        o = (g * 4) % SECT
        t[o:o + 4] = struct.pack(">HH", free, min(best, 0xFFFF))
        self.wr(gt, t)

    def group_info(self, g):
        gt = self.z_map + self.z_groups + (g * 4) // SECT
        t = self.rd(gt)
        o = (g * 4) % SECT
        return struct.unpack(">HH", t[o:o + 4])

    def alloc(self, n, near=0):
        """n clusters: the smallest free run of n or more in a group whose
        summary says it has one (the groups from near's on); else the free
        clusters from the start, as several extents"""
        if n <= 0:
            return []
        if n > self.z_free:
            raise HyFSError("the volume is full")
        g0 = near // GROUP
        for g in list(range(g0, self.z_groups)) + list(range(0, g0)):
            free, longest = self.group_info(g)
            if longest < n and longest != 0xFFFF:
                continue
            s = self.rd(self.z_map + g)
            runs, run_s = [], None
            for i in range(GROUP + 1):
                c = g * GROUP + i
                busy = i == GROUP or c >= self.z_clusters or (s[i >> 3] & (0x80 >> (i & 7)))
                if not busy and run_s is None:
                    run_s = c
                elif busy and run_s is not None:
                    runs.append((c - run_s, run_s))
                    run_s = None
            fits = [x for x in runs if x[0] >= n]
            if fits:
                ln, st = min(fits)
                self._mark(st, n, True)
                return [(st, n)]
        if n > GROUP:                   # (2026-12-26) one run over several
            bits = bytearray()          #   groups: a big swap file
            for g in range(self.z_groups):
                m = self.rd(self.z_map + g)
                for i in range(GROUP):
                    bits.append(1 if (m[i >> 3] & (0x80 >> (i & 7))) else 0)
            del bits[self.z_clusters:]
            run_s, run_n = 0, 0
            for c, busy in enumerate(bits):
                if busy:
                    run_s, run_n = c + 1, 0
                else:
                    run_n += 1
                    if run_n == n:
                        self._mark(run_s, n, True)
                        return [(run_s, n)]
        # no one run: the longest ones, as several extents
        out = []
        left = n
        for g in range(self.z_groups):
            if not left:
                break
            s = self.rd(self.z_map + g)
            for i in range(GROUP):
                c = g * GROUP + i
                if c >= self.z_clusters:
                    break
                if not (s[i >> 3] & (0x80 >> (i & 7))):
                    if out and out[-1][0] + out[-1][1] == c:
                        out[-1] = (out[-1][0], out[-1][1] + 1)
                    else:
                        out.append((c, 1))
                    left -= 1
                    if not left:
                        break
        for st, ln in out:
            self._mark(st, ln, True)
        return out

    def free(self, extents):
        for st, ln in extents:
            self._mark(st, ln & ~UNWRITTEN, False)

    # -- descriptors
    def rd_desc(self, a):
        d = self.rd(self.c_lsn(a))
        if bytes(d[0:2]) != b"RD" or not sound(d):
            raise HyFSError("descriptor %d is damaged" % a)
        return d

    def wr_desc(self, a, d):
        self.wr(self.c_lsn(a), seal(d))

    def new_desc(self, kind, parent, when, gtype=0, owner=0, perms=0o750):
        a = self.alloc(1)[0][0]
        d = bytearray(SECT)
        d[0:2] = b"RD"
        d[2] = 1
        d[3] = kind
        d[4:6] = struct.pack(">H", owner)
        d[6:8] = struct.pack(">H", perms)
        for o in (0x0A, 0x11, 0x18):
            d[o:o + 7] = when
        d[0x20:0x24] = struct.pack(">I", parent if parent is not None else a)
        d[0x24] = gtype
        d[0x27] = T_INLINE if self.spc > 1 else T_HERE   # (2026-12-21)
        self.wr_desc(a, d)
        return a

    # -- records
    def _entries(self, d):
        """[(record number, its 24 bytes, where: ('d', offset) or ('i', cluster, offset))]"""
        out = []
        if d[0x27] == T_HERE:
            for r in range(REC_HERE):
                o = 0x40 + 24 * r
                out.append((r, bytes(d[o:o + 24]), ("d", o)))
        elif d[0x27] == T_INDEX:
            c = u24(d[0x28:0x2B])
            been = set()                # (2026-12-29: a chain that bites its tail)
            while c:
                s = self.rd(self.c_lsn(c))
                if c in been or bytes(s[0:2]) != b"RI" or not sound(s):
                    raise HyFSError("index block %d is damaged" % c)
                been.add(c)
                for k in range(REC_PER_INDEX):
                    o = 8 + 24 * k
                    out.append((s[2] + k, bytes(s[o:o + 24]), ("i", c, o)))
                c = u24(s[3:6])
        return out

    def _extents(self, e):
        n = e[8]
        if n == 0:
            return []
        if n in (1, 2):
            ex = [(u24(e[10:13]), u24(e[13:16]))]
            if n == 2:
                ex.append((u24(e[16:19]), u24(e[19:22])))
            return ex
        if n == 0x80:
            out = []
            c = u24(e[10:13])
            been = set()
            while c:
                s = self.rd(self.c_lsn(c))
                if c in been or bytes(s[0:2]) != b"RX" or not sound(s):
                    raise HyFSError("extent block %d is damaged" % c)
                been.add(c)
                for k in range(s[2]):
                    o = 8 + 6 * k
                    out.append((u24(s[o:o + 3]), u24(s[o + 3:o + 6])))
                c = u24(s[3:6])
            return out
        raise HyFSError("a record entry with %d extents" % n)

    def _ext_blocks(self, e):
        out = []
        if e[8] == 0x80:
            c = u24(e[10:13])
            while c:
                out.append(c)
                c = u24(self.rd(self.c_lsn(c))[3:6])
        return out

    def sync_entry(self, a):
        """a file's entry in its folder brought up to date (size, type)"""
        d = self.rd_desc(a)
        if d[3] == K_FOLDER:
            return
        fa = struct.unpack(">I", d[0x20:0x24])[0]
        ents = self.entries(fa)
        for i, e in enumerate(ents):
            if e[1] == a:
                ents[i] = (e[0], a, d[3], e[3], d[0x24], struct.unpack(">I", d[0x2B:0x2F])[0])
                if ents[i] != e:
                    self._set_entries(fa, ents)
                return

    def records(self, a):
        d = self.rd_desc(a)
        if d[0x27] == T_INLINE:
            n = struct.unpack(">I", d[0x2B:0x2F])[0]
            return {0: (b"\0\0\0\0", n)} if d[0x26] else {}
        out = {}
        for r, e, _ in self._entries(d):
            if e[9] & 1:
                out[r] = (e[4:8], struct.unpack(">I", e[0:4])[0])
        return out

    def read_record(self, a, r=0):
        d = self.rd_desc(a)
        if d[0x27] == T_INLINE:
            if r != 0 or not d[0x26]:
                raise HyFSError("no record %d" % r)
            n = struct.unpack(">I", d[0x2B:0x2F])[0]
            return bytes(d[0x40:0x40 + n])
        for rr, e, _ in self._entries(d):
            if rr == r and e[9] & 1:
                size = struct.unpack(">I", e[0:4])[0]
                data = bytearray()
                for st, ln in self._extents(e):
                    if ln & UNWRITTEN:
                        data += bytes((ln & ~UNWRITTEN) * self.spc * SECT)
                        continue
                    for k in range(ln * self.spc):
                        data += self.rd(self.c_lsn(st) + k)
                    if len(data) >= size:
                        break
                return bytes(data[:size])
        raise HyFSError("no record %d" % r)

    def _write_entry(self, a, d, where, e):
        if where[0] == "d":
            d[where[1]:where[1] + 24] = e
        else:
            s = self.rd(self.c_lsn(where[1]))
            s[where[2]:where[2] + 24] = e
            self.wr(self.c_lsn(where[1]), seal(s))

    def _to_table(self, a, d):
        """an inline descriptor's record 0 into a table of its own"""
        if d[0x27] != T_INLINE:
            return d
        n = struct.unpack(">I", d[0x2B:0x2F])[0]
        old = bytes(d[0x40:0x40 + n]) if d[0x26] else None
        d[0x40:0xFE] = bytes(0xFE - 0x40)
        d[0x27] = T_HERE
        d[0x26] = 0
        d[0x2B:0x2F] = bytes(4)
        self.wr_desc(a, d)
        if old is not None:
            self.write_record(a, 0, old, sync=False)
            d = self.rd_desc(a)
        return d

    def _need_index(self, a, d, r):
        """the table grown into index blocks until record r has a place"""
        if d[0x27] == T_HERE and r < REC_HERE:
            return d
        if d[0x27] == T_HERE:          # move records 0-6 into index blocks
            here = [bytes(d[0x40 + 24 * k:0x40 + 24 * k + 24]) for k in range(REC_HERE)]
            blocks = []
            for b in range((max(r, REC_HERE - 1)) // REC_PER_INDEX + 1):
                c = self.alloc(1, a)[0][0]
                s = bytearray(SECT)
                s[0:2] = b"RI"
                s[2] = b * REC_PER_INDEX
                blocks.append([c, s])
            for k, e in enumerate(here):
                b, i = divmod(k, REC_PER_INDEX)
                blocks[b][1][8 + 24 * i:8 + 24 * i + 24] = e
            for k in range(len(blocks)):
                if k + 1 < len(blocks):
                    blocks[k][1][3:6] = p24(blocks[k + 1][0])
                self.wr(self.c_lsn(blocks[k][0]), seal(blocks[k][1]))
            d[0x40:0x40 + 24 * REC_HERE] = bytes(24 * REC_HERE)
            d[0x27] = T_INDEX
            d[0x28:0x2B] = p24(blocks[0][0])
            self.wr_desc(a, d)
            return d
        # index blocks: more at the end while r is past them
        c = u24(d[0x28:0x2B])
        last = None
        while c:
            s = self.rd(self.c_lsn(c))
            last = (c, s)
            c = u24(s[3:6])
        while last[1][2] + REC_PER_INDEX <= r:
            nc = self.alloc(1, a)[0][0]
            s = bytearray(SECT)
            s[0:2] = b"RI"
            s[2] = last[1][2] + REC_PER_INDEX
            self.wr(self.c_lsn(nc), seal(s))
            last[1][3:6] = p24(nc)
            self.wr(self.c_lsn(last[0]), seal(last[1]))
            last = (nc, s)
        return d

    def write_record(self, a, r, data, tag=b"\0\0\0\0", sync=True):
        """record r's bytes replaced (new clusters, switched in, the old ones freed)"""
        if not 0 <= r <= 254:
            raise HyFSError("records are 0-254")
        d = self.rd_desc(a)
        if d[0x27] == T_INLINE and r == 0 and len(data) <= INLINE_MAX and tag == b"\0\0\0\0" \
                and self.spc > 1:
            d[0x40:0xFE] = bytes(0xFE - 0x40)
            d[0x40:0x40 + len(data)] = data
            d[0x26] = 1
            d[0x2B:0x2F] = struct.pack(">I", len(data))
            self.wr_desc(a, d)
            if sync:
                self.sync_entry(a)
            return
        d = self._to_table(a, d)
        d = self._need_index(a, d, r)
        csz = self.spc * SECT
        nclus = (len(data) + csz - 1) // csz
        exts = self.alloc(nclus, a) if nclus else []
        pos = 0
        for st, ln in exts:              # the data first
            for k in range(ln * self.spc):
                chunk = data[pos + k * SECT:pos + (k + 1) * SECT]
                self.wr(self.c_lsn(st) + k, bytearray(chunk) + bytearray(SECT - len(chunk)))
            pos += ln * csz
        e = bytearray(24)
        e[0:4] = struct.pack(">I", len(data))
        e[4:8] = tag
        e[9] = 1
        if len(exts) <= 2:
            e[8] = len(exts)
            for k, (st, ln) in enumerate(exts):
                e[10 + 6 * k:16 + 6 * k] = p24(st) + p24(ln)
        else:
            blocks = []
            for b in range(0, len(exts), EXT_PER_BLOCK):
                c = self.alloc(1, a)[0][0]
                s = bytearray(SECT)
                s[0:2] = b"RX"
                part = exts[b:b + EXT_PER_BLOCK]
                s[2] = len(part)
                for k, (st, ln) in enumerate(part):
                    s[8 + 6 * k:14 + 6 * k] = p24(st) + p24(ln)
                blocks.append([c, s])
            for k in range(len(blocks)):
                if k + 1 < len(blocks):
                    blocks[k][1][3:6] = p24(blocks[k + 1][0])
                self.wr(self.c_lsn(blocks[k][0]), seal(blocks[k][1]))
            e[8] = 0x80
            e[10:13] = p24(blocks[0][0])
        d = self.rd_desc(a)
        old = None
        for rr, oe, where in self._entries(d):
            if rr == r:
                old = oe
                self._write_entry(a, d, where, bytes(e))
                break
        d[0x26] = max(d[0x26], r + 1)
        total = sum(struct.unpack(">I", ee[0:4])[0] for _, ee, _ in self._entries(d) if ee[9] & 1)
        d[0x2B:0x2F] = struct.pack(">I", total)
        self.wr_desc(a, d)              # the switch: one write
        if old is not None and old[9] & 1:
            self.free(self._extents(old))
            self.free([(c, 1) for c in self._ext_blocks(old)])
        if sync:
            self.sync_entry(a)

    def delete_record(self, a, r):
        d = self.rd_desc(a)
        if d[0x27] == T_INLINE:
            if r == 0:
                d[0x26] = 0
                d[0x2B:0x2F] = bytes(4)
                self.wr_desc(a, d)
            return
        for rr, e, where in self._entries(d):
            if rr == r and e[9] & 1:
                self._write_entry(a, d, where, bytes(24))
                self.wr_desc(a, d)
                d = self.rd_desc(a)
                total = sum(n for _, n in self.records(a).values())
                d[0x2B:0x2F] = struct.pack(">I", total)
                self.wr_desc(a, d)
                self.free(self._extents(e))
                self.free([(c, 1) for c in self._ext_blocks(e)])
                self.sync_entry(a)
                return

    def all_clusters(self, a):
        """every cluster the file at a uses (its descriptor too)"""
        out = [(a, 1)]
        d = self.rd_desc(a)
        if d[0x27] == T_INDEX:
            self._entries(d)            # (raises if the chain is damaged)
            c = u24(d[0x28:0x2B])
            while c:
                out.append((c, 1))
                c = u24(self.rd(self.c_lsn(c))[3:6])
        if d[0x27] != T_INLINE:
            for _, e, _ in self._entries(d):
                if e[9] & 1:
                    out += [(s, l & ~UNWRITTEN) for s, l in self._extents(e)]
                    out += [(c, 1) for c in self._ext_blocks(e)]
        return out

    # -- folders
    def entries(self, fa):
        """a folder's entries: [(name, descriptor, kind, flags, gtype, size)]"""
        d = self.rd_desc(fa)
        if d[3] != K_FOLDER:
            raise HyFSError("not a folder")
        raw = self.read_record(fa, 0) if d[0x26] else b""
        out = []
        if d[0x27] == T_INLINE:
            blocks = [raw]
        else:
            blocks = [raw[i:i + SECT] for i in range(0, len(raw), SECT)]
            for b in blocks:
                if not sound(b):
                    raise HyFSError("a folder block of %d is damaged" % fa)
        for b in blocks:
            o = 0
            lim = len(b) if d[0x27] == T_INLINE else 0xFE
            while o < lim and b[o]:
                ln, nl = b[o], b[o + 1]
                da = struct.unpack(">I", b[o + 4:o + 8])[0]
                if da:
                    out.append((bytes(b[o + 15:o + 15 + nl]), da, b[o + 8], b[o + 9],
                                b[o + 10], struct.unpack(">I", b[o + 11:o + 15])[0]))
                o += ln
        return out

    def _pack(self, ents):
        """entries -> blocks of 256 bytes, CRC'd, or the inline bytes"""
        raw = [self._entry(*e) for e in ents]
        if sum(map(len, raw)) <= INLINE_MAX and len(raw) <= BLOCK_ENTS and self.spc > 1:
            return b"".join(raw), True      # (2026-12-21: S = 0, never: TIGER's view)
        if not raw:
            return b"", False               # (an empty folder: no block)
        blocks = []
        cur = bytearray()
        k = 0
        for r in raw:
            if len(cur) + len(r) > 0xFE or k == BLOCK_ENTS:
                k = 0
                blocks.append(seal(cur + bytearray(SECT - len(cur))))
                cur = bytearray()
            cur += r
            k += 1
        blocks.append(seal(cur + bytearray(SECT - len(cur))))
        return b"".join(blocks), False

    @staticmethod
    def _entry(name, da, kind, flags, gtype, size):
        e = bytearray(15)
        e[0] = 15 + len(name)
        e[1] = len(name)
        e[2:4] = struct.pack(">H", name_hash(name))
        e[4:8] = struct.pack(">I", da)
        e[8] = kind
        e[9] = flags
        e[10] = gtype
        e[11:15] = struct.pack(">I", size)
        return bytes(e) + name

    def _set_entries(self, fa, ents):
        data, inline = self._pack(ents)
        d = self.rd_desc(fa)
        if inline:
            if d[0x27] != T_INLINE:      # back into the descriptor
                for _, e, _ in self._entries(d):
                    if e[9] & 1:
                        self.free(self._extents(e))
                        self.free([(c, 1) for c in self._ext_blocks(e)])
                if d[0x27] == T_INDEX:
                    c = u24(d[0x28:0x2B])
                    while c:
                        nxt = u24(self.rd(self.c_lsn(c))[3:6])
                        self.free([(c, 1)])
                        c = nxt
                d[0x27] = T_INLINE
            d[0x40:0xFE] = bytes(0xFE - 0x40)
            d[0x40:0x40 + len(data)] = data
            d[0x26] = 1 if data else 0
            d[0x2B:0x2F] = struct.pack(">I", len(data))
            d[0x38:0x3C] = struct.pack(">I", len(ents))
            self.wr_desc(fa, d)
        else:
            if d[0x27] == T_INLINE:
                d[0x27] = T_HERE
                d[0x40:0xFE] = bytes(0xFE - 0x40)
                d[0x26] = 0
                self.wr_desc(fa, d)
            self.write_record(fa, 0, data, sync=False)
            d = self.rd_desc(fa)
            d[0x38:0x3C] = struct.pack(">I", len(ents))
            self.wr_desc(fa, d)

    def find(self, fa, name):
        for e in self.entries(fa):
            if same_name(e[0], name):
                return e
        return None

    def walk(self, path):
        a = self.root
        for part in [p for p in path.encode().split(b"/") if p]:
            e = self.find(a, part)
            if e is None:
                raise HyFSError("%s: not found" % path)
            a = e[1]
        return a

    def _parent(self, path):
        parts = [p for p in path.encode().split(b"/") if p]
        if not parts:
            raise HyFSError("no name")
        fa = self.walk("/" + "/".join(p.decode() for p in parts[:-1]))
        name = parts[-1]
        if len(name) > 255 or b"/" in name or b"\0" in name:
            raise HyFSError("a name of 1-255 bytes, no / or 0")
        return fa, name

    def _add(self, fa, name, da, kind, gtype, size):
        ents = self.entries(fa)
        if any(same_name(e[0], name) for e in ents):
            raise HyFSError("%s is there already" % name.decode(errors="replace"))
        ents.append((name, da, kind, 0, gtype, size))
        self._set_entries(fa, ents)

    def mkdir(self, path, when=bytes(7)):
        fa, name = self._parent(path)
        if self.find(fa, name):
            e = self.find(fa, name)
            if e[2] == K_FOLDER:
                return e[1]
            raise HyFSError("%s is a file" % path)
        da = self.new_desc(K_FOLDER, fa, when, perms=0o755)
        self._add(fa, name, da, K_FOLDER, 0, 0)
        return da

    def makedirs(self, path, when=bytes(7)):
        cur = ""
        a = self.root
        for p in [p for p in path.split("/") if p]:
            cur += "/" + p
            a = self.mkdir(cur, when)
        return a

    def put(self, path, data, gtype=0, tag=b"\0\0\0\0", when=bytes(7), records=None):
        """a file: record 0 = data, or records = {n: (bytes, tag)}"""
        fa, name = self._parent(path)
        old = self.find(fa, name)
        if old:
            self.remove(path)
        da = self.new_desc(K_FILE, fa, when, gtype, perms=0o640)
        if records is None:
            records = {0: (data, tag)}
        for r in sorted(records):
            dat, tg = records[r]
            self.write_record(da, r, dat, tg, sync=False)
        if len(records) > 1:
            d = self.rd_desc(da)
            d[0x25] = 1
            self.wr_desc(da, d)
        size = struct.unpack(">I", self.rd_desc(da)[0x2B:0x2F])[0]
        self._add(fa, name, da, K_FILE, gtype, size)
        return da

    # -- (2026-12-26) temporary files: memory backed by the filesystem.
    # A temporary file is a descriptor of kind 4 in no folder: the header's
    # $10 names the first, each one's $38 the next (0: the last). Its
    # records are a program's memory handles; HyGrow gives a record room
    # without writing it (extents marked unwritten), HyRuns lists the
    # sectors, and the memory manager pages to them as raw sectors. The
    # chain is emptied when the volume is next used after a start-up, so a
    # crash leaves nothing behind. No swap file, no swap partition.
    # -- (2026-12-26) the bootstrap area: 64K (256 sectors) in one run,
    # named by the header at $28 (its first cluster, 4) and $2C (its
    # clusters, 3); every volume has one (2026-12-27). The file system's own, as the map is: no file,
    # no folder entry, never sized by anyone. The memory manager pages the
    # second 64K of the 24-bit space ($010000-$01FFFF) to it with raw
    # sectors from the moment the HyFS reader is loaded, before anything
    # can be allocated: the system's loaded-when-needed pieces live there.
    def boot_area(self):
        """(first LSN, sectors) of the bootstrap area, or None"""
        c = struct.unpack(">I", self.h[0x28:0x2C])[0]
        n = u24(self.h[0x2C:0x2F])
        if not c or not n:
            return None
        return (self.c_lsn(c), n * self.spc)

    def bank_area(self):
        """(2026-12-29) the Kernal's banks: (their first LSN, sectors), or
        None. They lie behind the volume's last sector, so nothing here can
        reach them; the header only says where"""
        n = struct.unpack(">H", self.h[0x34:0x36])[0]
        return (struct.unpack(">I", self.h[0x30:0x34])[0], n) if n else None

    def bank(self, k, data=None):
        """bank k (8K) read, or written (a tool's way in: never the file system's)"""
        ba = self.bank_area()
        if not ba or not 0 <= k < ba[1] // BANK:
            raise HyFSError("no bank %d" % k)
        o = (self.off + ba[0] + k * BANK) * SECT
        if data is None:
            return bytes(self.img[o:o + BANK * SECT])
        if len(data) > BANK * SECT:
            raise HyFSError("%d bytes are more than a bank" % len(data))
        self.img[o:o + BANK * SECT] = bytes(data) + bytes(BANK * SECT - len(data))

    def pool_area(self):
        """(2026-12-29) the memory pool behind the Kernal's banks: (its first
        LSN, its units of 2K), or None"""
        ba = self.bank_area()
        if not ba or ba[1] <= BANKS * BANK:
            return None
        at, n = ba[0] + BANKS * BANK, (ba[1] - BANKS * BANK) // 8
        t = self.img[(self.off + at) * SECT:][:8]
        return (at, n) if t == POOL_MAGIC + bytes([1, 0]) + n.to_bytes(2, "big") else None

    def pool_runs(self):
        """what is in the pool's table: [(program, record, run, unit, units)]"""
        pa = self.pool_area()
        if not pa:
            return []
        t = self.img[(self.off + pa[0] + 1) * SECT:][:7 * SECT]
        out = []
        for i in range(0, len(t), 8):
            e = t[i:i + 8]
            if e[0] == 0xFF:
                break
            if e[0]:
                out.append((e[0], e[1], e[2], e[4] * 256 + e[5], e[6] * 256 + e[7]))
        return out

    def add_boot(self):
        """the bootstrap area reserved (formatting, or an older volume)"""
        if self.boot_area():
            return self.boot_area()
        n = (BOOT_SECTORS + self.spc - 1) // self.spc
        runs = self.alloc(n, self.z_clusters - 1)   # (at the far end: the
                                                    #   folders stay near the map)
        if len(runs) != 1:
            self.free(runs)
            raise HyFSError("no run of %d clusters free for the bootstrap area" % n)
        self.h[0x28:0x2C] = struct.pack(">I", runs[0][0])
        self.h[0x2C:0x2F] = p24(n)
        self.write_header()
        return self.boot_area()

    def temps(self):
        """the temporary files' descriptors, in chain order"""
        out, a = [], struct.unpack(">I", self.h[0x10:0x14])[0]
        while a:
            if a in out:
                raise HyFSError("the temporary files' chain loops")
            out.append(a)
            a = struct.unpack(">I", self.rd_desc(a)[0x38:0x3C])[0]
        return out

    def make_temp(self, when=bytes(7)):
        """a new temporary file (kind 4, hidden and system, no records), put
        first in the chain -> its descriptor"""
        if self.spc != 1:
            raise HyFSError("temporary files want 256-byte clusters")
        a = self.new_desc(K_TEMP, self.root, when, perms=0o600)
        d = self.rd_desc(a)
        d[0x08] = 0x03
        d[0x27] = T_HERE
        d[0x38:0x3C] = self.h[0x10:0x14]
        self.wr_desc(a, d)
        self.h[0x10:0x14] = struct.pack(">I", a)
        self.write_header()
        return a

    def _set_extents(self, a, r, exts, size, tag):
        """record r's entry: these extents (an extent block chain if more
        than two; the old chain's blocks freed, not the old extents)"""
        d = self.rd_desc(a)
        d = self._need_index(a, d, r)
        e = bytearray(24)
        e[0:4] = struct.pack(">I", size)
        e[4:8] = tag
        e[9] = 1
        if len(exts) <= 2:
            e[8] = len(exts)
            for k, (st, ln) in enumerate(exts):
                e[10 + 6 * k:16 + 6 * k] = p24(st) + p24(ln)
        else:
            blocks = []
            for b in range(0, len(exts), EXT_PER_BLOCK):
                c = self.alloc(1, a)[0][0]
                s = bytearray(SECT)
                s[0:2] = b"RX"
                part = exts[b:b + EXT_PER_BLOCK]
                s[2] = len(part)
                for k, (st, ln) in enumerate(part):
                    s[8 + 6 * k:14 + 6 * k] = p24(st) + p24(ln)
                blocks.append([c, s])
            for k in range(len(blocks)):
                if k + 1 < len(blocks):
                    blocks[k][1][3:6] = p24(blocks[k + 1][0])
                self.wr(self.c_lsn(blocks[k][0]), seal(blocks[k][1]))
            e[8] = 0x80
            e[10:13] = p24(blocks[0][0])
        d = self.rd_desc(a)
        old = None
        for rr, oe, where in self._entries(d):
            if rr == r:
                old = oe
                self._write_entry(a, d, where, bytes(e))
                break
        d[0x26] = max(d[0x26], r + 1)
        total = sum(struct.unpack(">I", ee[0:4])[0] for _, ee, _ in self._entries(d) if ee[9] & 1)
        d[0x2B:0x2F] = struct.pack(">I", total)
        self.wr_desc(a, d)
        if old is not None and old[9] & 1:
            self.free([(c, 1) for c in self._ext_blocks(old)])

    def grow(self, a, r, n):
        """HyGrow: record r (made if it is not there) given n more clusters,
        not written: they read as zeros (bit 23 of each new extent's count).
        A run next to the record's last unwritten extent extends it."""
        if not 0 <= r <= 254:
            raise HyFSError("records are 0-254")
        d = self.rd_desc(a)
        exts, size, tag = [], 0, b"\0\0\0\0"
        for rr, e, _ in self._entries(d):
            if rr == r and e[9] & 1:
                exts = self._extents(e)
                size = struct.unpack(">I", e[0:4])[0]
                tag = bytes(e[4:8])
        near = a
        if exts:
            st, ln = exts[-1]
            near = st + (ln & ~UNWRITTEN)
        for st, ln in self.alloc(n, near):
            if exts and exts[-1][1] & UNWRITTEN and \
                    exts[-1][0] + (exts[-1][1] & ~UNWRITTEN) == st and \
                    (exts[-1][1] & ~UNWRITTEN) + ln < UNWRITTEN:
                exts[-1] = (exts[-1][0], exts[-1][1] + ln)
            else:
                exts.append((st, ln | UNWRITTEN))
        size += n * self.spc * SECT
        self._set_extents(a, r, exts, size, tag)

    def runs(self, a, r):
        """HyRuns: record r's sectors as runs: (first LSN, sectors, unwritten)"""
        d = self.rd_desc(a)
        for rr, e, _ in self._entries(d):
            if rr == r and e[9] & 1:
                return [(self.c_lsn(st), (ln & ~UNWRITTEN) * self.spc, bool(ln & UNWRITTEN))
                        for st, ln in self._extents(e)]
        raise HyFSError("no record %d" % r)

    def delete_temp(self, a):
        """a temporary file deleted at once (no Trash): out of the chain,
        every cluster freed"""
        chain = self.temps()
        if a not in chain:
            raise HyFSError("%d is not a temporary file" % a)
        nxt = self.rd_desc(a)[0x38:0x3C]
        i = chain.index(a)
        if i == 0:
            self.h[0x10:0x14] = nxt
            self.write_header()
        else:
            p = chain[i - 1]
            d = self.rd_desc(p)
            d[0x38:0x3C] = nxt
            self.wr_desc(p, d)
        self.free(self.all_clusters(a))

    def clear_temps(self):
        """(start-up) every temporary file deleted"""
        for a in self.temps():
            self.free(self.all_clusters(a))
        self.h[0x10:0x14] = bytes(4)
        self.write_header()

    def get(self, path, r=0):
        return self.read_record(self.walk(path), r)

    def remove(self, path):
        fa, name = self._parent(path)
        ents = self.entries(fa)
        for i, e in enumerate(ents):
            if same_name(e[0], name):
                if e[2] == K_FOLDER and self.entries(e[1]):
                    raise HyFSError("the folder is not empty")
                self.free(self.all_clusters(e[1]))
                del ents[i]
                self._set_entries(fa, ents)
                return
        raise HyFSError("%s: not found" % path)

    # -- the check
    def check(self):
        """every structure sound; the map as the files use it. A list of
        problems (empty: sound)"""
        probs = []
        if not sound(self.rd(self.sectors - 1)) or self.rd(self.sectors - 1) != self.rd(0):
            probs.append("the header's copy differs")
        ba = self.bank_area()           # (2026-12-29)
        if ba and (ba[0] < self.sectors or ba[1] % BANK):
            probs.append("the Kernal's banks are inside the volume, or not whole")
        pa = self.pool_area()
        if ba and ba[1] > BANKS * BANK and not pa:
            probs.append("the memory pool has no table")
        used = sorted((u, n, p) for p, r, k, u, n in self.pool_runs() if r != 0xFF)
        for (u, n, p), (w, _, q) in zip(used, used[1:] + [(pa[1] if pa else 0, 0, 0)]):
            if u < 1 or not n or u + n > w:
                probs.append("the memory pool: unit %d, %d units of program %d are not its own" % (u, n, p))
        seen = {}
        been = {}                       # (2026-12-29) descriptors reached: the first path

        def take(c, n, who):
            for k in range(n):
                if c + k in seen:
                    probs.append("cluster %d used by %s and %s" % (c + k, seen[c + k], who))
                seen[c + k] = who

        def visit(a, path, parent):
            if a in been:               # (a folder in itself: it ran round for ever)
                probs.append("%s: is the same as %s" % (path, been[a]))
                return
            been[a] = path
            try:
                d = self.rd_desc(a)
            except HyFSError as e:
                probs.append("%s: %s" % (path, e))
                return
            if struct.unpack(">I", d[0x20:0x24])[0] != parent:
                probs.append("%s: its folder address is wrong" % path)
            try:
                for c, n in self.all_clusters(a):
                    take(c, n, path)
                for r, (tag, size) in self.records(a).items():
                    if len(self.read_record(a, r)) != size:
                        probs.append("%s: record %d is short" % (path, r))
            except HyFSError as e:
                probs.append("%s: %s" % (path, e))
                return
            if d[3] == K_FOLDER:
                try:
                    ents = self.entries(a)
                except HyFSError as e:
                    probs.append("%s: %s" % (path, e))
                    return
                if struct.unpack(">I", d[0x38:0x3C])[0] != len(ents):
                    probs.append("%s: its count of entries is wrong" % path)
                for name, da, kind, fl, gt, size in ents:
                    sub = path.rstrip("/") + "/" + name.decode(errors="replace")
                    try:
                        dd = self.rd_desc(da)
                        if dd[3] != kind:
                            probs.append("%s: the entry's kind differs" % sub)
                        # (2026-12-21) an entry's size may lag its descriptor's
                        # (TIGER's view writes the descriptor; the entry is
                        # brought up to date when its block is next written):
                        # the descriptor counts, so it is not a fault
                    except HyFSError:
                        pass
                    visit(da, sub, a)

        visit(self.root, "/", self.root)
        bc = struct.unpack(">I", self.h[0x28:0x2C])[0]   # (2026-12-26)
        if bc:
            take(bc, u24(self.h[0x2C:0x2F]), "the bootstrap area")
        if not bc or u24(self.h[0x2C:0x2F]) * self.spc < BOOT_SECTORS:
            probs.append("no 64K bootstrap area (hyfs.py boot adds one)")
        try:                            # (2026-12-26) the temporary files
            for a in self.temps():
                visit(a, "(temporary %d)" % a, self.root)
        except HyFSError as e:
            probs.append(str(e))
        free = 0
        for c in range(self.z_clusters):
            u = self.used(c)
            if u and c not in seen:
                probs.append("cluster %d marked used, in no file" % c)
            if not u and c in seen:
                probs.append("cluster %d in %s, marked free" % (c, seen[c]))
            free += not u
        if free != self.z_free:
            probs.append("free clusters: the header says %d, the map %d" % (self.z_free, free))
        for g in range(self.z_groups):
            have, at = self.group_info(g), self.z_map + self.z_groups + g * 4 // SECT
            old = bytearray(self.rd(at))
            self.summarise(g)
            now = self.group_info(g)
            self.wr(at, old)            # (check writes nothing)
            if now != have:
                probs.append("group %d's summary was wrong" % g)
        return probs

    # -- the repair (2026-12-29)
    def repair(self, when=bytes(7)):
        """what check() finds put right, as far as nothing can be lost by it.
        -> (what was done, what is left). docs/hyfs.md, "Check and repair"."""
        done, left = [], []
        seen, been, damaged = set(), set(), [False]

        def clusters(a):
            """the file's clusters, or None: damaged, or past the zone"""
            try:
                out = [c + k for c, n in self.all_clusters(a) for k in range(n)]
            except (HyFSError, struct.error):
                return None
            return out if all(0 <= c < self.z_clusters for c in out) else None

        def home(a):
            return struct.unpack(">I", self.rd_desc(a)[0x20:0x24])[0]

        def visit(a, path, parent):
            been.add(a)
            cl = clusters(a)
            if cl is None:
                left.append("%s: damaged, left as it is" % path)
                damaged[0] = True
                return
            twice = [c for c in cl if c in seen]
            if twice:
                left.append("%s: %d clusters are another file's too" % (path, len(twice)))
            seen.update(cl)
            d = self.rd_desc(a)
            if struct.unpack(">I", d[0x20:0x24])[0] != parent:
                d[0x20:0x24] = struct.pack(">I", parent)
                self.wr_desc(a, d)
                done.append("%s: its folder address put right" % path)
            if d[3] != K_FOLDER:
                return
            try:
                ents = self.entries(a)
            except HyFSError as e:
                left.append("%s: %s" % (path, e))
                damaged[0] = True
                return
            keep = []
            for e in ents:
                sub = path.rstrip("/") + "/" + e[0].decode(errors="replace")
                try:
                    dd = self.rd(self.c_lsn(e[1])) if 0 <= e[1] < self.z_clusters else b"no"
                except HyFSError:
                    dd = b"no"
                if bytes(dd[0:2]) != b"RD":
                    done.append("%s: named no file, taken out" % sub)
                    continue
                if not sound(dd):       # (a file whose descriptor is damaged: kept)
                    left.append("%s: damaged, left as it is" % sub)
                    damaged[0] = True
                    been.add(e[1])
                    keep.append(e)
                    continue
                if e[1] in been or e[1] in [k[1] for k in keep]:
                    done.append("%s: another entry's file, taken out" % sub)
                    continue
                if home(e[1]) != a and named_by_home(e[1]):
                    done.append("%s: belongs in another folder, taken out" % sub)
                    continue
                if dd[3] != e[2]:
                    e = (e[0], e[1], dd[3]) + tuple(e[3:])
                    done.append("%s: the entry's kind put right" % sub)
                keep.append(e)
            if keep != ents:
                self.repair_entries(a, keep)
            elif struct.unpack(">I", d[0x38:0x3C])[0] != len(ents):
                d[0x38:0x3C] = struct.pack(">I", len(ents))
                self.wr_desc(a, d)
                done.append("%s: its count of entries put right" % path)
            for e in keep:
                if e[1] not in been:
                    visit(e[1], path.rstrip("/") + "/" + e[0].decode(errors="replace"), a)

        def named_by_home(a):
            """the folder the descriptor says it is in has an entry for it"""
            try:
                return any(e[1] == a for e in self.entries(home(a)))
            except (HyFSError, struct.error):
                return False

        visit(self.root, "/", self.root)
        bc = struct.unpack(">I", self.h[0x28:0x2C])[0]
        seen.update(range(bc, bc + u24(self.h[0x2C:0x2F])) if bc else ())
        try:
            for a in self.temps():
                seen.update(clusters(a) or ())
        except HyFSError as e:
            left.append(str(e))
            damaged[0] = True
        # files no folder names: a sound descriptor in a cluster marked used
        # that nothing has. Folders first, as they may name the others
        lost = []
        for kind, all_ in ((K_FOLDER, False), (K_FOLDER, True), (K_FILE, True)):
            for c in range(self.z_clusters):
                if c in seen or not self.used(c):
                    continue
                try:
                    if self.rd_desc(c)[3] != kind:
                        continue
                except (HyFSError, struct.error):
                    continue
                cl = clusters(c)
                if cl is None or any(x in seen or not self.used(x) for x in cl):
                    continue
                if not all_ and self.lost_inside(c, seen):
                    continue            # (another lost folder names it)
                lost.append(c)
                visit(c, "(lost %d)" % c, home(c))
        # the map, as the files use it. Nothing is freed while something is
        # damaged: its clusters are not known
        freed = 0
        for g in range(self.z_groups):
            s = old = self.rd(self.z_map + g)
            s = bytearray(s)
            for i in range(min(GROUP, self.z_clusters - g * GROUP)):
                bit = 0x80 >> (i & 7)
                if g * GROUP + i in seen:
                    s[i >> 3] |= bit
                elif s[i >> 3] & bit and not damaged[0]:
                    s[i >> 3] &= ~bit
                    freed += 1
            if s != old:
                self.wr(self.z_map + g, s)
                done.append("group %d's map put right" % g)
            have = self.group_info(g)
            self.summarise(g)
            if self.group_info(g) != have and s == old:
                done.append("group %d's summary put right" % g)
        if freed:
            done.append("%d clusters in no file freed" % freed)
        free = sum(not self.used(c) for c in range(self.z_clusters))
        same = sound(self.rd(self.sectors - 1)) and self.rd(self.sectors - 1) == self.rd(0)
        if free != self.z_free or not same:
            self.z_free = free
            self.write_header()
            done.append("the header put right")
        if lost:                        # the found ones into /Lost Files
            if self.find(self.root, b"Lost Files") is None:
                self.mkdir("/Lost Files", when)
            fa = self.walk("/Lost Files")
            n = 0
            for a in lost:
                while True:
                    n += 1
                    name = b"Found %d" % n
                    if self.find(fa, name) is None:
                        break
                d = self.rd_desc(a)
                d[0x20:0x24] = struct.pack(">I", fa)
                d[0x09] &= ~2           # (not in the Trash)
                self.wr_desc(a, d)
                self._add(fa, name, a, d[3], d[0x24], struct.unpack(">I", d[0x2B:0x2F])[0])
                done.append("/Lost Files/%s: a %s no folder named" % (name.decode(), "folder" if d[3] == K_FOLDER else "file"))
        return done, left

    def lost_inside(self, a, seen):
        """a lost folder's own folder is lost too, and has an entry for it"""
        f = struct.unpack(">I", self.rd_desc(a)[0x20:0x24])[0]
        try:
            return f != a and f not in seen and self.used(f) and any(e[1] == a for e in self.entries(f))
        except (HyFSError, struct.error, IndexError):
            return False

    def repair_entries(self, a, ents):
        """a folder's entries written into the blocks it has: no cluster is
        taken or freed, as the map is not to be trusted yet"""
        data, inline = self._pack(ents)
        d = self.rd_desc(a)
        if inline and d[0x27] != T_INLINE:
            data, inline = seal(bytearray(data.ljust(SECT, b"\0"))), False     # (they'd fit there; they stay in a block)
        if d[0x27] == T_INLINE:
            d[0x40:0xFE] = data.ljust(0xFE - 0x40, b"\0")
            d[0x26] = 1 if data else 0
            d[0x2B:0x2F] = struct.pack(">I", len(data))
            d[0x38:0x3C] = struct.pack(">I", len(ents))
            self.wr_desc(a, d)
            return
        ex = [c + k for r, e, _ in self._entries(d) if r == 0 for c, n in self._extents(e) for k in range(n & ~UNWRITTEN)]
        lsns = [self.c_lsn(c) + k for c in ex for k in range(self.spc)]
        size = struct.unpack(">I", d[0x2B:0x2F])[0]
        for i, lsn in enumerate(lsns[:(size + SECT - 1) // SECT]):
            b = data[i * SECT:(i + 1) * SECT]
            self.wr(lsn, bytearray(b) if b else seal(bytearray(SECT)))
        d[0x38:0x3C] = struct.pack(">I", len(ents))
        self.wr_desc(a, d)


def a_after(c):
    return c + 1


def fmt_time(t):
    return bytes(struct.pack(">HBBBBB", *t)) if t else bytes(7)


def format_volume(img, sectors, name=b"Hard disk", shift=0, offset=0, when=bytes(7), vid=None):
    """an empty volume of `sectors` sectors at `offset` in img (grown if short)"""
    if sectors < VOL_MIN:
        raise HyFSError("too small: a HyFS volume is at least 512K (%d sectors)" % VOL_MIN)
    spc = 1 << shift
    need = (offset + sectors) * SECT
    if len(img) < need:
        img.extend(bytes(need - len(img)))
    for lsn in range(sectors):          # (the metadata area cleared below)
        pass
    # the map's size depends on the clusters, which depend on the map's size:
    groups = 1
    while True:
        gt = (groups * 4 + SECT - 1) // SECT
        meta = max(1 + groups + gt, 1 + (sectors + GROUP - 1) // GROUP)  # (TIGER's RBF view's map)
        start = (meta + spc - 1) // spc * spc
        if shift == 0:                  # (2026-12-21) TIGER's writable view:
            start = (start + 7) // 8 * 8  #   the zone's first sector a multiple of 8
        clusters = (sectors - 1 - start) // spc
        if clusters <= 0:
            raise HyFSError("too small for a volume")
        if clusters > 0xFFFFFF:
            raise HyFSError("more than one zone: version 1 makes one (use a larger cluster)")
        g2 = (clusters + GROUP - 1) // GROUP
        if g2 <= groups:
            break
        groups = g2
    base = offset * SECT
    img[base:base + start * SECT] = bytes(start * SECT)
    img[base + (sectors - 1) * SECT:base + sectors * SECT] = bytes(SECT)
    for g in range(groups):             # the map: bits past the end used
        s = bytearray(SECT)
        for i in range(GROUP):
            if g * GROUP + i >= clusters:
                s[i >> 3] |= 0x80 >> (i & 7)
        img[base + (1 + g) * SECT:base + (2 + g) * SECT] = s
    h = bytearray(SECT)
    h[0:4] = HDR_MAGIC
    h[4] = 1
    h[6] = shift
    h[7] = 1
    h[8:12] = struct.pack(">I", sectors)
    h[0x14:0x1B] = when
    h[0x1B:0x22] = when
    h[0x23:0x27] = struct.pack(">I", vid if vid is not None else random.getrandbits(32))
    h[0x27] = 13
    nm = name[:63]
    h[0x40:0x40 + len(nm)] = nm
    z = h[0x80:0x90]
    z[0:4] = struct.pack(">I", start)
    z[4:7] = p24(clusters)
    z[7:10] = p24(clusters)
    z[10:14] = struct.pack(">I", 1)
    z[14:16] = struct.pack(">H", groups)
    h[0x80:0x90] = z
    seal(h)
    img[base:base + SECT] = h
    img[base + (sectors - 1) * SECT:base + sectors * SECT] = h
    v = Volume(img, offset)
    for g in range(groups):
        v.summarise(g)
    root = v.new_desc(K_FOLDER, None, when, perms=0o755)
    v.h[0x0C:0x10] = struct.pack(">I", root)
    v.root = root
    v.write_header()
    v.add_boot()                        # (2026-12-26; always: 2026-12-27)
    return v


def banks_on(img, sectors, offset=0):
    """how many banks a partition of `sectors` sectors keeps at its end: its
    last sector says so itself, whatever a format has made of the rest"""
    p = (offset + sectors - 1) * SECT
    m = img[p:p + SECT]
    if len(m) < SECT or m[0:4] != BANK_MAGIC or not sound(m):
        return 0
    n = m[4] * 256 + m[5]
    return n if n * BANK + 1 + VOL_MIN <= sectors else 0


def format_partition(img, sectors, banks=None, offset=0, **kw):
    """(2026-12-29) a partition made ready: `banks` of 8K for the Kernal at its
    end (0: none, 2047 at most: 16MB), the rest a HyFS volume. banks None: what is there
    stays, contents and all; a number: that many, their contents kept as far
    as they go on lying in the same place (from the end)"""
    old = banks_on(img, sectors, offset)
    n = old if banks is None else banks
    if not 0 <= n <= 2047:
        raise HyFSError("0 to 2047 banks")
    size = sectors - (n * BANK + 1 if n else 0)
    keep = [bytes(img[(offset + sectors - 1 - (old - k) * BANK) * SECT:][:BANK * SECT]) for k in range(old)]
    v = format_volume(img, size, offset=offset, **kw)
    end = (offset + sectors) * SECT
    if len(img) < end:
        img.extend(bytes(end - len(img)))
    if not n:
        if old:                         # (turned off: the marker goes)
            img[end - SECT:end] = v.rd(size - 1)
        return v
    v.h[0x30:0x34] = struct.pack(">I", size)
    v.h[0x34:0x36] = struct.pack(">H", n * BANK)
    v.write_header()
    for k in range(n):                  # (bank 0 stays bank 0)
        v.bank(k, keep[k] if k < old else b"")
    if n > BANKS:                       # the memory pool: empty, its table's first sector
        v.bank(BANKS, POOL_MAGIC + bytes([1, 0]) + ((n - BANKS) * 4).to_bytes(2, "big") + bytes(248) + b"\xFF" * 1792)
    m = bytearray(SECT)
    m[0:4] = BANK_MAGIC
    m[4:6] = n.to_bytes(2, "big")
    img[end - SECT:end] = seal(m)
    return v


def main():
    a = sys.argv[1:]
    def opt(name, conv=str, default=None):
        if name in a:
            i = a.index(name)
            v = conv(a[i + 1])
            del a[i:i + 2]
            return v
        return default
    offset = opt("--offset", lambda s: int(s, 0), 0)
    if not a:
        sys.exit(__doc__)
    cmd = a[0]
    if cmd == "format":
        name = opt("--name", str, "Hard disk").encode()
        shift = opt("--shift", int, 0)
        img_path, sectors = a[1], int(a[2], 0)
        try:
            img = bytearray(open(img_path, "rb").read())
        except FileNotFoundError:
            img = bytearray()
        v = format_volume(img, sectors, name, shift, offset)
        open(img_path, "wb").write(img)
        print("%s: HyFS, %d sectors, %d clusters of %d bytes" % (img_path, sectors, v.z_clusters, v.spc * SECT))
        return
    img = bytearray(open(a[1], "rb").read())
    v = Volume(img, offset)
    if cmd == "mkdir":
        v.makedirs(a[2])
    elif cmd == "put":
        gtype = opt("--type", lambda s: int(s, 0), 0)
        tag = opt("--tag", lambda s: s.encode().ljust(4)[:4], b"\0\0\0\0")
        v.put(a[2], open(a[3], "rb").read(), gtype, tag)
    elif cmd == "temp":                 # (2026-12-26) temp RECORD:CLUSTERS ...
        da = v.make_temp()
        for spec in a[2:]:
            r, n = (int(x, 0) for x in spec.split(":"))
            v.grow(da, r, n)
        print("temporary file %d: %s" % (da, ", ".join(
            "record %d: %s" % (r, v.runs(da, r)) for r in sorted(v.records(da)))))
    elif cmd == "boot":                 # (2026-12-26) the bootstrap area
        print("bootstrap area: LSN %d, %d sectors" % v.add_boot())
    elif cmd == "cleartemp":
        v.clear_temps()
    elif cmd == "get":
        open(a[3], "wb").write(v.get(a[2]))
        return
    elif cmd == "ls":
        fa = v.walk(a[2] if len(a) > 2 else "/")
        for name, da, kind, fl, gt, size in v.entries(fa):
            print("%s %8d  %s" % ("d" if kind == K_FOLDER else "-", size, name.decode(errors="replace")))
        return
    elif cmd == "repair":               # (2026-12-29)
        done, left = v.repair()
        for x in done:
            print(x)
        for x in left:
            print("LEFT: " + x)
        print("%d things put right, %d left" % (len(done), len(left)))
    elif cmd == "check":
        p = v.check()
        for x in p:
            print(x)
        print("sound" if not p else "%d problems" % len(p))
        sys.exit(1 if p else 0)
    else:
        sys.exit(__doc__)
    open(a[1], "wb").write(img)


if __name__ == "__main__":
    main()
