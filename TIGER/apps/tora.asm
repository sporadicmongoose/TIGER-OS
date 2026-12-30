; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tora.asm - Tora ( first called Neko): oneko's striped "tora" cat (tora: tiger), chasing the
; pointer (2026-11-08). The cat is oneko's own (public domain: art/oneko/README.md; xneko by
; Masayuki Koba, oneko by Tatsuya Kato, after the PC-9801 Neko and Kenji
; Gotoh's Macintosh Neko), 32 x 32, made into apps/toraart.inc by
; art/tora.py. A desk accessory: the cat runs to the pointer in 8
; directions over whatever is on the screen and stops under it; left alone
; it sits, washes, scratches, yawns and sleeps; held at the screen's edge
; it claws at it; move the pointer and it wakes and runs. A click or any
; key sends it away, the screen as it was.
;
; What the cat covers is kept and put back as it moves, by the Sprites
; module (0.541: Tora's own drawing became that library).
;
; (0.559) The frames are not in memory: they are in Tora's own file, a
; sector each after the module (art/tora.py, tools/moddata.py), and are read
; as the cat needs them into NSLOT slots in its data memory (M_MEM, given and
; taken back with Tora). Running uses two frames a direction, so a slot is
; read only when the cat turns or does something else. Tora was 8.9K, the
; accessory that made the deskTop go; it is about 3K now.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "sprites.inc"

TICKS           equ     5               ; fields between steps (12 a second)
STEP            equ     6               ; pixels a step
                                        ; (the cat's corner goes to 32 dots from the screen's
                                        ;   right and lower edge: 2026-12-30, of any size)
FR_STOP         equ     0               ; frames (art/tora.py's ORDER)
FR_JARE         equ     1               ;   washing
FR_KAKI         equ     2               ;   scratching (2)
FR_AKUBI        equ     4               ;   yawning
FR_SLEEP        equ     5               ;   (2)
FR_AWAKE        equ     7
FR_MOVE         equ     8               ; 8 directions x 2, from up clockwise
FR_TOGI         equ     24              ; clawing at the edge: up, right,
                                        ;   down, left (2 each)
ST_RUN          equ     0
ST_IDLE         equ     1
ST_AWAKE        equ     2
NFRAME          equ     32              ; frames in the file (art/tora.py)
NSLOT           equ     2               ; frames held at once (two a direction;
                                        ;   the deskTop, UI Library, Tora and Sprites
                                        ;   then fit the pool with a page to spare)
RBF_FD_SEG      equ     $10             ; an RBF file descriptor's segment list

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     NSLOT*256       ; data memory: the frame slots
mod_name        fcs     "Tora"

; its window (0.540; the deskTop was redrawn after the cat went
; away): Tora keeps and puts back what the cat covers itself, so the window
; it gives TIGER ("TW": bottom and top rows, left and right x) is one byte
; of the desk, and nothing is lost or redrawn when it ends
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        lbsr    fr_find         ; where the frames are in its file
                lbcs    nk_end          ; (not found: nothing shown)
                leax    slot_fr,pcr     ; the slots empty
                lda     #$FF
                ldb     #NSLOT
ds_e            sta     ,x+
                decb
                bne     ds_e
                clr     slot_nx,pcr
                ldd     #112            ; mid-screen, awake
                std     cx,pcr
                lda     #80
                sta     cy,pcr
                lda     #ST_AWAKE
                sta     st,pcr
                clr     cnt,pcr
                clr     t_spr+SP_DRAWN,pcr
                clr     edge,pcr
                lda     #FR_AWAKE
                sta     fr,pcr
                ldd     <k_ticks
                std     last,pcr
                lbsr    show
                leax    nk_main,pcr
                stx     appMain
                leax    nk_quit,pcr
                stx     keyVector
                leax    nk_click,pcr
                stx     otherPressVec
                rts

nk_click        tst     <mouseData      ; a press (not the release)
                bmi     nk_r
nk_quit         lbsr    erase           ; the cat away, the screen as it was
nk_end          jmp     RstrAppl        ; (the slots go with its memory)
nk_r            rts

;----------------------------------------------------------------------
; every main loop pass: TICKS fields on, a step
;----------------------------------------------------------------------
nk_main         ldd     <k_ticks
                subd    last,pcr
                cmpd    #TICKS
                blo     nk_r
                ldd     <k_ticks
                std     last,pcr
                clr     edge,pcr        ; where to: the pointer at the cat's
                ldd     <mouseXPos      ;   feet, centred (as oneko); held at
                subd    #16             ;   the screen's edges (edge: which)
                bpl     nm_x0
                ldd     #0
                lda     #8              ; left
                sta     edge,pcr
                clra
nm_x0           ldx     scrWidth
                leax    -32,x
                pshs    x
                cmpd    ,s
                puls    x
                bls     nm_x1
                tfr     x,d
                pshs    a
                lda     #2              ; right
                sta     edge,pcr
                puls    a
nm_x1           std     tx,pcr
                lda     <mouseYPos
                suba    #31
                bcc     nm_y0
                ldb     #1              ; up
                stb     edge,pcr
                clra
nm_y0           ldb     scrHeight
                subb    #32
                pshs    b
                cmpa    ,s
                puls    b
                bls     nm_y1
                tfr     b,a
nm_y1           sta     ty,pcr
                ldd     tx,pcr          ; dx, dy
                subd    cx,pcr
                std     dx,pcr
                ldb     ty,pcr
                clra
                pshs    d
                ldb     cy,pcr
                clra
                pshs    d
                ldd     2,s
                subd    ,s++
                leas    2,s
                std     dy,pcr
                ldd     dx,pcr          ; ax, ay: how far each way
                lbsr    absd
                std     ax,pcr
                ldd     dy,pcr
                lbsr    absd
                std     ay,pcr
                lda     st,pcr
                cmpa    #ST_RUN
                lbeq    nm_run
                lbsr    away            ; idle or awake: the pointer gone?
                lbeq    nm_idle
                lda     st,pcr
                cmpa    #ST_AWAKE
                beq     nm_aw
                lda     #ST_AWAKE       ; woken: a moment awake, then off
                sta     st,pcr
                clr     cnt,pcr
                lda     #FR_AWAKE
                lbra    nm_fr
nm_aw           inc     cnt,pcr
                lda     cnt,pcr
                cmpa    #3
                blo     nm_rr
                lda     #ST_RUN
                sta     st,pcr
                clr     cnt,pcr
nm_rr           rts

; running: STEP along the line to the target, the frame by its direction
nm_run          ldd     ax,pcr          ; the longer way: D
                cmpd    ay,pcr
                bhs     nm_l
                ldd     ay,pcr
nm_l            std     big,pcr
                cmpd    #STEP           ; there: stop
                bhi     nm_mv
                ldd     tx,pcr
                std     cx,pcr
                lda     ty,pcr
                sta     cy,pcr
                lda     #ST_IDLE
                sta     st,pcr
                clr     cnt,pcr
                lda     #FR_STOP
                lbra    nm_fr
nm_mv           ldd     ax,pcr          ; x += dx * STEP / big
                lbsr    part
                tst     dx,pcr
                bpl     nm_mx
                lbsr    negd
nm_mx           addd    cx,pcr
                std     cx,pcr
                ldd     ay,pcr          ; y += dy * STEP / big
                lbsr    part
                tst     dy,pcr
                bpl     nm_my
                negb
nm_my           addb    cy,pcr
                stb     cy,pcr
                inc     cnt,pcr
                ldd     ay,pcr          ; the direction: 0 up, 1 up-right,
                lslb                    ;   ... 7 up-left (by about 22
                rola                    ;   degrees either side of each)
                pshs    d               ; ay * 2
                ldd     ax,pcr
                lslb
                rola
                lslb
                rola
                addd    ax,pcr          ; ax * 5
                cmpd    ,s++
                bls     nm_vt           ; ax*5 <= ay*2: up or down
                ldd     ax,pcr
                lslb
                rola
                pshs    d               ; ax * 2
                ldd     ay,pcr
                lslb
                rola
                lslb
                rola
                addd    ay,pcr          ; ay * 5
                cmpd    ,s++
                bls     nm_hz           ; ay*5 <= ax*2: right or left
                lda     #1              ; a diagonal: up-right 1, down-right
                tst     dy,pcr          ;   3, down-left 5, up-left 7
                bmi     nm_d1
                lda     #3
nm_d1           tst     dx,pcr
                bpl     nm_dir
                eora    #2              ; (1 <-> 3 mirrored: 7, 5)
                adda    #4
                anda    #7
                bra     nm_dir
nm_vt           clra                    ; up 0, down 4
                tst     dy,pcr
                bmi     nm_dir
                lda     #4
                bra     nm_dir
nm_hz           lda     #2              ; right 2, left 6
                tst     dx,pcr
                bpl     nm_dir
                lda     #6
nm_dir          lsla                    ; FR_MOVE + 2 * direction + 0 or 1
                adda    #FR_MOVE
                ldb     cnt,pcr
                andb    #1
                pshs    b
                adda    ,s+
                lbra    nm_fr

; idle: sit; claw at the edge if held there; wash, scratch, yawn, sleep
nm_idle         lda     st,pcr
                cmpa    #ST_IDLE
                beq     nm_i0
                lda     #ST_IDLE        ; (awake, and the pointer came back)
                sta     st,pcr
                clr     cnt,pcr
nm_i0           lda     cnt,pcr
                cmpa    #250
                bhs     nm_i1
                inc     cnt,pcr
nm_i1           ldb     cnt,pcr
                cmpb    #8
                blo     nm_stop
                tst     edge,pcr        ; held at an edge: clawing first
                beq     nm_i2
                cmpb    #28
                bhs     nm_i3
                lda     edge,pcr        ; up 1 -> 0, right 2 -> 1, left 8 -> 3
                clrb
nm_eb           lsra
                bcs     nm_ef
                incb
                bra     nm_eb
nm_ef           lslb
                addb    #FR_TOGI
                lda     cnt,pcr
                lsra
                anda    #1
                pshs    a
                addb    ,s+
                tfr     b,a
                lbra    nm_fr
nm_i3           subb    #20             ; (then as below, 20 steps later)
nm_i2           cmpb    #28
                blo     nm_jare
                cmpb    #40
                blo     nm_kaki
                cmpb    #48
                blo     nm_akubi
                tfr     b,a             ; asleep: a breath every 8 steps
                lsra
                lsra
                lsra
                anda    #1
                adda    #FR_SLEEP
                bra     nm_fr
nm_stop         lda     #FR_STOP
                bra     nm_fr
nm_akubi        lda     #FR_AKUBI
                bra     nm_fr
nm_kaki         tfr     b,a             ; scratching: the frames in turn
                anda    #1
                adda    #FR_KAKI
                bra     nm_fr
nm_jare         lda     #FR_STOP        ; washing: washing and sitting in
                bitb    #2              ;   turn
                beq     nm_fr
                lda     #FR_JARE
nm_fr           ldb     t_spr+SP_DRAWN,pcr       ; the same frame in the same place:
                beq     nm_new          ;   nothing to draw
                cmpa    fr,pcr
                bne     nm_new
                ldx     cx,pcr
                cmpx    t_spr+SP_OX,pcr
                bne     nm_new
                ldb     cy,pcr
                cmpb    t_spr+SP_OY,pcr
                beq     nm_x
nm_new          sta     fr,pcr
                lbsr    show
nm_x            rts

; Z clear if the pointer is away (more than STEP from the cat either way)
away            ldd     ax,pcr
                cmpd    #STEP
                bhi     aw_y
                ldd     ay,pcr
                cmpd    #STEP
                bhi     aw_y
                clra                    ; Z set: still there
                rts
aw_y            lda     #1
                rts
absd            tsta
                bpl     ab_x
negd            coma
                comb
                addd    #1
ab_x            rts
; D = a distance -> D = distance * STEP / big (0-STEP)
part            pshs    d               ; distance * STEP (STEP = 6: * 4 + * 2)
                lslb
                rola
                addd    ,s
                lslb
                rola
                std     ,s
                clra
                clrb
                pshs    d               ; the quotient
pt_l            ldd     2,s
                cmpd    big,pcr
                blo     pt_x
                subd    big,pcr
                std     2,s
                inc     1,s
                bra     pt_l
pt_x            puls    d
                leas    2,s
                rts

;----------------------------------------------------------------------
; the cat drawn: frame fr at cx, cy, by the Sprites module (0.541; the
; drawing that was here, flicker-free and keeping what the cat covers, is
; that module's now)
;----------------------------------------------------------------------
show            lda     fr,pcr          ; the frame, read if not held
                lbsr    fr_get
                bcs     sh_x            ; (not read: the cat stays as it was)
                ldx     cx,pcr
                lda     cy,pcr
                SPR     t_spr,SP_DRAW
                lbcs    nk_end          ; (the Sprites module could not be
                                        ;   loaded: Tora goes, rather than
                                        ;   asking for it again each step)
sh_x            rts
erase           SPR     t_spr,SP_ERASE
                rts

cx              fdb     0               ; the cat: x, y, state, count, frame
cy              fcb     0
st              fcb     0
cnt             fcb     0
fr              fcb     0
edge            fcb     0               ; held at an edge: 1 up, 2 right, 8 left
tx              fdb     0               ; where it is going
ty              fcb     0
dx              fdb     0
dy              fdb     0
ax              fdb     0
ay              fdb     0
big             fdb     0
last            fdb     0
t_spr           zmb     SP_SIZE         ; the cat (the Sprites module's record)


;----------------------------------------------------------------------
; (0.559) the frames from Tora's own file
;----------------------------------------------------------------------
; fr_find: its file found, and each frame's sector (its LSN) from the file
; descriptor's segment list into lsn_tab: frame 0 is the file's sector
; 2 + the module's sectors (the two GEOS blocks, then the module); carry set
; if the file or its frames are not there. Slot 0 holds the descriptor.
fr_find         leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     ff_x
                lda     dirEntryBuf+1   ; its FD's LSN (the entry's track and
                deca                    ;   sector)
                ldb     dirEntryBuf+2
                leax    mod_end,pcr     ; slot 0
                lbsr    rd_lsn
                bcs     ff_x
                ldd     mod_start+M_SIZE,pcr    ; the frames' first sector
                addd    #255
                adda    #2
                sta     f_first,pcr
                clr     f_sec,pcr       ; the file's sectors from 0
                leay    mod_end+RBF_FD_SEG,pcr
ff_seg          ldd     3,y             ; a segment: its sectors
                beq     ff_bad          ; (the list ended first)
                std     f_n,pcr
                ldd     1,y             ;   and its first LSN
                std     f_lsn,pcr
ff_sec          lda     f_sec,pcr       ; a frame's sector?
                suba    f_first,pcr
                blo     ff_nx
                lsla                    ; (frame 0-31: A = its place in
                leax    lsn_tab,pcr     ;   lsn_tab)
                ldu     f_lsn,pcr
                stu     a,x
                cmpa    #2*(NFRAME-1)
                beq     ff_ok           ; the last frame: done
ff_nx           inc     f_sec,pcr
                ldd     f_lsn,pcr
                addd    #1
                std     f_lsn,pcr
                ldd     f_n,pcr
                subd    #1
                std     f_n,pcr
                bne     ff_sec
                leay    5,y             ; the next segment
                bra     ff_seg
ff_ok           andcc   #$FE
ff_x            rts
ff_bad          orcc    #1
                rts

; fr_get: A = a frame: Y = it in a slot, read from the disk if no slot holds
; it (into the slot read longest ago); carry set if it could not be read
fr_get          sta     g_fr,pcr
                leax    slot_fr,pcr
                clrb
fg_l            lda     b,x
                cmpa    g_fr,pcr
                beq     fg_hit
                incb
                cmpb    #NSLOT
                blo     fg_l
                ldb     slot_nx,pcr     ; not held: the next slot in turn
                stb     g_sl,pcr
                incb
                cmpb    #NSLOT
                blo     fg_n
                clrb
fg_n            stb     slot_nx,pcr
                ldb     g_sl,pcr
                lda     #$FF            ; (empty until it is read)
                sta     b,x
                lbsr    sl_adr          ; X = the slot
                lda     g_fr,pcr        ; D = the frame's LSN
                lsla
                leay    lsn_tab,pcr
                ldd     a,y
                bsr     rd_lsn
                bcs     fg_x
                ldb     g_sl,pcr
                leax    slot_fr,pcr
                lda     g_fr,pcr
                sta     b,x
                bra     fg_y
fg_hit          stb     g_sl,pcr
fg_y            lbsr    sl_adr
                tfr     x,y
                andcc   #$FE
fg_x            rts

; sl_adr: X = slot g_sl (after the module, in its data memory)
sl_adr          leax    mod_end,pcr
                lda     g_sl,pcr
                clrb
                leax    d,x
                rts

; rd_lsn: D = a sector (LSN) read into X; carry set if it could not be
; (TIGER's ReadLSN: the Kernal's own sector read, through its sector cache,
; as FindFile and the module loader read)
rd_lsn          jmp     ReadLSN

s_file          fcn     "Tora"
lsn_tab         zmb     NFRAME*2        ; each frame's sector
slot_fr         zmb     NSLOT           ; the frame in each slot ($FF: none)
slot_nx         fcb     0               ; the slot read next
g_fr            fcb     0
g_sl            fcb     0
f_first         fcb     0               ; (fr_find's working state)
f_sec           fcb     0
f_n             fdb     0
f_lsn           fdb     0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
