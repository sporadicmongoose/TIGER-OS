; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; bktest.asm - "Backed Test": virtual pages that live in runs of sectors on a
; drive (2026-12-23). Six pages (48K, more than the frames) over three runs
; that end inside pages. tools/check_backed.py makes the disk, fills the
; sectors (each: its number in the backing, then that number + i in byte i),
; and checks the disk afterwards. This reads every sector through the pages,
; changes pages 1 and 4, pushes them out and reads the changes back.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"
                include "bksyms.inc"    ; k_VMBack: private, not in geosapi


PAGES           equ     6
S0              equ     2300            ; (tools/check_backed.py has the same)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+2*9+32
mod_name        fcs     "Backed Test"

app_start       clra                    ; 0 pages: must be refused
                jsr     VMAlloc
                lbcc    e_alloc
                lda     #PAGES
                jsr     VMAlloc
                lbcs    e_alloc
                sta     h,pcr
                leax    req,pcr         ; back it
                stx     <r0
                jsr     k_VMBack
                lbcs    e_back

                clr     chg,pcr         ; all six as the disk has them
                lbsr    read_all
                lbsr    change          ; pages 1 and 4 changed
                lbsr    read_all        ; (pushes them out, reads them back)
                lbsr    read_all
                lda     #2              ; page 2 changed and left in its
                sta     p,pcr           ;   frame: only VMFlush writes it
                lbsr    map
                lda     #$A5
                sta     2,y
                ldx     #1              ; changed
                lbsr    unmap
                lda     h,pcr
                jsr     VMFlush
                lbcs    e_back
                lda     h,pcr
                jsr     VMFree
                leax    s_ok,pcr
                lbra    show

; every page: each sector's number and last byte; pages 1 and 4 also the
; mark at byte 2, once changed
read_all        clr     p,pcr
ra_p            lbsr    map             ; Y = the page
                ldd     #32
                stb     n,pcr
                lda     p,pcr
                ldb     #32
                mul                     ; D = its first sector
ra_s            cmpd    ,y
                lbne    e_byte
                pshs    b
                addb    #255
                cmpb    255,y
                lbne    e_byte1
                puls    b
                tst     chg,pcr
                beq     ra_n
                pshs    a
                lda     p,pcr
                cmpa    #1
                beq     ra_m
                cmpa    #4
                bne     ra_o
ra_m            lda     2,y
                cmpa    #$A5
                lbne    e_byte1
ra_o            puls    a
ra_n            leay    256,y
                addd    #1
                dec     n,pcr
                bne     ra_s
                ldx     #0              ; unchanged
                lbsr    unmap
                inc     p,pcr
                lda     p,pcr
                cmpa    #PAGES
                blo     ra_p
                rts

change          lda     #1
                sta     p,pcr
                bsr     ch_p
                lda     #4
                sta     p,pcr
                bsr     ch_p
                inc     chg,pcr
                rts
ch_p            lbsr    map
                lda     #32
                sta     n,pcr
ch_s            lda     #$A5
                sta     2,y
                leay    256,y
                dec     n,pcr
                bne     ch_s
                ldx     #1              ; changed
                lbra    unmap

map             lda     h,pcr
                ldb     p,pcr
                jsr     VMMap
                lbcs    e_map
                rts
unmap           lda     h,pcr
                ldb     p,pcr
                jsr     VMUnmap
                lbcs    e_map
                rts

e_byte1         leas    1,s
e_byte          leas    2,s             ; (read_all's return)
                leax    s_byte,pcr
                bra     show
e_map           leax    s_map,pcr
                bra     show
e_back          leax    s_back,pcr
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
s_title         fcn     "Backed pages, 48K:"
s_ok            fcn     "every byte came back right."
s_byte          fcn     "A byte came back wrong!"
s_map           fcn     "A map failed."
s_back          fcn     "Backing was refused."
s_alloc         fcn     "No room for 48K."
h               fcb     0
p               fcb     0
n               fcb     0
chg             fcb     0
req             fcb     0,3             ; drive A, three runs
                fcb     0
                fdb     S0
                fcb     0
                fdb     40
                fcb     0
                fdb     S0+100
                fcb     0
                fdb     50
                fcb     0
                fdb     S0+200
                fcb     0
                fdb     102
                zmb     3               ; (where the module's check goes)
mod_end
