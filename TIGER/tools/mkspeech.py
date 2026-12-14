#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkspeech.py - the Speech Library's tables (0.612), and its model.

  mkspeech.py OUT.inc                 the tables for apps/speech.asm
  mkspeech.py --say "TEXT" [--wav F] [--female] [--speed N]
                                      the model: the samples the 6809 makes

TIGER's software voice (2026-11-13): text to phonemes by speech/rules.txt; each phoneme one to three
segments (three formant frequencies, three loudness levels, a length, how
it is excited); frames of 10 ms glide between them; three sine oscillators
at the formants, reset at each pitch period (a buzz) or at random
intervals (a hiss), through loudness tables, summed into the DAC.

The model below is integer arithmetic step for step as the 6809 does it,
so the library's output can be checked sample for sample
(tools/test_speech.py runs it in sim6809.py).
"""
import math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
RULES = os.path.join(HERE, "..", "speech", "rules.txt")

# ---- the sound engine's constants ------------------------------------
CPU = 894886                 # the CoCo's clock (a CoCo 3 is slowed for it)
CYC = 76                     # the sample loop's cycles (apps/speech.asm)
FS = CPU / CYC               # 11775 samples a second
KF = int(round(16 * 65536 / FS))      # 16 Hz as a 16-bit phase step
KP = int(round(64e-6 * FS * 256))     # 64 us as samples, x 256
FLEN = int(round(0.010 * FS))         # a frame: 10 ms
NMIN, NMASK = 3, 7           # a hiss's intervals: 3-10 samples
ND = 6                       # a pitch period's slices (the buzz decays)
BIAS = 42                    # each table's middle (3 x 42: the DAC's)
AMPS = [0] + [90.0 / 1.5 ** (7 - i) for i in range(1, 8)]   # levels 0-7
PMIN = 12                    # the shortest period, samples

V, U, M, S = 0, 1, 2, 3      # voiced, unvoiced (hiss), mixed, silence
NXT, ABR, VOW, SON = 1, 2, 4, 8   # segment flags (see seg below)

# the voices: pitch (Hz), the formants' scale (64ths)
MALE = (110, 64)
FEMALE = (200, 76)
SPEEDS = (50, 62, 40)        # Settings > Sound: normal, slower, faster (64ths;
                             #   the 6809's events stretch time some 10%)


def quarter(k):
    """level k's quarter sine"""
    return [int(round(AMPS[k] * math.sin(2 * math.pi * i / 256))) for i in range(65)]


def table(k):
    q = quarter(k)
    t = []
    for i in range(256):
        if i < 64: v = q[i]
        elif i < 128: v = q[128 - i]
        elif i < 192: v = -q[i - 128]
        else: v = -q[256 - i]
        t.append((BIAS + v) & 255)
    return t


# ---- the phonemes ----------------------------------------------------
TAB, ORDER = {}, []


def seg(f1, f2, f3, l1, l2, l3, dur, mode=V, tr=3, rank=2, fl=0):
    """formants (Hz), levels (0-7), length (frames), how it is excited, the
    frames of glide it asks for at its edges (tr), its rank (the higher
    rank's glide is used at a boundary), flags: NXT its formants from the
    next phoneme if that is a sonorant (h, the aspiration), ABR its levels
    do not glide, VOW a vowel, SON a sonorant (its formants may be taken)"""
    u = lambda hz: min(255, int(round(hz / 16.0)))     # (a byte; the 4 kHz top)
    return dict(f=[u(f1), u(f2), u(f3)], l=[l1, l2, l3], dur=dur, mode=mode, tr=tr, rank=rank, fl=fl)


def add(n, segs):
    TAB[n] = segs
    ORDER.append(n)


def vow(n, f1, f2, f3, l1=7, l2=5, l3=3, dur=12):
    add(n, [seg(f1, f2, f3, l1, l2, l3, dur, V, 3, 2, VOW | SON)])


def dip(n, a, b, dur=18, l=(7, 5, 3)):
    add(n, [seg(*a, *l, dur * 5 // 9, V, 3, 2, VOW | SON), seg(*b, *l, dur - dur * 5 // 9, V, 6, 2, VOW)])


def build():
    TAB.clear(); ORDER.clear()
    add("_", [seg(500, 1500, 2500, 0, 0, 0, 12, S, 2, 0, ABR)])     # a pause (0)
    add(".", [seg(500, 1500, 2500, 0, 0, 0, 30, S, 2, 0, ABR)])     # a long one (1)
    vow("IY", 270, 2290, 3010, 6, 5, 4)
    vow("IH", 390, 1990, 2550, 7, 5, 3, 9)
    vow("EH", 530, 1840, 2480, 7, 5, 3, 10)
    vow("AE", 660, 1720, 2410, 7, 5, 3, 13)
    vow("AA", 730, 1090, 2440, 7, 5, 2, 13)
    vow("AO", 570, 840, 2410, 7, 5, 2, 13)
    vow("UH", 440, 1020, 2240, 7, 5, 2, 9)
    vow("UW", 300, 870, 2240, 7, 4, 2, 12)
    vow("AH", 640, 1190, 2390, 7, 5, 2, 10)
    vow("ER", 490, 1350, 1690, 7, 5, 4, 12)
    vow("AX", 500, 1500, 2500, 6, 4, 2, 6)
    dip("EY", (480, 2000, 2600), (330, 2200, 2750))
    dip("AY", (730, 1200, 2500), (400, 2000, 2600), 19)
    dip("OY", (550, 900, 2400), (400, 1900, 2500), 20)
    dip("AW", (730, 1200, 2500), (450, 900, 2300), 19)
    dip("OW", (540, 1000, 2300), (400, 800, 2300), 17)
    add("W", [seg(300, 700, 2200, 6, 4, 1, 6, V, 5, 4, SON)])
    add("Y", [seg(280, 2250, 3000, 6, 4, 3, 6, V, 5, 4, SON)])
    add("R", [seg(330, 1100, 1500, 6, 4, 4, 7, V, 5, 4, SON)])
    add("L", [seg(360, 1100, 2700, 6, 4, 3, 7, V, 4, 4, SON)])
    add("M", [seg(250, 1000, 2200, 6, 2, 1, 7, V, 3, 6, ABR)])
    add("N", [seg(250, 1600, 2600, 6, 2, 1, 6, V, 3, 6, ABR)])
    add("NG", [seg(250, 2100, 2800, 6, 2, 1, 7, V, 3, 6, ABR)])
    add("S", [seg(400, 3000, 5000, 0, 1, 6, 10, U, 3, 6, ABR)])
    add("SH", [seg(400, 2400, 3000, 0, 4, 6, 10, U, 3, 6, ABR)])
    add("F", [seg(400, 1500, 4200, 0, 2, 3, 9, U, 3, 6, ABR)])
    add("TH", [seg(400, 1800, 4600, 0, 2, 3, 9, U, 3, 6, ABR)])
    add("HH", [seg(500, 1500, 2500, 4, 4, 2, 6, U, 2, 1, NXT)])
    add("Z", [seg(250, 1700, 5000, 5, 1, 5, 8, M, 3, 6, ABR)])
    add("ZH", [seg(250, 2000, 3000, 5, 3, 5, 8, M, 3, 6, ABR)])
    add("V", [seg(250, 1100, 4200, 5, 2, 2, 6, M, 3, 6, ABR)])
    add("DH", [seg(250, 1500, 4600, 5, 2, 2, 5, M, 3, 6, ABR)])

    def stop(n, loc, bf3, bl, asp, voiced):
        f1, f2, f3 = loc
        if voiced:
            add(n, [seg(200, f2, f3, 3, 0, 0, 5, V, 3, 7, ABR),
                    seg(f1, f2, bf3, *bl, 1, U, 2, 7, ABR)])
        else:
            add(n, [seg(200, f2, f3, 0, 0, 0, 6, S, 3, 7, ABR),
                    seg(f1, f2, bf3, *bl, 2, U, 2, 7, ABR),
                    seg(f1, f2, f3, 3, 3, 2, asp, U, 3, 1, ABR)])
    stop("P", (350, 800, 2200), 2500, (2, 3, 2), 3, False)
    stop("B", (350, 800, 2200), 2500, (2, 3, 2), 0, True)
    stop("T", (350, 1800, 2700), 4500, (0, 2, 6), 4, False)
    stop("D", (350, 1800, 2700), 4500, (0, 2, 5), 0, True)
    stop("K", (350, 1900, 2400), 2600, (0, 6, 3), 4, False)
    stop("G", (350, 1900, 2400), 2600, (0, 5, 3), 0, True)
    add("CH", [seg(200, 1800, 2700, 0, 0, 0, 5, S, 3, 7, ABR), seg(400, 2400, 3000, 0, 4, 6, 7, U, 3, 6, ABR)])
    add("JH", [seg(200, 1800, 2700, 3, 0, 0, 4, V, 3, 7, ABR), seg(250, 2000, 3000, 4, 3, 5, 6, M, 3, 6, ABR)])


build()
CODE = {n: i for i, n in enumerate(ORDER)}

# ---- the spelling rules ------------------------------------------------
VOWELS = "aeiouy"
VOICED = "bdgjlmnrvwz"
NSET = ("th", "ch", "sh", "t", "s", "r", "d", "l", "z", "n", "j")
SIB = ("ch", "sh", "s", "z", "x", "j")
ENDS = ("ing", "ers ", "ely ", "es ", "ed ", "er ", "e ")
TWO = "am an as at be by do go he hi if in is it me my no of oh ok on or so to up us we ha ah ya ye ox ax".split()
NOSPELL = "mr mrs dr st uk".split()
LETTERS = dict(a="EY", b="B IY", c="S IY", d="D IY", e="IY", f="EH F", g="JH IY", h="EY CH", i="AY", j="JH EY",
               k="K EY", l="EH L", m="EH M", n="EH N", o="OW", p="P IY", q="K Y UW", r="AA R", s="EH S", t="T IY",
               u="Y UW", v="V IY", w="D AH B AX L Y UW", x="EH K S", y="W AY", z="Z IY")
DIGITS = "zero one two three four five six seven eight nine".split()
GROUPS = "abcdefghijklmnopqrstuvwxyz'"


def parse(path=RULES):
    tab = {c: [] for c in GROUPS}
    for ln in open(path):
        ln = ln.strip()
        if not ln or ln.startswith("#"): continue
        lhs, rhs = ln.split("=")
        l, rest = lhs.split("[")
        m, r = rest.split("]")
        l = l.replace("_", " "); r = r.replace("_", " ")
        tab[m[0]].append((l, m, r, rhs.split()))
    return tab


def isletter(c): return "a" <= c <= "z"


def mright(w, i, pat):
    if not pat: return True
    c, rest = pat[0], pat[1:]
    ch = w[i]
    if c == " ": return ch == " " and (mright(w, i, rest) if rest else True)
    if c == "V": return ch in VOWELS and mright(w, i + 1, rest)
    if c == "C": return isletter(ch) and ch not in VOWELS and mright(w, i + 1, rest)
    if c == "F": return ch in "eiy" and mright(w, i + 1, rest)
    if c == "D": return ch in VOICED and mright(w, i + 1, rest)
    if c == "K":
        j = i
        while True:
            if mright(w, j, rest): return True
            if isletter(w[j]) and w[j] not in VOWELS: j += 1
            else: return False
    if c == "X":
        j = i
        if w[j] not in VOWELS: return False
        while w[j] in VOWELS:
            j += 1
            if mright(w, j, rest): return True
        return False
    if c in "SNE":
        for e in {"S": SIB, "N": NSET, "E": ENDS}[c]:
            if w[i:i + len(e)] == e and mright(w, i + len(e.rstrip()), rest): return True
        return False
    return ch == c and mright(w, i + 1, rest)


def mleft(w, i, pat):
    if not pat: return True
    c, rest = pat[-1], pat[:-1]
    ch = w[i]
    if c == " ": return ch == " "
    if c == "V": return ch in VOWELS and mleft(w, i - 1, rest)
    if c == "C": return isletter(ch) and ch not in VOWELS and mleft(w, i - 1, rest)
    if c == "F": return ch in "eiy" and mleft(w, i - 1, rest)
    if c == "D": return ch in VOICED and mleft(w, i - 1, rest)
    if c == "K":
        j = i
        while True:
            if mleft(w, j, rest): return True
            if isletter(w[j]) and w[j] not in VOWELS: j -= 1
            else: return False
    if c == "X":
        j = i
        if w[j] not in VOWELS: return False
        while w[j] in VOWELS:
            j -= 1
            if mleft(w, j, rest): return True
        return False
    if c in "SN":
        for e in {"S": SIB, "N": NSET}[c]:
            k = i - len(e) + 1
            if k >= 0 and w[k:i + 1] == e and mleft(w, k - 1, rest): return True
        return False
    return ch == c and mleft(w, i - 1, rest)


def word(wd, tab):
    """a word (lower case letters and ') to phoneme names"""
    if wd.isalpha() and len(wd) <= 4 and wd not in NOSPELL:
        if not any(c in VOWELS for c in wd) or (len(wd) == 2 and wd not in TWO):
            out = []
            for c in wd: out += LETTERS[c].split()
            return out
    w = "\0 " + wd + " \0\0\0\0\0\0\0\0"
    i = 2
    out = []
    while i < len(wd) + 2:
        done = False
        for l, m, r, ph in tab.get(w[i], []):
            if w.startswith(m, i) and mleft(w, i - 1, l) and mright(w, i + len(m), r):
                out += ph
                i += len(m); done = True
                break
        if not done: i += 1
    res = []
    for p in out:
        if res and res[-1] == p: continue
        res.append(p)
    return res


MAXW = 30


def text(t, tab):
    """text to phoneme codes, as speech.asm's sp_text does"""
    out = [CODE["_"]]
    wd = ""
    def flush():
        nonlocal wd
        if wd:
            out.extend(CODE[p] for p in word(wd, tab))
            wd = ""
    for ch in t:
        c = ch.lower()
        if isletter(c) or (c == "'" and wd):
            if len(wd) < MAXW: wd += c
            continue
        flush()
        if "0" <= c <= "9":
            out.extend(CODE[p] for p in word(DIGITS[ord(c) - 48], tab))
        elif c in ",;:-":
            if out[-1] > 1: out.append(CODE["_"])
        elif c in ".!?":
            if out[-1] > 1: out.append(CODE["."])
    flush()
    if out[-1] > 1: out.append(CODE["."])
    return out


# ---- frames ----------------------------------------------------------
def frames(codes, voice=MALE, speed=56):
    pitch, fscale = voice
    fr = []
    prev = None
    segs = []
    for pi, c in enumerate(codes):
        for k, s in enumerate(TAB[ORDER[c]]):
            nxt = codes[pi + 1] if pi + 1 < len(codes) else None
            segs.append((s, nxt))
    for s, nxt in segs:
        f = list(s["f"])
        if s["fl"] & NXT and nxt is not None and TAB[ORDER[nxt]][0]["fl"] & SON:
            f = list(TAB[ORDER[nxt]][0]["f"])
        d = max(1, (s["dur"] * speed + 32) >> 6)
        f = [min(255, (x * fscale + 32) >> 6) for x in f]
        b = len(fr)
        for _ in range(d):
            fr.append(f + list(s["l"]) + [s["mode"]])
        if prev:
            a0, a1, a = prev
            if a["rank"] > s["rank"]: out, inn = 1, a["tr"] * 2 - 1
            elif a["rank"] < s["rank"]: out, inn = s["tr"] * 2 - 1, 1
            else: out, inn = a["tr"], s["tr"]
            out = min(out, max(1, (a1 - a0) * 2 // 3))
            inn = min(inn, max(1, d * 2 // 3))
            i0 = b - out; n = out + inn - 1
            if n > 1:
                for p in range(6):
                    if p >= 3 and (a["fl"] & ABR or s["fl"] & ABR): continue
                    if p < 3 and (a["mode"] == S or s["mode"] == S): continue
                    v0, v1 = fr[i0][p], fr[i0 + n][p]
                    dd = v1 - v0; sg = 1 if dd >= 0 else -1; dd = abs(dd)
                    acc = n >> 1; cur = v0
                    for i in range(1, n):
                        acc += dd
                        while acc >= n: acc -= n; cur += sg
                        fr[i0 + i][p] = cur
        prev = (b, len(fr), s)
    pt0 = int(round(1e6 / pitch / 64))
    out = []
    for i, f in enumerate(fr):
        pt = pt0 - (pt0 >> 3) + (i >> 3)
        if pt > pt0 + (pt0 >> 3): pt = pt0 + (pt0 >> 3)
        out.append(tuple(f[:6]) + (pt, f[6]))
    return out


def rng(s):
    b = ((s >> 7) ^ (s >> 5) ^ (s >> 4) ^ (s >> 3)) & 1
    return ((s << 1) | b) & 255


def render(frs):
    tabs = [table(k) for k in range(8)]
    out = []
    r = 0xA5
    p1 = p2 = p3 = 0
    fi = 0; frm = 0; last = 0; state = 0; rem = 0; sl = 0
    while True:
        frm -= last
        if frm <= 0 and state == 0:
            if fi >= len(frs): break
            f1, f2, f3, l1, l2, l3, pt, mode = frs[fi]; fi += 1
            frm += FLEN
            i1 = (f1 * KF) & 0xFFFF
            i2 = ((f2 * KF) >> 8) & 0xFF
            i3 = ((f3 * KF) >> 8) & 0xFF
            period = max(PMIN, (pt * KP) >> 8)
            q = (period * 43) >> 8
            t1, t2, t3 = tabs[l1], tabs[l2], tabs[l3]
            if mode != V: sl = 0
        if mode == V:
            if sl == 0: p1 = p2 = p3 = 0
            t1, t2, t3 = tabs[max(0, l1 - sl)], tabs[max(0, l2 - sl)], tabs[max(0, l3 - sl)]
            cnt = q if sl < ND - 1 else period - q * (ND - 1)
            sl += 1
            if sl == ND: sl = 0
            state = 1 if sl else 0
        elif mode == U:
            r = rng(r)
            p1 = 0x8000 if r & 0x80 else 0
            p2 = 0x80 if r & 0x40 else 0
            p3 = 0x80 if r & 0x20 else 0
            cnt = NMIN + (r & NMASK)
        elif mode == M:
            if state == 0:
                p1 = p2 = p3 = 0
                cnt = period >> 1
                rem = period - cnt
                state = 1
            else:
                r = rng(r)
                p3 = 0x80 if r & 0x20 else 0
                p2 = 0x80 if r & 0x40 else 0
                cnt = NMIN + (r & NMASK)
                if cnt >= rem: cnt = rem; state = 0
                rem -= cnt
        else:
            cnt = 32
        last = cnt
        for _ in range(cnt):
            p1 = (p1 + i1) & 0xFFFF
            a = t1[p1 >> 8]
            p2 = (p2 + i2) & 0xFF
            a = (a + t2[p2]) & 255
            p3 = (p3 + i3) & 0xFF
            a = (a + t3[p3]) & 255
            out.append(a & 0xFC)       # (the DAC's 6 bits; the serial line's bit low)
    return out


def towav(samples, path, fs=FS, rate=16000):
    import numpy as np, wave
    from scipy.signal import resample
    x = np.array(samples, dtype=float) - 3 * BIAS
    n = int(len(x) * rate / fs)
    y = resample(x, n) if len(x) else x
    y = np.clip(y * 200, -32000, 32000).astype("<i2")
    w = wave.open(path, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    w.writeframes(y.tobytes()); w.close()


# ---- the tables for the 6809 ------------------------------------------
CLS = {" ": 32, "'": 39}


def enc_pat(p):
    out = []
    for c in p:
        if c in CLS: out.append(CLS[c])
        elif c.isupper(): out.append(ord(c))      # a class: V C F D K X S E N
        else: out.append(ord(c))
    return out


def emit(path):
    tab = parse()
    L = []
    w = L.append
    w("; speech_tab.inc - made by tools/mkspeech.py from speech/rules.txt: do not edit")
    w("SPK_KF          equ     %d" % KF)
    w("SPK_KP          equ     %d" % KP)
    w("SPK_FLEN        equ     %d" % FLEN)
    w("SPK_BIAS        equ     %d" % BIAS)
    w("SPK_NPH         equ     %d" % len(ORDER))
    w("SPK_MALE        equ     %d" % int(round(1e6 / MALE[0] / 64)))
    w("SPK_MALEF       equ     %d" % MALE[1])
    w("SPK_FEM         equ     %d" % int(round(1e6 / FEMALE[0] / 64)))
    w("SPK_FEMF        equ     %d" % FEMALE[1])
    w("SPK_SP0         equ     %d" % SPEEDS[0])
    w("SPK_SP1         equ     %d" % SPEEDS[1])
    w("SPK_SP2         equ     %d" % SPEEDS[2])
    for n in ORDER:
        w("PH_%-12s equ     %d" % (n.replace("_", "PAUSE").replace(".", "STOP"), CODE[n]))
    # the levels' quarter sines
    w("sp_qsin")
    for k in range(8):
        q = quarter(k)
        for i in range(0, 65, 13):
            w("                fcb     " + ",".join(str(v) for v in q[i:i + 13]))
    # the phonemes: an offset each, then: segments, 8 bytes each
    w("sp_phtab")
    for n in ORDER:
        w("                fdb     ph_%d-sp_phtab" % CODE[n])
    for n in ORDER:
        segs = TAB[n]
        w("ph_%d           fcb     %d   ; %s" % (CODE[n], len(segs), n))
        for s in segs:
            f, l = s["f"], s["l"]
            w("                fcb     %d,%d,%d,$%02X,$%02X,%d,$%02X,%d" % (
                f[0], f[1], f[2], l[0] << 4 | l[1], l[2] << 4 | s["mode"], s["dur"], s["tr"] << 4 | s["rank"], s["fl"]))
    # the rules: by first letter, an offset each (and the end's)
    w("sp_rules")
    for c in GROUPS:
        w("                fdb     rg_%d-sp_rules" % GROUPS.index(c))
    w("                fdb     rg_end-sp_rules")
    nbytes = 0
    for gi, c in enumerate(GROUPS):
        w("rg_%d                                  ; %s" % (gi, c))
        for l, m, r, ph in tab[c]:
            assert len(l) < 16 and len(r) < 16 and len(m) < 16 and len(ph) < 16
            b = [len(l) << 4 | len(r), len(m) << 4 | len(ph)] + enc_pat(l) + enc_pat(m) + enc_pat(r) + [CODE[p] for p in ph]
            nbytes += len(b)
            w("                fcb     " + ",".join(str(x) for x in b))
    w("rg_end")
    # letters spelled, two-letter words, NOSPELL, digits
    w("sp_letters")
    for c in "abcdefghijklmnopqrstuvwxyz":
        ph = LETTERS[c].split()
        w("                fcb     %d,%s" % (len(ph), ",".join(str(CODE[p]) for p in ph)))
    w("sp_two          fcc     \"%s\"" % "".join(TWO))
    w("                fcb     0")
    w("sp_nosp         fcc     \"%s\"" % "".join(x.ljust(4, "\0") if False else x + "/" for x in NOSPELL))
    w("                fcb     0")
    w("sp_rtab                                 ; the random numbers, in turn")
    r, rs = 0xA5, []
    for _ in range(255):
        r = rng(r); rs.append(r)
    for i in range(0, 255, 16):
        w("                fcb     " + ",".join(str(v) for v in rs[i:i + 16]))
    w("sp_digit")
    for d in DIGITS:
        w("                fcn     \"%s\"" % d)
    open(path, "w").write("\n".join(L) + "\n")
    return nbytes


def main(a):
    if a and a[0] == "--say":
        t = a[1]
        voice = FEMALE if "--female" in a else MALE
        speed = int(a[a.index("--speed") + 1]) if "--speed" in a else SPEEDS[0]
        codes = text(t, parse())
        print(" ".join(ORDER[c] for c in codes))
        smp = render(frames(codes, voice, speed))
        print(len(smp), "samples, %.2f s" % (len(smp) / FS))
        if "--wav" in a: towav(smp, a[a.index("--wav") + 1])
        return
    n = emit(a[0])
    print("speech tables: rules %d bytes" % n, file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1:])
