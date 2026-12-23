#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_mkfar.py - mkfar.py --auto in tools/sim6809.py (2026-12-23): random
programs run whole and split into small segments must leave the same
registers; what cannot be split must stop the build."""
import os, random, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

LWASM = os.environ.get("LWASM", "lwasm")
DONE, FAR, BACK, STACK = 0xDEAD, 0xF100, 0xF200, 0x8000


class Bus:
    def __init__(self):
        self.m = bytearray(65536)

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v


def program(rng, n):
    """routine i calls only later ones; some branch or read their own data"""
    out = ["STEP    equ     3", "        export  r0"]
    for i in range(n):
        out.append("r%d" % i)
        out.append("        addd    #%d" % rng.randrange(65536))
        out.append("        leax    STEP,x")
        for _ in range(rng.randrange(3)):
            out.append("        eora    t%d,pcr        comment naming r1" % i)
        for j in sorted(rng.sample(range(i + 1, n), min(n - i - 1, rng.randrange(1, 4)))):
            out.append("        %s    r%d" % (rng.choice(["lbsr", "jsr"]), j))
        if rng.random() < .3:
            out += ["        pshs    d", "        addb    1,s", "        puls    d"]
        out += ["        rts", "t%d      fcb     %d" % (i, rng.randrange(256))]
    return "\n".join(out) + "\n"


def run(cpu, bus, entry, bases):
    cpu.d, cpu.x, cpu.y, cpu.u, cpu.s, cpu.cc = 0x1234, 0, 0, 0, STACK, 0x50
    bus.m[0xFFF2], bus.m[0xFFF3] = FAR >> 8, FAR & 255      # SWI3's vector
    cpu.s -= 2
    cpu.wr16(cpu.s, DONE)
    cpu.pc, calls = entry, 0
    for _ in range(2_000_000):
        if cpu.pc == DONE:
            return (cpu.d, cpu.x), calls
        if cpu.pc == FAR:                   # as fc_swi3: the frame, then three
            s = cpu.s                       #   bytes more under the routine
            frame = bytes(bus.m[s:s + 12])
            ret = frame[10] << 8 | frame[11]
            seg, off = bus.m[ret], cpu.rd16(ret + 1)
            cpu.cc, cpu.a, cpu.b, cpu.dp = frame[0:4]
            cpu.x, cpu.y, cpu.u = (frame[k] << 8 | frame[k + 1] for k in (4, 6, 8))
            cpu.s = s + 12 - 7
            cpu.wr16(cpu.s, BACK)
            bus.m[cpu.s + 2] = 0xEE
            cpu.wr16(cpu.s + 3, 0xEEEE)
            cpu.wr16(cpu.s + 5, ret + 3)
            cpu.pc, calls = bases[seg] + off, calls + 1
        elif cpu.pc == BACK:
            cpu.pc = cpu.rd16(cpu.s + 3)
            cpu.s += 5
        else:
            cpu.step()
    raise SystemExit("test_mkfar: the program did not end")


def mkfar(tmp, text, limit):
    src, out, inc = (os.path.join(tmp, x) for x in ("p.asm", "p.bin", "p.inc"))
    with open(src, "w") as f:
        f.write(text)
    r = subprocess.run([sys.executable, os.path.join(HERE, "mkfar.py"), "--auto", "--lwasm", LWASM,
                        "--seg-max", str(limit), "--name", "T", "--out", out, "--inc", inc, src],
                       capture_output=True, text=True)
    return r, out, inc


def records(path):
    """the VLIR file's records (geosfonts.vlir_file)"""
    with open(path, "rb") as f:
        d = f.read()
    out = []
    for n in range(127):
        blk, size = (d[512 + n * 4 + k] | d[513 + n * 4 + k] << 8 for k in (0, 2))
        if size:
            out.append(d[blk * 256:blk * 256 + size])
    return out


def symbol(inc, name):
    with open(inc) as f:
        for line in f:
            w = line.split()
            if w[0] == name:
                return int(w[2].lstrip("$"), 16 if w[2][0] == "$" else 10)
    raise SystemExit("test_mkfar: no " + name)


def flat(tmp, text):
    src, out = os.path.join(tmp, "f.asm"), os.path.join(tmp, "f.bin")
    with open(src, "w") as f:
        f.write(" org $1000\n" + text.replace("        export  r0\n", "").replace("jsr ", "lbsr"))
    subprocess.run([LWASM, "--raw", "-o", out, src], check=True)
    with open(out, "rb") as f:
        return f.read()


PAD = "        nop\n" * 70      # (two such routines cannot share a 96-byte segment)
REFUSE = [
    ("main    lbsr    f\n" + PAD + "        rts\nf       ldd     2,s\n" + PAD + "        rts\n", "reads the caller's stack"),
    ("main    lbsr    f\n" + PAD + "        rts\nf       puls    x\n" + PAD + "        jmp     ,x\n", "did not push"),
    ("main    leax    big,pcr\n        rts\nbig     zmb     200\n", "must share a segment"),
    ("        org     0\nmain    rts\n", "cannot be split"),
]


def main():
    ok, fars, most = 0, 0, 0
    for seed in range(300):
        rng = random.Random(seed)
        text = program(rng, rng.randrange(3, 14))
        with tempfile.TemporaryDirectory() as tmp:
            r, out, inc = mkfar(tmp, text, 96)
            if r.returncode:
                raise SystemExit("seed %d: %s" % (seed, r.stderr))
            bus = Bus()
            code = flat(tmp, text)
            bus.m[0x1000:0x1000 + len(code)] = code
            want, _ = run(CPU(bus), bus, 0x1000, [])
            bus, bases = Bus(), []
            for n, rec in enumerate(records(out)):
                bases.append(0x2000 + n * 0x100 + rng.randrange(64))
                bus.m[bases[n]:bases[n] + len(rec)] = rec
            entry = bases[symbol(inc, "r0_SEG")] + symbol(inc, "r0_OFF")
            got, calls = run(CPU(bus), bus, entry, bases)
            if got != want:
                raise SystemExit("seed %d: whole %s, split %s" % (seed, want, got))
            ok, fars, most = ok + 1, fars + calls, max(most, len(bases))
    for body, why in REFUSE:
        with tempfile.TemporaryDirectory() as tmp:
            r = mkfar(tmp, "        export  main\n" + body, 96)[0]
            if not r.returncode or why not in r.stderr:
                raise SystemExit("not refused (%s): %s" % (why, r.stderr))
    print("test_mkfar: %d programs the same split as whole, %d far calls run, "
          "up to %d segments; %d refusals ok" % (ok, fars, most, len(REFUSE)))


if __name__ == "__main__":
    main()
