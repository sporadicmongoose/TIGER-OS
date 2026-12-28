#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""tigerdisk.py - put a program on a TIGER disk image.

  tigerdisk.py ls   IMAGE [FOLDER]
  tigerdisk.py put  IMAGE PROG.mod "Name" [--kind app|accessory|driver]
                    [--icon FILE]
                    [--version 1.0] [--author NAME] [--info TEXT]
                    [--folder Applications]
                                       (a driver goes where TIGER looks for
                                       it, in place of the one of that name)
  tigerdisk.py copy IMAGE FILE "Name" [--folder USER]     a plain file
  tigerdisk.py start IMAGE "Name"      start this program instead of the
                                       deskTop (no name: the deskTop again)
  tigerdisk.py get  IMAGE FOLDER/NAME OUT

IMAGE is a floppy (.dsk) or hard drive (.vhd) image with TIGER's standard
file system (RBF, as OS-9's). A file of the same name is replaced. The image
is changed in place, and only once everything has worked. HyFS volumes and
partitioned images are refused, not guessed at.
"""
import argparse
import datetime
import os
import sys

SEC = 256


def u16(b, o):
    return b[o] << 8 | b[o + 1]


def u24(b, o):
    return b[o] << 16 | b[o + 1] << 8 | b[o + 2]


def b24(v):
    return bytes((v >> 16 & 255, v >> 8 & 255, v & 255))


def fail(msg):
    sys.exit("tigerdisk: " + msg)


class Volume:
    def __init__(self, path):
        self.path = path
        raw = open(path, "rb").read()
        self.hdr = raw[:len(raw) % SEC]         # a .dsk may have a short header
        self.d = bytearray(raw[len(self.hdr):])
        s0 = self.sec(0)
        self.total, self.map_len = u24(s0, 0), u16(s0, 4)
        self.clu, self.root = u16(s0, 6), u24(s0, 8)
        ok = (0 < self.total <= len(self.d) // SEC and self.clu
              and not self.clu & (self.clu - 1)
              and 0 < self.root < self.total
              and self.map_len * 8 * self.clu >= self.total
              and self.sec(self.root)[0] & 0x80)
        if not ok:
            fail("%s is not a TIGER (RBF) disk image" % path)

    def save(self):
        tmp = self.path + ".tmp"
        with open(tmp, "wb") as f:
            f.write(self.hdr + self.d)
        os.replace(tmp, self.path)

    # sectors and the allocation map (a bit a cluster, 1 = in use)
    def sec(self, n):
        return self.d[n * SEC:(n + 1) * SEC]

    def put(self, n, data):
        assert n * SEC + len(data) <= len(self.d)
        self.d[n * SEC:n * SEC + len(data)] = data

    def used(self, c):
        return self.d[SEC + (c >> 3)] & 0x80 >> (c & 7)

    def mark(self, start, count, on):
        for c in range(start // self.clu, -(-(start + count) // self.clu)):
            if on:
                self.d[SEC + (c >> 3)] |= 0x80 >> (c & 7)
            else:
                self.d[SEC + (c >> 3)] &= ~(0x80 >> (c & 7)) & 255

    def alloc(self, sectors):
        """sectors in one run -> its first sector and its length"""
        need, run = -(-sectors // self.clu), 0
        for c in range(self.total // self.clu):
            run = 0 if self.used(c) else run + 1
            if run == need:
                lsn = (c - need + 1) * self.clu
                self.mark(lsn, need * self.clu, True)
                return lsn, need * self.clu
        fail("no room on the disk for %d sectors in one piece" % sectors)

    # files
    def segs(self, fd):
        b, out = self.sec(fd), []
        for o in range(16, 16 + 48 * 5, 5):
            if not u16(b, o + 3):
                break
            out.append((u24(b, o), u16(b, o + 3)))
        return out

    def size(self, fd):
        return int.from_bytes(self.sec(fd)[9:13], "big")

    def read(self, fd):
        return b"".join(bytes(self.d[s * SEC:(s + n) * SEC])
                        for s, n in self.segs(fd))[:self.size(fd)]

    def entries(self, fd):
        """(the entry's offset in the folder, name, descriptor)"""
        data = self.read(fd)
        for o in range(0, len(data) - 31, 32):
            e = data[o:o + 32]
            if e[0]:
                n = 0
                while n < 28 and not e[n] & 0x80:
                    n += 1
                yield o, bytes(c & 0x7F for c in e[:n + 1]).decode("latin-1"), u24(e, 29)

    def find(self, folder, name):
        return next(((o, fd) for o, n, fd in self.entries(folder)
                     if n.lower() == name.lower()), None)

    def folder(self, path):
        fd = self.root
        for part in filter(None, path.split("/")):
            hit = self.find(fd, part)
            if not hit or not self.sec(hit[1])[0] & 0x80:
                fail("no folder %s on this disk" % path)
            fd = hit[1]
        return fd

    def drivers(self, name):
        """the folder a driver belongs in: where one of its name is, else
        System/Drivers (a launch disk keeps its drivers in System itself)"""
        sys_ = self.folder("System")
        sub = self.find(sys_, "Drivers")
        if sub and self.sec(sub[1])[0] & 0x80 and not (
                self.find(sys_, name) and not self.find(sub[1], name)):
            return "System/Drivers"
        return "System"

    def descriptor(self, attr, size, segs):
        t = datetime.datetime.now()
        b = bytearray(SEC)
        b[0], b[8] = attr, 1
        b[3:8] = bytes((t.year - 1900, t.month, t.day, t.hour, t.minute))
        b[9:13] = size.to_bytes(4, "big")
        b[13:16] = b[3:6]
        for i, (s, n) in enumerate(segs):
            b[16 + i * 5:21 + i * 5] = b24(s) + n.to_bytes(2, "big")
        return bytes(b)

    def patch(self, fd, off, data):
        """32 bytes of a folder (an entry never crosses a sector)"""
        for s, n in self.segs(fd):
            if off < n * SEC:
                self.d[s * SEC + off:s * SEC + off + len(data)] = data
                return
            off -= n * SEC
        raise AssertionError("past the folder's end")

    def write(self, folder, name, data):
        old = self.find(folder, name)
        if old:
            if self.sec(old[1])[0] & 0x80:
                fail("%s is a folder on this disk" % name)
            for s, n in self.segs(old[1]):
                self.mark(s, n, False)
            self.mark(old[1], 1, False)
        nsec = max(1, -(-len(data) // SEC))
        start, got = self.alloc(nsec)
        self.put(start, data + bytes(got * SEC - len(data)))
        fd, _ = self.alloc(1)
        self.put(fd, self.descriptor(0x03, len(data), [(start, got)]))
        nm = bytearray(name.encode("ascii"))
        nm[-1] |= 0x80
        ent = bytes(nm) + bytes(29 - len(nm)) + b24(fd)
        if old:
            return self.patch(folder, old[0], ent)
        raw, size = self.read(folder), self.size(folder)
        off = next((o for o in range(0, size, 32) if not raw[o]), size)
        if off == size:
            segs = self.segs(folder)
            if size + 32 > sum(n for _, n in segs) * SEC:    # one more piece
                if len(segs) == 48:
                    fail("the folder is full")
                s, n = self.alloc(4)
                self.put(s, bytes(n * SEC))
                o = folder * SEC + 16 + len(segs) * 5
                self.d[o:o + 5] = b24(s) + n.to_bytes(2, "big")
            self.d[folder * SEC + 9:folder * SEC + 13] = (size + 32).to_bytes(4, "big")
        self.patch(folder, off, ent)

    def delete(self, folder, name):
        old = self.find(folder, name)
        if old:
            for s, n in self.segs(old[1]):
                self.mark(s, n, False)
            self.mark(old[1], 1, False)
            self.patch(folder, old[0], b"\0")


def icon(path):
    """24 x 21, a line a row, # black -> 63 bytes"""
    rows = [r.rstrip("\r\n") for r in open(path) if r.strip()]
    if len(rows) != 21 or any(len(r) != 24 or set(r) - set("#.") for r in rows):
        fail("%s: an icon is 21 rows of 24 characters, # or ." % path)
    return b"".join(b24(int(r.replace("#", "1").replace(".", "0"), 2)) for r in rows)


def program_file(name, module, kind="app", icon_bits=None, version="1.0",
                 author="", info=""):
    """A program as TIGER keeps it: a directory entry's sector and a GEOS
    file header, then the module."""
    n = u16(module, 2)                          # (its banks after it: tools/mkprog.py)
    if module[:2] != b"\x87\xCD" or n > len(module) or \
            n < len(module) and (len(module) - -(-n // SEC) * SEC) % 8192:
        fail("not a finished module (tools/mkmod.py makes one)")

    def text(s, n, what):
        b = s.encode("ascii", "replace")
        if len(b) > n:
            fail("%s: %d characters at most" % (what, n))
        return b
    b0, b1, de = bytearray(SEC), bytearray(SEC), bytearray(30)
    b0[0:4] = b"GEO\x01"
    de[0] = 0x82
    de[3:19] = text(name, 16, "the name").ljust(16, b"\xA0")
    de[22] = {"app": 6, "accessory": 5, "driver": 4}[kind]
    t = datetime.datetime.now()
    de[23:28] = bytes((t.year % 100, t.month, t.day, t.hour, t.minute))
    de[28:30] = (2 + -(-len(module) // SEC)).to_bytes(2, "big")
    b0[5:35] = de
    b1[0:2] = b"\x00\xFF"
    if icon_bits:
        b1[2:5] = bytes((3, 21, 0xBF))
        b1[5:68] = icon_bits
    cls = text("%s V%s" % (name, version), 19, "the name and version together")
    b1[0x4D:0x4D + len(cls)] = cls
    au = text(author, 19, "the author")
    b1[0x61:0x61 + len(au)] = au
    nf = text(info, 95, "the info text")
    b1[0xA0:0xA0 + len(nf)] = nf
    return bytes(b0 + b1) + bytes(module)


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("ls")
    p.add_argument("image")
    p.add_argument("folder", nargs="?", default="")
    p = sub.add_parser("put")
    for a in ("image", "module", "name"):
        p.add_argument(a)
    p.add_argument("--kind", choices=("app", "accessory", "driver"), default="app")
    p.add_argument("--icon")
    p.add_argument("--version", default="1.0")
    p.add_argument("--author", default="")
    p.add_argument("--info", default="")
    p.add_argument("--folder")
    p = sub.add_parser("copy")
    for a in ("image", "file", "name"):
        p.add_argument(a)
    p.add_argument("--folder", default="USER")
    p = sub.add_parser("start")
    p.add_argument("image")
    p.add_argument("name", nargs="?", default="")
    p = sub.add_parser("delete")
    for a in ("image", "path"):
        p.add_argument(a)
    p = sub.add_parser("get")
    for a in ("image", "path", "out"):
        p.add_argument(a)
    a = ap.parse_args()
    v = Volume(a.image)
    if a.cmd == "ls":
        for _, n, fd in v.entries(v.folder(a.folder)):
            if n not in (".", ".."):
                print("%-29s %s" % (n, "folder" if v.sec(fd)[0] & 0x80 else v.size(fd)))
        return
    if a.cmd == "get":
        folder, _, name = a.path.rpartition("/")
        hit = v.find(v.folder(folder), name)
        if not hit:
            fail("no %s on this disk" % a.path)
        open(a.out, "wb").write(v.read(hit[1]))
        return
    if a.cmd == "delete":
        folder, _, name = a.path.rpartition("/")
        if not v.find(v.folder(folder), name):
            fail("no %s on this disk" % a.path)
        v.delete(v.folder(folder), name)
        v.save()
        return
    if a.cmd == "start":                        # the Autostart file: the name, CR
        if a.name:
            v.write(v.root, "Autostart", a.name.encode("ascii") + b"\r")
        else:
            v.delete(v.root, "Autostart")
        v.save()
        return
    if not 1 <= len(a.name) <= 16 or not a.name.isascii() or "/" in a.name:
        fail("a name is 1 to 16 plain characters, no /")
    if a.cmd == "put":
        if a.folder is None:
            a.folder = "Applications" if a.kind != "driver" else v.drivers(a.name)
        data = program_file(a.name, open(a.module, "rb").read(), a.kind,
                            icon(a.icon) if a.icon else None, a.version, a.author, a.info)
    else:
        data = open(a.file, "rb").read()
    v.write(v.folder(a.folder), a.name, data)
    v.save()
    print("%s: %s in %s, %d bytes" % (a.image, a.name, a.folder or "/", len(data)))


if __name__ == "__main__":
    main()
