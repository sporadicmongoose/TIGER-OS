; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fdlib.asm - "Handles" (2026-12-29): files and folders by POSIX's calls
; (include/tty.inc, include/file.inc). Called through TTYCall ($9B00; tkIx = the
; call's number), every register as the caller left it.
;
; A handle (0-15) is a place in hd_tab: which open file (OF_) it is, so that
; dup's two share their position. The bytes go through one sector (fb) or, for
; whole sectors, straight to and from the caller's memory, by the Kernal's
; ReadLSN and WriteLSN: RBF and HyFS alike. What needs room on the disk or a
; folder changed is File Tools' (FdMake, FdSize, MakeDir, DeleteFile ...), which
; brings HyFS's writer in for it; sectors a file has already need no writer.
; A file gets room some sectors ahead, given back when it is closed; its size on
; the disk is brought up to date then, or by fsync.
;
; 0, 1 and 2 are the terminal's when a program starts (open begins at 3; dup2
; may put a file there). The terminal itself is "Terminal" (apps/terminal.asm),
; called for its handles through TTYCall 128 up.
;
; (2026-12-29) A pipe is two open files (one to read, one to write) and a ring
; of 256 bytes here. Nothing waits: no other program holds the other end yet.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "fhsyms.inc"
                include "iolib.inc"
                include "devtab.inc"
                include "tty.inc"
                include "file.inc"

AHEAD           equ     8               ; sectors a growing file gets ahead
NMAX            equ     28              ; a name's length

; an open file
OF_REFS         equ     0               ; handles that are it (0: free)
OF_KIND         equ     1               ; OK_
OF_MODE         equ     2               ; open's flags
OF_DRV          equ     3
OF_DSK          equ     4               ; (2) the disk's ID
OF_FD           equ     6               ; (2) its descriptor
OF_SIZ          equ     8               ; (4)
OF_POS          equ     12              ; (4)
OF_SECS         equ     16              ; (2) the sectors it has
OF_DTY          equ     18              ; its size on the disk isn't right
OF_R0           equ     19              ; (2) a run of its sectors: the first,
OF_RL           equ     21              ; (2)   where,
OF_RN           equ     23              ; (2)   how many (0: not known)
OF_BYTES        equ     25
OK_FILE         equ     1
OK_DIR          equ     2
OK_NULL         equ     3
OK_PIPE         equ     4               ; OF_DRV: which pipe; OF_MODE: which end
OK_TTY          equ     5               ; the terminal
PIPES           equ     2

; after the module
FM_TAB          equ     0
FM_BUF          equ     FM_TAB+TTY_HANDLES*OF_BYTES
FM_PIPE         equ     FM_BUF+256      ; the pipes' rings
FM_DATA         equ     FM_PIPE+PIPES*256

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     fd_exports      ; (the "entry": the export table)
                fdb     FM_DATA
mod_name        fcs     "Handles"
fd_exports      fdb     fd_main

; the caller's registers on the stack, from sp0
C_A             equ     0
C_B             equ     1
C_X             equ     2
C_Y             equ     4
C_U             equ     6

fd_main         pshs    d,x,y,u
                sts     sp0,pcr
                leau    keep,pcr        ; r0-r15
                ldx     #r0
fdm_1           ldd     ,x++
                std     ,u++
                cmpx    #r0+32
                blo     fdm_1
                tst     ready,pcr
                bne     fdm_2
                inc     ready,pcr       ; the first call: nothing open
                leax    mod_end+FM_TAB,pcr
                ldy     #FM_BUF
fdm_z           clr     ,x+
                leay    -1,y
                bne     fdm_z
                lbsr    tty_three
fdm_2           lda     curDrive
                sta     drv0,pcr
                ldd     rbf_dir
                std     dir0,pcr
                clr     moved,pcr
                ldb     tkIx
                cmpb    #FN_LAST
                bhi     fd_none
                leau    fd_tab,pcr
                clra
                leau    d,u
                stu     tgt,pcr
                ldd     [sp0,pcr]
                ldy     sp0,pcr
                ldx     C_X,y
                jsr     [tgt,pcr]
                bsr     back
                puls    d,x,y,u
                andcc   #$FE
                rts
fd_none         ldx     #NOT_AVAILABLE
; fd_err: X = the error, from any depth
fd_err          lds     sp0,pcr
                stx     C_X,s
                bsr     back
                puls    d,x,y,u
                orcc    #1
                rts
; the drive and folder as they were, r0-r15
back            tst     moved,pcr
                beq     bk_1
                lda     drv0,pcr
                jsr     SetDevice
                ldd     dir0,pcr
                jsr     SetCurDir
bk_1            leau    keep,pcr
                ldx     #r0
bk_2            ldd     ,u++
                std     ,x++
                cmpx    #r0+32
                blo     bk_2
                rts

fd_tab          lbra    f_open          ; 0
                lbra    f_close
                lbra    f_read
                lbra    f_write
                lbra    f_dup2
                lbra    f_getattr       ; 15
                lbra    f_setattr
                lbra    f_ioctl
                lbra    f_drain         ; 24
                lbra    f_flush
                lbra    f_flow
                lbra    f_break
                lbra    f_poll          ; 36
                lbra    fd_none         ; OPENPTY
                lbra    fd_none         ; SIGNAL
                lbra    f_lseek         ; 45
                lbra    f_stat
                lbra    f_fstat
                lbra    f_unlink
                lbra    f_rename
                lbra    f_mkdir         ; 60
                lbra    f_rmdir
                lbra    f_chdir
                lbra    f_getcwd
                lbra    f_opendir
                lbra    f_readdir       ; 75
                lbra    f_rewind
                lbra    f_trunc
                lbra    f_fsync
                lbra    f_dup
                lbra    f_pipe          ; 90
                lbra    fd_none
                lbra    fd_none
                lbra    fd_none
                lbra    f_end           ; 102: the Kernal's, a program ends
FN_LAST         equ     102

e_badf          ldx     #EBADF
                lbra     fd_err
e_inval         ldx     #EINVAL
                lbra     fd_err
e_isdir         ldx     #EISDIR
                lbra     fd_err
e_notdir        ldx     #ENOTDIR
                lbra     fd_err
e_acces         ldx     #EACCES
                lbra    fd_err

;----------------------------------------------------------------------
; handles
;----------------------------------------------------------------------
; A = a handle: U = its open file (or EBADF); X kept
of_get          cmpa    #TTY_HANDLES
                bhs     e_badf
                leau    hd_tab,pcr
                ldb     a,u
                beq     e_badf
; B = an open file's number, 1 up: U
of_at           decb
                lda     #OF_BYTES
                mul
                leau    mod_end+FM_TAB,pcr
                leau    d,u
                rts
; the same, and a plain file, or nothing there
of_file         bsr     of_get
                lda     OF_KIND,u
                cmpa    #OK_DIR
                beq     e_isdir
                rts
; a new open file: U, its number in of_n, cleared; EMFILE
of_new          leau    mod_end+FM_TAB,pcr
                ldb     #1
ofn_1           tst     OF_REFS,u
                beq     ofn_2
                leau    OF_BYTES,u
                incb
                cmpb    #TTY_HANDLES
                bls     ofn_1
e_mfile         ldx     #EMFILE
                lbra    fd_err
ofn_2           stb     of_n,pcr
                pshs    u
                ldb     #OF_BYTES
ofn_3           clr     ,u+
                decb
                bne     ofn_3
                puls    u,pc
; the lowest free handle from 3 on -> hd_n
hd_new          leax    hd_tab+3,pcr
                lda     #3
hdn_1           tst     ,x+
                beq     hdn_2
                inca
                cmpa    #TTY_HANDLES
                blo     hdn_1
                bra     e_mfile
hdn_2           sta     hd_n,pcr
                rts
; X, Y: two 0-ended strings; Z: the same
is_name         lda     ,x+
                cmpa    ,y+
                bne     isn_x
                tsta
                bne     is_name
isn_x           rts
s_tty           fcn     "/dev/tty"
s_cons          fcn     "/dev/console"
op_tty          leas    2,s
                lbsr    hd_new
                lbsr    of_new
                lda     #OK_TTY
                sta     OF_KIND,u
                lda     op_fl,pcr
                sta     OF_MODE,u
                lbra    hd_put

; 0, 1, 2: the terminal, one open file
tty_three       lbsr    of_new
                lda     #OK_TTY
                sta     OF_KIND,u
                lda     #O_RDWR
                sta     OF_MODE,u
                lda     #3
                sta     OF_REFS,u
                lda     of_n,pcr
                leax    hd_tab,pcr
                sta     ,x
                sta     1,x
                sta     2,x
                rts
; "Terminal"'s routines (TTYCall 128 + the call's number), the registers as
; they are given; an error goes out as ours
ttstub          macro
                jsr     TTYCall
                fcb     $80+\1
                lbcs    fd_err
                rts
                endm
tt_read         ttstub  TTY_READ
tt_write        ttstub  TTY_WRITE
tt_getattr      ttstub  TTY_GETATTR
tt_setattr      ttstub  TTY_SETATTR
tt_ioctl        ttstub  TTY_IOCTL
tt_drain        ttstub  TTY_DRAIN
tt_flush        ttstub  TTY_FLUSH
tt_flow         ttstub  TTY_FLOW
tt_break        ttstub  TTY_BREAK
tt_poll         ttstub  TTY_POLL

; hd_n is of_n's from now on, and the caller's A
hd_put          leax    hd_tab,pcr
                lda     hd_n,pcr
                ldb     of_n,pcr
                stb     a,x
                inc     OF_REFS,u
                ldx     sp0,pcr
                sta     C_A,x
                rts

f_dup           lbsr    of_get
                ldx     sp0,pcr
                lda     C_A,x
                leay    hd_tab,pcr
                ldb     a,y
                stb     of_n,pcr
               lbsr     hd_new
                bra     hd_put

f_dup2          lbsr    of_get          ; A becomes B as well
                ldx     sp0,pcr
                ldd     C_A,x
                cmpb    #TTY_HANDLES
                lbhs    e_badf
                cmpb    C_A,x
                beq     fd2_x
                leay    hd_tab,pcr
                lda     a,y
                pshs    d,u             ; its open file; the new handle
                tst     b,y
                beq     fd2_1
                tfr     b,a
                bsr     cl_one
fd2_1           puls    d,u
                leay    hd_tab,pcr
                sta     b,y
                inc     OF_REFS,u
fd2_x           rts

f_close         lbsr    of_get
                ldx     sp0,pcr
                lda     C_A,x
; A = a handle that is open: closed
cl_one          leay    hd_tab,pcr
                leay    a,y
                ldb     ,y
                clr     ,y
                lbsr    of_at
                dec     OF_REFS,u
                bne     cl_x
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    p_close
                cmpa    #OK_FILE
                bne     cl_x
                inc     OF_REFS,u       ; (an error on the way: closed as well)
                lbsr     f_sync
                dec     OF_REFS,u
cl_x            rts

; a program ends: all closed, whatever comes
f_end           lda     #TTY_HANDLES-1
fe_1            pshs    a
                leay    hd_tab,pcr
                tst     a,y
                beq     fe_2
                sts     sp1,pcr
                leax    fe_e,pcr        ; (an error comes back here)
                stx     errto,pcr
                bsr     cl_one
fe_2            puls    a
                deca
                bpl     fe_1
                clr     errto,pcr
                clr     errto+1,pcr
                leax    mod_end+FM_TAB,pcr
                ldy     #FM_BUF
fe_3            clr     ,x+
                leay    -1,y
                bne     fe_3
                clr     fb_dty,pcr
                clr     fb_on,pcr
                leax    pp_on,pcr
                ldb     #PIPES
fe_4            clr     ,x+
                decb
                bne     fe_4
                clr     ready,pcr
                rts
fe_e            lds     sp1,pcr
                clr     fb_dty,pcr
                clr     fb_on,pcr
                bra     fe_2

;----------------------------------------------------------------------
; the disk
;----------------------------------------------------------------------
; X = the disk's error: to the caller, or to f_end
dk_err          ldd     errto,pcr
                lbeq    fd_err
                pshs    d
                rts

; U = an open file: its drive the current one, if it isn't
dk_to           lda     OF_DRV,u
                cmpa    curDrive
                beq     dkt_x
                bsr     dk_drv
                ldd     curDirHead+RBF_DD_DSK
                cmpd    OF_DSK,u
                beq     dkt_x
                ldx     #ENODEV         ; (another disk in the drive)
                bra     dk_err
dkt_x           rts
; A = a drive: the current one, its disk looked at
dk_drv          inc     moved,pcr
                pshs    u
                jsr     SetDevice
                bcs     dk_err
                jsr     rbf_mount
                bcs     dk_err
                puls    u,pc

; D = a descriptor's place: read into diskBlkBuf
rd_fd           ldx     #diskBlkBuf
rd_sec          jsr     ReadLSN
                bcs     dk_err
                rts
; D = a sector, X = its bytes: written; on a HyFS drive without its writer past
; the view (a sector the file has: apps/iolreg.asm's way)
wr_sec          pshs    d,x,y,u
                jsr     WriteLSN
                bcc     wrs_x
                cmpx    #WR_PR_ON
                bne     dk_err
                ldd     bv_fs
                beq     dk_err
                addd    #14
                std     tgt,pcr
                ldx     ,s
                ldy     2,s
                ldu     #1
                lda     curDrive
                clrb
                jsr     [tgt,pcr]
                bcs     dk_err
wrs_x           puls    d,x,y,u,pc

; the buffer written if it has something new
fb_flush        tst     fb_dty,pcr
                beq     fbf_x
                clr     fb_dty,pcr
                pshs    a
                lda     fb_drv,pcr
                cmpa    curDrive
                beq     fbf_1
                bsr     dk_drv
fbf_1           puls    a
                ldd     fb_lsn,pcr
                leax    mod_end+FM_BUF,pcr
                bsr     wr_sec
fbf_x           rts
; and forgotten (File Tools may change what is on the disk)
fb_drop         bsr     fb_flush
                clr     fb_on,pcr
                rts

; D = a sector of the current drive: in the buffer; X = the buffer. A drive's
; other sector in it goes out first
fb_get          tst     fb_on,pcr
                beq     fbg_1
                cmpd    fb_lsn,pcr
                bne     fbg_1
                ldb     fb_drv,pcr
                cmpb    curDrive
                beq     fbg_x
                ldd     fb_lsn,pcr
fbg_1           bsr     fb_new
                ldd     fb_lsn,pcr
                clr     fb_on,pcr
                lbsr     rd_sec
                inc     fb_on,pcr
fbg_x           leax    mod_end+FM_BUF,pcr
                rts
; the same without reading it
fb_new          pshs    d
                lda     curDrive
                pshs    a
                bsr     fb_flush
                lda     ,s
                cmpa    curDrive
                beq     fbn_1
                lbsr    dk_drv
fbn_1           puls    a
                sta     fb_drv,pcr
                lda     #1
                sta     fb_on,pcr
                puls    d
                std     fb_lsn,pcr
                leax    mod_end+FM_BUF,pcr
                rts

; U = an open file, D = which of its sectors -> D = where
of_sec          pshs    d
                ldx     OF_RN,u
                beq     ofs_1
                subd    OF_R0,u
                blo     ofs_1
                cmpd    OF_RN,u
                bhs     ofs_1
                addd    OF_RL,u
                leas    2,s
                rts
ofs_1           ldd     OF_FD,u         ; through its descriptor
                lbsr    rd_fd
                ldy     #diskBlkBuf+RBF_FD_SEG
                ldd     #0
ofs_2           std     OF_R0,u
                ldx     3,y
                beq     ofs_n
                addd    3,y
                cmpd    ,s
                bhi     ofs_3
                leay    5,y
                cmpy    #diskBlkBuf+RBF_FD_SEG+48*5
                blo     ofs_2
ofs_n           ldd     #0
                std     OF_RN,u
                ldx     #STRUCT_MISMAT
                lbra    dk_err
ofs_3           stx     OF_RN,u
                ldd     1,y
                std     OF_RL,u
                puls    d
                subd    OF_R0,u
                addd    OF_RL,u
                rts

; the sectors in the descriptor in diskBlkBuf -> D
fd_secs         ldy     #diskBlkBuf+RBF_FD_SEG
                ldd     #0
fds_1           ldx     3,y
                beq     fds_x
                addd    3,y
                leay    5,y
                cmpy    #diskBlkBuf+RBF_FD_SEG+48*5
                blo     fds_1
fds_x           rts

; U = an open file: its size and the sectors it should have (D, at least) on
; the disk; every open file that is the same one knows
sz_put          pshs    d
                lbsr    dk_to
                lbsr    fb_drop
                puls    d
                ldx     OF_SIZ+2,u      ; (its record on the stack: near)
                pshs    d
                ldd     OF_SIZ,u
                pshs    d,x
                sts     <r0
                pshs    u
                ldd     OF_FD,u
                bsr     szp_go
                puls    u
                leas    6,s
                lbcs    dk_err
                clrb
                bra     of_all
szp_go          leas    -2,s            ; File Tools' call, as the Kernal's own
                pshs    d,x,y,u
                ldb     #22*3
                jmp     ftg_ix
; every open file with U's descriptor: its size; B = 0: X its sectors, nothing
; new and its run forgotten as well; B = 1: something new
of_all          stb     al_b,pcr
                stx     al_x,pcr
                leay    mod_end+FM_TAB,pcr
                lda     #TTY_HANDLES
ofa_1           pshs    a
                tst     OF_REFS,y
                beq     ofa_n
                ldd     OF_FD,y
                cmpd    OF_FD,u
                bne     ofa_n
                lda     OF_DRV,y
                cmpa    OF_DRV,u
                bne     ofa_n
                ldd     OF_SIZ,u
                std     OF_SIZ,y
                ldd     OF_SIZ+2,u
                std     OF_SIZ+2,y
                lda     al_b,pcr
                sta     OF_DTY,y
                bne     ofa_n
                ldd     al_x,pcr
                std     OF_SECS,y
                clr     OF_RN,y
                clr     OF_RN+1,y
ofa_n           leay    OF_BYTES,y
                puls    a
                deca
                bne     ofa_1
                rts

f_fsync         lbsr    of_file
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    e_inval
                cmpa    #OK_TTY
                lbeq    e_inval
                cmpa    #OK_FILE
                lbne    fbf_x
                lbsr    dk_to
                lbsr    fb_flush
                tst     OF_DTY,u
                lbeq    fbf_x
                ldd     OF_SECS,u       ; (its room ahead stays)
                lbra     sz_put
; closing: the room ahead given back
f_sync          lbsr    fb_flush
                bsr     sz_need
                cmpd    OF_SECS,u
                bne     fsy_1
                tst     OF_DTY,u
                lbeq    fbf_x
fsy_1           lda     OF_MODE,u
                bita    #O_WRONLY
                lbeq    fbf_x
                ldd     #0
                lbra     sz_put
; the sectors U's size needs -> D
sz_need         ldd     OF_SIZ+1,u
                tst     OF_SIZ+3,u
                beq     szn_x
                addd    #1
szn_x           rts

;----------------------------------------------------------------------
; read, write, lseek, ftruncate
;----------------------------------------------------------------------
; what is asked for: io_p the caller's bytes, io_n how many are left, io_t done
io_begin        lda     C_A,y
                lbsr    of_file
                ldy     sp0,pcr
                ldd     C_X,y
                std     io_p,pcr
                ldd     C_Y,y
                std     io_n,pcr
                ldd     #0
                std     io_t,pcr
                std     C_Y,y           ; (so far)
                rts
; the next piece: at most to the sector's end -> io_k, io_o its place in it, D =
; its sector in the file
io_piece        lda     OF_POS+3,u
                sta     io_o,pcr
                nega                    ; 256 less it (0: 256)
                tfr     a,b
                clra
                tstb
                bne     iop_1
                inca
iop_1           cmpd    io_n,pcr
                bls     iop_2
                ldd     io_n,pcr
iop_2           std     io_k,pcr
                ldd     OF_POS+1,u
                rts
; io_k bytes done
io_done         ldd     io_p,pcr
                addd    io_k,pcr
                std     io_p,pcr
                ldd     io_n,pcr
                subd    io_k,pcr
                std     io_n,pcr
                ldd     io_t,pcr
                addd    io_k,pcr
                std     io_t,pcr
                ldy     sp0,pcr
                std     C_Y,y
                ldd     OF_POS+2,u
                addd    io_k,pcr
                std     OF_POS+2,u
                bcc     iod_x
                inc     OF_POS+1,u
                bne     iod_x
                inc     OF_POS,u
iod_x           ldd     io_n,pcr
                rts

f_read          ldy     sp0,pcr
                lbsr     io_begin
                lda     OF_MODE,u
                bita    #O_RDONLY
                lbeq    e_badf
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    p_read
                cmpa    #OK_TTY
               lbeq     frd_tty
                cmpa    #OK_NULL
                beq     iod_x
                ldd     OF_SIZ+2,u      ; not past its end
                subd    OF_POS+2,u
                tfr     d,x
                ldd     OF_SIZ,u
                sbcb    OF_POS+1,u
                sbca    OF_POS,u
                bcs     frd_x           ; (the place is past it)
                pshs    d
                ldd     ,s++
                bne     frd_1           ; (64K or more)
                cmpx    io_n,pcr
                bhs     frd_1
                stx     io_n,pcr
frd_1           ldd     io_n,pcr
                beq     frd_x
                lbsr    dk_to
frd_l           lbsr     io_piece
                lbsr    of_sec
                std     io_s,pcr
                ldx     io_k,pcr        ; a whole sector the buffer doesn't have:
                cmpx    #256            ;   straight in
                bne     frd_b
                tst     fb_on,pcr
                beq     frd_w
                cmpd    fb_lsn,pcr
                beq     frd_b
frd_w           ldx     io_p,pcr
                lbsr    rd_sec
                bra     frd_n
frd_b           lbsr    fb_get
                ldb     io_o,pcr
                abx
                ldy     io_p,pcr
                bsr     io_copy
frd_n           lbsr     io_done
                bne     frd_l
frd_x           rts
; io_k bytes from X to Y
io_copy         ldd     io_k,pcr
                pshs    d
                lsra
                rorb
                beq     ioc_1
                pshs    u
                tfr     d,u
ioc_2           ldd     ,x++
                std     ,y++
                leau    -1,u
                cmpu    #0
                bne     ioc_2
                puls    u
ioc_1           puls    d
                lsrb
                bcc     ioc_x
                lda     ,x
                sta     ,y
ioc_x           rts

; (Y comes back in the caller's: Terminal's)
frd_tty         ldb     OF_MODE,u
                bsr     tty_io
                jsr     TTYCall
                fcb     $80+TTY_READ
                bra     ftt_y
fwr_tty         bsr     tty_io
                jsr     TTYCall
                fcb     $80+TTY_WRITE
ftt_y           lbcs    fd_err
                ldx     sp0,pcr
                sty     C_Y,x
                rts
; A = the handle, X = the caller's memory, Y = how many (io_begin took them)
tty_io          ldy     sp0,pcr
                lda     C_A,y
                ldx     io_p,pcr
                ldy     io_n,pcr
                rts

f_write         ldy     sp0,pcr
                lbsr    io_begin
                lda     OF_MODE,u
                bita    #O_WRONLY
                lbeq    e_badf
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    p_write
                cmpa    #OK_TTY
                beq     fwr_tty
                cmpa    #OK_FILE
                beq     fwr_1
                ldd     io_n,pcr        ; (nothing there: all taken)
                std     io_k,pcr
                lbra    io_done
fwr_1           ldd     io_n,pcr
               lbeq     frd_x
                lbsr    dk_to
                lda     OF_MODE,u
                bita    #O_APPEND
                beq     fwr_2
                ldd     OF_SIZ,u
                std     OF_POS,u
                ldd     OF_SIZ+2,u
                std     OF_POS+2,u
fwr_2           lbsr     wr_gap
fwr_l           lbsr    io_piece
                bsr     wr_room         ; (the sector there, or made)
                ldx     io_k,pcr
                cmpx    #256
                bne     fwr_b
                tst     fb_on,pcr       ; whole: straight out; the buffer's own
                beq     fwr_w           ;   copy of it is old then
                cmpd    fb_lsn,pcr
                bne     fwr_w
                clr     fb_on,pcr
                clr     fb_dty,pcr
fwr_w           ldx     io_p,pcr
                lbsr    wr_sec
                bra     fwr_n
fwr_b           bsr     wr_get
                ldb     io_o,pcr
                abx
                tfr     x,y
                ldx     io_p,pcr
                lbsr     io_copy
                lda     #1
                sta     fb_dty,pcr
fwr_n           lbsr    io_done
                bsr     wr_size
                ldd     io_n,pcr
                bne     fwr_l
                rts

; its place past its size: larger
wr_size         ldd     OF_SIZ+2,u
                subd    OF_POS+2,u
                ldd     OF_SIZ,u
                sbcb    OF_POS+1,u
                sbca    OF_POS,u
                bcc     wrz_x
                ldd     OF_POS,u
                std     OF_SIZ,u
                ldd     OF_POS+2,u
                std     OF_SIZ+2,u
                ldb     #1
                lbsr    of_all
wrz_x           rts

; D = a sector of the file's -> D = where; if it isn't there yet, room for what
; io_n still needs and AHEAD more
wr_room         cmpd    OF_SECS,u
                blo     wrr_1
                pshs    d
                lda     io_n,pcr        ; the sectors of what is left
                inca
                tfr     a,b
                clra
                addd    ,s
                bcs     wrr_f
                addd    #AHEAD
                bcs     wrr_f
                lbsr    sz_put
                puls    d
wrr_1           lbra    of_sec
wrr_f           ldx     #ENOSPC
                lbra    fd_err

; D = where: the buffer has it (X); a sector past the file's size isn't read,
; but cleared: what was in it before is none of the file's
wr_get          pshs    d
                ldd     OF_SIZ+1,u      ; (its last byte's sector: size - 1)
                tst     OF_SIZ+3,u
                bne     wrg_1
                subd    #1
                bcs     wrg_n
wrg_1           cmpd    OF_POS+1,u
                blo     wrg_n
                puls    d
                lbra    fb_get
wrg_n           ldd     ,s
                tst     fb_on,pcr       ; (in the buffer already: as it is)
                beq     wrg_c
                cmpd    fb_lsn,pcr
                bne     wrg_c
                leax    mod_end+FM_BUF,pcr
                puls    d,pc
wrg_c           puls    d
                lbsr    fb_new
                pshs    x
                clrb
wrg_z           clr     ,x+
                decb
                bne     wrg_z
                puls    x,pc

; its place is past its size: zeros up to it
wr_gap          ldd     OF_SIZ+2,u
                subd    OF_POS+2,u
                ldd     OF_SIZ,u
                sbcb    OF_POS+1,u
                sbca    OF_POS,u
                bcc     wrz_x           ; (no, or right at its end)
                ldd     io_n,pcr        ; the write itself waits
                ldx     io_p,pcr
                pshs    d,x
                ldd     OF_POS,u
                ldx     OF_POS+2,u
                pshs    d,x
                ldd     OF_SIZ,u
                std     OF_POS,u
                ldd     OF_SIZ+2,u
                std     OF_POS+2,u
wg_l            ldd     2,s             ; to go, up to a sector's end
                subd    OF_POS+2,u
                tfr     d,x
                ldd     ,s
                sbcb    OF_POS+1,u
                sbca    OF_POS,u
                bne     wg_1
                tstb
                bne     wg_1
                cmpx    #0
                beq     wg_x
                bra     wg_2
wg_1            ldx     #$FF00
wg_2            stx     io_n,pcr
                lbsr    io_piece
                lbsr     wr_room
                lbsr     wr_get
                ldb     io_o,pcr
                abx
                ldd     io_k,pcr
wg_z            clr     ,x+
                subd    #1
                bne     wg_z
                lda     #1
                sta     fb_dty,pcr
                ldd     OF_POS+2,u
                addd    io_k,pcr
                std     OF_POS+2,u
                bcc     wg_3
                inc     OF_POS+1,u
                bne     wg_3
                inc     OF_POS,u
wg_3            lbsr    wr_size
                bra     wg_l
wg_x            leas    4,s
                puls    d,x
                std     io_n,pcr
                stx     io_p,pcr
                rts

f_lseek         lbsr    of_file
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    e_spipe
                cmpa    #OK_TTY
                lbeq    e_spipe
                ldx     sp0,pcr
                ldb     C_B,x
                ldx     C_X,x
                ldy     #0
                cmpb    #SEEK_SET
                bne     fls_1
                pshs    y
                pshs    y
                bra     fls_3
fls_1           decb
                bne     fls_2
                ldd     OF_POS+2,u
                pshs    d
                ldd     OF_POS,u
                pshs    d
                bra     fls_3
fls_2           decb
                lbne    e_inval
                ldd     OF_SIZ+2,u
                pshs    d
                ldd     OF_SIZ,u
                pshs    d
fls_3           ldd     2,s
                addd    2,x
                std     2,s
                ldd     ,s
                adcb    1,x
                adca    ,x
                lbmi    e_inval         ; (before its start)
                std     ,x
                std     OF_POS,u
                ldd     2,s
                std     2,x
                std     OF_POS+2,u
                leas    4,s
                rts

f_trunc         lbsr    of_file
                lda     OF_KIND,u
                cmpa    #OK_FILE
                lbne    e_inval
                lda     OF_MODE,u
                bita    #O_WRONLY
                lbeq    e_badf
                ldx     sp0,pcr
                ldx     C_X,x
                lda     ,x
                lbne    e_inval
                pshs    x
                lbsr    dk_to
                puls    x
                ldd     2,x             ; longer: as a write past its end
                subd    OF_SIZ+2,u
                ldd     ,x
                sbcb    OF_SIZ+1,u
                sbca    OF_SIZ,u
                bcc     ftr_l
                ldd     ,x
                std     OF_SIZ,u
                ldd     2,x
                std     OF_SIZ+2,u
                ldd     #0
                lbra    sz_put
ftr_l           ldd     OF_POS,u        ; its place kept
                pshs    d
                ldd     OF_POS+2,u
                pshs    d
                ldd     ,x
                std     OF_POS,u
                ldd     2,x
                std     OF_POS+2,u
                lbsr    wr_gap
                puls    d
                std     OF_POS+2,u
                puls    d
                std     OF_POS,u
                rts

f_notty         lbsr    of_get
e_notty         ldx     #ENOTTY
                lbra    fd_err
; U = handle A's open file, a terminal's; D, X, Y the caller's
tty_of          lbsr    of_get
                lda     OF_KIND,u
                cmpa    #OK_TTY
                bne     e_notty
                ldu     sp0,pcr
                ldd     C_A,u
                ldy     C_Y,u
                rts
f_getattr       bsr     tty_of
                lbra    tt_getattr
f_setattr       bsr     tty_of
                lbra    tt_setattr
f_drain         bsr     tty_of
                lbra    tt_drain
f_flush         bsr     tty_of
                lbra    tt_flush
f_flow          bsr     tty_of
                lbra    tt_flow
f_break         bsr     tty_of
                lbra    tt_break
f_ioctl         lbsr    of_get
                ldx     sp0,pcr
                ldb     C_B,x
                lda     OF_KIND,u
                cmpa    #OK_TTY
                bne     fio_0
                cmpb    #FIONBIO        ; (the open file's flag: ours)
                bne     fio_t
                ldx     C_X,x
                lda     OF_MODE,u
                anda    #~O_NONBLOCK
                tst     ,x
                beq     fio_b
                ora     #O_NONBLOCK
fio_b           sta     OF_MODE,u
                rts
fio_t           lda     C_A,x
                ldx     C_X,x
                lbra    tt_ioctl
fio_0           cmpb    #FIONREAD
                bne     f_notty
                ldx     C_X,x
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                bne     fio_f
                lbsr    p_count
                std     ,x
                rts
fio_f           ldd     OF_SIZ+2,u
                subd    OF_POS+2,u
                std     ,x
                ldd     OF_SIZ,u
                sbcb    OF_POS+1,u
                sbca    OF_POS,u
                bcc     fio_1
                ldd     #0
                std     ,x
                rts
fio_1           pshs    d
                ldd     ,s++
                beq     fio_x
                ldd     #$FFFF
                std     ,x
fio_x           rts
; files never wait: all that is asked is so
f_poll          ldy     sp0,pcr
                ldd     C_Y,y
                pshs    d
                ldd     #0
                std     C_Y,y
fpo_l           ldd     ,s
                beq     fpo_x
                subd    #1
                std     ,s
                pshs    x
                lda     PF_FD,x
                clr     PF_REVENTS,x
                cmpa    #TTY_HANDLES
                bhs     fpo_e
                leau    hd_tab,pcr
                ldb     a,u
                beq     fpo_e
                lbsr    of_at
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                bne     fpo_f
                lbsr    p_poll
                bra     fpo_1
fpo_f           cmpa    #OK_TTY
                bne     fpo_g
                ldx     ,s              ; (the entry)
                ldb     PF_EVENTS,x
                jsr     TTYCall
                fcb     $80+TTY_POLL
                tfr     b,a
                ldx     ,s
                bra     fpo_1
fpo_g           lda     PF_EVENTS,x
                anda    #POLLIN|POLLOUT
                bra     fpo_1
fpo_e           lda     #POLLERR
fpo_1           sta     PF_REVENTS,x
                beq     fpo_2
                ldy     sp0,pcr
                ldd     C_Y,y
                addd    #1
                std     C_Y,y
fpo_2           puls    x
                leax    PF_SIZE,x
                bra     fpo_l
fpo_x           puls    d,pc

;----------------------------------------------------------------------
; pipes (2026-12-29)
;----------------------------------------------------------------------
e_spipe         ldx     #ESPIPE
                lbra    fd_err
e_again         ldx     #EAGAIN
                lbra    fd_err
e_pipe          ldx     #EPIPE
                lbra    fd_err

; A = the end to read, B = the end to write
f_pipe          leax    pp_on,pcr       ; a free pipe
                clrb
pp_1            tst     b,x
                beq     pp_2
                incb
                cmpb    #PIPES
                blo     pp_1
                lbra    e_mfile
pp_2            stb     pp_n,pcr
                leax    hd_tab+3,pcr    ; two free handles first (then there are
                ldd     #13*256         ;   two free open files as well)
pp_3            tst     ,x+
                bne     pp_4
                incb
pp_4            deca
                bne     pp_3
                cmpb    #2
                lblo    e_mfile
                ldb     pp_n,pcr
                leax    pp_on,pcr
                lda     #O_RDONLY|O_WRONLY ; (the ends' bits: their open flags)
                sta     b,x
                leax    pp_hd,pcr
                clr     b,x
                leax    pp_ct,pcr
                aslb
                abx
                clr     ,x
                clr     1,x
                lda     #O_RDONLY
                lbsr    pp_end
                ldb     hd_n,pcr
                pshs    b
                lda     #O_WRONLY
                lbsr    pp_end
                puls    a
                ldb     hd_n,pcr
                ldx     sp0,pcr
                std     C_A,x
                rts
; A = which end: an open file and a handle for it
pp_end          pshs    a
                lbsr    of_new
                lda     #OK_PIPE
                sta     OF_KIND,u
                puls    a
                sta     OF_MODE,u
                lda     pp_n,pcr
                sta     OF_DRV,u
                lbsr    hd_new
                lbra    hd_put

; U = an end that nothing holds any more
p_close         leay    pp_on,pcr
                ldb     OF_DRV,u
                lda     OF_MODE,u
                coma
                anda    b,y
                sta     b,y
                rts
; U = an end -> D = the bytes in its pipe; X, U kept
p_count         pshs    y
                leay    pp_ct,pcr
                ldb     OF_DRV,u
                aslb
                ldd     b,y
                puls    y,pc
; -> B = the ends that are still held
p_ends          pshs    y
                leay    pp_on,pcr
                ldb     OF_DRV,u
                ldb     b,y
                puls    y,pc
; -> X = its ring
p_ring          pshs    d
                lda     OF_DRV,u
                clrb
                leax    mod_end+FM_PIPE,pcr
                leax    d,x
                puls    d,pc

; (from f_read) what is there, at most io_n; none and no writer left: the end
p_read          ldd     io_n,pcr
                lbeq    iod_x
                lbsr    p_count
                bne     prd_1
                lbsr    p_ends
                bitb    #O_WRONLY
                lbeq    iod_x
                lbra    e_again
prd_1           cmpd    io_n,pcr
                bls     prd_2
                ldd     io_n,pcr
prd_2           std     io_k,pcr
                lbsr    p_ring
                leay    pp_hd,pcr
                ldb     OF_DRV,u
                leay    b,y
                pshs    y
                ldb     ,y              ; B: the place in the ring
                ldy     io_p,pcr
                pshs    u
                ldu     io_k,pcr
prd_3           pshs    x
                abx
                lda     ,x
                puls    x
                sta     ,y+
                incb
                leau    -1,u
                cmpu    #0
                bne     prd_3
                puls    u
                puls    y
                stb     ,y
                lbsr    p_count
                subd    io_k,pcr
                lbsr    p_setct
                lbra    io_done
; D = the bytes in U's pipe from now on; X kept
p_setct         pshs    d,y
                leay    pp_ct,pcr
                ldb     OF_DRV,u
                aslb
                leay    b,y
                ldd     ,s
                std     ,y
                puls    d,y,pc

; (from f_write) what fits
p_write         lbsr    p_ends
                bitb    #O_RDONLY
                lbeq    e_pipe
                ldd     io_n,pcr
                lbeq    iod_x
                lbsr    p_count
                pshs    d
                ldd     #256
                subd    ,s++
                lbeq    e_again
                cmpd    io_n,pcr
                bls     pwr_1
                ldd     io_n,pcr
pwr_1           std     io_k,pcr
                lbsr    p_ring
                lbsr    p_count         ; where the next byte goes
                pshs    b
                leay    pp_hd,pcr
                ldb     OF_DRV,u
                ldb     b,y
                addb    ,s+
                ldy     io_p,pcr
                pshs    u
                ldu     io_k,pcr
pwr_2           lda     ,y+
                pshs    x
                abx
                sta     ,x
                puls    x
                incb
                leau    -1,u
                cmpu    #0
                bne     pwr_2
                puls    u
                lbsr    p_count
                addd    io_k,pcr
                lbsr    p_setct
                lbra    io_done

; X = a PF_ entry, U = an end of a pipe -> A = what is true of it
p_poll          clra
                ldb     OF_MODE,u
                cmpb    #O_RDONLY
                bne     ppl_w
                lbsr    p_count
                beq     ppl_1
                lda     PF_EVENTS,x
                anda    #POLLIN
ppl_1           lbsr    p_ends
                bitb    #O_WRONLY
                bne     ppl_x
                ora     #POLLHUP
                rts
ppl_w           lbsr    p_count
                cmpd    #256
                bhs     ppl_f
                lda     PF_EVENTS,x
                anda    #POLLOUT
                bra     ppl_2
ppl_f           clra                    ; (A: the count's high byte)
ppl_2           lbsr    p_ends
                bitb    #O_RDONLY
                bne     ppl_x
                ora     #POLLERR
ppl_x           rts

p_fstat         ldx     sp0,pcr
                ldx     C_Y,x
                lbsr    st_clr
                lbsr    p_count
                std     ST_SIZE+2,x
                ldd     #S_IFIFO+%110000000
                lbra    stf_m

;----------------------------------------------------------------------
; names
;----------------------------------------------------------------------
; X = a path -> wk_dir the folder of its last name, nm that name (empty: the
; folder itself is meant); its drive the current one. Z set: "/dev/null"
walk            leay    s_null,pcr
                pshs    x
wk_0            lda     ,x+
                cmpa    ,y+
                bne     wk_1
                tsta
                bne     wk_0
                puls    x,pc            ; (Z set)
wk_1            puls    x
                lda     ,x
                lbeq    e_noent
                pshs    x
                lbsr    fb_flush
                puls    x
                tfr     x,y             ; "HD0:" first: that drive
wk_2            lda     ,y+
                beq     wk_4
                cmpa    #'/'
                beq     wk_4
                cmpa    #':'
                bne     wk_2
                pshs    y
                clrb
                IO      IO_DEVFIND
                lbcs    fd_err
                cmpa    curDrive
                beq     wk_3
                lbsr    dk_drv
wk_3            puls    x
                bra     wk_top
wk_4            pshs    x
                jsr     rbf_mount
                lbcs    fd_err
                puls    x
                lda     ,x
                cmpa    #'/'
                beq     wk_top
                ldd     rbf_dir
                bra     wk_5
wk_top          ldd     rbf_root_fd
wk_5            std     wk_dir,pcr
                clr     nm,pcr
wk_l            lda     ,x+             ; the next name
                beq     wk_x
                cmpa    #'/'
                beq     wk_l
                leax    -1,x
                tst     nm,pcr          ; the one before is a folder's: into it
                beq     wk_6
                pshs    x
                bsr     nm_in
                puls    x
wk_6            leay    nm,pcr
                ldb     #NMAX
wk_7            lda     ,x
                beq     wk_8
                cmpa    #'/'
                beq     wk_8
                leax    1,x
                sta     ,y+
                decb
                bpl     wk_7
                lbra    e_inval         ; (longer than a name can be)
wk_8            clr     ,y
                ldd     nm,pcr          ; "." and "..": at once
                cmpd    #'.'*256
                beq     wk_9
                cmpd    #'.'*257
                bne     wk_l
                tst     nm+2,pcr
                bne     wk_l
                pshs    x
                ldd     wk_dir,pcr
                bsr     up
                std     wk_dir,pcr
                puls    x
wk_9            clr     nm,pcr
                bra     wk_l
wk_x            andcc   #$FB            ; (Z clear)
                rts
s_null          fcn     "/dev/null"

; D = a folder -> D = the one it is in (".." in its first sector)
up              lbsr    rd_fd
                ldd     diskBlkBuf+$FE  ; (HyFS has no "..": the view says it,
                bne     up_1            ;   kernal/rbf.asm's rbf_up)
                ldd     diskBlkBuf+$FC
                bne     up_x
up_1            ldd     diskBlkBuf+RBF_FD_SEG+1
                lbsr    rd_fd
                ldd     diskBlkBuf+RBF_DIR_ENT+RBF_DIR_FD+1
up_x            rts

; nm, a folder in wk_dir: wk_dir from now on
nm_in           bsr     nm_find
                lbcs    fd_err
                tst     diskBlkBuf+RBF_FD_ATT
                lbpl    e_notdir
                ldd     wk_fd,pcr
                std     wk_dir,pcr
                rts

; nm in wk_dir: wk_fd its descriptor, read into diskBlkBuf (nm empty: wk_dir's);
; carry set, X = the error: it isn't there
nm_find         tst     nm,pcr
                bne     nmf_1
                ldd     wk_dir,pcr
                bra     nmf_2
nmf_1           leax    nm,pcr
                stx     <r6
                ldd     wk_dir,pcr
                pshs    u
                jsr     ff_dir
                puls    u
                bcs     nmf_x
                ldd     f_cur_fd
nmf_2           std     wk_fd,pcr
                ldx     #diskBlkBuf
                jsr     ReadLSN
nmf_x           rts
e_noent         ldx     #ENOENT
                lbra    fd_err

; X = a path, of something that is there
at_path         lbsr     walk
                lbeq    e_inval
                bsr     nm_find
                lbcs    fd_err
                rts
; the folder wk_dir the current one, for File Tools; r0 = nm, near[pcr] room for
; two names. File Tools may run in the same window as this module (a MOOH, a
; Color Computer 3): what it is given lies on the stack, given back when the
; routine that called this one returns. (Nothing of its own on the stack then)
at_dir          lbsr    fb_drop
                inc     moved,pcr
                ldd     wk_dir,pcr
                jsr     SetCurDir
                lbcs    fd_err
                puls    d               ; the way back
                leas    -2*(NMAX+2),s
                sts     near,pcr
                leax    atd_x,pcr
                pshs    d,x             ; (D: back to there; X: then to atd_x)
                leax    nm,pcr
                ldy     near,pcr
                sty     <r0
                lbra    nm_cp
atd_x           leas    2*(NMAX+2),s    ; (every register and the carry kept)
                rts

; wk_fd is open: Z clear, U = it
is_open         leau    mod_end+FM_TAB,pcr
                lda     #TTY_HANDLES
iso_1           pshs    a
                tst     OF_REFS,u
                beq     iso_2
                ldd     OF_FD,u
                cmpd    wk_fd,pcr
                bne     iso_2
                lda     OF_DRV,u
                cmpa    curDrive
                bne     iso_2
                lda     OF_KIND,u
                cmpa    #OK_NULL
                bne     iso_y
iso_2           leau    OF_BYTES,u
                puls    a
                deca
                bne     iso_1
                rts
iso_y           puls    a,pc            ; (1 up: Z clear)

f_opendir       lbsr    walk
                lbeq    e_notdir
                lbsr     nm_find
                lbcs    fd_err
                tst     diskBlkBuf+RBF_FD_ATT
                lbpl    e_notdir
                lda     #OK_DIR
                sta     kind,pcr
                ldb     #O_RDONLY
                lbra     op_new

f_open          stb     op_fl,pcr
                bitb    #O_RDWR
                lbeq    e_inval
                pshs    x
                leay    s_tty,pcr
               lbsr     is_name
               lbeq     op_tty
                ldx     ,s
                leay    s_cons,pcr
               lbsr     is_name
               lbeq     op_tty
                puls    x
                lbsr    walk
                bne     op_1
                lda     #OK_NULL
                sta     kind,pcr
                ldd     #0
                std     wk_fd,pcr
                bra     op_0
op_1            lda     #OK_FILE
                sta     kind,pcr
                lbsr    nm_find
                bcs     op_no
                lda     op_fl,pcr
                bita    #O_CREAT
                beq     op_2
                bita    #O_EXCL
                beq     op_2
                ldx     #EEXIST
                lbra    fd_err
op_2            ldb     diskBlkBuf+RBF_FD_ATT
                lbmi    e_isdir
                bita    #O_RDONLY
                beq     op_3
                bitb    #1
                lbeq    e_acces
op_3            bita    #O_WRONLY
                beq     op_0
                bitb    #2
                lbeq    e_acces
                bra     op_0
op_no           cmpx    #FILE_NOT_FOUND
                lbne    fd_err
                lda     op_fl,pcr
                bita    #O_CREAT
                lbeq     e_noent
                tst     nm,pcr
                lbeq    e_isdir
                lbsr    of_new          ; (room for it, before it is made)
                lbsr    hd_new
                lbsr     at_dir
                clra
                lbsr     op_mk
                lbcs    fd_err
                stx     wk_fd,pcr
                tfr     x,d
                lbsr    rd_fd
op_0            ldb     op_fl,pcr
; wk_fd, its descriptor in diskBlkBuf, B = the flags, kind: a handle
op_new          stb     op_fl,pcr
                lbsr    of_new
                lbsr    hd_new
                ldb     op_fl,pcr
                stb     OF_MODE,u
                lda     kind,pcr
                sta     OF_KIND,u
                cmpa    #OK_NULL
                beq     op_put
                lda     curDrive
                sta     OF_DRV,u
                ldd     curDirHead+RBF_DD_DSK
                std     OF_DSK,u
                ldd     wk_fd,pcr
                std     OF_FD,u
                ldd     diskBlkBuf+RBF_FD_SIZ
                std     OF_SIZ,u
                ldd     diskBlkBuf+RBF_FD_SIZ+2
                std     OF_SIZ+2,u
                lbsr    fd_secs
                std     OF_SECS,u
                pshs    u               ; open already: its size there may be newer
                lbsr    is_open
                beq     op_4
                ldy     ,s
                ldd     OF_SIZ,u
                std     OF_SIZ,y
                ldd     OF_SIZ+2,u
                std     OF_SIZ+2,y
                ldd     OF_SECS,u
                std     OF_SECS,y
                lda     OF_DTY,u
                sta     OF_DTY,y
op_4            puls    u
op_put          lbsr    hd_put
                lda     OF_KIND,u
                cmpa    #OK_FILE
                bne     op_x
                lda     OF_MODE,u
                bita    #O_TRUNC
                beq     op_x
                bita    #O_WRONLY
                beq     op_x
                ldd     OF_SECS,u
                beq     op_x
                ldd     #0
                std     OF_SIZ,u
                std     OF_SIZ+2,u
                lbsr    sz_put
op_x            rts
op_mk           leas    -2,s
                pshs    d,x,y,u
                ldb     #21*3
                jmp     ftg_ix

f_mkdir         lbsr    walk
                beq     fmk_ex
                lbsr    nm_find
                bcs     fmk_1
fmk_ex          ldx     #EEXIST
                lbra    fd_err
fmk_1           cmpx    #FILE_NOT_FOUND
                lbne    fd_err
                lbsr    at_dir
                lda     #1
                bsr     op_mk
                lbcs    fd_err
                rts

f_unlink        lbsr    at_path
                tst     diskBlkBuf+RBF_FD_ATT
                lbmi    e_isdir
ful_go          tst     nm,pcr
                beq     e_busy
                lbsr    is_open
                beq     ful_1
e_busy          ldx     #EBUSY
                lbra    fd_err
ful_1           lbsr    at_dir
                jsr     DeleteFile
                lbcs    fd_err
                rts
f_rmdir         lbsr    at_path
                tst     diskBlkBuf+RBF_FD_ATT
                lbpl    e_notdir
                ldd     wk_fd,pcr       ; (not the current folder)
                cmpd    dir0,pcr
                bne     ful_go
                lda     drv0,pcr
                cmpa    curDrive
                bne     ful_go
                bra     e_busy

; to another name, and folder, of the same drive. A plain file that has the new
; name goes (POSIX)
f_rename        lbsr    at_path
                tst     nm,pcr
                beq     e_busy
                ldd     wk_fd,pcr
                std     rn_fd,pcr
                lda     diskBlkBuf+RBF_FD_ATT
                sta     rn_att,pcr
                ldd     wk_dir,pcr
                std     rn_dir,pcr
                lda     curDrive
                sta     rn_drv,pcr
                leax    nm,pcr
                leay    nm2,pcr
                lbsr     nm_cp
                ldy     sp0,pcr         ; the new one, from where the caller is
                ldx     C_Y,y
                lbsr     home
                lbsr    walk
                lbeq    e_inval
                tst     nm,pcr
                beq     e_busy
                lda     curDrive
                cmpa    rn_drv,pcr
                lbne    e_inval
                lbsr    nm_find
                bcs     frn_1
                ldd     wk_fd,pcr
                cmpd    rn_fd,pcr       ; (itself: perhaps in other letters)
                beq     frn_2
                lda     diskBlkBuf+RBF_FD_ATT
                ora     rn_att,pcr
                lbmi    fmk_ex
                lbsr     ful_go
                bra     frn_2
frn_1           cmpx    #FILE_NOT_FOUND
                lbne    fd_err
frn_2           ldd     wk_dir,pcr      ; the new folder and name kept, back to
                std     rn_to,pcr       ;   the old ones
                leax    nm,pcr
                leay    nm3,pcr
                bsr     nm_cp
                leax    nm2,pcr
                leay    nm,pcr
                bsr     nm_cp
                ldd     rn_dir,pcr
                std     wk_dir,pcr
                lbsr    at_dir
                leax    nm2,pcr
                leay    nm3,pcr
frn_c           lda     ,x+             ; the same name: only moved
                cmpa    ,y+
                bne     frn_r
                tsta
                bne     frn_c
                bra     frn_m
frn_r           ldx     near,pcr
                stx     <r6
                leay    NMAX+2,x
                sty     <r0
                leax    nm3,pcr
                lbsr    nm_cp
                jsr     RenameFile
                lbcs    fd_err
frn_m           ldd     rn_to,pcr
                cmpd    rn_dir,pcr
                beq     frn_x
                leax    nm3,pcr
                ldy     near,pcr
                sty     <r6
                bsr     nm_cp
                ldd     rn_to,pcr
                jsr     MoveFile
                lbcs    fd_err
frn_x           rts
nm_cp           lda     ,x+
                sta     ,y+
                bne     nm_cp
                rts
; the caller's drive and folder again
home            tst     moved,pcr
                beq     nm_x
                pshs    x
                lda     drv0,pcr
                jsr     SetDevice
                ldd     dir0,pcr
                jsr     SetCurDir
                puls    x
nm_x            rts

f_chdir         lbsr    at_path
                tst     diskBlkBuf+RBF_FD_ATT
                lbpl    e_notdir
                ldd     wk_fd,pcr
                jsr     SetCurDir
                lbcs    fd_err
                ldd     wk_fd,pcr
                std     dir0,pcr
                lda     curDrive
                sta     drv0,pcr
                rts

; "HD0:/USER/Letters": the names from the last one up, each folder looked for
; in the one it is in
f_getcwd        lbsr    fb_flush
                jsr     rbf_mount
                lbcs    fd_err
                leax    cwd+CWD-1,pcr
                clr     ,x
                stx     cw_p,pcr
                ldd     rbf_dir
fgc_l           cmpd    rbf_root_fd
                beq     fgc_t
                std     wk_fd,pcr
                lbsr    up
                std     wk_dir,pcr
                lbsr    ent_of          ; X = its entry's name
                bsr     cw_name
                ldd     wk_dir,pcr
                bra     fgc_l
fgc_t           ldx     cw_p,pcr
                lda     ,x
                bne     fgc_1
                lda     #'/'            ; (the top itself)
                bsr     cw_c
fgc_1           lda     #':'
                bsr     cw_c
                lda     curDrive
                IO      IO_DEVINFO
                bcs     fgc_2
                leax    DE_SNAME,x
                clrb
fgc_n           lda     ,x+
                beq     fgc_n1
                incb
                bra     fgc_n
fgc_n1          leax    -1,x
fgc_n2          lda     ,-x
                bsr     cw_c
                decb
                bne     fgc_n2
                bra     fgc_o
fgc_2           ldx     cw_p,pcr        ; (no device table: from the "/" on)
                leax    1,x
                stx     cw_p,pcr
fgc_o           ldx     sp0,pcr         ; to the caller, if it has the room
                ldy     C_X,x
                ldd     C_Y,x
                std     io_n,pcr
                leax    cwd+CWD,pcr
                pshs    x
                ldd     ,s++
                subd    cw_p,pcr
                cmpd    io_n,pcr
                lbhi    e_inval
                ldx     cw_p,pcr
                lbra     nm_cp
; X = a name, bit 7 on its last character: "/" and it before the rest
cw_name         clrb
cwn_1           incb
                lda     ,x+
                bpl     cwn_1
cwn_2           lda     ,-x
                anda    #$7F
                bsr     cw_c
                decb
                bne     cwn_2
                lda     #'/'
cw_c            pshs    x
                ldx     cw_p,pcr
                leax    -1,x
                sta     ,x
                stx     cw_p,pcr
                leay    cwd,pcr
                pshs    y
                cmpx    ,s++
                lbls    e_inval         ; (too long)
                puls    x,pc

; wk_fd's entry in wk_dir -> X, in diskBlkBuf
ent_of          ldd     wk_dir,pcr
                lbsr    of_tmp          ; (as an open folder, for its sectors)
                ldd     #0
eno_1           pshs    d
                cmpd    OF_SECS,u
                lbhs    e_noent
                lbsr    of_sec
                lbsr    rd_fd
                ldx     #diskBlkBuf
eno_2           lda     ,x
                beq     eno_3
                cmpa    #$AE            ; "." and ".."
                beq     eno_3
                cmpa    #'.'
                bne     eno_4
                lda     1,x
                cmpa    #$AE
                beq     eno_3
eno_4           ldd     RBF_DIR_FD+1,x
                cmpd    wk_fd,pcr
                bne     eno_3
                puls    d,pc
eno_3           leax    RBF_DIR_ENT,x
                cmpx    #diskBlkBuf+256
                blo     eno_2
                puls    d
                addd    #1
                bra     eno_1
; D = a folder: U = tmp, an open file for it
of_tmp          leau    tmp,pcr
                std     OF_FD,u
                clr     OF_RN,u
                clr     OF_RN+1,u
                lbsr    rd_fd
                lbsr    fd_secs
                std     OF_SECS,u
                rts

;----------------------------------------------------------------------
; folders and stat
;----------------------------------------------------------------------
f_rewind        lbsr    of_get
                ldd     #0
                std     OF_POS,u
                std     OF_POS+2,u
                rts
f_readdir       lbsr    of_get
                lda     OF_KIND,u
                cmpa    #OK_DIR
                lbne    e_notdir
                lbsr    dk_to
                lbsr    fb_flush
frdd_l          ldd     OF_POS+1,u      ; its sectors, not its size: File Tools
                cmpd    OF_SECS,u       ;   makes a folder longer
                bhs     frdd_e
                lbsr    of_sec
                lbsr    rd_fd
                ldb     OF_POS+3,u
                ldx     #diskBlkBuf
                abx
                addb    #RBF_DIR_ENT
                stb     OF_POS+3,u
                bcc     frdd_1
                inc     OF_POS+2,u
                bne     frdd_1
                inc     OF_POS+1,u
frdd_1          lda     ,x
                beq     frdd_l
                ldy     sp0,pcr
                ldy     C_X,y
                ldd     RBF_DIR_FD+1,x
                std     wk_fd,pcr
                ldb     #29
frdd_2          lda     ,x
                anda    #$7F
                sta     ,y+
                tst     ,x+
                bmi     frdd_3
                decb
                bne     frdd_2
frdd_3          clr     ,y
                ldd     wk_fd,pcr       ; a folder or a file
                lbsr    rd_fd
                lda     #S_IFREG/256
                tst     diskBlkBuf+RBF_FD_ATT
                bpl     frdd_4
                lda     #S_IFDIR/256
frdd_4          ldy     sp0,pcr
                ldx     C_X,y
                sta     DE_MODE,x
                ldd     #1
                std     C_Y,y
                rts
frdd_e          ldy     sp0,pcr
                ldd     #0
                std     C_Y,y
                rts

f_stat          clr     st_ty,pcr
                lbsr    walk
                beq     fst_n
                lbsr    nm_find
                lbcs    fd_err
                tst     nm,pcr
                beq     fst_1
                lda     dirEntryBuf+OFF_GFILE_TYPE
                sta     st_ty,pcr
fst_1           lbsr    is_open
                bne     fst_2
                ldu     #0
fst_2           ldx     sp0,pcr
                ldx     C_Y,x
                bra     st_fill
f_fstat         clr     st_ty,pcr
                lbsr    of_get
                lda     OF_KIND,u
                cmpa    #OK_PIPE
                lbeq    p_fstat
                cmpa    #OK_NULL
                beq     fst_n
                cmpa    #OK_TTY
                beq     fst_n
                lbsr    dk_to
                ldd     OF_FD,u
                std     wk_fd,pcr
                lbsr    rd_fd
                bra     fst_2
fst_n           ldx     sp0,pcr
                ldx     C_Y,x
                bsr     st_clr
                ldd     #S_IFCHR+%110110110
                bra     stf_m
st_clr          lda     ,x
                cmpa    #ST_BYTES
                lbne    e_inval
                pshs    x
                ldb     #ST_BYTES-1
stc_1           clr     1,x
                leax    1,x
                decb
                bne     stc_1
                puls    x,pc
; X = the record, wk_fd's descriptor in diskBlkBuf, U = its open file (0: none)
st_fill         bsr     st_clr
                ldd     diskBlkBuf+RBF_FD_SIZ
                std     ST_SIZE,x
                ldd     diskBlkBuf+RBF_FD_SIZ+2
                std     ST_SIZE+2,x
                cmpu    #0
                beq     stf_1
                ldd     OF_SIZ,u
                std     ST_SIZE,x
                ldd     OF_SIZ+2,u
                std     ST_SIZE+2,x
stf_1           ldd     diskBlkBuf+RBF_FD_DAT
                std     ST_MTIME,x
                ldd     diskBlkBuf+RBF_FD_DAT+2
                std     ST_MTIME+2,x
                lda     diskBlkBuf+RBF_FD_DAT+4
                sta     ST_MTIME+4,x
                ldd     diskBlkBuf+RBF_FD_OWN
                std     ST_UID,x
                ldd     wk_fd,pcr
                std     ST_INO+2,x
                lda     st_ty,pcr
                sta     ST_TYPE,x
                lda     diskBlkBuf+RBF_FD_ATT ; ..ewrEWR (the owner's, others')
                bsr     st_rwx
                pshs    b
                lsra
                lsra
                lsra
                bsr     st_rwx
                lda     #8+1            ; the group's as the others': twice, 3
                mul                     ;   bits apart
                pshs    b
                ldb     1,s             ; the owner's: bits 8-6
                lda     #64
                mul
                orb     ,s++
                tst     diskBlkBuf+RBF_FD_ATT
                bmi     stf_d
                ora     #S_IFREG/256
                bra     stf_m
stf_d           ora     #S_IFDIR/256
stf_m           std     ST_MODE,x
                rts
; A's low 3 bits, RBF's e w r -> B, POSIX's r w x
st_rwx          clrb
                bita    #1
                beq     srx_1
                orb     #4
srx_1           bita    #2
                beq     srx_2
                orb     #2
srx_2           bita    #4
                beq     srx_3
                orb     #1
srx_3           rts

; its state
CWD             equ     128
ready           fcb     0
sp0             fdb     0
sp1             fdb     0
tgt             fdb     0
errto           fdb     0
keep            zmb     32
drv0            fcb     0
dir0            fdb     0
moved           fcb     0
hd_tab          zmb     TTY_HANDLES
pp_on           zmb     PIPES           ; the ends still held
pp_hd           zmb     PIPES           ; the next byte to read, in the ring
pp_ct           zmb     PIPES*2         ; the bytes there
pp_n            fcb     0
hd_n            fcb     0
of_n            fcb     0
fb_on           fcb     0
fb_dty          fcb     0
fb_drv          fcb     0
fb_lsn          fdb     0
al_b            fcb     0
al_x            fdb     0
io_p            fdb     0
io_n            fdb     0
io_t            fdb     0
io_k            fdb     0
io_o            fcb     0
io_s            fdb     0
kind            fcb     0
op_fl           fcb     0
wk_dir          fdb     0
wk_fd           fdb     0
rn_fd           fdb     0
rn_dir          fdb     0
rn_to           fdb     0
rn_drv          fcb     0
rn_att          fcb     0
st_ty           fcb     0
cw_p            fdb     0
near            fdb     0
nm              zmb     NMAX+2
nm2             zmb     NMAX+2
nm3             zmb     NMAX+2
tmp             zmb     OF_BYTES
cwd             zmb     CWD
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
