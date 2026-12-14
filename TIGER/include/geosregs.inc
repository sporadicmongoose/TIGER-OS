; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; geosregs.inc - GEOS pseudo-registers r0-r15 and a0-a15 in the direct page
;
; Same names as GEOS. Words are 6809 order (high byte first), so rN is the
; word at 2N, rNH the byte at 2N and rNL the byte at 2N+1. Apps use LDD <rN.

r0             equ     $00
r0H            equ     $00
r0L            equ     $01
r1             equ     $02
r1H            equ     $02
r1L            equ     $03
r2             equ     $04
r2H            equ     $04
r2L            equ     $05
r3             equ     $06
r3H            equ     $06
r3L            equ     $07
r4             equ     $08
r4H            equ     $08
r4L            equ     $09
r5             equ     $0A
r5H            equ     $0A
r5L            equ     $0B
r6             equ     $0C
r6H            equ     $0C
r6L            equ     $0D
r7             equ     $0E
r7H            equ     $0E
r7L            equ     $0F
r8             equ     $10
r8H            equ     $10
r8L            equ     $11
r9             equ     $12
r9H            equ     $12
r9L            equ     $13
r10            equ     $14
r10H           equ     $14
r10L           equ     $15
r11            equ     $16
r11H           equ     $16
r11L           equ     $17
r12            equ     $18
r12H           equ     $18
r12L           equ     $19
r13            equ     $1A
r13H           equ     $1A
r13L           equ     $1B
r14            equ     $1C
r14H           equ     $1C
r14L           equ     $1D
r15            equ     $1E
r15H           equ     $1E
r15L           equ     $1F
a0             equ     $20
a0H            equ     $20
a0L            equ     $21
a1             equ     $22
a1H            equ     $22
a1L            equ     $23
a2             equ     $24
a2H            equ     $24
a2L            equ     $25
a3             equ     $26
a3H            equ     $26
a3L            equ     $27
a4             equ     $28
a4H            equ     $28
a4L            equ     $29
a5             equ     $2A
a5H            equ     $2A
a5L            equ     $2B
a6             equ     $2C
a6H            equ     $2C
a6L            equ     $2D
a7             equ     $2E
a7H            equ     $2E
a7L            equ     $2F
a8             equ     $30
a8H            equ     $30
a8L            equ     $31
a9             equ     $32
a9H            equ     $32
a9L            equ     $33
a10            equ     $34
a10H           equ     $34
a10L           equ     $35
a11            equ     $36
a11H           equ     $36
a11L           equ     $37
a12            equ     $38
a12H           equ     $38
a12L           equ     $39
a13            equ     $3A
a13H           equ     $3A
a13L           equ     $3B
a14            equ     $3C
a14H           equ     $3C
a14L           equ     $3D
a15            equ     $3E
a15H           equ     $3E
a15L           equ     $3F

; TIGER's virtual-memory registers (docs/virtual-memory.md section 10; the
; user, 2026-11-02), in the direct page as GEOS's r0-r15 are. $71-$73 are
; Color BASIC's RSTFLG/RSTVEC (TIGER's reset hook), so they start at $74.
; A stream register: the VM handle, then a 24-bit byte position (big
; endian) in that handle's pages. VGetByte, VPutByte, VRead and VWrite
; (X = v0 or v1) map the page the position falls in and advance it.
v0             equ     $74
v0H            equ     $74             ; the handle
v0P            equ     $75             ; the position (3 bytes)
v1             equ     $78
v1H            equ     $78
v1P            equ     $79
w0             equ     $7C             ; window registers (not yet used)
w1             equ     $7D
w2             equ     $7E
w3             equ     $7F
