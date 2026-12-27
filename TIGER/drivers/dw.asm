; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dw.asm - the DriveWire driver (0.537; a driver file since 0.543): sectors from a
; DriveWire server instead of the floppy controller (2026-11-09:
; a tester's FujiNet; "that way we have a headstart on drivewire").
;
; Put after the Kernal in place of the floppy driver (tools/mkkimg.py): a
; FujiNet (or a DriveWire cable) sits where the controller was, so TIGER's
; drives A-D are the server's drives 0-3. Everything above the sector
; (RBF, the disk cache, swap files, GEOS's block calls) is unchanged: the
; logical sector number is the Kernal's dv_alsn (0.747: 24 bits) and is sent as is,
; so a disk image of any geometry works.
;
;   DW=1  the bit banger: 57,600 bps on the serial I/O port ($FF20 bit 1
;         out, $FF22 bit 0 in), 1-8-N-1, timed in CPU cycles at the
;         CoCo 2's 0.89 MHz; what FujiNet for the CoCo uses (DIP switches:
;         CoCo 2 at 57,600)
;   DW=2  the Becker port ($FF41 status, bit 1 = a byte waiting; $FF42
;         data): emulators (XRoar's -becker) and FPGA CoCos
;
; The protocol (DriveWire 3/4, as the server documents it):
;   read:  -> $D2 (READEX), drive, LSN (3 bytes, high first)
;          <- 256 bytes
;          -> their checksum (the 16-bit sum of the bytes, high first)
;          <- 0, or an error ($F3: checksum, then $F2 REREADEX again)
;   write: -> $57 (WRITE), drive, LSN, 256 bytes, checksum
;          <- 0, or an error ($F3: $77 REWRITE again)
; Interrupts are masked through one sector (about 50 ms by the bit banger:
; the clock loses up to 3 ticks a sector, as the CoCo's own disk did).
;
; The bit banger's timing (written for TIGER from the line rate; tested in
; tools/test_dw.py against a model of the line, cycle by cycle): a bit is
; 15.54 cycles, sent and sampled at 16/15/16/15... A start bit is caught by
; a loop that reads the line every 7 to 10 cycles; the bits are then read
; 18, 34, 49 ... 127 cycles after the read that saw the start, the middle of
; each bit whatever the catch's delay, with 2.5 cycles to spare at each
; side. The sum is taken after the transfer, so nothing slows the loop.
;----------------------------------------------------------------------

                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"

DW_READ         equ     $D2             ; READEX
DW_REREAD       equ     $F2             ; REREADEX
DW_WRITE        equ     $57
DW_REWRITE      equ     $77
DW_ECRC         equ     $F3
DW_EWP          equ     $F2
DW_TRIES        equ     4
DW_TMO          equ     300             ; ~2 s for a server's first byte
BBOUT           equ     $FF20
BBIN            equ     $FF22
        ifdef   DRAGON                  ; (0.669) the Dragon's Becker port,
BECK_ST         equ     $FF49           ;   beside DragonDOS's latch ($FF48)
BECK_DAT        equ     $FF4A
        else
BECK_ST         equ     $FF41
BECK_DAT        equ     $FF42
        endc

                ifdef   DVMOD           ; (0.544) a driver file in System,
                include "module.inc"    ;   loaded at start-up for another
                ifndef  DVORG           ;   drive (apps/drivers.asm): an
DVORG           equ     0               ;   OS-9 module, position-independent
                endc                    ;   (tools/piccheck.py: built at
                org     DVORG           ;   DVORG 0 and $100, the same bytes)
mod_start       fdb     M_SYNC
                fdb     mod_end-mod_start
                fdb     mod_name-mod_start
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dv_exp-mod_start
                fdb     0
                ifeq    DW-1
mod_name        fcs     "DriveWire"
                else
mod_name        fcs     "Becker"
                endc
dv_exp          fdb     dv_head-mod_start
dv_head
                else
                org     DRV_AREA        ; the boot driver: in the driver area
                endc
        ifdef   HDBOOT                  ; (2026-12-26) the server's drive 0 a
dv_head                                 ;   hard drive that starts by itself
        endc
                DRV_HEAD
                fcb     0               ; DV_LIVE (the Kernal's dk_live)
        ifdef   HDBOOT
dv_flags        fcb     DVF_HDA
        else
                fcb     0               ; DV_FLAGS (the server checks sums)
        endc
                ifeq    DW-1
                fcn     "DriveWire"     ; DV_NAME
                else
                fcn     "DriveWire (Becker)"
                endc
        ifdef   HDBOOT
                include "hdboot.inc"
        endc

dk_init
        ifdef   DRAGON                  ; (0.669) the Dragon's keyboard
                leax    kb_dscan,pcr
                stx     kbDrvV
        endc
        ifdef   HDBOOT
                lbsr    hdb_ini
        endc
                clr     dk_wr
                ifeq    DW-1
                lda     PIA1_DA         ; the line idle (mark)
                ora     #2
                sta     PIA1_DA
                endc
                rts

dw_cmd          zmb     5               ; op, drive, LSN (24 bits)
dw_buf          fdb     0
dw_ck           fdb     0               ; the sum out
dw_st           fcb     0               ; the status in
dw_try          fcb     0
dw_k            fcb     0               ; this drive's kind (dwr_op)

; no motors, no heads: the block calls' brackets cost nothing
dk_on
dk_off
hdb_rts         rts

; dk_lim: B = how many tracks curDrive has (its driveType; 0: none), as
; the floppy driver reports it (RBF reads it for double stepping, which
; does not apply here: the LSN goes as it is)
dk_lim          pshs    a,x
                ldb     curDrive
                andb    #3
                ldx     #driveType
                ldb     b,x
                andb    #DRV_TRACKS
                leax    dk_ntrk,pcr
                ldb     b,x
                puls    a,x,pc
dk_ntrk         fcb     0,35,40,80


; WriteTrack: no tracks on a server
k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

; NewDisk: the drive is always there; the server says if it has a disk
k_NewDisk       jsr     dk_stx          ; (jsr: the Kernal, from a module anywhere)
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write. A
; checksum error is tried again (DW_TRIES); anything else comes back.
;----------------------------------------------------------------------
dk_rw
        ifdef   HDBOOT
                lbsr    hdb_chk
                lbcs    hdb_rts
        endc
                tst     dk_wr           ; a write: this drive's cached
                beq     dwr_0           ;   sectors may be stale now
                jsr     xc_wdk
dwr_0           pshs    cc,y,u
                orcc    #CC_I|CC_F
                lda     #DW_TRIES
                sta     dw_try,pcr
                lda     #DW_READ
                tst     dk_wr
                beq     dwr_op
                lda     #DW_WRITE
dwr_op          sta     dw_cmd,pcr
                ldb     curDrive        ; the server's drive: the boot driver,
                andb    #3              ;   the letter (A drive 0); a driver
                ldx     #driveType      ;   file (a kind set: 0.546, the letters
                lda     b,x             ;   moved, a hard drive at C), how many
                anda    #DRV_KIND       ;   drives of its kind come before it
                beq     dwr_dn
                cmpa    #DRK_HD         ; (0.560) a hard drive image on this
                beq     dwr_dn          ;   driver: its letter too (C: drive 2)
                sta     dw_k,pcr
                clra
dwr_c           decb
                bmi     dwr_dk
                pshs    a
                lda     b,x
                anda    #DRV_KIND
                cmpa    dw_k,pcr
                puls    a
                bne     dwr_c
                inca
                bra     dwr_c
dwr_dk          tfr     a,b
dwr_dn
        ifdef   HDBOOT
                clrb                    ; (the server's drive 0, whatever its
        endc                            ;   letter)
                stb     dw_cmd+1,pcr
                lda     dv_alsn         ; the LSN: 24 bits (0.747: the
                sta     dw_cmd+2,pcr    ;   partition's start and the LSN)
                ldd     dv_alsn+1
                std     dw_cmd+3,pcr
                tst     dk_wr
                bne     dwr_w
                ldx     <r4             ; (a read: the sum afterwards)
                stx     dw_buf,pcr
dwr_rd          leax     dw_cmd,pcr         ; -> the command
                ldy     #5
                lbsr    dw_send
                ldx     dw_buf,pcr          ; <- the sector
                ldy     #256
                lbsr    dw_recv
                bcs     dwr_nr
                ldx     dw_buf,pcr          ; -> its sum
                lbsr    dw_sum
                std     dw_ck,pcr
                leax     dw_ck,pcr
                ldy     #2
                lbsr    dw_send
                lbsr    dw_stat         ; <- 0, or an error
                bcc     dwr_ok
                cmpa    #DW_ECRC
                bne     dwr_err
                dec     dw_try,pcr
                beq     dwr_err
                lda     #DW_REREAD
                sta     dw_cmd,pcr
                bra     dwr_rd

dwr_w           ldx     <r4             ; a write: its sum first
                lbsr    dw_sum
                std     dw_ck,pcr
dwr_wr          leax     dw_cmd,pcr         ; -> the command, the sector, the sum
                ldy     #5
                lbsr    dw_send
                ldx     <r4
                ldy     #256
                lbsr    dw_send
                leax     dw_ck,pcr
                ldy     #2
                lbsr    dw_send
                lbsr    dw_stat
                bcc     dwr_ok
                cmpa    #DW_ECRC
                bne     dwr_err
                dec     dw_try,pcr
                beq     dwr_err
                lda     #DW_REWRITE
                sta     dw_cmd,pcr
                bra     dwr_wr

dwr_ok          puls    cc,y,u
                ldx     #0
                andcc   #~CC_C
                rts
dwr_nr          ldx     #DEV_NOT_FOUND  ; the server did not answer
                bra     dwr_x
dwr_err         ldx     #WR_PR_ON       ; the server's error
                cmpa    #DW_EWP
                beq     dwr_x
                ldx     #DEV_NOT_FOUND  ; (no disk in that drive, ...)
                cmpa    #DW_ECRC
                bne     dwr_x
                ldx     #DAT_CHKSUM_ERR
dwr_x           puls    cc,y,u
                orcc    #CC_C
                rts

; <- the status byte: carry set, A = it, unless 0 (carry set, A = 0: none
; came)
dw_stat         leax     dw_st,pcr
                ldy     #1
                lbsr    dw_recv
                bcs     dws_none
                lda     dw_st,pcr
                beq     dws_x
                orcc    #CC_C
dws_x           rts
dws_none        clra
                orcc    #CC_C
                rts

; X = 256 bytes -> D = their 16-bit sum
dw_sum          ldd     #0
                pshs    d
                clr     ,-s
dwm_l           ldb     ,x+
                clra
                addd    1,s
                std     1,s
                dec     ,s
                bne     dwm_l
                leas    1,s
                puls    d,pc

;----------------------------------------------------------------------
; dw_send: X = the bytes, Y = how many (1 or more). dw_recv: X = where,
; Y = how many; carry set if the server stopped answering. Interrupts are
; already off (dk_rw). Both keep U.
;----------------------------------------------------------------------
                ifeq    DW-2
dw_send         lda     ,x+             ; the Becker port: a byte at a time
                sta     BECK_DAT
                leay    -1,y
                bne     dw_send
                rts

dw_recv         pshs    u
                ldu     #0
dwb_w           lda     BECK_ST         ; a byte waiting?
                bita    #2
                bne     dwb_g
                leau    -1,u            ; (65536 tries: ~1 s)
                cmpu    #0
                bne     dwb_w
                puls    u
                orcc    #CC_C
                rts
dwb_g           lda     BECK_DAT
                sta     ,x+
                ldu     #0
                leay    -1,y
                bne     dwb_w
                puls    u
                andcc   #~CC_C
                rts
                endc

                ifeq    DW-1
; the bit banger, out: a byte is the start bit, d0-d7 and the stop bit, a
; write to BBOUT each, bit 1 the line. B holds the byte shifted so its next
; bit is in bit 1. Cycles between the writes: 16, 15, 16, 15 ...
dw_send         pshs    dp
                lda     #$FF
                tfr     a,dp
                setdp   $FF
                ldb     <PIA1_CB&$FF    ; the sound off (the DAC is the line)
                andb    #$F7
                stb     <PIA1_CB&$FF
dbs_next        ldb     ,x+             ; 6
                lslb                    ; 2  the start bit (0) into bit 1,
                rolb                    ; 2    d0 into bit 2, d7 into bit 0
                lda     #4              ; 2  pairs of bits
dbs_pair        stb     <BBOUT&$FF      ; 4  start, d1, d3, d5
                rorb                    ; 2
                lbrn    *               ; 5
                brn     *               ; 3
                nop                     ; 2  (16)
                stb     <BBOUT&$FF      ; 4  d0, d2, d4, d6
                rorb                    ; 2
                nop                     ; 2
                nop                     ; 2
                deca                    ; 2
                bne     dbs_pair        ; 3  (15)
                stb     <BBOUT&$FF      ; 4  d7
                ldb     #2              ; 2  the mark
                leay    -1,y            ; 5
                lbrn    *               ; 5  (16)
                stb     <BBOUT&$FF      ; 4  the stop bit, then the line
                cmpy    #0              ; 5    idles until the next byte
                bne     dbs_next        ; 3
                ldb     <PIA1_CB&$FF
                orb     #8
                stb     <PIA1_CB&$FF
                puls    dp,pc
                setdp   0

; the bit banger, in. The catch reads BBIN every 7-10 cycles; B = 1 tests
; the line. From the read that saw the start (R), a byte's bits are read at
; R+18, 34, 49, 65, 80, 96, 111 and 127 (B gathers them from the top), it
; is stored by R+138 and the catch reads again at R+145, inside the stop
; bit and before the next start (R+145 at the earliest, after the read).
dw_recv         pshs    dp,u
                lda     #$FF
                tfr     a,dp
                setdp   $FF
                tfr     x,u
                ldx     #DW_TMO         ; the timeout: X x 256 rounds of the
                ldb     #1              ;   catch (26 cycles: ~2 s)
                lda     #$FF
                bra     dbr_w
dbr_b           lbrn    *               ; R+4: 5
                brn     *               ; 3
                brn     *               ; 3  R+15
                lda     <BBIN&$FF       ; R+18  d0
                lsra
                rorb
                lbrn    *               ; 5
                brn     *               ; 3  (8)
                lda     <BBIN&$FF       ; R+34  d1
                lsra
                rorb
                lbrn    *               ; 5
                nop                     ; 2  (7)
                lda     <BBIN&$FF       ; R+49  d2
                lsra
                rorb
                lbrn    *
                brn     *               ; (8)
                lda     <BBIN&$FF       ; R+65  d3
                lsra
                rorb
                lbrn    *
                nop                     ; (7)
                lda     <BBIN&$FF       ; R+80  d4
                lsra
                rorb
                lbrn    *
                brn     *               ; (8)
                lda     <BBIN&$FF       ; R+96  d5
                lsra
                rorb
                lbrn    *
                nop                     ; (7)
                lda     <BBIN&$FF       ; R+111 d6
                lsra
                rorb
                leay    -1,y            ; 5  the last byte?
                beq     dbr_l           ; 3  (8)
                lda     <BBIN&$FF       ; R+127 d7
                lsra
                rorb
                stb     ,u+             ; R+138
                ldb     #1              ; R+140
                lda     #$FF            ; R+142: the rounds again; the catch
                                        ;   reads at R+145, still before the
                                        ;   next start can come
dbr_w           bitb    <BBIN&$FF       ; the catch
                beq     dbr_b
                bitb    <BBIN&$FF       ; 7
                beq     dbr_b
                suba    #1              ;   (A: the rounds)
                bitb    <BBIN&$FF       ; 9
                beq     dbr_b
                bcc     dbr_w           ; 10
                bitb    <BBIN&$FF       ; (every 256 rounds)
                beq     dbr_b
                leax    -1,x
                bne     dbr_w
                puls    dp,u
                orcc    #CC_C
                rts
dbr_l           lda     <BBIN&$FF       ; R+127 d7 of the last byte
                lsra
                rorb
                stb     ,u+
                puls    dp,u
                andcc   #~CC_C
                rts
                setdp   0
                endc

        ifdef   DRAGON
                include "dgkbd.inc"
        endc
dv_end          equ     *
                ifdef   DVMOD
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
                endc
