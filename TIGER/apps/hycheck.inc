; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hycheck.inc (2026-12-29) - Verify Disk's part for a HyFS drive: checked,
; and repaired if the user wants it (docs/hyfs.md, "Check and repair";
; tools/hyfs.py, repair(), is the reference). It reads and writes the drive's
; own sectors, past the RBF view (the HyFS module's table, +11 and +14).
;
; hc_run goes over the whole drive, twice: h_fix 0 counts, 1 repairs.
;   the folders from the root: an entry that names no file, a folder in
;     itself, or a file another entry has, is taken out; a file's folder
;     address, an entry's kind and a folder's count are put right
;   files no folder names: into a new folder, Lost Files
;   the map, the groups' table, the header and its copy
; What is damaged stays as it is, and then nothing is freed: its clusters
; are not known.
; h_sn: a bit a cluster, set when a file has it (pages of the pool).
;----------------------------------------------------------------------
HB_FD           equ     0               ; the folder being read: descriptor
HB_FB           equ     256             ;   and block
HB_D            equ     512             ; a file's descriptor
HB_I            equ     768             ; an index block; another folder's descriptor
HB_X            equ     1024            ; an extent block
HB_H            equ     1280            ; a map sector, the header
HB_N            equ     1536            ; another folder's block
HB_L            equ     1792            ; the lost files' descriptors
HB_SZ           equ     2048
HL_MAX          equ     128             ; lost files a time
HF_MAX          equ     16              ; folders deep
HF_SZ           equ     8               ; +0 folder +2 block +4 offset +6 count

; Z set: the drive is HyFS
hc_is           ldd     bv_fs
                beq     hci_n
                ldd     #0
                leax    mod_end+HB_H,pcr
                lbsr    h_rd
                bcs     hci_n
                leax    mod_end+HB_H,pcr
                ldd     ,x
                cmpd    #$4879          ; "Hy"
                bne     hci_x
                ldd     2,x
                cmpd    #$4653          ; "FS"
hci_x           rts
hci_n           andcc   #$FB
                rts

;----------------------------------------------------------------------
hycheck         leax    s_hbusy,pcr
                lbsr    busy_x
                leax    mod_end+HB_H,pcr
                lbsr    h_ok            ; the header sound, format 1, clusters
                lbcs    v_rerr          ;   of 256 bytes, 16-bit sectors
                lda     4,x
                deca
                ora     6,x
                ora     8,x
                ora     9,x
                ora     12,x
                ora     13,x
                ora     $80,x
                ora     $81,x
                ora     $84,x
                lbne    v_rerr
                ldd     10,x
                std     h_ns,pcr
                ldd     14,x
                std     h_root,pcr
                ldd     $82,x
                std     h_zs,pcr
                ldd     $85,x
                std     h_nc,pcr
                lbeq    v_rerr
                ldd     $8C,x
                std     h_map,pcr
                ldd     $8E,x
                std     h_gr,pcr
                stb     h_pg,pcr        ; (32 at most)
                lbsr    hc_mem
                bcc     hcy_1
                lda     dt_h            ; no room: the deskTop goes, read again
                cmpa    #$FF            ;   when this is done (as LdDeskAcc)
                beq     hcy_nm
                inc     da_evdt
                jsr     dt_evict
                lbsr    hc_mem
                bcc     hcy_1
hcy_nm          ldx     #NO_MEMORY
                ldy     #0
                jsr     ErrorBox
                lbra    v_x
hcy_1           clr     h_fix,pcr
                lbsr    hc_run
                lbcs    hcy_err
                ldd     h_ne,pcr
                addd    h_nl,pcr
                addd    h_nm,pcr
                bne     hcy_bad
                leax    dlg_ok,pcr
                ldd     h_nu,pcr
                beq     hcy_d
                leax    dlg_hleft,pcr
hcy_d           bra     hcy_end
hcy_bad         leax    h_s1,pcr
                stx     <a2
                ldd     h_ne,pcr
                lbsr    num
                leax    h_s2,pcr
                stx     <a3
                ldd     h_nl,pcr
                lbsr    num
                leax    h_s3,pcr
                stx     <a4
                ldd     h_nm,pcr
                lbsr    num
                leax    dlg_hbad,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     hcy_q
                leax    s_hfix,pcr
                lbsr    busy_x
                lda     #1
                sta     h_fix,pcr
                bsr     hc_run
                bcs     hcy_err
                lda     #1
                sta     diskChanged
                leax    dlg_hdone,pcr
                ldd     h_nu,pcr
                beq     hcy_end
                leax    dlg_hleft,pcr
                bra     hcy_end
hcy_err         leax    dlg_rerr,pcr
hcy_end         pshs    x
                bsr     hc_give
                puls    x
                lbra    dlg_x
hcy_q           bsr     hc_give
                lbra    v_x

hc_mem          ldb     h_pg,pcr
                jsr     mm_alloc
                bcs     hcm_x
                stx     h_sn,pcr
hcm_x           rts
hc_give         ldx     h_sn,pcr
                beq     hcg_x
                ldb     h_pg,pcr
                jsr     mm_rel
                ldd     #0
                std     h_sn,pcr
hcg_x           rts

;----------------------------------------------------------------------
; the whole drive once. Carry set: it can't be read, or its root is gone
;----------------------------------------------------------------------
hc_run          leax    h_ne,pcr        ; the counters
                ldb     #h_cend-h_ne
hcr_c           clr     ,x+
                decb
                bne     hcr_c
                ldx     h_sn,pcr        ; no cluster used; past the last: used
                lda     h_pg,pcr
                clrb
                pshs    d
hcr_z           clr     ,x+
                puls    d
                subd    #1
                pshs    d
                bne     hcr_z
                puls    d
                ldd     h_nc,pcr
hcr_p           pshs    d
                lda     ,s
                lsra
                lsra
                lsra
                cmpa    h_pg,pcr
                puls    d
                bhs     hcr_r
                pshs    d
                lbsr    h_bit
                ora     ,x
                sta     ,x
                puls    d
                addd    #1
                bne     hcr_p
hcr_r           ldd     h_root,pcr      ; the folders
                std     h_par,pcr
                std     h_a,pcr
                lbsr    h_desc
                bcs     hcr_x
                lda     mod_end+HB_D+3,pcr
                cmpa    #2
                orcc    #1
                bne     hcr_x
                lbsr    h_root1
                leax    mod_end+HB_H,pcr ; the bootstrap area
                ldd     #0
                lbsr    h_rd
                bcs     hcr_x
                leax    mod_end+HB_H,pcr
                ldd     $12,x
                std     h_tmp,pcr
                ldy     $2D,x
                beq     hcr_t
                ldd     $2A,x
                lbsr    h_mrk
hcr_t           ldd     h_tmp,pcr       ; the temporary files
                beq     hcr_l
                std     h_a,pcr
                lbsr    h_tst
                bne     hcr_tb
                ldd     h_a,pcr
                lbsr    h_desc
                bcs     hcr_tb
                lbsr    h_take
                ldd     mod_end+HB_D+$3A,pcr
                std     h_tmp,pcr
                bra     hcr_t
hcr_tb          lbsr    h_dam
hcr_l           tst     h_deep,pcr      ; (files too deep to be seen are not lost)
                bne     hcr_m
                lbsr    h_lost
                lbcs    hcr_x
                tst     h_fix,pcr
                beq     hcr_m
                lbsr    h_lblk          ; (room for Lost Files' blocks)
hcr_m           lbsr    h_maps
                bcs     hcr_x
                tst     h_fix,pcr
                beq     hcr_ok
                lbsr    h_lfold
hcr_ok          andcc   #$FE
hcr_x           rts

; something damaged: left, and nothing is freed
h_dam           lda     #1
                sta     h_dmg,pcr
h_left          pshs    d
                ldd     h_nu,pcr
                addd    #1
                std     h_nu,pcr
                puls    d,pc
; one more wrong in the folders
h_bad           pshs    d
                ldd     h_ne,pcr
                addd    #1
                std     h_ne,pcr
                puls    d,pc

;----------------------------------------------------------------------
; the walk. h_root1: h_a, its descriptor read in HB_D, h_par the folder it
; belongs in: it and, a folder, all in it
;----------------------------------------------------------------------
h_root1         clr     h_dep,pcr
                lbsr    h_home
                lbsr    h_take
                bcs     hr1_x
                lda     mod_end+HB_D+3,pcr
                cmpa    #2
                bne     hr1_x
                bsr     h_push
h_walk          tst     h_dep,pcr
                beq     hr1_x
                bsr     h_fold
                bra     h_walk
hr1_x           rts

; h_a: a frame for this folder. (too deep: left)
h_push          lda     h_dep,pcr
                cmpa    #HF_MAX
                bhs     hps_no
                inc     h_dep,pcr
                bsr     h_top
                ldd     h_a,pcr
                std     ,u
                clra
                clrb
                std     2,u
                std     4,u
                std     6,u
                rts
hps_no          lda     #1
                sta     h_deep,pcr
                lbra    h_dam
; U = the frame on top
h_top           lda     h_dep,pcr
                deca
                ldb     #HF_SZ
                mul
                leau    h_frs,pcr
                leau    d,u
                rts

; the top folder, from where it is: until a folder in it is met (pushed) or
; its end (popped)
h_fold          bsr     h_top
                ldd     ,u
                leax    mod_end+HB_FD,pcr
                lbsr    h_rdc
                bcs     hf_bad
                bsr     h_top
                ldd     2,u
                leay    mod_end+HB_FD,pcr
                lbsr    h_blk
                bcs     hf_end
                leax    mod_end+HB_FB,pcr
                std     h_fbc,pcr
                lbsr    h_rdc
                bcs     hf_bad
                leax    mod_end+HB_FB,pcr
                lbsr    h_ok
                bcc     hf_ent
hf_bad          lbsr    h_dam           ; a block that can't be read: the rest
                dec     h_dep,pcr       ;   of the folder left
                rts
hf_end          tstb                    ; (B 1: its extents are damaged)
                bne     hf_bad
                bsr     h_top
                ldd     6,u             ; its count of entries
                cmpd    mod_end+HB_FD+$3A,pcr
                beq     hf_pop
                tst     h_fix,pcr
                beq     hf_ec           ; (counted once: below)
                std     mod_end+HB_FD+$3A,pcr
                ldd     #0
                std     mod_end+HB_FD+$38,pcr
                ldd     ,u
                leax    mod_end+HB_FD,pcr
                lbsr    h_wrs
hf_ec           lbsr    h_bad
hf_pop          dec     h_dep,pcr
                rts

hf_ent          bsr     h_top
                ldb     5,u
                cmpb    #$F0            ; (no entry is so short)
                bhs     hf_nb
                clra
                leax    mod_end+HB_FB,pcr
                leax    d,x
                tst     ,x
                bne     hf_e1
hf_nb           ldd     2,u             ; the next block
                addd    #1
                std     2,u
                clr     5,u
                lbra    h_fold
hf_e1           stx     h_ep,pcr
                lda     ,x              ; (an entry shorter than its head, or
                cmpa    #16             ;   past the block: damaged)
                blo     hf_bad
                adda    5,u
                bcs     hf_bad
                cmpa    #$FE
                bhi     hf_bad
                ldd     4,x
                bne     hf_rem
                ldd     6,x
                beq     hf_nx           ; a free one
                cmpd    h_nc,pcr
                bhs     hf_rem
                std     h_a,pcr
                lbsr    h_desc          ; what it names
                bcc     hf_e2
                tsta                    ; (A 0: no descriptor at all)
                beq     hf_rem
                lbsr    h_dam
                bra     hf_keep
hf_e2           ldd     h_a,pcr
                lbsr    h_tst
                bne     hf_rem          ; another entry has it, or it is one of
                lbsr    h_top           ;   the folders this is in
                ldd     ,u
                std     h_par,pcr
                cmpd    mod_end+HB_D+$22,pcr
                beq     hf_e3
                lbsr    h_named         ; its own folder has it: not here
                beq     hf_rem
hf_e3           lbsr    h_home
                ldx     h_ep,pcr        ; the entry's kind
                lda     mod_end+HB_D+3,pcr
                cmpa    8,x
                beq     hf_e4
                lbsr    h_bad
                sta     8,x
                bsr     hf_wr
hf_e4           lbsr    h_take
                bcs     hf_keep         ; (damaged: it stays, counted)
                bsr     hf_kept
                lda     mod_end+HB_D+3,pcr
                cmpa    #2
                lbeq    h_push
                lbra    hf_ent
hf_keep         bsr     hf_kept
                lbra    hf_ent
hf_nx           bsr     hf_adv
                lbra    hf_ent
; out: the entries after it moved down
hf_rem          lbsr    h_bad
                tst     h_fix,pcr
                beq     hf_nx
                ldx     h_ep,pcr
                ldb     ,x
                pshs    b
                abx
                ldu     h_ep,pcr
                leay    mod_end+HB_FB+$FE,pcr
                sty     h_t,pcr
hfr_l           cmpx    h_t,pcr
                bhs     hfr_z
                lda     ,x+
                sta     ,u+
                bra     hfr_l
hfr_z           clr     ,u+
                dec     ,s
                bne     hfr_z
                puls    b
                bsr     hf_wr
                lbra    hf_ent
hf_kept         lbsr    h_top
                ldd     6,u
                addd    #1
                std     6,u
hf_adv          lbsr    h_top
                ldx     h_ep,pcr
                lda     5,u
                adda    ,x
                sta     5,u
                rts
; the folder's block written
hf_wr           tst     h_fix,pcr
                beq     hfw_x
                ldd     h_fbc,pcr
                leax    mod_end+HB_FB,pcr
                lbra    h_wrs
hfw_x           rts

; h_home: HB_D's folder address must be h_par
h_home          ldd     mod_end+HB_D+$20,pcr
                bne     hh_1
                ldd     mod_end+HB_D+$22,pcr
                cmpd    h_par,pcr
                beq     hh_x
hh_1            lbsr    h_bad
                tst     h_fix,pcr
                beq     hh_x
                ldd     #0
                std     mod_end+HB_D+$20,pcr
                ldd     h_par,pcr
                std     mod_end+HB_D+$22,pcr
                ldd     h_a,pcr
                leax    mod_end+HB_D,pcr
                lbra    h_wrs
hh_x            rts

; h_named: Z set if the folder HB_D says it is in has an entry for h_a
h_named         ldd     mod_end+HB_D+$20,pcr
                bne     hn_no
                ldd     mod_end+HB_D+$22,pcr
                std     h_nf,pcr
                cmpd    h_nc,pcr
                bhs     hn_no
                leax    mod_end+HB_I,pcr
                lbsr    h_descx
                bcs     hn_no
                lda     mod_end+HB_I+3,pcr
                cmpa    #2
                bne     hn_no
                ldd     #0
                std     h_ni,pcr
hn_b            ldd     h_ni,pcr
                leay    mod_end+HB_I,pcr
                lbsr    h_blk
                bcs     hn_no
                leax    mod_end+HB_N,pcr
                lbsr    h_rdc
                bcs     hn_no
                leax    mod_end+HB_N,pcr
                lbsr    h_ok
                bcs     hn_no
                clrb
hn_e            leax    mod_end+HB_N,pcr
                abx
                lda     ,x
                cmpa    #16
                blo     hn_nb
                ldy     6,x
                cmpy    h_a,pcr
                bne     hn_n
                ldy     4,x
                beq     hn_x            ; (Z)
hn_n            addb    ,x
                bcs     hn_nb
                cmpb    #$F0
                blo     hn_e
hn_nb           ldd     h_ni,pcr
                addd    #1
                std     h_ni,pcr
                bra     hn_b
hn_no           andcc   #$FB
hn_x            rts

;----------------------------------------------------------------------
; h_take: h_a's clusters (HB_D its descriptor): looked at, then marked.
; Carry set: damaged (left; none marked but its own)
;----------------------------------------------------------------------
h_take          clr     h_op,pcr
                bsr     h_each
                bcs     hk_bad
                inc     h_op,pcr
                clr     h_tw,pcr
                bsr     h_each
                tst     h_tw,pcr
                beq     hk_ok
                lbsr    h_left          ; clusters another file has too
hk_ok           andcc   #$FE
                rts
hk_bad          lbsr    h_dam
                ldd     h_a,pcr         ; (met again, it is another's)
                lbsr    h_bit
                ora     ,x
                sta     ,x
                orcc    #1
                rts
; D clusters from.. (Y how many): marked, the bootstrap area
h_mrk           pshs    d
                lda     #1
                sta     h_op,pcr
                clr     h_tw,pcr
                puls    d
                lbsr    h_one
                bcs     hmk_b
                tst     h_tw,pcr
                beq     hmk_x
hmk_b           lbsr    h_left
hmk_x           rts

; h_each: h_one for every run of clusters of HB_D's file
h_each          ldd     h_a,pcr
                ldy     #1
                lbsr    h_one
                bcs     he_x
                lda     mod_end+HB_D+$27,pcr
                beq     he_t
                deca
                bne     he_bad
                lda     mod_end+HB_D+$28,pcr ; index blocks
                bne     he_bad
                clr     h_ch,pcr
                ldd     mod_end+HB_D+$29,pcr
he_i            std     h_in,pcr
                beq     he_ok
                inc     h_ch,pcr        ; (255 records: 26 blocks at most)
                lda     h_ch,pcr
                cmpa    #40
                bhs     he_bad
                ldd     h_in,pcr
                ldy     #1
                lbsr    h_one
                bcs     he_x
                ldd     h_in,pcr
                leax    mod_end+HB_I,pcr
                lbsr    h_rdc
                bcs     he_x
                leax    mod_end+HB_I,pcr
                lbsr    h_ok
                bcs     he_x
                ldd     ,x
                cmpd    #$5249          ; "RI"
                bne     he_bad
                lda     3,x
                bne     he_bad
                leax    8,x
                ldb     #10
                bsr     he_recs
                bcs     he_x
                ldd     mod_end+HB_I+4,pcr
                bra     he_i
he_t            leax    mod_end+HB_D+$40,pcr
                ldb     #7
                bra     he_recs
he_ok           andcc   #$FE
he_x            rts
he_bad          orcc    #1
                rts
; X = B records' entries
he_recs         stb     h_rn,pcr
                stx     h_rp,pcr
hrc_l           ldx     h_rp,pcr
                lda     9,x
                bita    #1
                beq     hrc_n
                lda     8,x
                beq     hrc_n
                cmpa    #$80
                beq     hrc_x
                cmpa    #2
                bhi     he_bad
                pshs    a
                leax    10,x
                bsr     he_ext
                puls    a
                bcs     he_x
                deca
                beq     hrc_n
                ldx     h_rp,pcr
                leax    16,x
                bsr     he_ext
                bcs     he_x
hrc_n           ldx     h_rp,pcr
                leax    24,x
                stx     h_rp,pcr
                dec     h_rn,pcr
                bne     hrc_l
                bra     he_ok
hrc_x           lda     10,x            ; extent blocks
                bne     he_bad
                ldd     11,x
                clr     h_xc,pcr
hrx_l           std     h_xb,pcr
                beq     hrc_n
                inc     h_xc,pcr        ; (a chain that bites its tail)
                beq     he_bad
                ldy     #1
                bsr     h_one
                bcs     he_x
                ldd     h_xb,pcr
                lbsr    h_rx
                bcs     he_x
hrx_e           beq     hrx_n
                pshs    b,x
                bsr     he_ext
                puls    b,x
                bcs     he_x
                leax    6,x
                decb
                bra     hrx_e
hrx_n           lda     mod_end+HB_X+3,pcr
                lbne    he_bad
                ldd     mod_end+HB_X+4,pcr
                bra     hrx_l
; X = an extent: h_one
he_ext          tst     ,x
                lbne    he_bad
                lda     3,x             ; (bit 23: not written yet)
                anda    #$7F
                lbne    he_bad
                ldy     4,x
                ldd     1,x
; h_one: D = a cluster, Y = how many. h_op 0: they are in the zone; 1: marked
; (h_tw: one had been); 2: free here and used in the drive's map. Carry: no
h_one           std     h_oc,pcr
                sty     h_on,pcr
                addd    h_on,pcr
                bcs     ho_no
                cmpd    h_nc,pcr
                bhi     ho_no
                lda     h_op,pcr
                beq     ho_ok
ho_l            ldd     h_on,pcr
                beq     ho_ok
                subd    #1
                std     h_on,pcr
                ldd     h_oc,pcr
                lbsr    h_bit
                bita    ,x
                beq     ho_1
                ldb     h_op,pcr
                cmpb    #2
                beq     ho_no
                inc     h_tw,pcr
                bne     ho_2
                dec     h_tw,pcr
                bra     ho_2
ho_1            ldb     h_op,pcr
                cmpb    #2
                beq     ho_t
                ora     ,x
                sta     ,x
                bra     ho_2
ho_t            ldd     h_oc,pcr
                lbsr    h_used
                bcs     ho_no
                beq     ho_no
ho_2            ldd     h_oc,pcr
                addd    #1
                std     h_oc,pcr
                bra     ho_l
ho_ok           andcc   #$FE
                rts
ho_no           orcc    #1
                rts
; D = an extent block's cluster, read into HB_X -> X = its extents, B how
; many (Z)
h_rx            leax    mod_end+HB_X,pcr
                lbsr    h_rdc
                bcs     hx_x
                leax    mod_end+HB_X,pcr
                lbsr    h_ok
                bcs     hx_x
                ldd     ,x
                cmpd    #$5258          ; "RX"
                bne     ho_no
                ldb     2,x
                cmpb    #41
                bhi     ho_no
                leax    8,x
                andcc   #$FE
                tstb
hx_x            rts

; h_blk: Y = a folder's descriptor, D = a block's number -> D its cluster.
; Carry set: past its last (B 0), or its extents are damaged (B 1)
h_blk           std     h_bn,pcr
                lda     $27,y
                bne     hb_bad
                lda     $49,y           ; (its record 0; none: empty)
                bita    #1
                beq     hb_end
                ldd     h_bn,pcr
                cmpd    $41,y           ; (its size / 256)
                bhs     hb_end
                lda     $48,y
                beq     hb_bad
                leax    $4A,y
                cmpa    #$80
                beq     hb_x
                pshs    a
                bsr     hb_e
                puls    a
                bcc     hb_got
                deca
                beq     hb_bad
                leax    6,x
                bsr     hb_e
                bcc     hb_got
hb_bad          ldb     #1
                orcc    #1
                rts
hb_end          clrb
                orcc    #1
                rts
hb_x            tst     ,x
                bne     hb_bad
                ldd     1,x
                clr     h_xc,pcr
hbx_l           beq     hb_bad
                inc     h_xc,pcr
                beq     hb_bad
                cmpd    h_nc,pcr
                bhs     hb_bad
                lbsr    h_rx
                bcs     hb_bad
hbx_e           beq     hbx_n
                pshs    b
                bsr     hb_e
                puls    b
                bcc     hb_got
                leax    6,x
                decb
                bra     hbx_e
hbx_n           ldd     mod_end+HB_X+4,pcr
                bra     hbx_l
hb_got          ldd     h_t,pcr
                cmpd    h_nc,pcr
                bhs     hb_bad
                andcc   #$FE
                rts
; X = an extent: is h_bn in it? Carry clear: h_t the cluster; set: h_bn less it
hb_e            ldd     h_bn,pcr
                cmpd    4,x
                bhs     hbe_n
                addd    1,x
                std     h_t,pcr
                andcc   #$FE
                rts
hbe_n           subd    4,x
                std     h_bn,pcr
                orcc    #1
                rts

;----------------------------------------------------------------------
; h_lost: files no folder names: a sound descriptor, its clusters used in
; the drive's map and by nothing here. Folders first (those no other lost
; folder has), as the files in them are theirs. Carry: a read error
;----------------------------------------------------------------------
h_lost          ldd     #$FFFF
                std     h_mg,pcr
                clr     h_ps,pcr
hl_pass         ldd     #0
                std     h_lc,pcr
hl_l            ldd     h_lc,pcr        ; eight at once: nothing to look for?
                andb    #7
                bne     hl_o
                ldd     h_lc,pcr
                lbsr    h_used          ; (X = the map's byte)
                lbcs    hl_x
                ldb     ,x
                comb
                pshs    b
                ldd     h_lc,pcr
                lbsr    h_bit
                puls    a
                ora     ,x
                inca
                bne     hl_o
                ldd     h_lc,pcr
                addd    #7
                std     h_lc,pcr
                lbra    hl_n
hl_o            ldd     h_lc,pcr
                lbsr    h_tst
                lbne    hl_n
                ldd     h_lc,pcr
                lbsr    h_used
                lbcs    hl_x
                lbeq    hl_n
                ldd     h_lc,pcr
                std     h_a,pcr
                lbsr    h_desc
                bcs     hl_n
                lda     mod_end+HB_D+3,pcr
                ldb     h_ps,pcr
                cmpb    #2
                beq     hl_f
                cmpa    #2
                bne     hl_n
                bra     hl_1
hl_f            cmpa    #1
                bne     hl_n
hl_1            lda     #2
                sta     h_op,pcr
                lbsr    h_each
                bcs     hl_n
                tst     h_ps,pcr
                bne     hl_2
                lbsr    h_named         ; in another lost folder: with that one
                bne     hl_2
                ldd     h_nf,pcr
                cmpd    h_a,pcr
                beq     hl_2
                lbsr    h_tst
                beq     hl_n
hl_2            ldd     h_nl,pcr
                cmpd    #HL_MAX
                blo     hl_3
                lbsr    h_dam           ; (more than fit: they stay used, for
                bra     hl_n            ;   the next time)
hl_3            aslb
                rola
                leax    mod_end+HB_L,pcr
                leax    d,x
                ldd     h_a,pcr
                std     ,x
                ldd     h_nl,pcr
                addd    #1
                std     h_nl,pcr
                ldd     mod_end+HB_D+$22,pcr ; (its folder is set later)
                std     h_par,pcr
                clr     mod_end+HB_D+$20,pcr
                clr     mod_end+HB_D+$21,pcr
                lbsr    h_root1
hl_n            ldd     h_lc,pcr
                addd    #1
                std     h_lc,pcr
                cmpd    h_nc,pcr
                lblo    hl_l
                inc     h_ps,pcr
                lda     h_ps,pcr
                cmpa    #3
                lblo    hl_pass
                andcc   #$FE
hl_x            rts

; h_lblk: blocks for the lost files' entries, 8 in each: a free run (in the
; drive's map too), marked, written. h_lr its first cluster, h_ln how many
; (0: nothing lost, or no such run)
h_lblk          clr     h_ln,pcr
                ldd     h_nl,pcr
                beq     hlb_x
                addd    #7
                lsra
                rorb
                lsrb
                lsrb
                stb     h_t,pcr
                ldd     #0
                std     h_lc,pcr
hlb_s           clr     h_t+1,pcr       ; how many in a row
hlb_l           ldd     h_lc,pcr
                cmpd    h_nc,pcr
                bhs     hlb_no
                lbsr    h_tst
                bne     hlb_u
                ldd     h_lc,pcr
                lbsr    h_used
                bcs     hlb_no
                bne     hlb_u
                ldd     h_lc,pcr
                addd    #1
                std     h_lc,pcr
                inc     h_t+1,pcr
                lda     h_t+1,pcr
                cmpa    h_t,pcr
                blo     hlb_l
                ldd     h_lc,pcr        ; found: it ends before h_lc
                subb    h_t,pcr
                sbca    #0
                std     h_lr,pcr
                lda     h_t,pcr
                sta     h_ln,pcr
                tfr     a,b
                clra
                tfr     d,y
                ldd     h_lr,pcr
                lbsr    h_mrk
                bra     hlb_w
hlb_u           ldd     h_lc,pcr
                addd    #1
                std     h_lc,pcr
                bra     hlb_s
hlb_no          lbsr    h_left
hlb_x           rts
hlb_w           clr     h_li,pcr        ; the file
hlw_b           leax    mod_end+HB_FB,pcr
                stx     h_ep,pcr
                clrb
hlw_c           clr     ,x+
                decb
                bne     hlw_c
hlw_e           ldb     h_li,pcr
                clra
                cmpd    h_nl,pcr
                bhs     hlw_w
                leax    mod_end+HB_L,pcr
                abx
                abx
                ldd     ,x
                std     h_a,pcr
                lbsr    h_desc
                bcs     hlw_n
                ldu     h_ep,pcr
                ldd     h_a,pcr
                std     6,u
                lda     mod_end+HB_D+3,pcr
                sta     8,u
                lda     mod_end+HB_D+$24,pcr
                sta     10,u
                ldd     mod_end+HB_D+$2B,pcr
                std     11,u
                ldd     mod_end+HB_D+$2D,pcr
                std     13,u
                bsr     h_name
hlw_n           inc     h_li,pcr
                lda     h_li,pcr
                bita    #7
                bne     hlw_e
hlw_w           ldb     h_li,pcr        ; the block
                decb
                lsrb
                lsrb
                lsrb
                clra
                addd    h_lr,pcr
                leax    mod_end+HB_FB,pcr
                lbsr    h_wrs
                ldb     h_li,pcr
                clra
                cmpd    h_nl,pcr
                blo     hlw_b
                rts
; U = an entry: "Found n" (h_li + 1), its hash, its length; h_ep the next
h_name          leay    15,u
                leax    s_found,pcr
hna_l           lda     ,x+
                beq     hna_d
                sta     ,y+
                bra     hna_l
hna_d           ldb     h_li,pcr
                incb
                clr     h_t,pcr
                lda     #'0
hna_h           cmpb    #100
                blo     hna_h1
                subb    #100
                inca
                bra     hna_h
hna_h1          cmpa    #'0
                beq     hna_t0
                sta     ,y+
                inc     h_t,pcr
hna_t0          lda     #'0
hna_t           cmpb    #10
                blo     hna_t1
                subb    #10
                inca
                bra     hna_t
hna_t1          cmpa    #'0
                bne     hna_t2
                tst     h_t,pcr
                beq     hna_o
hna_t2          sta     ,y+
hna_o           addb    #'0
                stb     ,y+
                sty     h_ep,pcr
                tfr     y,d
                pshs    u
                subd    ,s++
                stb     ,u
                subb    #15
                stb     1,u
                pshs    b
                leax    15,u
                ldd     #0
hna_c           pshs    a               ; h rotated left 5, then the byte
                lda     #5
                sta     h_t,pcr
                puls    a
hna_r           aslb
                rola
                adcb    #0
                dec     h_t,pcr
                bne     hna_r
                std     2,u
                ldb     ,x+             ; (capitals: a-z)
                cmpb    #'a
                blo     hna_u
                cmpb    #'z
                bhi     hna_u
                subb    #32
hna_u           eorb    3,u
                lda     2,u
                dec     ,s
                bne     hna_c
                std     2,u
                puls    b,pc

; h_lfold: the folder Lost Files (or 2 to 9), the blocks its first ones. (No
; folder: the blocks and files stay used, for the next time)
h_lfold         tst     h_ln,pcr
                lbeq    hlf_x
                lbsr    hc_give         ; (room for File Tools and HyFS Write)
                jsr     OpenDisk
                bcs     hlf_no
                ldd     #0              ; in the root
                jsr     SetCurDir
                bcs     hlf_no
                lda     #'1
                sta     h_li,pcr
                leax    s_lost,pcr
hlf_m           stx     <r0
                pshs    x
                jsr     MakeSubDir
                puls    x
                bcc     hlf_1
                leax    s_lost2,pcr
                inc     h_li,pcr
                lda     h_li,pcr
                sta     s_lost2n,pcr
                cmpa    #'9
                bls     hlf_m
hlf_no          lbra    h_left
hlf_1           stx     <r6
                jsr     FindFile
                bcs     hlf_no
                lda     dirEntryBuf+OFF_DE_TR_SC ; (its descriptor's sector)
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                subd    h_zs,pcr
                std     h_a,pcr
                lbsr    h_desc
                bcs     hlf_no
                leau    mod_end+HB_D,pcr ; its record 0: our run, then its own
                lda     $27,u
                bne     hlf_no
                lda     $48,u
                cmpa    #1
                bhi     hlf_no
                inca
                sta     $48,u
                cmpa    #1
                beq     hlf_2
                ldd     $4A,u           ; (extent A to B)
                std     $50,u
                ldd     $4C,u
                std     $52,u
                ldd     $4E,u
                std     $54,u
hlf_2           clr     $4A,u
                ldd     h_lr,pcr
                std     $4B,u
                clr     $4D,u
                clr     $4E,u
                lda     h_ln,pcr
                sta     $4F,u
                clra                    ; its size: 256 a block
                ldb     h_ln,pcr
                addd    $41,u
                std     $41,u
                std     $2C,u
                clr     $40,u
                clr     $43,u
                clr     $2B,u
                clr     $2E,u
                lda     #1
                sta     $49,u
                sta     $26,u
                ldd     h_nl,pcr
                addd    $3A,u
                std     $3A,u
                ldd     h_a,pcr
                std     h_par,pcr
                leax    ,u
                lbsr    h_wrs
                lbcs    hlf_no
                clr     h_li,pcr        ; and each file its folder
hlf_f           ldb     h_li,pcr
                clra
                cmpd    h_nl,pcr
                bhs     hlf_x
                leax    mod_end+HB_L,pcr
                abx
                abx
                ldd     ,x
                std     h_a,pcr
                lbsr    h_desc
                bcs     hlf_n
                lda     mod_end+HB_D+9,pcr ; (not in the Trash)
                anda    #$FD
                sta     mod_end+HB_D+9,pcr
                ldd     h_par,pcr
                std     mod_end+HB_D+$22,pcr
                ldd     #0
                std     mod_end+HB_D+$20,pcr
                ldd     h_a,pcr
                leax    mod_end+HB_D,pcr
                lbsr    h_wrs
hlf_n           inc     h_li,pcr
                bra     hlf_f
hlf_x           rts

;----------------------------------------------------------------------
; h_maps: the drive's map as the files have it (damage: nothing freed), the
; groups' table, the header and its copy. h_nm: clusters wrong, and sectors
;----------------------------------------------------------------------
h_maps          ldd     #0
                std     h_fr,pcr
                std     h_g,pcr
hm_g            ldd     h_g,pcr
                addd    h_map,pcr
                leax    mod_end+HB_H,pcr
                lbsr    h_rd
                lbcs    hm_x
                ldd     #0
                std     h_run,pcr
                std     h_best,pcr
                std     h_gf,pcr
                sta     h_chg,pcr
                leau    mod_end+HB_H,pcr
                ldx     h_sn,pcr
                lda     h_g+1,pcr       ; (256 bytes a group)
                clrb
                leax    d,x
                clr     h_t,pcr         ; 256 bytes
hm_b            lda     ,x+
                tst     h_dmg,pcr
                beq     hm_1
                ora     ,u
hm_1            sta     h_t+1,pcr
                eora    ,u
                beq     hm_2
                inc     h_chg,pcr
                bne     hm_c
                dec     h_chg,pcr
hm_c            lsla                    ; each bit that differs
                bcc     hm_c1
                pshs    a
                ldd     h_nm,pcr
                addd    #1
                std     h_nm,pcr
                puls    a
hm_c1           tsta
                bne     hm_c
                lda     h_t+1,pcr
                sta     ,u
hm_2            leau    1,u
                ldb     #8              ; the free ones, the longest run
                lda     h_t+1,pcr
hm_r            lsla
                pshs    d
                bcs     hm_r0
                ldd     h_gf,pcr
                addd    #1
                std     h_gf,pcr
                ldd     h_run,pcr
                addd    #1
                std     h_run,pcr
                cmpd    h_best,pcr
                bls     hm_r1
                std     h_best,pcr
                bra     hm_r1
hm_r0           clr     h_run,pcr
                clr     h_run+1,pcr
hm_r1           puls    d
                decb
                bne     hm_r
                dec     h_t,pcr
                bne     hm_b
                tst     h_chg,pcr
                beq     hm_t
                tst     h_fix,pcr
                beq     hm_t
                ldd     h_g,pcr
                addd    h_map,pcr
                leax    mod_end+HB_H,pcr
                lbsr    h_wr
                lbcs    hm_x
hm_t            ldd     h_gf,pcr        ; the group's four bytes
                addd    h_fr,pcr
                std     h_fr,pcr
                ldd     h_g,pcr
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
                lsra
                rorb
                addd    h_gr,pcr
                addd    h_map,pcr
                std     h_t,pcr
                leax    mod_end+HB_X,pcr
                lbsr    h_rd
                lbcs    hm_x
                ldb     h_g+1,pcr
                lslb
                lslb
                leax    mod_end+HB_X,pcr
                abx
                ldd     h_gf,pcr
                cmpd    ,x
                bne     hm_tw
                ldd     h_best,pcr
                cmpd    2,x
                beq     hm_n
hm_tw           tst     h_chg,pcr       ; (counted with the map's)
                bne     hm_t1
                lbsr    hm_one
hm_t1           tst     h_fix,pcr
                beq     hm_n
                ldd     h_gf,pcr
                std     ,x
                ldd     h_best,pcr
                std     2,x
                ldd     h_t,pcr
                leax    mod_end+HB_X,pcr
                lbsr    h_wr
                lbcs    hm_x
hm_n            ldd     h_g,pcr
                addd    #1
                std     h_g,pcr
                cmpd    h_gr,pcr
                lblo    hm_g
                ldd     #0              ; the header, its copy
                leax    mod_end+HB_H,pcr
                lbsr    h_rd
                bcs     hm_x
                ldd     h_ns,pcr
                subd    #1
                leax    mod_end+HB_X,pcr
                lbsr    h_rd
                bcs     hm_x
                leau    mod_end+HB_H,pcr
                lda     $87,u
                bne     hm_h
                ldd     $88,u
                cmpd    h_fr,pcr
                bne     hm_h
                leax    mod_end+HB_X,pcr
                clrb
hm_cp           lda     ,u+
                cmpa    ,x+
                bne     hm_h
                decb
                bne     hm_cp
                bra     hm_ok
hm_h            ldd     h_nm,pcr        ; (only this wrong: counted)
                bne     hm_h1
                bsr     hm_one
hm_h1           tst     h_fix,pcr
                beq     hm_ok
                leax    mod_end+HB_H,pcr
                clr     $87,x
                ldd     h_fr,pcr
                std     $88,x
                lbsr    h_seal
                ldd     h_ns,pcr
                subd    #1
                lbsr    h_wr
                bcs     hm_x
                leax    mod_end+HB_H,pcr
                ldd     #0
                lbra    h_wr
hm_ok           andcc   #$FE
hm_x            rts
hm_one          ldd     h_nm,pcr
                addd    #1
                std     h_nm,pcr
                rts

;----------------------------------------------------------------------
; the small ones
;----------------------------------------------------------------------
; D = a cluster -> X = its byte in h_sn, A = its bit
h_bit           pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                ldx     h_sn,pcr
                leax    d,x
                puls    b
                andb    #7
                pshs    x
                leax    bits,pcr
                lda     b,x
                puls    x,pc
; D = a cluster: Z clear if a file has it
h_tst           bsr     h_bit
                bita    ,x
                rts
; D = a cluster: Z clear if the drive's map has it used. Carry: an error
; (its sector stays in HB_H, h_mg)
h_used          pshs    d
                lsra
                lsra
                lsra
                tfr     a,b
                clra
                cmpd    h_mg,pcr
                beq     hu_1
                std     h_mg,pcr
                addd    h_map,pcr
                leax    mod_end+HB_H,pcr
                lbsr    h_rd
                bcs     hu_x
hu_1            ldd     ,s
                anda    #7
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    mod_end+HB_H,pcr
                abx
                ldb     1,s
                andb    #7
                leau    bits,pcr
                lda     b,u
                andcc   #$FE
                bita    ,x
hu_x            leas    2,s
                rts
; D = a cluster: its descriptor into HB_D (h_descx: into X). Carry set: A 0,
; no descriptor; A 1, a damaged one
h_desc          leax    mod_end+HB_D,pcr
h_descx         pshs    x
                lbsr    h_rdc
                puls    x
                bcs     hd_1
                ldd     ,x
                cmpd    #$5244          ; "RD"
                bne     hd_0
                bsr     h_ok
                bcc     hd_x
hd_1            lda     #1
                orcc    #1
hd_x            rts
hd_0            clra
                orcc    #1
                rts
; X = a sector: carry set if its CRC is wrong. X kept
h_ok            bsr     h_crc
                cmpd    $FE,x
                beq     hd_k
                orcc    #1
                rts
hd_k            andcc   #$FE
                rts
h_seal          bsr     h_crc
                std     $FE,x
                rts
; X = a sector -> D = the CRC of its first 254 bytes. X kept
h_crc           pshs    x,u
                leau    ,x
                lda     #254
                sta     h_cn,pcr
                ldd     #$FFFF
hq_l            eora    ,u+             ; t = high EOR the byte, EOR t / 16
                pshs    a
                lsra
                lsra
                lsra
                lsra
                eora    ,s
                sta     ,s
                lsla                    ; high = low EOR t x 16 EOR t / 8
                lsla
                lsla
                lsla
                pshs    a
                eorb    ,s
                lda     1,s
                lsra
                lsra
                lsra
                sta     ,s
                eorb    ,s+
                lda     ,s              ; low = t x 32 EOR t
                lsla
                lsla
                lsla
                lsla
                lsla
                eora    ,s+
                exg     a,b
                dec     h_cn,pcr
                bne     hq_l
                puls    x,u,pc
; D = a cluster, X = a sector: sealed and written
h_wrs           pshs    d
                bsr     h_seal
                puls    d
                addd    h_zs,pcr
; D = a sector's number, X = buffer: written, read (h_rdc: a cluster's)
h_wr            pshs    d
                ldd     bv_fs
                addd    #14
                bra     h_io
h_rdc           addd    h_zs,pcr
h_rd            pshs    d
                ldd     bv_fs
                addd    #11
h_io            std     h_vec,pcr
                puls    d
                pshs    x,y,u
                tfr     x,y
                tfr     d,x
                ldu     #1
                lda     curDrive
                clrb
                jsr     [h_vec,pcr]
                puls    x,y,u,pc

dlg_hbad        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,14
                fdb     s_hbad
                fcb     DBVARSTR,24,26
                fcb     a2
                fcb     DBVARSTR,24,36
                fcb     a3
                fcb     DBVARSTR,24,46
                fcb     a4
                fcb     DBTXTSTR,16,60
                fdb     s_hask
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_hdone       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_hdone
                fcb     OK,17,72
                fcb     0
dlg_hleft       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_hl1
                fcb     DBTXTSTR,16,32
                fdb     s_hl2
                fcb     DBTXTSTR,16,44
                fdb     s_hl3
                fcb     OK,17,72
                fcb     0
s_hbusy         fcn     "Checking the drive..."
s_hfix          fcn     "Repairing the drive..."
s_hbad          fcn     "This drive needs repair:"
s_hask          fcn     "Repair it now?"
s_hdone         fcn     "The drive is repaired."
s_hl1           fcn     "Some damage could not be"
s_hl2           fcn     "repaired. Copy your files"
s_hl3           fcn     "to another drive soon."
s_found         fcn     "Found "
s_lost          fcn     "Lost Files"
s_lost2         fcc     "Lost Files "
s_lost2n        fcb     '2,0
h_s1            fcc     "Names: "       ; 7, then the number (num)
                zmb     9
h_s2            fcc     "Files: "
                zmb     9
h_s3            fcc     "Space: "
                zmb     9

h_ns            fdb     0               ; the volume: sectors, root, the zone's
h_root          fdb     0               ;   first, its clusters, the map's first,
h_zs            fdb     0               ;   its groups
h_nc            fdb     0
h_map           fdb     0
h_gr            fdb     0
h_pg            fcb     0               ; h_sn's pages
h_sn            fdb     0
h_fix           fcb     0
h_ne            fdb     0               ; wrong: in the folders, lost files,
h_nl            fdb     0               ;   in the map; what must stay
h_nm            fdb     0
h_nu            fdb     0
h_dmg           fcb     0
h_deep          fcb     0
h_ln            fcb     0
h_cend          equ     *
h_a             fdb     0
h_par           fdb     0
h_tmp           fdb     0
h_fbc           fdb     0
h_ep            fdb     0
h_t             fdb     0
h_nf            fdb     0
h_ni            fdb     0
h_op            fcb     0
h_tw            fcb     0
h_ch            fcb     0
h_in            fdb     0
h_rn            fcb     0
h_rp            fdb     0
h_xc            fcb     0
h_xb            fdb     0
h_oc            fdb     0
h_on            fdb     0
h_bn            fdb     0
h_mg            fdb     0
h_ps            fcb     0
h_lc            fdb     0
h_lr            fdb     0
h_li            fcb     0
h_fr            fdb     0
h_g             fdb     0
h_run           fdb     0
h_best          fdb     0
h_gf            fdb     0
h_chg           fcb     0
h_cn            fcb     0
h_vec           fdb     0
h_dep           fcb     0
h_frs           zmb     HF_MAX*HF_SZ
