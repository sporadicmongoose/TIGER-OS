; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fhtest.asm - "Handle Test" (2026-12-29; test disks only): files by handles
; (include/tty.inc, file.inc) on the system's drive, in a folder of its own:
; made, written, read again, moved, shortened. What is wrong is said by its
; step's number; `res` holds the same for tools/check_handles.py, which also
; reads the disk afterwards.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "tty.inc"
                include "file.inc"

BLK             equ     300
BLKS            equ     40

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Handle Test"

; a step: its number; an error, or what follows it not true: the end
step            macro
                lda     #\1
                sta     res+1,pcr
                endm
must            macro
                lbcs    failed
                endm

app_start       leas    -2,s
                ldd     #$4648          ; "FHT!"
                std     mark,pcr
                ldd     #$5421
                std     mark+2,pcr
                step    1               ; a folder, and into it
                leax    n_dir,pcr
                TTY     FD_MKDIR
                bcc     as_1
                cmpx    #EEXIST
                lbne    failed
as_1            leax    n_dir,pcr
                TTY     FD_CHDIR
                must
                step    2               ; 12000 bytes, 300 at a time
                leax    n_big,pcr
                ldb     #O_RDWR|O_CREAT|O_TRUNC
                TTY     TTY_OPEN
                must
                sta     h,pcr
                clr     n,pcr
as_w            lbsr    fill
                lda     h,pcr
                leax    buf,pcr
                ldy     #BLK
                TTY     TTY_WRITE
                must
                cmpy    #BLK
                lbne    wrong
                inc     n,pcr
                lda     n,pcr
                cmpa    #BLKS
                blo     as_w
                step    3               ; a few in the middle, over a sector's end
                ldd     #5115
                lbsr    seek
                leax    word,pcr
                ldy     #7
                TTY     TTY_WRITE
                must
                step    4               ; all read again and added up
                ldd     #0
                lbsr    seek
                ldd     #0
                std     sum,pcr
as_r            lda     h,pcr
                leax    buf,pcr
                ldy     #BLK-1
                TTY     TTY_READ
                must
                cmpy    #0
                beq     as_e
                leax    buf,pcr
as_a            ldb     ,x+
                clra
                addd    sum,pcr
                std     sum,pcr
                leay    -1,y
                bne     as_a
                bra     as_r
as_e            step    5
                lda     h,pcr
                TTY     TTY_CLOSE
                must
                step    6               ; its size
                leax    n_big,pcr
                leay    st,pcr
                TTY     FD_STAT
                must
                ldd     st+ST_SIZE+2,pcr
                cmpd    #BLK*BLKS
                lbne    wrong
                step    7               ; a small one, moved
                leax    n_sm,pcr
                ldb     #O_WRONLY|O_CREAT|O_TRUNC
                TTY     TTY_OPEN
                must
                sta     h,pcr
                leax    text,pcr
                ldy     #text_n
                TTY     TTY_WRITE
                must
                lda     h,pcr
                TTY     TTY_CLOSE
                must
                step    8
                leax    n_sub,pcr
                TTY     FD_MKDIR
                bcc     as_2
                cmpx    #EEXIST
                lbne    failed
as_2            leax    n_sm,pcr
                leay    n_mv,pcr
                TTY     FD_RENAME
                must
                step    9               ; shorter
                leax    n_big,pcr
                ldb     #O_RDWR
                TTY     TTY_OPEN
                must
                sta     h,pcr
                leax    seven,pcr
                TTY     FD_FTRUNCATE
                must
                lda     h,pcr
                TTY     TTY_CLOSE
                must
                step    10              ; made and gone
                leax    n_gone,pcr
                ldb     #O_WRONLY|O_CREAT
                TTY     TTY_OPEN
                must
                TTY     TTY_CLOSE
                must
                leax    n_gone,pcr
                TTY     FD_UNLINK
                must
                step    14              ; a folder of three files, moved
                leax    n_fa,pcr
                TTY     FD_MKDIR
                must
                leax    n_fb,pcr
                TTY     FD_MKDIR
                must
                lda     #'p'
as_f            sta     n_p+3,pcr
                leax    n_p,pcr
                ldb     #O_WRONLY|O_CREAT
                TTY     TTY_OPEN
                must
                leax    n_p+3,pcr
                ldy     #1
                TTY     TTY_WRITE
                must
                TTY     TTY_CLOSE
                must
                lda     n_p+3,pcr
                inca
                cmpa    #'s'
                blo     as_f
                step    15
                leax    n_fa,pcr
                leay    n_fbf,pcr
                TTY     FD_RENAME
                must
                step    16              ; into it, and up again
                leax    n_fbf,pcr
                TTY     FD_CHDIR
                must
                leax    n_up,pcr
                TTY     FD_CHDIR
                must
                step    11              ; where we are; the small file by its whole
                leax    buf,pcr         ;   name
                ldy     #BLK
                TTY     FD_GETCWD
                must
                leax    buf,pcr
as_c            lda     ,x+
                bne     as_c
                leax    -1,x
                leay    n_tail,pcr
as_d            lda     ,y+
                sta     ,x+
                bne     as_d
                step    12
                leax    buf,pcr
                ldb     #O_RDONLY
                TTY     TTY_OPEN
                must
                leax    buf2,pcr
                ldy     #100
                TTY     TTY_READ
                must
                cmpy    #text_n
                bne     wrong
                step    13              ; (left open: the Kernal closes it)
                ldx     #0
                stx     res+2,pcr
                lda     #1
                sta     res,pcr
                leax    buf,pcr
                lbsr    say
                leax    t_ok,pcr
                bsr     say
                bra     hold
wrong           ldx     #0
failed          stx     res+2,pcr
                lda     #$80
                sta     res,pcr
                leax    t_no,pcr
                bsr     say
                ldb     res+1,pcr
                clra
                bsr     num
                ldd     res+2,pcr
                bsr     num
hold            jsr     GetNextChar
                tsta
                beq     hold
                jmp     EnterDeskTop

seek            std     pos+2,pcr
                clr     pos,pcr
                clr     pos+1,pcr
                leax    pos,pcr
                lda     h,pcr
                ldb     #SEEK_SET
                TTY     FD_LSEEK
                lbcs    failed
                rts
; buf: block n's bytes: 7 n + 13 i
fill            leax    buf,pcr
                ldb     n,pcr
                lda     #7
                mul
                ldy     #BLK
fi_1            stb     ,x+
                addb    #13
                leay    -1,y
                bne     fi_1
                rts
say             stx     <r0
                lda     line,pcr
                adda    #12
                sta     line,pcr
                sta     <r1H
                ldd     #8
                std     <r11
                jmp     PutString
num             std     <r0
                lda     line,pcr
                adda    #12
                sta     line,pcr
                sta     <r1H
                ldd     #8
                std     <r11
                lda     #$C0
                jmp     PutDecimal

n_dir           fcn     "/HTEST"
n_big           fcn     "big"
n_sm            fcn     "small"
n_sub           fcn     "Sub"
n_mv            fcn     "Sub/moved"
n_tail          fcn     "/Sub/moved"
n_gone          fcn     "gone"
n_fa            fcn     "Fa"
n_fb            fcn     "Fb"
n_fbf           fcn     "Fb/Fa"
n_up            fcn     "../.."
n_p             fcn     "Fa/p"
text            fcc     "Written by handles."
                fcb     13
text_n          equ     *-text
word            fcc     "HANDLES"
seven           fdb     0,7000
t_ok            fcn     "All 16 steps right."
t_no            fcn     "Wrong: the step, the error."
line            fcb     20
h               fcb     0
n               fcb     0
pos             fdb     0,0
st              fcb     ST_BYTES
                zmb     ST_BYTES-1
mark            zmb     4
res             zmb     4               ; 1 right, $80 wrong; the step; the error
sum             fdb     0
buf             zmb     BLK+20
buf2            zmb     102
                fcb     0,0,0
mod_end         equ     *
