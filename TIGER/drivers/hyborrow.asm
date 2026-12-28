; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hyborrow.asm (2026-12-27) - room for File Tools and HyFS Write beside a big
; program on a stock 64K (docs/hyfs.md, "Borrowed pages"). A file made,
; moved, renamed or deleted on a HyFS drive needs both, 33 pages; beside the
; deskTop there are 17, or none. The running program waits meanwhile: the
; pages wanted are written to the volume's 64K bootstrap area, the module is
; loaded there, and when the outermost call is over they are read back.
;
; Three pieces of 256 bytes, each run at DC_DATA (the disk cache's one sector)
; by the Kernal's bw_go, which reads it from the bootstrap area: the Drivers
; module has put them there at start-up.
;   sector 254  choose: md_load found no room for mdl_pg pages: which can go;
;               then sector 253 is read over it
;   sector 253  write them: carry clear, there is room now
;   sector 255  give back
; (2026-12-28) and two for a window's picture (below, "picture"): 206, 207
; bw_lsn = the area's first LSN, the system drive current. The pages go to the
; sectors from BW_FIRST on, 45 at most.
;
; (2026-12-28) A program in banks has few pages of its own (the deskTop 23), so
; HyFS Write may have any from the program's first page up to File Tools: the
; far calls', the frames with its code, an accessory's: all of it waits. Only
; the program's own while the Sound Library is in (it plays by interrupts).
;
; Not with the Scheduler in (a task's code could be in those pages), not for
; FindFTypes (it writes to the program).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "memmap.inc"
                include "geosapi.inc"
                include "bwsyms.inc"

BW_FIRST        equ     208             ; (bw_cnt counts from it)
BW_LAST         equ     252
MM_H_PAGE       equ     0
MM_H_COUNT      equ     1

                org     DC_DATA
;----------------------------------------------------------------------
; lend
;----------------------------------------------------------------------
lend            lda     sc_h
                inca
                bne     l_no
                lda     bw_ix           ; which registers count: File Tools says
                tst     ft_busy         ;   so, or it is not in yet: all of them
                bne     l_1
                ldb     tkIx
                cmpb    #11*3
                beq     l_no
                lda     #$40            ; (MoveFile: r6 alone, or no room is
                subb    #1*3            ;   left for HyFS Write)
                beq     l_1
                lda     #$E0
                subb    #3*3            ; (4-8, the records: r7's r2 bytes)
                cmpb    #4*3
                bhi     l_1
                lda     #$F0
l_1             sta     l_m
; the pages they name, from the caller's registers (md_load's callers push
; r0 to r15): first and last
                ldu     bw_sp
                ldx     #l_av
                ldy     #l_tb
l_2             lda     ,y+             ; r0, r6: names; r9: a header or an entry
                lsl     l_m
                bcc     l_2n
                ldd     a,u
                sta     ,x
                inca
                sta     1,x
l_2n            leax    2,x
                cmpy    #l_tb+3
                bne     l_2
                lsl     l_m
                bcc     l_3
                ldd     30-14,u
                sta     ,x
                addd    30-4,u
                sta     1,x
l_3             ldy     #bw_tab         ; and the pieces lent already
                ldb     #BW_SEG
l_4             leax    2,x
                ldu     ,y++
                stu     ,x
                decb
                bne     l_4
                lda     app_h
                jsr     mm_ent          ; U -> its pages
                bcc     l_8
l_no            orcc    #1
                rts
l_8             lda     MM_H_PAGE,u
                sta     l_a
                ldb     MM_H_COUNT,u
                tst     ft_busy
                beq     l_9
                lda     sn_desc         ; (its handle)
                inca
                bne     l_9
                lda     ft_desc
                jsr     mm_ent
                bcs     l_9
                ldb     MM_H_PAGE,u     ; up to File Tools
                subb    l_a
                bls     l_no
l_9             lda     l_a
                subb    mdl_pg
                bcs     l_no
                incb                    ; places to try
; do pages A.. (mdl_pg of them) touch none of those, and is none free?
l_try           pshs    d
                tfr     a,b
                addb    mdl_pg          ; (past the last)
                stb     l_e
                ldx     #l_av
l_5             cmpa    1,x
                bhi     l_6
                cmpb    ,x
                bhi     l_7             ; (they do)
l_6             leax    2,x
                cmpx    #l_av+2*(4+BW_SEG)
                blo     l_5
                ldb     ,s
l_u             jsr     mm_pg_test
                beq     l_7
                incb
                cmpb    l_e
                bne     l_u
                puls    d
                bra     l_got
l_7             puls    d
                inca
                decb
                bne     l_try
                bra     l_no
; A = the first page: the next piece in this one's place
l_got           sta     bw_p
                leas    2,s             ; (bw_go's call of this one)
                ldd     bw_lsn
                addd    #253
                jmp     bw_nxt
l_a             fcb     0
l_e             fcb     0
l_m             fcb     0
l_tb            fcb     30,30-12,30-18
l_av            fdb     $FF00,$FF00,$FF00,$FF00 ; (none)
                zmb     2*BW_SEG
l_end           equ     *
                if      l_end>DC_DATA+256
                error   "hyborrow: choose is over 256 bytes"
                endc
                zmb     DC_DATA+256-l_end

;----------------------------------------------------------------------
; write: bw_tab's piece bw_n, its pages free for the module then
;----------------------------------------------------------------------
                org     DC_DATA
                ldb     bw_cnt
                stb     w_c
                addb    mdl_pg
                bcs     w_no
                cmpb    #BW_LAST+1
                bhi     w_no
                ldb     bw_n
                aslb
                ldx     #bw_tab
                abx
                lda     bw_p
                tfr     a,b
                adda    mdl_pg
                deca
                exg     a,b
                std     ,x              ; the first, the last
                tfr     a,b
w_l             pshs    b,x
                tfr     b,a
                clrb
                tfr     d,x
                ldb     bw_cnt
                clra
                addd    bw_lsn
                jsr     rwl_1
                puls    b,x             ; (the carry survives)
                bcs     w_e
                inc     bw_cnt
                incb
                cmpb    1,x
                bls     w_l
w_f             decb                    ; (B: past the last)
                jsr     mm_pg_free
                cmpb    ,x
                bhi     w_f
                inc     bw_n            ; (carry clear, by CMPB)
                rts
w_e             ldd     #$FF00          ; (no piece)
                std     ,x
                lda     w_c
                sta     bw_cnt
w_no            orcc    #1
                rts
w_c             fcb     0
w_end           equ     *
                zmb     DC_DATA+256-w_end

;----------------------------------------------------------------------
; give back
;----------------------------------------------------------------------
                org     DC_DATA
back            ldx     bw_lsn
                leax    BW_FIRST,x
                stx     b_lsn
                ldx     #hw_desc        ; what is in them goes
                jsr     md_free
                ldx     #ft_desc
                jsr     md_free
                ldy     #bw_tab
b_1             ldb     ,y              ; all of the piece must be free
b_2             jsr     mm_pg_test
                bne     b_bad
                jsr     mm_pg_use
                incb
                cmpb    1,y
                bls     b_2
                ldb     ,y
b_3             lda     #3
                sta     b_try
b_4             pshs    b,y
                tfr     b,a
                clrb
                tfr     d,x
                ldd     b_lsn
                jsr     rrl_1
                puls    b,y
                bcc     b_5
                dec     b_try
                bne     b_4
b_bad           orcc    #1              ; (the program is not whole any more)
                rts
b_5             ldx     b_lsn
                leax    1,x
                stx     b_lsn
                incb
                cmpb    1,y
                bls     b_3
                ldd     #$FF00
                std     ,y++
                dec     bw_n
                bne     b_1
                lda     #BW_FIRST
                sta     bw_cnt
                andcc   #$FE
                rts
b_lsn           fdb     0
b_try           fcb     0
b_end           equ     *
                zmb     DC_DATA+256-b_end

;----------------------------------------------------------------------
; picture (2026-12-28): the temporary RAM's first user in a running system
; (docs/hyfs.md): what lies under a window too big for the save-under area
; (kernal/saveunder.asm), so it takes no pages of the program's. The rows that
; fit stay in the area; from there down the screen's own sectors, 8 rows each,
; go to the bootstrap area's sectors from PT_FIRST, straight from the screen.
; One picture at a time.
;   sector 206  save: the area r2L-r2H, sv_nw wide; sv_fd = where its entry's
;               trailer goes. Carry set: not done, the screen is as it was
;   sector 207  put back r2L-r2H, r3/r4 of the entry in sv_f*
;----------------------------------------------------------------------
PT_FIRST        equ     192
PT_N            equ     14              ; (192 to 205)
PT_BUF          equ     SV_END-256      ; a sector, while it is put back

                org     DC_DATA
psave           ldx     sv_sp           ; is one there already?
ps_1            cmpx    #SV_BUF
                beq     ps_2
                jsr     sv_rd
                lda     sv_fk
                anda    #7
                cmpa    #7
                lbeq    ps_no
                ldx     sv_fd
                bra     ps_1
ps_2            ldd     #PT_BUF-9       ; the rows that fit, a sector left free
                subd    sv_sp
                bcs     ps_no
                clr     p_k
ps_3            subb    sv_nw
                sbca    #0
                bcs     ps_4
                inc     p_k
                bra     ps_3
ps_4            lda     p_k
                beq     ps_no
                adda    <r2L            ; the first row on the drive
                cmpa    <r2H
                bhi     ps_no
                lsra
                lsra
                lsra
                pshs    a
                adda    #SCREEN/256
                clrb
                std     p_x
                lda     <r2H
                lsra
                lsra
                lsra
                suba    ,s+
                inca
                sta     p_n             ; the sectors
                cmpa    #PT_N
                bhi     ps_no
                jsr     TempHideMouse
                ldd     bw_lsn
                addd    #PT_FIRST
ps_5            std     p_l
                ldx     p_x
                jsr     rwl_1
                bcs     ps_no
                inc     p_x
                ldd     p_l
                addd    #1
                dec     p_n
                bne     ps_5
                lda     <r2H            ; and the rows that stay
                pshs    a
                lda     <r2L
                adda    p_k
                deca
                sta     <r2H
                ldx     sv_sp
                clr     2,x             ; (no pages: sv_drop1)
                leax    3,x
                jsr     sv_rows
                puls    a
                sta     <r2H
                lda     p_k
                sta     ,x+
                stx     sv_fd
                andcc   #$FE
                rts
ps_no           orcc    #1
                rts
p_k             fcb     0
p_n             fcb     0
p_x             fdb     0
p_l             fdb     0
ps_end          equ     *
                zmb     DC_DATA+256-ps_end

                org     DC_DATA
prest           ldx     sv_sp           ; room for a sector above the entries?
                cmpx    #PT_BUF
                lbhi    pr_no
                ldd     <r2
                std     q_r2
                lda     sv_fk           ; (as one in pages, from here on)
                anda    #$FB
                sta     sv_fk
                lda     sv_ft
                adda    sv_k
                sta     q_f             ; the first row on the drive
                lda     q_r2+1
                cmpa    q_f
                bhs     pr_1
                lda     q_f             ; those in the area
                deca
                cmpa    q_r2
                bls     pr_2
                lda     q_r2
pr_2            sta     <r2H
                jsr     sv_rest
                lda     q_f
pr_1            sta     q_r             ; the row it has come to
                clr     sv_ft           ; the buffer: as rows of the whole
                clr     sv_fc           ;   screen's width, from row 0 on
                clr     sv_k
                lda     #SCR_BPR
                sta     sv_fw
                lda     q_f
                lsra
                lsra
                lsra
                sta     q_f             ; (its sector)
pr_3            lda     q_r
                cmpa    q_r2
                bhi     pr_x
                sta     <r2L
                ora     #7
                cmpa    q_r2
                bls     pr_4
                lda     q_r2
pr_4            sta     <r2H
                lda     q_r
                lsra
                lsra
                lsra
                nega                    ; the buffer holds rows 8 x this on:
                adda    #PT_BUF/256     ;   row 0 would be so much before it
                clrb
                std     sv_fp
                ldb     q_r
                lsrb
                lsrb
                lsrb
                subb    q_f
                addb    #PT_FIRST
                clra
                addd    bw_lsn
                ldx     #PT_BUF
                jsr     rrl_1
                bcs     pr_e
                jsr     sv_rest
                lda     q_r
                ora     #7
                inca
                sta     q_r
                bra     pr_3
pr_x            andcc   #$FE
pr_e            ldd     q_r2            ; (the carry kept)
                std     <r2
                rts
pr_no           orcc    #1
                rts
q_r2            fdb     0               ; (r2: the last row, then the first)
q_f             fcb     0
q_r             fcb     0
pr_end          equ     *
                zmb     DC_DATA+256-pr_end
