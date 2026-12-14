; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; swapwin.asm - "Swap Windows" (TIGER 0.674, Memory stage 2;
; 2026-11-21): the Memory page's "On the hard drive"
; choices made to work.
;
; Loaded at start-up by the Drivers module when TIGER Prefs byte 47 is 1 or
; 2 and the swap file is on a hard drive (IDE, the CoCo SDC, the MOOH's SD
; card, a DriveWire hard drive image); kept for the session, beside the
; drivers at the pool's top. It patches the Kernal in place (as the 6309's
; patches are put in; tools/mkswsu.py makes the table from the listing and
; every old byte is checked first): nothing else changes, and with "In
; memory" chosen, or no swap file on a hard drive, it is never loaded.
;
; What lies under a window that does not fit the save-under area goes to
; the swap file: the screen's sectors that hold its rows (8 rows a sector,
; written straight from the screen), up to the whole 6K screen, in one or
; two slots of 8K taken off the swap file's end at start-up (they are not
; virtual memory's). A stack of up to SW_NE such entries, as the area's own
; stack: each Kernal entry of kind 1 ("the snapshot") whose address is in
; this table is on the disk; any other kind-1 entry is the MOOH's block,
; as before. Put back a row at a time (rr_dir), one sector kept in a buffer
; of its own: 8 rows a read.
;
; Choice 2, "give the memory to programs": the area ends at $2000, not
; $2800 (1K kept, so menus and small boxes never wait on the disk), and
; its last 8 pages become the program pool's (the pool from $2000).
; Choice 1, "use the memory to speed up the disk": the area stays 3K for
; now (the disk cache that will use it is stage 3); windows past it go to
; the swap file.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"

SW_NE           equ     6               ; entries on the disk at once
E_KEY           equ     0               ; an entry: the Kernal entry's address,
E_OFF           equ     2               ;   its first sector (from sw_lsn),
E_S0            equ     3               ;   the screen sector it starts at
E_SZ            equ     4

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sw_exports
                fdb     0
mod_name        fcs     "Swap Windows"
sw_exports      fdb     sw_init

;----------------------------------------------------------------------
; sw_snap (from sv_push's sp_big; X = sv_sp, where the trailer goes, the
; caller's kind byte on the stack): the MOOH's block if there is one and
; it is free, as before; else the swap file; else the pool or lost.
;----------------------------------------------------------------------
sw_snap         lda     sv_blk
                inca
                beq     ss_dk
                tst     sv_xon
                bne     ss_dk
                jmp     K_SPSNAP
ss_dk           lbsr    dk_snap
                bcs     ss_pl
                ldb     #1              ; kind 1: the snapshot
                jmp     K_SPTR
ss_pl           jmp     K_SPPOOL

; U = entry B of the table
ent_b           leau    sw_tab,pcr
                pshs    a,b
                lda     #E_SZ
                mul
                leau    d,u
                puls    a,b,pc

; dk_snap: rows r2L-r2H to the swap file; X kept. Carry set: not done.
dk_snap         pshs    x
dks_st          ldb     sw_n,pcr        ; entries the area no longer has
                beq     dks_1           ;   (at or above X): gone
                decb
                lbsr    ent_b
                ldd     E_KEY,u
                cmpd    ,s
                blo     dks_1
                dec     sw_n,pcr
                lda     E_OFF,u
                sta     sw_next,pcr
                bra     dks_st
dks_1           ldb     sw_n,pcr
                cmpb    #SW_NE
                lbhs    dks_no
                ldx     sw_ent,pcr      ; the swap file still as it was
                lda     SW_DRV,x        ;   (Swap Files may have changed it)
                cmpa    sw_drv,pcr
                lbne    dks_no
                lda     SW_SLOTS,x
                cmpa    sw_left,pcr
                lbne    dks_no
                ldd     SW_LSN,x
                cmpd    sw_lsn0,pcr
                lbne    dks_no
                lda     <r2L            ; its sectors: rows / 8
                lsra
                lsra
                lsra
                sta     sw_s0,pcr
                lda     <r2H
                lsra
                lsra
                lsra
                suba    sw_s0,pcr
                inca
                sta     sw_ns,pcr
                adda    sw_next,pcr
                cmpa    sw_max,pcr
                lbhi    dks_no
                jsr     K_THM           ; (the pointer not in the picture)
                lda     curDrive
                sta     sw_od,pcr
                lda     sw_drv,pcr
                adda    #8
                jsr     K_SETDEV
                clr     sw_i,pcr
dks_w           ldb     sw_next,pcr
                addb    sw_i,pcr
                clra
                addd    sw_lsn,pcr
                pshs    d
                lda     sw_s0,pcr
                adda    sw_i,pcr
                adda    #SCREEN/256
                clrb
                tfr     d,x
                puls    d
                inc     K_XCWL          ; (as WriteLSN: the disk cache's
                jsr     K_RWL1          ;   sectors of the drive go, the
                pshs    cc              ;   extended RAM's are kept)
                clr     K_XCWL
                puls    cc
                bcs     dks_e
                inc     sw_i,pcr
                lda     sw_i,pcr
                cmpa    sw_ns,pcr
                blo     dks_w
                bsr     sw_back
                ldb     sw_n,pcr        ; the entry
                lbsr    ent_b
                ldd     ,s
                std     E_KEY,u
                lda     sw_next,pcr
                sta     E_OFF,u
                adda    sw_ns,pcr
                sta     sw_next,pcr
                lda     sw_s0,pcr
                sta     E_S0,u
                inc     sw_n,pcr
                ldd     #$FFFF
                std     sw_cl,pcr
                puls    x
                andcc   #~CC_C
                rts
dks_e           bsr     sw_back
dks_no          puls    x
                orcc    #CC_C
                rts

; sw_back: the drive it was
sw_back         pshs    cc,a,b,x
                lda     sw_od,pcr
                adda    #8
                jsr     K_SETDEV
                puls    cc,a,b,x,pc

;----------------------------------------------------------------------
; sw_drop (sv_drop1, an entry of kind 1 let go: sv_fd = its address; A
; kept): the top of the table if it is that one, else the MOOH's block
;----------------------------------------------------------------------
sw_drop         pshs    a,b,x,u
                ldb     sw_n,pcr
                beq     sdp_m
                decb
                lbsr    ent_b
                ldd     E_KEY,u
                cmpd    sv_fd
                bne     sdp_m
                dec     sw_n,pcr
                lda     E_OFF,u
                sta     sw_next,pcr
                ldd     #$FFFF
                std     sw_cl,pcr
                puls    a,b,x,u,pc
sdp_m           clr     sv_xon
                puls    a,b,x,u,pc

;----------------------------------------------------------------------
; sw_rd (rr_dir's kind-1 path; X = the span's first byte on the screen,
; the entry in sv_f*): from the swap file if the entry is in the table,
; else the MOOH's block, as before
;----------------------------------------------------------------------
sw_rd           ldb     sw_n,pcr
                beq     srd_m
srd_l           decb
                lbsr    ent_b
                pshs    b
                ldd     E_KEY,u
                cmpd    sv_fd
                puls    b
                beq     srd_got
                tstb
                bne     srd_l
srd_m           tfr     x,d             ; the MOOH's (rrd_x's first two
                adda    #$60            ;   instructions, then the rest)
                jmp     SWP_RRX+4
srd_got         tfr     x,d             ; its sector
                suba    #SCREEN/256
                suba    E_S0,u
                adda    E_OFF,u
                tfr     a,b
                clra
                addd    sw_lsn,pcr
                cmpd    sw_cl,pcr
                beq     srd_c
                std     sw_cl,pcr
                pshs    x
                ldx     <r11
                pshs    x
                pshs    d
                lda     curDrive
                sta     sw_od,pcr
                lda     sw_drv,pcr
                adda    #8
                jsr     K_SETDEV
                puls    d
                leax    sw_buf,pcr
                jsr     K_RRL1
                lbsr    sw_back
                puls    x
                stx     <r11
                puls    x
                bcc     srd_c
                ldd     #$FFFF          ; not read: the screen left as it is
                std     sw_cl,pcr
                rts
srd_c           tfr     x,d
                clra
                leau    sw_buf,pcr
                leau    d,u
                jmp     K_GCOPY

sw_ch           fcb     0               ; the choice in use (1, 2)
sw_drv          fcb     0               ; the swap file's drive
sw_ent          fdb     0               ; its entry in the Kernal's sw_tab
sw_res          fcb     0               ; slots kept
sw_left         fcb     0               ; the slots virtual memory has
sw_lsn0         fdb     0               ; the file's first slot (as checked)
sw_lsn          fdb     0               ; the kept slots' first sector
sw_max          fcb     0               ; their sectors
sw_n            fcb     0               ; entries in the table
sw_next         fcb     0               ; the next free sector (from sw_lsn)
sw_s0           fcb     0               ; a new entry: its screen sector,
sw_ns           fcb     0               ;   its sectors,
sw_i            fcb     0               ;   the one being written
sw_od           fcb     0               ; the drive before
sw_cl           fdb     $FFFF           ; the sector in the buffer ($FFFF none)
;----------------------------------------------------------------------
; (0.686, Memory stage 3; the Memory page, choice 1: "On the hard
; drive, and use the memory to speed up the disk") a stock CoCo 2's disk
; cache: RC_N sectors, 8 in the save-under area's freed pages $2000-$27FF
; and 3 in the Kernal's own small cache's room (DC_DATA, unused while this
; runs), behind the Kernal's xc_ hook as the MOOH's Disk Cache is (xc_desc:
; init, get, put, forget; xc_on). A sector: its drive and LSN as its tag;
; a full cache drops the oldest (round robin). Written sectors are kept
; (WriteLSN's put); another disk, WriteTrack: the drive's forgotten.
;----------------------------------------------------------------------
        ifndef RC_K
RC_K            equ     8               ; the save-under pages it keeps
        endc
RC_N            equ     RC_K+3          ; + the 3 of DC_DATA
MD_H            equ     0               ; (a module descriptor: kernal/modstub.asm)
MD_VEC          equ     4
rc_start        ldx     #K_XCDESC+MD_VEC ; its routines, where they are now
                leau    rc_init,pcr
                stu     ,x++
                leau    rc_get,pcr
                stu     ,x++
                leau    rc_put,pcr
                stu     ,x++
                leau    rc_fgt,pcr
                stu     ,x
                lda     #$FE            ; (not the pool's: never freed)
                sta     K_XCDESC+MD_H
                bsr     rc_init
                lda     #1
                sta     K_XCON
                rts
rc_init         leax    rc_tag,pcr      ; every tag empty ($FF drive)
                ldb     #RC_N*3
                lda     #$FF
rci_l           sta     ,x+
                decb
                bne     rci_l
                clr     rc_nx,pcr
                andcc   #~CC_C
                rts
; rc_find: D = an LSN -> B = its slot, carry clear; carry set if none
rc_find         std     rc_lsn,pcr
                leax    rc_tag,pcr
                clrb
rcf_l           lda     ,x
                cmpa    curDrive
                bne     rcf_n
                pshs    b
                ldd     1,x
                cmpd    rc_lsn,pcr
                puls    b
                beq     rcf_ok
rcf_n           leax    3,x
                incb
                cmpb    #RC_N
                blo     rcf_l
                orcc    #CC_C
                rts
rcf_ok          andcc   #~CC_C
                rts
; rc_addr: B = a slot -> Y = its 256 bytes
rc_addr         cmpb    #RC_K
                bhs     rca_d
                tfr     b,a
                clrb
                addd    #$2000
                tfr     d,y
                rts
rca_d           subb    #RC_K
                tfr     b,a
                clrb
                addd    #DC_DATA
                tfr     d,y
                rts
; rc_get: D = LSN, X = a buffer: the sector copied there if kept (carry
; clear), else carry set
rc_get          pshs    x
                bsr     rc_find
                puls    x
                bcs     rcg_x
                bsr     rc_addr
                lbsr    rc_cpyx         ; Y -> X
                andcc   #~CC_C
rcg_x           rts
; rc_put: D = LSN, X = the sector read or written: kept
rc_put          pshs    d,x
                bsr     rc_find         ; (kept already: that slot again)
                bcc     rcp_s
                ldb     rc_nx,pcr       ; the next slot, round
                incb
                cmpb    #RC_N
                blo     rcp_n
                clrb
rcp_n           stb     rc_nx,pcr
rcp_s           pshs    b
                lda     #3              ; its tag
                mul
                leax    rc_tag,pcr
                abx
                lda     curDrive
                sta     ,x
                ldd     1,s
                std     1,x
                puls    b
                bsr     rc_addr
                ldx     2,s
                exg     x,y             ; X -> Y
                lbsr    rc_cpyx
                puls    d,x
                andcc   #~CC_C
                rts
; rc_cpyx: 256 bytes from Y to X
rc_cpyx         pshs    x,y
                clrb
rcc_l           lda     ,y+
                sta     ,x+
                decb
                bne     rcc_l
                puls    x,y,pc
; rc_fgt: the current drive's sectors forgotten
rc_fgt          leax    rc_tag,pcr
                ldb     #RC_N
rcx_l           lda     ,x
                cmpa    curDrive
                bne     rcx_n
                lda     #$FF
                sta     ,x
rcx_n           leax    3,x
                decb
                bne     rcx_l
                rts
rc_tag          zmb     RC_N*3
rc_lsn          fdb     0
rc_nx           fcb     0

sw_tab          zmb     SW_NE*E_SZ
sw_buf          zmb     256             ; the sector buffer
res_end         equ     *               ; (what stays after sw_init)

;----------------------------------------------------------------------
; sw_init: A = the choice (1, 2), B = the swap file's drive (swOnly).
; Carry clear: put in; set: nothing changed (the module may go).
;----------------------------------------------------------------------
sw_init         sta     sw_ch,pcr
                stb     sw_drv,pcr
                andb    #3
                lda     #SW_ENT
                mul
                ldx     #K_SWTAB
                abx
                stx     sw_ent,pcr
                lda     SW_DRV,x        ; its swap file found?
                cmpa    sw_drv,pcr
                lbne    si_no
                lda     SW_SLOTS,x      ; two slots kept with 3 or more, one
                cmpa    #2              ;   with 2 (virtual memory keeps the
                lblo    si_no           ;   rest)
                ldb     #2
                cmpa    #3
                bhs     si_r
                ldb     #1
si_r            stb     sw_res,pcr
                leax    swp_hook,pcr    ; the Kernal as these were made for?
                lbsr    si_chk
                lbcs    si_no
                ldx     sv_sp           ; (the area's end lowered: only with
                                        ;   it empty)
                cmpx    #SV_BUF
                bne     si_c1
                leax    swp_mem,pcr
                lbsr    si_chkm
                bcc     si_go
si_c1           clr     sw_ch,pcr       ; (not lowered)
si_go           ldx     sw_ent,pcr      ; the slots off the file's end
                lda     SW_SLOTS,x
                suba    sw_res,pcr
                sta     SW_SLOTS,x
                sta     sw_left,pcr
                ldb     #32
                mul
                addd    SW_LSN,x
                std     sw_lsn,pcr
                ldd     SW_LSN,x
                std     sw_lsn0,pcr
                lda     sw_res,pcr
                ldb     #32
                mul
                stb     sw_max,pcr
                clr     sw_n,pcr
                clr     sw_next,pcr
                ldd     #$FFFF
                std     sw_cl,pcr
                pshs    cc
                orcc    #CC_I|CC_F
                lda     #$7E            ; sp_big: jmp sw_snap
                leax    sw_snap,pcr
                stx     SWP_SPB+1
                sta     SWP_SPB
                leax    sw_rd,pcr       ; rrd_x: jmp sw_rd
                stx     SWP_RRX+1
                sta     SWP_RRX
                lda     #$12
                sta     SWP_RRX+3
                lda     #$BD            ; sv_drop1: jsr sw_drop
                leax    sw_drop,pcr
                stx     SWP_SDX+1
                sta     SWP_SDX
                tst     sw_ch,pcr
                beq     si_d
                leax    swp_mem,pcr     ; the area's end, the pool's
si_ml           ldy     ,x++            ;   first page
                beq     si_mf
                ldb     ,x+
                abx                     ; (past the old bytes)
si_mb           lda     ,x+
                sta     ,y+
                decb
                bne     si_mb
                bra     si_ml
si_mf           lda     sw_ch,pcr       ; (0.686, Memory stage 3) choice 1:
                cmpa    #1              ;   the 8 pages a disk cache (rc_)
                bne     si_mp
                lbsr    rc_start
        if RC_K<8
                ldx     #$2000+RC_K*256 ; the rest of the area to the pool
                ldb     #8-RC_K
                jsr     K_MMREL
        endc
                bra     si_d
si_mp           ldx     #$2000          ; choice 2: its 8 pages free
                ldb     #8
                jsr     K_MMREL
si_d            puls    cc
                leax    res_end+255,pcr ; this code's own pages back (it ran
                tfr     x,d             ;   once): from the page after what
                clrb                    ;   stays to the module's end
                pshs    d
                leax    mod_end+255,pcr
                tfr     x,d
                suba    ,s
                tfr     a,b
                puls    x
                tstb
                beq     si_e
                jsr     K_MMREL
si_e            andcc   #~CC_C
                rts
si_no           orcc    #CC_C
                rts

; si_chk: X = a table of fdb address / fcb n / n bytes, fdb 0: carry
; clear if the Kernal has them all
si_chk          ldy     ,x++
                beq     sic_ok
                ldb     ,x+
sic_l           lda     ,x+
                cmpa    ,y+
                bne     sic_no
                decb
                bne     sic_l
                bra     si_chk
sic_ok          andcc   #~CC_C
                rts
sic_no          orcc    #CC_C
                rts
; si_chkm: the same with the new bytes after the old
si_chkm         ldy     ,x++
                beq     sic_ok
                ldb     ,x+
                pshs    b
sim_l           lda     ,x+
                cmpa    ,y+
                bne     sim_no
                decb
                bne     sim_l
                puls    b
                abx
                bra     si_chkm
sim_no          puls    b
                bra     sic_no

                include "pswsu.inc"     ; (the patches, the Kernal's labels)

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
