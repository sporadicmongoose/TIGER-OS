#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""check_tkbank.py - background tasks of a program in banks, in XRoar
(docs/virtual-memory.md, section 16): two tasks give the processor back from
deep inside pieces, one of them asleep in a routine the program uses at the
same time; a third ends inside a piece, again and again; the program itself
waits in a piece, with a dialog box up. Each routine is a piece of its own
(padded), so on a stock 64K they fight for the frames. Counted: the rounds of
each, and every register or value that came back wrong. From TIGER/.
  tools/check_tkbank.py [stock] [mooh] [coco3] [--shots DIR]"""
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, "tools")
import hyfs                                             # noqa: E402

B = "build/coco2/"
Q = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SH = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
PAD = "\n".join(["                nop"] * 1100)


def piece(name, body):
    """a routine too big to share its piece"""
    return "%s\n                lbra    %s_go\n%s\n%s_go\n%s                rts\n" % (name, name, PAD, name, body)


def op(x):
    return "                " + x + "\n"


def check(reg, want):
    """reg must be want, or bad goes up"""
    n = check.n = getattr(check, "n", 0) + 1
    return op("cmp%s    #%s" % (reg, want)) + op("beq     ck%d" % n) + op("inc     bad,pcr") + "ck%d\n" % n


YIELD = op("lda     #1") + op("jsr     Sched")
HEAD = """                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     32
mod_name        fcs     "Task Banks"
app_start       leax    t1,pcr
                leay    n1,pcr
                ldb     #1
                clra
                jsr     Sched
                leax    t2,pcr
                leay    n2,pcr
                ldb     #1
                clra
                jsr     Sched
                stb     no2,pcr
                leax    step,pcr
                stx     appMain
                rts
t1              lbsr    tone
                inc     c1+1,pcr
                bne     t1
                inc     c1,pcr
                bra     t1
t2              lbsr    ttwo
                inc     c2+1,pcr
                bne     t2
                inc     c2,pcr
                bra     t2
t3              lbsr    tthr
                inc     bad,pcr         ; (tthr never returns)
                rts
"""
TAIL = """magic           fcc     "TKBANK"
bad             fcb     0
c1              fdb     0
c2              fdb     0
c3              fcb     0
cm              fdb     0
kills           fcb     0
boxes           fcb     0
no2             fcb     0
n1              fcn     "One"
n2              fcn     "Two"
n3              fcn     "Three"
box             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_box
                fcb     OK,2,72
                fcb     0
s_box           fcn     "Tasks run behind this box."
                fcb     0,0,0
mod_end         equ     *
"""


def source():
    s = HEAD
    # the program's: each pass three pieces deep, one of them the tasks' too
    s += piece("step", op("ldx     #$1111") + op("lbsr    m1") + check("x", "$1112") +
               op("inc     cm+1,pcr") + op("bne     st_1") + op("inc     cm,pcr") + "st_1\n" +
               op("lda     cm+1,pcr") + op("anda    #15") + op("bne     st_x") + op("lbsr    again") + "st_x\n")
    s += piece("m1", op("lbsr    shared") + check("x", "$1112") + op("ldu     #$2222") + op("lbsr    m2") + check("u", "$2222"))
    s += piece("m2", op("nop"))
    # X + 1; B = 0 while a task (sl set) sleeps here
    s += piece("shared", op("leax    1,x") + op("tst     sl,pcr") + op("beq     sh_x") + op("clr     sl,pcr") +
               op("pshs    x") + op("ldb     #3") + op("lda     #3") + op("jsr     Sched") + op("puls    x") + "sh_x\n")
    s += piece("tone", op("ldy     #$3333") + YIELD + check("y", "$3333") + op("ldx     #$4444") + op("lbsr    tone_b") +
               check("x", "$4446") + YIELD + check("x", "$4446"))
    s += piece("tone_b", op("leax    1,x") + op("pshs    x") + YIELD + op("puls    x") + check("x", "$4445") + op("lbsr    shared") +
               check("x", "$4446"))
    s += piece("ttwo", op("ldx     #$5555") + op("lda     #1") + op("sta     sl,pcr") + op("lbsr    shared") + check("x", "$5556") +
               YIELD + check("x", "$5556"))
    s += piece("tthr", op("lbsr    tthr_b"))
    s += piece("tthr_b", op("inc     c3,pcr") + YIELD + op("lda     #2") + op("jsr     Sched"))
    # every 16 passes: a third task; the second killed wherever it is, and
    # started again; once, a box, from this piece
    s += piece("again", op("ldb     no2,pcr") + op("lda     #5") + op("jsr     Sched") + op("inc     kills,pcr") + op("clr     sl,pcr") +
               op("leax    t2,pcr") + op("leay    n2,pcr") + op("ldb     #1") + op("clra") + op("jsr     Sched") +
               op("stb     no2,pcr") + op("leax    t3,pcr") + op("leay    n3,pcr") + op("ldb     #1") + op("clra") + op("jsr     Sched") +
               op("lda     kills,pcr") + op("cmpa    #3") + op("bne     ag_x") + op("inc     boxes,pcr") + op("leax    box,pcr") +
               op("stx     <r0") + op("ldy     #$7777") + op("pshs    y") + op("jsr     DoDlgBox") + op("puls    y") + check("y", "$7777") +
               op("inc     boxes,pcr") + "ag_x\n")
    s += "sl              fcb     0\n" + TAIL
    return s


def build(t):
    a = os.path.join(t, "tkbank.asm")
    open(a, "w").write(source())
    r = subprocess.run([sys.executable, "tools/mkprog.py", "-I", "include", "-I", B, "-I", "apps", "--report", a, B + "tkbank.mod"],
                       capture_output=True, text=True)
    if r.returncode:
        sys.exit("check_tkbank: " + r.stdout + r.stderr)
    return r.stdout


def run(mach):
    t = tempfile.mkdtemp(prefix="tkbank")
    hd = os.path.join(t, "h.vhd")
    subprocess.run(["cp", B + "system.dsk", t + "/s.dsk"], check=True)
    for k in "5678":                                    # (room on the disk)
        subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "delete", t + "/s.dsk", "System/Wallpaper " + k], **Q)
    subprocess.run([sys.executable, "sdk/tools/tigerdisk.py", "put", t + "/s.dsk", B + "tkbank.mod", "Task Banks"], **Q)
    subprocess.run([sys.executable, "tools/mkhdd.py", "--mb", "8", "--hyfs", "--system", t + "/s.dsk", "--drives", "1,0,0,0", hd], **Q)
    v = hyfs.Volume(bytearray(open(hd, "rb").read()))
    v.put("/Autostart", b"Task Banks\r")
    open(hd, "wb").write(v.img)
    T = [200, 230, 260, 290, 320, 350]
    s = ["100 type AL", "104 key enter", "135 key enter", "160 key enter"]
    s += ["%d key enter" % n for n in range(250, 350, 10)]
    s += ["%d ram %s/r%d" % (n, t, n) for n in T] + ["%d shot %s" % (n + 1, os.path.join(SH or t, "tkb%s_%d_" % (mach, n))) for n in T]
    with open(t + "/s", "w") as f:
        f.write("".join("at %s\n" % x for x in s) + "end 353\n")
    more = {"mooh": ["--mooh"], "coco3": ["--machine", "coco3"]}.get(mach, [])
    subprocess.run([sys.executable, "tools/xrdev.py", B + "tigerhdlaunch720.dsk", t + "/s", "--keep"] + more,
                   env=dict(os.environ, IDEHD=hd), **Q)
    out = []
    for n in T:
        p = "%s/r%d" % (t, n)                       # (a crash: XRoar ended before it)
        r = open(p, "rb").read() if os.path.exists(p) else b""
        # (more than one: as read from the drive too, with nothing counted)
        i = max((m.start() for m in re.finditer(b"TKBANK", r)), key=lambda i: (any(r[i + 7:i + 16]), i), default=-1)
        if i < 0:
            out.append(None)
            continue
        d = r[i + 6:i + 16]
        out.append(dict(bad=d[0], one=d[1] * 256 + d[2], two=d[3] * 256 + d[4], three=d[5], prog=d[6] * 256 + d[7],
                        kills=d[8], boxes=d[9]))
    a, z = out[-2], out[-1]
    e = []
    if not a or not z:
        return out, ["the program is not there"]
    if z["bad"]:
        e.append("%d wrong values" % z["bad"])
    e += ["%s stands still" % k for k in ("one", "two", "prog") if z[k] == a[k]]
    if z["boxes"] < 2 or (z["prog"] // 16 - z["kills"]) % 256 > 1 or (z["kills"] - z["three"]) % 256 > 1:
        e.append("box or third task")
    return out, e


if __name__ == "__main__":
    subprocess.run(["make", "-s", B + "system.dsk", B + "tigerhdlaunch720.dsk", B + "geosvars.inc", B + "geosapi.inc"], **Q)
    rep = build(tempfile.mkdtemp())
    if "-v" in sys.argv:
        print(rep)
    rc = 0
    for m in [x for x in sys.argv[1:] if x in ("stock", "mooh", "coco3")] or ["stock", "mooh", "coco3"]:
        o, e = run(m)
        rc |= bool(e)
        if "-v" in sys.argv:
            print("\n".join(map(str, o)))
        print("check_tkbank: %-6s %s" % (m, "; ".join(e) or "ok: %s" % o[-1]), flush=True)
    sys.exit(rc)
