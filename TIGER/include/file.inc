; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; file.inc - files and folders by handles (2026-12-29; apps/fdlib.asm), after
; POSIX. Open, close, read, write, dup2: tty.inc's calls, the same for a file as
; for a terminal; include it first.
;
;   TTY FD_LSEEK       (tty.inc's macro)
;
; Carry set: X = the error (E*). Names: 0-ended, up to 28 characters each, "/"
; from the drive's top, else from the current folder; "HD0:/..." another drive;
; "." and ".."; "/dev/null". Bytes are never changed on the way (CR stays CR;
; a GEOS file is its whole container).
; What differs from POSIX: O_TRUNC empties the file at once, so what was in it
; is gone if the new data doesn't get written; a file that is open can't be
; unlinked (EBUSY); lseek past the end and a write there: the gap is written as
; zeros, so it takes room. A file's size on the disk is right after FD_FSYNC or
; TTY_CLOSE; a program that ends has its files closed.
;----------------------------------------------------------------------

; the calls
FD_LSEEK        equ     45              ; A, X = 4 bytes (signed), B = SEEK_ -> the 4 bytes: the new place
FD_STAT         equ     48              ; X = a name, Y = a ST_ record, filled
FD_FSTAT        equ     51              ; A, Y = a ST_ record
FD_UNLINK       equ     54              ; X = a name
FD_RENAME       equ     57              ; X = the old, Y = the new name; another drive: EINVAL
FD_MKDIR        equ     60              ; X = a name
FD_RMDIR        equ     63              ; X = a name; an empty folder only
FD_CHDIR        equ     66              ; X = a name
FD_GETCWD       equ     69              ; X = a buffer, Y = its size (too small: EINVAL)
FD_OPENDIR      equ     72              ; X = a name -> A = a handle (TTY_CLOSE closes it)
FD_READDIR      equ     75              ; A, X = a DE_ record, filled; Y = 1, or 0: the end
FD_REWINDDIR    equ     78              ; A
FD_FTRUNCATE    equ     81              ; A, X = 4 bytes, the length
FD_FSYNC        equ     84              ; A: all of it on the disk
FD_DUP          equ     87              ; A -> A = another handle for the same

; (2026-12-29) A pipe: 256 bytes, two at a time (else EMFILE). Nothing waits
; yet: an empty one with a writer, and a full one, give EAGAIN; a write takes
; what fits (Y). No writer left: a read gives Y = 0. No reader left: EPIPE.
FD_PIPE         equ     90              ; -> A = to read from, B = to write to

; not built yet (carry set, NOT_AVAILABLE)
FD_SPAWN        equ     93              ; X = a program's name, Y = its arguments (words, 0 the last) -> A = its number
FD_WAIT         equ     96              ; A = its number -> B = its exit code
FD_EXIT         equ     99              ; B = the exit code

; lseek
SEEK_SET        equ     0               ; (POSIX's numbers)
SEEK_CUR        equ     1
SEEK_END        equ     2

; stat
ST_LEN          equ     0               ; the record's size, the caller fills it (ST_BYTES)
ST_MODE         equ     1               ; (2) S_IF and the nine permission bits
ST_SIZE         equ     3               ; (4) bytes
ST_MTIME        equ     7               ; (6) year (since 1900), month, day, hour, minute, second
ST_UID          equ     13              ; (2)
ST_INO          equ     15              ; (4) its descriptor's sector
ST_TYPE         equ     19              ; GEOS's file type (by FD_STAT only)
ST_BYTES        equ     20
S_IFIFO         equ     $1000           ; (2026-12-29: a pipe)
S_IFCHR         equ     $2000           ; (POSIX's usual values)
S_IFDIR         equ     $4000
S_IFREG         equ     $8000

; a folder's entry
DE_NAME         equ     0               ; (30) 0-ended
DE_MODE         equ     30              ; its S_IF, the high byte
DE_BYTES        equ     31

; errors: POSIX's names for TIGER's codes. A disk's own ($20-$2E) come as they are
ENOENT          equ     5               ; FILE_NOT_FOUND
ENOSPC          equ     3               ; INSUFF_SPACE
ENODEV          equ     13              ; DEV_NOT_FOUND
EEXIST          equ     15              ; NAME_EXISTS
ENOTEMPTY       equ     16              ; DIR_NOT_EMPTY
EINVAL          equ     17              ; INV_PARAM
EISDIR          equ     19              ; IS_FOLDER
EROFS           equ     $26             ; WR_PR_ON
ENOMEM          equ     $40             ; NO_MEMORY
ETIMEDOUT       equ     $44             ; DEV_TIMEOUT
EACCES          equ     $50             ; ACCESS_DENIED
ECHILD          equ     $61             ; NO_SUCH_TASK
ESPIPE          equ     $74             ; no place to go to (a terminal, a pipe)
ENOTDIR         equ     $75             ; a part of the name is not a folder
EMFILE          equ     $76             ; all handles in use
EPIPE           equ     $77             ; nobody reads this pipe any more
EAGAIN          equ     $78             ; TTY_AGAIN
EBADF           equ     $79             ; TTY_BADF
ENOTTY          equ     $7A             ; TTY_NOTTY
EBUSY           equ     $7B             ; TTY_BUSY
EINTR           equ     $7C             ; TTY_EINTR
