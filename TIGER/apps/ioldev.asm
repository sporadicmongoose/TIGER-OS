; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ioldev.asm - the I/O Library's device calls (0.722; part of iolib.asm):
; DevFind, DevInfo and DevList over the I/O manager's device table
; (include/devtab.inc; made by Start-up, apps/sudev.asm). They move into the
; resident I/O manager, and to the TIGER jump table, when it has room; the
; calls stay as they are.
;
;   IO_DEVLIST  A = a device number to start from -> A = the first device
;               in use from there, X = its descriptor. Carry set: none
;               left (X = DEV_NOT_FOUND).
;   IO_DEVINFO  A = a device number -> X = its descriptor, brought up to
;               date: a disk's first sector read (its file system, ID,
;               date and size; DF_MEDIA set or cleared), Y = its volume
;               name (0-ended; "" with no TIGER disk in it), also copied
;               to U (33 bytes) unless U = 0: Y is the library's own
;               memory, which on a MOOH or Color Computer 3 is gone once
;               the call returns. The current
;               drive is as it was. Carry set: no such device
;               (X = DEV_NOT_FOUND).
;   IO_DEVFIND  B = 0: X = a name, ended by 0 or ":": a legacy letter ("A"
;               to "D"), a short name ("HD0") or a volume's name ("Work",
;               any case; each disk read once to know it). B = 1: X = a
;               disk ID. -> A = the device number, X its descriptor.
;               Carry set: not found (X = DEV_NOT_FOUND).
;----------------------------------------------------------------------
DV_S            equ     1024            ; (after mod_end) a disk's sector 0
DV_N            equ     1280            ;   and its volume's name (33)
DD_TOT          equ     0               ; (RBF's sector 0)
DD_TKS          equ     3
DD_DSK          equ     14
DD_FMT          equ     16
DD_SPT          equ     17
DD_DAT          equ     26
DD_NAM          equ     31

; dv_tab: X = the device table's first descriptor (carry set: no table)
dv_tabp         lda     devTab
                beq     dvt_no
                clrb
                tfr     d,x
                ldd     DTH_MAGIC,x     ; "TDEV", as Start-up made it
                cmpd    #$5444
                bne     dvt_no
                ldd     DTH_MAGIC+2,x
                cmpd    #$4556
                bne     dvt_no
                leax    DTH_SIZE,x
                andcc   #~CC_C
                rts
dvt_no          orcc    #CC_C
                rts

; dv_ent: A = a device number -> X = its descriptor, carry set: none
dv_ent          pshs    a
                bsr     dv_tabp
                puls    a
                bcs     dve_x
                cmpa    #DEV_MAX
                bhs     dve_no
                ldb     #DEV_SIZE
                mul
                leax    d,x
                tst     DE_KIND,x
                beq     dve_no
                andcc   #~CC_C
dve_x           rts
dve_no          orcc    #CC_C
                rts

dv_nf           ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
io_devlist      pshs    a
                bsr     dv_tabp
                puls    a
                bcs     dv_nf
dl_l            cmpa    #DEV_MAX
                bhs     dv_nf
                pshs    a,x
                ldb     #DEV_SIZE
                mul
                leax    d,x
                tst     DE_KIND,x
                bne     dl_y
                puls    a,x
                inca
                bra     dl_l
dl_y            puls    a
                leas    2,s
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
io_devinfo      sta     dv_n,pcr
                stu     dv_u,pcr        ; (0.734) where to copy the name
                bsr     dv_ent
                bcs     dv_nf
                stx     dv_x,pcr
                clr     DV_N+mod_end,pcr ; (no name yet)
                lda     DE_KIND,x
                cmpa    #DK_DISK
                lbne    di_ok
                lda     curDrive        ; a disk: its first sector
                sta     dv_cur,pcr
                lda     DE_UNIT,x
                jsr     SetDevice
                ldd     #0
                leax    DV_S+mod_end,pcr
                jsr     ReadLSN
                pshs    cc
                lda     dv_cur,pcr      ; the drive as it was
                jsr     SetDevice
                puls    cc
                ldu     dv_x,pcr
                bcc     di_rd
                lda     DE_FLAGS,u      ; nothing read: no disk, or none
                anda    #~DF_MEDIA      ;   that can be read
                sta     DE_FLAGS,u
                clr     DE_FS,u
                bra     di_ok
di_rd           lda     DE_FLAGS,u
                ora     #DF_MEDIA
                sta     DE_FLAGS,u
                leay    DV_S+mod_end,pcr
                clr     DE_FS,u
                ldd     DD_TOT+1,y      ; RBF's: its size and track size
                bne     di_r1           ;   make sense
                tst     DD_TOT,y
                beq     di_ok
di_r1           lda     DD_TKS,y
                beq     di_ok
                cmpa    DD_SPT+1,y
                bne     di_ok
                lda     #FS_RBF
                sta     DE_FS,u
                ldd     DD_DSK,y        ; its identity
                std     DE_ID,u
                ldb     #5
                leax    DD_DAT,y
                leay    DE_DAT,u
di_dt           lda     ,x+
                sta     ,y+
                decb
                bne     di_dt
                leay    DV_S+mod_end,pcr
                ldd     DD_TOT,y        ; its size
                std     DE_TOT,u
                lda     DD_TOT+2,y
                sta     DE_TOT+2,u
                lda     DD_SPT+1,y      ; a floppy: its geometry, as read
                tst     DE_TRK,u
                beq     di_nm
                sta     DE_SPT,u
                ldb     #1
                lda     DD_FMT,y
                bita    #1
                beq     di_s1
                incb
di_s1           stb     DE_SIDES,u
di_nm           leax    DD_NAM,y        ; its name: the last letter's top
                leay    DV_N+mod_end,pcr ;   bit set
                ldb     #32
di_nl           lda     ,x+
                beq     di_ne
                bmi     di_nh
                sta     ,y+
                decb
                bne     di_nl
                bra     di_ne
di_nh           anda    #$7F
                sta     ,y+
di_ne           clr     ,y
di_ok           ldu     dv_u,pcr        ; (0.734) the name copied to U too:
                beq     di_o2           ;   on a MOOH or Color Computer 3
                leay    DV_N+mod_end,pcr ;  the library's memory is not
di_cu           lda     ,y+             ;   there once the call is over
                sta     ,u+
                bne     di_cu
di_o2           ldx     dv_x,pcr
                leay    DV_N+mod_end,pcr
                lda     dv_n,pcr        ; (back with its number in A)
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
io_devfind      stx     dv_f,pcr
                tstb
                bne     df_id
                tst     ,x              ; (nothing asked: nothing found)
                lbeq    dv_nf
                lda     1,x             ; a letter alone: "A" or "A:"
                beq     df_lt
                cmpa    #':'
                bne     df_sn
df_lt           lda     ,x
                anda    #$DF            ; (any case)
                clrb
df_ll           pshs    a,b
                tfr     b,a
                lbsr    dv_ent
                puls    a,b
                bcs     df_ln
                cmpa    DE_LTR,x
                beq     df_y
df_ln           incb
                cmpb    #DEV_MAX
                blo     df_ll
                ; (not a letter in use: a name of one letter, below)
df_sn           clrb                    ; a short name ("HD0")
df_sl           pshs    b
                tfr     b,a
                lbsr    dv_ent
                bcs     df_sx
                leay    DE_SNAME,x
                ldx     dv_f,pcr
                lbsr    dv_same
                bcc     df_sy
df_sx           puls    b
                incb
                cmpb    #DEV_MAX
                blo     df_sl
                clrb                    ; a volume's name: each disk read
df_vl           pshs    b
                tfr     b,a
                lbsr    dv_ent
                bcs     df_vx
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     df_vx
                lda     ,s
                lbsr    io_devinfo
                pshs    x
                ldx     dv_f,pcr
                lbsr    dv_same
                puls    x
                bcc     df_sy
df_vx           puls    b
                incb
                cmpb    #DEV_MAX
                blo     df_vl
                lbra    dv_nf
df_sy           lda     ,s              ; its descriptor again
                lbsr    dv_ent
                puls    a
                andcc   #~CC_C
                rts
df_y            tfr     b,a
                andcc   #~CC_C
                rts
df_id           clrb                    ; by disk ID: each disk read
df_il           pshs    b
                tfr     b,a
                lbsr    dv_ent
                bcs     df_ix
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     df_ix
                lda     ,s
                lbsr    io_devinfo
                lda     DE_FS,x
                cmpa    #FS_RBF
                bne     df_ix
                ldd     DE_ID,x
                cmpd    dv_f,pcr
                beq     df_sy
df_ix           puls    b
                incb
                cmpb    #DEV_MAX
                blo     df_il
                lbra    dv_nf

; dv_same: X = what was asked (ended by 0 or ":"), Y = a name (0-ended):
; carry clear when they are the same (any case)
dv_same         pshs    x,y
dsm_l           lda     ,x+
                cmpa    #':'
                bne     dsm_a
                clra
dsm_a           ldb     ,y+
                bsr     dsm_up
                exg     a,b
                bsr     dsm_up
                pshs    b
                cmpa    ,s+
                bne     dsm_no
                tsta
                bne     dsm_l
                puls    x,y
                andcc   #~CC_C
                rts
dsm_no          puls    x,y
                orcc    #CC_C
                rts
dsm_up          cmpa    #'a'
                blo     dsu_x
                cmpa    #'z'
                bhi     dsu_x
                suba    #$20
dsu_x           rts

dv_x            fdb     0
dv_u            fdb     0
dv_f            fdb     0
dv_cur          fcb     0
dv_n            fcb     0
