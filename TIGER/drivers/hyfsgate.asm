; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hyfsgate.asm - "HyFS Gate" (2026-12-27): on a MOOH or a Color Computer 3
; HyFS's reader and writer ("HyFS", "HyFS Write", as they are on the disk)
; live in an 8K block of extended RAM of their own, seen in the paging window ($2000-$3FFF) only while they work. This is what
; stays in the pool in their place, bv_fs's table: the block in, the call,
; the window put back.
;
; The caller's buffer may be in the window (a library being read into its
; own block): then the sector goes through the end of HyFS's block (GB) and
; gt_b. The bank never reaches
; the I/O Manager itself: its plain reads and writes come back here
; (gt_plr, gt_plw), are done with the caller's window in, and go through
; gt_b when the bank's own buffer is meant. So the cache, the drivers and
; the interrupts see the window as they always did.
; Its raw calls (HyTemp and the rest: pr_rd, pr_wr) do go through the Kernal:
; they arrive here with the bank in (gt_on) and are taken as plain ones.
; Loaded and started by the Drivers module (dr_hyfs): A = the block,
; X = the writer's routine, Y = the reader's start, both in the window, U = 0.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"
                include "rbsyms.inc"
                include "geosapi.inc"

GB              equ     WIN_ADDR+$1F00  ; HyFS's block's last 256 bytes

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gt_exports
                fdb     0
mod_name        fcs     "HyFS Gate"
gt_exports      fdb     gt_start

; the start, once: then the module's first 256 bytes are the sector's buffer
; (with U not 0, before that: X = bytes, copied into block A at Y up to U)
gt_start        sta     gt_blk,pcr
                cmpu    #0
                beq     gs_go
                pshs    u
                lbsr    gt_in
gs_c            lda     ,x+
                sta     ,y+
                cmpy    ,s
                blo     gs_c
                lbsr    gt_out
                puls    u,pc
gs_go
                stx     gt_wd+4,pcr
                lbsr    gt_in
                jsr     ,y              ; (it sets bv_fs to its table)
                lbsr    gt_out
                ldx     bv_fs
                stx     gt_bt,pcr
                leax    gt_tab,pcr
                stx     bv_fs
                andcc   #$FE
                rts
                zmb     256-(*-mod_start)
gt_b            equ     mod_start

; (before the code: short offsets; three pages at most, or the deskTop has
; no room: tools/check_hyfsmmu.py)
gt_tab          lbra    gt_read         ; as hyfsview.asm's rv_tab
                lbra    gt_write
                lbra    gt_isw
gt_hw           fdb     0               ; +9: "HyFS Memory"'s descriptor
                lbra    gt_rawr         ; +11
                lbra    gt_raww         ; +14
                lbra    gt_hy           ; +17
                lbra    gt_boot         ; +20
                fcb     1               ; +23: the writer is always there
rr_op           fcb     0
rr_dr           fcb     0
gt_pass         fcb     0
gt_on           fcb     0               ; the bank is in the window
gt_blk          fcb     0               ; its block
gt_win          fcb     0               ; what the window showed
gt_bt           fdb     0               ; the bank's table, in the window
gt_rd           fdb     0               ; the plain read and write in use
gt_wr           fdb     0
gt_buf          fdb     0
gt_pb           fdb     0
gt_dsc          fcb     $FF,1           ; "HyFS Memory"'s, as the bank sees it
                fdb     0,0
gt_wd           fcb     1,1             ; the writer's: loaded, its routine
                fdb     0,0

; the bank in, the caller's window noted; and back. Every register and the
; condition codes kept. win3 first: an interrupt puts win3 back.
gt_in           pshs    cc,a
                lda     win3
                sta     gt_win,pcr
gt_i1           inc     gt_on,pcr
                lda     gt_blk,pcr
gt_map          sta     win3
                sta     WIN_TR
                puls    cc,a,pc
gt_back         pshs    cc,a
                bra     gt_i1
gt_out          pshs    cc,a
                clr     gt_on,pcr
                lda     gt_win,pcr
                bra     gt_map

; X = an address: carry set if it is in the window ($2000-$3FFF)
gt_inw          pshs    a,x
                lda     1,s
                anda    #$E0
                eora    #WIN_ADDR/256
                suba    #1
                puls    a,x,pc

; X -> U: 256 bytes; every register and the carry kept
gt_copy         pshs    cc,d,x,u
                ldb     #64
                pshs    b
gtc_l           ldd     ,x++
                std     ,u++
                ldd     ,x++
                std     ,u++
                dec     ,s
                bne     gtc_l
                leas    1,s
                puls    cc,d,x,u,pc

;----------------------------------------------------------------------
; +0, +3: D = LSN, X = buffer, Y = the plain read (write)
;----------------------------------------------------------------------
gt_read         tst     gt_pass,pcr     ; raw: as it is
                bne     gt_asis
                sty     gt_rd,pcr
                tst     gt_on,pcr       ; the bank's own, past its view
                bne     gt_plr
                stx     gt_buf,pcr
                bsr     gt_inw
                bcc     gtr_1
                ldx     #GB
gtr_1           bsr     gt_in
                leay    gt_plr,pcr
                jsr     [gt_bt,pcr]
                bcs     gt_out
                pshs    x,u
                ldx     gt_buf,pcr
                bsr     gt_inw
                bcc     gtr_2
                ldx     #GB             ; the bank's end -> gt_b -> the caller
                leau    gt_b,pcr
                bsr     gt_copy
                bsr     gt_out
                tfr     u,x
                ldu     gt_buf,pcr
                bsr     gt_copy
gtr_2           bsr     gt_out
                andcc   #$FE
                puls    x,u,pc
gt_asis         jmp     ,y

; the bank's plain read and write: D = LSN, X = buffer. The caller's
; window in meanwhile; the bank's again after
gt_plr          stx     gt_pb,pcr
                bsr     gt_inw
                bcs     gpr_w
                bsr     gt_out
                jsr     [gt_rd,pcr]
                lbra    gt_back
gpr_w           leax    gt_b,pcr
                lbsr    gt_out
                jsr     [gt_rd,pcr]
                lbsr    gt_back
                bcs     gpr_x
                pshs    x,u
                leax    gt_b,pcr
                ldu     gt_pb,pcr
                lbsr    gt_copy
                puls    x,u
gpr_x           rts
gt_plw          lbsr    gt_inw
                bcc     gpw_1
                bsr     gt_tob
gpw_1           lbsr    gt_out
                jsr     [gt_wr,pcr]
                lbra    gt_back
gt_tob          pshs    u               ; X's sector -> gt_b, X = it
                leau    gt_b,pcr
                lbsr    gt_copy
                tfr     u,x
                puls    u,pc

gt_write        tst     gt_pass,pcr
                bne     gt_asis
                sty     gt_wr,pcr
                tst     gt_on,pcr
                bne     gt_plw
                lbsr    gt_inw
                bcc     gtw_1
                bsr     gt_tob
                lbsr    gt_in
                ldu     #GB
                lbsr    gt_copy
                tfr     u,x
                bra     gtw_2
gtw_1           lbsr    gt_in
gtw_2           leay    gt_wd,pcr       ; the writer: the bank's own
                bsr     gt_hwp
                leay    gt_plw,pcr
                jsr     3,u
gt_o1           lbra    gt_out
; Y = a descriptor: the bank's writer; U = the bank's table
gt_hwp          ldu     gt_bt,pcr
                sty     9,u
                rts

gt_ib           lbsr    gt_in
                ldu     gt_bt,pcr
                rts
gt_isw          pshs    u
                bsr     gt_ib
                jsr     6,u
                bra     gt_o2
gt_boot         pshs    u
                bsr     gt_ib
                jsr     20,u
gt_o2           bsr     gt_o1
                puls    u,pc

; +17: HyFS's own calls, through "HyFS Memory" in the pool: its descriptor
; may lie in the caller's window (File Tools'), so what counts is copied
gt_hy           ldu     gt_hw,pcr
                beq     gth_no
                ldb     ,u
                stb     gt_dsc,pcr
                ldy     4,u
                sty     gt_dsc+4,pcr
                lbsr    gt_in
                leay    gt_dsc,pcr
                bsr     gt_hwp
                jsr     17,u
                bra     gt_o1
gth_no          ldx     #WR_PR_ON
gt_err          orcc    #1
                rts

;----------------------------------------------------------------------
; +11, +14: A = a drive, B:X = its first LSN, Y = the buffer, U = sectors:
; raw (as hyfsview.asm's rv_rawr, rv_raww); the bank is not needed
;----------------------------------------------------------------------
gt_rawr         clr     rr_op,pcr
                bra     rr_go
gt_raww         sty     rr_op,pcr       ; (a buffer's high byte: not 0; the low
                                        ;   one into rr_dr, set below)
rr_go           tstb
                beq     rr_1
                ldx     #INSUFF_SPACE   ; (past 16MB)
                bra     gt_err
rr_1            ldb     curDrive
                stb     rr_dr,pcr
                pshs    x,y,u           ; 0 LSN, 2 buffer, 4 sectors
                bsr     rr_drv
                bcs     rr_e
rr_l            ldd     4,s             ; sectors left
                beq     rr_e            ; (carry clear: see below)
                subd    #1
                std     4,s
                ldd     ,s
                ldx     2,s
                inc     gt_pass,pcr
                tst     rr_op,pcr
                bne     rr_w
                jsr     rbf_read_lsn
                bra     rr_c
rr_w            jsr     rbf_write_lsn
rr_c            pshs    cc
                dec     gt_pass,pcr
                puls    cc
                bcs     rr_e
                ldd     ,s
                addd    #1
                std     ,s
                inc     2,s
                bra     rr_l            ; (carry clear)
rr_e            pshs    cc,x
                lda     rr_dr,pcr
                bsr     rr_drv
                puls    cc,x
                leas    6,s
                rts
rr_drv          cmpa    curDrive        ; A = a drive: the current one
                beq     rr_dx           ; (equal: carry clear)
                jmp     SetDevice
rr_dx           rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
