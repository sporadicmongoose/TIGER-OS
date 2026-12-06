;----------------------------------------------------------------------
; version.inc - TIGER's version numbers, in one place (the user,
; 2026-11-03: every change to any part of the OS adds 0.001 to the
; revision; the Kernal's when the Kernal changes, TIGER's always).
; Criteria for the major steps: docs/roadmap-1.0.md.
;----------------------------------------------------------------------
VER_TIGER       macro
                fcc     "0.714"
                endm
VER_KERNAL      macro
                fcc     "0.995"
                endm

; TigerWRITE's own version (the user, 2026-11-08: it is independent of the
; OS, so its disks carry this number, not TIGER's). Each change to it adds
; 0.001; it does not move TIGER's number.
VER_TWRITE      macro
                fcc     "0.048"
                endm
