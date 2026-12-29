; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; bankdrv.asm (2026-12-29) - the micro driver: the Kernal's bank switcher.
; Banks of 8K behind the start-up drive's file system (docs/hyfs.md, "The
; Kernal's banks"), 16 as a rule, seen one at a time through one window. It keeps
; drivers and modules for the Kernal until the pool system is loaded, so it
; needs nothing but the driver the machine was started with: no HyFS, no
; pool, no memory manager. Nobody else has a way in: no call number.
;
; bk_find   the banks looked for on curDrive; X = 256 bytes to read LSN 0 to.
;           Carry set: none (X = the driver's error, or 0: no such drive)
; bk_get    from bank A, its sector B (0-31) on, Y sectors (1-32) to X
; bk_put    the same way there
;           Carry set: X = the driver's error, or INV_TRACK: no such bank.
;           D, X, Y and U are not kept.
; (A module begins a sector of its bank: it goes straight to its place, and no
; 8K window has to be free for it.)
;----------------------------------------------------------------------
BK_SECS         equ     32              ; sectors in a bank
BKH_LSN         equ     $30             ; the volume header: where (4)
BKH_N           equ     $34             ;   and how many sectors (2)

bk_lsn          fcb     0,0,0           ; the banks' first sector on the drive
bk_n            fcb     0               ; how many banks (0: none known)

bk_find         clr     bk_n,pcr
                clr     dk_wr
                stx     <r4
                pshs    x
                bsr     bk_part         ; the volume's LSN 0
                ldd     ,y
                std     dv_alsn
                lda     2,y
                sta     dv_alsn+2
                lbsr    bk_sec
                puls    u
                bcs     bkf_x
                ldd     ,u
                cmpd    #$4879          ; "HyFS"
                bne     bkf_no
                ldd     2,u
                cmpd    #$4653
                bne     bkf_no
                ldd     BKH_N,u         ; how many: its sectors / 32
                cmpa    #$20            ; (more than 255: the memory pool's, behind
                blo     bkf_n           ;   the Kernal's own; not switched here)
                lda     #$1F
bkf_n           lslb
                rola
                lslb
                rola
                lslb
                rola
                tsta
                beq     bkf_no          ; none on this drive
                sta     bk_n,pcr
                bsr     bk_part         ; and the partition's start
                ldd     BKH_LSN+2,u
                addd    1,y
                std     bk_lsn+1,pcr
                lda     BKH_LSN+1,u
                adca    ,y
                sta     bk_lsn,pcr
                andcc   #~CC_C
bkf_x           rts
bkf_no          ldx     #0
                orcc    #CC_C
                rts

; Y = curDrive's partition start (3 bytes)
bk_part         ldb     curDrive
                andb    #3
                lda     #3
                mul
                ldy     #dv_part
                leay    d,y
                rts

bk_put          inc     dk_wr           ; (0 between two calls)
                bra     bk_go
bk_get          clr     dk_wr
bk_go           cmpa    bk_n,pcr
                bhs     bk_none
                stx     <r4
                pshs    b,y             ; (2,s: how many)
                ldb     #BK_SECS
                mul
                addb    ,s
                adca    #0
                addd    bk_lsn+1,pcr
                std     dv_alsn+1
                lda     bk_lsn,pcr
                adca    #0
                sta     dv_alsn
bk_l            bsr     bk_sec
                bcs     bk_x
                inc     <r4             ; (r4: the high byte first)
                inc     dv_alsn+2
                bne     bk_n1
                inc     dv_alsn+1
                bne     bk_n1
                inc     dv_alsn
bk_n1           dec     2,s
                bne     bk_l
                andcc   #~CC_C
bk_x            leas    3,s
bk_o            pshs    cc
                clr     dk_wr
                puls    cc,pc
bk_none         ldx     #INV_TRACK
                orcc    #CC_C
                bra     bk_o
; one sector, dv_alsn, by the drive's own driver
bk_sec          ldb     curDrive
                andb    #3
                lslb
                ldx     #dv_tab
                ldx     b,x
                jmp     DV_RW,x
bk_end          equ     *
