; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; newhome.asm - "New Home" (2026-12-31): the folder of an account that signs in
; for the first time, User/<name>, with its folders and the samples in them. Run
; by Start-up after the sign-in and Set Up (apps/startup.asm), at every start:
; it looks, and has nothing to do but for a new account.
;
; Out of Set Up and the User Manager (apps/accounts.inc): on a stock 64K started
; from a HyFS drive there was no room beside Set Up for what writes to the drive,
; and the first account got no folder at all.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "tmsyms.inc"    ; md_free, kd_tab, kd_end, ftg_ix, bv_fs

NLEN            equ     15              ; an account's name (apps/users.asm)
SX0             equ     60              ; the box
SX1             equ     195
SY0             equ     84
SY1             equ     105
NAMEN           equ     28              ; a file's
FD_SIZ          equ     $09             ; a descriptor's: the size (4)
FD_SEG          equ     $10             ;   the runs: sector (3), how many (2)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     3*256
mod_name        fcs     "New Home"

da_start        clr     utilCmd
                clr     daReply
                leax    k_sess,pcr      ; who is signed in
                leay    u_val,pcr
                ldb     #1
                IO      IO_RGET
                bcs     da_x
                lda     u_val,pcr
                adda    #'0
                sta     k_num,pcr
                leax    k_user,pcr      ; the name
                leay    u_val,pcr
                ldb     #NLEN+2
                IO      IO_RGET
                bcs     da_x
                clr     u_name+NLEN,pcr
                tst     u_name,pcr
                beq     da_x
                lda     sysDrv
                jsr     SetDevice
                jsr     OpenDisk
                bcs     da_x
                jsr     GetCurDir
                std     u_cd,pcr
                ldd     #0
                jsr     SetCurDir
                leax    s_user,pcr      ; a folder already?
                lbsr    mh_go
                bcs     da_new
                leax    u_name,pcr
                stx     <r6
                jsr     FindFile
                bcc     da_r
da_new          lbsr    say
                tst     mmuKind         ; a stock machine: the libraries Set Up and
                bne     da_mk           ;   Start-up used let go, else what writes to
                ldx     #kd_tab         ;   a HyFS drive finds no room
da_fr           jsr     md_free         ;   (loaded again when they are called)
                leax    6,x
                cmpx    #kd_end
                blo     da_fr
da_mk           lbsr    mkhome
da_r            ldd     u_cd,pcr
                jsr     SetCurDir
da_x            jmp     RstrAppl

;----------------------------------------------------------------------
; say: what goes on (25 seconds on a stock 64K, once an account), in a box on
; the desk; the deskTop, which comes next, draws all of the screen
;----------------------------------------------------------------------
say             jsr     UseSystemFont
                clra
                jsr     SetPattern
                ldd     #SY0*256+SY1
                sta     <r2L
                stb     <r2H
                ldd     #SX0
                std     <r3
                ldd     #SX1
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                clr     <currentMode
                leax    s_say,pcr
                stx     <r0
                lda     #SY0+14
                sta     <r1H
                ldd     #SX0+12
                std     <r11
                jmp     PutString

;----------------------------------------------------------------------
; mkhome: u_name's home on the system drive: User/<name>, and in it
; Documents, Pictures, Music and Downloads (a name already there: kept), the
; first three with what System/Examples has for them (2026-12-31)
;----------------------------------------------------------------------
mkhome          ldd     #0
                jsr     SetCurDir
                leax    s_user,pcr      ; USER (made if it is not there)
                bsr     mh_in
                bcs     mh_r
                leax    u_name,pcr
                bsr     mh_in
                bcs     mh_r
                jsr     GetCurDir
                std     u_home,pcr
                leax    s_doc,pcr
                bsr     mh_mk
                leax    s_pic,pcr
                bsr     mh_mk
                leax    s_mus,pcr
                bsr     mh_mk
                leax    s_dl,pcr
                bsr     mh_mk
                leax    s_doc,pcr
                lbsr    samples
                leax    s_pic,pcr
                lbsr    samples
                leax    s_mus,pcr
                lbsr    samples
mh_r            rts
; mh_mk: X = a name: a folder made here
mh_mk           stx     <r0
                jmp     MakeDir
; mh_in: X = a name: the folder made here if missing, and gone into.
; Carry set: neither.
mh_in           pshs    x
                stx     <r0
                jsr     MakeDir         ; (NAME_EXISTS: there already)
                puls    x
; mh_go: X = a name: that folder gone into. Carry set: none
mh_go           stx     <r6
                jsr     FindFile
                bcs     mi_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     mi_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                andcc   #~1
mi_x            rts
mi_no           orcc    #1
                rts

;----------------------------------------------------------------------
; samples: X = a folder's name: the files of System/Examples/<it> copied into
; the home's folder of that name. For small ones (under 64K): they are copied
; for every account. A file there already is kept; what can't be copied is left
; out, and the account has its folder all the same.
; Not by handles (include/file.inc): on a stock 64K their module leaves no room
; for what writes to a HyFS drive. As File Copy does it there (apps/filecopy.asm).
;----------------------------------------------------------------------
samples         stx     f_nm,pcr
                ldd     #0
                jsr     SetCurDir
                leax    s_sys,pcr
                lbsr    mh_go
                bcs     smp_x
                leax    s_exa,pcr
                lbsr    mh_go
                bcs     smp_x
                ldx     f_nm,pcr
                lbsr    mh_go
                bcs     smp_x           ; (no samples of this kind)
                jsr     GetCurDir
                std     f_dir,pcr
                ldd     u_home,pcr
                jsr     SetCurDir
                ldx     f_nm,pcr
                lbsr    mh_go
                bcs     smp_x
                ldd     #0
                std     f_ix,pcr
smp_l           bsr     next
                bcs     smp_x
                beq     smp_l           ; (a free place, "." or "..")
                lbsr    copy
                bra     smp_l
smp_x           rts

; next: the entry f_ix of the folder f_dir -> n_nm its name, f_fd its
; descriptor; Z set: no file's. Carry set: the end (or an error)
next            ldd     f_dir,pcr
                leax    b_src,pcr
                jsr     ReadLSN
                bcs     nx_x
                ldd     f_ix,pcr        ; 8 to a sector, 32 bytes each
                aslb
                rola
                aslb
                rola
                aslb
                rola
                aslb
                rola
                aslb
                rola
                cmpd    b_src+FD_SIZ+2,pcr
                bhs     nx_end
                pshs    b               ; its place in the sector
                tfr     a,b
                clra
                leay    b_src+FD_SEG,pcr
                bsr     sec_at
                bcs     nx_p
                leax    b_dat,pcr
                jsr     ReadLSN
nx_p            puls    b               ; (the carry kept)
                bcs     nx_x
                ldx     f_ix,pcr
                leax    1,x
                stx     f_ix,pcr
                leax    b_dat,pcr
                abx
                ldd     30,x            ; (its descriptor: 16 bits, as ReadLSN's)
                std     f_fd,pcr
                lda     ,x
                anda    #$7F
                beq     nx_x
                cmpa    #'.
                beq     nx_x
                leay    n_nm,pcr
                ldb     #NAMEN
nx_c            lda     ,x
                anda    #$7F
                sta     ,y+
                tst     ,x+
                bmi     nx_z
                decb
                bne     nx_c
nx_z            clr     ,y
                andcc   #~5             ; (Z and C clear)
                rts
nx_end          orcc    #1
nx_x            rts

; sec_at: D = a file's sector from 0, Y = its runs -> D = where it is. Carry
; set: it hasn't that many
sec_at          ldx     3,y
                beq     sa_no
                cmpd    3,y
                blo     sa_y
                subd    3,y
                leay    5,y
                bra     sec_at
sa_y            addd    1,y
                andcc   #~1
                rts
sa_no           orcc    #1
                rts

; copy: the file f_fd as n_nm into the current folder
copy            ldd     f_fd,pcr
                leax    b_src,pcr
                jsr     ReadLSN
                lbcs    cp_x
                tst     b_src,pcr       ; a folder: not copied
                lbmi    cp_x
                ldd     b_src+FD_SIZ,pcr
                lbne    cp_x            ; (64K and more: neither)
                leax    n_nm,pcr
                stx     <r6
                jsr     FindFile
                lbcc    cp_x            ; there already
                leas    -NAMEN-1,s      ; the name on the stack: the program's
                leax    n_nm,pcr        ;   own pages may be lent for the call
                tfr     s,y
                ldb     #NAMEN+1
cp_n            lda     ,x+
                sta     ,y+
                decb
                bne     cp_n
                sts     <r0
                clra                    ; a plain file, empty
                lbsr    ft_mk
                leas    NAMEN+1,s       ; (the carry kept)
                bcs     cp_x
                stx     f_new,pcr
                ldb     b_src+FD_SIZ+2,pcr ; its size, and its sectors
                clra
                tst     b_src+FD_SIZ+3,pcr
                beq     cp_1
                addd    #1
cp_1            std     f_n,pcr
                beq     cp_x
                pshs    d
                ldd     b_src+FD_SIZ+2,pcr
                pshs    d
                ldd     #0
                pshs    d
                sts     <r0
                ldd     f_new,pcr
                lbsr    ft_sz
                leas    6,s
                bcs     cp_bad
                ldd     f_new,pcr
                leax    b_dst,pcr
                jsr     ReadLSN
                bcs     cp_bad
cp_l            ldd     f_n,pcr         ; from the last sector to the first
                subd    #1
                std     f_n,pcr
                bcs     cp_x            ; (all of it)
                leay    b_src+FD_SEG,pcr
                lbsr    sec_at
                bcs     cp_bad
                leax    b_dat,pcr
                jsr     ReadLSN
                bcs     cp_bad
                ldd     f_n,pcr
                leay    b_dst+FD_SEG,pcr
                lbsr    sec_at
                bcs     cp_bad
                bsr     wr_sec
                bcc     cp_l
cp_bad          leax    n_nm,pcr        ; no part of a file is left
                stx     <r0
                jmp     DeleteFile
cp_x            rts

; wr_sec: b_dat into sector D. On a HyFS drive whose writer isn't in memory (a
; stock 64K) past the view: a data sector is on the drive as it is
wr_sec          pshs    d
                leax    b_dat,pcr
                jsr     WriteLSN
                bcc     ws_x
                cmpx    #WR_PR_ON
                bne     ws_no
                ldd     bv_fs
                beq     ws_no
                addd    #14             ; (the HyFS module's rv_raww)
                puls    x
                pshs    d
                leay    b_dat,pcr
                ldu     #1
                lda     curDrive
                clrb
                jsr     [,s]
ws_x            leas    2,s
                rts
ws_no           orcc    #1
                bra     ws_x

; File Tools' 21 (FdMake) and 22 (FdSize), called as the Kernal's own are
ft_mk           leas    -2,s
                pshs    d,x,y,u
                ldb     #21*3
                jmp     ftg_ix
ft_sz           leas    -2,s
                pshs    d,x,y,u
                ldb     #22*3
                jmp     ftg_ix

s_sys           fcn     "System"
s_exa           fcn     "Examples"
f_nm            fdb     0               ; the folder's name
f_dir           fdb     0               ;   its samples' folder
f_ix            fdb     0               ;   the next entry there
f_fd            fdb     0               ; a file: its descriptor
f_new           fdb     0               ;   the copy's
f_n             fdb     0               ;   the sectors to go
u_home          fdb     0               ; the account's folder
n_nm            zmb     NAMEN+1
s_say           fcn     "Making your folders..."
s_user          fcn     "User"
s_doc           fcn     "Documents"
s_pic           fcn     "Pictures"
s_mus           fcn     "Music"
s_dl            fcn     "Downloads"
k_user          fcc     "Users/"
k_num           fcb     '1,0
k_sess          fcn     "Session/User"
u_cd            fdb     0
u_val           fcb     0               ; the account's flags, and its name
u_name          zmb     NLEN+1

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
; after the module
b_src           equ     mod_end         ; descriptors: what is copied, the copy
b_dst           equ     b_src+256
b_dat           equ     b_dst+256       ; a sector
