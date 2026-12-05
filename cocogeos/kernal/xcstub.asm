;----------------------------------------------------------------------
; xcstub.asm - the Kernal's side of the disk cache in extended RAM (0.519;
; the user, 2026-11-08: with a MOOH the system kept reading the floppy).
; On a machine with an MMU (a MOOH, a CoCo 3), start-up loads the "Disk
; Cache" module (apps/xcache.asm) into pages of the pool it keeps for
; good (the user chose: the workspace gives 0.5K there, a stock 64K CoCo 2
; keeps its 19K), and the module takes the top blocks of the extended
; RAM. Every sector read from a disk is then kept there, and read again
; from there; LSN 0 is always read from the disk (it says whether the
; disk was changed). Writes through WriteLSN go to both; a write any
; other way (WriteBlock, WriteTrack) forgets that drive's sectors.
;
; The module's routines (its export table): 0 start (carry set: no room
; for it), 2 get (D = LSN, X = buffer: carry clear if it was kept),
; 4 put (D, X: keep it), 6 forget (curDrive's sectors).
;----------------------------------------------------------------------
xc_desc         fcb     $FF,4
                fdb     s_xcmod
                zmb     2*4
s_xcmod         fcn     "Disk Cache"
xc_on           fcb     0               ; the module is there and started
xc_wl           fcb     0               ; a WriteLSN is writing (kept after)

; xc_start (start-up, after the boot disk is open). (0.683, the paging
; window's stage 3) The module is then moved out of the pool into the
; Kernal's own 3-sector cache (DC_DATA, 768 bytes), which a MOOH or CoCo 3
; does not use while this one runs (rbf_read_lsn goes straight to xc_rrl):
; it is position-independent and never let go, so it is copied there, its
; four routines' addresses moved with it, and its pool pages given back.
xc_start        tst     xc_on
                bne     xs_x
                lda     mmuKind
                beq     xs_x
                lda     #$FF
                sta     xc_desc+MD_H
                ldx     #xc_desc
                stx     mdl_d
                lbsr    md_load
                bcs     xs_x
                ldd     la_hdr+M_SIZE   ; (0.683) into DC_DATA, if it fits
                cmpd    #3*256
                bhi     xs_go
                ldx     mdl_base
                ldu     #DC_DATA
xs_cp           ldb     ,x+
                stb     ,u+
                cmpu    #DC_DATA+3*256
                blo     xs_cp
                lbsr    dc_init         ; (the small cache's sectors: gone)
                ldx     #xc_desc+MD_VEC ; its routines: from the pool's
                ldb     #4              ;   copy to this one
xs_v            pshs    b
                ldd     ,x
                subd    mdl_base
                addd    #DC_DATA
                std     ,x++
                puls    b
                decb
                bne     xs_v
                ldx     #xc_desc        ; its pages back; still "loaded"
                lbsr    md_free         ;   ($FE: not in the pool, never
                lda     #$FE            ;   freed)
                sta     xc_desc+MD_H
xs_go           jsr     [xc_desc+MD_VEC]
                bcs     xs_no
                inc     xc_on
xs_x            rts
xs_no           lda     #$FF            ; (not started: the small cache's
                sta     xc_desc+MD_H    ;   again, emptied)
                lbra    dc_init

; xc_rrl (rbf_read_lsn, not in the disk cache): D = LSN, X = buffer
xc_rrl          pshs    d,x
                tst     xc_on
                beq     xr_d
                jsr     [xc_desc+MD_VEC+2]
                bcc     xr_ok
xr_d            ldd     ,s
                ldx     2,s
                lbsr    rrl_1
                bcs     xr_e
xr_put          tst     xc_on
                beq     xr_ok
                ldd     ,s
                ldx     2,s
                jsr     [xc_desc+MD_VEC+4]
xr_ok           ldx     #0
                andcc   #~CC_C
xr_e            leas    4,s
                rts
; xc_rwl (rbf_write_lsn): the same for a write
xc_rwl          pshs    d,x
                inc     xc_wl
                lbsr    rwl_1
                pshs    cc              ; (0.676: CLR clears the carry: a
                clr     xc_wl           ;   failed write was reported as
                puls    cc              ;   done)
                bcs     xr_e
                bra     xr_put
; xc_wdk (any write to a disk): the disk cache's sectors of the drive go;
; the extended RAM's too unless it is WriteLSN's (kept after it)
xc_wdk          tst     xc_wl
                lbne    dc_inval
; xc_inval (another disk, WriteTrack): both caches forget the drive
xc_inval        lbsr    dc_inval
                tst     xc_on
                beq     xi_x
                pshs    d,x,y,u
                jsr     [xc_desc+MD_VEC+6]
                puls    d,x,y,u
xi_x            rts

;----------------------------------------------------------------------
; mooh_xfer (for the VM Manager): 8K between RAM and an extended RAM block
; through a window. X = the RAM, Y = the window (an 8K segment clear of
; the RAM), U = the window's task register, A = the block, B = 0 block to
; RAM / 1 RAM to block. In the Kernal, not the module, since the window
; can hide the free pool the module runs from. Reads: 256 bytes at a time
; with interrupts off. Writes: 8 at a time, and the CoCo's own bytes under
; the window kept and put back: a CoCo 2's SAM writes its own RAM too even
; when the MOOH supplies the byte (0.522; the disk cache's freeze, 0.521).
;----------------------------------------------------------------------
mooh_xfer       adda    moohB0          ; (a CoCo 3 of 128K: from $30)
                pshs    a,b,cc          ; (stack: CC 0, A 1, B 2)
                tfr     u,d             ; the segment's own block after: a
                andb    #7              ;   CoCo 3's $38 + the segment, a
                addb    #MOOH_SYS       ;   MOOH's $37 + it (0.709)
                lda     mmuKind
                cmpa    #2
                bne     mx_o0
                incb
mx_o0           tfr     b,a
mx_o            cmpu    #WIN_TR         ; (0.600: the window: what it showed)
                bne     mx_o3
                lda     win3
mx_o3           sta     mx_own
                tst     2,s             ; a write on a CoCo 2 (its SAM): the
                beq     mx_f            ;   slow way; a CoCo 3's MMU writes
                ldb     mmuKind         ;   only the block: the quick one
                cmpb    #2
                bne     mx_wr
mx_f            lda     #32
                sta     mx_n
mx_l            orcc    #CC_I|CC_F
                lda     1,s
                sta     ,u
                clrb
                tst     2,s
                bne     mx_q
mx_r            lda     ,y+
                sta     ,x+
                decb
                bne     mx_r
                bra     mx_d
mx_q            lda     ,x+
                sta     ,y+
                decb
                bne     mx_q
mx_d            lda     mx_own
                sta     ,u
                lda     ,s              ; interrupts as they were
                tfr     a,cc
                dec     mx_n
                bne     mx_l
                puls    a,b,cc,pc
mx_wr           ldd     #8192/8
                std     mx_c
mx_wl           orcc    #CC_I|CC_F
                leas    -8,s            ; the CoCo's own 8 bytes kept
                pshs    x
                leax    2,s
                ldb     #8
mx_s            lda     ,y+
                sta     ,x+
                decb
                bne     mx_s
                puls    x
                leay    -8,y
                lda     9,s             ; the block in, the 8 written
                sta     ,u
                ldb     #8
mx_w            lda     ,x+
                sta     ,y+
                decb
                bne     mx_w
                lda     mx_own          ; the CoCo's own back, and its bytes
                sta     ,u
                leay    -8,y
                pshs    x
                leax    2,s
                ldb     #8
mx_b            lda     ,x+
                sta     ,y+
                decb
                bne     mx_b
                puls    x
                leas    8,s
                lda     ,s
                tfr     a,cc
                ldd     mx_c
                subd    #1
                std     mx_c
                bne     mx_wl
                puls    a,b,cc,pc
mx_n            fcb     0
mx_own          fcb     0
mx_c            fdb     0
