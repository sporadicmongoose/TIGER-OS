; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; config.inc - TIGER build configuration
;
; Select the target machine on the lwasm command line:
;   lwasm -DTARGET=2 ...   CoCo 2 (default)
;   lwasm -DTARGET=3 ...   CoCo 3
;
; CoCo 3-only code is wrapped in "IFEQ TARGET-COCO3 ... ENDC" so it is
; never assembled into the CoCo 2 build.

COCO2           equ     2
COCO3           equ     3

                ifndef  TARGET
TARGET          equ     COCO2
                endc

; Version of the build, shown on the boot screen.
VER_MAJOR       equ     0
VER_MINOR       equ     0
VER_PHASE       equ     0               ; roadmap phase this build belongs to
