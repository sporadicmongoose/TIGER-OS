; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; version.inc - TIGER's version numbers, in one place (
; 2026-11-03: every change to any part of the OS adds 0.001 to the
; revision; the Kernal's when the Kernal changes, TIGER's always).
; (2026-12-22) TIGER is MAJOR.MINOR.REVISION from 0.8.1 on, as the
; Kernal: each change adds 1 to the revision; the minor number marks the
; milestones (0.9.0 HyFS the default, 0.95.0 the Color Computer 3, 1.0.0).
; Criteria for the major steps: docs/roadmap-1.0.md.
;----------------------------------------------------------------------
VER_TIGER       macro
                fcc     "0.8.16"
                endm
; The Kernal's own number (2026-12-12): MAJOR.MINOR.REVISION. The first
; series, 0.001-0.999, is 0.1.1-0.1.999; 0.2.0 followed it. Each Kernal
; change adds 1 to the revision.
VER_KERNAL      macro
                fcc     "0.2.34"
                endm

; TigerWRITE's own version (2026-11-08: it is independent of the
; OS, so its disks carry this number, not TIGER's). Each change to it adds
; 0.001; it does not move TIGER's number.
VER_TWRITE      macro
                fcc     "0.049"
                endm
