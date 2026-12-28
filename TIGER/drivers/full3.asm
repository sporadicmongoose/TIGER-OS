; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; full3.asm - "GIME Screen" (2026-12-28): the GUI on the Color Computer 3's
; own screen, 320 x 225 x 16, every dot of it, drawn there and nowhere else.
; Video (drivers/video.asm) loads it to put the screen on or off and lets it
; go after, as it does GIME Desk (the 1-bit screen shown another way), and
; finds it in the same way (include/gimedesk.inc).
;
; The first driver made to the driver standard (2026-12-28, draft 3): the
; module's class, the card, and the entries FIND, START and STOP after it.
; Export 0 is the card, export 1 INFO (it belongs in the full part, in far
; memory, with FEATURES and APPLY, when drivers can be divided).
; What stays: one pool page (ds_beg), and the part that draws
; (drivers/draw3.asm) at $0400, where the 1-bit screen was. A full-screen
; mode may use that memory, so the page brings it back from a copy past the
; end of the picture in the screen's fifth block.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "drvcard.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "gimedesk.inc"
                include "draw3.inc"
                include "d3k.inc"

DB_SEG          equ     $C000
DB_TR           equ     MOOH_TR0+6
DB_OWN          equ     GIME_OWN+6
F_NB            equ     5               ; its blocks
F_COPY          equ     $0D00           ; the copy's place in the fifth (the
                                        ;   picture ends at $0CA0)
F_KEEP          equ     2               ; free blocks left for the deskTop's code

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_DRIVR|ML_6809
                fcb     $81
                fcb     0
                fdb     f_exports
                fdb     0
                fcb     MC_VIDEO
                fcb     0
mod_name        fcs     "GIME Screen"
f_exports       fdb     f_card,f_info

; the card (include/drvcard.inc)
f_card          fcc     "DR"
                fcb     1               ; the standard's version
                fcb     MC_VIDEO
                fcb     5               ; its kind: Display's Screen
                fcb     DRM_CC3
                fcb     0               ; (no flags: its interrupt is the pointer's)
                fcb     3               ; entries
                fdb     f_title-f_card
                fdb     0               ; (no far part yet)
                fdb     0,0
                lbra    f_there         ; FIND
                lbra    f_start         ; START
                lbra    f_stop          ; STOP
f_title         fcn     "Color Computer 3, 320 x 225"

; FIND: carry set: not a Color Computer 3
f_there         pshs    a
                lda     mmuKind
                cmpa    #2
                puls    a
                beq     fth_y
                ldx     #INCOMPATIBLE
                orcc    #$01
                rts
fth_y           andcc   #$FE
                rts
; INFO: X = what it shows, as it is now (DRV_* in include/drvcard.inc)
f_info          pshs    d,y
                lbsr    f_find
                clra
                bcs     fin_1
                lda     DK_B0,x
fin_1           sta     f_ib0,pcr
                leax    f_irec,pcr
                andcc   #$FE
                puls    d,y,pc
f_irec          fdb     320,225,16,160  ; dots, rows, colours, bytes a row
                fcb     4,F_NB          ; bits a dot, blocks
f_ib0           fcb     0               ; the first (0: not on)
                fcb     0               ; it can't flip
; START, STOP: A lost. Carry set, X = INSUFF_SPACE: no room, and
; nothing has changed
f_stop          pshs    d,x,y,u
                clr     ,s
                bra     fd_go
f_start         bsr     f_there
                bcs     fst_x
                pshs    d,x,y,u
                lda     #1
                sta     ,s
fd_go           lbsr    f_find
                bcs     fd_new
                lda     ,s              ; on: off, or its colours again
                beq     fd_off
                jsr     DK_SHOW,x
                bra     fd_ok
fd_off          jsr     DK_HIDE,x
                lda     #$39            ; (g_dirty an RTS again)
                sta     g_dirty
                lbsr    f_give
                lda     DK_HND,x
                jsr     mm_dispose
fd_ok           puls    d,x,y,u
                andcc   #$FE
fst_x           rts
fd_new          lda     ,s
                beq     fd_ok
                lbsr    f_take          ; five blocks next to each other
                lbcs    fd_nr
                sta     f_b0,pcr
                ldb     #1              ; the page that stays
                jsr     mm_newtop
                lbcs    fd_nb
                sta     f_h,pcr
                jsr     mm_lock
                stx     f_x,pcr
                tfr     x,u
                leay    ds_beg,pcr
                ldx     #ds_end-ds_beg
fd_c            lda     ,y+
                sta     ,u+
                leax    -1,x
                bne     fd_c
                ldx     f_x,pcr
                lda     f_b0,pcr
                sta     DK_B0,x
                lda     f_h,pcr
                sta     DK_HND,x
                leay    dr_code,pcr     ; what the drawing part has to know
                lda     f_b0,pcr
                sta     DR_B0-DR_BASE,y
                lda     sv_blk
                adda    moohB0
                sta     DR_BS-DR_BASE,y
                lda     sv_nbk
                ldb     sv_blk
                incb
                bne     fd_s
                clra                    ; (no blocks: nothing is kept)
fd_s            sta     DR_SN-DR_BASE,y
                leau    ds_stab-ds_beg,x
                stu     DR_STAB-DR_BASE,y
                pshs    cc              ; its copy in the fifth block
                orcc    #CC_I
                lda     f_b0,pcr
                adda    #F_NB-1
                sta     >DB_TR
                ldu     #DB_SEG+F_COPY
                ldx     #dr_len
fd_k            lda     ,y+
                sta     ,u+
                leax    -1,x
                bne     fd_k
                lda     #DB_OWN
                sta     >DB_TR
                puls    cc
                ldx     f_x,pcr
                pshs    cc
                orcc    #CC_I|CC_F
                leay    DK_MARK,x       ; found from g_dirty, as a desk is
                sty     g_dirty+1
                lda     #$7E
                sta     g_dirty
                puls    cc
                jsr     DK_SHOW,x
                lbra    fd_ok
fd_nb           lda     f_b0,pcr
                lbsr    f_giv1
fd_nr           ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts

; f_find: X = the part that stays, carry clear if it is on
f_find          lda     g_dirty
                cmpa    #$7E
                bne     ff_n
                ldx     g_dirty+1
                leax    -DK_MARK,x
                ldd     DK_MAG,x
                cmpd    #$4453          ; "DS"
                bne     ff_n
                andcc   #$FE
                rts
ff_n            orcc    #$01
                rts

; f_take: five free blocks of VM's, from the top down, F_KEEP others left:
; A = the first; carry set: none. f_give: X = the page: they are free again
f_take          clrb                    ; how many are free
                clr     f_k,pcr
ft_c            pshs    b
                bsr     f_bit
                bita    ,x
                puls    b
                bne     ft_c1
                inc     f_k,pcr
ft_c1           incb
                cmpb    moohN
                blo     ft_c
                lda     f_k,pcr
                cmpa    #F_NB+F_KEEP
                blo     ft_no
                ldb     moohN
                subb    #F_NB
ft_l            stb     f_s,pcr
                lda     #F_NB
                sta     f_k,pcr
ft_t            bsr     f_bit
                bita    ,x
                bne     ft_n
                incb
                dec     f_k,pcr
                bne     ft_t
                ldb     f_s,pcr
                lda     #F_NB
                sta     f_k,pcr
ft_m            bsr     f_bit
                ora     ,x
                sta     ,x
                incb
                dec     f_k,pcr
                bne     ft_m
                lda     f_s,pcr
                adda    moohB0
                andcc   #$FE
                rts
ft_n            ldb     f_s,pcr
                decb
                bpl     ft_l
ft_no           orcc    #$01
                rts
f_give          lda     DK_B0,x
f_giv1          pshs    x
                suba    moohB0
                tfr     a,b
                lda     #F_NB
                sta     f_k,pcr
fg_l            bsr     f_bit
                coma
                anda    ,x
                sta     ,x
                incb
                dec     f_k,pcr
                bne     fg_l
                puls    x,pc
; f_bit: B = a slot -> X its byte in VM_SB, A its bit (B kept)
f_bit           pshs    b
                lsrb
                lsrb
                lsrb
                ldx     #VM_SB
                abx
                ldb     ,s
                andb    #7
                lda     #$80
fb_l            tstb
                beq     fb_x
                lsra
                decb
                bra     fb_l
fb_x            puls    b,pc

;----------------------------------------------------------------------
; The page that stays (position-independent; the desks' layout)
ds_beg          lbra    ds_show
                lbra    ds_hide
                zmb     DK_MAG-6
                fcc     "DSK3"
                fcb     0               ; DK_HND
                fcb     4               ; DK_KIND (Display's Screen, less one)
                fcb     F_NB            ; DK_NB
                zmb     DK_MARK-DK_NB-1
ds_mark         rts                     ; (g_dirty: nothing to convert)
ds_stab         zmb     16              ; where the save-under entries start
; DK_SHOW: every register kept. On already: only the GIME again
ds_show         pshs    cc,d,x,y,u
                tst     ds_beg+DK_ON,pcr
                bne     dsw_on
                jsr     TempHideMouse
                orcc    #CC_I
                ldx     #$FFB0          ; (black until it is on: its code goes
dsw_b           clr     ,x+             ;   where a 256 x 192 screen shows)
                cmpx    #$FFC0
                blo     dsw_b
                lda     ds_beg+DK_B0,pcr
                adda    #F_NB-1
                sta     >DB_TR
                ldx     #DB_SEG+F_COPY
                ldu     #DR_BASE
dsw_c           ldd     ,x++
                std     ,u++
                cmpu    #DR_BASE+dr_len
                blo     dsw_c
                lda     #DB_OWN
                sta     >DB_TR
                inc     ds_beg+DK_ON,pcr
                jsr     DR_ON
                puls    cc,d,x,y,u,pc
dsw_on          jsr     DR_REGS
                puls    cc,d,x,y,u,pc
; DK_HIDE: the drawing back to the Kernal, the GIME to its Color Computer 2
; mode
ds_hide         pshs    cc,d,x,y,u
                tst     ds_beg+DK_ON,pcr
                beq     dsh_x
                jsr     TempHideMouse
                orcc    #CC_I
                clr     ds_beg+DK_ON,pcr
                jsr     DR_OFF
dsh_x           puls    cc,d,x,y,u,pc
ds_end          equ     *
                ifne    ds_mark-ds_beg-DK_MARK
                error   "full3: ds_mark"
                endc
                ifgt    ds_end-ds_beg-256
                error   "full3: more than a page stays"
                endc

dr_code         includebin "draw3.bin"
dr_len          equ     *-dr_code
f_b0            fcb     0
f_h             fcb     0
f_x             fdb     0
f_k             fcb     0
f_s             fcb     0
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
