; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; snd_c3.asm - the Sound Library's driver for a Color Computer 3's own
; sound (0.606; 2026-11-12; 2026-12-20 in the background): the same three
; square voices as snd_soft.asm, made by "GIME Sound" (drivers/sound3.asm)
; from the GIME timer's FIRQ while the program runs.
;
; The driver loads GIME Sound into pool pages when it opens (not there,
; or no room: the device is not found, and the library takes the CoCo's
; DAC in software instead) and lets it go when it closes. A note sounds as
; soon as it is given and goes on until it is let go (SNF_BACKGND, as a
; sound cartridge's); a song started by SN_BGPLAY plays by itself, a 60th
; at a time from the FIRQ (c3_step), until it ends or SN_QUIET. SN_RUN and
; SN_PLAY still wait, as before, at the old rate (8860 samples a second).
; Speech (the Speech Library, its own loop) holds the background sound
; while it speaks.
;----------------------------------------------------------------------
C3_MD_N         equ     3               ; GIME Sound's routines
C3_H            equ     0               ; (kernal/modstub.asm's descriptor)
C3_N            equ     1
C3_NAME         equ     2
C3_VEC          equ     4

c3_drv          fcb     3
                fcb     SNF_SPEECH|SNF_BACKGND|SNF_BGSONG
                lbra    c3_find
                lbra    c3_open
                lbra    c3_close
                lbra    c3_note
                lbra    c3_quiet
                lbra    c3_run
                lbra    c3_say
                lbra    soft_stat
                lbra    soft_none
                lbra    soft_none
                lbra    c3_bg           ; DV_BG (SNF_BGSONG drivers)

; a CoCo 3 only
c3_find         lda     mmuKind
                cmpa    #2
                lbeq    soft_ok
                orcc    #1
                rts

; DV_OPEN: the DAC as the CoCo's own driver opens it; GIME Sound loaded
; and told where the library's step is (its block: the window's now, if
; the library runs in it). Carry set: GIME Sound could not be loaded, or
; (2026-12-27) there is no hard drive: a system on floppies is for
; recovery, and their transfers hold the FIRQ, so sound is the program's
; own there, as on a Color Computer 2
c3_open         bsr     c3_hd
                bcs     c3o_x
                lbsr    dac_open
                leax    c3_ed,pcr
                lda     C3_H,x
                cmpa    #$FF
                bne     c3o_i
                lda     #C3_MD_N
                sta     C3_N,x
                leay    c3_name,pcr
                sty     C3_NAME,x
                ldy     #r0             ; (the caller's r0-r15 kept: the
                ldb     #16             ;   read uses some)
c3o_s           ldu     ,y++
                pshs    u
                decb
                bne     c3o_s
                stx     mdl_d
                jsr     md_load
                ldy     #r0+32
                ldb     #16
c3o_r           puls    u
                stu     ,--y
                decb
                bne     c3o_r
                bcs     c3o_x
c3o_i           clra                    ; the library's block, if it is in
                leax    c3_step,pcr     ;   the window
                cmpx    #WIN_ADDR
                blo     c3o_b
                cmpx    #WIN_ADDR+$2000
                bhs     c3o_b
                lda     win3
c3o_b           jsr     [c3_ed+C3_VEC,pcr]
                stx     c3_bp,pcr
                andcc   #$FE
c3o_x           rts

; c3_hd: carry clear if a disk in the I/O manager's device table is a hard
; drive: not a floppy's or a RAM disk's driver, and over 2 MB where its
; size is known (8192 sectors)
c3_hd           lda     devTab
                beq     c3h_no
                ldb     #DTH_SIZE
                tfr     d,x
                ldb     #DEV_MAX
c3h_l           pshs    b
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     c3h_n
                lda     DE_DRV,x
                beq     c3h_n           ; (DVK_FLOPPY)
                cmpa    #DVK_PSG
                bhs     c3h_n
                lda     DE_TOT,x
                bne     c3h_y
                ldd     DE_TOT+1,x
                beq     c3h_y           ; (not read yet: by its kind)
                cmpd    #8192
                bhi     c3h_y
c3h_n           puls    b
                leax    DEV_SIZE,x
                decb
                bne     c3h_l
c3h_no          orcc    #1
                rts
c3h_y           puls    b
                andcc   #$FE
                rts

; DV_CLOSE: quiet, GIME Sound let go, the CoCo's sound as it was
c3_close        clr     sm_bg,pcr
                bsr     c3_stop
                leax    c3_ed,pcr
                jsr     md_free
                ldd     #0
                std     c3_bp,pcr
                lbra    soft_close
c3_stop         lda     c3_ed+C3_H,pcr
                cmpa    #$FF
                beq     c3s_x
                jsr     [c3_ed+C3_VEC+4,pcr]
c3s_x           rts

; DV_NOTE, DV_QUIET: as the CoCo's own, then the steps to GIME Sound
c3_note         lbsr    soft_note
                bra     c3_upd
c3_quiet        lbsr    soft_quiet
; c3_upd: the steps to GIME Sound (it starts, or stops with nothing to
; sound); B's bit 1 while c3_run plays at the old rate
c3_upd          pshs    d,x
                lda     c3_ed+C3_H,pcr
                cmpa    #$FF
                beq     c3u_x
                leax    sf_inc,pcr
                ldb     sm_bg,pcr
                orb     c3_fast,pcr
                jsr     [c3_ed+C3_VEC+2,pcr]
c3u_x           puls    d,x
                andcc   #$FE
                rts

; DV_BG (SN_BGPLAY, the song set up): played from here on by c3_step
c3_bg           lda     #1
                sta     sm_bg,pcr
                bra     c3_upd

; c3_step: GIME Sound's FIRQ, a 60th on (the library in the window, the
; Kernal's direct page): the background song a 60th on, the steps back
c3_step         tst     sm_bg,pcr
                beq     c3_upd
                lbsr    sp_tick
                bcc     c3_upd
                clr     sm_bg,pcr       ; (it has ended)
                lbsr    sp_quiet
                bra     c3_upd

; DV_SAY: GIME Sound held while the Speech Library speaks
c3_say          bsr     c3_stop
                lbsr    dac_say
                pshs    cc
                bsr     c3_upd
                puls    cc,pc

; DV_RUN (SN_RUN, SN_PLAY): at the old rate, sm_tick each VSYNC (the
; library busy: GIME Sound makes only the samples meanwhile)
c3_run          lda     #2
                sta     c3_fast,pcr
                bsr     c3_upd
                andcc   #~CC_F          ; (the samples)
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
                bsr     c3_upd
                bra     c3r_l
c3r_x           pshs    cc
                clr     c3_fast,pcr
                bsr     c3_upd
                puls    cc,pc

c3_ed           fcb     $FF,C3_MD_N     ; GIME Sound's descriptor
                fdb     0
                zmb     2*C3_MD_N
c3_name         fcn     "GIME Sound"
c3_bp           fdb     0               ; its "library busy" byte (0: none)
c3_fast         fcb     0               ; 2 while c3_run plays
