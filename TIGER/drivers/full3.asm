; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; full3.asm - "GIME Screen" (2026-12-28): the GUI on the Color Computer 3's
; own screen, 320 x 225 x 16, every dot of it, drawn there and nowhere else.
; Video (drivers/video.asm) loads it to put the screen on or off and lets it
; go after, as it does GIME Desk (the 1-bit screen shown another way), and
; finds it in the same way (include/gimedesk.inc).
;
; Made to the driver standard (docs/driver-standard.md): the card, and the low
; part's calls, FIND to SCREEN. What stays: one pool page (ds_beg), and the part that draws
; (drivers/draw3.asm) at $0400, where the 1-bit screen was. A full-screen
; mode may use that memory, so the page brings it back from a copy past the
; end of the picture in the screen's fifth block.
;
; Built twice (2026-12-30): with PAIR (drivers/full4.asm) it is "GIME Screen
; 640", 640 x 225 x 4, two of its dots to one place of 320: the same calls.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "driver.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "gimedesk.inc"
                include "theme.inc"
                include "draw3.inc"
                include "d3k.inc"

DB_SEG          equ     $C000
DB_TR           equ     MOOH_TR0+6
DB_OWN          equ     GIME_OWN+6
F_NB            equ     5               ; its blocks
F_COPY          equ     $0D00           ; the copy's place in the fifth (the
                                        ;   picture ends at $0CA0)
                ifdef   PAIR
F_PALN          equ     4               ; palette entries
                else
F_PALN          equ     16
                endc
F_ROWS          equ     DK_NB+1         ; in the page that stays: its rows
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
; the card (include/driver.inc): its full part is "Display.GIME", as Video's
f_card          DRIVER_CARD MC_DISPLAY,5,DRM_CC3,0,DRB_BUILTIN
                fcn     "Display.GIME"

                ifdef   PAIR
mod_name        fcs     "GIME Screen 640"
                else
mod_name        fcs     "GIME Screen"
                endc
; the low part's calls (docs/driver-standard.md, 5; DRL_)
f_exports       fdb     f_there,f_start,f_stop,f_hide,f_show,f_show
                fdb     f_put,f_get,f_copy,f_info,f_fill,f_text
                fdb     f_none,f_theme
f_nexp          equ     (*-f_exports)/2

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
; HIDE, SHOW (a full-screen mode comes and goes), COLOURS (SHOW: on already, it
; sets the GIME again). Not on: nothing to do. Every register kept
f_hide          pshs    x
                lbsr    f_find
                bcs     fhs_x
                jsr     DK_HIDE,x
                bra     fhs_x
f_show          pshs    x
                lbsr    f_find
                bcs     fhs_x
                jsr     DK_SHOW,x
fhs_x           andcc   #$FE
                puls    x,pc
; PUT, GET, COPY, FILL, TEXT: the drawing part's own (include/draw3.inc), if it is on
f_put           bsr     f_row
                jmp     D3_PUT
f_get           bsr     f_row
                jmp     D3_GET
f_copy          bsr     f_row
                jmp     D3_COPY
f_fill          bsr     f_row
                jmp     D3_FILL
f_text          bsr     f_row
                jmp     D3_TEXT
f_row           pshs    d,x
                lbsr    f_find
                puls    d,x
                bcc     frw_x
                leas    2,s             ; (not on: an error to the caller)
                ldx     #INV_PARAM
frw_x           rts
; SCREEN: X = what it shows, as it is now (DSC_*, include/driver.inc)
f_info          pshs    d,y
                lbsr    f_find
                clra
                bcs     fin_1
                lda     DK_B0,x
fin_1           sta     f_ib0,pcr
                ldb     #225            ; its rows: 200 if it is on with them
                tsta
                beq     fin_2
                ldb     F_ROWS,x
fin_2           clra
                std     f_irec+2,pcr
                leax    f_irec,pcr
                andcc   #$FE
                puls    d,y,pc
                ifdef   PAIR
f_irec          fdb     320,225,4,160   ; (two dots of 640 to one here)
                fcb     4,F_NB
F_GREY          equ     $F0F0
                else
f_irec          fdb     320,225,16,160
                fcb     4,F_NB
F_GREY          equ     $F0F0
                endc
f_ib0           fcb     0               ; the first (0: not on)
                fcb     0               ; it can't flip
; FILL256: only a screen of 256 colours has it
f_none          ldx     #INV_PARAM
                orcc    #$01
                rts
;----------------------------------------------------------------------
; THEME (2026-12-30; docs/driver-standard.md, 5): X = the theme's extras, or 0:
; the palette, and with four inks the dots of the 16 colours, are its own from
; now on, or the driver's again; what is drawn already keeps its dots. Text is
; black on white again. Every register kept
;----------------------------------------------------------------------
f_theme         pshs    cc,d,x,y,u
                stx     f_th,pcr
                lbsr    f_find
                lbcs    fte_no
                stx     f_x,pcr
                ifdef   PAIR
                leay    f_pal4,pcr
                ldd     #XT_PAL4
                lbsr    f_part
                ldu     f_x,pcr
                leau    ds_pal-ds_beg,u
                ldb     #2              ; (RGB's, then composite's)
fte_p           pshs    b
                ldd     ,y++
                std     ,u++
                ldd     ,y++
                exg     a,b             ; (orange before white)
                std     ,u++
                puls    b
                decb
                bne     fte_p
                else
                leay    ds_pal,pcr
                ldd     #XT_PAL16
                bsr     f_part
                ldu     f_x,pcr
                leau    ds_pal-ds_beg,u
                ldb     #32
fte_p           lda     ,y+
                sta     ,u+
                decb
                bne     fte_p
                endc
                ifdef   PAIR
                leay    dr_code+D3_SRC4-D3_BASE,pcr
                leau    f_mix,pcr
                ldb     #48
fte_m           lda     ,y+
                sta     ,u+
                decb
                bne     fte_m
                ldy     #0
                ldd     #XT_MIX4
                lbsr    f_part
                cmpy    #0
                beq     fte_w
                leau    f_mix,pcr
                lda     #16
                sta     f_k,pcr
fte_c           lda     ,y              ; one ink in all four dots: text's too
                anda    #3
                ldb     #$55
                mul
                cmpb    ,y
                bne     fte_c1
                stb     ,u
fte_c1          lda     ,y              ; an even row: top left, top right
                lsra
                lsra
                tfr     a,b
                andb    #3
                lsra
                lsra
                anda    #$0C
                lbsr    f_four
                stb     16,u
                lda     ,y              ; an odd one: bottom left, bottom right
                tfr     a,b
                lsrb
                lsrb
                lsrb
                lsrb
                andb    #3
                anda    #3
                lsla
                lsla
                bsr     f_four
                stb     32,u
                leay    1,y
                leau    1,u
                dec     f_k,pcr
                bne     fte_c
fte_w           orcc    #CC_I           ; into the copy in the fifth block
                ldx     f_x,pcr
                lda     DK_B0,x
                adda    #F_NB-1
                sta     >DB_TR
                leay    f_mix,pcr
                ldu     #DB_SEG+F_COPY+D3_SRC4-D3_BASE
                ldb     #48
fte_w1          lda     ,y+
                sta     ,u+
                decb
                bne     fte_w1
                lda     #DB_OWN
                sta     >DB_TR
                tst     DK_ON,x
                beq     fte_x           ; (away: DK_SHOW brings it from there)
                ifdef   PAIR
                jsr     DK_SHOW,x       ; (its tail again, from there)
                jsr     D3_TABS
                else
                leay    f_mix,pcr       ; and where it is used
                ldu     #D3_INKS
fte_w2          ldb     #16
fte_w3          lda     ,y+
                sta     ,u+
                decb
                bne     fte_w3
                leau    16,u
                cmpu    #D3_INKS+3*32
                blo     fte_w2
                endc
                else
                ldx     f_x,pcr
                tst     DK_ON,x
                beq     fte_x
                endc
                ldd     #15             ; (its colours are made again with them)
                jsr     D3_TEXT
                ldx     f_x,pcr
                jsr     DK_SHOW,x
fte_x           puls    cc,d,x,y,u
                andcc   #$FE
                rts
fte_no          puls    cc,d,x,y,u
                ldx     #INV_PARAM
                orcc    #$01
                rts
; D = where the extras say where something is: Y = it, if they have it
f_part          ldu     f_th,pcr
                beq     fpa_x
                ldd     d,u
                beq     fpa_x
                leay    d,u
fpa_x           rts
                ifdef   PAIR
; A = a dot's ink * 4, B = the next one's: B = those two twice
f_four          pshs    b
                ora     ,s+
                ldb     #$11
                mul
                rts
f_pal4          fcb     $00,$18,$3F,$26,$00,$1D,$30,$15 ; black, cyan, white, orange
f_mix           zmb     48
                endc
f_th            fdb     0
; START, STOP: A lost. START with PAIR: B = the handle of GIME Letters' pages
; (let640.asm), its own from then on. Carry set, X = INSUFF_SPACE: no room, and
; nothing has changed
f_stop          pshs    d,x,y,u
                clr     ,s
                bra     fd_go
f_start         lbsr    f_there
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
                ldy     #dv_tab         ; (2026-12-30) a drive's driver at $1D00
                ldb     #4              ;   (apps/drivers.asm, dr_low), where the
fd_dv           lda     ,y++            ;   drawing part's own variables are: it
                suba    #$1D            ;   can't be put on, or no drive reads
                cmpa    #3              ;   any more
                lblo    fd_nr
                decb
                bne     fd_dv
                ldb     #225            ; rows: 200 for Screens 7 and 8 (X = the
                lda     [2,s]           ;   settings; include/driver.inc)
                cmpa    #7
                blo     fd_rw
                ldb     #200
fd_rw           stb     dr_code+D3_ROWS-D3_BASE,pcr
                stb     ds_beg+F_ROWS,pcr
                lbsr    f_take          ; five blocks next to each other
                lbcs    fd_nr
                sta     f_b0,pcr
                ifdef   PAIR
                lda     1,s             ; the pages GIME Letters took
                else
                ldb     #1              ; the page that stays
                jsr     mm_newtop
                lbcs    fd_nb
                endc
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
                sta     D3_B0-D3_BASE,y
                lda     sv_blk
                adda    moohB0
                sta     D3_BS-D3_BASE,y
                lda     sv_nbk
                ldb     sv_blk
                incb
                bne     fd_s
                clra                    ; (no blocks: nothing is kept)
fd_s            sta     D3_SN-D3_BASE,y
                leau    ds_stab-ds_beg,x
                stu     D3_STAB-D3_BASE,y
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
                lbsr    f_grey
                jsr     DK_SHOW,x
                ifdef   PAIR
; the system font's widths: 80 columns on 320 places, each letter just half as
; wide as wide640.asm draws it. In the fonts' block, in place of the disk's own
; (kernal/start.asm: SF_WIN), until the machine starts again
                tst     sf_inb
                beq     fd_f2
                pshs    cc
                orcc    #CC_I
                lda     fx_b0
                adda    moohB0
                sta     >WIN_TR
                leax    f_font,pcr
                ldu     #WIN_ADDR+$1D00
fd_f1           lda     ,x+
                sta     ,u+
                cmpu    #WIN_ADDR+$1D00+f_fsz
                blo     fd_f1
                lda     win3
                sta     >WIN_TR
                puls    cc
                jsr     UseSystemFont
fd_f2           equ     *
                endc
                lbra    fd_ok
                ifdef   PAIR
f_font          includebin "tiger320s.bin"
f_fsz           equ     *-f_font
                ifgt    f_fsz-$0300
                error   "full3: the font's room"
                endc
                endc
fd_nb           lda     f_b0,pcr
                lbsr    f_giv1
fd_nr           equ     *
                ifdef   PAIR
                lda     1,s             ; (GIME Letters' pages back)
                jsr     mm_dispose
                endc
                ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts

; f_grey (2026-12-28): the picture the desk's grey, before it is first shown
; (coming back from a full-screen mode, it is as it was). X kept
f_grey          pshs    x
                clr     f_gb,pcr
                ldb     F_ROWS,x        ; (A's place: 0)
                clra
                tfr     d,y
                ldx     #DB_SEG
fgr_r           ldu     #F_GREY         ; (rows of 160 bytes, 5 x 32: a block
                tfr     y,d             ;   ends between two of them)
                bitb    #1
                bne     fgr_1
                ldu     #F_GREY/16
fgr_1           lda     #5
fgr_c           ldb     #16
                pshs    cc,d
                orcc    #CC_I
                lda     f_gb,pcr
                adda    f_b0,pcr
                sta     >DB_TR
fgr_w           stu     ,x++
                decb
                bne     fgr_w
                lda     #DB_OWN
                sta     >DB_TR
                cmpx    #DB_SEG+$2000
                blo     fgr_2
                ldx     #DB_SEG
                inc     f_gb,pcr
fgr_2           puls    cc,d
                deca
                bne     fgr_c
                leay    -1,y
                bne     fgr_r
                puls    x,pc
f_gb            fcb     0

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
                ifdef   PAIR
                fcb     5
                else
                fcb     4
                endc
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
                ldu     #D3_BASE
                bsr     ds_copy
                inc     ds_beg+DK_ON,pcr
                jsr     D3_ON
                bra     dsw_p
dsw_on          orcc    #CC_I
                bsr     ds_tail
                jsr     D3_REGS
dsw_p           leax    ds_pal,pcr      ; the colours
                tst     vidCfg+6        ; (a composite monitor: its codes)
                beq     dsw_r
                leax    F_PALN,x
dsw_r           ldy     #$FFB0
dsw_l           lda     ,x+
                sta     ,y+
                cmpy    #$FFB0+F_PALN
                blo     dsw_l
                puls    cc,d,x,y,u,pc
; (2026-12-28: EGA's 16, but orange at 6; n and 15 - n are opposites)
                ifdef   PAIR
ds_pal          fcb     $00,$18,$26,$3F ; (four inks: the GIME takes no more here)
                fcb     $00,$1D,$15,$30
                else
ds_pal          fcb     $00,$08,$10,$18,$20,$28,$26,$38 ; black, blue, green, cyan,
                                        ;   red, magenta, orange, light grey
                fcb     $07,$0F,$17,$1F,$27,$2F,$37,$3F ; dark grey, light blue, light green,
                                        ;   light cyan, light red, light magenta, yellow, white
; the same in a composite monitor's codes (near video3cmp.inc's; green and yellow by eye)
                fcb     $00,$0B,$1F,$1D,$06,$08,$15,$20
                fcb     $10,$1B,$2F,$2C,$16,$28,$33,$30
                endc
; DK_HIDE: the drawing back to the Kernal, the GIME to its Color Computer 2
; mode
ds_hide         pshs    cc,d,x,y,u
                tst     ds_beg+DK_ON,pcr
                beq     dsh_x
                jsr     TempHideMouse
                orcc    #CC_I
                clr     ds_beg+DK_ON,pcr
                bsr     ds_tail
                jsr     D3_OFF
dsh_x           puls    cc,d,x,y,u,pc
; its code from the copy, to U on; ds_tail: only what D3_ON to D3_REGS need
ds_tail         ldu     #D3_TAIL
ds_copy         lda     ds_beg+DK_B0,pcr
                adda    #F_NB-1
                sta     >DB_TR
                leax    DB_SEG+F_COPY-D3_BASE,u
dsc_l           ldd     ,x++
                std     ,u++
                cmpu    #D3_BASE+dr_len
                blo     dsc_l
                lda     #DB_OWN
                sta     >DB_TR
                rts
ds_end          equ     *
                ifne    ds_mark-ds_beg-DK_MARK
                error   "full3: ds_mark"
                endc
                ifdef   PAIR
                ifne    ds_stab-ds_beg-61
                error   "full3: D3_STAB (W6_SHAPE)"
                endc
                ifgt    ds_end-ds_beg-W6_PG
                error   "full3: W6_PG"
                endc
                endc
                ifgt    ds_end-ds_beg-256
                error   "full3: more than a page stays"
                endc

                ifdef   PAIR
dr_code         includebin "draw4.bin"
                else
dr_code         includebin "draw3.bin"
                endc
dr_len          equ     *-dr_code
f_b0            fcb     0
f_h             fcb     0
f_x             fdb     0
f_k             fcb     0
f_s             fcb     0
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
