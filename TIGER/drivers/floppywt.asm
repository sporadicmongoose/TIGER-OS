;----------------------------------------------------------------------
; floppywt.asm - "Floppy Format" and (-DDRAGON) "Dragon Floppy Format"
; (0.721): the floppy driver's WriteTrack, out of the driver to give it
; room (the driver area had 10 bytes left), loaded by Format only while
; it formats (apps/format.asm: the driver's name + " Format", from
; System/Drivers). A position-independent module; it calls the floppy
; driver, which is always the boot driver at DRV_AREA, by the addresses
; in its listing (fwsyms.inc / fwdsyms.inc, tools/ksyms.py).
;
; WriteTrack: A = the drive's own track (cylinder; no double stepping),
; B = the side, X = the raw track (WD1793 Write Track bytes: $F5 writes an
; A1 sync, $F7 the 2-byte CRC), Y = its length, more than a track holds:
; the controller starts at the index pulse and stops at the next; what is
; left is fed to nothing. Carry set, X = the error (WR_PR_ON for a protected
; disk). Polled as the driver's dk_xfer, no HALT.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "dvsyms.inc"
        ifdef   DRAGON
                include "fwdsyms.inc"
        else
                include "fwsyms.inc"
        endc

FDP_CMD         equ     FDC_CMD&$FF     ; (the direct page $FF)
FDP_DAT         equ     FDC_DAT&$FF

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     wt_exports
                fdb     0
        ifdef   DRAGON
mod_name        fcs     "Dragon Floppy Format"
        else
mod_name        fcs     "Floppy Format"
        endc
wt_exports      fdb     wt_main

wt_main         pshs    x,y,u
                clr     rs_fs           ; (Format: whatever was there goes)
                jsr     xc_inval
                stb     dk_side
                clr     dk_dstep
                pshs    a
                jsr     dk_on
                puls    a
                jsr     dk_seek
                bcs     wt_x
                jsr     dk_turns
                bcs     wt_x
                lda     #1
                sta     dk_wr
                ldx     ,s
        ifdef   DRAGON
                ldb     #FDC_WRTRACK    ; by the driver's dx_go (Y unused:
                tst     dk_side         ;   the index pulse ends the command)
                beq     wt_s
                orb     #FDC_SIDE1
wt_s            jsr     dx_go
        else
                ldy     2,s
                pshs    cc,dp
                orcc    #CC_I|CC_F
                lda     #$FF
                tfr     a,dp
                lda     #FDC_WRTRACK
                sta     <FDP_CMD
                ldb     ,x+
                jsr     dk_settle
wt_l            lda     <FDP_CMD        ; 4  until the index pulse ends it
                bita    #FDS_DRQ        ; 2
                beq     wt_n            ; 3
                stb     <FDP_DAT        ; 4
                ldb     ,x+             ; 6
                leay    -1,y            ; 5
                bne     wt_l            ; 3
                bra     wt_d
wt_n            lsra
                bcs     wt_l
wt_d            puls    cc,dp
                jsr     dk_wait
                sta     dk_st
                jsr     dk_status
        endc
wt_x            bcs     wt_e
                puls    x,y,u
                ldx     #0
                andcc   #~CC_C
                rts
wt_e            leas    2,s             ; (X: the error)
                puls    y,u
                orcc    #CC_C
                rts
mod_end
