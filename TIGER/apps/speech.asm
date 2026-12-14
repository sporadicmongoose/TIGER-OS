; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; speech.asm - the Speech Library (0.612; 2026-11-13): TIGER's own software voice, so that SN_SAY
; speaks on every sound device, not only the Speech/Sound Cartridge. An
; as-needed library answering to the Kernal (UICall $E0, kernal/files.asm
; ps_desc), called by the Sound Library's software drivers; let go at
; EnterDeskTop and when a desk accessory ends.
;
;   UICall SP_SAY ($E0): r0 = text (ASCII, 0 at the end); A = the output:
;   0 the CoCo's DAC ($FF20; a CoCo 3 is slowed while it speaks), 1 the
;   Orchestra-90 (both sides); B = the voice: bit 0 female, bits 1-2 the
;   speed (0 normal, 1 slower, 2 faster). Spoken; a key or a button pressed
;   (not one held at the start) stops it: A = 1 then, else 0.
;
; How (tools/mkspeech.py is the model, step for step; tools/test_speech.py
; checks this against it, sample for sample):
;  1. the text to phonemes, a word at a time, by TIGER's own spelling rules
;     (speech/rules.txt, packed in speech_tab.inc): at each letter the first
;     rule of its letter whose match and both sides fit;
;  2. each phoneme's segments to frames of 10 ms (formants, levels, how it
;     is excited), gliding into each other, kept in a ring of 64 as they
;     are made, a few frames ahead of the sound;
;  3. the sound: three sine oscillators at the three formants, read through
;     loudness tables and summed into the DAC, 76 cycles a sample (11775 a
;     second); a voiced frame resets their phases each pitch period (the
;     buzz) and steps the loudness down in six slices of it; a hiss resets
;     them at random moments.
; Interrupts are off while it speaks (the pointer rests); the 60ths gone by
; are counted from the PIA and given to the Kernal after (AddTicks). The
; direct page is the library's own page meanwhile (D_ below).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"            ; (0.698) mm_alloc, mm_rel

; the direct page while it speaks
D_P1            equ     0               ; the oscillators' phases (16, 8, 8)
D_P2            equ     2
D_P3            equ     3
D_CNT           equ     4               ; samples left in the burst
D_FRM           equ     5               ; samples left in the frame (signed)
D_LAST          equ     7               ; the last burst's (16 bits)
D_STAT          equ     9               ; inside a period (1) or not (0)
D_REM           equ     10              ; a mixed period's rest
D_SL            equ     11              ; the slice of a voiced period
D_MODE          equ     12              ; the frame's: V U M S
D_L1            equ     13              ; its levels
D_L2            equ     14
D_L3            equ     15
D_PER           equ     16              ; its pitch period, samples
D_RNG           equ     17              ; the hiss's random number
D_FI            equ     18              ; the next frame to sound (16)
D_G             equ     20              ; frames made (16)
D_PI            equ     22              ; the next phoneme (address)
D_SEG           equ     24              ; the next segment (address)
D_SEGN          equ     26              ; segments left in its phoneme
D_A0            equ     27              ; the last segment made: its frames
D_A1            equ     29              ;   (from, to; 16 each)
D_PS            equ     31              ;   and itself (0: none yet)
D_DONE          equ     33              ; no more segments
D_PT0           equ     34              ; the voice: its pitch period (64 us)
D_FSC           equ     35              ;   its formants' scale (64ths)
D_SPD           equ     36              ;   the lengths' (64ths)
D_TICK          equ     37              ; 60ths gone by (16)
D_ARM           equ     39              ; all keys up seen: a press counts
D_STOP          equ     40              ; stopped by a press
D_TBH           equ     41              ; the tables' first page
D_RING          equ     42              ; the frames' ring (address)
D_PB            equ     44              ; the phonemes (address)
D_TXT           equ     46              ; the text, the next character
D_TU            equ     48              ; the three tables (address + 128)
D_TX            equ     50
D_TY            equ     52
D_SV            equ     54              ; the stack at the start (16)
D_OUT           equ     56              ; the output (A)
D_WB            equ     58              ; the word's buffer (address)
D_WL            equ     60              ; its length
D_WS            equ     61              ; where its phonemes start (address)
D_PE            equ     63              ; the next phoneme's place (address)
D_TMP           equ     65              ; working: 8 bytes
D_I0            equ     73              ; a glide: its first frame (16)
D_N             equ     75              ;   its frames
D_PP            equ     76              ;   the frame byte (0-5)
D_V0            equ     77              ;   from
D_DD            equ     78              ;   |the difference| (16)
D_SG            equ     80              ;   its sign (1, $FF)
D_ACC           equ     81              ;   (16)
D_CV            equ     83              ;   the value now
D_D             equ     84              ; a segment's frames
D_TF            equ     85              ; its formants (3)
D_B             equ     88              ; its first frame (16)
D_OUTN          equ     90              ; a glide: frames out (before)
D_INN           equ     91              ;   and in (after)
D_FSK           equ     92              ; formants not glided
D_LSK           equ     93              ; levels not glided
D_MORE          equ     94              ; text left after this part
D_CC            equ     95              ; the caller's CC
D_DPS           equ     96              ; the caller's DP
D_C3            equ     97              ; a CoCo 3: slowed (1)
D_RL            equ     98              ; a rule: its left's length
D_RR            equ     99              ;   its right's
D_RM            equ     100             ;   its match's
D_RP            equ     101             ;   its phonemes'
D_RX            equ     102             ; (16) the rule
D_RE            equ     104             ; (16) the group's end
D_WI            equ     106             ; (16) the place in the word
D_RI            equ     109             ; (16) the next random number
D_RIE           equ     111             ; (16) their end
D_TU0           equ     113             ; the frame's tables (16 x 3)
D_TX0           equ     115
D_TY0           equ     117
D_Q             equ     119             ; a voiced slice's samples
D_QL            equ     120             ;   the last's
D_PH            equ     121             ; a mixed period's halves
D_PR            equ     122
D_RINGE         equ     123             ; (16) the ring's end
D_WBUF          equ     128             ; the word: 0, ' ', the letters, ' ',
                                        ;   then zeros (to 128 + 48)
WMAX            equ     30              ; a word's letters at most
PBMAX           equ     440             ; phonemes in a part (then spoken)

FR_SZ           equ     8               ; a frame: F1 F2 F3 L1 L2 L3 mode -
RINGN           equ     64

M_V             equ     0               ; voiced, unvoiced, mixed, silent
M_U             equ     1
M_M             equ     2
M_S             equ     3
SF_NXT          equ     1               ; a segment's flags (mkspeech.py)
SF_ABR          equ     2
SF_SON          equ     8
NMIN            equ     3
NMASK           equ     7
PMIN            equ     12
GAHEAD          equ     11              ; frames a later glide may change

; the memory after the module (M_MEM): a page to start on, the direct
; page, 8 tables, the ring, the phonemes
SP_MEM          equ     256+256+8*256+RINGN*FR_SZ+512

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sp_exports      ; (the "entry": the export table)
                fdb     0               ; (0.698: SP_MEM taken when it speaks:
                                        ;   sp_ws)
mod_name        fcs     "Speech"
sp_exports      fdb     sp_main

sp_main         tst     tkIx            ; (UICall $E0: SP_SAY)
                beq     sp_say
                lda     tkIx            ; (0.619, UICall $E1: SP_PREP, the
                cmpa    #1              ;   library read and its tables made
                beq     sp_prep         ;   ahead, so the first words wait for
                orcc    #1              ;   nothing: 2026-11-14)
                rts
sp_prep         ldx     <r0             ; an empty text said: the tables made,
                pshs    x               ;   nothing heard (the sound is off
                leax    sp_nul,pcr      ;   outside SN_SAY)
                stx     <r0
                clra
                clrb
                lbsr    sp_say
                puls    x
                stx     <r0
                andcc   #$FE
                rts
sp_nul          fcb     0
sp_cb           fcb     0

;----------------------------------------------------------------------
; SP_SAY
;----------------------------------------------------------------------
sp_say          pshs    cc,d,dp,x,y,u
                lbsr    sp_ws           ; (0.698) its working space
                bcc     ss_ws
                puls    cc,d,dp,x,y,u   ; (none: not spoken, carry set)
                orcc    #1
                rts
ss_ws           orcc    #CC_I|CC_F
                lda     PIA1_CB         ; (0.636) the sound on only now that
                sta     sp_cb,pcr       ;   the interrupts are off: before,
                ora     #$08            ;   the mouse's joystick reads were
                sta     PIA1_CB         ;   heard as a buzz while the library
                                        ;   was read from the disk
                ldx     #11000          ; (0.639) then a pause, about 1/10 s, for
sp_on           leax    -1,x            ;   the sound to come on before the first
                bne     sp_on           ;   sample: without it no speech was heard
                                        ;   (2026-11-15, XRoar: "working
                                        ;   before you removed the delay")
                ldx     <r0             ; (the caller's r0, before the DP goes)
                pshs    x
                lbsr    sp_map          ; (0.698) the working space: its first
                tfr     x,d             ;   page the direct page
                tfr     a,dp
                std     <D_TMP          ; (its address)
                puls    x
                stx     <D_TXT
                lda     1,s             ; the caller's A, B, DP (the stack:
                sta     <D_OUT          ;   CC A B DP X Y U)
                lda     2,s
                sta     <D_TMP+2        ; (the voice)
                lda     3,s
                sta     <D_DPS
                ldd     <D_TMP          ; the word's buffer, the tables, the
                addd    #D_WBUF         ;   ring, the phonemes
                std     <D_WB
                ldd     <D_TMP
                inca
                sta     <D_TBH
                adda    #8
                std     <D_RING
                adda    #RINGN*FR_SZ/256
                std     <D_RINGE
                suba    #RINGN*FR_SZ/256
                adda    #RINGN*FR_SZ/256
                std     <D_PB
                lda     <D_TMP+2        ; the voice
                ldx     #SPK_MALE*256+SPK_MALEF
                bita    #1
                beq     ss_v
                ldx     #SPK_FEM*256+SPK_FEMF
ss_v            stx     <D_PT0          ; (D_PT0, D_FSC)
                anda    #6
                ldb     #SPK_SP1
                cmpa    #2
                beq     ss_s
                ldb     #SPK_SP2
                cmpa    #4
                beq     ss_s
                ldb     #SPK_SP0
ss_s            stb     <D_SPD
                ldd     #0
                std     <D_TICK
                sta     <D_ARM
                sta     <D_STOP
                sta     <D_C3
                lda     mmuKind         ; a CoCo 3: its normal speed meanwhile
                cmpa    #2
                bne     ss_t
                inc     <D_C3
                sta     $FFD8
ss_t            lbsr    sp_tables
                lbsr    sp_patch
                clra                    ; the output up to its middle, gently
                ldb     #4              ;   (no click)
                lbsr    sp_ramp
ss_lp           lbsr    sp_text         ; a part of the text: phonemes
                lbsr    sp_run          ;   spoken
                tst     <D_STOP
                bne     ss_x
                tst     <D_MORE
                bne     ss_lp
ss_x            lda     #3*SPK_BIAS&$FC ; and back down to 0, as it was
                ldb     #-4
                lbsr    sp_ramp
                tst     <D_C3
                beq     ss_r
                sta     $FFD9           ; (a CoCo 3: fast again)
ss_r            lda     <D_STOP         ; (A returned: stopped)
                sta     1,s
                ldx     <D_TICK
                lda     <D_DPS          ; the caller's DP, then the 60ths
                tfr     a,dp
                lbsr    sp_unmap        ; (0.698) the working space let go
                tfr     x,d
                jsr     AddTicks
                lda     sp_cb,pcr       ; (0.636: the sound as it was)
                sta     PIA1_CB
                puls    cc,d,dp,x,y,u
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; The working space (0.698; to-do "the software voice does not load beside
; a desk accessory" on a MOOH: the module and its 14 pages had to be one
; run of 52 pool pages). Now the module alone is loaded (38 pages):
;   a MOOH or CoCo 3: an 8K page of virtual memory in a block (VMAlloc,
;     VMBlock), kept while the module is (its tables made once), mapped
;     into the paging window ($2000) only while it speaks (interrupts off,
;     nothing else called meanwhile), the window put back after;
;   else (or no block): 14 pool pages taken for each SP_SAY and given
;     back after (the tables made again each time).
; sp_ws: carry set if there is none. sp_map -> X = its first page (mapped).
; sp_unmap: X and the registers kept.
;----------------------------------------------------------------------
SP_PG           equ     SP_MEM/256-1    ; (no page to start on: aligned)
sp_ws           tst     sp_hb,pcr       ; a block from before (block 0 is one:
                bne     sw_ok           ;   sp_hb says so)
                tst     mmuKind
                beq     sw_pool
                lda     #1              ; a page of virtual memory, its block
                jsr     VMAlloc
                bcs     sw_pool
                sta     sp_vh,pcr
                clrb
                jsr     VMBlock
                bcc     sw_blk
                lda     sp_vh,pcr       ; (not a block: let go, the pool)
                jsr     VMFree
                bra     sw_pool
sw_blk          sta     sp_blk,pcr
                inc     sp_hb,pcr
sw_ok           andcc   #~CC_C
                rts
sw_pool         ldb     #SP_PG
                jsr     mm_alloc
                bcs     sw_x
                stx     sp_mem,pcr
                clr     tb_made,pcr     ; (new pages: the tables again)
                andcc   #~CC_C
sw_x            rts
sp_map          tst     sp_hb,pcr
                beq     spm_p
                lda     win3            ; what the window shows, kept
                sta     sp_ow,pcr
                lda     sp_blk,pcr
                sta     win3
                sta     WIN_TR
                ldx     #$2000
                rts
spm_p           ldx     sp_mem,pcr
                rts
sp_unmap        pshs    cc,d,x
                tst     sp_hb,pcr
                beq     spu_p
                lda     sp_ow,pcr       ; the window as it was
                sta     win3
                sta     WIN_TR
                puls    cc,d,x,pc
spu_p           ldx     sp_mem,pcr      ; the pool's pages back
                beq     spu_x
                ldb     #SP_PG
                jsr     mm_rel
                clr     sp_mem,pcr
                clr     sp_mem+1,pcr
spu_x           puls    cc,d,x,pc
sp_vh           fcb     0
sp_blk          fcb     0
sp_hb           fcb     0
sp_ow           fcb     0
sp_mem          fdb     0
;----------------------------------------------------------------------
; the tables: level k's sine (its quarter in sp_qsin) at page D_TBH + k,
; turned half a period (byte j holds phase j xor $80: read signed, A,R
; with the register at the page's middle). Made once.
;----------------------------------------------------------------------
sp_tables       tst     tb_made,pcr
                bne     st_x
                leay    sp_qsin,pcr
                lda     <D_TBH          ; (X at the page's middle: byte h at
                ldb     #128            ;   X + h, h signed, is phase h's
                tfr     d,x             ;   place, j = h xor $80)
                clr     <D_TMP          ; k
st_k            clr     <D_TMP+1        ; h
st_h            ldb     <D_TMP+1
                andb    #$3F
                lda     <D_TMP+1
                bita    #$40            ; the second and fourth quarters
                beq     st_1            ;   run back: q[64 - (h mod 64)]
                negb
                addb    #64
st_1            lda     b,y             ; (B <= 64)
                ldb     <D_TMP+1
                bitb    #$80
                beq     st_2
                nega
st_2            adda    #SPK_BIAS
                ldb     <D_TMP+1
                sta     b,x
                inc     <D_TMP+1
                bne     st_h
                leay    65,y
                leax    256,x
                inc     <D_TMP
                lda     <D_TMP
                cmpa    #8
                blo     st_k
                inc     tb_made,pcr
st_x            rts
tb_made         fcb     0

; sp_ramp: the output stepped from A by B a sample at a time, to its middle
; (3 x SPK_BIAS) going up, to 0 going down
sp_ramp         ldx     bl_o1,pcr
                ldu     bl_o2,pcr
srp_l           sta     ,x
                sta     ,u
                pshs    a
                lda     #12             ; (about a sample's time)
srp_w           deca
                bne     srp_w
                puls    a
                pshs    b
                adda    ,s+
                tstb
                bmi     srp_d
                cmpa    #3*SPK_BIAS&$FC
                bls     srp_l
                rts
srp_d           tsta
                bpl     srp_l
                rts

; sp_patch: the sample loop's output addresses (the DAC, or the
; Orchestra-90's two)
sp_patch        leax    bl_o1,pcr
                ldd     #$FF20
                ldu     #$FF20
                tst     <D_OUT
                beq     sp_p1
                ldd     #$FF7A
                ldu     #$FF7B
sp_p1           std     ,x
                stu     bl_o2-bl_o1,x
                rts

;----------------------------------------------------------------------
; sp_text: the text from D_TXT to phonemes at D_PB (a pause first; $FF at
; the end): to the text's end (D_MORE 0, a long pause last), or to a word
; boundary past PBMAX (D_MORE 1)
;----------------------------------------------------------------------
sp_text         ldx     <D_PB
                clr     ,x+             ; the pause
                stx     <D_PE
                clr     <D_WL
                clr     <D_MORE
tx_l            lbsr    sp_vs
                ldx     <D_TXT
                lda     ,x+
                lbeq    tx_end
                stx     <D_TXT
                cmpa    #'A
                blo     tx_n
                cmpa    #'Z
                bhi     tx_n
                adda    #32
tx_n            cmpa    #'a
                blo     tx_ap
                cmpa    #'z
                bls     tx_ch
tx_ap           cmpa    #39
                bne     tx_o
                tst     <D_WL
                beq     tx_o
tx_ch           ldb     <D_WL           ; a letter (or ' in a word)
                cmpb    #WMAX
                bhs     tx_l
                ldx     <D_WB
                abx
                sta     2,x
                inc     <D_WL
                bra     tx_l
tx_o            pshs    a               ; anything else ends a word
                lbsr    sp_flush
                puls    a
                cmpa    #'0
                blo     tx_p
                cmpa    #'9
                bhi     tx_p
                suba    #'0             ; a digit: its name
                leax    sp_digit,pcr
tx_dg           tsta
                beq     tx_d1
tx_d0           tst     ,x+
                bne     tx_d0
                deca
                bra     tx_dg
tx_d1           ldy     <D_WB
                clrb
tx_d2           lda     ,x+
                beq     tx_d3
                sta     2,y
                leay    1,y
                incb
                bra     tx_d2
tx_d3           stb     <D_WL
                lbsr    sp_flush
                bra     tx_cut
tx_p            ldb     #0              ; , ; : -  a pause
                cmpa    #',
                beq     tx_pz
                cmpa    #';
                beq     tx_pz
                cmpa    #':
                beq     tx_pz
                cmpa    #'-
                beq     tx_pz
                incb                    ; . ! ?  a long one
                cmpa    #'.
                beq     tx_pz
                cmpa    #'!
                beq     tx_pz
                cmpa    #'?
                bne     tx_cut
tx_pz           bsr     tx_pause
tx_cut          ldd     <D_PE           ; past PBMAX: this part spoken first
                subd    <D_PB
                cmpd    #PBMAX
                lblo    tx_l
                inc     <D_MORE
                bra     tx_e2
tx_end          lbsr    sp_flush
                ldb     #1
                bsr     tx_pause
tx_e2           ldx     <D_PE
                lda     #$FF
                sta     ,x
                rts
; tx_pause: pause B (0 short, 1 long), if the last phoneme is not one
tx_pause        ldx     <D_PE
                lda     -1,x
                cmpa    #1
                bls     txz_x
                stb     ,x+
                stx     <D_PE
txz_x           rts

;----------------------------------------------------------------------
; sp_flush: the word in the buffer (D_WL letters) to phonemes
;----------------------------------------------------------------------
sp_flush        ldb     <D_WL
                bne     fl_go
                rts
fl_go           ldx     <D_WB           ; "0 ' ' word ' ' 0 0 ..."
                clr     ,x
                lda     #32
                sta     1,x
                abx
                sta     2,x
                ldb     #10
fl_z            clr     3,x
                leax    1,x
                decb
                bne     fl_z
                ldx     <D_PE
                stx     <D_WS
                clr     <D_WL
                lbsr    sp_spell        ; spelled out?
                bcc     fl_x
                ldd     <D_WB           ; else by the rules, from its first
                addd    #2              ;   letter
                std     <D_WI
fl_l            ldx     <D_WI
                lda     ,x
                cmpa    #32             ; (the end)
                beq     fl_x
                lbsr    sp_rule
                bra     fl_l
fl_x            rts

; sp_spell: a short word spelled letter by letter? Carry clear: it was.
; (Letters only, 4 at most, not mr mrs dr st uk; no vowel, or 2 letters
; and not one of the two-letter words.)
sp_spell        ldx     <D_WB
                leax    2,x
                clrb                    ; its length, letters only, vowels
                clr     <D_TMP
sl_l            lda     ,x+
                cmpa    #32
                beq     sl_e
                cmpa    #39
                lbeq    sl_no
                lbsr    sp_cls
                bita    #1
                beq     sl_c
                inc     <D_TMP
sl_c            incb
                bra     sl_l
sl_e            cmpb    #4
                lbhi    sl_no
                stb     <D_TMP+1
                leay    sp_nosp,pcr     ; not one of these
sl_n0           ldx     <D_WB
                leax    2,x
                tst     ,y
                beq     sl_n9
sl_n1           lda     ,y+
                cmpa    #'/
                beq     sl_n2
                cmpa    ,x+
                beq     sl_n1
sl_n3           lda     ,y+             ; (to the next)
                cmpa    #'/
                bne     sl_n3
                bra     sl_n0
sl_n2           lda     ,x              ; the whole word?
                cmpa    #32
                bne     sl_n0
                bra     sl_no
sl_n9           tst     <D_TMP          ; no vowel: spelled
                beq     sl_yes
                lda     <D_TMP+1
                cmpa    #2
                bne     sl_no
                leay    sp_two,pcr      ; two letters, not a word of two
                ldx     <D_WB
                ldd     2,x
sl_t            tst     ,y
                beq     sl_yes
                cmpd    ,y++
                beq     sl_no
                bra     sl_t
sl_yes          ldx     <D_WB
                leax    2,x
sl_y1           lda     ,x+
                cmpa    #32
                beq     sl_y9
                suba    #'a
                leay    sp_letters,pcr
sl_y2           tsta
                beq     sl_y3
                ldb     ,y
                incb
                leay    b,y
                deca
                bra     sl_y2
sl_y3           ldb     ,y+
                pshs    x
                ldx     <D_PE
sl_y4           lda     ,y+
                sta     ,x+
                decb
                bne     sl_y4
                stx     <D_PE
                puls    x
                bra     sl_y1
sl_y9           andcc   #$FE
                rts
sl_no           orcc    #1
                rts

; sp_cls: A = a character: A = its class bits (1 vowel, 2 e i y, 4 voiced,
; 8 a consonant; 0 not a letter), B kept
sp_cls          cmpa    #'a
                blo     sc_0
                cmpa    #'z
                bhi     sc_0
                pshs    x
                leax    sp_ctab-'a,pcr
                lda     a,x             ; (A is under $80: a signed offset
                puls    x,pc            ;   fine)
sc_0            clra
                rts
sp_ctab         fcb     1,12,8,12,3,8,12,8,3,12,8,12,12,12,1,8 ; a-p
                fcb     8,12,8,8,1,12,12,8,3,12              ; q-z


;----------------------------------------------------------------------
; sp_rule: the first rule of the letter at D_WI that fits: its phonemes
; added, D_WI past its match (none fits: past the letter)
;----------------------------------------------------------------------
sp_rule         ldx     <D_WI
                lda     ,x
                cmpa    #39
                bne     sr_a
                lda     #26
                bra     sr_g
sr_a            suba    #'a
                cmpa    #25
                lbhi    sr_none
sr_g            lsla
                sta     <D_TMP
                leau    sp_rules,pcr
                ldd     a,u             ; the group: from, to
                leax    d,u
                stx     <D_RX
                lda     <D_TMP
                adda    #2
                ldd     a,u
                leax    d,u
                stx     <D_RE
sr_l            ldx     <D_RX
                cmpx    <D_RE
                lbhs    sr_none
                lda     ,x              ; its lengths
                tfr     a,b
                lsra
                lsra
                lsra
                lsra
                sta     <D_RL
                andb    #15
                stb     <D_RR
                lda     1,x
                tfr     a,b
                lsra
                lsra
                lsra
                lsra
                sta     <D_RM
                andb    #15
                stb     <D_RP
                leay    2,x             ; the match (after the left)
                ldb     <D_RL
                leay    b,y
                ldx     <D_WI
                ldb     <D_RM
sr_m            lda     ,y+
                cmpa    ,x+
                bne     sr_nx
                decb
                bne     sr_m
                ldb     <D_RL           ; the left, read leftwards from the
                beq     sr_r            ;   letter before
                ldy     <D_RX
                leay    1,y
                leay    b,y             ; (its last)
                ldx     <D_WI
                leax    -1,x
                lbsr    sp_ml
                bcs     sr_nx
sr_r            ldb     <D_RR           ; the right, from after the match
                beq     sr_ok
                ldy     <D_RX
                leay    2,y
                lda     <D_RL
                adda    <D_RM
                leay    a,y
                ldx     <D_WI
                lda     <D_RM
                leax    a,x
                lbsr    sp_mr
                bcs     sr_nx
sr_ok           ldy     <D_RX           ; its phonemes
                leay    2,y
                lda     <D_RL
                adda    <D_RM
                adda    <D_RR
                leay    a,y
                ldx     <D_PE
                ldb     <D_RP
                beq     sr_d
sr_p            lda     ,y+
                cmpx    <D_WS           ; (the same twice in a word: once)
                bls     sr_p1
                cmpa    -1,x
                beq     sr_p2
sr_p1           sta     ,x+
sr_p2           decb
                bne     sr_p
                stx     <D_PE
sr_d            ldx     <D_WI
                ldb     <D_RM
                abx
                stx     <D_WI
                rts
sr_nx           ldx     <D_RX           ; the next rule
                ldb     <D_RL
                addb    <D_RR
                addb    <D_RM
                addb    <D_RP
                addb    #2
                abx
                stx     <D_RX
                lbra    sr_l
sr_none         ldx     <D_WI
                leax    1,x
                stx     <D_WI
                rts

;----------------------------------------------------------------------
; sp_mr: does the pattern at Y (B characters) fit the word from X on?
; Carry clear: it does. (mkspeech.py mright.)
;----------------------------------------------------------------------
sp_mr           tstb
                bne     mr_go
mr_ok           andcc   #$FE
                rts
mr_no           orcc    #1
                rts
mr_go           lda     ,y
                cmpa    #32
                beq     mr_sp
                cmpa    #'V
                beq     mr_v
                cmpa    #'C
                beq     mr_c
                cmpa    #'F
                beq     mr_f
                cmpa    #'D
                beq     mr_d
                cmpa    #'K
                beq     mr_k
                cmpa    #'X
                beq     mr_x
                leau    sp_sib,pcr
                cmpa    #'S
                beq     mr_set
                leau    sp_nset,pcr
                cmpa    #'N
                beq     mr_set
                leau    sp_ends,pcr
                cmpa    #'E
                beq     mr_set
                cmpa    ,x              ; a letter as itself
                bne     mr_no
mr_1            leax    1,x
mr_1y           leay    1,y
                decb
                bra     sp_mr
mr_sp           lda     ,x              ; the edge (the place kept)
                cmpa    #32
                bne     mr_no
                bra     mr_1y
mr_v            lda     #1
mr_cl           pshs    a
                lda     ,x
                lbsr    sp_cls
                anda    ,s+
                beq     mr_no
                bra     mr_1
mr_c            lda     #8
                bra     mr_cl
mr_f            lda     #2
                bra     mr_cl
mr_d            lda     #4
                bra     mr_cl
mr_k            pshs    x,y,b           ; none or more consonants
                leay    1,y
                decb
                bsr     sp_mr
                puls    x,y,b
                bcc     mr_ok
                lda     ,x
                lbsr    sp_cls
                bita    #8
                beq     mr_no
                leax    1,x
                bra     mr_k
mr_x            lda     ,x              ; one or more vowels
                lbsr    sp_cls
                bita    #1
                lbeq    mr_no
mr_x1           leax    1,x
                pshs    x,y,b
                leay    1,y
                decb
                lbsr    sp_mr
                puls    x,y,b
                lbcc    mr_ok
                lda     ,x
                lbsr    sp_cls
                bita    #1
                bne     mr_x1
                lbra    mr_no
mr_set          lda     ,u              ; one of the strings at U: len, step,
                lbeq    mr_no           ;   its letters (0: the end)
                pshs    x,y,b,u
                ldb     ,u
                leau    2,u
mr_s1           lda     ,u+
                cmpa    ,x+
                bne     mr_s2
                decb
                bne     mr_s1
                ldx     1,s             ; (fits: the rest after its step;
                ldu     5,s             ;   the stack: B X Y U)
                lda     1,u
                leax    a,x
                ldy     3,s
                leay    1,y
                ldb     ,s
                decb
                lbsr    sp_mr
                puls    x,y,b,u
                lbcc    mr_ok
                bra     mr_s3
mr_s2           puls    x,y,b,u
mr_s3           lda     ,u              ; the next string
                adda    #2
                leau    a,u
                bra     mr_set

;----------------------------------------------------------------------
; sp_ml: does the pattern ending at Y (B characters) fit the word ending
; at X, read leftwards? Carry clear: it does. (mkspeech.py mleft.)
;----------------------------------------------------------------------
sp_ml           tstb
                bne     ml_go
ml_ok           andcc   #$FE
                rts
ml_no           orcc    #1
                rts
ml_go           lda     ,y
                cmpa    #32
                beq     ml_sp
                cmpa    #'V
                beq     ml_v
                cmpa    #'C
                beq     ml_c
                cmpa    #'F
                beq     ml_f
                cmpa    #'D
                beq     ml_d
                cmpa    #'K
                beq     ml_k
                cmpa    #'X
                beq     ml_x
                leau    sp_sib,pcr
                cmpa    #'S
                beq     ml_set
                leau    sp_nset,pcr
                cmpa    #'N
                beq     ml_set
                cmpa    ,x
                bne     ml_no
ml_1            leax    -1,x
                leay    -1,y
                decb
                bra     sp_ml
ml_sp           lda     ,x              ; the edge: that alone decides
                cmpa    #32
                bne     ml_no
                bra     ml_ok
ml_v            lda     #1
ml_cl           pshs    a
                lda     ,x
                lbsr    sp_cls
                anda    ,s+
                beq     ml_no
                bra     ml_1
ml_c            lda     #8
                bra     ml_cl
ml_f            lda     #2
                bra     ml_cl
ml_d            lda     #4
                bra     ml_cl
ml_k            pshs    x,y,b
                leay    -1,y
                decb
                bsr     sp_ml
                puls    x,y,b
                bcc     ml_ok
                lda     ,x
                lbsr    sp_cls
                bita    #8
                beq     ml_no
                leax    -1,x
                bra     ml_k
ml_x            lda     ,x
                lbsr    sp_cls
                bita    #1
                beq     ml_no
ml_x1           leax    -1,x
                pshs    x,y,b
                leay    -1,y
                decb
                lbsr    sp_ml
                puls    x,y,b
                lbcc    ml_ok
                lda     ,x
                lbsr    sp_cls
                bita    #1
                bne     ml_x1
                lbra    ml_no
ml_set          lda     ,u              ; a string ending at X
                lbeq    ml_no
                pshs    x,y,b,u
                ldb     ,u
                lda     #1              ; its first letter at X + 1 - len
                pshs    b
                suba    ,s+
                leax    a,x
                leau    2,u
                pshs    x               ; (where it starts)
ml_s1           lda     ,u+
                cmpa    ,x+
                bne     ml_s2
                decb
                bne     ml_s1
                puls    x               ; fits: the rest before it
                leax    -1,x
                ldy     3,s
                leay    -1,y
                ldb     ,s
                decb
                lbsr    sp_ml
                puls    x,y,b,u
                lbcc    ml_ok
                bra     ml_s3
ml_s2           puls    x
                puls    x,y,b,u
ml_s3           lda     ,u
                adda    #2
                leau    a,u
                bra     ml_set

;----------------------------------------------------------------------
; the frames: the ring's frame D (its index) at X
;----------------------------------------------------------------------
sp_fa           andb    #RINGN-1
                lda     #FR_SZ
                mul
                addd    <D_RING
                tfr     d,x
                rts

; sp_ph: phoneme A's record at X (its segments' count first)
sp_ph           lsla
                leax    sp_phtab,pcr
                ldd     a,x
                leax    d,x
                rts

; sp_gstart: the generator at the phonemes' start
sp_gstart       ldd     #0
                std     <D_G
                std     <D_PS
                clr     <D_DONE
                ldx     <D_PB
                stx     <D_PI
                bra     sp_next1
; sp_next: on to the next segment
sp_next         dec     <D_SEGN
                beq     sp_next1
                ldx     <D_SEG
                leax    8,x
                stx     <D_SEG
                rts
sp_next1        ldx     <D_PI           ; the next phoneme
                lda     ,x+
                cmpa    #$FF
                beq     sn_end
                stx     <D_PI
                bsr     sp_ph
                lda     ,x+
                sta     <D_SEGN
                stx     <D_SEG
                rts
sn_end          inc     <D_DONE
                rts

;----------------------------------------------------------------------
; sp_gen: the next segment's frames made (mkspeech.py frames)
;----------------------------------------------------------------------
sp_gen          tst     <D_DONE
                beq     sg_go
                rts
sg_go           ldu     <D_SEG
                ldd     ,u              ; its formants (or the next
                std     <D_TF           ;   phoneme's, if it says so and
                lda     2,u             ;   that is a sonorant)
                sta     <D_TF+2
                lda     7,u
                bita    #SF_NXT
                beq     sg_d
                ldx     <D_PI
                lda     ,x
                cmpa    #$FF
                beq     sg_d
                lbsr    sp_ph
                lda     8,x             ; (its first segment's flags)
                bita    #SF_SON
                beq     sg_d
                ldd     1,x
                std     <D_TF
                lda     3,x
                sta     <D_TF+2
sg_d            lda     5,u             ; its frames: (dur x speed + 32) / 64
                ldb     <D_SPD
                mul
                addd    #32
                lbsr    sp_d64
                tstb
                bne     sg_d1
                incb
sg_d1           stb     <D_D
                ldx     #D_TF           ; (in the direct page: its address)
                lbsr    sg_scale
                ldx     #D_TF+1
                lbsr    sg_scale
                ldx     #D_TF+2
                lbsr    sg_scale
                ldd     <D_G
                std     <D_B
                lda     <D_D
                sta     <D_TMP
sg_f            ldd     <D_G            ; each frame: F1 F2 F3 L1 L2 L3 mode
                lbsr    sp_fa
                ldd     <D_TF
                std     ,x
                lda     <D_TF+2
                sta     2,x
                lda     3,u
                lsra
                lsra
                lsra
                lsra
                sta     3,x
                lda     3,u
                anda    #15
                sta     4,x
                lda     4,u
                lsra
                lsra
                lsra
                lsra
                sta     5,x
                lda     4,u
                anda    #15
                sta     6,x
                ldd     <D_G
                addd    #1
                std     <D_G
                dec     <D_TMP
                bne     sg_f
                ldx     <D_PS           ; the glide from the one before
                beq     sg_x
                lbsr    sp_glide
sg_x            stu     <D_PS
                ldd     <D_B
                std     <D_A0
                ldd     <D_G
                std     <D_A1
                lbra    sp_next

; sg_scale: the formant at X (direct page) times the voice's scale: (f x
; scale + 32) / 64, 255 at most
sg_scale        tfr     x,d             ; (X: D_ offset; its page is DP)
                tfr     dp,a
                tfr     d,x
                lda     ,x
                ldb     <D_FSC
                mul
                addd    #32
                bsr     sp_d64
                tsta
                beq     sgs_1
                ldb     #255
sgs_1           stb     ,x
                rts

; sp_d64: D / 64
sp_d64          lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts

; sp_d23: B x 2 / 3 (B under 128), 1 at least
sp_d23          lslb
                clra
sd_l            subb    #3
                bcs     sd_x
                inca
                bra     sd_l
sd_x            tfr     a,b
                tstb
                bne     sd_y
                incb
sd_y            rts

;----------------------------------------------------------------------
; sp_glide: the segment at X (the one before, its frames D_A0-D_A1) into
; the one at U (from D_B, D_D frames)
;----------------------------------------------------------------------
sp_glide        lda     6,x             ; the ranks: the higher's glide
                anda    #15
                pshs    a
                lda     6,u
                anda    #15
                cmpa    ,s+
                beq     gl_eq
                blo     gl_hi           ; (the one before is higher)
                lda     6,u             ; this one higher: out = its tr x 2 - 1
                lsra
                lsra
                lsra
                lsra
                lsla
                deca
                sta     <D_OUTN
                lda     #1
                sta     <D_INN
                bra     gl_c
gl_hi           lda     #1
                sta     <D_OUTN
                lda     6,x
                lsra
                lsra
                lsra
                lsra
                lsla
                deca
                sta     <D_INN
                bra     gl_c
gl_eq           lda     6,x
                lsra
                lsra
                lsra
                lsra
                sta     <D_OUTN
                lda     6,u
                lsra
                lsra
                lsra
                lsra
                sta     <D_INN
gl_c            ldd     <D_A1           ; out: two thirds of the one before
                subd    <D_A0           ;   at most
                lbsr    sp_d23
                cmpb    <D_OUTN
                bhs     gl_c1
                stb     <D_OUTN
gl_c1           ldb     <D_D            ; in: two thirds of this one
                lbsr    sp_d23
                cmpb    <D_INN
                bhs     gl_c2
                stb     <D_INN
gl_c2           lda     <D_OUTN         ; n = out + in - 1, from b - out
                adda    <D_INN
                deca
                cmpa    #1
                bls     gl_x
                sta     <D_N
                ldd     <D_B
                subb    <D_OUTN
                sbca    #0
                std     <D_I0
                clr     <D_FSK          ; the formants glide unless either
                lda     4,x             ;   is silence; the levels unless
                anda    #15             ;   either is abrupt
                cmpa    #M_S
                beq     gl_f
                lda     4,u
                anda    #15
                cmpa    #M_S
                bne     gl_f1
gl_f            inc     <D_FSK
gl_f1           clr     <D_LSK
                lda     7,x
                ora     7,u
                bita    #SF_ABR
                beq     gl_f2
                inc     <D_LSK
gl_f2           clr     <D_PP
gl_p            lda     <D_PP
                cmpa    #3
                bhs     gl_pl
                tst     <D_FSK
                bne     gl_pn
                bra     gl_do
gl_pl           tst     <D_LSK
                bne     gl_pn
gl_do           pshs    x,u
                bsr     sp_interp
                puls    x,u
gl_pn           inc     <D_PP
                lda     <D_PP
                cmpa    #6
                blo     gl_p
gl_x            rts

; sp_interp: byte D_PP of frames D_I0 + 1 .. D_I0 + D_N - 1 stepped evenly
; from frame D_I0's to frame D_I0 + D_N's (mkspeech.py: acc from n / 2, each
; frame acc + |v1 - v0|, a unit on for each n in it; done here as the
; quotient and the remainder of |v1 - v0| / n, the same steps)
sp_interp       ldd     <D_I0
                addb    <D_N
                adca    #0
                lbsr    sp_fa
                ldb     <D_PP
                lda     b,x
                sta     <D_DD           ; (v1)
                ldd     <D_I0
                lbsr    sp_fa
                ldb     <D_PP
                abx                     ; X: the byte in the first frame
                lda     <D_DD
                ldb     #1              ; |v1 - v0|, its sign
                suba    ,x
                bcc     ip_p
                nega
                ldb     #$FF
ip_p            stb     <D_SG
                tfr     a,b             ; / n: B the quotient, A the rest
                clra
                pshs    x
                ldx     #8
ip_d            lslb
                rola
                cmpa    <D_N
                blo     ip_d1
                suba    <D_N
                incb
ip_d1           leax    -1,x
                bne     ip_d
                puls    x
                sta     <D_DD+1         ; (the rest)
                tst     <D_SG
                bpl     ip_q
                negb
ip_q            stb     <D_DD           ; (the quotient, signed)
                lda     <D_N
                deca
                sta     <D_TMP+4        ; frames to set
                ldb     <D_N            ; acc = n / 2
                lsrb
                lda     ,x              ; the value
ip_l            leax    FR_SZ,x
                cmpx    <D_RINGE
                blo     ip_1
                leax    -RINGN*FR_SZ,x
ip_1            adda    <D_DD
                addb    <D_DD+1
                cmpb    <D_N
                blo     ip_2
                subb    <D_N
                adda    <D_SG
ip_2            sta     ,x
                dec     <D_TMP+4
                bne     ip_l
                rts

;----------------------------------------------------------------------
; sp_run: the phonemes at D_PB spoken (mkspeech.py render). Each burst of
; samples ends in an event: the next frame when one is due, then the
; excitation's next step (a voiced slice, a hiss's random reset, a mixed
; period's halves). An event costs time with no sample made (2-3 samples'
; worth, a frame's about 8 more, a segment made more again; measured in
; tools/test_speech.py): the voices' pitch and speed are set with that in
; mind (mkspeech.py SPEEDS).
;----------------------------------------------------------------------
sp_run          lbsr    sp_gstart
                ldd     #0
                std     <D_P1
                std     <D_P2           ; (P2, P3)
                std     <D_FRM
                std     <D_LAST
                std     <D_FI
                sta     <D_STAT
                sta     <D_REM
                sta     <D_SL
                lda     #M_S
                sta     <D_MODE
                leax    sp_rtab,pcr     ; the random numbers from the first
                stx     <D_RI
                leax    255,x
                stx     <D_RIE
rn_ev           ldd     <D_FRM          ; the frame's samples less the last
                subd    <D_LAST         ;   burst's
                std     <D_FRM
                bgt     rn_md
                tst     <D_STAT
                bne     rn_md
rn_g            ldd     <D_FI           ; the next frame: made far enough
                addd    #GAHEAD         ;   ahead first
                cmpd    <D_G
                blo     rn_f
                tst     <D_DONE
                bne     rn_f
                lbsr    sp_gen
                bra     rn_g
rn_f            ldd     <D_FI
                cmpd    <D_G
                lbhs    rn_x            ; all sounded
                lbsr    sp_frame
                tst     <D_STOP
                lbne    rn_x
rn_md           lda     <D_MODE
                beq     rn_v
                deca
                beq     rn_u
                deca
                lbeq    rn_m
                ldb     #32             ; silence
                lbra    rn_b
rn_v            lda     <D_SL           ; voiced: a period in six slices,
                bne     rn_v1           ;   the phases reset at its start
                ldd     #0
                std     <D_P1
                std     <D_P2
                ldd     <D_TU0          ; the frame's levels
                std     <D_TU
                ldd     <D_TX0
                std     <D_TX
                ldd     <D_TY0
                std     <D_TY
                lda     #1
                sta     <D_SL
                sta     <D_STAT
                ldb     <D_Q
                lbra    rn_b
rn_v1           lda     <D_TU           ; then each level a step down (not
                cmpa    <D_TBH          ;   under 0)
                bls     rn_v2
                dec     <D_TU
rn_v2           lda     <D_TX
                cmpa    <D_TBH
                bls     rn_v3
                dec     <D_TX
rn_v3           lda     <D_TY
                cmpa    <D_TBH
                bls     rn_v4
                dec     <D_TY
rn_v4           lda     <D_SL
                cmpa    #5
                bhs     rn_v5
                inca
                sta     <D_SL
                ldb     <D_Q
                lbra    rn_b
rn_v5           clr     <D_SL           ; the last slice: the period's rest
                clr     <D_STAT
                ldb     <D_QL
                bra     rn_b
rn_u            ldx     <D_RI           ; a hiss: the phases set at random
                lda     ,x+
                cmpx    <D_RIE
                blo     rn_u1
                leax    -255,x
rn_u1           stx     <D_RI
                tfr     a,b
                andb    #$80
                stb     <D_P1
                clr     <D_P1+1
                tfr     a,b
                lslb
                andb    #$80
                stb     <D_P2
                tfr     a,b
                lslb
                lslb
                andb    #$80
                stb     <D_P3
                anda    #NMASK
                adda    #NMIN
                tfr     a,b
                bra     rn_b
rn_m            tst     <D_STAT         ; mixed: a period's first half voiced
                bne     rn_m1
                ldd     #0
                std     <D_P1
                std     <D_P2
                lda     <D_PR
                sta     <D_REM
                inc     <D_STAT
                ldb     <D_PH
                bra     rn_b
rn_m1           ldx     <D_RI           ; then hiss on the higher two
                lda     ,x+
                cmpx    <D_RIE
                blo     rn_m2
                leax    -255,x
rn_m2           stx     <D_RI
                tfr     a,b
                lslb
                lslb
                andb    #$80
                stb     <D_P3
                tfr     a,b
                lslb
                andb    #$80
                stb     <D_P2
                anda    #NMASK
                adda    #NMIN
                cmpa    <D_REM
                blo     rn_m3
                lda     <D_REM
                clr     <D_STAT
rn_m3           tfr     a,b
                nega
                adda    <D_REM
                sta     <D_REM
; rn_b: a burst of B samples
rn_b            stb     <D_LAST+1
                stb     <D_CNT
                ldu     <D_TU
                ldx     <D_TX
                ldy     <D_TY
; the sample loop: 76 cycles a sample (mkspeech.py CYC)
bl_loop         ldd     <D_P1           ; 5
                addd    #0              ; 4  (F1's step)
bl_i1           equ     *-2
                std     <D_P1           ; 5
                ldb     a,u             ; 5
                lda     <D_P2           ; 4
                adda    #0              ; 2  (F2's)
bl_i2           equ     *-1
                sta     <D_P2           ; 4
                addb    a,x             ; 5
                lda     <D_P3           ; 4
                adda    #0              ; 2  (F3's)
bl_i3           equ     *-1
                sta     <D_P3           ; 4
                addb    a,y             ; 5
                andb    #$FC            ; 2  (the DAC's 6 bits, the serial
                stb     $FF20           ; 5   line's low)
bl_o1           equ     *-2
                stb     $FF20           ; 5  (the Orchestra-90's right)
bl_o2           equ     *-2
                nop                     ; 2
                nop                     ; 2
                nop                     ; 2
                dec     <D_CNT          ; 6
                bne     bl_loop         ; 3
                lbra    rn_ev
rn_x            rts

; sp_tab: level A's table: D = its page, 128
sp_tab          adda    <D_TBH
                ldb     #128
                rts

; sp_frame: frame D_FI read and set up (the steps patched in, its levels'
; tables, its period and the period's parts), D_FI on; the 60ths counted,
; a press looked for
sp_frame        ldd     <D_FI
                lbsr    sp_fa
                lda     ,x              ; F1: a 16-bit step
                ldb     #SPK_KF
                mul
                std     bl_i1,pcr
                lda     1,x             ; F2, F3: 8-bit steps
                ldb     #SPK_KF
                mul
                sta     bl_i2,pcr
                lda     2,x
                ldb     #SPK_KF
                mul
                sta     bl_i3,pcr
                lda     3,x
                bsr     sp_tab
                std     <D_TU0
                std     <D_TU
                lda     4,x
                bsr     sp_tab
                std     <D_TX0
                std     <D_TX
                lda     5,x
                bsr     sp_tab
                std     <D_TY0
                std     <D_TY
                lda     6,x
                sta     <D_MODE
                beq     sf_v
                clr     <D_SL           ; (not voiced: the slices from 0)
sf_v            ldd     <D_FI           ; the pitch: from an eighth under the
                lsra                    ;   voice's, a unit longer each 8
                rorb                    ;   frames, to an eighth over
                lsra
                rorb
                lsra
                rorb
                pshs    d
                ldb     <D_PT0
                lsrb
                lsrb
                lsrb
                pshs    b
                ldb     <D_PT0
                subb    ,s
                clra
                addd    1,s
                std     1,s
                ldb     <D_PT0
                addb    ,s+
                clra
                cmpd    ,s
                bhs     sf_p
                std     ,s
sf_p            puls    d               ; B = the period (64 us)
                lda     #SPK_KP
                mul
                cmpa    #PMIN
                bhs     sf_p1
                lda     #PMIN
sf_p1           sta     <D_PER          ; its parts: the slices (period x 43
                tfr     a,b             ;   / 256, the last the rest), the
                lsrb                    ;   halves
                stb     <D_PH
                pshs    b
                suba    ,s+
                sta     <D_PR
                lda     <D_PER
                ldb     #43
                mul
                sta     <D_Q
                ldb     #5
                mul
                negb
                addb    <D_PER
                stb     <D_QL
                ldd     <D_FI
                addd    #1
                std     <D_FI
                ldd     <D_FRM
                addd    #SPK_FLEN
                std     <D_FRM
                bsr     sp_vs
; sp_key: a press (not one held from the start) stops it
sp_key          clr     PIA0_DB
                lda     PIA0_DA
                ldb     #$FF
                stb     PIA0_DB
                anda    #$7F
                cmpa    #$7F
                bne     sk_d
                lda     #1
                sta     <D_ARM
                rts
sk_d            tst     <D_ARM
                beq     sk_x
                inc     <D_STOP
sk_x            rts

; sp_vs: a 60th gone by? (the PIA's flag; reading port B clears it)
sp_vs           lda     PIA0_CB
                bpl     vs_x
                lda     PIA0_DB
                ldd     <D_TICK
                addd    #1
                std     <D_TICK
vs_x            rts

;----------------------------------------------------------------------
; the strings the rules' classes S, N, E stand for: length, the letters
; it moves on (E: not its space), the letters
;----------------------------------------------------------------------
sp_sib          fcb     2,2
                fcc     "ch"
                fcb     2,2
                fcc     "sh"
                fcb     1,1,'s,1,1,'z,1,1,'x,1,1,'j,0
sp_nset         fcb     2,2
                fcc     "th"
                fcb     2,2
                fcc     "ch"
                fcb     2,2
                fcc     "sh"
                fcb     1,1,'t,1,1,'s,1,1,'r,1,1,'d,1,1,'l,1,1,'z,1,1,'n,1,1,'j,0
sp_ends         fcb     3,3
                fcc     "ing"
                fcb     4,3
                fcc     "ers "
                fcb     4,3
                fcc     "ely "
                fcb     3,2
                fcc     "es "
                fcb     3,2
                fcc     "ed "
                fcb     3,2
                fcc     "er "
                fcb     2,1
                fcc     "e "
                fcb     0

                include "speech_tab.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
