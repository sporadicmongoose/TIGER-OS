; boot.asm - CoCo GEOS boot loader (track 34)
;
; Disk BASIC 1.1's DOS command loads this track at $2600 and runs it after
; the "OS" signature (confirmed in Phase 0). It then:
;
;   1. shows "GEOS BOOT" centred on the 32x16 text screen, in homage to
;      OS-9's "OS9 BOOT", with a dot for each track it loads centred
;      underneath
;   2. checks its own track arrived whole (checksum)
;   3. reads the Kernal image sector by sector with Disk BASIC's DSKCON
;      into a buffer in low RAM, and copies each sector into place at
;      $9800 with the SAM briefly in all-RAM mode (the ROM still runs
;      DSKCON between sectors, so the ROM must stay mapped while reading)
;   4. checks the Kernal's checksum, switches to all-RAM mode for good and
;      jumps to the Kernal's cold-start entry
;
; The boot descriptor at offset 4 is filled in by tools/mkdsk.py.

                pragma  6809
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"

; Disk BASIC disk I/O (DSKCON) and its parameter block in the direct page
DSKCON          equ     $C004           ; holds the address of DSKCON
DCOPC           equ     $EA             ; operation: 2 = read sector
DCDRV           equ     $EB             ; drive
DCTRK           equ     $EC             ; track
DSEC            equ     $ED             ; sector (1-18)
DCBPT           equ     $EE             ; buffer address (16-bit)
DCSTA           equ     $F0             ; status, 0 = OK

SECBUF          equ     $0E00           ; one-sector buffer in low RAM
TXT             equ     SCREEN          ; BASIC's 32x16 text screen
TITLE_ROW       equ     7               ; "GEOS BOOT" at columns 11-19
DOTS_ROW        equ     9
MSG_ROW         equ     11
RETRIES         equ     3

                org     BOOT_LOAD
                fcc     "OS"
                bra     start

; Boot descriptor (big-endian), written by mkdsk.py
d_track         fcb     0               ; first Kernal sector: track
d_sector        fcb     0               ;                      sector (1-18)
d_count         fdb     0               ; number of 256-byte sectors
d_load          fdb     0               ; load address
d_entry         fdb     0               ; cold-start entry
d_csum          fdb     0               ; 16-bit sum of all count*256 bytes

; Loader variables (kept in the boot track: BASIC's own direct-page and
; low-memory variables must survive while DSKCON is in use)
v_trk           fcb     0
v_sec           fcb     0
v_left          fdb     0
v_dest          fdb     0
v_end           fdb     0
v_tries         fcb     0
v_col           fcb     0

;----------------------------------------------------------------------
start           sta     SAM_V0C         ; make sure we are in text mode
                sta     SAM_V1C
                sta     SAM_V2C
                lda     PIA1_DB
                anda    #$07
                sta     PIA1_DB
                ldx     #TXT            ; clear the text screen
                ldd     #$6060
cls             std     ,x++
                cmpx    #TXT+512
                blo     cls
                leax    s_boot,pcr      ; "GEOS BOOT", centred
                ldu     #TXT+TITLE_ROW*32+11
                lbsr    tprint

                ; whole boot track present? (before any variable is written)
                ldx     #BOOT_LOAD
                ldu     #0
bck             ldb     ,x+
                clra
                leau    d,u
                cmpx    #BOOT_END-2
                blo     bck
                cmpu    BOOT_END-2
                beq     load
                leax    s_bootbad,pcr
                lbra    fail

;----------------------------------------------------------------------
; Load the Kernal
;----------------------------------------------------------------------
load            ldd     d_count,pcr     ; dots = tracks touched = (count-1)/18+1
                subd    #1
                lda     #32             ; first dot column = (32 - dots) / 2
dcount          deca
                subb    #18
                bcc     dcount
                lsra
                sta     v_col,pcr
                lda     d_track,pcr
                sta     v_trk,pcr
                lda     d_sector,pcr
                sta     v_sec,pcr
                ldd     d_count,pcr
                std     v_left,pcr
                ldd     d_load,pcr
                std     v_dest,pcr

next            ldd     v_left,pcr
                lbeq    loaded
                lda     #RETRIES
                sta     v_tries,pcr
retry           lda     #2              ; read sector
                sta     >DCOPC
                clr     >DCDRV
                lda     v_trk,pcr
                sta     >DCTRK
                lda     v_sec,pcr
                sta     >DSEC
                ldx     #SECBUF
                stx     >DCBPT
                jsr     [DSKCON]
                tst     >DCSTA
                beq     got
                dec     v_tries,pcr
                bne     retry
                leax    s_readerr,pcr
                lbra    fail

got             pshs    cc              ; copy into place with ROMs out
                orcc    #CC_I|CC_F
                sta     SAM_TYS
                ldx     #SECBUF
                ldy     v_dest,pcr
copy            ldd     ,x++
                std     ,y++
                cmpx    #SECBUF+256
                blo     copy
                sty     v_dest,pcr
                sta     SAM_TYC
                puls    cc

                inc     v_sec,pcr       ; next sector, next track
                lda     v_sec,pcr
                cmpa    #19
                blo     counted
                lda     #1
                sta     v_sec,pcr
                inc     v_trk,pcr
                lbsr    dot
counted         ldd     v_left,pcr
                subd    #1
                std     v_left,pcr
                lbra    next

;----------------------------------------------------------------------
; Verify and start the Kernal
;----------------------------------------------------------------------
loaded          lbsr    dot
                orcc    #CC_I|CC_F      ; BASIC's interrupt handlers go away now
                sta     SAM_TYS
                clr     DSKREG          ; drive motor off
                ldd     d_load,pcr
                adda    d_count+1,pcr   ; end = load + count * 256
                std     v_end,pcr
                ldx     d_load,pcr
                ldu     #0
kck             cmpx    #BUS_HOLE       ; skip $BFE0-$BFFF: not readable RAM
                bne     kck_b
                ldx     #BUS_HOLE_END
kck_b           ldb     ,x+
                clra
                leau    d,u
                cmpx    v_end,pcr
                blo     kck
                cmpu    d_csum,pcr
                beq     go
                leax    s_kernbad,pcr
                bra     fail
go              jmp     [d_entry,pcr]

;----------------------------------------------------------------------
; fail: X = message; print it centred below the dots and stop
;----------------------------------------------------------------------
fail            tfr     x,y             ; centre it: column = (32 - length) / 2
                clrb
fl_len          tst     ,y+
                beq     fl_go
                incb
                bra     fl_len
fl_go           negb
                addb    #32
                lsrb
                ldu     #TXT+MSG_ROW*32
                leau    b,u
                lbsr    tprint
hang            bra     hang

; dot: print "." at v_col on the dots row
dot             pshs    d,u
                ldu     #TXT+DOTS_ROW*32
                ldb     v_col,pcr
                leau    b,u
                lda     #'.+$40
                sta     ,u
                inc     v_col,pcr
                puls    d,u,pc

; tprint: X = zero-terminated string, U = text screen address
tprint          lda     ,x+
                beq     tp_done
                cmpa    #$40            ; VDG: $40-$7F dark on green;
                bhs     tp_put          ; space, digits, punctuation +$40
                adda    #$40
tp_put          sta     ,u+
                bra     tprint
tp_done         rts

s_boot          fcn     "GEOS BOOT"
s_bootbad       fcn     "BOOT TRACK DAMAGED"
s_readerr       fcn     "DISK READ ERROR"
s_kernbad       fcn     "KERNAL CHECKSUM BAD"

; (mkdsk.py checks that the loader fits the track)
