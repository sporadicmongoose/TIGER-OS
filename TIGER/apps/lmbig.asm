; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; lmbig.asm - "Big Linear Test" (2026-12-26): apps/linmem.asm on a big
; handle: 3000K (a swap file's region past its pool). A word is written at
; 48 positions, 61,441 bytes apart (120 pages of 512 bytes), so every one is in a page
; of its own and the four frames move them out and in; then each word is
; read back, and the byte beside it, in a page never written, must be 0.
; A box says how it went.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

KB              equ     3000
N               equ     48

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+2*9+32
mod_name        fcs     "Big Linear Test"

app_start       ldd     #KB
                lbsr    lm_alloc
                lbcs    e_alloc
                sta     h,pcr
                leau    ca,pcr
                leax    cb,pcr
                lbsr    lm_open
                lda     h,pcr
                leau    cb,pcr
                leax    ca,pcr
                lbsr    lm_open
                clr     ci,pcr          ; write them
                clr     pb,pcr
                ldd     #0
                std     px,pcr
w_l             lda     ci,pcr
                tfr     a,b
                addd    #$A55A
                tfr     d,y
                ldb     pb,pcr
                ldx     px,pcr
                leau    ca,pcr
                lbsr    lm_stw
                lbcs    e_write
                lbsr    next
                lda     ci,pcr
                inca
                sta     ci,pcr
                cmpa    #N
                blo     w_l
                clr     ci,pcr          ; read them back
                clr     pb,pcr
                ldd     #0
                std     px,pcr
r_l             ldb     pb,pcr
                ldx     px,pcr
                leau    ca,pcr
                lbsr    lm_ldw
                lbcs    e_read
                pshs    d
                lda     ci,pcr
                tfr     a,b
                addd    #$A55A
                cmpd    ,s++
                lbne    e_byte
                ldx     px,pcr          ; and a page beside it, not written
                leax    $0200,x
                cmpx    px,pcr
                blo     r_n             ; (past 64K: not tried)
                ldb     pb,pcr
                leau    ca,pcr
                lbsr    lm_ld
                lbcs    e_read
                tsta
                lbne    e_zero
r_n             lbsr    next
                lda     ci,pcr
                inca
                sta     ci,pcr
                cmpa    #N
                blo     r_l
                clr     ci,pcr          ; phase 2: words 509 apart over 61K, from
                lda     #1              ;   $010000, a cursor each in turn (a
                sta     pb,pcr          ;   word often crosses a page, and the
                ldd     #0              ;   two often hold one frame together)
                std     px,pcr
p2w             lda     ci,pcr
                tfr     a,b
                addd    #$5AA5
                tfr     d,y
                lbsr    cur
                ldb     pb,pcr
                ldx     px,pcr
                lbsr    lm_stw
                lbcs    e_write
                lbsr    next2
                inc     ci,pcr
                lda     ci,pcr
                cmpa    #120
                blo     p2w
                clr     ci,pcr          ; read them back with the other cursor
                lda     #1
                sta     pb,pcr
                ldd     #0
                std     px,pcr
p2r             lda     ci,pcr
                eora    #1
                lbsr    curn
                ldb     pb,pcr
                ldx     px,pcr
                lbsr    lm_ldw
                lbcs    e_read
                pshs    d
                lda     ci,pcr
                tfr     a,b
                addd    #$5AA5
                cmpd    ,s++
                lbne    e_byte
                lbsr    next2
                inc     ci,pcr
                lda     ci,pcr
                cmpa    #120
                blo     p2r
                leau    ca,pcr
                lbsr    lm_drop
                leau    cb,pcr
                lbsr    lm_drop
                lda     h,pcr
                jsr     VMFree
                leax    s_ok,pcr
                bra     show
e_zero          leax    s_zero,pcr
                bra     show
e_byte          leax    s_byte,pcr
                bra     show
e_read          leax    s_read,pcr
                bra     show
e_write         leax    s_write,pcr
                bra     show
e_alloc         leax    s_alloc,pcr
show            stx     <a3
                leax    s_title,pcr
                stx     <a2
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

cur             lda     ci,pcr          ; U = the cursor for ci (A = ci)
curn            anda    #1
                bne     cur_b
                leau    ca,pcr
                rts
cur_b           leau    cb,pcr
                rts

next2           ldd     px,pcr          ; + 509
                addd    #509
                std     px,pcr
                bcc     nx2
                inc     pb,pcr
nx2             rts

next            ldd     px,pcr          ; the next position: + $F001
                addd    #$F001
                std     px,pcr
                bcc     nx_x
                inc     pb,pcr
nx_x            rts

dlg             fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a2
                fcb     DBVARSTR,16,36
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_title         fcn     "Big linear memory, 3000K:"
s_ok            fcn     "every word came back right."
s_zero          fcn     "A page never written was not 0!"
s_byte          fcn     "A word came back wrong!"
s_read          fcn     "A read failed."
s_write         fcn     "A write failed."
s_alloc         fcn     "No room for 3000K."
h               fcb     0
ci              fcb     0
pb              fcb     0
px              fdb     0

                include "linmem.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
ca              equ     mod_end         ; the cursors
cb              equ     mod_end+9
