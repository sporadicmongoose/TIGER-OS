#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""gblist.py - list a geoBASIC program stored in a GEOS .D64 image.

Usage: gblist.py IMAGE NAME        print the program text (record 13)
       gblist.py IMAGE NAME -r     also show which VLIR records exist

geoBASIC programs are VLIR "basic data" files. Record 13 holds the program as
lines of: length byte (whole line), line number (2 bytes, low first), text,
$00. Tokens $80-$FF are keywords (table read from GeoBasic's record 15);
text inside quotes and after REM is not tokenized.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from d64 import D64

TOKENS = ("END FOR NEXT DATA INPUT DIM READ GOTO RUN IF FONT ONERR RETURN REM DEBUG ON "
 "FRECT LOAD SAVE DEF POKE PRINT SPRT LIST OPEN GET TAB( TO FN SPC( THEN NOT "
 "STEP + - * / ^ AND OR > = < SGN INT ABS USR FRE "
 "SQR RND LOG EXP COS SIN TAN ATN PEEK LEN STR$ VAL ASC CHR$ MOUSEX MOUSEY "
 "XPOS YPOS DPEEK FIND EOF CHKPT MOUSEIN LEFT$ RIGHT$ MID$ WINDOW PRASCII NEWPAGE PRSCREEN PRNTER POP "
 "SOUND VOICE LINE SETCOL POINT PATTERN INVRECT RECT PROMPT RESTORE MOUSE HEADER DBSTRN DBFILE MAINLOOP CLS "
 "DIALOG MENU BITMAP ICON SETPOS SYSINFO SPRITE REPEAT LOOP WHILE UNTIL COLRECT DPOKE RDBYTE DREAD CALL "
 "SPRCOL PROCESS DELPROC MACRO ENDMAC MACLET GOSUB REDRAW BUTTON DELETE INSERT APPEND WRITE PTREC CREATE CLOSE").split()
assert len(TOKENS) == 128

def detok(body):
    out = []; quote = rem = False
    for c in body:
        if quote or rem or c < 0x80:
            ch = chr(c) if 32 <= c < 127 else '{%02X}' % c
            out.append(ch)
            if c == 0x22: quote = not quote
        else:
            t = TOKENS[c - 0x80]
            out.append(t)
            if t == 'REM': rem = True
    return ''.join(out)

def listing(rec):
    i = 0; lines = []
    while i < len(rec) and rec[i]:
        n = rec[i]; num = rec[i+1] | rec[i+2] << 8
        body = rec[i+3:i+n-1]
        lines.append(f"{num} {detok(body).lstrip()}")
        i += n
    return lines

if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 2: print(__doc__); sys.exit()
    d = D64(a[0]); e = d.find(a[1]); recs = d.records(e)
    if '-r' in a:
        print('records:', {i: len(r) for i, r in enumerate(recs) if r})
    for r in range(13, len(recs)):
        if recs[r]:
            if '-r' in a: print(f'--- record {r}')
            print('\n'.join(listing(recs[r])))
