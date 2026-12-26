; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; lmtest.asm - "Linear Test": apps/linmem.asm on the real VM Manager
; (2026-12-22). 40K (twenty pages of 2K): written through one cursor, read back a
; byte at a time through another, then words across every page edge, and
; two far positions read in turn. Each byte is its position's low byte EOR
; its middle byte plus 1. A box says how it went.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

KB              equ     40

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+2*9+32
mod_name        fcs     "Linear Test"

; Y = the byte position (under 64K) -> A = the byte it should hold
pat             tfr     y,d
                pshs    a
                eorb    ,s+
                incb
                tfr     b,a
                rts

app_start       ldd     #KB
                lbsr    lm_alloc
                lbcs    e_alloc
                sta     h,pcr
                leau    ca,pcr
                leax    cb,pcr
                lbsr    lm_open
                leau    cb,pcr
                leax    ca,pcr
                lda     h,pcr
                lbsr    lm_open

                ldy     #0              ; write it all, 256 at a time
w_l             leax    buf,pcr
                pshs    y               ; the run's position
                ldu     #256
w_f             lbsr    pat
                sta     ,x+
                leay    1,y
                leau    -1,u
                cmpu    #0
                bne     w_f
                puls    x               ; X = the position
                pshs    y               ; the next run's
                leau    ca,pcr
                leay    buf,pcr
                ldd     #256
                pshs    d
                clrb
                lbsr    lm_write
                leas    2,s
                puls    y
                lbcs    e_write
                cmpy    #KB*1024
                bne     w_l

                ldy     #0              ; read it all, a byte at a time
r_l             leau    cb,pcr
                tfr     y,x
                clrb
                lbsr    lm_ld
                lbcs    e_read
                pshs    a
                lbsr    pat
                cmpa    ,s+
                lbne    e_byte
                leay    1,y
                cmpy    #KB*1024
                bne     r_l

                ldx     #$07FF          ; words across the page edges (2K)
x_l             leau    ca,pcr
                ldy     #$C35A
                clrb
                lbsr    lm_stw
                lbcs    e_write
                leau    cb,pcr
                clrb
                lbsr    lm_ldw
                lbcs    e_read
                cmpd    #$C35A
                lbne    e_byte
                cmpx    #$97FF
                beq     far
                leax    $0800,x
                bra     x_l

far             ldy     #10             ; two far positions in turn
f_l             pshs    y
                leau    ca,pcr
                ldx     #$0012
                clrb
                lbsr    lm_ld
                bcs     f_e
                ldy     #$0012
                pshs    a
                lbsr    pat
                cmpa    ,s+
                bne     f_b
                leau    cb,pcr
                ldx     #$9345
                clrb
                lbsr    lm_ld
                bcs     f_e
                ldy     #$9345
                pshs    a
                lbsr    pat
                cmpa    ,s+
                bne     f_b
                puls    y
                leay    -1,y
                bne     f_l
                leau    ca,pcr
                lbsr    lm_drop
                leau    cb,pcr
                lbsr    lm_drop
                lda     h,pcr
                jsr     VMFree
                leax    s_ok,pcr
                bra     show
f_b             puls    y
e_byte          leax    s_byte,pcr
                bra     show
f_e             puls    y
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

dlg             fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a2
                fcb     DBVARSTR,16,36
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_title         fcn     "Linear memory, 40K:"
s_ok            fcn     "every byte came back right."
s_byte          fcn     "A byte came back wrong!"
s_read          fcn     "A read failed."
s_write         fcn     "A write failed."
s_alloc         fcn     "No room for 40K."
h               fcb     0

                include "linmem.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
buf             equ     mod_end         ; 256 bytes
ca              equ     mod_end+256     ; the two cursors
cb              equ     mod_end+256+9
