;----------------------------------------------------------------------
; snd_c3.asm - the Sound Library's driver for a CoCo 3's own sound (0.606;
; the user, 2026-11-12: "The Coco 3 will have to have its own software
; driver since it interrupts are handled by the gimme. Three voice sound
; with mouse movement is doable on the Coco 3"): the same three square
; voices as snd_soft.asm, made in the background. The GIME's timer counts
; its 3.58 MHz clock (INIT1's TINS set) and raises a FIRQ every 404 counts
; (8860 a second, snd_soft.asm's rate, so its steps serve unchanged); the
; FIRQ makes one sample (about 140 cycles of the 202 at 1.79 MHz). Interrupts stay on meanwhile, so the 60 a second
; IRQ keeps the keyboard, the mouse and the clock going, and DV_RUN waits
; on the VSYNC count, as for a sound chip, calling sm_tick.
; While it runs: FIRQ's secondary vector ($010F) is the driver's; INIT0
; has its FIRQ enable set; the GIME's FIRQ sources are the timer alone.
; All put back after (TIGER runs task 0 with TINS clear; INIT0 GIME_INIT0).
;----------------------------------------------------------------------
GIME_INIT1      equ     $FF91           ; bit 5 TINS (the timer's clock)
GIME_FIRQEN     equ     $FF93           ; FIRQ sources (bit 5 the timer); a
                                        ;   read answers (clears) them
GIME_TMRH       equ     $FF94           ; the timer (12 bits; the MSB's
GIME_TMRL       equ     $FF95           ;   write starts it)
C3_COUNT        equ     404             ; 3579545 / 404 = 8860 a second

c3_drv          fcb     3
                fcb     SNF_SOFT|SNF_SPEECH
                lbra    c3_find
                lbra    dac_open
                lbra    soft_close
                lbra    soft_note
                lbra    soft_quiet
                lbra    c3_run
                lbra    dac_say         ; (the Speech Library slows the CoCo 3)
                lbra    soft_stat
                lbra    soft_none

; a CoCo 3 only
c3_find         lda     mmuKind
                cmpa    #2
                lbeq    soft_ok
                orcc    #1
                rts

; the FIRQ: one sample (its state found through U, the steps snd_soft.asm's
; soft_note keeps: the phases here)
c3_firq         pshs    d,u
                lda     GIME_FIRQEN     ; (answered)
                leau    c3_v,pcr
                ldd     ,u
                addd    2,u
                std     ,u
                anda    #$80
                lsra
                sta     12,u
                ldd     4,u
                addd    6,u
                std     4,u
                anda    #$80
                lsra
                adda    12,u
                sta     12,u
                ldd     8,u
                addd    10,u
                std     8,u
                anda    #$80
                lsra
                adda    12,u
                sta     $FF20
                puls    d,u
                rti

; c3_copy: the steps in (a silent voice's phase 0), between samples
c3_copy         leax    sf_inc,pcr
                leau    c3_v,pcr
                ldb     #3
c3c_l           ldy     ,x++
                pshs    cc
                orcc    #CC_F
                sty     2,u
                bne     c3c_n
                sty     ,u
c3c_n           puls    cc
                leau    4,u
                decb
                bne     c3c_l
                rts

; DV_RUN
c3_run          pshs    cc
                orcc    #CC_I|CC_F
                leau    c3_v,pcr        ; the phases 0
                ldb     #13
c3r_z           clr     ,u+
                decb
                bne     c3r_z
                bsr     c3_copy
                lbsr    snd_on          ; (0.617: heard only while it plays)
                ldx     SV_FIRQ+1       ; the FIRQ's vector: the driver's
                stx     c3_svec,pcr
                leax    c3_firq,pcr
                stx     SV_FIRQ+1
                lda     #$20            ; the timer on the 3.58 MHz clock
                sta     GIME_INIT1      ;   (task 0)
                sta     GIME_FIRQEN     ; its FIRQ, the only one
                lda     #GIME_INIT0|$10 ; FIRQs from the GIME
                sta     MOOH_INIT0
                ldd     #C3_COUNT
                stb     GIME_TMRL
                sta     GIME_TMRH
                lda     GIME_FIRQEN
                puls    cc              ; (as it was: IRQ on)
                andcc   #~CC_F          ; FIRQ on
                ldd     k_ticks
                std     hw_t,pcr
c3r_l           ldd     k_ticks         ; each VSYNC: sm_tick
                cmpd    hw_t,pcr
                beq     c3r_l
                ldd     hw_t,pcr
                addd    #1
                std     hw_t,pcr
                lbsr    sm_tick
                bcs     c3r_x
                bsr     c3_copy
                bra     c3r_l
c3r_x           pshs    cc              ; all as it was
                orcc    #CC_F
                clr     GIME_FIRQEN
                ldd     #0
                stb     GIME_TMRL
                sta     GIME_TMRH
                clr     GIME_INIT1
                lda     #GIME_INIT0
                sta     MOOH_INIT0
                lda     GIME_FIRQEN
                ldx     c3_svec,pcr
                stx     SV_FIRQ+1
                clr     $FF20
                lbsr    snd_off
                puls    cc
                orcc    #CC_F           ; (TIGER keeps FIRQ masked)
                rts

c3_v            rmb     13              ; phase, step x 3; a sample's sum
c3_svec         fdb     0
