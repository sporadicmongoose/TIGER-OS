; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; desk3.asm - "GIME Desk" (2026-12-26: split from "GIME Video",
; drivers/video3.asm, so GIME Video is small enough to load beside a
; program and the Display Manager): the Color Computer 3's colour desks.
; Video (drivers/video.asm) loads it to put a desk on or off, or to give
; it its colours again, and lets it go after: the desk's own part is
; resident in pool pages (include/gimedesk.inc). One export, for Video:
;   0 g_desk    A = the kind (1-5) on, 0 off: below
; The screen's blocks are VM's free blocks (VM_SB), as GIME Video takes
; them, so the two never take the same block.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "gimedesk.inc"
                include "v3k.inc"

GIME_INIT0R     equ     $FF90
GIME_VMODE      equ     $FF98           ; bit 7 graphics, bit 3 50 Hz
GIME_VRES       equ     $FF99           ; LPF (6-5), HRES (4-2), CRES (1-0)
GIME_BRDR       equ     $FF9A
GIME_VSC        equ     $FF9C
GIME_VOFF       equ     $FF9D           ; (2) the start: physical address / 8
GIME_HOFF       equ     $FF9F
GIME_PAL        equ     $FFB0
GUI_VOFF        equ     $E000           ; the Color Computer 2 mode's base ($70000;
                                        ;   the SAM gives the rest, $0400)
SCR_BASE        equ     $0400           ; the GUI screen's memory
SCR_SIZE        equ     6144

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     g_exports
                fdb     0
mod_name        fcs     "GIME Desk"
g_exports       fdb     g_desk

; mode 4's: black, blue, orange, white (the artifact pairs 00 01 10 11)
v_palart        fcb     $00,$0B,$26,$3F,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B
                include "video3cmp.inc"
; artifact pairs: a nibble (two pairs) -> a byte (two dots of each pair's
; colour, 2 bits a dot)
v_tart          fcb     $00,$05,$0A,$0F,$50,$55,$5A,$5F
                fcb     $A0,$A5,$AA,$AF,$F0,$F5,$FA,$FF

; v_take: v_need blocks next to each other, free: A = the first, now taken
; (VM_SB); carry set if there are none. Slot s is block moohB0 + s; looked
; at from the top down (the VM Manager takes the lowest first).
v_take          ldb     moohN
                subb    v_need,pcr
                bcs     vt_no
vt_l            stb     v_s,pcr
                lda     v_need,pcr
                sta     v_k,pcr
vt_t            lbsr    v_bit
                bita    ,x
                bne     vt_n
                incb
                dec     v_k,pcr
                bne     vt_t
                ldb     v_s,pcr         ; all free: taken
                lda     v_need,pcr
                sta     v_k,pcr
vt_m            lbsr    v_bit
                ora     ,x
                sta     ,x
                incb
                dec     v_k,pcr
                bne     vt_m
                lda     v_s,pcr
                adda    moohB0
                andcc   #$FE
                rts
vt_n            ldb     v_s,pcr
                decb
                bpl     vt_l            ; (moohN is 56 at most)
vt_no           orcc    #$01
                rts
; v_bit: B = a slot -> X its byte in VM_SB, A its bit (B kept)
v_bit           pshs    b
                lsrb
                lsrb
                lsrb
                ldx     #VM_SB
                abx
                ldb     ,s
                andb    #7
                lda     #$80
vb_l            tstb
                beq     vb_x
                lsra
                decb
                bra     vb_l
vb_x            puls    b,pc


;----------------------------------------------------------------------
; The four-colour desk (2026-12-22; 2026-12-26: GIME Desk, export 0): the GUI's 1-bit screen
; ($0400) shown on a Color Computer 3 in the GIME's 256 x 192 x 4, each
; pair of dots in the colour a Color Computer 2's composite picture gives
; it (00 black, 01 blue, 10 orange, 11 white; the phase, vidCfg+1, swaps
; blue and orange): artifact colour on an RGB monitor too. Display's
; "Screen: Colour" (vidCfg 2).
;
; The Kernal keeps drawing into the 1-bit screen; every row it writes is
; named to the g_dirty hook (kernal/mouse.asm), which marks it. Each 60th
; the IRQ (chained in front of the Kernal's) turns up to DK_N marked rows
; into the GIME screen (two blocks of VM's, taken while the desk is on),
; through the paging window as win3; not while a disk waits for a sector
; (dk_live) or a full-screen mode is on (vidFull). A row takes about 1000
; cycles, so a whole screen shows in a fifth of a second.
;
; This part is resident: dk_beg to dk_end is copied into DK_PG pool pages
; (include/gimedesk.inc: its layout), with its 512-byte table after it,
; and stays there while the desk is on: GIME Desk itself is let go.
;
; g_desk: A = 1: the desk on (on already: its colours again, for the
; monitor or the phase). A = 0: off, everything given back. Carry set, X
; = INSUFF_SPACE: no room for it.
; v_cpu (2026-12-22): v_63 = 1 on a 6309 (COMD there, COMA on a 6809):
; rows then copied (vio_p, vio_g) and the desks filled by TFM
v_cpu           pshs    d
                clr     v_63,pcr
                clrb
                fcb     $10,$43
                tstb
                beq     vcp_x
                inc     v_63,pcr
vcp_x           puls    d,pc

g_desk          pshs    d,x,y,u
                bsr     v_cpu
                lbsr    dk_find         ; X = the resident part, if it is on
                lda     ,s              ; (A: the kind, 1-3; 0 off)
                lbeq    gdk_off
                bcs     gdk_new
                cmpa    DK_KIND,x       ; on, the same kind: its colours again
                lbeq    gdk_pal
                lbsr    gdk_doff        ; another kind: off first
gdk_new         lda     ,s
                cmpa    #5
                lbhi    gdk_nr
                sta     v_dkk,pcr
                ldb     #2              ; its blocks: 2, or 5 (36000 bytes),
                cmpa    #1              ;   or 9 (kinds 4, 5: the 5 and the
                beq     gdk_nn          ;   1-bit screen's 4 after them)
                ldb     #5
                cmpa    #4
                blo     gdk_nn
                ldb     #9
gdk_nn          stb     v_need,pcr
                lbsr    v_take
                lbcs    gdk_nr
                sta     v_dkb,pcr
                ldb     #DK_PG          ; the pages: at the pool's top (below
                lda     v_dkk,pcr       ;   the drivers), so the pool stays in
                cmpa    #1              ;   one piece for the programs (kinds
                beq     gdk_np          ;   1 and 4: a 512-byte table)
                cmpa    #4
                beq     gdk_np
                ldb     #DK_PGW
gdk_np          jsr     mm_newtop
                lbcs    gdk_nb          ;   one piece for the programs
                sta     v_dkh,pcr
                jsr     mm_lock
                stx     v_dkx,pcr
                tfr     x,u             ; the code
                leay    dk_beg,pcr
                ldx     #dk_end-dk_beg
gdk_c           lda     ,y+
                sta     ,u+
                leax    -1,x
                bne     gdk_c
                ldx     v_dkx,pcr       ; the table: a byte of the 1-bit screen
                leax    dk_tab-dk_beg,x ;   -> its 8 dots as 4 pairs, each pair
                lda     v_dkk,pcr       ;   two dots of its colour
                cmpa    #4
                lbeq    gdk_4
                cmpa    #1
                lbne    gdk_w
                leay    v_tart,pcr
                clrb
gdk_t           pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                lda     b,y
                ldb     ,s
                andb    #15
                ldb     b,y
                std     ,x++
                puls    b
                incb
                bne     gdk_t
gdk_tx          ldx     v_dkx,pcr
                lda     v_dkk,pcr
                sta     DK_KIND,x
                ldb     #$11            ; VRES: 192 lines, 64 bytes, 4 colours
                cmpa    #1
                beq     gdk_v
                ldb     #$7D            ;   225 lines, 160 bytes, 4 colours
                cmpa    #2
                beq     gdk_v
                cmpa    #4
                beq     gdk_v
                ldb     #$7E            ;   225 lines, 160 bytes, 16 colours
gdk_v           stb     DK_VR,x
                ldb     v_need,pcr
                stb     DK_NB,x
                lda     v_dkb,pcr
                sta     DK_B0,x
                clr     DK_S0,x
                ldd     #191*256+24     ; 192 rows (the 1-bit screen at $0400)
                std     DK_LR,x
                ldb     #32
                lda     v_dkk,pcr
                cmpa    #4
                blo     gdk_sb
                ldd     #224*256+29     ; kinds 4, 5: 225 rows, the 1-bit
                std     DK_LR,x         ;   screen in the 4 blocks after the
                lda     #5              ;   GIME screen's 5
                sta     DK_NB,x
                adda    DK_B0,x
                sta     DK_S0,x
                ldb     #80
                lda     v_dkk,pcr
                cmpa    #4
                beq     gdk_sb
                ldb     #40
gdk_sb          stb     DK_SB,x
                lda     v_dkh,pcr
                sta     DK_HND,x
                lbsr    dk_pal
                lda     DK_B0,x         ; (the fill: the GIME screen's blocks)
                sta     dk_blk-dk_beg,x
                lda     DK_NB,x
                sta     dk_k-dk_beg,x
                lda     DK_KIND,x       ; kinds 2 and 3: the whole screen the
                cmpa    #1              ;   border's colour first (index 2)
                beq     gdk_in
                ldb     #$AA
                cmpa    #2
                beq     gdk_f
                ldb     #$22
                cmpa    #3
                beq     gdk_f
                lda     DK_S0,x         ; kinds 4, 5: the 1-bit screen white
                sta     dk_blk-dk_beg,x ;   (its rows turned when shown)
                lda     #4
                sta     dk_k-dk_beg,x
                ldb     #$FF
gdk_f           tfr     b,a
                tst     v_63,pcr        ; (a 6309: the fill by TFM)
                beq     gdk_f6
                inc     dk_63-dk_beg,x
gdk_f6          jsr     dk_fill-dk_beg,x
gdk_in          pshs    cc              ; in: the IRQ's handler and g_dirty
                orcc    #CC_I|CC_F
                ldd     SV_IRQ+1
                std     DK_OIRQ,x
                leay    dk_irq-dk_beg,x
                sty     SV_IRQ+1
                leay    DK_MARK,x
                sty     g_dirty+1
                lda     #$7E            ; (the JMP last: its address is there)
                sta     g_dirty
                puls    cc
                jsr     DK_SHOW,x
                bra     gdk_ok
gdk_pal         lbsr    dk_pal          ; on: the colours again
                tst     vidFull         ;   (shown now unless a full-screen
                bne     gdk_ok          ;   mode is: VidGUI shows them then)
                jsr     DK_SHOW,x
gdk_ok          puls    d,x,y,u
                andcc   #$FE
                rts
gdk_off         bcs     gdk_ok          ; (off already)
                lbsr    gdk_doff
                bra     gdk_ok
; the table for kinds 2 and 3: a nibble of the 1-bit screen (4 dots) -> 2
; bytes, each dot 4 bits: 0 -> 0 (index 0), 1 -> v_dkv (index 1: 2 dots of
; it at 2 bits, or one at 4)
gdk_w           ldb     #5
                cmpa    #2
                beq     gdk_w1
                ldb     #1
gdk_w1          stb     v_dkv,pcr
                clr     v_dkn,pcr
gdk_wl          ldd     #0
                std     v_dkw,pcr
                lda     v_dkn,pcr
                lsla
                lsla
                lsla
                lsla
                sta     v_dkm,pcr
                lda     #4
                sta     v_k2,pcr
gdk_wb          ldd     v_dkw,pcr
                aslb
                rola
                aslb
                rola
                aslb
                rola
                aslb
                rola
                lsl     v_dkm,pcr
                bcc     gdk_w0
                orb     v_dkv,pcr
gdk_w0          std     v_dkw,pcr
                dec     v_k2,pcr
                bne     gdk_wb
                std     ,x++
                inc     v_dkn,pcr
                lda     v_dkn,pcr
                cmpa    #16
                blo     gdk_wl
                lbra    gdk_tx
; the table for kind 4: a byte of the 1-bit screen (8 dots) -> 2 bytes,
; each dot 2 bits: 0 -> 0, 1 -> 1 (index 1, white)
gdk_4           clrb
gdk_4l          pshs    b               ; (and a copy to shift)
                pshs    b
                clra
                sta     v_dkw,pcr
                sta     v_dkw+1,pcr
                lda     #8
                sta     v_k2,pcr
gdk_4b          lsl     v_dkw+1,pcr     ; (two bits left)
                rol     v_dkw,pcr
                lsl     v_dkw+1,pcr
                rol     v_dkw,pcr
                lsl     ,s
                bcc     gdk_40
                inc     v_dkw+1,pcr
gdk_40          dec     v_k2,pcr
                bne     gdk_4b
                ldd     v_dkw,pcr
                std     ,x++
                leas    1,s
                puls    b
                incb
                bne     gdk_4l
                lbra    gdk_tx
; gdk_doff: X = the resident part: the desk off, everything given back
gdk_doff        pshs    cc
                orcc    #CC_I|CC_F
                lda     #$39            ; g_dirty an RTS again
                sta     g_dirty
                ldd     SV_IRQ+1        ; the IRQ's handler back, if it is
                leay    dk_irq-dk_beg,x ;   still ours
                pshs    y
                cmpd    ,s++
                bne     gdk_k
                ldd     DK_OIRQ,x
                std     SV_IRQ+1
                clr     DK_MAG,x
                puls    cc
                jsr     DK_HIDE,x
                lbsr    dk_give
                lda     DK_HND,x
                jmp     mm_dispose
gdk_k           clr     DK_MAG,x        ; (another chained after it: its pages
                puls    cc              ;   stay, the IRQ part passing on)
                jsr     DK_HIDE,x
                lbra    dk_give
gdk_nb          lda     v_dkb,pcr       ; (no pages: the blocks back)
                lbsr    dk_give1
gdk_nr          ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
; dk_give: X = the resident part: its blocks free again (dk_give1: A = the
; first block, v_need of them)
dk_give         lda     DK_B0,x
                ldb     DK_NB,x
                tst     DK_S0,x         ; (kinds 4, 5: the 1-bit screen's 4)
                beq     dk_gv
                addb    #4
                bra     dk_gv
dk_give1        ldb     v_need,pcr
dk_gv           pshs    d,x
dkg_l           lda     ,s
                suba    moohB0
                tfr     a,b
                lbsr    v_bit
                coma
                anda    ,x
                sta     ,x
                inc     ,s
                dec     1,s
                bne     dkg_l
                puls    d,x,pc
; dk_find: X = the desk's resident part (carry clear), from g_dirty's JMP
dk_find         lda     g_dirty
                cmpa    #$7E
                bne     dkf_n
                ldx     g_dirty+1
                leax    -DK_MARK,x
                ldd     DK_MAG,x
                cmpd    #$4453          ; "DS"
                bne     dkf_n
                ldd     DK_MAG+2,x
                cmpd    #$4B33          ; "K3"
                bne     dkf_n
                andcc   #$FE
                rts
dkf_n           orcc    #$01
                rts
; dk_pal: X = the resident part: its colours for the monitor and the phase
dk_pal          pshs    d,x,y,u
                leau    DK_PAL,x
                lda     DK_KIND,x       ; kinds 2 and 3: ink, paper, border
                cmpa    #1
                beq     dkp_a
                ldd     #$003F          ;   (black, white, dark grey; index 3
                std     ,u              ;   not used)
                ldd     #$0700
                std     2,u
                bra     dkp_m
dkp_a           leay    v_palart,pcr    ; black, blue, orange, white
                ldd     ,y
                std     ,u
                ldd     2,y
                std     2,u
                tst     vidCfg+1        ; the phase swapped: orange, blue
                beq     dkp_m
                lda     2,u
                ldb     1,u
                std     1,u
dkp_m           tst     vidCfg+6        ; composite: its codes
                beq     dkp_x
                leay    v_cmp,pcr
                ldb     #4
dkp_c           lda     ,u
                lda     a,y
                sta     ,u+
                decb
                bne     dkp_c
dkp_x           puls    d,x,y,u,pc

;----------------------------------------------------------------------
; The resident part (copied; position-independent; include/gimedesk.inc
; gives the offsets the code below must keep)
DK_N            equ     16              ; rows turned each 60th, at most
dk_beg          lbra    dk_show
                lbra    dk_hide
                fdb     0               ; DK_OIRQ
                fcb     0               ; DK_B0
                fcb     0               ; DK_ON
                zmb     4               ; DK_PAL
                fcb     0               ; DK_ANY
                fcb     0               ; DK_LAST
                zmb     32              ; DK_MAP
                fcc     "DSK3"          ; DK_MAG
                fcb     0               ; DK_HND
                fcb     0               ; DK_KIND
                fcb     0               ; DK_NB
                fcb     0               ; DK_VR
                fcb     191             ; DK_LR
                fcb     24              ; DK_MB
                fcb     0               ; DK_S0
                fcb     32              ; DK_SB
; g_dirty's routine: A = the first row, B = the last: marked (every
; register and CC kept)
dk_mark         pshs    cc,d,x,y,u
                orcc    #CC_I|CC_F
                cmpa    dk_beg+DK_LR,pcr ; (rows past its last: none)
                bhi     dkm_x
                cmpb    dk_beg+DK_LR,pcr
                bls     dkm_b
                ldb     dk_beg+DK_LR,pcr
dkm_b           stb     dk_beg+DK_LAST,pcr
                leau    dk_beg+DK_MAP,pcr
                leay    dk_bits,pcr
dkm_l           tfr     a,b
                lsrb
                lsrb
                lsrb
                leax    b,u
                tfr     a,b
                andb    #7
                ldb     b,y
                orb     ,x
                stb     ,x
                cmpa    dk_beg+DK_LAST,pcr
                bhs     dkm_d
                inca
                bra     dkm_l
dkm_d           lda     #1
                sta     dk_beg+DK_ANY,pcr
dkm_x           puls    cc,d,x,y,u,pc
dk_bits         fcb     $80,$40,$20,$10,$08,$04,$02,$01

; the IRQ: marked rows turned (and one row of the sweep), then the
; Kernal's (or whoever's) handler
dk_irq          tst     dk_beg+DK_ON,pcr
                beq     dki_x
                tst     >dk_live        ; (a disk waiting for a sector: not
                bne     dki_x           ;   now)
                tst     >vidFull        ; (a full-screen mode: not shown)
                bne     dki_x
                bsr     dk_conv
dki_x           jmp     [dk_beg+DK_OIRQ,pcr]

; dk_conv: up to DK_N marked rows turned (the window as win3, put back)
dk_conv         lda     >win3
                pshs    a
                lda     #1              ; (marked rows: always turned, the
                sta     dk_frc,pcr      ;   hash kept for the sweep)
                clr     dk_beg+DK_ANY,pcr
                lda     #DK_N
                sta     dk_n,pcr
                leau    dk_beg+DK_MAP,pcr
                clrb
dkc_b           lda     b,u             ; a byte of the map: rows marked?
                bne     dkc_r
dkc_nb          incb
                cmpb    dk_beg+DK_MB,pcr
                blo     dkc_b
                bra     dkc_x
dkc_r           pshs    b
                lda     #$80
                sta     dk_bit,pcr
                lslb
                lslb
                lslb
                stb     dk_rw,pcr
dkc_i           ldb     ,s
                lda     b,u
                bita    dk_bit,pcr
                beq     dkc_nx
                eora    dk_bit,pcr      ; (unmarked first: a mark while it is
                sta     b,u             ;   turned is kept)
                lda     dk_rw,pcr
                bsr     dk_row
                dec     dk_n,pcr
                beq     dkc_f
dkc_nx          inc     dk_rw,pcr
                lsr     dk_bit,pcr
                bne     dkc_i
                puls    b
                bra     dkc_nb
dkc_f           puls    b
                lda     #1              ; (more, perhaps: next time)
                sta     dk_beg+DK_ANY,pcr
dkc_x           clr     dk_frc,pcr      ; (the sweep: by the hash; every 16th
                lda     dk_rnd,pcr      ;   round whatever the hash)
                anda    #15
                bne     dkc_y
                inc     dk_frc,pcr
dkc_y           lda     dk_sw,pcr       ; and one row more each time, round
                bsr     dk_row          ;   the screen (3 s): what a program
                lda     dk_sw,pcr       ;   wrote itself, without DvDirty,
                inca                    ;   shown too (if its hash changed)
                cmpa    dk_beg+DK_LR,pcr
                bls     dkc_s
                inc     dk_rnd,pcr
                clra
dkc_s           sta     dk_sw,pcr
                puls    a
                sta     >win3
                sta     >WIN_TR
                rts

; dk_row: A = a row: its 32 bytes -> 64 on the GIME screen
dk_row          pshs    a,u
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #4
                bhs     dkr_v
                ldb     #SCR_BPR
                mul
                addd    #SCR_BASE
                tfr     d,x
                bra     dkr_h
dkr_v           tfr     a,b             ; (kinds 4, 5: the row's block of the
                lsrb                    ;   1-bit screen in the window, the
                lsrb                    ;   row copied out to dk_buf: the
                lsrb                    ;   window then goes to the hashes and
                lsrb                    ;   the GIME screen)
                lsrb
                lsrb
                addb    dk_beg+DK_S0,pcr
                stb     >win3
                stb     >WIN_TR
                anda    #63
                ldb     #128
                mul
                addd    #WIN_ADDR
                tfr     d,x
                leau    dk_buf,pcr
                ldb     dk_beg+DK_SB,pcr
dkr_c           lda     ,x+
                sta     ,u+
                decb
                bne     dkr_c
                leax    dk_buf,pcr
dkr_h           lbsr    dk_same         ; (2026-12-22) the same as when last
                lbcc    dkr_s           ;   turned: nothing to do
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #1
                bne     dk_rw2
                lda     ,s
                ldb     dk_beg+DK_B0,pcr
                tsta
                bpl     dkr_0           ; (rows 128-191: the second block)
                incb
dkr_0           stb     >win3
                stb     >WIN_TR
                anda    #$7F
                ldb     #64
                mul
                addd    #WIN_ADDR
                tfr     d,y
                leau    dk_tab,pcr
                lda     #8
                sta     dk_k,pcr
dkr_l           ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                dec     dk_k,pcr
                bne     dkr_l
                puls    a,u,pc
dkr_s           puls    a,u,pc
; kinds 2 and 3: the row at (row + 16) x 160 + 16 (the 1-bit screen in the
; middle of 160-byte rows, 225 lines); 4 bytes a source byte, never across
; a block's end (the offset is a multiple of 16), the next block mapped
; when one is full
dk_rw2          lda     ,s
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #4
                bhs     dkw_f
                adda    #16
                ldb     #160
                mul
                addd    #16
                bra     dkw_o
dkw_f           ldb     #160            ; (kinds 4, 5: row x 160, no border)
                mul
dkw_o           pshs    d
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    dk_beg+DK_B0,pcr
                sta     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                puls    d
                anda    #$1F
                addd    #WIN_ADDR
                tfr     d,y
                leau    dk_tab,pcr
                lda     dk_beg+DK_KIND,pcr
                cmpa    #4
                beq     dkw_4
                lda     dk_beg+DK_SB,pcr ; (32, or 40 for kind 5)
                sta     dk_k,pcr
dkw_l           ldb     ,x+
                pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                lslb
                ldd     b,u
                std     ,y++
                puls    b
                andb    #15
                lslb
                ldd     b,u
                std     ,y++
                cmpy    #WIN_ADDR+$2000
                blo     dkw_n
                inc     dk_blk,pcr
                lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR
dkw_n           dec     dk_k,pcr
                bne     dkw_l
                puls    a,u,pc
; kind 4: a source byte -> 2 bytes (8 dots at 2 bits: 0 -> 0, 1 -> 1) by
; the 512-byte table; 80 bytes a row; a block's end only between pairs
dkw_4           lda     #80
                sta     dk_k,pcr
dk4_l           ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                cmpy    #WIN_ADDR+$2000
                blo     dk4_n
                inc     dk_blk,pcr
                lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR
dk4_n           dec     dk_k,pcr
                bne     dk4_l
                puls    a,u,pc
; dk_same (2026-12-22): X = a row of the 1-bit screen (DK_SB bytes), the
; row in dk_row's frame: carry clear if it is the same as when it was
; last turned, so dk_row skips it; else carry set, the new hash kept. The
; hashes (2 bytes a row at $1000) and valid marks (a byte a row at $1200)
; are in the last GIME screen block, past what the GIME shows. A change
; in one word always gives a new hash: each step, an add and a 16-bit
; turn, is one to one on the 16 bits. dk_frc turns the row whatever its
; hash: rows g_dirty marked (always turned, their hash kept for the
; sweep) and every 16th round of the sweep. So the sweep, a row each
; 60th, costs a hash (about 250 cycles for 32 bytes) instead of a turn
; for a row that hasn't changed. Leaves the window on that block (dk_conv
; puts it back). Keeps X.
dk_same         pshs    x               ; the hash: its row's words, each
                lda     dk_beg+DK_SB,pcr ;  added, then the sum turned a bit
                lsra
                sta     dk_hk,pcr
                ldd     #$5AA5
dks_h           addd    ,x++            ; (2026-12-22: a 16-bit turn, not
                lslb                    ;   through the carry: with 17 bits
                rola                    ;   a change could end in the carry
                adcb    #0              ;   alone and the hash not change)
                dec     dk_hk,pcr
                bne     dks_h
                std     dk_hv,pcr
                lda     dk_beg+DK_B0,pcr ; the last screen block
                adda    dk_beg+DK_NB,pcr
                deca
                sta     >win3
                sta     >WIN_TR
                clra
                ldb     4,s             ; (the row: dk_row's A)
                lslb
                rola
                addd    #WIN_ADDR+$1000
                tfr     d,x
                clra
                ldb     4,s
                addd    #WIN_ADDR+$1200
                tfr     d,y
                tst     dk_frc,pcr
                bne     dks_n
                tst     ,y
                beq     dks_n
                ldd     ,x
                cmpd    dk_hv,pcr
                bne     dks_n
                puls    x               ; (carry clear: the same)
                andcc   #~CC_C
                rts
dks_n           ldd     dk_hv,pcr
                std     ,x
                lda     #1
                sta     ,y
                puls    x
                orcc    #CC_C
                rts
; dk_inv: IRQs held: no row's hash valid (every row turned again)
dk_inv          pshs    d,y
                lda     >win3
                pshs    a
                lda     dk_beg+DK_B0,pcr
                adda    dk_beg+DK_NB,pcr
                deca
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR+$1200
                ldb     #225
dki_l           clr     ,y+
                decb
                bne     dki_l
                puls    a
                sta     >win3
                sta     >WIN_TR
                puls    d,y,pc

; dk_fill (called by g_desk, IRQs on): A = a byte: dk_k blocks from dk_blk
; full of it (through the window, put back)
dk_fill         pshs    cc,d,x
                orcc    #CC_I|CC_F
                lda     >win3
                pshs    a
dkf_b           lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldx     #WIN_ADDR
                lda     2,s
                tfr     a,b
                tst     dk_63,pcr       ; (2026-12-22, a 6309: TFM from the
                beq     dkf_l           ;   first byte to the rest, W kept)
                sta     ,x
                leay    1,x
                fcb     $10,$38         ; PSHSW
                fcb     $10,$86,$1F,$FF ; LDW #$1FFF
                fcb     $11,$3B,$12     ; TFM X,Y+
                fcb     $10,$39         ; PULSW
                bra     dkf_e
dkf_l           std     ,x++
                cmpx    #WIN_ADDR+$2000
                blo     dkf_l
dkf_e
                inc     dk_blk,pcr
                dec     dk_k,pcr
                bne     dkf_b
                puls    a
                sta     >win3
                sta     >WIN_TR
                puls    cc,d,x,pc

; DK_SHOW: the GIME on the desk's screen, its colours, every row marked
dk_show         pshs    cc,d,x
                orcc    #CC_I|CC_F
                lbsr    dk_inv          ; (every row turned again)
                lda     #GIME_INIT0&$7F ; the GIME's own modes
                lbsr    dk_fen
                sta     GIME_INIT0R
                lda     #$80            ; graphics (50 Hz where the ticks are)
                ldb     >tickRate
                cmpb    #55
                bhs     dks_6
                ora     #$08
dks_6           sta     GIME_VMODE
                lda     dk_beg+DK_VR,pcr ; (VRES for its kind)
                sta     GIME_VRES
                clra                    ; the border: black, or (kinds 2 and
                ldb     dk_beg+DK_KIND,pcr ;  3) its colour
                cmpb    #1
                beq     dks_b
                lda     dk_beg+DK_PAL+2,pcr
dks_b           sta     GIME_BRDR
                clr     GIME_VSC
                clr     GIME_HOFF
                lda     dk_beg+DK_B0,pcr ; its first block: address / 8
                lsla
                lsla
                clrb
                std     GIME_VOFF
                ldd     dk_beg+DK_PAL,pcr
                std     GIME_PAL
                ldd     dk_beg+DK_PAL+2,pcr
                std     GIME_PAL+2
                leax    dk_beg+DK_MAP,pcr
                ldb     dk_beg+DK_MB,pcr
                lda     #$FF
dks_m           sta     ,x+
                decb
                bne     dks_m
                lda     #1
                sta     dk_beg+DK_ON,pcr
                sta     dk_beg+DK_ANY,pcr
                puls    cc,d,x,pc
; DK_HIDE: the GIME as the Color Computer 2 mode has it (Video writes the
; GUI's colours after); nothing turned
dk_hide         pshs    cc,d
                orcc    #CC_I|CC_F
                clr     dk_beg+DK_ON,pcr
                lda     #GIME_INIT0
                bsr     dk_fen
                sta     GIME_INIT0R
                clr     GIME_VMODE
                clr     GIME_VRES
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #GUI_VOFF
                std     GIME_VOFF
                puls    cc,d,pc
; dk_fen: A = INIT0's value, its FIRQ enable added while GIME Sound plays
; (as v_fen)
dk_fen          pshs    a,x
                ldx     SV_FIRQ+1
                ldd     -8,x
                cmpd    #$534E          ; "SN"
                bne     dkn_x
                ldd     -6,x
                cmpd    #$4433          ; "D3"
                bne     dkn_x
                tst     -1,x
                beq     dkn_x
                lda     ,s
                ora     #$10
                sta     ,s
dkn_x           puls    a,x,pc
dk_n            fcb     0
dk_bit          fcb     0
dk_rw           fcb     0
dk_k            fcb     0
dk_sw           fcb     0
dk_blk          fcb     0
dk_buf          zmb     80              ; (kinds 4, 5: a row of the 1-bit
                                        ;   screen, out of its block)
dk_63           fcb     0               ; a 6309 (g_desk sets it)
dk_frc          fcb     0               ; turn rows whatever their hash
dk_rnd          fcb     1               ; the sweep's rounds
dk_hk           fcb     0
dk_hv           fdb     0               ; the row's hash
dk_end          equ     *
dk_tab          equ     dk_end          ; (the table: 512 bytes, after it in
                                        ;   the pages, made by g_desk)
                ifne    dk_mark-dk_beg-DK_MARK
                error   "dk_mark: not at DK_MARK"
                endc
                ifne    dk_beg+DK_MAG+12-dk_mark
                error   "DK_MAG"
                endc
                ifgt    dk_end-dk_beg+512-DK_PG*256
                error   "DK_PG: too few pages"
                endc
                ifgt    dk_end-dk_beg+32-DK_PGW*256
                error   "DK_PGW: too few pages"
                endc

;----------------------------------------------------------------------
v_need          fcb     0
v_s             fcb     0
v_k             fcb     0
v_k2            fcb     0
v_dkb           fcb     0               ; (g_desk) its blocks, its pages
v_dkx           fdb     0
v_dkh           fcb     0
v_dkk           fcb     0               ; the kind being put on
v_dkv           fcb     0               ; (the wide table: a white dot)
v_dkn           fcb     0
v_dkm           fcb     0
v_dkw           fdb     0
v_63            fcb     0               ; 1: a 6309 (v_cpu)
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
