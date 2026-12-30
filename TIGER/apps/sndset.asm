; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndset.asm - the Sound panel of System Settings (0.606;
; 2026-11-12: drivers for each sound device, "make sure it's
; interchangeable"): which device the Sound Library plays on. The
; Speech/Sound Cartridge answers when asked, so TIGER finds it (else the
; CoCo's own sound); the Orchestra-90 and the Games Master Cartridge
; cannot be asked, so the user says when one is there, and for the Games
; Master its Multi-Pak slot (it shares the floppy controller's
; addresses). (0.612) TIGER's own voice too: male or female, a speed. The
; values live in the Kernal (sndCfg) and in TIGER Prefs (42-45). (2026-12-30)
; The master volume, "Off" the mute: it shares two of those bytes with the voice
; (drivers/sndvol.inc), so the page works on a copy that has each apart. A desk accessory kept as a SYSTEM file, drawn and run by the
; Panels module. (2026-12-30) What is under "Play on:" is the device's own:
; its full part (drivers/sndfull.asm, "Sound.SSC"...) gives its settings, its name
; and its status, as Display's driver does.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "panels.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "driver.inc"
                include "soundlib.inc"
                include "aksyms.inc"    ; sn_desc, md_go, md_free

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     T_SIZE          ; the page's table, put together here
mod_name        fcs     "Sound"

                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        lbsr    m_opt
                leax    t_play,pcr      ; the page's own question first
                leay    m_tab,pcr
                ldb     #T_PLAY
ds_c            lda     ,x+
                sta     ,y+
                decb
                bne     ds_c
                leax    m_blk,pcr
                stx     m_tab,pcr
                leay    m_nam,pcr       ; (the pages' names, from pn_par)
                leax    pn_par,pcr
                pshs    x
                tfr     y,d
                subd    ,s++
                std     pn_nm,pcr
                lbsr    m_dev
                lbsr    m_fill          ; the device's after it
                leax    m_tab,pcr
                bcc     ds_1
                ldx     #0              ; (none: said why)
ds_1            leau    pn_par,pcr
                jsr     UICall
                fcb     PE_RUN
                bcc     ds_x
                leay    s_title,pcr     ; Panels could not be loaded: said so
                jsr     ErrorBox
                jmp     RstrAppl
ds_x            rts

; the panel's routine: A = the setting put into effect. The device changed:
; the page is another's (m_ask: include/panels.inc)
m_apply         pshs    a
                lbsr    m_put
                puls    a
                cmpa    #SNP_SLOT       ; (its status has it)
                beq     map_a
                tsta
                bne     map_x
                bsr     m_dev
                cmpa    m_shown,pcr
                beq     map_x
                lbsr    m_fill
                bcs     map_x           ; (no room: as it was, tried again next)
map_a           inc     m_ask,pcr
map_x           rts

; -> A = the device the page is about, 1-4: the one chosen; "found by TIGER":
; the one the Sound Library finds. The library as it was: read in here, it
; goes again; a program's stays, with what it has open
m_dev           lda     m_blk,pcr
                bne     mdv_x
                lda     m_auto,pcr
                bne     mdv_x
                lda     sn_desc         ; (its handle: $FF not loaded)
                pshs    a
                ldx     #diskBlkBuf
                SOUND   SN_CAPS
                bcs     mdv_n
                lda     diskBlkBuf+SC_DEV
                sta     m_auto,pcr
mdv_n           puls    a
                inca
                bne     mdv_a
                SOUND   SN_CLOSE
mdv_a           lda     m_auto,pcr
                bne     mdv_x
                lda     #4              ; (no room to look: the computer's)
mdv_x           rts
m_auto          fcb     0               ; what it found (0: not asked yet)
m_shown         fcb     0               ; the device whose page it is

; m_fill: device A's settings into the table, its pages' names. Carry: no
m_fill          pshs    a
                bsr     m_card
                lda     #DRX_FEATURES
                ldx     #diskBlkBuf
                bsr     m_full
                puls    a
                bcs     mdv_x
                sta     m_shown,pcr
                ldx     #diskBlkBuf+4   ; (past the block's place)
                pshs    y
                leay    m_tab+T_PLAY,pcr
mfl_1           lda     ,x+
                sta     ,y+
                cmpx    ,s
                blo     mfl_1
                leas    2,s
                leay    m_nam,pcr
                ldb     #T_NAM
mfl_2           lda     ,x+
                sta     ,y+
                decb
                bne     mfl_2
                andcc   #$FE
                rts

; U = the card of device A (1-4)
m_card          leau    c_1,pcr
                deca
                beq     mdv_x
                leau    c_2,pcr
                deca
                beq     mdv_x
                leau    c_3,pcr
                deca
                beq     mdv_x
                leau    c_4,pcr
                rts

; d_ask: what the panel engine asks the device about itself (include/
; panels.inc): A = DRX_INFO or DRX_STATUS, X = a buffer of 256 bytes
m_ask           fcb     0
d_ask           pshs    a
                lda     m_shown,pcr
                bsr     m_card
                puls    a
; the full part's routine A, X = a buffer of 256 bytes, U = the card. X, Y its,
; carry set: X the error. In the pool for the call, and out again
m_full          leay    DRC_NAME,u
                sty     d_desc+2,pcr
                tfr     a,b
                lslb
                ldy     #256
                exg     d,y             ; (D = the size; the routine's place: Y's)
                bsr     da_go
                pshs    cc,x,y
                leax    d_desc,pcr
                jsr     md_free
                puls    cc,x,y,pc
da_go           pshs    d,x,y,u         ; (as md_go wants them, over our return)
                leax    d_desc,pcr
                tfr     y,d
                jmp     md_go
D_N             equ     DRX_CLASS
d_desc          fcb     $FF,D_N
                fdb     0
                zmb     2*D_N
c_1             DRIVER_CARD MC_SOUND,1,DRM_CC2+DRM_CC3+DRM_DRAGON,0,DRB_CART
                fcn     "Sound.SSC"
c_2             DRIVER_CARD MC_SOUND,2,DRM_CC2+DRM_CC3+DRM_DRAGON,DRF_WAITS,DRB_CART
                fcn     "Sound.O90"
c_3             DRIVER_CARD MC_SOUND,3,DRM_CC2+DRM_CC3+DRM_DRAGON,0,DRB_CART
                fcn     "Sound.GMC"
c_4             DRIVER_CARD MC_SOUND,4,DRM_CC2+DRM_CC3+DRM_DRAGON,0,DRB_BUILTIN
                fcn     "Sound.Computer"

; a setting changed: the copy's to sndCfg, heard from the next sound on. The
; packed bytes not as they were left here: Cancel has put the old ones back
m_put           ldd     m_blk+2,pcr
                cmpd    m_was,pcr
                bne     ma_un
                lda     m_lev,pcr       ; the volume's radio button: 0 off (the
                bne     ma_on           ;   volume kept), 1-5 as loud as they say
                lda     m_blk+2,pcr
                ora     #$80
                sta     m_blk+2,pcr
                bra     ma_v
ma_on           clr     m_blk+2,pcr
                cmpa    m_lwas,pcr      ; (not touched: a volume between two of
                beq     ma_v            ;   them stays as it is)
                sta     m_lwas,pcr
                leax    m_levs-1,pcr
                ldb     a,x
                stb     m_blk+3,pcr
ma_v            lda     m_blk+2,pcr
                anda    #$80
                ora     m_voi,pcr
                sta     m_blk+2,pcr
                lda     m_blk+3,pcr
                anda    #$FC
                ora     m_spd,pcr
                sta     m_blk+3,pcr
                bra     ma_put
ma_un           lbsr    m_unp
ma_put          ldd     m_blk+2,pcr
                std     m_was,pcr
                std     sndCfg+2
                ldd     m_blk,pcr
                std     sndCfg
                rts
; the packed bytes apart: the voice, its speed, the volume's button
m_unp           lda     m_blk+2,pcr
                anda    #1
                sta     m_voi,pcr
                ldb     m_blk+3,pcr
                tfr     b,a
                anda    #3
                sta     m_spd,pcr
                lda     #5              ; the loudest it reaches (63 less it,
                leax    m_levs+4,pcr    ;   x 4: the smaller the louder)
                andb    #$FC
mu_l            cmpb    ,x
                bls     mu_1
                leax    -1,x
                deca
                cmpa    #1
                bne     mu_l
mu_1            sta     m_lwas,pcr
                tst     m_blk+2,pcr
                bpl     mu_2
                clra
mu_2            cmpb    #$FC            ; (volume 0: off too)
                blo     mu_3
                clra
mu_3            sta     m_lev,pcr
                rts
m_levs          fcb     4*40,4*30,4*20,4*10,0   ; volumes 23, 33, 43, 53, 63
m_blk           fdb     0,0             ; sndCfg's four bytes
m_voi           fcb     0               ; 4: the voice
m_spd           fcb     0               ; 5: its speed
m_lev           fcb     0               ; 6: the volume's button
m_lwas          fcb     0               ; the button its volume is
m_was           fdb     0               ; the packed bytes as this page left them
; the settings as they are (2026-12-28: a system that had "Ad-hoc", 5, chosen: the
; computer's own)
m_opt           lda     sndCfg
                cmpa    #5
                blo     mo_1
                lda     #4
                sta     sndCfg
mo_1            ldd     sndCfg
                std     m_blk,pcr
                ldd     sndCfg+2
                std     m_blk+2,pcr
                std     m_was,pcr
                lbra    m_unp

; the page's own question, the first of its table
t_play          fdb     0               ; (m_blk)
                fcb     42,4
                fcb     ST_DROP,SNP_DEV
                fcn     "Play on:"
                fcb     5
                fcn     "found by TIGER"
                fcn     "Speech/Sound"
                fcn     "Orchestra-90"
                fcn     "Games Master"
                fcn     "built in: beeps"
T_PLAY          equ     *-t_play
T_NAM           equ     24              ; the names of three pages
T_DRV           equ     160             ; a device's settings

s_title         fcn     "Sound"
s_err1          fcn     "The sound device's settings"
s_err2          fcn     "could not be loaded."

                fdb     d_ask-pn_par    ; (a driver's page: include/panels.inc)
                fcc     "DR"
pn_par          fdb     m_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     0               ; (no note before OK)
pn_nm           fdb     0               ; the pages' names: the device's

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
m_tab           equ     mod_end
m_nam           equ     m_tab+T_PLAY+T_DRV
T_SIZE          equ     T_PLAY+T_DRV+T_NAM
