; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; tty.inc - handles: the calls that files and terminals share, and the
; terminals' own (2026-12-29; apps/fdlib.asm; files' own: file.inc).
; The terminal on handles 0-2 is module "Terminal" (2026-12-29: apps/terminal.asm,
; loaded at its first call). Pseudo-terminals, signals that end a program and the
; serial line are not built yet: their calls answer NOT_AVAILABLE or ENOTTY.
;
;   TTY TTY_READ      (the macro: JSR TTYCall / FCB n)
;
; A = handle, X = a pointer, Y = a count, B = an option. Every register is kept
; but where one is returned. Carry set: X = the error. A record starts with its
; size (xx_LEN that byte, xx_SIZE the constant). Names, records and buffers are
; in near memory, not in a page mapped with VMMap. Not from a background task.
;
;   TTY_OPEN    X = a name, B = O_ flags -> A = the handle, 3 up (0, 1 and 2
;               are the terminal's; TTY_DUP2 may put a file there)
;   TTY_CLOSE   A
;   TTY_READ    A, X = where to, Y = at most -> Y = how many (0: the end)
;   TTY_WRITE   A, X = the bytes, Y = how many -> Y = how many were taken (all;
;               carry set: those before the error)
;   TTY_DUP2    A = a handle, B = the one that becomes the same (closed first)
;----------------------------------------------------------------------
TTY             macro
                jsr     TTYCall
                fcb     \1
                endm

; the calls
TTY_OPEN        equ     0
TTY_CLOSE       equ     3
TTY_READ        equ     6
TTY_WRITE       equ     9
TTY_DUP2        equ     12
TTY_GETATTR     equ     15
TTY_SETATTR     equ     18
TTY_IOCTL       equ     21
TTY_DRAIN       equ     24
TTY_FLUSH       equ     27
TTY_FLOW        equ     30
TTY_BREAK       equ     33
TTY_POLL        equ     36
TTY_OPENPTY     equ     39
TTY_SIGNAL      equ     42

; TTY_OPEN's flags (B)
O_RDONLY        equ     $01
O_WRONLY        equ     $02
O_RDWR          equ     $03
O_NONBLOCK      equ     $04
O_NOCTTY        equ     $08
O_CREAT         equ     $10             ; files
O_TRUNC         equ     $20
O_APPEND        equ     $40
O_EXCL          equ     $80

; the handles every program starts with
TTY_STDIN       equ     0
TTY_STDOUT      equ     1
TTY_STDERR      equ     2
TTY_HANDLES     equ     16              ; one table with files and pipes

; termios record
TIO_LEN         equ     0
TIO_IFLAG       equ     1               ; (2)
TIO_OFLAG       equ     3               ; (2)
TIO_CFLAG       equ     5               ; (2)
TIO_LFLAG       equ     7               ; (2)
TIO_CC          equ     9               ; (16)
TIO_ISPEED      equ     25
TIO_OSPEED      equ     26
TIO_SIZE        equ     27

; c_iflag
IGNBRK          equ     $0001
BRKINT          equ     $0002
ISTRIP          equ     $0004
INLCR           equ     $0008
IGNCR           equ     $0010
ICRNL           equ     $0020
IXON            equ     $0040
IXOFF           equ     $0080
IXANY           equ     $0100

; c_oflag (ONEWLINE: CR or LF goes out as CR LF)
OPOST           equ     $0001
ONLCR           equ     $0002
OXTABS          equ     $0004
ONEWLINE        equ     $0008

; c_cflag
CSIZE           equ     $0003
CS5             equ     $0000
CS6             equ     $0001
CS7             equ     $0002
CS8             equ     $0003
CSTOPB          equ     $0004
PARENB          equ     $0008
PARODD          equ     $0010
CLOCAL          equ     $0020
HUPCL           equ     $0040
CRTSCTS         equ     $0080

; c_lflag
ICANON          equ     $0001
ECHO            equ     $0002
ECHOE           equ     $0004
ECHOK           equ     $0008
ECHONL          equ     $0010
ISIG            equ     $0020
IEXTEN          equ     $0040
NOFLSH          equ     $0080

; c_cc indexes
VEOF            equ     0
VEOL            equ     1
VERASE          equ     2
VKILL           equ     3
VWERASE         equ     4
VREPRINT        equ     5
VLNEXT          equ     6
VINTR           equ     7
VQUIT           equ     8
VSUSP           equ     9
VSTART          equ     10
VSTOP           equ     11
VMIN            equ     12
VTIME           equ     13

; speeds
B300            equ     1
B600            equ     2
B1200           equ     3
B2400           equ     4
B4800           equ     5
B9600           equ     6
B19200          equ     7
B38400          equ     8
B57600          equ     9
B115200         equ     10

; TTY_SETATTR (B)
TCSANOW         equ     0
TCSADRAIN       equ     1
TCSAFLUSH       equ     2

; TTY_FLUSH (B)
TCIFLUSH        equ     1
TCOFLUSH        equ     2
TCIOFLUSH       equ     3

; TTY_FLOW (B)
TCOOFF          equ     0
TCOON           equ     1
TCIOFF          equ     2
TCION           equ     3

; TTY_IOCTL (B = request, X = its argument)
TIOCGWINSZ      equ     1               ; X: a WS_ record, filled
TIOCSWINSZ      equ     2               ; X: a WS_ record
FIONREAD        equ     3               ; X: 2 bytes, bytes waiting (a file: to its end)
FIONBIO         equ     4               ; X: 1 byte, 0 or 1
TIOCSCTTY       equ     5
TIOCNOTTY       equ     6
TIOCMGET        equ     7               ; X: 1 byte, TIOCM_ bits
TIOCCAPS        equ     8               ; X: a CAP_ record, filled
TIOCSVIEW       equ     9               ; X: a VIEW_ record
TIOCGVIEW       equ     10              ; X: a VIEW_ record, filled
VT_OPENQRY      equ     11              ; X: 1 byte, the free terminal
VT_ACTIVATE     equ     12              ; X: 1 byte, the terminal

; window size
WS_LEN          equ     0
WS_ROW          equ     1
WS_COL          equ     2
WS_XPIXEL       equ     3               ; (2)
WS_YPIXEL       equ     5               ; (2)
WS_SIZE         equ     7

; view
VIEW_LEN        equ     0
VIEW_MODE       equ     1
VIEW_COLS       equ     2               ; 32, 40, 64, 80
VIEW_SIZE       equ     3
VIEW_FULL       equ     0
VIEW_WINDOW     equ     1

; capabilities
CAP_LEN         equ     0
CAP_FLAGS       equ     1
CAP_MAXSPEED    equ     2               ; a B code
CAP_SIZE        equ     3
CAPF_BGSEND     equ     $01
CAPF_BGRECV     equ     $02
CAPF_CABLE      equ     $04             ; BGRECV needs the cable change

; modem lines
TIOCM_CAR       equ     $01
TIOCM_CTS       equ     $02
TIOCM_DSR       equ     $04
TIOCM_DTR       equ     $08
TIOCM_RTS       equ     $10

; TTY_POLL: X = entries of 3 bytes, Y how many, B = ticks to wait -> Y = ready
PF_FD           equ     0
PF_EVENTS       equ     1
PF_REVENTS      equ     2
PF_SIZE         equ     3
POLLIN          equ     $01
POLLOUT         equ     $04
POLLERR         equ     $08
POLLHUP         equ     $10

; TTY_OPENPTY: X = a buffer for the slave's name, 0-ended
PTY_NAMELEN     equ     16

; signals (B), BSD's numbers
SIGHUP          equ     1
SIGINT          equ     2
SIGQUIT         equ     3
SIGTERM         equ     15
SIGTSTP         equ     18              ; reserved
SIGWINCH        equ     28
SIG_DFL         equ     0
SIG_IGN         equ     1

; errors
TTY_AGAIN       equ     $78             ; nothing now (non-blocking)
TTY_BADF        equ     $79             ; no such handle
TTY_NOTTY       equ     $7A             ; not a terminal
TTY_BUSY        equ     $7B             ; the port has an owner
TTY_EINTR       equ     $7C             ; a signal ended the wait
