#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mktbtok.py - TigerBASIC's keyword table (apps/tbtok_tab.inc) from one
list. Tokens are numbered from $80 in this order, so new keywords go at the
end. A keyword marked F is a function (no space before its "("); O an
operator word (AND, MOD...); the rest are statements and their parts."""
import os
import sys

KEYWORDS = """
PRINT INPUT LET IF THEN ELSE ELSEIF END FOR TO STEP NEXT WHILE WEND DO LOOP
UNTIL EXIT GOTO GOSUB RETURN DIM REDIM REM DATA READ RESTORE SUB FUNCTION CALL
SHARED STATIC CONST SELECT CASE IS ON STOP CLS LOCATE RANDOMIZE SWAP AS INTEGER
SINGLE STRING OPEN CLOSE LINE GET PUT
AND:O OR:O NOT:O XOR:O MOD:O EQV:O IMP:O
ABS:F ATN:F COS:F EXP:F FIX:F INT:F LOG:F RND:F SGN:F SIN:F SQR:F TAN:F VAL:F
LEN:F ASC:F CHR$:F STR$:F LEFT$:F RIGHT$:F MID$:F INSTR:F SPACE$:F STRING$:F
UCASE$:F LCASE$:F TAB:F SPC:F TIMER:F INKEY$:F
REPEAT
""".split()

T_FIRST = 0x80


def table():
    out = []
    for i, k in enumerate(KEYWORDS):
        name, _, cls = k.partition(":")
        out.append((name, T_FIRST + i, cls))
    return out


def main():
    rows = table()
    assert T_FIRST + len(rows) <= 0x100
    L = ["; SPDX-FileCopyrightText: 2026 The TIGER contributors",
         "; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception",
         "; tbtok_tab.inc - made by tools/mktbtok.py: do not edit", ";"]
    for name, tok, _ in rows:
        L.append(f"T_{name.replace('$', 'S'):<16}equ     ${tok:02X}")
    L.append(f"T_LAST          equ     ${T_FIRST + len(rows) - 1:02X}")
    L.append("; the keywords in token order, each one's last character + $80")
    L.append("tk_kw")
    for name, _, _ in rows:
        body = ",".join(f"${ord(c):02X}" for c in name[:-1])
        last = f"${ord(name[-1]) | 0x80:02X}"
        L.append(f"                fcb     {body + ',' if body else ''}{last}   ; {name}")
    L.append("                fcb     0")
    L.append("; a bit for each token from $80: 1 for a function or a value")
    L.append("tk_fn")
    bits = [0] * 16
    for name, tok, cls in rows:
        if cls == "F":
            bits[(tok - T_FIRST) >> 3] |= 0x80 >> ((tok - T_FIRST) & 7)
    L.append("                fcb     " + ",".join(f"${b:02X}" for b in bits))
    L.append("; and one for an operator word (AND, MOD...)")
    L.append("tk_op")
    bits = [0] * 16
    for name, tok, cls in rows:
        if cls == "O":
            bits[(tok - T_FIRST) >> 3] |= 0x80 >> ((tok - T_FIRST) & 7)
    L.append("                fcb     " + ",".join(f"${b:02X}" for b in bits))
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "apps", "tbtok_tab.inc")
    open(out, "w").write("\n".join(L) + "\n")
    print(f"{len(rows)} keywords, ${T_FIRST:02X}-${T_FIRST + len(rows) - 1:02X}", file=sys.stderr)


if __name__ == "__main__":
    main()
