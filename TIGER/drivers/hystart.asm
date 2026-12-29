; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hystart.asm (2026-12-27) - TIGER started from a HyFS volume (docs/hyfs.md,
; "Starting from a HyFS volume"). The Kernal reads its first modules, the I/O
; Manager and the Drivers module, from the volume it was started from, and
; those load the HyFS module: so its reader is brought along with the Kernal.
; The loader (boot/boot.asm -DHYBOOT) puts this at HY_STAGE; the Kernal's
; start-up calls it in place of cf_boot (tools/mkhystart.py). It moves to the
; pool's first pages, reads the settings and loads the drivers through its
; own reader, and goes when the Drivers module has loaded the HyFS module.
; (2026-12-29) If the drive has the Kernal's banks, filled for this very Kernal
; (docs/hyfs.md, "The Kernal's banks"; tools/mkbanks.py), a module that is in
; them comes from there and not from its file: md_load's search is turned here
; as long as the starter is in. Anything else, or anything wrong: the file.
;----------------------------------------------------------------------
                include "hw.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "version.inc"
                include "hssyms.inc"

MD_H            equ     0               ; (kernal/modstub.asm's descriptors)
MD_N            equ     1
MD_NAME         equ     2
KB_N            equ     3               ; the banks' list (tools/mkbanks.py)
KB_VER          equ     4
KB_ENT          equ     16              ;   entries of 16: the name (11), the bank,
KBE_SIZE        equ     14              ;   its offset (2), its size (2)

M_ENTRY         equ     9

                org     0
hs_0            ldb     #(hs_end-hs_0+255)/256
                jsr     mm_alloc
                bcs     hs_bad          ; (the pool is empty now: never)
                pshs    x
                leay    hs_0,pcr
                ldu     #hs_end-hs_0
hs_c            lda     ,y+
                sta     ,x+
                leau    -1,u
                cmpu    #0
                bne     hs_c
                puls    x
                jmp     hs_1-hs_0,x
hs_bad          jsr     k_Panic
hs_1            clr     >RSTFLG         ; the reset button: a cold start (a warm
                                        ;   one would read the volume with no
                                        ;   reader)
                leax    hs_mod,pcr
                ldd     M_ENTRY,x       ; its export table: its start
                leay    d,x
                ldd     ,y
                jsr     d,x             ; (bv_fs: its table)
                leax    hs_rd,pcr
                stx     bv_rd
                bsr     hs_look
                jsr     cf_boot
                jsr     dv_start
                lbsr    hs_off          ; the Kernal's calls as they were
                leax    hs_0,pcr        ; another reader now: these pages back
                pshs    x
                ldd     bv_fs
                subd    ,s++
                cmpd    #hs_end-hs_0
                blo     hs_x
                ldb     #(hs_end-hs_0+255)/256
                jsr     mm_rel
hs_x            ldx     ,s              ; past the Kernal's own call of dv_start
                leax    3,x
                stx     ,s
                rts
; the Kernal's ReadLSN until the I/O Manager is in: D = LSN, X = buffer
hs_rd           pshs    y,u
                ldu     bv_fs
                leay    hs_raw,pcr
                jsr     ,u
                puls    y,u,pc
hs_raw          pshs    y,u
                jsr     rrl_1
                puls    y,u,pc
; hs_look: the banks there, and filled for this Kernal? md_load's search comes here
hs_look         leax    hs_buf,pcr
                lbsr    bk_find
                bcs     hsl_x
                lbsr    hs_list
                bcs     hsl_x
                leax    hs_buf,pcr
                leau    hs_key,pcr
                ldb     #hs_kend-hs_key
hsl_c           lda     ,u+
                cmpa    #KB_ANY
                beq     hsl_n
                cmpa    ,x
                bne     hsl_x
hsl_n           leax    1,x
                decb
                bne     hsl_c
                leau    hs_was,pcr
                ldx     mdl_fc
                stx     ,u++
                lda     mdl_fc+2
                sta     ,u+
                ldx     mdl_rd
                stx     ,u++
                lda     mdl_rd+2
                sta     ,u+
                lda     #$BD            ; JSR
                sta     mdl_fc
                sta     mdl_rd
                leax    hs_bank,pcr
                stx     mdl_fc+1
                leax    hs_read,pcr
                stx     mdl_rd+1
                inc     hs_on,pcr
hsl_x           rts
hs_off          tst     hs_on,pcr
                beq     hsl_x
                clr     hs_on,pcr
                leau    hs_was,pcr
                pulu    a,x
                sta     mdl_fc
                stx     mdl_fc+1
                pulu    a,x
                sta     mdl_rd
                stx     mdl_rd+1
                rts
KB_ANY          equ     $FF
hs_key          fcc     "KB"
                fcb     1,KB_ANY
                VER_KERNAL
                fcb     0
hs_kend         equ     *
hs_on           fcb     0
hs_was          fcb     0,0,0,0,0,0
hs_f            fcb     0               ; the module being loaded is from a bank
hs_e            fcb     0,0,0,0,0       ; the entry found: bank, offset, size
hs_list         clra                    ; the list: bank 0, its first sector
                clrb
hs_one          leax    hs_buf,pcr
                ldy     #1
; bk_get on this drive, or on the one that was current when md_load was called:
; the Drivers module gives the drives new letters while it runs (as mdl_find does)
hs_get          pshs    d,x,y
                lbsr    bk_get
                bcc     hsg_x
                lda     curDrive
                ldb     mdl_drv
                pshs    a
                stb     curDrive
                ldd     1,s
                ldx     3,s
                ldy     5,s
                lbsr    bk_get
                puls    a
                sta     curDrive        ; (the carry survives)
hsg_x           leas    6,s
                rts
; hs_bank: in place of md_load's call of mdl_find. Found: md_load goes on as if
; it had read the header from the file (it makes the room, its own way)
hs_bank         clr     hs_f,pcr
                ldx     mdl_d
                ldb     MD_N,x          ; (a window library: its own way)
                andb    #$E0
                bne     hsb_no
                lbsr    hs_list
                bcs     hsb_no
                leay    hs_buf+KB_ENT,pcr
                lda     hs_buf+KB_N,pcr
                pshs    a
hsb_l           ldu     mdl_d
                ldu     MD_NAME,u
                pshs    y
                ldb     #11
hsb_c           lda     ,u+
                cmpa    ,y+
                bne     hsb_n
                tsta
                beq     hsb_y
                decb
                bne     hsb_c
hsb_y           puls    y
                leas    1,s
                bra     hsb_got
hsb_n           puls    y
                leay    16,y
                dec     ,s
                bne     hsb_l
                leas    1,s
hsb_no          jmp     mdl_find        ; its file, then
hsb_got         ldd     11,y
                std     hs_e,pcr
                ldd     KBE_SIZE,y
                std     hs_e+3,pcr
                ldd     hs_e,pcr        ; its first sector: the header
                lbsr    hs_one
                bcs     hsb_no
                leax    hs_buf,pcr
                ldu     #la_hdr
                ldb     #M_PRGSIZE
hsb_h           lda     ,x+
                sta     ,u+
                decb
                bne     hsb_h
                ldd     la_hdr+M_SIZE
                cmpd    hs_e+3,pcr      ; (as long as the list says)
                bne     hsb_no
                inc     hs_f,pcr
                leas    2,s
                jmp     mdl_sz
; hs_read: in place of its k_ReadFile, for the whole module
hs_read         tst     hs_f,pcr
                bne     hsr_b
                jmp     k_ReadFile      ; (jmp: this code has moved)
hsr_b           clr     hs_f,pcr
                ldd     hs_e+3,pcr
                addd    #255
                tfr     a,b
                clra
                tfr     d,y
                ldx     mdl_base
                ldd     hs_e,pcr
                lbsr    hs_get
                bcs     hsr_bad
                rts
hsr_bad         ldx     mdl_d           ; not read: no more banks, and its file
                lda     MD_H,x
                jsr     mm_dispose
                ldx     mdl_d
                lda     #$FF
                sta     MD_H,x
                lbsr    hs_off
                leas    2,s
                jmp     mdl_fc
                include "bankdrv.asm"
hs_buf          zmb     256
hs_mod          includebin "hyfs.mod"
hs_end          equ     *
