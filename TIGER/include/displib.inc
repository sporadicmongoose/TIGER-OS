; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; displib.inc - the Display manager's calls for programs (2026-12-19).
; Programs never read or write screen memory (the design document, "No
; direct screen access"): they draw with the Kernal's graphics routines
; and these, on a screen of any size (scrWidth, scrHeight) and colours. For now in the I/O Library module (apps/iodisp.asm), reached
; through IOCall:   DM  DM_BLIT    (the macro: JSR IOCall / FCB n)
; Buffers: 1 bit a dot, rows in order, each r1L bytes; bit 7 the left dot,
; a set bit black. Every register is kept; carry clear.
;   DM_BLIT    X = the buffer, r1L = its width in bytes, r1H = its height,
;              r3 = x (dots; signed: -32768..32767, what is left of 0 or
;              right of the screen is not drawn), r2L = y, B = the mode: 0
;              copy (white where clear), 1 black where set (the rest
;              untouched), 2 through the mask at U (as the buffer: where it
;              is set the buffer's dot, elsewhere the screen kept); (2026-12-20)
;              + $80: r2L is signed (-128..127) and what is above line 0 is
;              not drawn (without it r2L is 0-255, as before). r5 = a clip
;              box: 4 bytes, top and bottom lines, left and right byte
;              columns (dots / 8); 0: the whole screen.
;   DM_READ    X = the buffer, r1L, r1H, r3, r2L and B bit 7 as DM_BLIT (the
;              rest of B is not used): that part of the screen copied into
;              it (outside the screen, left, right, above or below: white).
;   DM_SCROLL  r2L/r2H = the top and bottom lines, r3/r4 = the left and
;              right dots (whole bytes: r3 & 7 = 0, r4 & 7 = 7), A = rows
;              (+ up, - down): moved; the rows left filled with the
;              current pattern (SetPattern).
;   DM_FILL    r2L/r2H, r3/r4 = the rectangle (as Rectangle), X = 8
;              bytes: the program's own 8 x 8 pattern (as GEOS patterns:
;              aligned to the screen).
;----------------------------------------------------------------------
;   (2026-12-19) Full-screen graphics, DirectDraw's model: while a mode
;   is on, DM_BLIT, DM_READ, DM_SCROLL and DM_FILL draw in it, buffers in
;   the mode's own packing (1, 2 or 4 bits a dot, bytes as the screen holds
;   them; DM_FILL and DM_SCROLL in whole bytes); CLEAR+BREAK always comes
;   back to the GUI.
;   DM_FULL    A = the mode (0-3: the VDG's RG2, CG3, RG3, CG6; B = the colour set; $10-$24 a GIME
;              mode, B = the lines: 0 192, 1 200, 2 225) -> X = its record
;              (DMR_*, no addresses). Carry set: not on this machine (X =
;              the error). + $80 in B (2026-12-30), a GIME mode only: two screens,
;              drawn on one while the other shows, both cleared: DM_FLIP.
;              It takes twice the memory: carry set, X = the error, if there
;              isn't that much; ask again without it then.
;              (2026-12-22: on a stock Color Computer 2, a MOOH and a Color
;              Computer 3 since 0.798, the Display Manager module at the
;              pool's top.)
;   DM_GUI     back to the GUI.
;   DM_PALETTE A = 0-15, B = an RGB code (R1 G1 B1 R0 G0 B0); A = $FF, X =
;              16 codes: a GIME mode's colours. Carry set: no palette.
;   DM_FLIP    two screens: the one drawn on is shown from the next frame, and
;              drawing goes to the other, which holds the picture before the
;              one now shown. It waits for the frame, so no DM_VSYNC beside it.
;              Carry set, X = INV_PARAM: only one screen (or the GUI).
;   DM_MODES   X = a buffer, D = its size (169 is enough): the video
;              driver's mode list in it. Carry set, X = the error.
;   DM_VSYNC   waits for the next frame: draw then, for movement without
;              tearing.
;   DM_COLOR   (2026-12-28) r2L/r2H, r3/r4 = a rectangle, A = a colour, 0-15
;              (EGA's order, 6 is orange; 15 - n is n's opposite), or
;              a role, DMC_*; B = 0 an area, 1 a line (1 dot wide or high). A
;              screen with fewer colours shows an area in dots and a line
;              solid, dotted or white. Carry set, X = INV_PARAM, in a
;              full-screen mode or with a B that isn't here.
;              B = 2: the text drawn from now on (PutChar, PutString): A =
;              its colour or role, X = what is behind it, a colour or role,
;              or $FFFF: nothing, what is there stays. With 2 colours: white on
;              black where it is dark behind it, else black on white
;              (currentMode's SET_REVERSE). Put it back (A = 0, X = 15) before
;              anything else draws: a box or menu would use it too.
DMC_SELECT      equ     $80             ; what is selected
DMC_SELTEXT     equ     $81             ;   and the text on it
DMC_UNAVAIL     equ     $82             ; what can't be used now
DMC_SHADOW      equ     $83
DMR_MODE        equ     0               ; DM_FULL's record
DMR_WIDTH       equ     1               ; (2) dots
DMR_LINES       equ     3               ; (2)
DMR_COLS        equ     5               ; 2, 4 or 16
DMR_BPR         equ     6               ; (2) bytes a row
DMR_BYTES       equ     8               ; (2) the screen's size
DM_BLIT         equ     96
DM_READ         equ     99
DM_SCROLL       equ     102
DM_FILL         equ     105
DM_FULL         equ     108
DM_GUI          equ     111
DM_PALETTE      equ     114
DM_FLIP         equ     117
DM_MODES        equ     120
DM_VSYNC        equ     123
DM_COLOR        equ     126

DM              macro
                jsr     IOCall
                fcb     \1
                endm
