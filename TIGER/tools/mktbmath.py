#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mktbmath.py - the constants and polynomial coefficients for TigerBASIC's
maths functions (apps/tbmath.asm), in the 5-byte number format; writes
apps/tbmath_tab.inc. Needs mpmath (pip install mpmath).

Each polynomial is a Chebyshev fit (mpmath.chebyfit) on the reduced range the
routine uses, checked here for its largest relative error:
  LOG  2 atanh(z)/z in w = z^2, |z| <= (sqrt2-1)/(sqrt2+1)     degree 4
  EXP  e^r, |r| <= ln2/2                                       degree 8
  SIN  sin(r)/r in w = r^2, |r| <= pi/4                        degree 4
  COS  cos(r) in w = r^2, |r| <= pi/4                          degree 5
  ATN  atan(x)/x in w = x^2, |x| <= tan(pi/12)                 degree 5
  SQR  a first guess a + b f for sqrt(f), 1/4 <= f < 1         degree 1
A table is a count byte, then the coefficients, highest degree first.
"""
import os
import mpmath as mp

mp.mp.dps = 40
HERE = os.path.dirname(os.path.abspath(__file__))


def pack(x):
    x = mp.mpf(x)
    if x == 0:
        return bytes(5)
    s = x < 0
    x = abs(x)
    e = int(mp.floor(mp.log(x, 2))) + 1
    m = x / mp.mpf(2) ** e
    while m >= 1:
        m /= 2
        e += 1
    while m < 0.5:
        m *= 2
        e -= 1
    mi = int(mp.nint(m * 2 ** 32))
    if mi == 2 ** 32:
        mi //= 2
        e += 1
    b = mi.to_bytes(4, "big")
    return bytes([e + 128, (b[0] & 0x7F) | (0x80 if s else 0)]) + b[1:]


def unpack(b):
    if b[0] == 0:
        return mp.mpf(0)
    m = int.from_bytes(bytes([b[1] | 0x80]) + b[2:], "big")
    v = mp.mpf(m) / 2 ** 32 * mp.mpf(2) ** (b[0] - 128)
    return -v if b[1] & 0x80 else v


def fcb(label, v, note):
    return f"{label:<16}fcb     " + ",".join(f"${c:02X}" for c in pack(v)) + f"  ; {note}"


def fit(f, a, b, deg):
    p, _ = mp.chebyfit(f, [a, b], deg + 1, error=True)
    # the error of the coefficients as they are stored
    q = [unpack(pack(c)) for c in p]
    err = max(abs(mp.polyval(q, x) / f(x) - 1) for x in mp.linspace(a, b, 600))
    return q, err


out = ["; tbmath_tab.inc - made by tools/mktbmath.py: do not edit", ""]


def table(label, f, a, b, deg, note):
    q, err = fit(f, a, b, deg)
    out.append(f"; {note}: degree {deg}, largest relative error {mp.nstr(err, 3)}")
    out.append(f"{label:<16}fcb     {deg + 1}")
    for c in q:
        out.append(f"                fcb     " + ",".join(f"${x:02X}" for x in pack(c)) +
                   f"  ; {mp.nstr(c, 12)}")
    out.append("")
    print(f"{label}: {note}, degree {deg}, error {mp.nstr(err, 3)}")


zmax = (mp.sqrt(2) - 1) / (mp.sqrt(2) + 1)
table("ft_log", lambda w: 2 * mp.atanh(mp.sqrt(w)) / mp.sqrt(w) if w > 0 else mp.mpf(2),
      0, zmax ** 2, 4, "LOG: 2 atanh(z)/z in z^2")
table("ft_exp", mp.exp, -mp.ln(2) / 2, mp.ln(2) / 2, 8, "EXP: e^r")
table("ft_sn", lambda w: mp.sin(mp.sqrt(w)) / mp.sqrt(w) if w > 0 else mp.mpf(1),
      0, (mp.pi / 4) ** 2, 4, "SIN: sin(r)/r in r^2, |r| <= pi/4")
table("ft_cs", lambda w: mp.cos(mp.sqrt(w)), 0, (mp.pi / 4) ** 2, 5,
      "COS: cos(r) in r^2, |r| <= pi/4")
t = mp.tan(mp.pi / 12)
table("ft_atn", lambda w: mp.atan(mp.sqrt(w)) / mp.sqrt(w) if w > 0 else mp.mpf(1),
      0, t ** 2, 5, "ATN: atan(x)/x in x^2")
table("ft_sqr", mp.sqrt, mp.mpf(1) / 4, 1, 1, "SQR's first guess")

# ln 2 split for EXP: a high part of 24 bits (n x it is exact for |n| < 256)
ln2 = mp.ln(2)
hi = mp.floor(ln2 * 2 ** 24) / 2 ** 24
lo = ln2 - hi
out += [fcb("fc_ln2", ln2, "ln 2"),
        fcb("fc_ln2h", hi, "ln 2, its first 24 bits"),
        fcb("fc_ln2l", lo, "ln 2 less that"),
        fcb("fc_iln2", 1 / ln2, "1 / ln 2"),
        fcb("fc_sqh", mp.sqrt(mp.mpf(1) / 2), "sqrt(1/2)"),
        fcb("fc_2pi", 2 / mp.pi, "2 / pi"),
        fcb("fc_p2h", mp.floor(mp.pi / 2 * 2 ** 15) / 2 ** 15, "pi / 2, its first 16 bits"),
        fcb("fc_p2l", mp.pi / 2 - mp.floor(mp.pi / 2 * 2 ** 15) / 2 ** 15, "pi / 2 less that"),
        fcb("fc_pi2", mp.pi / 2, "pi / 2"),
        fcb("fc_pi6", mp.pi / 6, "pi / 6"),
        fcb("fc_rt3", mp.sqrt(3), "sqrt 3"),
        fcb("fc_t12", t, "tan(pi / 12)"),
        fcb("fc_one", 1, "1"),
        fcb("fc_qtr", mp.mpf(1) / 4, "1/4"),
        fcb("fc_exmax", mp.mpf("88.0296919"), "EXP's largest argument"),
        fcb("fc_exmin", mp.mpf("-89.4159862"), "EXP below this: 0"), ""]
open(os.path.join(HERE, "..", "apps", "tbmath_tab.inc"), "w").write("\n".join(out))
