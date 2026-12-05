; textin.asm - the Text Box module (TIGER 0.656): GetString alone, out
; of the Toolkit (the user's tester, 2026-11-17: TigerWRITE on a MOOH could
; not name a document - the Toolkit's 12 pages found no room beside it;
; this is 2). The Kernal's k_GetString calls it through gs_desc
; (kernal/files.asm); it stays usable while the line is typed (its key
; routine is keyVector's): let go only by EnterDeskTop.
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "tksyms.inc"
                include "geosapi.inc"
                include "geosvars.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gs_exports
                fdb     0
mod_name        fcs     "Text Box"
gs_exports      fdb     tk_getstr

; GetString (GEOS; moved here from the Kernal in 0.522 to make room): as
; GEOS's. It stays usable while the line is typed: the module is let go
; only by EnterDeskTop.
tk_getstr       ldd     <r0
                std     gs_buf,pcr
                lda     <r1L
                sta     gs_flag,pcr
                lda     <r1H
                sta     gs_y
                lda     <r2L
                sta     gs_max,pcr
                lda     <r1H            ; show the text already there
                pshs    a
                adda    <baselineOffset
                sta     <r1H
                jsr     PutString
                puls    a
                sta     <r1H
                ldd     <r0             ; r0 is past the 0
                subd    gs_buf,pcr
                decb
                cmpb    gs_max,pcr
                bls     gs_l
                ldb     gs_max,pcr
gs_l            stb     gs_len,pcr
                ldd     <r11
                std     gs_x
                ldd     keyVector       ; RETURN goes there later
                std     gs_ret,pcr
                leax    gs_key,pcr
                stx     keyVector
                leax    gs_fault,pcr
                stx     StringFaultVec
                tst     gs_flag,pcr
                bpl     gs_p
                ldd     <r4
                std     StringFaultVec
gs_p            lda     <curHeight
                jsr     InitTextPrompt
                jmp     PromptOn

; the line is full (from PutChar): take no more characters
gs_fault        lda     gs_len,pcr
                sta     gs_max,pcr
                dec     gs_len,pcr
                rts

; keyVector while a string is typed
gs_key          jsr     PromptOff
                ldd     gs_x
                std     <r11
                lda     gs_y
                sta     <r1H
                lda     keyData
                bmi     gk_on
                cmpa    #CR
                lbeq    gk_cr
                cmpa    #BACKSPACE      ; LEFT or SHIFT-LEFT (DELETE):
                beq     gk_bs           ;   both delete, as GEOS's
                cmpa    #KEY_DELETE     ;   GetString
                beq     gk_bs
                cmpa    #' '
                blo     gk_on
                ldb     gs_len,pcr
                cmpb    gs_max,pcr
                bhs     gk_on
                ldx     gs_buf,pcr          ; store it, then draw it
                abx
                sta     ,x
                pshs    a
                lbsr    gs_begin
                lda     <r1H
                adda    <baselineOffset
                sta     <r1H
                puls    a
                jsr     PutChar
                lbsr    gs_end
                inc     gs_len,pcr
                ldd     <r11
                std     gs_x
                ldx     gs_buf,pcr          ; keep it terminated
                ldb     gs_len,pcr
                abx
                clr     ,x
gk_on           jmp     PromptOn

gk_bs           ldb     gs_len,pcr          ; BACKSPACE: clear the last one
                beq     gk_on
                decb
                stb     gs_len,pcr
                ldx     gs_buf,pcr
                abx
                lda     ,x
                clr     ,x
                jsr     GetCharWidth
                ldb     <currentMode
                bitb    #SET_BOLD
                beq     gkb_w
                inca
gkb_w           tfr     a,b
                clra
                std     <r4             ; (width for now)
                ldd     gs_x
                subd    <r4
                std     gs_x
                std     <r3
                addd    <r4
                subd    #1
                std     <r4
                lda     gs_y
                sta     <r2L
                adda    <curHeight
                deca
                sta     <r2H
                bsr     gs_begin
                ldd     <curPattern
                pshs    d
                clra
                jsr     SetPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                bsr     gs_end
                bra     gk_on

gk_cr           ldd     #0              ; RETURN: done
                std     keyVector
                std     StringFaultVec
                ldx     gs_ret,pcr
                ldb     gs_len,pcr
                cmpx    #0
                beq     gkc_x
                jmp     ,x
gkc_x           rts

; draw as GEOS GetString does: ST_WRGS_FORE ($20) means front only; in a
; dialog, draw inside its protected box
gs_begin        lda     <dispBufferOn
                sta     gs_svdbo,pcr
                bita    #$20
                beq     gsb_1
                lda     #$A0
                sta     <dispBufferOn
gsb_1           lda     ov_on
                sta     gs_svov,pcr
                tst     db_on
                beq     gsb_x
                clr     ov_on
gsb_x           rts
gs_end          lda     gs_svdbo,pcr
                sta     <dispBufferOn
                lda     gs_svov,pcr
                sta     ov_on
                rts


gs_buf          fdb     0
gs_len          fcb     0
gs_max          fcb     0
gs_flag         fcb     0
gs_ret          fdb     0
gs_svdbo        fcb     0
gs_svov         fcb     0
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
