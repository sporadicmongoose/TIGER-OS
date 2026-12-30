; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; shellcmd.inc - a command for TigerSHELL (2026-12-28; docs/tigershell.md):
; a small position-independent program in a plain file, in a folder called
; Commands. The shell reads it when its name is typed and calls it:
;
;   U  the shell's calls (below: SH SH_PUTCHAR)
;   Y  the arguments: B words, each the address of a 0-ended string;
;      the first is the command's name
;   B  how many
;
; It returns with RTS (status 0), or leaves with SH_EXIT, SH_ERRX or SH_PERROR.
; It writes only through these calls, so > and | work without its knowing.
; a0-a15 are the command's: 32 bytes of the direct page, not kept from one
; run to the next. One that never calls SH_GETCHAR also has the SH_SECT bytes
; before its own: the buffer of the file that call reads.
; At most SH_MAX bytes, its variables included; they are as it left them if
; it is run again, so it sets them each time.
;
; Calls. All registers but those named come back as they were:
;   SH_PUTCHAR  A = a character         SH_PUTS  X = a 0-ended string
;   SH_PUTN  D = a number            SH_NL    a new line
;   SH_TAB   A = a column: spaces up to it
;   SH_ARGF A = the first argument that is a file: SH_GETCHAR then reads
;            those files one after another; none: what a pipe or < gives.
;            Called again: from the start again. Bit 7 on: only the
;            file A - 128
;   SH_GETCHAR  A = the next byte; carry set at the end
;   SH_CREAT   X = a file: what is written from here on goes there (as >)
;   SH_AT    X = a path: into its folder -> X = the name in it (empty:
;            the path is a folder's: "..", "/", "FD1:")
;   SH_CHDIR    X = a path: into that folder
;   SH_BACK  the folder as it was (also done when the command ends)
;   SH_STAT  X = a name in this folder -> A = its GEOS type, its entry in
;            dirEntryBuf; carry set: not there
;   SH_READDIR  A = 0 the folder's first entry, 1 the next -> X = its name,
;            its entry in dirEntryBuf; carry set at the end
;   SH_ISATTY   A = the columns, 0 if the output goes to a file or a pipe
;   SH_KEY   A = a key, waited for
;   SH_ERRX  X = a message: said (in the window), the command left, 1
;   SH_PERROR   X = an error's number: said, the command left
;   SH_EXIT  A = the status: the command left
;   SH_CHK   carry set: SH_PERROR; else nothing
;----------------------------------------------------------------------
SH_MAX          equ     768
SH_SECT         equ     256
SH_PUTCHAR      equ     0
SH_PUTS         equ     3
SH_PUTN         equ     6
SH_NL           equ     9
SH_TAB          equ     12
SH_ARGF         equ     15
SH_GETCHAR      equ     18
SH_CREAT        equ     21
SH_AT           equ     24
SH_CHDIR        equ     27
SH_BACK         equ     30
SH_STAT         equ     33
SH_READDIR      equ     36
SH_ISATTY       equ     39
SH_KEY          equ     42
SH_ERRX         equ     45
SH_PERROR       equ     48
SH_EXIT         equ     51
SH_CHK          equ     54

SH              macro
                jsr     \1,u
                endm
; first in every command
SHCMD           macro
                fcc     "TC"
                fcb     1               ; these calls' version
                fcb     0
                endm
