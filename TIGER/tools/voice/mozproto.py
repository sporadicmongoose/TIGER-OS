#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mozproto.py VOICEDIR OUT.wav - a quick prototype of a Mozer-style allophone
voice from a CMU ARCTIC voice (its wav/, lab/, pm/): one example of each phone
cut from the labelled sentences, coded as ESS's way (one pitch period kept of
every few and repeated, its phase made zero, the quiet half of each period
dropped, 2-bit adaptive deltas), played back through a 6-bit DAC at 8.9 kHz.
Prints the set's size in bytes. Not the final encoder: a listening test."""
import sys, os, glob
import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly

VD, OUT = sys.argv[1], sys.argv[2]
FS0, FS = 16000, 8900
VOICED = set("aa ae ah ao aw ax ay eh er ey ih iy ow oy uh uw l r w y m n ng".split())
VFRIC = set("v dh z zh".split())
VOWEL = set("aa ae ah ao aw ax ay eh er ey ih iy ow oy uh uw".split())
SONOR = set("l r w y m n ng".split())
UFRIC = set("f th s sh hh".split())
STRETCH = float(os.environ.get("STRETCH", "1.0"))
def factor(ph):
    f = 2.0 if ph in VOWEL else 1.5 if ph in SONOR else 1.3 if ph in UFRIC | VFRIC else 1.0
    return 1 + (f - 1) * STRETCH

def load_lab(p):
    out, t0 = [], 0.0
    for l in open(p):
        w = l.split()
        if len(w) == 3 and not l.startswith("#"):
            t1 = float(w[0])
            out.append((t0, t1, w[2]))
            t0 = t1
    return out

def load_pm(p):
    ts, body = [], False
    for l in open(p):
        if body:
            w = l.split()
            if w:
                ts.append(float(w[0]))
        elif l.startswith("EST_Header_End"):
            body = True
    return np.array(ts)

# every instance of every phone: (dur, file, t0, t1)
inst = {}
for lab in sorted(glob.glob(os.path.join(VD, "lab", "*.lab")))[:600]:
    base = os.path.basename(lab)[:-4]
    segs = load_lab(lab)
    for i, (t0, t1, ph) in enumerate(segs):
        if ph == "pau" or i == 0 or i == len(segs) - 1:
            continue
        if segs[i - 1][2] == "pau" or segs[i + 1][2] == "pau":
            continue
        inst.setdefault(ph, []).append((t1 - t0, base, t0, t1))

wavs, pms = {}, {}
def wav(base):
    if base not in wavs:
        r, d = wavfile.read(os.path.join(VD, "wav", base + ".wav"))
        if d.ndim > 1:
            d = d[:, 0]
        wavs[base] = d.astype(np.float64) / 32768.0
        pms[base] = load_pm(os.path.join(VD, "pm", base + ".pm"))
    return wavs[base], pms[base]

def pick(ph):
    c = sorted(inst[ph])
    lo, hi = len(c) * 2 // 5, len(c) * 3 // 5 + 1
    best, be = None, None
    es = []
    for d, b, t0, t1 in c[lo:hi][:40]:
        x, _ = wav(b)
        seg = x[int(t0 * FS0):int(t1 * FS0)]
        es.append((np.sqrt(np.mean(seg ** 2)) if len(seg) else 0, d, b, t0, t1))
    es.sort()
    return es[len(es) // 2][1:]

def adpcm2(x):
    """2-bit adaptive delta coding and back (what the 6809 player would do)."""
    y, out, step = 0.0, [], 0.02
    for v in x:
        e = v - y
        q = (1 if abs(e) > step else 0)
        s = 1 if e >= 0 else -1
        y += s * step * (2 if q else 0.5)
        step = min(0.5, step * 1.5) if q else max(0.004, step * 0.8)
        out.append(y)
    return np.array(out), (len(x) * 2 + 7) // 8

def zero_phase_half(p):
    """a period with its phase made zero (its magnitude spectrum only): it
    comes out symmetric; the quieter half dropped (zeros), as Mozer's."""
    m = np.abs(np.fft.rfft(p))
    z = np.fft.irfft(m, len(p))
    z = np.roll(z, len(p) // 2)              # the peak in the middle
    h = len(p) // 4
    w = np.zeros(len(p))
    w[len(p) // 2 - h:len(p) // 2 + h] = 1   # the strong half kept
    return z * w

units, total = {}, 0
for ph in sorted(inst):
    d, b, t0, t1 = pick(ph)
    x, pm = wav(b)
    MG = float(os.environ.get("MARGIN", "0.0"))   # into the neighbours (s)
    t0m, t1m = max(0.0, t0 - MG), t1 + MG
    seg = x[int(t0m * FS0):int(t1m * FS0)]
    seg = resample_poly(seg, 89, 160)
    t0 = t0m
    fct = factor(ph)
    if os.environ.get("RAW"):
        marks = pm[(pm >= t0) & (pm <= t1m)]
        marks = ((marks - t0) * FS).astype(int)
        if (ph in VOICED or ph in VFRIC) and len(marks) >= 3:
            out, acc = [], 0.0          # each period repeated: longer, same pitch
            for k in range(len(marks) - 1):
                acc += fct
                while acc >= 1:
                    out.extend(seg[marks[k]:marks[k + 1]])
                    acc -= 1
            units[ph] = np.array(out)
        elif ph in UFRIC and fct > 1:
            n = int(len(seg) * fct)     # noise: a stretch of it again
            units[ph] = np.concatenate([seg, seg[len(seg) // 3:]])[:n]
        else:
            units[ph] = seg
        continue
    if ph in VOICED or ph in VFRIC:
        marks = pm[(pm >= t0) & (pm <= t1m)]
        marks = ((marks - t0) * FS).astype(int)
        if len(marks) >= 3:
            out, nb = [], 0
            k = 0
            while k < len(marks) - 1:
                a, e = marks[k], marks[k + 1]
                p = seg[a:e]
                if len(p) < 8:
                    k += 1
                    continue
                n = min(3, len(marks) - 1 - k)          # kept: one in three
                rep = max(1, int(round(n * fct)))       # played: longer
                zp = zero_phase_half(p) if ph in VOICED else p
                dz, nbytes = adpcm2(zp[len(zp) // 4:3 * len(zp) // 4] if ph in VOICED else zp)
                if ph in VOICED:
                    full = np.zeros(len(p))
                    full[len(p) // 4:len(p) // 4 + len(dz)] = dz
                else:
                    full = dz
                for _ in range(rep):
                    out.extend(full)
                nb += nbytes + 1
                k += n
            units[ph] = np.array(out)
            total += nb
            continue
    dz, nb = adpcm2(seg)
    if ph in UFRIC and fct > 1:
        dz = np.concatenate([dz, dz[len(dz) // 3:]])[:int(len(dz) * fct)]
    units[ph] = dz
    total += nb

def say(phones):
    out = []
    for ph in phones:
        if ph == "pau":
            out.extend(np.zeros(int(0.25 * FS)))
            continue
        u = units[ph]
        f = min(len(u) // 2, int(float(os.environ.get("XFADE", "0.004")) * FS))
        if out and f:
            r = np.linspace(0, 1, f)
            tail = np.array(out[-f:]) * (1 - r) + u[:f] * r
            out[-f:] = list(tail)
            out.extend(u[f:])
        else:
            out.extend(u)
    y = np.array(out)
    y = y / (np.max(np.abs(y)) + 1e-9)
    y = np.round((y * 0.5 + 0.5) * 63) / 63 * 2 - 1     # the 6-bit DAC
    return y

text = ("hh ax l ow f r ah m t ay g er pau t ay p hh iy r pau dh eh n p r eh s "
        "eh n t er pau pau w eh l k ah m t uw dh ax t ay g er ao p er ey t ih ng s ih s t ax m").split()
y = say(text)
wavfile.write(OUT, FS, (y * 20000).astype(np.int16))
print("%s: %d phones, the set %d bytes, %.1f s of speech" % (OUT, len(units), total, len(y) / FS))
