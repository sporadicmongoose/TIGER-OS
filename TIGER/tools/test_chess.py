#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_chess.py - Chess's engine (apps/chesseng.asm) in tools/sim6809.py.

Move counts (perft) from the standard test positions are compared with
known totals (and with python-chess when it is installed, which also
splits a wrong count by first move). Then the rules the game asks for:
check, mate, stalemate, a legal and an illegal try, take-back, and the
search finding a mate in one and winning a hanging queen."""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sim6809 import CPU                                      # noqa: E402

ORG, WS, DONE = 0x4000, 0x6000, 0xDEAD
NAMES = ["ce_newgame", "ce_try", "ce_think", "ce_play", "ce_back", "ce_state", "t_perft"]

WRAP = """                org     $4000
""" + "".join(f"                lbra    {n}\n" for n in NAMES) + """
                include "chesseng.asm"
; the move count: A = depth, the leaves added to t_cnt (3 bytes)
t_perft         pshs    a
                ldu     ce_msp,pcr
                pshs    u
                clr     ce_cap,pcr
                lbsr    ce_gen
                stu     ce_msp,pcr
                pshs    u               ; ,s end  2,s start  4,s depth
                ldx     2,s
tp_l            cmpx    ,s
                bhs     tp_d
                ldd     ,x++
                pshs    x               ; 6,s depth
                lbsr    ce_make
                lbsr    ce_illegal
                bcs     tp_un
                lda     6,s
                cmpa    #1
                bne     tp_rec
                inc     t_cnt+2,pcr
                bne     tp_un
                inc     t_cnt+1,pcr
                bne     tp_un
                inc     t_cnt,pcr
                bra     tp_un
tp_rec          deca
                bsr     t_perft
tp_un           lbsr    ce_unmake
                puls    x
                bra     tp_l
tp_d            ldu     2,s
                stu     ce_msp,pcr
                leas    5,s
                rts
t_cnt           equ     $5FF0
ce_ws           equ     $6000
"""

# the workspace layout (chesseng.asm's equates)
B_SIDE, B_CASTLE, B_EP, B_KSQ, B_SCORE, B_PLY, B_HP, B_MSP = 128, 129, 130, 131, 133, 135, 136, 138
B_GPLY, B_UNDO = 142, 161
B_MSTK = B_UNDO + 8 * (120 + 10 + 4)
PIECE = {"P": 1, "N": 2, "B": 3, "R": 4, "Q": 5, "K": 6}


class Bus:
    def __init__(self):
        d = tempfile.mkdtemp()
        asm, out = os.path.join(d, "t.asm"), os.path.join(d, "t.bin")
        open(asm, "w").write(WRAP)
        subprocess.run([os.environ.get("LWASM", "lwasm"), "--6809", "-I",
                        os.path.join(HERE, "..", "apps"), "--format=raw", "-o", out, asm],
                       check=True)
        img = open(out, "rb").read()
        self.m = bytearray(65536)
        self.m[ORG:ORG + len(img)] = img
        self.size = len(img)
        self.entry = {n: ORG + 3 * i for i, n in enumerate(NAMES)}

    def read(self, a):
        return self.m[a]

    def write(self, a, v):
        self.m[a] = v & 0xFF

    def run(self, name, a=0, b=0):
        cpu = CPU(self)
        cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.cc = 0, a, b, 0, 0, 0, 0
        cpu.s = 0x3F00 - 2
        self.m[cpu.s], self.m[cpu.s + 1] = DONE >> 8, DONE & 0xFF
        cpu.pc = self.entry[name]
        c0 = cpu.cycles
        for _ in range(400000000):
            if cpu.pc == DONE:
                self.last = cpu.cycles - c0
                return cpu
            cpu.step()
        raise SystemExit(name + ": did not return")

    def w16(self, a, v):
        self.m[a], self.m[a + 1] = (v >> 8) & 0xFF, v & 0xFF

    def r16(self, a):
        return self.m[a] << 8 | self.m[a + 1]

    def fen(self, fen):
        """set a position (the score is left 0: the move counts don't use it)"""
        self.run("ce_newgame")
        parts = fen.split()
        for i in range(128):
            self.m[WS + i] = 0
        for r, row in enumerate(parts[0].split("/")):
            f = 0
            for ch in row:
                if ch.isdigit():
                    f += int(ch)
                    continue
                p = PIECE[ch.upper()] | (0 if ch.isupper() else 8)
                sq = (7 - r) * 16 + f
                self.m[WS + sq] = p
                if p & 7 == 6:
                    self.m[WS + B_KSQ + (p >> 3)] = sq
                f += 1
        self.m[WS + B_SIDE] = 0 if parts[1] == "w" else 8
        c = 0
        for ch, bit in (("K", 1), ("Q", 2), ("k", 4), ("q", 8)):
            if ch in parts[2]:
                c |= bit
        self.m[WS + B_CASTLE] = c
        ep = parts[3]
        self.m[WS + B_EP] = 0xFF if ep == "-" else (int(ep[1]) - 1) * 16 + "abcdefgh".index(ep[0])

    def perft(self, depth):
        self.m[0x5FF0:0x5FF3] = b"\0\0\0"
        self.run("t_perft", a=depth)
        return self.m[0x5FF0] << 16 | self.m[0x5FF1] << 8 | self.m[0x5FF2]


def sq(name):
    return (int(name[1]) - 1) * 16 + "abcdefgh".index(name[0])


def name(s):
    return "abcdefgh"[s & 7] + str((s >> 4 & 7) + 1)


PERFT = [
    ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -", [20, 400, 8902]),
    ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq -", [48, 2039]),
    ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -", [14, 191, 2812]),
    ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq -", [6, 264]),
    ("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ -", [44, 1486]),
    ("r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - -", [46, 2079]),
]

fails = 0


def check(what, ok):
    global fails
    print(f"  {what:60s} {'ok' if ok else 'FAILED'}")
    if not ok:
        fails += 1


def divide(bus, fen, depth):
    try:
        import chess
    except ImportError:
        return
    board = chess.Board(fen)
    for mv in board.legal_moves:
        board.push(mv)
        want = sum(1 for _ in board.legal_moves) if depth == 2 else None
        board.pop()
        print("   ", mv, want)


def main():
    bus = Bus()
    print(f"test_chess: the engine is {bus.size - 3 * len(NAMES)} bytes")
    for fen, counts in PERFT:
        for d, want in enumerate(counts, 1):
            bus.fen(fen)
            got = bus.perft(d)
            check(f"perft {d} of {fen[:30]}...: {got} (want {want})", got == want)
            if got != want:
                divide(bus, fen, d)
                break
    # the game's calls
    bus.run("ce_newgame")
    cpu = bus.run("ce_try", a=sq("e2"), b=sq("e5"))
    check("e2-e5 is refused", cpu.cc & 1)
    cpu = bus.run("ce_try", a=sq("e2"), b=sq("e4"))
    check("e2-e4 is played", not cpu.cc & 1)
    check("black to move, en passant square e3",
          bus.m[WS + B_SIDE] == 8 and bus.m[WS + B_EP] == sq("e3"))
    bus.run("ce_back")
    check("taken back: e2 has the pawn again, White to move",
          bus.m[WS + sq("e2")] == 1 and bus.m[WS + sq("e4")] == 0 and bus.m[WS + B_SIDE] == 0)
    # fool's mate: f3 e5 g4 Qh4#
    bus.run("ce_newgame")
    for f, t in (("f2", "f3"), ("e7", "e5"), ("g2", "g4"), ("d8", "h4")):
        bus.run("ce_try", a=sq(f), b=sq(t))
    check("fool's mate: checkmate", bus.run("ce_state").a == 2)
    bus.fen("7k/5Q2/6K1/8/8/8/8/8 b - -")
    check("stalemate", bus.run("ce_state").a == 3)
    bus.fen("4k3/8/8/8/8/8/8/4R1K1 b - -")
    check("check", bus.run("ce_state").a == 1)
    # the search (scores are kept by the moves: start from a real game)
    bus.run("ce_newgame")
    for f, t in (("e2", "e4"), ("e7", "e5"), ("f1", "c4"), ("b8", "c6"),
                 ("d1", "h5"), ("g8", "f6")):
        bus.run("ce_try", a=sq(f), b=sq(t))
    for depth in (1, 2, 3):
        cpu = bus.run("ce_think", a=depth)
        mv = (cpu.a, cpu.b)
        check(f"depth {depth}: Qxf7# found ({name(mv[0])}-{name(mv[1] & 0x77)}, "
              f"{bus.last / 894886:.1f} s at 0.89 MHz, {bus.r16(WS + 159)} moves made)",
              mv == (sq("h5"), sq("f7")))
    bus.run("ce_newgame")
    for f, t in (("e2", "e4"), ("d7", "d5"), ("b1", "c3"), ("d8", "d6"), ("g1", "f3"), ("d6", "g6")):
        bus.run("ce_try", a=sq(f), b=sq(t))
    # White to move; Black's queen on g6: no free piece. Now a hanging queen:
    bus.run("ce_newgame")
    for f, t in (("e2", "e4"), ("d7", "d5"), ("d1", "g4"), ("c8", "g4")):
        bus.run("ce_try", a=sq(f), b=sq(t))
    # (White's queen was taken: now Black's bishop g4 can be taken by nothing;
    #  check the score moved by a queen's worth)
    score = bus.r16(WS + B_SCORE)
    score = score - 65536 if score & 0x8000 else score
    check(f"after Qg4 Bxg4 White is down about a queen ({score})", -1000 < score < -800)
    for depth in (1, 2, 3):
        bus.run("ce_newgame")
        for f, t in (("e2", "e4"), ("e7", "e5"), ("d1", "h5"), ("b8", "c6"),
                     ("h5", "e5")):
            bus.run("ce_try", a=sq(f), b=sq(t))
        cpu = bus.run("ce_think", a=depth)
        mv = (cpu.a, cpu.b)
        check(f"depth {depth}: the queen on e5 taken ({name(mv[0])}-{name(mv[1] & 0x77)}, "
              f"{bus.last / 894886:.1f} s)", mv[1] & 0x77 == sq("e5"))
    print(f"test_chess: {'all passed' if not fails else str(fails) + ' FAILED'}")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
