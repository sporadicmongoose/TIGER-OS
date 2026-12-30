; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; man NAME ...: a command's page. They are in the file "manual" (apps/manual.txt)
; beside the commands: each from a line ".NAME" (or ".NAME NAME") to the next
; such line. man alone: the names of all of them
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
argv            equ     $21
nm              equ     $23             ; the name looked for
hit             equ     $25             ; its page was found
on              equ     $26             ;   and is being read
                org     0
                SHCMD
                stb     <argc
                sty     <argv
                leax    s_top,pcr       ; (SH_CHDIR first: the command's end goes
                SH      SH_CHDIR        ;   back to where we were)
                lda     sysDrv
                pshs    u
                jsr     SetDevice
                jsr     OpenDisk
                puls    u
                leax    s_apps,pcr
                bsr     in
                bcc     go
                leax    s_sys,pcr
                bsr     in
                bcc     go
                ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
in              ldd     #0
                pshs    x,u
                jsr     SetCurDir
                puls    x,u
                bsr     in1
                bcs     in_x
                leax    s_cmds,pcr
in1             pshs    x
                SH      SH_STAT
                puls    x
                bcs     in_x
                SH      SH_CHDIR
                andcc   #~1
in_x            rts
go              ldy     <argv
                leay    2,y
                dec     <argc
                bne     g1
                clr     <argc           ; the names of all
                bsr     open
n1              SH      SH_GETCHAR
                bcs     n_x
                cmpa    #'.'
                bne     n3
n2              SH      SH_GETCHAR
                bcs     n_x
                cmpa    #13
                beq     n4
                SH      SH_PUTCHAR
                bra     n2
n4              lda     #' '
                SH      SH_PUTCHAR
                bra     n1
n3              SH      SH_GETCHAR
                bcs     n_x
                cmpa    #13
                bne     n3
                bra     n1
n_x             SH      SH_NL
                rts
g1              ldx     ,y              ; each name's page
                stx     <nm
                pshs    y
                bsr     page
                puls    y
                leay    2,y
                dec     <argc
                bne     g1
                rts
; the file, from its start: as if it had been the argument
open            ldy     <argv
                leax    s_man,pcr
                stx     ,y
                lda     #$80
                SH      SH_ARGF
                rts
page            clr     <hit
                clr     <on
                bsr     open
p1              SH      SH_GETCHAR      ; a line
                bcs     p_x
                cmpa    #'.'
                beq     p_n
                bra     p3
p2              SH      SH_GETCHAR
                bcs     p_x
p3              tst     <on
                beq     p4
                SH      SH_PUTCHAR
p4              cmpa    #13
                bne     p2
                bra     p1
p_n             clr     <on             ; ".NAME NAME": one of them?
p5              ldy     <nm
p6              SH      SH_GETCHAR
                bcs     p_x
                cmpa    #' '
                bls     p7
                ldb     ,y+
                beq     p8
                orb     #$20
                pshs    b
                cmpa    ,s+
                beq     p6
p8              SH      SH_GETCHAR      ; (not this one: past it)
                bcs     p_x
                cmpa    #' '
                bhi     p8
                bra     p9
p7              tst     ,y
                bne     p9
                inc     <on
                inc     <hit
p9              cmpa    #13
                beq     p1
                bra     p5
p_x             tst     <hit
                lbne    in_x
                ldx     <nm             ; ("NAME: no page")
                stx     [argv]
                leax    s_none,pcr
                SH      SH_ERRX
s_top           fcn     "/"
s_apps          fcn     "Applications"
s_sys           fcn     "System"
s_cmds          fcn     "Commands"
s_man           fcn     "manual"
s_none          fcn     "no page"
