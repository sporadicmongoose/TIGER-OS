; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; walk.inc - a folder and all in it (2026-12-30), for find and du. The command
; has WK_PE (2 bytes of the direct page), path (PLEN+1 bytes) and
;   see      each thing in it: X = its name, A = its GEOS type, its entry in
;            dirEntryBuf, path its whole name. No register need be kept
;   leave_   a folder is done with (only with WK_LV: du's; A, X = tot, 3 bytes,
;            as it was before it)
; The Kernal keeps one place in one folder: after a folder inside it, the
; entries are counted off again.
;----------------------------------------------------------------------
PLEN            equ     120
; X = a path: into path and, a folder, gone into: A = FOLDER; else A = its
; type and X = its name
wk_start        pshs    x
                leay    path,pcr
                bsr     wk_cpy
                puls    x
                SH      SH_AT
                lda     #FOLDER
                tst     ,x
                beq     ws_x            ; (it is a folder's: there already)
                SH      SH_STAT
                bcs     ws_no
                cmpa    #FOLDER
                bne     ws_x
                SH      SH_CHDIR
                lda     #FOLDER
ws_x            rts
ws_no           ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
; X = a name, Y = where in path: put there, WK_PE after it
wk_cpy          pshs    x
                leax    path+PLEN,pcr
                exg     x,y             ; (Y = its end)
                puls    d
                exg     d,x             ; X = the name, D = where
                pshs    y
                tfr     d,y
wc1             lda     ,x+
                sta     ,y
                beq     wc2
                leay    1,y
                cmpy    ,s
                bls     wc1
                leax    s_long,pcr
                SH      SH_ERRX
wc2             sty     <WK_PE
                puls    y,pc
; all that is in this folder
wk              ldd     #0
                pshs    d               ; (entries done with)
wk1             ldy     ,s              ; from the first on, past those
                leay    1,y
                clra
wk2             SH      SH_READDIR
                bcs     wk_x
                lda     #1
                leay    -1,y
                bne     wk2
                ldy     ,s
                leay    1,y
                sty     ,s
                ldy     #1              ; (then the next)
                ldb     ,x              ; "." and "..": not they
                cmpb    #'.'
                bne     wk3
                ldb     1,x
                beq     wk2
                cmpb    #'.'
                bne     wk3
                ldb     2,x
                beq     wk2
wk3             ldy     <WK_PE          ; its name after the folder's
                pshs    y
                lda     -1,y
                cmpa    #'/'
                beq     wk4
                lda     #'/'
                sta     ,y+
wk4             pshs    y
                bsr     wk_cpy
                ldx     ,s
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     wk_in
                lbsr    see
                puls    x,y
                sty     <WK_PE
                clr     ,y
                ldy     #1
                tfr     y,d
                tfr     b,a
                bra     wk2
wk_in           equ     *
                ifdef   WK_LV
                lda     <tot
                ldx     <tot+1
                pshs    a,x
                lda     #FOLDER
                lbsr    see
                ldx     3,s
                else
                lbsr    see
                ldx     ,s
                endc
                SH      SH_CHDIR        ; into it, and out again
                bsr     wk
                leax    s_up,pcr
                SH      SH_CHDIR
                ifdef   WK_LV
                puls    a,x
                lbsr    leave_
                endc
                puls    x,y
                sty     <WK_PE
                clr     ,y
                lbra    wk1
wk_x            puls    d,pc
s_up            fcn     ".."
s_long          fcn     "Path too long"
