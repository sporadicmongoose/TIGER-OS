; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sudev.asm - Start-up's part of the I/O manager (0.722): the device table
; (include/devtab.inc), made at every start after the Drivers module has
; put each drive's driver in the Kernal's dv_tab. One page at the pool's
; top (mm_newtop, below the drivers, as the watchdog's), its page in
; devTab. A descriptor for each drive Settings has set up (numDrives,
; driveType): its kind, driver, unit, legacy letter, short name ("FD0",
; "HD0", "SD0", "DW0"), flags and icon, a floppy's size from driveType. The
; disk fields (identity, file system, size) are filled when a program
; asks (the I/O Library's IO_DEVINFO reads the disk's first sector):
; start-up reads no disk for it. No page to be had: devTab stays 0, and
; the calls answer "no table".
;----------------------------------------------------------------------
sd_build        clr     devTab          ; (none until it is made)
                ldb     #1
                jsr     mm_high
                bcc     sdb_h
                ldb     #1
                jsr     mm_newtop
sdb_h           equ     *
                bcs     sdb_x
                lda     mm_start
                clrb
                tfr     d,u             ; U: the page
                pshs    u
                tfr     u,x             ; all of it 0
sdb_z           clr     ,x+
                decb
                bne     sdb_z
                ldd     #$5444          ; "TDEV", format 1
                std     DTH_MAGIC,u
                ldd     #$4556
                std     DTH_MAGIC+2,u
                lda     #1
                sta     DTH_VER,u
                leau    DTH_SIZE,u      ; the first descriptor
                clr     sd_d,pcr
                leax    sd_cnt,pcr      ; the short names' counts: 0
                clr     ,x+
                clr     ,x+
                clr     ,x+
                clr     ,x+
                clr     ,x
sdb_d           lda     sd_d,pcr        ; each drive
                cmpa    numDrives
                bhs     sdb_e
                cmpa    #4
                bhs     sdb_e
                lbsr    sd_disk
                inc     sd_d,pcr
                leau    DEV_SIZE,u
                bra     sdb_d
sdb_e           lbsr    sd_prn          ; (2026-12-19) the printer
                puls    x
                lda     sd_d,pcr        ; (a descriptor a drive, the printer)
                sta     DTH_N,x
                tfr     x,d
                sta     devTab          ; the table is there
sdb_x           rts

; sd_prn (2026-12-19; docs/printing.md): U = the next descriptor: the
; printer on the serial port, "SP0", its settings from TIGER Prefs 48-51
; (Settings > Printer; a disk without them: the null printer, 600 baud)
sd_prn          lda     #DK_CHAR
                sta     DE_KIND,u
                lda     #DCK_SPRN
                sta     DE_DRV,u
                ldd     #$5350          ; "SP0"
                std     DE_SNAME,u
                lda     #'0
                sta     DE_SNAME+2,u
                inc     sd_d,pcr
                pshs    u
                jsr     k_GetCurDir     ; TIGER Prefs, read again (the
                bcs     sdp_x           ;   Kernal keeps only its first 48)
                pshs    d
                leax    s_prefs,pcr
                stx     <r6
                jsr     k_FindFile
                bcs     sdp_r
                ldd     #0              ; (2026-12-22) a shorter, older file:
                std     fileHeader+48   ;   no printer
                std     fileHeader+50
                lda     dirEntryBuf+OFF_DE_TR_SC ; (its FD, for ReadFile)
                sta     <r1L
                lda     dirEntryBuf+OFF_DE_TR_SC+1
                sta     <r1H
                ldd     #64             ; into fileHeader, as the Kernal reads
                std     <r2             ;   it (ReadFile reads through
                ldx     #fileHeader     ;   diskBlkBuf); and no count from r7:
                stx     <r7             ;   ReadFile leaves it alone for a
                jsr     ReadFile        ;   whole file, so the printer was
                bcs     sdp_r           ;   never set
                ldd     fileHeader      ; "T", version 2
                cmpd    #$5402
                bne     sdp_r
                ldu     2,s
                lda     fileHeader+48
                cmpa    #PM_DMP
                bhi     sdp_r
                sta     DE_PMODEL,u
                lda     fileHeader+49
                cmpa    #4
                bhi     sdp_r
                sta     DE_PBAUD,u
                ldd     fileHeader+50   ; the busy line, the line ends
                anda    #1
                andb    #1
                std     DE_PNOBUSY,u
sdp_r           puls    d
                jsr     k_SetCurDir
sdp_x           puls    u,pc
s_prefs         fcn     "TIGER Prefs"

; sd_disk: U = the descriptor, sd_d = the drive
sd_disk         lda     #DK_DISK
                sta     DE_KIND,u
                ldb     sd_d,pcr
                stb     DE_UNIT,u
                addb    #'A'
                stb     DE_LTR,u
                ldx     #driveType
                ldb     sd_d,pcr
                lda     b,x
                sta     sd_t,pcr
                anda    #DRV_KIND       ; its driver's kind
                lsra
                lsra
                lsra
                lsra
                bne     sdd_k
                lbsr    sd_bootk        ; 0: the boot disk's: by its name
sdd_k           sta     DE_DRV,u
                ldx     #dv_tab         ; its driver
                ldb     sd_d,pcr
                lslb
                ldd     b,x
                std     DE_DRVA,u
                lda     #DF_HAND        ; (Settings > Drives; found, later)
                ldb     sd_d,pcr
                bne     sdd_b
                ora     #DF_BOOT        ; (the boot disk is drive A)
sdd_b           cmpb    sysDrv
                bne     sdd_s
                ora     #DF_SYS
sdd_s           ldb     swOnly          ; swap: on every drive, or with a
                cmpb    #$FF            ;   hard drive's swap file on its own
                beq     sdd_w
                cmpb    sd_d,pcr
                bne     sdd_f
sdd_w           ora     #DF_SWAP
sdd_f           sta     DE_FLAGS,u
                ldb     DE_DRV,u        ; by kind: its short name, icon,
                leax    sd_kinds,pcr    ;   flags and swap priority
                lda     #5
                mul
                abx
                lda     DE_FLAGS,u
                ora     2,x
                sta     DE_FLAGS,u
                bita    #DF_SWAP
                beq     sdd_p
                lda     3,x
                sta     DE_SWPRI,u
sdd_p           lda     4,x
                sta     DE_ICON,u
                ldd     ,x              ; "FD", "HD", "SD", "DW"
                std     DE_SNAME,u
                leay    DE_SNAME+2,u
                lda     DE_DRV,u        ; (0.746) the RAM disks: "RAM"
                cmpa    #DVK_PSG
                blo     sdd_nm
                lda     #'M'
                sta     ,y+
sdd_nm          lda     DE_DRV,u        ; the kind's next number
                leax    sd_grp,pcr
                ldb     a,x
                leax    sd_cnt,pcr
                lda     b,x
                inc     b,x
                adda    #'0'
                sta     ,y+
                clr     ,y
                lda     DE_DRV,u        ; a floppy: its size, as set
                bne     sdd_x
                lda     sd_t,pcr
                anda    #DRV_TRACKS
                leax    sd_trk,pcr
                lda     a,x
                sta     DE_TRK,u
                ldb     #1
                lda     sd_t,pcr
                bita    #DRV_DS
                beq     sdd_1
                incb
sdd_1           stb     DE_SIDES,u
                ldb     #18
                stb     DE_SPT,u
                bita    #DRV_35IN
                beq     sdd_x
                lda     #DI_FLOPPY35
                sta     DE_ICON,u
sdd_x           rts

; sd_bootk: the boot disk's driver's kind, from its name (DV_NAME): A
sd_bootk        ldx     #dv_tab
                ldb     sd_d,pcr
                lslb
                ldx     b,x
                lda     DV_FLAGS,x      ; (2026-12-26) a hard drive started
                bita    #DVF_MOVED      ;   from, and drive C now: this letter
                bne     sbk_f           ;   is a floppy's, not another of it
                lda     DV_NAME,x
                cmpa    #'C'            ; "CoCo SDC"
                bne     sbk_d
                lda     #DVK_SDC
                rts
sbk_d           cmpa    #'D'            ; "DriveWire", "DriveWire (Becker)"
                bne     sbk_i
                lda     DV_NAME+10,x
                cmpa    #'('
                bne     sbk_dw
                lda     #DVK_BECKER
                rts
sbk_dw          lda     #DVK_DW
                rts
sbk_i           cmpa    #'I'            ; "IDE"
                bne     sbk_m
                lda     #DVK_IDE
                rts
sbk_m           cmpa    #'M'            ; "MOOH SD card"
                bne     sbk_f
                lda     #DVK_MOOH
                rts
sbk_f           clra                    ; "Floppy": DVK_FLOPPY
                rts

; by driver kind: the short name's two letters, flags, swap priority, icon
sd_kinds        fcc     "FD"            ; 0 a floppy
                fcb     DF_REM|DF_SLOW,1,DI_FLOPPY
                fcc     "DW"            ; 1 DriveWire (the bit banger)
                fcb     DF_SLOW,2,DI_NET
                fcc     "DW"            ; 2 DriveWire (Becker)
                fcb     0,2,DI_NET
                fcc     "HD"            ; 3 IDE
                fcb     0,3,DI_HARD
                fcc     "HD"            ; 4 a hard drive image (the boot
                fcb     0,2,DI_HARD     ;   disk's own driver)
                fcc     "SD"            ; 5 the CoCo SDC
                fcb     DF_REM,3,DI_SD
                fcc     "SD"            ; 6 the MOOH's SD card
                fcb     DF_REM,3,DI_SD
                fcc     "HD"            ; 7 an emulator's virtual hard disk
                fcb     0,3,DI_HARD     ;   (VCC, MAME; 0.740)
                fcc     "RA"            ; 8 RAM0, the CoCoPSG's RAM (0.746:
                fcb     0,9,DI_RAM      ;   "RAM", sdd_ram; the fastest swap)
sd_grp          fcb     0,1,1,2,2,3,3,2,4  ; each kind's numbering: FD, DW, HD,
                                        ;   SD, RAM
sd_trk          fcb     35,35,40,80     ; driveType's tracks (0: as 35)
sd_d            fcb     0
sd_t            fcb     0
sd_cnt          zmb     5
