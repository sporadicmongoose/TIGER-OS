; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fontx.asm - fonts in extended RAM, and the window libraries (0.600) (0.598, Kernal 0.952;
; 2026-11-12; TODO item B, its first part).
;
; With a MOOH or a CoCo 3, two 8K blocks of extended RAM are the Font
; Library's (fx_init, at start-up, before the disk cache and virtual
; memory count theirs): it keeps the fonts there, not in the pool. A font
; there is read through the paging window (0.680: $2000-$3FFF, hw.inc WIN_):
; the block is mapped in only while a character is drawn or measured,
; interrupts held, and the CoCo's own RAM put back at once. So nothing
; else changes: a program's code and data may lie under the window as
; ever, since nothing runs while the block is in.
;
;   t_fblk (direct page $BF): the current font's block + 1, 0 if the font
;   is in RAM. Beside LoadCharSet's variables, so a dialog or desk
;   accessory that keeps them ($B0-$BF) keeps it too.
;
; The Font Library's calls (aksyms.inc):
;   fx_n, fx_b0  the blocks it has (0: none) and the first one
;   fx_load      A = a block (0..fx_n-1), X = its font's address in the
;                window: that font made current (LoadCharSet)
;   fx_put       A = a block, X = bytes (anywhere), Y = where in the window,
;                U = how many: copied into the block
;----------------------------------------------------------------------
FX_WIN          equ     WIN_ADDR        ; (0.680: $2000, include/hw.inc)
FX_WTR          equ     WIN_TR          ; the window's task register

fx_n            fcb     0
fx_b0           fcb     0
wl_n            fcb     0               ; (0.600) the window libraries' blocks:
wl_b0           fcb     0               ;   how many, the first,
wl_res          fcb     0               ;   the pool's pages under the window
                                        ;   taken for it,
wl_used         fdb     0,0,0,0,0,0,0   ;   each block's bytes used
wl_own          fcb     0               ; the window's own RAM (MOOH or GIME)

; start-up (cf_boot): the blocks. 2 if there are 8 or more, 1 if 3 or more.
fx_init         clr     fx_n
                clr     wl_n
                clr     wl_res
                clr     <t_fblk
                lda     #MOOH_SYS+WIN_SEG ; (0.600) the window's own RAM
                ldb     mmuKind
                beq     fxi_x
                cmpb    #2
                bne     fxi_o
                lda     #GIME_OWN+WIN_SEG
fxi_o           sta     wl_own
                sta     win3
                ldb     #2
                lda     moohN
                cmpa    #9              ; (2026-12-28: was 8. A 128K Color
                bhs     fxi_t           ;   Computer 3's 8: one more for the deskTop)
                decb
                cmpa    #3
                blo     fxi_x
fxi_t           stb     fx_n
                nega                    ; (A = moohN - B)
                pshs    b
                adda    ,s
                nega
                sta     moohN
                sta     fx_b0
                lbsr    sf_inblk        ; (0.683) the system font into block 0
                puls    b
                cmpa    #6              ; (0.600) two more for the window
                blo     fxi_x           ;   libraries, if 6 are left (a 128K
                ldb     #2              ;   Color Computer 3; 2026-12-27: it was
                cmpa    #6              ;   8, and the File Manager had no room);
                ; (0.688) a third, C the VM Manager's; (0.693) four if 10: D the Sound
                blo     fxi_2           ;   Library's (8K exactly)
                incb
                cmpa    #10
                blo     fxi_2
                incb
fxi_2           cmpa    #11             ; (2026-12-27) with room: block E, the I/O
                blo     fxi_3           ;   Library's. Beside File Tools in A it did
                incb                    ;   not fit and took 25 pages of the pool:
                                        ;   Set Up had no room on a Color Computer
                                        ;   3 with a hard drive
                cmpa    #12             ; (2026-12-23) a MOOH with room: block
                blo     fxi_3           ;   F for the Display Manager alone
                pshs    a
                lda     td_desc+MD_N
                cmpa    #WL_B
                puls    a
                bne     fxi_3
                incb
                cmpa    #20             ; (2026-12-29) with much of it (512K): G
                blo     fxi_3           ;   for the Draw Library, which fills one
                incb                    ;   with its pictures; else B (wll_dw)
fxi_3           stb     wl_n
                pshs    b
                suba    ,s+
                sta     moohN
                sta     wl_b0
fxi_x           rts

; the window: the font's block in (interrupts held: CC on the stack, as
; fx_off finds it) / the CoCo's own RAM again
fx_on           lda     <t_fblk
                deca
                adda    fx_b0
fx_map          adda    moohB0
                sta     FX_WTR
                rts
fx_off          pshs    a
                lda     win3            ; (0.600: what it showed: the CoCo's
                sta     FX_WTR          ;   own, or a library's block)
                puls    a,pc

; PutChar: A = a character. Control codes as ever; a glyph from a font in
; extended RAM with its block in (the string it comes from is read first,
; by PutString, outside)
k_PutChar       cmpa    #32
                lblo    t_ctrl
                tst     <t_fblk
                lbeq    t_putc
                pshs    cc
                orcc    #CC_I|CC_F
                pshs    a
                bsr     fx_on
                puls    a
                lbsr    t_putc
fxp_x           bsr     fx_off
                puls    cc,pc           ; (t_putc's carry kept: CC as it
                                        ;   came, interrupts as they were)
; GetCharWidth: A = a character -> A = its width
k_GetCharWidth  tst     <t_fblk
                lbeq    t_gcw
                pshs    cc
                orcc    #CC_I|CC_F
                pshs    a
                bsr     fx_on
                puls    a
                lbsr    t_gcw
                bra     fxp_x

; UseSystemFont, LoadCharSet: a font in RAM
k_UseSystemFont tst     sf_inb          ; (0.683) a MOOH or CoCo 3: the
                beq     usf_r           ;   system font in the fonts' block 0,
                clra                    ;   seen at SF_WIN through the window
                ldx     #SF_WIN
                bra     fx_load
usf_r           clr     <t_fblk
                lbra    t_usf
k_LoadCharSet   clr     <t_fblk
                lbra    t_lcs

; fx_load: A = a block, X = its font in the window
fx_load         pshs    cc
                orcc    #CC_I|CC_F
                inca
                sta     <t_fblk
                bsr     fx_on
                lbsr    t_load
                bra     fxp_x

; textTo (2026-12-29; memmap.inc): text to another place, 0 the screen. PutChar
; comes by here three times a character: tt_set (g_base and t_tmp3 = the place
; and its bytes a row), tt_dir (no writing by whole rows there) and tt_row (a
; row: X = its address; there, it is written at once and pch_out is done).
; No pointer, no protected box, no DvDirty there
tt_set          ldx     textTo
                bne     tts_1
                ldd     #SCREEN
                std     <g_base
                lda     #SCR_BPR
                sta     <t_tmp3
                rts
tts_1           ldd     ,x
                std     <g_base
                lda     2,x
                sta     <t_tmp3
                rts
tt_dir          ldx     textTo
                lbeq    g_dirty
                leas    2,s
                lbra    pf_slow
tt_row          ldx     textTo
                lbeq    g_row
                leas    2,s             ; (pch_out's own caller is next)
                lda     2,x
                mul
                addd    <g_base
                tfr     d,x
                ldb     <t_col
                abx
                ldb     <t_nb
                beq     ttr_x
                pshs    u
                ldu     #t_v
ttr_l           lda     t_mm-t_v,u
                coma
                anda    ,x
                sta     <t_tmp3
                lda     ,u+
                coma
                anda    t_mm-t_v-1,u
                ora     <t_tmp3
                sta     ,x+
                decb
                bne     ttr_l
                puls    u
ttr_x           rts

; PutChar past the right margin: nothing drawn; GEOS jumps through
; StringFaultVec (the window shut first: the program's routine may lie
; under it)
fx_fault        tst     <t_fblk
                beq     fxf_1
                lbsr    fx_off
fxf_1           ldx     StringFaultVec
                beq     fxf_x
                jmp     ,x
fxf_x           orcc    #CC_C
                rts

; fx_put: A = a block, X = from, Y = to (in the window), U = how many. A
; byte at a time: read with the window shut (the bytes may lie under it),
; written with it open, and the CoCo's own byte under it put back (a CoCo
; 2's SAM writes its own RAM too, xcstub.asm)
fx_put          pshs    cc,d,x,y,u
                adda    fx_b0
                sta     fx_pb
                cmpu    #0
                beq     fxu_x
fxu_l           orcc    #CC_I|CC_F
                ldb     ,y              ; the CoCo's own
                lda     ,x+             ; the font's
                pshs    a
                lda     fx_pb
                lbsr    fx_map
                puls    a
                sta     ,y              ; into the block
                lbsr    fx_off
                stb     ,y+             ; and the CoCo's own back
                lda     ,s              ; interrupts as they were, now and
                tfr     a,cc            ;   then
                leau    -1,u            ; (LEAU sets no flags: compared)
                cmpu    #0
                bne     fxu_l
fxu_x           puls    cc,d,x,y,u,pc
fx_pb           fcb     0

;----------------------------------------------------------------------
; The window libraries (0.600; TODO item B; 2026-11-12). With extended RAM, two more 8K blocks
; hold libraries that only answer calls: File Tools, the I/O, Font and
; Sound Libraries in block A, the UI Library in block B (their descriptors'
; MD_N: WL_A, WL_B). One runs from the window $6000-$7FFF: the gate (wl_go)
; maps its block in for the call and puts back what the window showed when
; it returns, so calls nest (a library calling another, or a program it
; called back). win3 is what the window shows between uses; everything
; else that uses the window puts win3 back.
;
; (0.680) The window is the paging window, $2000-$3FFF, never the pool's
; on a MOOH or a CoCo 3 (start.asm mw_init): nothing of a program's lies
; under it, so no pool pages are taken for it and no copy of the system
; font is kept in the blocks (the font at $7D00 is not under it).
; A library in the window keeps its own data there: it must not hand its
; callers pointers into itself (FN_LIST copies), and those in block A may
; pass one another theirs (the Font Library's names to FindFTypes).
;----------------------------------------------------------------------
WL_TOP          equ     $2000           ; a block's libraries: the whole 8K

; the gate's end (kernal/toolstub.asm tkg_r): X = tk_cur's descriptor,
; loaded; the stack: D X Y U, 2, the caller's return
wl_go           ldx     tk_cur
                lda     MD_H,x          ; (a pool handle is under $80, a
                bmi     wlg_w           ;   block WL_H up: the caller's carry
                                        ;   is kept, some calls take it)
                ldx     MD_VEC,x
                stx     tk_cur
                puls    d,x,y,u
                leas    2,s
                jmp     [tk_cur]
wlg_w           anda    #$1F            ; its block
                adda    wl_b0
                adda    moohB0
                sta     wl_blk
                ldx     MD_VEC,x
                stx     tk_cur
                puls    d,x,y,u
                leas    2,s
                sta     wl_a            ; (every register as it came)
                tfr     cc,a
                sta     wl_cc
                lda     win3            ; what the window showed: kept
                pshs    a
                lda     wl_blk          ; the library's block in
                sta     win3
                sta     FX_WTR
                lda     wl_cc
                pshs    a
                lda     wl_a
                puls    cc
                jsr     [tk_cur]
                sta     wl_a            ; (every register as it returned)
                tfr     cc,a
                sta     wl_cc
                puls    a               ; what the window showed, back
                sta     win3
                sta     FX_WTR
                lda     wl_cc
                pshs    a
                lda     wl_a
                puls    cc
                rts

; wl_load (md_load): the module of descriptor mdl_d, its header in la_hdr,
; its data from mdl_r1, into its block if it is a window library and there
; is room. Carry clear: loaded (MD_H = WL_H + its block, MD_VEC set).
; Carry set: A = 0, not (the pool, as ever), or A = 1 and X an error.
wl_load         ldx     mdl_d
                lda     MD_N,x
                lbpl    wll_no          ; (not a window library)
                tst     wl_n
                lbeq    wll_no
                clrb                    ; its block: A 0, B 1, (0.688) C 2
                bita    #$40
                beq     wll_c
                incb
wll_c           bita    #$20            ; (bit 5: C, with bit 6: D)
                beq     wll_b
                addb    #2
wll_b           cmpx    #td_desc        ; (2026-12-23: the Display Manager: F,
                bne     wll_bi          ;   never let go - it is not in wlx_d)
                ldb     #5
wll_bi          cmpx    #dw_desc        ; (2026-12-29: the Draw Library: G, or B
                bne     wll_bd          ;   without it)
                lda     #6
                cmpa    wl_n
                bhs     wll_bk
                tfr     a,b
wll_bd          cmpx    #dc_desc        ; Display Calls reads and writes the Draw
                bne     wll_be          ;   Library's own memory: not in a block
                lda     dw_desc+MD_H    ;   while that one is in another
                inca
                lbmi    wll_no
wll_be          cmpx    #io_desc        ; (the I/O Library: E, or A without it)
                bne     wll_bk
                lda     #4
                cmpa    wl_n
                bhs     wll_bk
                tfr     a,b
wll_bk          cmpb    wl_n            ; (not there: the pool)
                lbhs    wll_no
                stb     wl_g
                lbsr    wl_reserve
                lbcs    wll_no
                ldd     la_hdr+M_SIZE   ; room in it?
                addd    la_hdr+M_MEM
                std     wl_sz
                lda     wl_g
                lsla
                ldx     #wl_used
                ldd     a,x
                std     wl_at
                addd    wl_sz
                cmpd    #WL_TOP
                bls     wll_rm
                lbsr    wll_dw
                lbcs    wll_no
wll_rm          ldx     mdl_d           ; (and out of its block when the Draw
                cmpx    #dw_desc        ;   Library comes: read again, into the
                bne     wll_rn          ;   pool)
                lda     dc_desc+MD_H
                bpl     wll_rn
                lda     #$FF
                sta     dc_desc+MD_H
wll_rn          ldd     wl_at           ; its address in the window
                addd    #FX_WIN
                std     wl_at
                lda     win3            ; its block in while it is read
                pshs    a
                lda     wl_g
                adda    wl_b0
                adda    moohB0
                sta     win3
                sta     FX_WTR
                ldd     wl_at
                std     <r7
                ldd     mdl_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                bcs     wll_er
                ldx     wl_at
                lbsr    md_valid        ; Y = its export table
                bcs     wll_er
                ldu     mdl_d
                ldb     MD_N,u
                andb    #$1F
                stb     wl_c
                leau    MD_VEC,u
wll_v           ldd     ,y++
                addd    wl_at
                std     ,u++
                dec     wl_c
                bne     wll_v
                puls    a               ; the window as it was
                sta     win3
                sta     FX_WTR
                lda     wl_g            ; the block's room: less
                lsla
                ldx     #wl_used
                leax    a,x
                ldd     ,x
                addd    wl_sz
                std     ,x
                ldx     mdl_d
                lda     wl_g
                adda    #WL_H
                sta     MD_H,x
                andcc   #~CC_C
                rts
wll_er          puls    a
                sta     win3
                sta     FX_WTR
                lda     #1
                orcc    #CC_C
                rts
wll_no          clra
                orcc    #CC_C
                rts

; wll_dw (2026-12-29; UI's find): no room in its block. The Draw Library
; needs block B to itself on a machine without G (a 128K Color Computer 3):
; who is in B leaves it (read again when next called, into the pool then),
; unless B is in the window: one of them is running. Carry set: no
wll_dw          ldx     mdl_d
                cmpx    #dw_desc
                bne     wdw_no
                lda     wl_g
                adda    wl_b0
                adda    moohB0
                cmpa    win3
                beq     wdw_no
                lda     wl_g
                adda    #WL_H
                ldx     #wlx_d
wdw_l           ldu     ,x++
                beq     wdw_e
                cmpa    MD_H,u
                bne     wdw_l
                ldb     #$FF
                stb     MD_H,u
                bra     wdw_l
wdw_e           ldd     #0
                std     wl_used+2       ; (B)
                std     wl_at
                andcc   #~CC_C
                rts
wdw_no          orcc    #CC_C
                rts

; wl_reserve (0.680): the window is always the libraries' (no pool pages
; under it): marked in use
wl_reserve      lda     #1
                sta     wl_res
                andcc   #~CC_C
                rts

; wl_release (EnterDeskTop, the libraries let go): the pages back, the
; blocks empty, the window the CoCo's own
wl_release      tst     wl_res
                beq     wlx_w
                clr     wl_res
                ldx     #wl_used        ; (A to E; F is kept)
                ldb     #10
wlx_c           clr     ,x+
                decb
                bne     wlx_c
                stb     wl_used+12      ; (and G; B is 0)
                stb     wl_used+13
                ldx     #wlx_d          ; the window libraries: not loaded
wlx_l           ldu     ,x++
                beq     wlx_w
                lda     MD_H,u
                cmpa    #WL_H
                blo     wlx_l
                cmpa    #$FF
                beq     wlx_l
                lda     #$FF
                sta     MD_H,u
                bra     wlx_l
wlx_w           tst     mmuKind
                beq     wlx_x
                lda     wl_own
                sta     win3
                sta     FX_WTR
wlx_x           rts

wlx_d           fdb     ft_desc,ui_desc,io_desc,fn_desc,sn_desc,vm_desc,dc_desc,ma_desc,dw_desc,fh_desc,tt_desc,cb_desc,0
wl_blk          fcb     0
wl_a            fcb     0
wl_cc           fcb     0
wl_g            fcb     0
wl_c            fcb     0
wl_sz           fdb     0
wl_at           fdb     0
