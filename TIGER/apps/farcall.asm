; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; farcall.asm - "Far Calls" (2026-12-27; out of the Kernal): code kept in a
; VM handle's pages (vmCode), each page a segment of position-independent
; code (docs/virtual-memory.md).
;
;       swi3
;       fcb     segment         ; a page of vmCode
;       fdb     offset          ; the routine, from the segment's start
;
; The first far call loads this module (kernal/modstub.asm fc_swi3), which
; then takes the SWI3 vector itself, until EnterDeskTop lets it go.
;
; The segment is mapped (read first if it is out), the routine runs with the
; registers as the caller left them, and its RTS comes back through fc_ret.
; The rule for a segment that waits for a call to return:
;   IT COMES BACK AT THE ADDRESS IT LEFT.
; So any address in it stays right: the return of the far call, those of its
; own BSRs, and one the Kernal holds while it calls the program back. Its
; frame is its "home" until its first call has returned (fc_cnt counts them,
; vmcommon.inc). When there is no memory for another frame a segment goes in
; the home used longest ago; one frame is enough. Data may borrow a waiting
; segment's frame too (vmmgr.asm vf_lend), and must have let it go (VMUnmap)
; when that segment goes on.
;   On a MOOH or Color Computer 3 a page in a block is shown in the paging
; window instead: always the same address, no frame and no home.
;
; A callee that cannot be mapped: the call is skipped, carry set, X the
; error. A caller that cannot come back (its disk gone and refused, or data
; still mapped in its frame): panic.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "fcsyms.inc"
                include "vmcommon.inc"

SEGS            equ     64
NONE            equ     $FF

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     fc_exports
                fdb     0
mod_name        fcs     "Far Calls"
fc_exports      fdb     fc_first

                lbra    fc_give         ; (at fc_first-3: kernal/modstub.asm fcg_go)
; from the Kernal's fc_swi3 (its BSR's return on the SWI3's frame)
fc_first        leas    2,s
                leax    fc_call,pcr
                stx     SV_SWI3+1
                ldd     #0
                std     fc_cnt
                std     fc_cnt+2

; the SWI3's frame: CC A B DP X Y U PC. Six bytes more under it, so that it
; is: the frame (PC the routine), fc_ret, the caller's segment, 1 if this
; call gave the callee its home, the return
fc_call         leas    -6,s
                leax    ,s
                ldb     #5
fcc_m           ldu     6,x
                stu     ,x++
                decb
                bne     fcc_m
                ldx     16,s
                ldb     ,x+             ; the segment
                ldu     ,x++            ; the routine's offset
                stx     16,s            ; back past the three bytes
                stu     10,s
                lda     vmCode          ; (2026-12-27) 8K pages of four pieces
                bpl     fcc_1           ;   (CD_PCS): the piece's page, and
                tfr     b,a             ;   where it is in it
                lsrb
                lsrb
                anda    #3
                lsla
                lsla
                lsla
                adda    10,s
                sta     10,s
fcc_1
                lda     fc_cur
                sta     14,s
                lbsr    place
                bcs     fcc_e
                sta     15,s
                stb     fc_cur
                sty     fc_base
                tfr     y,d
                addd    10,s
                std     10,s
                leax    fc_ret,pcr
                stx     12,s
                rti
fcc_e           stx     4,s             ; skipped: carry set, X the error
                lda     ,s
                ora     #CC_C
                sta     ,s
                ldb     14,s
                bsr     back
                leax    10,s            ; the frame where it was
                ldb     #5
fce_m           ldu     ,--x
                stu     6,x
                decb
                bne     fce_m
                leas    6,s
                rti

; the callee's RTS: its home given up if it was this call's, the caller back
; (its segment at 10, the home at 11, the return at 12)
fc_ret          pshs    u,y,x,dp,b,a,cc
                tst     11,s
                beq     fcr_1
                ldb     fc_cur
                leau    home,pcr
                lda     b,u
                pshs    a
                lda     #NONE
                sta     b,u
                puls    b
                ldu     #fc_cnt
                dec     b,u
                bne     fcr_1           ; (another waits for this frame)
                ldb     fc_cur
                lbsr    pte
                bcs     fcr_1           ; (the program freed its code)
                lda     ,x
                anda    #~VP_MAP
                sta     ,x
fcr_1           ldb     10,s
                bsr     back
                puls    cc,a,b,dp,x,y,u
                leas    2,s
                rts

; B = the segment to go on in, or none: there again
back            stb     fc_cur
                cmpb    #NONE
                bne     bk_s
                bra     win_off
bk_s            bsr     place
                bcs     bk_no
                tsta                    ; (a new place for one that waits:
                bne     bk_no           ;   cannot be)
                sty     fc_base
                rts
bk_no           jsr     k_Panic

; the window as resident code sees it
win_off         tst     mmuKind
                beq     wo_x
                lda     wl_own
                sta     win3
                sta     WIN_TR
wo_x            rts

;----------------------------------------------------------------------
; place: B = a segment -> Y = where, A = 1 if it was given a home now; B
; kept. Carry set: X the error.
;----------------------------------------------------------------------
place           cmpb    #SEGS
                blo     pl_ok
                ldx     #INV_RECORD
                orcc    #CC_C
                rts
pl_ok           pshs    b
                leau    home,pcr
                lda     b,u
                cmpa    #NONE
                bne     pl_home
                tst     mmuKind         ; in a block: through the window
                beq     pl_ram
                lbsr    block
                bcs     pl_ram
                sta     win3
                sta     WIN_TR
                ldy     #WIN_ADDR
                clra                    ; (carry clear)
                puls    b,pc

pl_ram          lbsr    win_off
                ldb     ,s
                lbsr    pte
                bcs     pl_err
                lda     ,x
                bita    #VP_RAM
                bne     pl_in           ; in a frame: no need to ask
                lda     vmCode
                anda    #~CD_PCS
                ldb     ,s
                jsr     k_VMMap
                bcc     pl_new
                pshs    x               ; no room: a home then
                lbsr    oldest          ; A = that frame
                puls    x
                bcs     pl_err          ; none
                ldb     ,s
                lbsr    swap
                bcs     pl_err
pl_new          ldb     ,s
                lbsr    pte
pl_in           lda     1,x             ; its frame is its home now
                ldb     ,s
                leau    home,pcr
                sta     b,u
                ldu     #fc_cnt
                inc     a,u
                lbsr    touch
                lda     #1
                andcc   #~CC_C
                puls    b,pc
pl_err          orcc    #CC_C
                puls    b,pc

pl_home         lbsr    win_off         ; (A changed; read again)
                ldb     ,s
                leau    home,pcr
                lda     b,u
                pshs    a
                lbsr    pte             ; there still?
                puls    a
                ldb     ,x
                bitb    #VP_RAM
                bne     plh_in
                ldb     ,s
                lbsr    swap
                bcs     pl_err
                ldb     ,s
                lbsr    pte
plh_in          lbsr    touch
                clra
                puls    b,pc

; X = the page's table entry: mapped, used now; Y = where
touch           lda     ,x
                ora     #VP_MAP
                sta     ,x
                lda     1,x
                lbsr    frame
                inc     VM_AGE
                lda     VM_AGE
                sta     FR_AGE,u
                lda     FR_PG,u
                clrb
                tfr     d,y
                rts

; -> A = the home used longest ago (not one lent to data that is mapped),
; carry set if there is none
oldest          ldd     #NONE*256
                pshs    d,x,u           ; (A the best, B its age)
                clrb
ol_l            ldx     #fc_cnt
                tst     b,x
                beq     ol_n
                tfr     b,a
                lbsr    frame
                bsr     lent
                bcs     ol_n
                lda     VM_AGE
                suba    FR_AGE,u
                cmpa    1,s
                blo     ol_n
                sta     1,s
                stb     ,s
ol_n            incb
                cmpb    #VM_FRAMES
                blo     ol_l
                puls    d,x,u
                cmpa    #NONE
                beq     ol_no
                andcc   #~CC_C
                rts
ol_no           orcc    #CC_C
                rts

; U = a frame: carry set if data is mapped there (a big page: taken so)
lent            pshs    d,x
                ldb     FR_VP,u
                cmpb    #NONE
                beq     le_ok
                cmpb    #VM_PAGES
                bhs     le_no
                ldx     #VM_PT
                abx
                abx
                lda     ,x
                bita    #VP_MAP
                beq     le_ok
                lda     vmCode          ; mapped: code?
                anda    #~CD_PCS
                ldx     #VM_OBJ
                lsla
                leax    a,x
                subb    ,x
                blo     le_no
                cmpb    1,x
                bhs     le_no
le_ok           andcc   #~CC_C
                puls    d,x,pc
le_no           orcc    #CC_C
                puls    d,x,pc

; fc_give (2026-12-27; the Kernal's, when the pool has no room): the frame
; used longest ago with a page of the program's own code (cd_h) that neither
; runs nor waits: let go, for the file has it. Carry set: there is none
fc_give         ldd     #NONE*256
                pshs    d               ; (0 the best, 1 its age)
                clrb
fg_l            ldx     #fc_cnt
                tst     b,x
                bne     fg_n
                tfr     b,a
                lbsr    frame
                tst     FR_PG,u
                beq     fg_n
                bsr     fg_pte
                bcs     fg_n
                lda     ,x
                bita    #VP_MAP|VP_CHG
                bne     fg_n
                lda     VM_AGE
                suba    FR_AGE,u
                cmpa    1,s
                blo     fg_n
                stb     ,s
                sta     1,s
fg_n            incb
                cmpb    #VM_FRAMES
                blo     fg_l
                puls    d
                cmpa    #NONE
                beq     fg_no
                lbsr    frame
                bsr     fg_pte
                lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                ldb     FR_VP,u
                addb    #BK_SLOT&255
                std     ,x
                lda     #NONE
                sta     FR_VP,u
                lda     FR_PG,u
                clr     FR_PG,u
                clrb
                tfr     d,x
                ldb     FR_SZ,u
                jsr     mm_rel
                andcc   #~CC_C
                rts
fg_no           orcc    #CC_C
                rts
; U = a frame: X the table entry of the page in it, carry set if that is not
; the program's own code. B kept
fg_pte          pshs    b
                ldb     cd_h
                beq     fgp_no
                decb
                cmpb    #VM_OBJS
                bhs     fgp_no
                ldx     #VM_OBJ
                abx
                abx
                ldb     FR_VP,u
                cmpb    #VM_PAGES
                bhs     fgp_no
                subb    ,x
                bcs     fgp_x
                cmpb    1,x
                bhs     fgp_no
                ldb     FR_VP,u
                ldx     #VM_PT
                abx
                abx
                andcc   #~CC_C
fgp_x           puls    b,pc
fgp_no          orcc    #CC_C
                puls    b,pc

; A = a frame, B = a segment: put in it, what is there moved out. If it
; cannot be read, what was there is brought back: it waits there
swap            pshs    d
                bsr     frame
                ldb     FR_VP,u
                pshs    b
                ldd     1,s
                bsr     mapat
                bcc     sw_x
                pshs    x
                ldx     #VM_OBJ         ; its page's number to its segment
                ldb     vmCode
                andb    #~CD_PCS
                lslb
                abx
                ldb     2,s
                subb    ,x
                lbsr    pte             ; (code, and it did leave)
                bcs     sw_no
                lda     ,x
                bita    #VP_RAM
                bne     sw_no
                lda     3,s
                bsr     mapat
sw_no           puls    x
                orcc    #CC_C
sw_x            leas    3,s
                rts
; the VM Manager's vm_mapat: X = the frame
mapat           pshs    b
                tfr     a,b
                clra
                tfr     d,x
                puls    b
                lda     vmCode
                anda    #~CD_PCS
                bsr     ma_go
                rts
ma_go           pshs    d,x,y,u
                ldb     #26*2
                ldx     #vm_desc
                jmp     md_go

; A = a frame -> U its entry; A, B kept
frame           pshs    a
                ldu     #VM_FR
                lsla
                lsla
                leau    a,u
                puls    a,pc

; B = a segment -> X its page's table entry; carry set if it has none
pte             cmpb    #SEGS
                bhs     pt_no
                pshs    b
                ldb     vmCode
                andb    #~CD_PCS
                cmpb    #VM_OBJS
                bhs     pt_no1
                ldx     #VM_OBJ
                lslb
                abx
                puls    b
                cmpb    1,x
                bhs     pt_no
                addb    ,x
                ldx     #VM_PT
                abx
                abx
                andcc   #~CC_C
                rts
pt_no1          puls    b
pt_no           ldx     #INV_RECORD
                orcc    #CC_C
                rts

; block: the segment (under the return, on the stack) -> A = the MOOH's or
; Color Computer 3's block it is in, carry clear. Read from the tables
; (0.688: a far call must not need the VM Manager's own room); else asked
block           ldb     2,s
                bsr     pte
                bcs     bl_x
                lda     ,x              ; a swap copy, not in a frame, in a
                bita    #VP_RAM         ;   block
                bne     bl_ask
                bita    #VP_SWAP
                beq     bl_ask
                bita    #VP_HI
                bne     bl_ask
                lda     1,x
                cmpa    moohN
                bhs     bl_ask
                adda    moohB0
                andcc   #~CC_C
bl_x            rts
bl_ask          lda     vmCode
                anda    #~CD_PCS
                ldb     2,s
                jmp     k_VMBlock

home            fill    NONE,SEGS       ; each segment's home (a frame)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
