#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_terminal.py - the terminal on handles 0-2 (apps/terminal.asm, through
Handles) in sim6809: the real Kernal and its loader. The keyboard is a list
here (GetNextChar answered), the screen is read as the text calls made (each
PutChar's character and place)."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(os.path.join(HERE, ".."))
import mkdsk                                                 # noqa: E402
import mkrbf                                                 # noqa: E402
import test_files as T                                       # noqa: E402

N = {}
for f in ("tty.inc", "file.inc"):
    for ln in open("include/" + f):
        m_ = re.match(r"(\w+)\s+equ\s+(\$?)(\w+)", ln)
        if m_:
            N[m_.group(1)] = int(m_.group(3), 16 if m_.group(2) else 10)
V = mkrbf.RBFImage(tracks=35, spt=18, name="TERM", reserve_tracks=(34,))
for nm, f in (("File Tools", "filetools.mod"), ("Handles", "fdlib.mod"), ("Terminal", "terminal.mod")):
    V.add_file(nm, mkdsk.make_geos_file(nm, gtype=4, gstruct=0, data=open(os.path.join(T.BUILD, f), "rb").read()))
bus = T.Bus(disk=V.finish())
m = bus.m
bus, cpu = T.call("OpenDisk", bus=bus)
m[0x85FB:0x85FE] = bytes((1, 0, 192))                       # scrWidth, scrHeight: 256 x 192
m[0x2800:0x6000] = b"\xFF" * 0x3800                          # (the pool as real memory may be)
CODE, P1, REC, DATA = 0x0600, 0x0620, 0x0700, 0x0900
keys, chars, bad = [], [], []
draws = [T.JT[n] for n in ("PutChar", "Rectangle", "InvertRectangle")]
N["r11"], N["r1H"] = 0x16, 0x02                         # (include/geosregs.inc)


def tty(name, a=0, b=0, x=0, y=0):
    m[CODE:CODE + 4] = bytes((0xBD, T.JT["TTYCall"] >> 8, T.JT["TTYCall"] & 255, N[name]))
    c = T.CPU(bus)
    bus.cpu = c
    c.halt_check = lambda: bus.fdc.halted(c.cycles)
    c.dp, c.cc, c.a, c.b, c.x, c.y, c.u, c.s = 0, 0, a, b, x, y, 0x1234, T.STACK_TOP - 2
    c.pc = CODE
    for _ in range(6000000):
        if c.pc == CODE + 4:
            break
        if c.pc == T.JT["GetNextChar"]:                      # the keyboard
            c.a = keys.pop(0) if keys else 0
            c.pc = m[c.s] << 8 | m[c.s + 1]
            c.s += 2
            continue
        if c.pc in draws:                                    # no screen here: what
            if c.pc == T.JT["PutChar"]:                      # is drawn is noted,
                at = N["r11"]                                # not drawn
                chars.append((c.a, (m[at] << 8 | m[at + 1]) // 4, (m[N["r1H"]] - 5) // 8))
            c.a, c.b, c.x, c.y = 0xBF, 0xFF, 0xFFFF, 0xFFFF  # (the real ones keep none)
            c.pc = m[c.s] << 8 | m[c.s + 1]
            c.s += 2
            continue
        if bus.fdc.busy or bus.fdc.intrq_at is not None:
            bus.fdc.tick(c.cycles)
        c.step()
    else:
        raise SystemExit("%s did not return: pc %04X keys %r chars %r bad %r" % (name, c.pc, keys, screen(), bad))
    if c.u != 0x1234 or c.s != T.STACK_TOP - 2:
        bad.append(name + ": U or S changed")
    return (c.x if c.cc & 1 else None), c.a, c.b, c.x, c.y


def is_(what, got, want):
    if got != want:
        bad.append("%s: %r, not %r" % (what, got, want))


def screen():
    """the characters drawn since the last look: {row: text}"""
    rows = {}
    for ch, x, y in chars:
        line = rows.setdefault(y, {})
        line[x] = chr(ch)
    chars.clear()
    return {y: "".join(l.get(i, " ") for i in range(max(l) + 1)) for y, l in rows.items()}


def wr(h, data):
    m[DATA:DATA + len(data)] = data
    e, _, _, _, y = tty("TTY_WRITE", a=h, x=DATA, y=len(data))
    return -e if e else y


def rd(h, n=255):
    e, _, _, _, y = tty("TTY_READ", a=h, x=DATA, y=n)
    return -e if e else bytes(m[DATA:DATA + y])


is_("write to 1", wr(1, b"Hello\r\n\x1b[3;5HTIGER"), 18)
is_("on the screen", screen(), {0: "Hello", 2: "    TIGER"})
is_("2 is the same terminal", wr(2, b"!"), 1)
is_("the cursor went on", screen(), {2: " " * 9 + "!"})
keys.extend(b"ls\x1d\x1dcat\r")
is_("a line typed", rd(0), b"cat\n")
is_("echoed", "cat" in screen().get(2, ""), True)
keys.extend(b"\0\0\0o\0\0k\0\r")                            # (waited for: the cursor is shown)
is_("a line waited for", rd(0), b"ok\n")
is_("echoed too", "ok" in str(screen()), True)
keys.extend((ord("x"), 0xE3))                                # x, CLEAR+C
is_("interrupt", rd(0), -N["TTY_EINTR"])
keys.extend(b"ab\r")
is_("in pieces", (rd(0, 1), rd(0, 9)), (b"a", b"b\n"))
screen()

m[REC] = N["TIO_SIZE"]
is_("getattr", tty("TTY_GETATTR", a=0, x=REC)[0], None)
lflag = m[REC + N["TIO_LFLAG"] + 1]
is_("cooked, echoing", lflag & (N["ICANON"] | N["ECHO"]), N["ICANON"] | N["ECHO"])
m[REC + N["TIO_LFLAG"] + 1] = lflag & ~(N["ICANON"] | N["ECHO"])
is_("setattr", tty("TTY_SETATTR", a=0, b=0, x=REC)[0], None)
keys.extend((16, ord("q")))                                  # UP, q
is_("raw: an arrow and a key", rd(0), b"\x1b[Aq")
is_("not echoed", screen(), {})
m[REC + N["TIO_LFLAG"] + 1] = lflag
tty("TTY_SETATTR", a=0, x=REC)

m[REC] = N["WS_SIZE"]
is_("window size", tty("TTY_IOCTL", a=1, b=N["TIOCGWINSZ"], x=REC)[0], None)
is_("24 x 64", (m[REC + 1], m[REC + 2]), (24, 64))
keys.extend(b"hi\r")
is_("waiting", tty("TTY_IOCTL", a=0, b=N["FIONREAD"], x=REC)[0], None)
is_("three bytes", m[REC] << 8 | m[REC + 1], 3)
rd(0)

m[DATA:DATA + 3] = bytes((0, N["POLLIN"] | N["POLLOUT"], 0xEE))
is_("poll", tty("TTY_POLL", x=DATA, y=1)[4], 1)
is_("can write, nothing to read", m[DATA + 2], N["POLLOUT"])
keys.extend(b"\r")
tty("TTY_POLL", x=DATA, y=1)
is_("now both", m[DATA + 2], N["POLLIN"] | N["POLLOUT"])
rd(0)

is_("non-blocking", tty("TTY_IOCTL", a=0, b=N["FIONBIO"], x=P1)[0] if not m.__setitem__(P1, 1) else 0, None)
is_("nothing: try again", rd(0), -N["EAGAIN"])
m[P1] = 0
tty("TTY_IOCTL", a=0, b=N["FIONBIO"], x=P1)

m[P1:P1 + 9] = b"/dev/tty\0"
e, h = tty("TTY_OPEN", b=N["O_RDWR"], x=P1)[:2]
is_("open /dev/tty", (e, h), (None, 3))
screen()
is_("writes there", wr(h, b"\x1b[2Jok"), 6)
is_("cleared and written", screen(), {0: "ok"})
m[REC] = N["ST_BYTES"] if "ST_BYTES" in N else 0
is_("seek on a terminal", tty("FD_LSEEK", a=h, x=REC)[0], N["ESPIPE"])
is_("close it", tty("TTY_CLOSE", a=h)[0], None)
tty("TTY_CLOSE", a=1)
is_("1 closed", wr(1, b"x"), -N["EBADF"])
is_("dup2 2 -> 1", tty("TTY_DUP2", a=2, b=1)[0], None)
is_("1 again", wr(1, b"y"), 1)

print("test_terminal: %d failed" % len(bad))
for b in bad:
    print("  " + b)
sys.exit(1 if bad else 0)
