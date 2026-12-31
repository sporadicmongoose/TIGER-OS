# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# TIGER - build
#   make            CoCo 2 build (default)
#   make TARGET=3   CoCo 3 build

TARGET  ?= 2
# the system font; a test build with the 2-pixel-stroke font:
#   make SYSFONT=fonts/tiger9w.txt BUILD=build/wide
LWASM   ?= lwasm
PYTHON  ?= python3
SYSFONT ?= fonts/tiger8n.txt
BUILD   ?= build/coco$(TARGET)
ASFLAGS := --6809 --pragma=undefextern,forwardrefmax -I include -I $(BUILD) -DTARGET=$(TARGET)
# apps: no undefextern, so a name missing from the public API is an error
# FULL320=1: a test build whose first start is on GIME Screen (never a release);
# FULL320=2: on GIME Screen 640
APPFLAGS := $(if $(FULL320),-DFULL320=$(FULL320)) --6809 --pragma=forwardrefmax -I include -I $(BUILD) -I apps -DTARGET=$(TARGET)

# tiger.dsk is the 720K (80 tracks, double sided) development disk, the only
# one built by default. test35.dsk (35 tracks, no deskTop) is built for the Kernal
# tests (make tests)
all: $(BUILD)/tiger.dsk svcheck

# (0.550) no window bigger than the save-under area (2026-11-09:
# the GUI's boxes within the 3K back buffer; DoDlgBox refuses bigger ones)
SVFIT := 3030
.PHONY: svcheck
svcheck: $(MODS) tools/svcheck.py
	$(PYTHON) tools/svcheck.py $(SVFIT) $(MODS)

WALLP := $(BUILD)/paper/wallpaper1-ripples.scr
# make release: the disks to hand out, named as the releases
# (tiger-0NNN-..., NNN from TIGER's version in include/version.inc)
# (2026-12-22) TIGER's version is MAJOR.MINOR.REVISION from 0.8.1 on, as the
# Kernal's: the release folder releases/0.8.1/, its zips tiger-0.8.1-*.zip
VER := $(shell sed -n 's/.*fcc *"\([0-9][0-9.]*\)".*/\1/p' include/version.inc | head -1)
REL := $(BUILD)/release/tiger-$(VER)
# the series (MAJOR.MINOR) has a folder of its own: releases/0.8/0.8.1/
SERIES := $(shell echo $(VER) | cut -d. -f1,2)
.PHONY: release
release: $(BUILD)/tigerhdlaunch720.dsk $(BUILD)/thistle.dsk $(BUILD)/tigerhd.vhd $(BUILD)/tigerhy.vhd $(BUILD)/tigersdc2.dsk \
		$(BUILD)/tigermoohsd.img $(BUILD)/tigeros.dsk \
		$(BUILD)/install.dsk $(BUILD)/install2.dsk \
		$(BUILD)/ttgohd.vhd $(BUILD)/ttgovhdlaunch.dsk svcheck
	# (2026-11-17: no floppy-only disks any more; the release is the
	# 156K launch disks and the hard drive images. The floppies are still made
	# by name for tests: tiger.dsk, tigertest.dsk ...)
	rm -rf $(BUILD)/release
	mkdir -p $(BUILD)/release
	# (0.717; 2026-12-07: the CoCo SDC takes 8.3 names only) the
	# files inside are named 8.3; the zip and README.TXT say which is which
	$(PYTHON) tools/mkrelzip.py $(REL)-hdd.zip $(VER) \
		$(BUILD)/thistle.dsk THISTLE.DSK "156K boot disk for TIGERHD.VHD: Thistle, a boot manager (IDE, XRoar, VCC's hard drive). DOS starts it" \
		thistle/README.md THISTLE.TXT "About Thistle, and its licence" \
		$(THSRC) THISTLE.TGZ "Thistle's source (a .tar.gz file)" \
		$(BUILD)/tigerhd.vhd TIGERHD.VHD "15MB hard drive image (IDE, DriveWire, CoCo SDC, VCC/MAME virtual hard disk; boots on its own on the SDC)" \
		$(BUILD)/tigerhy.vhd TIGERHY.VHD "15MB hard drive image in HyFS, TIGER's own file system. THISTLE.DSK starts it, on IDE or as a virtual hard disk" \
		$(BUILD)/tigersdc2.dsk TIGER2MB.DSK "2MB hard drive image, boots on its own on the CoCo SDC (and XRoar's)" \
		$(BUILD)/tigerhdlaunch720.dsk LNCHHD.DSK "720K launch disk for TIGER in the CoCo SDC's drive 1, which Thistle can't start yet; works with the other drives too" \
		$(BUILD)/tigermoohsd.img MOOHSD.IMG "30MB MOOH SD card image" \
		docs/release-notes/testing.md TESTING.TXT "Trying TIGER on a real Color Computer: what to do, and what to send us" \
		docs/release-notes/whatsnew.md WHATSNEW.TXT "What's new in each release"
	# (0.720; 2026-12-12: the images go on GitHub, not Drive) a copy
	# for the repository's releases/ folder, committed with the release
	$(PYTHON) tools/mkrelzip.py $(REL)-720k.zip $(VER) \
		$(BUILD)/tigeros.dsk TIGEROS.DSK "720K recovery disk (drive A; DOS starts it). TIGER needs a hard drive or an SD card to operate" \
		docs/release-notes/testing.md TESTING.TXT "Trying TIGER on a real Color Computer: what to do, and what to send us" \
		docs/release-notes/whatsnew.md WHATSNEW.TXT "What's new in each release"
	# (2026-12-15) the TTGO VGA32 board's set: the pointer a mouse;
	# (2026-12-19) a hard drive install: the 156K launch disk and the
	# image only (the image holds the system and the programs)
	$(PYTHON) tools/mkrelzip.py $(REL)-ttgo.zip $(VER) \
		$(BUILD)/ttgovhdlaunch.dsk LNCHVHD.DSK "156K launch disk: the board's virtual hard disk, TIGERHD.VHD" \
		$(BUILD)/ttgohd.vhd TIGERHD.VHD "15MB hard drive image for the board's virtual hard disk" \
		docs/release-notes/testing.md TESTING.TXT "Trying TIGER on a real Color Computer: what to do, and what to send us" \
		docs/release-notes/whatsnew.md WHATSNEW.TXT "What's new in each release"
	# (2026-12-23) no test program on any image that ships
	# (2026-12-27) installing: one 720K disk, and Thistle to start it after
	$(PYTHON) tools/mkrelzip.py $(REL)-install.zip $(VER) \
		$(BUILD)/install.dsk INSTALL1.DSK "720K install disk 1: DOS starts it. Puts TIGER on a hard drive, with partitions if wanted" \
		$(BUILD)/install2.dsk INSTALL2.DSK "720K install disk 2: games, demos and wallpapers. Install TIGER asks for it" \
		$(BUILD)/thistle.dsk THISTLE.DSK "156K boot disk: starts the installed hard drive (IDE, VCC's)" \
		thistle/README.md THISTLE.TXT "About Thistle, and its licence" \
		$(THSRC) THISTLE.TGZ "Thistle's source (a .tar.gz file)" \
		docs/release-notes/testing.md TESTING.TXT "Trying TIGER on a real Color Computer: what to do, and what to send us" \
		docs/release-notes/whatsnew.md WHATSNEW.TXT "What's new in each release"
	$(PYTHON) tools/relcheck.py Makefile $(REL)-install.zip $(REL)-hdd.zip $(REL)-720k.zip $(REL)-ttgo.zip
	# (2026-12-22) the SDK, from the same tree: headers, tools, examples
	$(PYTHON) tools/mksdk.py $(BUILD) $(REL)-sdk.zip
	mkdir -p ../releases/$(SERIES)/$(VER)
	cp $(THSRC) ../releases/$(SERIES)/$(VER)/
	cp $(REL)-install.zip $(REL)-hdd.zip $(REL)-720k.zip $(REL)-ttgo.zip $(REL)-sdk.zip ../releases/$(SERIES)/$(VER)/
	# (2026-12-15) each release folder's WHATSNEW.md, made from
	# docs/release-notes/whatsnew.md (its entry for this version written first)
	$(PYTHON) tools/relnotes.py
	@ls -1 $(BUILD)/release

# Phase 0 boot test (obsolete): make build/coco2/boottest.dsk

$(BUILD)/font8.inc: tools/mkfont.py | $(BUILD)
	$(PYTHON) $< $@

$(BUILD)/boottest.bin: boot/boottest.asm include/*.inc $(BUILD)/font8.inc
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/boottest.lst -o $@ $<

$(BUILD)/boot.bin: boot/boot.asm include/*.inc $(BUILD)/font8.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/boot.lst -o $@ $<

# (0.668) every launch disk starts three ways (2026-11-17/18; the
# Boot disk of 0.621 retired): DOS, RUN"TIGER" on Disk BASIC 1.0 (BOOT.BIN:
# boot/bootl.asm) and a Dragon's BOOT (boot/bootdgn.asm); tools/mkdsk.py
# --threeway
$(BUILD)/bootl.bin: boot/bootl.asm | $(BUILD)
	$(LWASM) --6809 --format=raw --list=$(BUILD)/bootl.lst -o $@ $<
# (0.669) the Dragon's side: boot.asm's loader for the Dragon (the WD2797
# read directly), loading .KERNALD (kernaldg.img: the Dragon's floppy driver)
$(BUILD)/bootdgn.bin: boot/boot.asm include/*.inc $(BUILD)/font8.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) -DDRAGON --format=raw --list=$(BUILD)/bootdgn.lst -o $@ $<
# (0.694) the hard drive image's loader on the CoCo SDC: sectors read by LSN
# in the SDC's command mode (tools/mkhdd.py --boot)
$(BUILD)/bootsdc.bin: boot/boot.asm include/*.inc $(BUILD)/font8.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) -DSDCBOOT --format=raw --list=$(BUILD)/bootsdc.lst -o $@ $<
THREEWAY3 := --threeway $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin
THREEWAY := $(THREEWAY3) --dbootdrv "Dragon Floppy=$(BUILD)/floppydg.drv"

$(BUILD)/tiger8.inc: tools/mkbsw.py $(SYSFONT) | $(BUILD)
	$(PYTHON) tools/mkbsw.py $(SYSFONT) $(BUILD)/tiger8.bin $@ tiger8_rec

# TIGER's shared GUI assets (art/gui_assets.py), for any module that draws them
$(BUILD)/guiassets.inc: tools/mkguiassets.py art/gui_assets.py | $(BUILD)
	$(PYTHON) tools/mkguiassets.py $@

$(BUILD)/geosvars.inc: tools/mkvars.py kernal/kvars.inc | $(BUILD)
	$(PYTHON) tools/mkvars.py kernal/kvars.inc $@

$(BUILD)/geosjt.inc: tools/mkjt.py tools/geos_jumptable.txt tools/tiger_jumptable.txt kernal/*.asm | $(BUILD)
	$(PYTHON) tools/mkjt.py tools/geos_jumptable.txt kernal/*.asm $@

$(BUILD)/kernal.bin: kernal/*.asm kernal/*.inc include/*.inc $(BUILD)/font8.inc $(BUILD)/geosjt.inc $(BUILD)/tiger8.inc tools/k2split.py tools/kpart.py kernal/stem.txt
	$(LWASM) $(ASFLAGS) -I kernal --format=raw --list=$(BUILD)/kernal.lst -o $(BUILD)/kernal.all kernal/kernal.asm
	$(PYTHON) tools/k2split.py $(BUILD)/kernal.all $(BUILD)/kernal.lst $@ $(BUILD)/kpart2a.bin
	@$(PYTHON) tools/kcheck.py $(BUILD)/kernal.lst $(BUILD)/kernal.bin || (rm -f $@; exit 1)

# drive A's kind (driveType bits) for each boot disk: 80 DS 3.5" ($0F), 40 DS 5.25" ($06)
$(BUILD)/kernal720.bin: kernal/*.asm kernal/*.inc include/*.inc $(BUILD)/font8.inc $(BUILD)/geosjt.inc $(BUILD)/tiger8.inc tools/k2split.py tools/kpart.py kernal/stem.txt
	$(LWASM) $(ASFLAGS) -DDRVA=15 -I kernal --format=raw --list=$(BUILD)/kernal720.lst -o $(BUILD)/kernal720.all kernal/kernal.asm
	$(PYTHON) tools/k2split.py $(BUILD)/kernal720.all $(BUILD)/kernal720.lst $@ $(BUILD)/kpart2.bin
	@$(PYTHON) tools/kcheck.py $(BUILD)/kernal720.lst $(BUILD)/kernal720.bin || (rm -f $@; exit 1)

# (2026-12-28) the Kernal's second part (kernal/k2.asm): the same pieces for
# both, as "Kernal Part 2" on the disk (apps/kpart2.asm)
$(BUILD)/k2syms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k2_src k2_adr k2_blk k2_slt k2_n k2_ad2 k2_id k2_cur K2_FRAME DRV_AREA mm_rel bv_fs rrl_1 k_SetDevice mm_newtop mm_start > $@
# (2026-12-30) the system's own pieces behind the Kernal's (SysPiece; docs/
# kernal-parts.md): apps/NAME.asm for each name here; the first is piece 3
SYSPIECES ?= taskfar
$(BUILD)/piece_%.raw: apps/%.asm include/*.inc $(BUILD)/geosvars.inc $(BUILD)/k2syms.inc
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/piece_$*.lst -o $@ $<
$(BUILD)/syspcs.bin: $(SYSPIECES:%=$(BUILD)/piece_%.raw) tools/syspiece.py Makefile
	$(PYTHON) tools/syspiece.py 3 $(SYSPIECES:%=$(BUILD)/piece_%.raw) $@
$(BUILD)/syspcs.mod: apps/kpart2.asm $(BUILD)/k2syms.inc $(BUILD)/syspcs.bin $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) -DSYSP --format=raw -o $(BUILD)/syspcs.raw apps/kpart2.asm
	$(PYTHON) tools/mkmod.py $(BUILD)/syspcs.raw $@
SYSMOD := $(if $(strip $(SYSPIECES)),$(BUILD)/syspcs.mod)
SYSUTIL := $(if $(strip $(SYSPIECES)),--util "System Pieces=$(BUILD)/syspcs.mod")
$(BUILD)/kpart2.mod: apps/kpart2.asm $(BUILD)/k2syms.inc $(BUILD)/kernal.bin $(BUILD)/kernal720.bin $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	@cmp $(BUILD)/kpart2.bin $(BUILD)/kpart2a.bin
	$(LWASM) $(APPFLAGS) --format=raw -o $(BUILD)/kpart2.raw apps/kpart2.asm
	$(PYTHON) tools/mkmod.py $(BUILD)/kpart2.raw $@

# TigerSHELL's commands (their rule: below, at shell.mod)
SHCMDS := $(patsubst apps/cmds/%.asm,$(BUILD)/cmds/%,$(wildcard apps/cmds/*.asm)) $(BUILD)/cmds/manual
MODS := $(SYSMOD) $(BUILD)/desktop.mod $(BUILD)/startmenu.mod $(BUILD)/computer.mod $(BUILD)/shstart.mod $(BUILD)/cmds/shell.64k $(BUILD)/cmds/shell.banks $(SHCMDS) $(BUILD)/hello.mod $(BUILD)/calc.mod $(BUILD)/mines.mod $(BUILD)/notepad.mod $(BUILD)/drives.mod $(BUILD)/diskcopy.mod \
	$(BUILD)/rename.mod $(BUILD)/verify.mod $(BUILD)/format.mod $(BUILD)/filecopy.mod $(BUILD)/sysinfo.mod $(BUILD)/taskmgr.mod $(BUILD)/swapset.mod $(BUILD)/vmtest.mod $(BUILD)/finfo.mod $(BUILD)/vmmgr.mod $(BUILD)/vmcore.mod $(BUILD)/vmsw.mod $(BUILD)/vmstream.mod $(BUILD)/vmload.mod $(BUILD)/clipbd.mod $(BUILD)/vmbank.mod $(BUILD)/farcall.mod $(BUILD)/maps.mod $(BUILD)/clock.mod $(BUILD)/setup.mod $(BUILD)/video.mod $(BUILD)/vidvdg.mod $(BUILD)/vidgime.mod $(BUILD)/video3.mod $(BUILD)/desk3.mod $(BUILD)/save3.mod $(BUILD)/full3.mod $(BUILD)/full4.mod $(BUILD)/let640.mod $(BUILD)/display.mod $(BUILD)/fstest.mod $(BUILD)/input.mod $(BUILD)/fsel.mod $(BUILD)/fonts.mod \
	$(BUILD)/clockinfo.mod $(BUILD)/settings.mod $(BUILD)/diskutil.mod $(BUILD)/tigerinfo.mod $(BUILD)/trash.mod $(BUILD)/thset.mod $(BUILD)/joystick.mod $(BUILD)/mpiset.mod $(BUILD)/fname.mod $(BUILD)/errors.mod $(BUILD)/parted.mod $(BUILD)/tora.da $(BUILD)/toolkit.mod $(BUILD)/textin.mod $(BUILD)/filetools.mod $(BUILD)/uilib.mod $(BUILD)/uismall.mod $(BUILD)/tdraw.mod $(BUILD)/dispcalls.mod $(BUILD)/iolib.mod $(BUILD)/printer.mod $(BUILD)/fontlib.mod $(BUILD)/soundlib.mod $(BUILD)/sndssc.mod $(BUILD)/sndo90.mod $(BUILD)/sndgmc.mod $(BUILD)/speech.mod $(BUILD)/sndset.mod $(BUILD)/sfssc.mod $(BUILD)/sfo90.mod $(BUILD)/sfgmc.mod $(BUILD)/sfcomp.mod $(BUILD)/prnset.mod $(BUILD)/prntest.mod $(BUILD)/sayplay.mod $(BUILD)/music.mod $(BUILD)/panels.mod $(BUILD)/sprites.mod $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(BUILD)/dwdrv.mod $(BUILD)/bkdrv.mod $(BUILD)/idedrv.mod $(BUILD)/vhddrv.mod $(BUILD)/psgdrv.mod $(BUILD)/sdcdrv.mod $(BUILD)/moohsd.mod $(BUILD)/xcache.mod $(BUILD)/swapwin.mod $(BUILD)/startup.mod $(BUILD)/theme.bin $(BUILD)/rsdos.mod $(BUILD)/programs.mod $(BUILD)/users.mod $(BUILD)/newhome.mod $(BUILD)/mathlib.mod $(BUILD)/winmgr.mod $(BUILD)/drawlib.mod $(BUILD)/draw64.mod $(BUILD)/fdlib.mod $(BUILD)/terminal.mod $(BUILD)/fmtflp.mod $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod
# (2026-12-23) svcheck's modules: its rule (line 29) is read before MODS
# is set, so its prerequisites were empty and make -j2 ran it too early
svcheck: $(MODS)
# TESTAPPS: extra files for a one-off test build of the 720K disk (never set for a release)
TESTAPPS ?=
# (2026-12-23) no test program in this list: they are on the test disk only
# (TESTAPPS, tools/relcheck.py)
# (2026-12-30) wallpapers 2 to 8: on the second disk of the sets
PAPERS := --file "SYSTEM:Wallpaper 2=$(BUILD)/paper/wallpaper2-horizon.scr" --file "SYSTEM:Wallpaper 3=$(BUILD)/paper/wallpaper3-dusk.scr" --file "SYSTEM:Wallpaper 4=$(BUILD)/paper/wallpaper4-stripes.scr" --file "SYSTEM:Wallpaper 5=$(BUILD)/paper/wallpaper5-tora.scr" --file "SYSTEM:Wallpaper 6=$(BUILD)/paper/wallpaper6-lake.scr" --file "SYSTEM:Wallpaper 7=$(BUILD)/paper/parrot-color.scr" --file "SYSTEM:Wallpaper 8=$(BUILD)/paper/parrot-bw.scr"
DSKFILES := --app "DESK TOP=$(BUILD)/desktop.mod" --app TigerSHELL=$(BUILD)/shstart.mod --cmds $(BUILD)/cmds --da Calculator=$(BUILD)/calc.mod --da Minesweeper=$(BUILD)/mines.mod --file "SYSTEM:Wallpaper 1=$(BUILD)/paper/wallpaper1-ripples.scr" $(PAPERS) \
	--da Notepad=$(BUILD)/notepad.mod --da "Say & Play=$(BUILD)/sayplay.mod" --da Music=$(BUILD)/music.mod --file EXAMPLES:Music/BACH.SNG=songs/BACH.SNG --panel Drives=$(BUILD)/drives.mod --util "Disk Copy=$(BUILD)/diskcopy.mod" \
	--panel "Rename Disk=$(BUILD)/rename.mod" --panel "Verify Disk=$(BUILD)/verify.mod" --util Format=$(BUILD)/format.mod --util "File Copy=$(BUILD)/filecopy.mod" --da "System Info=$(BUILD)/sysinfo.mod" --da "Task Manager=$(BUILD)/taskmgr.mod" --da Fonts=$(BUILD)/fonts.mod --da Tora=$(BUILD)/tora.da --panel "Swap Files=$(BUILD)/swapset.mod" --panel "File Info=$(BUILD)/finfo.mod" --util "VM Manager=$(BUILD)/vmmgr.mod" --util "VM Core=$(BUILD)/vmcore.mod" --util "VM Text=$(BUILD)/vmsw.mod" --util "VM Streams=$(BUILD)/vmstream.mod" --util "VM Load=$(BUILD)/vmload.mod" --util "Clip Library=$(BUILD)/clipbd.mod" --util "VM Bank=$(BUILD)/vmbank.mod" --util "Far Calls=$(BUILD)/farcall.mod" --util "Maps=$(BUILD)/maps.mod" --panel "Clock=$(BUILD)/clock.mod" --panel "Set Up=$(BUILD)/setup.mod" --util "Video=$(BUILD)/video.mod" --util "Display.VDG=$(BUILD)/vidvdg.mod" --util "Display.GIME=$(BUILD)/vidgime.mod" --util "GIME Video=$(BUILD)/video3.mod" --util "GIME Desk=$(BUILD)/desk3.mod" --util "GIME Save=$(BUILD)/save3.mod" --util "GIME Screen=$(BUILD)/full3.mod" --util "GIME Screen 640=$(BUILD)/full4.mod" --util "GIME Letters=$(BUILD)/let640.mod" --panel "Display=$(BUILD)/display.mod" --panel "Keyboard Mouse=$(BUILD)/input.mod" --util "File Selector=$(BUILD)/fsel.mod" \
	--panel "Start Menu=$(BUILD)/startmenu.mod" --panel "Computer=$(BUILD)/computer.mod" --panel "Clock Info=$(BUILD)/clockinfo.mod" --panel "Settings=$(BUILD)/settings.mod" --panel "Disk Utilities=$(BUILD)/diskutil.mod" --panel "TIGER Info=$(BUILD)/tigerinfo.mod" --panel "Trash=$(BUILD)/trash.mod" --panel "Thistle=$(BUILD)/thset.mod" --panel "Joystick=$(BUILD)/joystick.mod" --panel "Multi-Pak=$(BUILD)/mpiset.mod" --panel "File Name=$(BUILD)/fname.mod" --util "Error Messages=$(BUILD)/errors.mod" --util "Partitions=$(BUILD)/parted.mod" --util Toolkit=$(BUILD)/toolkit.mod --util "Text Box=$(BUILD)/textin.mod" --util "File Tools=$(BUILD)/filetools.mod" --util "UI Library=$(BUILD)/uismall.mod" --util "UI Drop-down=$(BUILD)/uilib.mod" --util "Display Manager=$(BUILD)/tdraw.mod" --util "Display Calls=$(BUILD)/dispcalls.mod" --util "I/O Library=$(BUILD)/iolib.mod" --util "Print Library=$(BUILD)/printer.mod" --util "Math Library=$(BUILD)/mathlib.mod" --util "Draw Library=$(BUILD)/drawlib.mod" --util "Draw 64K=$(BUILD)/draw64.mod" --util "Window Manager=$(BUILD)/winmgr.mod" --util "Handles=$(BUILD)/fdlib.mod" --util "Terminal=$(BUILD)/terminal.mod" --util "Font Library=$(BUILD)/fontlib.mod" --util "Sound Library=$(BUILD)/soundlib.mod" --util "Sound SSC=$(BUILD)/sndssc.mod" --util "Sound O90=$(BUILD)/sndo90.mod" --util "Sound GMC=$(BUILD)/sndgmc.mod" --util "Speech=$(BUILD)/speech.mod" --panel "Sound=$(BUILD)/sndset.mod" --util "Sound.SSC=$(BUILD)/sfssc.mod" --util "Sound.O90=$(BUILD)/sfo90.mod" --util "Sound.GMC=$(BUILD)/sfgmc.mod" --util "Sound.Computer=$(BUILD)/sfcomp.mod" --panel "Printer=$(BUILD)/prnset.mod" --panel "Print Test=$(BUILD)/prntest.mod" --util "Panels=$(BUILD)/panels.mod" --util "Sprites=$(BUILD)/sprites.mod" --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "DriveWire=$(BUILD)/dwdrv.mod" --util "Becker=$(BUILD)/bkdrv.mod" --util "IDE=$(BUILD)/idedrv.mod" --util "Virtual HD=$(BUILD)/vhddrv.mod" --util "PSG RAM=$(BUILD)/psgdrv.mod" --util "SDC=$(BUILD)/sdcdrv.mod" --util "MOOH SD=$(BUILD)/moohsd.mod" --util "Disk Cache=$(BUILD)/xcache.mod" --util "Swap Windows=$(BUILD)/swapwin.mod" --util "Start-up=$(BUILD)/startup.mod" --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "HyFS Memory=$(BUILD)/hyfsmem.mod" --util "Memory Pool=$(BUILD)/hypool.mod" --util "Scheduler=$(BUILD)/sched.mod" --util "Scheduler 3=$(BUILD)/sched3.mod" --util "Floppy Format=$(BUILD)/fmtflp.mod" --panel "RS-DOS Disk=$(BUILD)/rsdos.mod" --panel "Programs=$(BUILD)/programs.mod" --panel "User Manager=$(BUILD)/users.mod" --panel "New Home=$(BUILD)/newhome.mod"

# (2026-12-28) programs that go on the disks divided (tools/mkprog.py): their
# code runs from far memory. Checked by tools/check_access.py (each opened from
# HyFS or RBF and closed again) and tools/check_gime24.py;
# Set Up by tools/check_setup.py
BANKED := calc mines notepad sysinfo taskmgr clock drives thset settings setup swapset users
DSKWHOLE := $(DSKFILES)
$(foreach m,$(BANKED),$(eval DSKFILES := $$(subst $$(BUILD)/$(m).mod,$$(BUILD)/banks/$(m).mod,$$(DSKFILES))))
MODS += $(BANKED:%=$(BUILD)/banks/%.mod)

# The 156K set (a 35-track disk, a FujiNet slot; 2026-11-09): no
# Tora, VM Test, Swap Files, VM Manager or Disk Cache (no room to swap, no
# extended RAM to cache in), and no Format on DriveWire (no tracks to write)
DSKSLIM := --app "DESK TOP=$(BUILD)/desktop.mod" --da Calculator=$(BUILD)/calc.mod \
	--da Notepad=$(BUILD)/notepad.mod --panel Drives=$(BUILD)/drives.mod --util "Disk Copy=$(BUILD)/diskcopy.mod" \
	--panel "Rename Disk=$(BUILD)/rename.mod" --panel "Verify Disk=$(BUILD)/verify.mod" --util "File Copy=$(BUILD)/filecopy.mod" --da "System Info=$(BUILD)/sysinfo.mod" --da "Task Manager=$(BUILD)/taskmgr.mod" --da Fonts=$(BUILD)/fonts.mod --panel "File Info=$(BUILD)/finfo.mod" --panel "Clock=$(BUILD)/clock.mod" --panel "Set Up=$(BUILD)/setup.mod" --util "Video=$(BUILD)/video.mod" --util "Display.VDG=$(BUILD)/vidvdg.mod" --util "Display.GIME=$(BUILD)/vidgime.mod" --util "GIME Video=$(BUILD)/video3.mod" --util "GIME Desk=$(BUILD)/desk3.mod" --util "GIME Save=$(BUILD)/save3.mod" --util "GIME Screen=$(BUILD)/full3.mod" --util "GIME Screen 640=$(BUILD)/full4.mod" --util "GIME Letters=$(BUILD)/let640.mod" --panel "Display=$(BUILD)/display.mod" --panel "Keyboard Mouse=$(BUILD)/input.mod" --util "File Selector=$(BUILD)/fsel.mod" \
	--panel "Start Menu=$(BUILD)/startmenu.mod" --panel "Computer=$(BUILD)/computer.mod" --panel "Clock Info=$(BUILD)/clockinfo.mod" --panel "Settings=$(BUILD)/settings.mod" --panel "Disk Utilities=$(BUILD)/diskutil.mod" --panel "TIGER Info=$(BUILD)/tigerinfo.mod" --panel "Trash=$(BUILD)/trash.mod" --panel "Thistle=$(BUILD)/thset.mod" --panel "Joystick=$(BUILD)/joystick.mod" --panel "File Name=$(BUILD)/fname.mod" --util "Error Messages=$(BUILD)/errors.mod" --util "Partitions=$(BUILD)/parted.mod" --util Toolkit=$(BUILD)/toolkit.mod --util "Text Box=$(BUILD)/textin.mod" --util "File Tools=$(BUILD)/filetools.mod" --util "UI Library=$(BUILD)/uismall.mod" --util "UI Drop-down=$(BUILD)/uilib.mod" --util "Display Manager=$(BUILD)/tdraw.mod" --util "Display Calls=$(BUILD)/dispcalls.mod" --util "I/O Library=$(BUILD)/iolib.mod" --util "Print Library=$(BUILD)/printer.mod" --util "Panels=$(BUILD)/panels.mod" --da Tora=$(BUILD)/tora.da --util "Sprites=$(BUILD)/sprites.mod"

# (0.578; 2026-11-11) TigerWRITE and its sample document on the
# 720K system disk too: started from the deskTop, it quits to it
TWOV := $(BUILD)/twovl.bin $(BUILD)/twov_a.bin $(BUILD)/twov_b.bin $(BUILD)/twov_c.bin $(BUILD)/twov_d.bin $(BUILD)/twov_e.bin $(BUILD)/twov_f.bin $(BUILD)/twov_g.bin $(BUILD)/twov_h.bin $(BUILD)/twov_i.bin $(BUILD)/twov_j.bin $(BUILD)/twov_k.bin $(BUILD)/twov_l.bin $(BUILD)/twov_m.bin $(BUILD)/twov_n.bin $(BUILD)/twov_o.bin
TWOVF := --file "SYSTEM:TW Ov A=$(BUILD)/twov_a.bin" --file "SYSTEM:TW Ov B=$(BUILD)/twov_b.bin" \
	--file "SYSTEM:TW Ov C=$(BUILD)/twov_c.bin" --file "SYSTEM:TW Ov D=$(BUILD)/twov_d.bin" --file "SYSTEM:TW Ov E=$(BUILD)/twov_e.bin" --file "SYSTEM:TW Ov F=$(BUILD)/twov_f.bin" --file "SYSTEM:TW Ov G=$(BUILD)/twov_g.bin" --file "SYSTEM:TW Ov H=$(BUILD)/twov_h.bin" --file "SYSTEM:TW Ov I=$(BUILD)/twov_i.bin" --file "SYSTEM:TW Ov J=$(BUILD)/twov_j.bin" --file "SYSTEM:TW Ov K=$(BUILD)/twov_k.bin" --file "SYSTEM:TW Ov L=$(BUILD)/twov_l.bin" --file "SYSTEM:TW Ov M=$(BUILD)/twov_m.bin" --file "SYSTEM:TW Ov N=$(BUILD)/twov_n.bin" --file "SYSTEM:TW Ov O=$(BUILD)/twov_o.bin"
TWOVLF := --file "SYSTEM:TW Overlays=$(BUILD)/twovl.bin"
# (2026-12-28) not on TIGER's disks: a new TigerWRITE and a new TigerBASIC are
# being made. TWAPP has the old TigerWRITE for the in-house disks (tigerapps.dsk)
TWAPP := --app TigerWRITE=$(BUILD)/tigerwrite.mod --file "SYSTEM:TW Code=$(BUILD)/twcode.bin" $(TWOVF) $(TWOVLF) --gwdoc
# (2026-12-23) Partitions also in Applications here, so the hard drive
# images (copied from this disk) show it there, not only in Disk Utilities
$(BUILD)/tiger.dsk: $(SYSMOD) $(WALLP) $(BUILD)/boot.bin $(BUILD)/kernal720.img $(MODS) $(BUILD)/parted.mod $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py tools/geosfonts.py $(wildcard fonts/doc/*.txt)
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --notes 32 $(DSKFILES) \
		--app "Partitions=$(BUILD)/parted.mod" $@

# (2026-12-27) one 720K disk has the system and the programs: tigeros.dsk,
# the release's; the two parts it was until 0.8.39 are for the hard drive
# images (applications.dsk) and the tests (system.dsk: room for a test's files)
# (0.715; 2026-12-05) the 720K set split in two: the TIGER OS disk
# (the system, its accessories, panels and drivers; it boots) and the
# Applications disk (the programs; not bootable: started from the deskTop
# with the OS disk in another drive, as the Productivity disk is; the OS
# disk comes set for two 720K drives, A and B). The
# system build makes both (it is in charge of the application disks
# too). Zork (the Z-machine) waits for a story file; the DAF Player is a test.
# (2026-12-29) the demos (demos/README.md)
DEMOMODS := $(BUILD)/pipes3d.mod $(BUILD)/shaded3d.mod $(BUILD)/boing64.mod $(BUILD)/boingxl.mod $(BUILD)/boing3.mod
DEMOS := --app "3D Pipes=$(BUILD)/pipes3d.mod" --app "Shaded 3D=$(BUILD)/shaded3d.mod" --app "Boing Ball=$(BUILD)/boing64.mod" \
	--app "Boing XL=$(BUILD)/boingxl.mod" --app "Boing Ball 3=$(BUILD)/boing3.mod" \
	--file "LIBRARY:Boing 64K Data=demos/boing-64k-data.vlir" --file "LIBRARY:Boing NTSC=demos/boing-ntsc.vlir" --file "LIBRARY:Boing PAL=demos/boing-pal.vlir"
$(BUILD)/pipes3d.mod: demos/pipes-3d.bin tools/mkdemo.py
	$(PYTHON) tools/mkdemo.py $< $@
$(BUILD)/shaded3d.mod: demos/shaded-3d.bin tools/mkdemo.py
	$(PYTHON) tools/mkdemo.py $< $@
$(BUILD)/boing64.mod: demos/boing-ball.asm tools/mkdemo.py
	$(LWASM) --6809 --format=raw --pragma=noindex0tonone -o $(BUILD)/boing64.raw $<
	$(PYTHON) tools/mkdemo.py $(BUILD)/boing64.raw $@
$(BUILD)/boingxl.mod: demos/boing-xl.asm tools/mkdemo.py
	$(LWASM) --6809 --format=raw --pragma=noindex0tonone -o $(BUILD)/boingxl.raw $<
	$(PYTHON) tools/mkdemo.py $(BUILD)/boingxl.raw $@
DSKCORE = $(subst $(PAPERS),,$(DSKFILES))
APPSET := --app Solitaire=$(BUILD)/solitaire.mod \
	--app Chess=$(BUILD)/chess.mod --app Commander=$(BUILD)/commander.mod
$(BUILD)/system.dsk: $(WALLP) $(BUILD)/boot.bin $(BUILD)/kernal720.img $(MODS) $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py tools/geosfonts.py $(wildcard fonts/doc/*.txt)
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 2,0x0F,0,0 --notes 64 $(DSKFILES) $@
$(BUILD)/tigeros.dsk: $(BUILD)/system.dsk $(BUILD)/applications.dsk
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 2,0x0F,0,0 --swap 32 --notes 32 \
		$(DSKCORE) $(APPSET) --app "Partitions=$(BUILD)/parted.mod" $@
# the second disk of the install set; TIGER can open it as any disk too
$(BUILD)/install2.dsk: $(BUILD)/applications.dsk $(BUILD)/system.dsk
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--name "INSTALL DISK 2" --runtime --swap -1 $(APPSET) $(DEMOS) $(PAPERS) $@
$(BUILD)/applications.dsk: $(BUILD)/boot.bin $(BUILD)/solitaire.mod $(BUILD)/chess.mod $(BUILD)/commander.mod $(BUILD)/tigerpaint.mod $(DEMOMODS) $(wildcard demos/*.vlir) tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--name Applications --runtime --swap -1 $(APPSET) $(DEMOS) $@

# (0.614; 2026-11-14)
# the test disk: the 720K set and the test programs, VM Test (virtual memory,
# apps/vmtest.asm) and Font Test (the Font Library, apps/fntest.asm, 0.597)
TESTAPPS := --app "Print Check=$(BUILD)/prcheck.mod" --app "HyFS Test=$(BUILD)/hytest.mod" --app "DM Test=$(BUILD)/dmtest.mod" --app "Color Test=$(BUILD)/coltest.mod" --app "Draw Speed=$(BUILD)/drawspd.mod" --app "Window Test=$(BUILD)/wintest.mod" --app "Drop Test=$(BUILD)/droptest.mod" --app "Draw Test=$(BUILD)/drawtest.mod" --app "Picture Test=$(BUILD)/pictest.mod" --app "Handle Test=$(BUILD)/fhtest.mod" --app "GIME Test=$(BUILD)/gimetest.mod" --app "Sound Test=$(BUILD)/sndtest.mod" --app "Task Test=$(BUILD)/tasktest.mod" --app "Error Test=$(BUILD)/errtest.mod" --app "A Test=$(BUILD)/atest.aprog" --app "VM Test=$(BUILD)/vmtest.mod" --app "Linear Test=$(BUILD)/lmtest.mod" --app "Math Test=$(BUILD)/matest.mod" --app "Font Test=$(BUILD)/fntest.mod" \
	--app "Full Test=$(BUILD)/fulltest.mod" --app "Card Test=$(BUILD)/cardtest.mod" --file "USER:VLIR Test=$(BUILD)/vlirtest.bin" --file "SYSTEM:Theme Extras=$(BUILD)/extras.thm"
$(BUILD)/vlirtest.bin: tools/mkvlirt.py tools/geosfonts.py
	$(PYTHON) tools/mkvlirt.py $@
# (0.708) an A program: its starter and image joined
$(BUILD)/atest.aprog: $(BUILD)/atest.mod apps/atest_img.asm tools/mkaprog.py
	$(LWASM) $(APPFLAGS) --format=raw -o $(BUILD)/atest_img.raw apps/atest_img.asm
	$(PYTHON) tools/mkaprog.py $(BUILD)/atest.mod $(BUILD)/atest_img.raw $@
$(BUILD)/lmtest.mod: apps/linmem.asm
$(BUILD)/lmbig.mod: apps/linmem.asm
$(BUILD)/lmspeed.mod: apps/linmem.asm
# (2026-12-23) backed pages in the emulator (tools/check_backed.py); not in
# make tests
$(BUILD)/bksyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k_VMBack > $@
$(BUILD)/bktest.mod: $(BUILD)/bksyms.inc
$(BUILD)/bktest.dsk: $(BUILD)/tiger.dsk $(BUILD)/bktest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --notes 8 $(DSKFILES) --app "Backed Test=$(BUILD)/bktest.mod" --autostart "Backed Test" $@
# (2026-12-22) a program bigger than the CPU's map: ten code segments, 80,000
# bytes, run by far calls (apps/bigcode.asm); its own disk (drive C an IDE HyFS
# drive: IDEHD for tools/xrdev.py; or a MOOH); not in make tests
$(BUILD)/bigcode.bin $(BUILD)/bigcode.inc: tools/mkbigcode.py tools/mkfar.py tools/farsplit.py tools/geosfonts.py
	LWASM=$(LWASM) $(PYTHON) tools/mkbigcode.py $(BUILD)/bigcode.bin $(BUILD)/bigcode.inc
$(BUILD)/bigcode.mod: $(BUILD)/bigcode.inc
# (the applications and panels it can do without: room for the 80K of code)
BIGSLIM = $(subst --util "Print Library=$(BUILD)/printer.mod",,$(subst --panel "Clock Info=$(BUILD)/clockinfo.mod",,$(subst --util "GIME Video=$(BUILD)/video3.mod" --util "GIME Desk=$(BUILD)/desk3.mod" --util "GIME Save=$(BUILD)/save3.mod" --util "GIME Screen=$(BUILD)/full3.mod" --util "GIME Screen 640=$(BUILD)/full4.mod" --util "GIME Letters=$(BUILD)/let640.mod",,$(subst --panel "Disk Utilities=$(BUILD)/diskutil.mod",,$(subst --panel "TIGER Info=$(BUILD)/tigerinfo.mod",,$(subst --util "Partitions=$(BUILD)/parted.mod",,$(subst --da "Task Manager=$(BUILD)/taskmgr.mod",,$(subst --panel "Rename Disk=$(BUILD)/rename.mod",,$(subst --util "File Copy=$(BUILD)/filecopy.mod",,$(subst --panel "Verify Disk=$(BUILD)/verify.mod",,$(subst --util "Disk Copy=$(BUILD)/diskcopy.mod",,$(subst --da "System Info=$(BUILD)/sysinfo.mod",,$(subst --da Fonts=$(BUILD)/fonts.mod,,$(subst --da Tora=$(BUILD)/tora.da,,$(subst --da Notepad=$(BUILD)/notepad.mod,,$(subst --da Calculator=$(BUILD)/calc.mod,,$(DSKSLIM)))))))))))))))))
$(BUILD)/bigcode.dsk: $(BUILD)/system.dsk $(BUILD)/bigcode.mod $(BUILD)/bigcode.bin
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 4 --fonts California $(BIGSLIM) --util "VM Manager=$(BUILD)/vmmgr.mod" --util "VM Core=$(BUILD)/vmcore.mod" --util "VM Text=$(BUILD)/vmsw.mod" --util "VM Streams=$(BUILD)/vmstream.mod" --util "VM Load=$(BUILD)/vmload.mod" --util "Clip Library=$(BUILD)/clipbd.mod" --util "VM Bank=$(BUILD)/vmbank.mod" --util "Far Calls=$(BUILD)/farcall.mod" --app "Big Code=$(BUILD)/bigcode.mod" --autostart "Big Code" \
		--util "Start-up=$(BUILD)/startup.mod" --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "IDE=$(BUILD)/idedrv.mod" --util "I/O Manager=$(BUILD)/iomgr.mod" \
		--util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "HyFS Memory=$(BUILD)/hyfsmem.mod" --util "Memory Pool=$(BUILD)/hypool.mod" --util "GIME Video=$(BUILD)/video3.mod" \
				--file "USER:Big Code Data=$(BUILD)/bigcode.bin" $@
# (2026-12-27) programs in banks: ordinary sources divided by tools/mkprog.py,
# run from their own files, no swap (docs/virtual-memory.md section 16). Bank
# Test's disk has two; it starts BANKAPP. Not in make tests
$(BUILD)/banks/%.mod: apps/%.asm tools/mkprog.py tools/farsplit.py $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	@mkdir -p $(BUILD)/banks
	LWASM=$(LWASM) $(PYTHON) tools/mkprog.py $(if $(wildcard apps/$*.prof),--profile apps/$*.prof) -Iinclude -I$(BUILD) -Iapps -DDIVIDED=1 -DTARGET=$(TARGET) $< $@
BANKAPP ?= Solitaire
BANKAPPS := --app "Solitaire=$(BUILD)/banks/solitaire.mod" --app "Chess=$(BUILD)/banks/chess.mod"
$(BUILD)/banktest.dsk: $(BUILD)/system.dsk $(BUILD)/vmcore.mod $(BUILD)/vmbank.mod $(BUILD)/banks/solitaire.mod $(BUILD)/banks/chess.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 2,0x0F,0,0 \
		--notes 4 --fonts California $(BIGSLIM) $(BANKAPPS) --autostart "$(BANKAPP)" --util "VM Manager=$(BUILD)/vmmgr.mod" --util "VM Core=$(BUILD)/vmcore.mod" \
		--util "VM Load=$(BUILD)/vmload.mod" --util "Clip Library=$(BUILD)/clipbd.mod" --util "VM Bank=$(BUILD)/vmbank.mod" --util "Far Calls=$(BUILD)/farcall.mod" --util "Start-up=$(BUILD)/startup.mod" \
		--util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "GIME Video=$(BUILD)/video3.mod" \
		--util "GIME Desk=$(BUILD)/desk3.mod" --util "GIME Save=$(BUILD)/save3.mod" --util "GIME Screen=$(BUILD)/full3.mod" --util "GIME Screen 640=$(BUILD)/full4.mod" --util "GIME Letters=$(BUILD)/let640.mod" $@
$(BUILD)/atest.mod: apps/astart.inc $(BUILD)/aksyms.inc
$(BUILD)/tigertest.dsk: $(BUILD)/tiger.dsk $(BUILD)/prcheck.mod $(BUILD)/hytest.mod $(BUILD)/dmtest.mod $(BUILD)/coltest.mod $(BUILD)/drawspd.mod $(BUILD)/drawtest.mod $(BUILD)/pictest.mod $(BUILD)/startmenu.mod $(BUILD)/wintest.mod $(BUILD)/fulltest.mod $(BUILD)/cardtest.mod $(BUILD)/droptest.mod $(BUILD)/fhtest.mod $(BUILD)/gimetest.mod $(BUILD)/sndtest.mod $(BUILD)/tasktest.mod $(BUILD)/errtest.mod $(BUILD)/atest.aprog $(BUILD)/fntest.mod $(BUILD)/vmtest.mod $(BUILD)/lmtest.mod $(BUILD)/matest.mod $(BUILD)/vlirtest.bin $(BUILD)/extras.thm
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --notes 16 $(DSKCORE) $(TESTAPPS) $@
# the apps from the 2026-11-21 import, an in-house test disk only
# (not for release): the 720K set and the six programs
GAPPS := --app TigerBASIC=$(BUILD)/tigerbasic.mod --app Solitaire=$(BUILD)/solitaire.mod \
	--app Chess=$(BUILD)/chess.mod --app Commander=$(BUILD)/commander.mod \
	--app Zork=$(BUILD)/zmachine.mod --da "DAF Player=$(BUILD)/dafplayer.mod" \
	--file USER:DAGGORAT.DAF=$(BUILD)/DAGGORAT.DAF --file USER:INVENTIO.DAF=$(BUILD)/INVENTIO.DAF \
	--file USER:STARFGHT.DAF=$(BUILD)/STARFGHT.DAF $(if $(wildcard stories/zork1.z3),--file USER:ZORK1.Z3=stories/zork1.z3)
$(BUILD)/DAGGORAT.DAF: tools/mkdaf.py | $(BUILD)
	$(PYTHON) tools/mkdaf.py $(BUILD)
$(BUILD)/tigerapps.dsk: $(BUILD)/tiger.dsk $(BUILD)/tigerwrite.mod $(BUILD)/twcode.bin $(TWOV) tools/gwdoc.py $(BUILD)/tigerbasic.mod $(BUILD)/solitaire.mod $(BUILD)/chess.mod $(BUILD)/commander.mod \
		$(BUILD)/tigerpaint.mod $(BUILD)/zmachine.mod $(BUILD)/dafplayer.mod $(BUILD)/DAGGORAT.DAF
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --notes 64 $(DSKFILES) $(TWAPP) $(GAPPS) $@

$(BUILD)/fntest.dsk: $(BUILD)/tigertest.dsk
	cp $< $@

# (0.544) a test of a driver per drive: the 720K disk and a DriveWire
# server's drives 0 and 1 by the Becker port (its driver loaded from System;
# 0.546: lettered C and D as DOS would, B a standard floppy; the test opens
# D, server drive 1, a 35-track image: drive 0 is this disk, JVC header)
$(BUILD)/tigermix.dsk: $(BUILD)/boot.bin $(BUILD)/kernal720.img $(MODS) $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --drives 3,0x21,0x21,0 $(DSKFILES) $@
# (0.545) a hard drive: the 720K disk with drive C an IDE drive (its driver
# loaded from System), and a 15MB hard drive image for it (XRoar: the IDE
# cartridge, -load-hd0 tigerhd.vhd; tools/xrdev.py: IDEHD)
$(BUILD)/tigeride.dsk: $(BUILD)/boot.bin $(BUILD)/kernal720.img $(MODS) $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --drives 3,0x01,0x33,0 $(DSKFILES) $@
# (0.694) bootable on the CoCo SDC as well (2026-11-22): drive A
# then the image itself, its TIGER Prefs one drive (launched from a floppy,
# the launch disk's drives are kept: apps/drivers.asm)
SDCBOOT := --boot $(BUILD)/bootsdc.bin --kernal $(BUILD)/kernal.bin --bootdrv "SDC Boot=$(BUILD)/sdcboot.drv"
# (2026-12-27) the hard drive image starts by itself in every kind of drive:
# a second start-up track has all their drivers (tools/mkboothd.py any; the
# kinds as Thistle numbers them, 0 when Thistle did not say). The CoCo SDC's
# own DOS command reads track 34: its loader stays there as it was
ANYBOOT := $(SDCBOOT) --anytrack $(BUILD)/anytrack.bin
ANYDRV := 2=$(BUILD)/ideboot.drv 6=$(BUILD)/vhdboot.drv 5=$(BUILD)/msdboot.drv 4=$(BUILD)/dwboot.drv 3=$(BUILD)/sdcboot.drv 0=$(BUILD)/ideboot.drv
$(BUILD)/anytrack.bin: tools/mkboothd.py $(BUILD)/boothd.bin $(BUILD)/kernal.bin $(BUILD)/ideboot.drv $(BUILD)/vhdboot.drv $(BUILD)/msdboot.drv $(BUILD)/dwboot.drv $(BUILD)/sdcboot.drv
	$(PYTHON) tools/mkboothd.py any $(BUILD)/boothd.bin $(BUILD)/kernal.bin $@ $(ANYDRV)
# (2026-12-28: here, before its first use: empty there, so boothy.bin was not
# made again for a new Kernal, and TIGER hung at the start from HyFS)
HDBDEP := include/*.inc drivers/hdboot.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
# (2026-12-27) TIGER started from a HyFS volume: .KERNAL, from sector 612 (tools/mkhystart.py)
HSSYMS := mm_alloc mm_rel k_Panic cf_boot dv_start bv_rd bv_fs rrl_1 mdl_fc mdl_rd mdl_sz mdl_find mdl_d mdl_drv mdl_base k_ReadFile mm_dispose dv_tab
$(BUILD)/hssyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(HSSYMS) > $@
$(BUILD)/hystart.bin: drivers/hystart.asm kernal/bankdrv.asm include/*.inc $(BUILD)/hssyms.inc $(BUILD)/hyfs.mod
	$(LWASM) $(ASFLAGS) -I drivers -I kernal --format=raw --list=$(BUILD)/hystart.lst -o $@ $<
$(BUILD)/hybody.bin: $(BUILD)/kernal720.bin $(BUILD)/hystart.bin tools/mkhystart.py
	$(PYTHON) tools/mkhystart.py body $(BUILD)/kernal720.bin $(BUILD)/kernal720.lst $(BUILD)/hystart.bin $@
$(BUILD)/boothy.bin: boot/boot.asm $(HDBDEP) $(BUILD)/font8.inc
	$(LWASM) $(ASFLAGS) -DHDBOOT -DHYBOOT --format=raw --list=$(BUILD)/boothy.lst -o $@ $<
HYDRV := 2=$(BUILD)/ideboot.drv 6=$(BUILD)/vhdboot.drv 5=$(BUILD)/msdboot.drv 4=$(BUILD)/dwboot.drv 3=$(BUILD)/sdcboot.drv 0=$(BUILD)/sdcboot.drv
$(BUILD)/hytrack.bin: $(BUILD)/boothy.bin $(BUILD)/hybody.bin tools/mkhystart.py tools/mkboothd.py $(BUILD)/ideboot.drv $(BUILD)/vhdboot.drv $(BUILD)/msdboot.drv $(BUILD)/dwboot.drv $(BUILD)/sdcboot.drv
	$(PYTHON) tools/mkhystart.py track $(BUILD)/boothy.bin $(BUILD)/hybody.bin $@ $(HYDRV)
# (2026-12-29) the Kernal's banks: what starts HyFS and the memory manager
BANKMODS := "I/O Manager=$(BUILD)/iomgr.mod" "Drivers=$(BUILD)/drivers.mod" "HyFS=$(BUILD)/hyfs.mod" "HyFS Gate=$(BUILD)/hyfsgate.mod" \
	"HyFS Write=$(BUILD)/hyfswr.mod" "HyFS Memory=$(BUILD)/hyfsmem.mod" "VM Core=$(BUILD)/vmcore.mod" "VM Manager=$(BUILD)/vmmgr.mod" \
	"Far Calls=$(BUILD)/farcall.mod" "Kernal Part 2=$(BUILD)/kpart2.mod" "IDE=$(BUILD)/idedrv.mod" "Virtual HD=$(BUILD)/vhddrv.mod" \
	"SDC=$(BUILD)/sdcdrv.mod" "MOOH SD=$(BUILD)/moohsd.mod" "DriveWire=$(BUILD)/dwdrv.mod"
$(BUILD)/kbanks.bin: $(BUILD)/tiger.dsk $(BUILD)/iomgr.mod $(BUILD)/drivers.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/vmcore.mod $(BUILD)/vmmgr.mod $(BUILD)/farcall.mod $(BUILD)/kpart2.mod $(BUILD)/idedrv.mod $(BUILD)/vhddrv.mod $(BUILD)/sdcdrv.mod $(BUILD)/moohsd.mod $(BUILD)/dwdrv.mod include/version.inc tools/mkbanks.py
	$(PYTHON) tools/mkbanks.py $$(sed -n 's/.*fcc *"\(0\.[0-9.]*\)".*/\1/p' include/version.inc | sed -n 2p) $@ $(BANKMODS)
$(BUILD)/tigerhy.vhd: $(BUILD)/tiger.dsk $(BUILD)/applications.dsk $(BUILD)/hytrack.bin $(BUILD)/kbanks.bin tools/mkhdd.py tools/hyfs.py
	$(PYTHON) tools/mkhdd.py --hyfs --banks $(BUILD)/kbanks.bin --pool 640 --system $(BUILD)/tiger.dsk --apps $(BUILD)/applications.dsk --drives 1,0,0,0 --hystart $(BUILD)/hytrack.bin $(BUILD)/hybody.bin -- $@
$(BUILD)/tigerhd.vhd: $(BUILD)/tiger.dsk $(BUILD)/applications.dsk $(BUILD)/anytrack.bin $(BUILD)/bootsdc.bin $(BUILD)/kernalsdc.img tools/mkhdd.py tools/mkdsk.py tools/mkrbf.py tools/rbf.py
	$(PYTHON) tools/mkhdd.py --system $(BUILD)/tiger.dsk --apps $(BUILD)/applications.dsk --drives 1,0,0,0 $(ANYBOOT) $@

PRODFILES := --da Tora=$(BUILD)/tora.da --da Music=$(BUILD)/music.mod \
	--da "Say & Play=$(BUILD)/sayplay.mod" --util "Sprites=$(BUILD)/sprites.mod" \
	--util "Sound Library=$(BUILD)/soundlib.mod" --util "Sound SSC=$(BUILD)/sndssc.mod" --util "Sound O90=$(BUILD)/sndo90.mod" --util "Sound GMC=$(BUILD)/sndgmc.mod" --util "Speech=$(BUILD)/speech.mod" --file EXAMPLES:Music/BACH.SNG=songs/BACH.SNG
$(BUILD)/tigerprod.dsk: $(BUILD)/boot.bin $(BUILD)/tora.da $(BUILD)/music.mod $(BUILD)/sayplay.mod $(BUILD)/sprites.mod $(BUILD)/soundlib.mod $(BUILD)/sndssc.mod $(BUILD)/sndo90.mod $(BUILD)/sndgmc.mod $(BUILD)/speech.mod tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin \
		--name Productivity --runtime --swap -1 $(PRODFILES) $@
# (0.546) a launch disk for a hard drive (2026-11-09: TIGER runs
# from the hard drive, the floppy only starts it): the boot track, the
# Kernal, TIGER Prefs (drive C the hard drive), Drivers and IDE; everything
# else is read from the hard drive's System (tigerhd.vhd)
$(BUILD)/tigerlaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/idedrv.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x33,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "IDE=$(BUILD)/idedrv.mod" $@

# (2026-12-19) one launch disk for every hard drive: HD0: is the first that
# answers at start-up (DRK_AUTO, apps/drivers.asm dr_auto): an emulator's
# virtual hard disk, IDE, the MOOH's SD card, the CoCo SDC, the Becker port,
# else DriveWire on the serial port (a FujiNet, a PC). (2026-12-28: without the
# schedulers, which are read from the hard drive when a program asks)
$(BUILD)/tigerhdlaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/idedrv.mod $(BUILD)/vhddrv.mod $(BUILD)/sdcdrv.mod $(BUILD)/moohsd.mod $(BUILD)/dwdrv.mod $(BUILD)/bkdrv.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x93,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" \
		--util "IDE=$(BUILD)/idedrv.mod" --util "Virtual HD=$(BUILD)/vhddrv.mod" --util "SDC=$(BUILD)/sdcdrv.mod" --util "MOOH SD=$(BUILD)/moohsd.mod" \
		--util "DriveWire=$(BUILD)/dwdrv.mod" --util "Becker=$(BUILD)/bkdrv.mod" $@

# (2026-12-19) the same on a 40 track disk, single sided (180K) or double
# sided 720K (its Kernal reads that layout from the start)
HDUTILS := --runtime --drives 3,0x01,0x93,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "Scheduler=$(BUILD)/sched.mod" --util "Scheduler 3=$(BUILD)/sched3.mod" \
	--util "IDE=$(BUILD)/idedrv.mod" --util "Virtual HD=$(BUILD)/vhddrv.mod" --util "SDC=$(BUILD)/sdcdrv.mod" --util "MOOH SD=$(BUILD)/moohsd.mod" \
	--util "DriveWire=$(BUILD)/dwdrv.mod" --util "Becker=$(BUILD)/bkdrv.mod"
$(BUILD)/tigerhdlaunch180.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/idedrv.mod $(BUILD)/vhddrv.mod $(BUILD)/sdcdrv.mod $(BUILD)/moohsd.mod $(BUILD)/dwdrv.mod $(BUILD)/bkdrv.mod tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 40 --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" $(HDUTILS) $@
$(BUILD)/tigerhdlaunch720.dsk: $(BUILD)/boot.bin $(BUILD)/kernal720.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/idedrv.mod $(BUILD)/vhddrv.mod $(BUILD)/sdcdrv.mod $(BUILD)/moohsd.mod $(BUILD)/dwdrv.mod $(BUILD)/bkdrv.mod tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" $(HDUTILS) $@

# (0.738) an emulator's virtual hard disk (VCC, MAME): drive C the .vhd
# (no System Pieces: this 35-track disk is full, and the hard drive has them)
$(BUILD)/tigervhdlaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/vhddrv.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x73,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "Virtual HD=$(BUILD)/vhddrv.mod" $@

# (2026-12-15) the TTGO VGA32 board (an ESP32 Color Computer on VGA): the
# same disks with TIGER Prefs' pointer the "Right mouse" (its PS/2 mouse
# moves the emulated right stick and leaves it there: apps/startup.asm
# am_code); the board has no joystick port
$(BUILD)/ttgo720.dsk: $(BUILD)/system.dsk
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 2,0x0F,0,0 --notes 64 \
		--mouse $(DSKFILES) $@
$(BUILD)/ttgohd.vhd: $(BUILD)/tigerhd.vhd
	$(PYTHON) tools/mkhdd.py --system $(BUILD)/tiger.dsk --apps $(BUILD)/applications.dsk --drives 1,0,0,0 --mouse $(ANYBOOT) $@
$(BUILD)/ttgovhdlaunch.dsk: $(BUILD)/tigervhdlaunch.dsk
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x73,0 --mouse --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "Virtual HD=$(BUILD)/vhddrv.mod" $@

# (0.616) the CoCo SDC (2026-11-14): a launch disk for the SD
# card's drive 0 (booted and read as a floppy, the SDC's own side), drive C
# the SDC's drive 1 (kind 5: the SDC driver, its command mode)
$(BUILD)/tigersdclaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/sdcdrv.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x53,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "SDC=$(BUILD)/sdcdrv.mod" $@
# (0.666) the MOOH's SD card (2026-11-18): a launch disk with drive
# C the card (kind 6: the MOOH SD driver); the card holds the hard drive image
# a sector a block (tools/mksdimg.py: tigermoohsd.img from tigerhd.vhd)
$(BUILD)/tigermsdlaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/moohsd.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY) --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" \
		--runtime --drives 3,0x01,0x63,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "MOOH SD=$(BUILD)/moohsd.mod" $@
$(BUILD)/tigermoohsd.img: $(BUILD)/tigerhd.vhd tools/mksdimg.py
	$(PYTHON) tools/mksdimg.py $< $@
# The hard drive image is tigerhd.vhd, the one for IDE and DriveWire too
# (2026-11-14: one image for all; the drive kinds are the launch
# disk's, and the real SDC mounts a .VHD as it is). A 2MB copy for XRoar
# only: its CoCo SDC reads an image as a floppy, at most 256 tracks of two
# sides (2.3MB), and by a floppy's name (.dsk)
$(BUILD)/tigersdc2.dsk: $(BUILD)/tiger.dsk $(BUILD)/anytrack.bin $(BUILD)/bootsdc.bin $(BUILD)/kernalsdc.img tools/mkhdd.py tools/mkdsk.py tools/mkrbf.py tools/rbf.py
	$(PYTHON) tools/mkhdd.py --mb 2 --swap 256 --system $(BUILD)/tiger.dsk --drives 1,0,0,0 $(ANYBOOT) $@

# Disk drivers (0.543: out of the Kernal, drivers/*.asm, assembled at its end
# against its symbols) and boot images: the Kernal with the disk's own
# driver after it (tools/mkkimg.py). floppy.drv: the CoCo's controller;
# dw.drv: DriveWire's bit banger (FujiNet, a cable); becker.drv: the Becker
# port (XRoar, FPGA CoCos). The DriveWire disks are 35-track images.
DVSYMS := DRV_AREA dk_live dk_wr dk_side dk_dstep dv_lsn dv_alsn dv_part dk_stx xc_wdk xc_inval rs_fs kb_mscan kb_cur
# (0.707) the watchdog's map of the Kernal's code blocks
$(BUILD)/wdmap.inc: $(BUILD)/kernal720.bin $(BUILD)/kernal.bin tools/mkwdmap.py drivers/draw3.asm
	$(PYTHON) tools/mkwdmap.py $@ $(BUILD)/kernal.lst $(BUILD)/kernal720.lst
$(BUILD)/drivers.mod: $(BUILD)/wdmap.inc
$(BUILD)/p6309.inc: $(BUILD)/kernal720.bin tools/mk6309.py
	$(PYTHON) tools/mk6309.py $(BUILD)/kernal720.lst $@
$(BUILD)/drivers.mod: $(BUILD)/p6309.inc
$(BUILD)/pswsu.inc: $(BUILD)/kernal720.bin tools/mkswsu.py
	$(PYTHON) tools/mkswsu.py $(BUILD)/kernal720.lst $@
$(BUILD)/swapwin.mod: $(BUILD)/pswsu.inc
$(BUILD)/format.mod: $(BUILD)/aksyms.inc
$(BUILD)/programs.mod: $(BUILD)/aksyms.inc include/progcat.inc
$(BUILD)/verify.mod: apps/hycheck.inc $(BUILD)/aksyms.inc
$(BUILD)/parted.mod: $(BUILD)/aksyms.inc
SUSYMS := gs_desc tk_desc ui_desc mm_high mm_dispose th_blk s_dwmod md_load mdl_d wl_release md_free io_desc dv_tab sw_tab SW_ENT SW_DRV SW_SLOTS m_moved mm_newtop mm_start xc_start k_InpApply art_phase as_go as_rt as_name s_desktop_nm rbf_read_lsn k_GetCurDir k_SetCurDir k_FindFile k_SetPattern scrXMax scrYMax k_StartMouseMode k_LdDeskAcc scr_lit k_howstart RBF_FD_SEG
$(BUILD)/susyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(SUSYMS) > $@
# (2026-12-27: Set Up reads th_blk, what Thistle said of the machine)
$(BUILD)/setup.mod: $(BUILD)/susyms.inc
$(BUILD)/startup.mod: include/barstyle.inc include/clip.inc drivers/joyin.inc apps/sudev.asm include/devtab.inc $(BUILD)/susyms.inc $(BUILD)/theme.bin
# (2026-12-30) the theme's second record: on the test disk until the interface draws with it
$(BUILD)/extras.thm: tools/mkextras.py tools/mkguiassets.py tools/mkroundbox.py art/gui_assets.py
	$(PYTHON) tools/mkextras.py $@
$(BUILD)/theme.bin: tools/mktheme.py tools/mkroundbox.py
	$(PYTHON) tools/mktheme.py $@
# (2026-12-13) the Look Book theme, not on any disk yet: put it on one as
# SYSTEM:TIGER Theme to try it (mkdsk --file "SYSTEM:TIGER Theme=...")
$(BUILD)/lookbook.thm: tools/mktheme.py tools/mkroundbox.py
	$(PYTHON) tools/mktheme.py $@ --name "Look Book"
$(BUILD)/dvsyms.inc: $(BUILD)/kernal.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal.lst $(DVSYMS) > $@
$(BUILD)/floppy.drv: drivers/floppy.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/floppy.lst -o $@ $<
# (0.721) the floppy drivers' WriteTrack, a module Format loads ("Floppy
# Format", "Dragon Floppy Format"), against the driver's listing
FWSYMS := dk_on dk_seek dk_turns dk_settle dk_wait dk_status dk_st
$(BUILD)/fwsyms.inc: $(BUILD)/floppy.drv tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/floppy.lst $(FWSYMS) > $@
$(BUILD)/fwdsyms.inc: $(BUILD)/floppydg.drv tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/floppydg.lst dk_on dk_seek dk_turns dx_go | sed 's/^\([a-z_]\)/dg_\1/' > $@
$(BUILD)/fmtflp.mod: drivers/floppywt.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/fwsyms.inc $(BUILD)/fwdsyms.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw -o $(BUILD)/fmtflp.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/fmtflp.raw $@
# (0.669) the Dragon's: DragonDOS's controller and the Dragon's keyboard, in
# the floppy driver's place; the Kernal is the CoCo's, byte for byte
$(BUILD)/floppydg.drv: drivers/floppy.asm drivers/dgkbd.inc include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DDRAGON -I drivers --format=raw --list=$(BUILD)/floppydg.lst -o $@ $<
$(BUILD)/kernaldg.img: $(BUILD)/kernal.bin $(BUILD)/floppydg.drv $(BUILD)/dvsyms.inc tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/floppydg.drv $(BUILD)/dvsyms.inc $@
$(BUILD)/beckerdg.drv: drivers/dw.asm drivers/dgkbd.inc include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DDW=2 -DDRAGON -I drivers --format=raw -o $@ $<
$(BUILD)/kernalbkdg.img: $(BUILD)/kernal.bin $(BUILD)/beckerdg.drv $(BUILD)/dvsyms.inc tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/beckerdg.drv $(BUILD)/dvsyms.inc $@
$(BUILD)/dwdg.drv: drivers/dw.asm drivers/dgkbd.inc include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DDW=1 -DDRAGON -I drivers --format=raw -o $@ $<
$(BUILD)/kernaldwdg.img: $(BUILD)/kernal.bin $(BUILD)/dwdg.drv $(BUILD)/dvsyms.inc tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/dwdg.drv $(BUILD)/dvsyms.inc $@
$(BUILD)/dw.drv: drivers/dw.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DDW=1 -I drivers --format=raw --list=$(BUILD)/dw.lst -o $@ $<
$(BUILD)/becker.drv: drivers/dw.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DDW=2 -I drivers --format=raw -o $@ $<
# (0.544) the same drivers as files in System, loaded at start-up for the
# drives whose kind names them (apps/drivers.asm): position-independent
# OS-9 modules (the floppy driver stays a boot driver only: its timing
# loops use absolute addresses)
$(BUILD)/dwdrv.mod: drivers/dw.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -DDW=1 -DDVMOD -I drivers --format=raw -o $(BUILD)/dwdrv.raw $<
	$(LWASM) $(ASFLAGS) -DDW=1 -DDVMOD -DDVORG=256 -I drivers --format=raw -o $(BUILD)/dwdrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/dwdrv.raw $(BUILD)/dwdrv.r2 DriveWire
	$(PYTHON) tools/mkmod.py $(BUILD)/dwdrv.raw $@
$(BUILD)/bkdrv.mod: drivers/dw.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -DDW=2 -DDVMOD -I drivers --format=raw -o $(BUILD)/bkdrv.raw $<
	$(LWASM) $(ASFLAGS) -DDW=2 -DDVMOD -DDVORG=256 -I drivers --format=raw -o $(BUILD)/bkdrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/bkdrv.raw $(BUILD)/bkdrv.r2 Becker
	$(PYTHON) tools/mkmod.py $(BUILD)/bkdrv.raw $@
# (0.545) the IDE driver: a file in System only (a hard drive is not booted
# from: the floppy or DriveWire boots, the hard drive is drive C or D)
# (0.666) the MOOH's SD card: a file in System only, as IDE
$(BUILD)/moohsd.mod: drivers/moohsd.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/moohsd.lst -o $(BUILD)/moohsd.raw $<
	$(LWASM) $(ASFLAGS) -DDVORG=256 -I drivers --format=raw -o $(BUILD)/moohsd.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/moohsd.raw $(BUILD)/moohsd.r2 "MOOH SD"
	$(PYTHON) tools/mkmod.py $(BUILD)/moohsd.raw $@

# (0.616) the CoCo SDC driver: a file in System only, as IDE
$(BUILD)/sdcdrv.mod: drivers/sdc.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/sdc.lst -o $(BUILD)/sdcdrv.raw $<
	$(LWASM) $(ASFLAGS) -DDVORG=256 -I drivers --format=raw -o $(BUILD)/sdcdrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/sdcdrv.raw $(BUILD)/sdcdrv.r2 SDC
	$(PYTHON) tools/mkmod.py $(BUILD)/sdcdrv.raw $@

# (0.738) the emulators' virtual hard disk (VCC, MAME: $FF80-$FF85)
$(BUILD)/psgvol.inc: tools/mkpsgvol.py tools/mkrbf.py tools/mkdsk.py | $(BUILD)
	$(PYTHON) tools/mkpsgvol.py $@
$(BUILD)/psgdrv.mod: drivers/psgram.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/psgvol.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/psgram.lst -o $(BUILD)/psgdrv.raw $<
	$(LWASM) $(ASFLAGS) -DDVORG=256 -I drivers --format=raw -o $(BUILD)/psgdrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/psgdrv.raw $(BUILD)/psgdrv.r2 PSG
	$(PYTHON) tools/mkmod.py $(BUILD)/psgdrv.raw $@
$(BUILD)/vhddrv.mod: drivers/vhd.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/vhd.lst -o $(BUILD)/vhddrv.raw $<
	$(LWASM) $(ASFLAGS) -DDVORG=256 -I drivers --format=raw -o $(BUILD)/vhddrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/vhddrv.raw $(BUILD)/vhddrv.r2 VHD
	$(PYTHON) tools/mkmod.py $(BUILD)/vhddrv.raw $@
# (2026-12-28) the same two reading and writing all 512 bytes of a sector (r4:
# 512 bytes; the driver files' halves are 256): loaded for partition tables only
$(BUILD)/ide512.mod: drivers/ide.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -DWHOLE -I drivers --format=raw -o $(BUILD)/ide512.raw $<
	$(LWASM) $(ASFLAGS) -DWHOLE -DDVORG=256 -I drivers --format=raw -o $(BUILD)/ide512.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/ide512.raw $(BUILD)/ide512.r2 "IDE 512"
	$(PYTHON) tools/mkmod.py $(BUILD)/ide512.raw $@
$(BUILD)/moohsd512.mod: drivers/moohsd.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -DWHOLE -I drivers --format=raw -o $(BUILD)/moohsd512.raw $<
	$(LWASM) $(ASFLAGS) -DWHOLE -DDVORG=256 -I drivers --format=raw -o $(BUILD)/moohsd512.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/moohsd512.raw $(BUILD)/moohsd512.r2 "MOOH SD 512"
	$(PYTHON) tools/mkmod.py $(BUILD)/moohsd512.raw $@
$(BUILD)/idedrv.mod: drivers/ide.asm include/*.inc $(BUILD)/dvsyms.inc tools/mkmod.py tools/piccheck.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/ide.lst -o $(BUILD)/idedrv.raw $<
	$(LWASM) $(ASFLAGS) -DDVORG=256 -I drivers --format=raw -o $(BUILD)/idedrv.r2 $<
	$(PYTHON) tools/piccheck.py $(BUILD)/idedrv.raw $(BUILD)/idedrv.r2 IDE
	$(PYTHON) tools/mkmod.py $(BUILD)/idedrv.raw $@
$(BUILD)/kernal.img: $(BUILD)/kernal.bin $(BUILD)/floppy.drv tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/floppy.drv $(BUILD)/dvsyms.inc $@
$(BUILD)/kernal720.img: $(BUILD)/kernal720.bin $(BUILD)/floppy.drv tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal720.bin $(BUILD)/floppy.drv $(BUILD)/dvsyms.inc $@
$(BUILD)/kernaldw.img: $(BUILD)/kernal.bin $(BUILD)/dw.drv tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/dw.drv $(BUILD)/dvsyms.inc $@
# (0.694) the CoCo SDC's boot driver (drive A its drive 0: tigerhd.vhd booted)
$(BUILD)/sdcboot.drv: drivers/sdc.asm include/*.inc $(BUILD)/dvsyms.inc $(BUILD)/geosvars.inc
	$(LWASM) $(ASFLAGS) -DSDCBOOT -I drivers --format=raw --list=$(BUILD)/sdcboot.lst -o $@ $<
$(BUILD)/kernalsdc.img: $(BUILD)/kernal.bin $(BUILD)/sdcboot.drv tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/sdcboot.drv $(BUILD)/dvsyms.inc $@
# (2026-12-26) a hard drive that starts by itself: each kind's driver as the
# boot driver, the one loader for all of them, and the file the install disk
# carries (tools/mkboothd.py; apps/install.asm)
HDBOOT_ASM = $(LWASM) $(ASFLAGS) -DHDBOOT -I drivers --format=raw --list=$(@:.drv=.lst) -o $@ $<
$(BUILD)/ideboot.drv: drivers/ide.asm $(HDBDEP)
	$(HDBOOT_ASM)
$(BUILD)/vhdboot.drv: drivers/vhd.asm $(HDBDEP)
	$(HDBOOT_ASM)
$(BUILD)/msdboot.drv: drivers/moohsd.asm $(HDBDEP)
	$(HDBOOT_ASM)
$(BUILD)/dwboot.drv: drivers/dw.asm $(HDBDEP)
	$(HDBOOT_ASM) -DDW=1
$(BUILD)/bkboot.drv: drivers/dw.asm $(HDBDEP)
	$(HDBOOT_ASM) -DDW=2
$(BUILD)/boothd.bin: boot/boot.asm $(HDBDEP) $(BUILD)/font8.inc
	$(LWASM) $(ASFLAGS) -DHDBOOT --format=raw --list=$(BUILD)/boothd.lst -o $@ $<
HDBDRV := 0x10=$(BUILD)/dwboot.drv 0x20=$(BUILD)/bkboot.drv 0x30=$(BUILD)/ideboot.drv 0x50=$(BUILD)/sdcboot.drv 0x60=$(BUILD)/msdboot.drv 0x70=$(BUILD)/vhdboot.drv
$(BUILD)/boottracks.bin: tools/mkboothd.py $(BUILD)/boothd.bin $(BUILD)/kernal720.bin $(BUILD)/dwboot.drv $(BUILD)/bkboot.drv $(BUILD)/ideboot.drv $(BUILD)/sdcboot.drv $(BUILD)/msdboot.drv $(BUILD)/vhdboot.drv
	$(PYTHON) tools/mkboothd.py file $(BUILD)/boothd.bin $(BUILD)/kernal720.bin $@ $(HDBDRV)
$(BUILD)/kernalbk.img: $(BUILD)/kernal.bin $(BUILD)/becker.drv tools/mkkimg.py
	$(PYTHON) tools/mkkimg.py $(BUILD)/kernal.bin $(BUILD)/becker.drv $(BUILD)/dvsyms.inc $@

# (0.560) The hard drive image (tigerhd.vhd, made for IDE) served by
# DriveWire (a FujiNet, 2026-11-10: the same image, no second
# copy): a launch disk with the DriveWire driver, TIGER Prefs' drive C kind
# 4 (DRK_HD: the boot driver, the server's drive 2) and Drivers. The launch
# disk's drives are kept over the hard drive's own (apps/drivers.asm).
# tigerfnlaunch: the bit banger (FujiNet); tigerbklaunch: the Becker port.
$(BUILD)/tigerfnlaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernaldw.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernaldwdg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY3) --dbootdrv "DriveWire Boot Dragon=$(BUILD)/dwdg.drv" --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "DriveWire Boot=$(BUILD)/dw.drv" \
		--runtime --drives 3,0x01,0x43,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "Scheduler=$(BUILD)/sched.mod" --util "Scheduler 3=$(BUILD)/sched3.mod" $@
$(BUILD)/tigerbklaunch.dsk: $(BUILD)/boot.bin $(BUILD)/kernalbk.img $(BUILD)/drivers.mod $(BUILD)/kpart2.mod $(SYSMOD) $(BUILD)/iomgr.mod $(BUILD)/hyfs.mod $(BUILD)/hyfsgate.mod $(BUILD)/hyfswr.mod $(BUILD)/hyfsmem.mod $(BUILD)/hypool.mod $(BUILD)/sched.mod $(BUILD)/sched3.mod tools/mkdsk.py tools/mkrbf.py $(BUILD)/bootl.bin $(BUILD)/bootdgn.bin $(BUILD)/kernalbkdg.img
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py $(THREEWAY3) --dbootdrv "Becker Boot Dragon=$(BUILD)/beckerdg.drv" --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Becker Boot=$(BUILD)/becker.drv" \
		--runtime --drives 3,0x01,0x43,0 --util "Drivers=$(BUILD)/drivers.mod" --util "Kernal Part 2=$(BUILD)/kpart2.mod" $(SYSUTIL) --util "I/O Manager=$(BUILD)/iomgr.mod" --util "HyFS=$(BUILD)/hyfs.mod" --util "HyFS Gate=$(BUILD)/hyfsgate.mod" --util "HyFS Write=$(BUILD)/hyfswr.mod" --util "Scheduler=$(BUILD)/sched.mod" --util "Scheduler 3=$(BUILD)/sched3.mod" $@

$(BUILD)/tigerdw.dsk: $(BUILD)/boot.bin $(BUILD)/kernaldw.img $(MODS) $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "DriveWire Boot=$(BUILD)/dw.drv" \
		$(DSKSLIM) $@

$(BUILD)/tigerbk.dsk: $(BUILD)/boot.bin $(BUILD)/kernalbk.img $(MODS) $(BUILD)/geosjt.inc tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Becker Boot=$(BUILD)/becker.drv" \
		$(DSKSLIM) $@

# TigerWRITE's own runtime disk (2026-11-08): the Kernal, the
# parts a program needs (the Clock panel at a cold start, the Toolkit, the
# disk cache, virtual memory, the file selector, the video driver), the
# fonts, TigerWRITE, and an Autostart naming it; no deskTop. Quitting goes
# back to Disk BASIC.
GWFILES := --util "Start-up=$(BUILD)/startup.mod" --app TigerWRITE=$(BUILD)/tigerwrite.mod --file "SYSTEM:TW Code=$(BUILD)/twcode.bin" $(TWOVF) $(TWOVLF) --panel "Clock=$(BUILD)/clock.mod" --panel "Set Up=$(BUILD)/setup.mod" \
	--util Toolkit=$(BUILD)/toolkit.mod --util "Text Box=$(BUILD)/textin.mod" --util "File Tools=$(BUILD)/filetools.mod" --util "Disk Cache=$(BUILD)/xcache.mod" \
	--util "VM Manager=$(BUILD)/vmmgr.mod" --util "VM Core=$(BUILD)/vmcore.mod" --util "VM Text=$(BUILD)/vmsw.mod" --util "VM Streams=$(BUILD)/vmstream.mod" --util "VM Load=$(BUILD)/vmload.mod" --util "Clip Library=$(BUILD)/clipbd.mod" --util "VM Bank=$(BUILD)/vmbank.mod" --util "Far Calls=$(BUILD)/farcall.mod" --util "Maps=$(BUILD)/maps.mod" --util "File Selector=$(BUILD)/fsel.mod" \
	--util "Video=$(BUILD)/video.mod" --util "Display.VDG=$(BUILD)/vidvdg.mod" --util "Display.GIME=$(BUILD)/vidgime.mod" --util "GIME Video=$(BUILD)/video3.mod" --util "GIME Desk=$(BUILD)/desk3.mod" --util "GIME Save=$(BUILD)/save3.mod" --util "GIME Screen=$(BUILD)/full3.mod" --util "GIME Screen 640=$(BUILD)/full4.mod" --util "GIME Letters=$(BUILD)/let640.mod" --panel "Swap Files=$(BUILD)/swapset.mod" --util "UI Library=$(BUILD)/uismall.mod" --util "UI Drop-down=$(BUILD)/uilib.mod" --util "Display Manager=$(BUILD)/tdraw.mod" --util "Display Calls=$(BUILD)/dispcalls.mod" --util "I/O Library=$(BUILD)/iolib.mod" --util "Print Library=$(BUILD)/printer.mod" --util "Math Library=$(BUILD)/mathlib.mod" --util "Draw Library=$(BUILD)/drawlib.mod" --util "Draw 64K=$(BUILD)/draw64.mod" --util "Window Manager=$(BUILD)/winmgr.mod" --util "Handles=$(BUILD)/fdlib.mod" --util "Terminal=$(BUILD)/terminal.mod" --util "Font Library=$(BUILD)/fontlib.mod" --util "Panels=$(BUILD)/panels.mod"
GWMODS := $(BUILD)/startup.mod $(BUILD)/theme.bin $(BUILD)/tigerwrite.mod $(BUILD)/twcode.bin $(TWOV) $(BUILD)/clock.mod $(BUILD)/setup.mod $(BUILD)/toolkit.mod $(BUILD)/textin.mod $(BUILD)/filetools.mod $(BUILD)/xcache.mod \
	$(BUILD)/vmmgr.mod $(BUILD)/vmcore.mod $(BUILD)/vmsw.mod $(BUILD)/vmstream.mod $(BUILD)/vmload.mod $(BUILD)/clipbd.mod $(BUILD)/vmbank.mod $(BUILD)/farcall.mod $(BUILD)/maps.mod $(BUILD)/fsel.mod $(BUILD)/video.mod $(BUILD)/vidvdg.mod $(BUILD)/vidgime.mod $(BUILD)/video3.mod $(BUILD)/desk3.mod $(BUILD)/save3.mod $(BUILD)/full3.mod $(BUILD)/full4.mod $(BUILD)/let640.mod $(BUILD)/swapset.mod $(BUILD)/uilib.mod $(BUILD)/uismall.mod $(BUILD)/tdraw.mod $(BUILD)/dispcalls.mod $(BUILD)/fontlib.mod
$(BUILD)/tigerwrite720.dsk: $(BUILD)/boot.bin $(BUILD)/kernal720.img $(GWMODS) tools/mkdsk.py tools/mkrbf.py tools/geosfonts.py tools/gwdoc.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name TIGERWRITE --runtime --gwdoc --autostart TigerWRITE $(GWFILES) $@
# (2026-11-11) no swap file on TigerWRITE's disks: one on another
# drive's disk is used. For the tests: a documents disk for drive B, the
# sample and a 32K swap file (TIGER files, no system)
$(BUILD)/tigerdocs.dsk: $(BUILD)/boot.bin tools/mkdsk.py tools/gwdoc.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin \
		--name DOCS --runtime --gwdoc --swap 32 $@
# (2026-12-28) for test_disk and test_fdc only: TIGER still reads a 35-track
# disk. The Kernal (FindFile looks in USER on such a disk), notes, wallpapers as
# sectors that aren't alike; not a disk to start from
$(BUILD)/test35.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.img $(BUILD)/floppy.drv $(BUILD)/geosjt.inc $(MODS) tools/mkdsk.py tools/mkrbf.py
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name TEST35 --swap -1 --notes 1 \
		$(foreach n,1-ripples 2-horizon 3-dusk 4-stripes,--file "SYSTEM:$(n)=$(BUILD)/paper/wallpaper$(n).scr") \
		--util "File Tools=$(BUILD)/filetools.mod" --util "UI Library=$(BUILD)/uismall.mod" --util "VM Manager=$(BUILD)/vmmgr.mod" --util "Panels=$(BUILD)/panels.mod" --util "DeskTop Code=$(BUILD)/desktop.mod" --util "I/O Library=$(BUILD)/iolib.mod" --file "SYSTEM:Parrot=$(BUILD)/paper/parrot-bw.scr" --file "SYSTEM:Parrot 2=$(BUILD)/paper/parrot-color.scr" --file EXAMPLES:Music/BACH.SNG=songs/BACH.SNG $@
$(BUILD)/tiger4.inc: tools/mkbsw.py fonts/tiger4.txt | $(BUILD)
	$(PYTHON) tools/mkbsw.py fonts/tiger4.txt $(BUILD)/tiger4.bin $@ tiger4_rec
fonts/tiger8n.txt: tools/tiger8n.py fonts/tiger8.txt
	$(PYTHON) tools/tiger8n.py
# TIGER 5: the deskTop's names under icons
fonts/tiger5.txt: art/tiger5.py
	$(PYTHON) art/tiger5.py
$(BUILD)/tiger5.inc: tools/mkbsw.py fonts/tiger5.txt | $(BUILD)
	$(PYTHON) tools/mkbsw.py fonts/tiger5.txt $(BUILD)/tiger5.bin $@ tiger5_rec
$(BUILD)/desktop.mod: $(BUILD)/tiger5.inc
fonts/tiger4.txt: tools/tiger4.py
	$(PYTHON) tools/tiger4.py
$(BUILD)/swapset.mod: $(BUILD)/tiger4.inc apps/uitabs.inc
$(BUILD)/tigerwrite.mod: apps/tigerwrite/*.asm apps/tigerwrite/twmenus.inc $(BUILD)/tiger4.inc $(BUILD)/aksyms.inc
	$(LWASM) $(APPFLAGS) -I apps/tigerwrite --format=raw -o $(BUILD)/tigerwrite.raw apps/tigerwrite/tigerwrite.asm
	$(PYTHON) tools/mkmod.py $(BUILD)/tigerwrite.raw $@
apps/tigerwrite/twmenus.inc: tools/twmenus.py fonts/tiger8n.txt
	$(PYTHON) tools/twmenus.py

# TIGER applications: position-independent OS-9 program modules, assembled
# at org 0 against the app API (geosapi.inc), finished by mkmod.py
# (2026-12-28) one program with the File Manager's routines (apps/fm), in
# banks: 15.9K, of which the part here stays in memory (tools/mkprog.py)
$(BUILD)/desktop.mod: apps/desktop.asm apps/desktop/desktop.prof apps/desktop/*.asm apps/desktop/*.inc apps/fm/*.asm $(BUILD)/geosvars.inc $(BUILD)/aksyms.inc apps/desktop/dtmenus.inc apps/desktop/dtband.inc apps/desktop/dticons.inc apps/desktop/dtbutton.inc tools/mkprog.py tools/farsplit.py
	LWASM=$(LWASM) $(PYTHON) tools/mkprog.py --profile apps/desktop/desktop.prof -Iinclude -I$(BUILD) -Iapps -DTARGET=$(TARGET) apps/desktop.asm $@
	@# a size limit, as the Kernal's: what stays in memory (before 2026-12-28 the
	@# whole deskTop, 51 pages, and the File Manager's 17 as it was wanted)
	@$(PYTHON) -c "import sys; d=open('$@','rb').read(); p=((d[2]<<8|d[3])+(d[11]<<8|d[12])+255)//256; print('deskTop: %d of 22 pages' % p); sys.exit(p > 22)"

# the Kernal's own labels for the manager modules outside it
KSYMS := m_bhold fh_desc scrXMax scrYMax g_dirty td_desc da_h da_evdt f_cur_fd xc_wdk dk_live dv_part dv_alsn dk_wr bv_rd bv_dci mm_dispose mm_newtop mm_start xc_start sp_drv dv_tab md_load md_free vm_desc vx_desc md_go rbf_dir mdl_d cf_load k_InpApply mm_alloc mm_rel mm_free_pages dt_evict td_evict ft_desc ft_busy dt_h app_h k_VMInfo k_SetDevice rbf_mount rbf_read_lsn rbf_write_lsn mooh_xfer vr_ent ftg_ix bv_fs vr_map vr_rel vr_len f_vlir_open svp_1 svp_2 sv_pool sv_nbk \
	sw_tab curDrive ld_res ld_h mdl_base hw_desc rb_desc RBF_DD_DSK SW_ENT SW_DRV SW_DSK SW_LSN SW_SLOTS SW_FD RBF_FD_SEG
# and the Toolkit's (it has the GEOS variables too, so not curDrive)
TKSYMS := rbf_up bw_put t_fblk g_dirty db_fi db_cmds t_rel mn_kbd mk_type mc_hit mn_invert mn_i menuOptionTab menuOptNumber rbf_mount sp_get GEO_MAGIC_0 GEO_MAGIC_1 GEO_MAGIC_2 vr_ent vr_map vr_ep vr_tl vr_rel vr_len vr_lsn vr_l0 vr_n vr_ob vr_nb vr_rs rbf_scratch rbf_mapb rbf_mapw rbf_msec rbf_total rbf_write_lsn f_vlir_fd f_lsn_to_geos GEO_HDR_OFF rbf_mount rbf_read_lsn rbf_dir rbf_root_fd rs_fs ff_dir RBF_FD_SEG RBF_DIR_FD RBF_DIR_ENT \
	f_cur_fd f_is_geos rbf_scratch RBF_FD_SIZ ov_on db_on gs_x gs_y \
	RBF_DD_DSK RBF_FD_ATT RBF_FD_DAT RBF_FD_LNK cd_ent f_cur_dir_lsn f_cur_dir_off f_put_ent \
	k_FindFile k_SetNextFree md_clr md_date md_fd md_name mv_from mv_off mv_org mv_sec \
	mv_t mv_to rbf_write_lsn bp_n ff_in f_vlir_open sw_tab f_cur_fd ft_busy bv_fs md_go md_free hw_desc
$(BUILD)/tksyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(TKSYMS) > $@
FHSYMS := bv_fs rbf_mount rbf_dir rbf_root_fd ff_dir f_cur_fd ftg_ix RBF_DD_DSK RBF_FD_ATT RBF_FD_OWN RBF_FD_DAT RBF_FD_SIZ RBF_FD_SEG RBF_DIR_FD RBF_DIR_ENT
$(BUILD)/fhsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(FHSYMS) > $@
$(BUILD)/terminal.mod: apps/ttyld.asm apps/ansi.asm include/ttyld.inc include/ansi.inc include/tty.inc include/displib.inc $(BUILD)/tiger4.inc $(BUILD)/geosapi.inc $(BUILD)/geosvars.inc
$(BUILD)/fdlib.mod: $(BUILD)/fhsyms.inc $(BUILD)/geosapi.inc $(BUILD)/geosvars.inc include/tty.inc include/file.inc include/iolib.inc include/devtab.inc
$(BUILD)/ksyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(KSYMS) > $@
# and the programs' few (0.554: Fonts borrows pool pages; it has the GEOS
# variables, so only these)
AKSYMS := sn_desc wm_desc dw_desc da_sv_base tmReq db_on t_fblk bp_n th_blk td_desc td_evict gs_desc sp_drv td_busy bv_fs k_lastkey g_dirty gs_table g_setbuf g_hsetup m_hide k_artph xc_inval vid_desc md_go dv_part am_set fs_click rs_fs appBase tkg_d f_cur_fd fx_n fx_b0 fx_load fx_put fn_buf fn_pg f_vlir_open tk_unload ftg_ix mm_alloc mm_rel mm_dispose mm_free_pages md_free ui_desc ft_desc mm_pg_test mm_pg_use wl_reserve fn_desc sw_tab SW_ENT SW_DRV SW_SLOTS dt_h app_h da_h da_evdt dt_evict md_load mdl_d tk_desc dv_tab
$(BUILD)/aksyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(AKSYMS) > $@
$(BUILD)/tigerbasic.mod $(BUILD)/zmachine.mod $(BUILD)/fonts.mod $(BUILD)/tdraw.mod $(BUILD)/dispcalls.mod $(BUILD)/diskcopy.mod $(BUILD)/filecopy.mod $(BUILD)/iolib.mod $(BUILD)/printer.mod $(BUILD)/fontlib.mod $(BUILD)/tigerwrite.mod $(BUILD)/tigerpaint.mod $(BUILD)/desktop.mod $(BUILD)/fsel.mod: $(BUILD)/aksyms.inc
$(BUILD)/vmmgr.mod: $(BUILD)/ksyms.inc apps/vmcommon.inc
# (2026-12-27) the same source, small: for a stock 64K and programs in banks
$(BUILD)/vmcore.mod: apps/vmmgr.asm $(BUILD)/ksyms.inc apps/vmcommon.inc include/*.inc tools/mkmod.py $(BUILD)/geosapi.inc
	$(LWASM) $(APPFLAGS) -DVMCORE=1 --format=raw -o $(BUILD)/vmcore.raw apps/vmmgr.asm
	$(PYTHON) tools/mkmod.py $(BUILD)/vmcore.raw $@
# (2026-12-27) the stream registers' module: the Kernal stubs and gate it calls
$(BUILD)/vxsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k_VMMap k_VMUnmap md_go vm_desc > $@
$(BUILD)/vmstream.mod: $(BUILD)/vxsyms.inc apps/vmcommon.inc
# (2026-12-27) VMLoadVLIR and VMBack: the VM stubs they call
$(BUILD)/vnsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k_VMAlloc k_VMFree k_VMMap k_VMUnmap k_VMBlock k_vmrst la_r1 f_geos_to_lsn appBase rbf_scratch da_base fc_desc fc_swi3 s_vmmod > $@
# the clipboard (2026-12-29; docs/clipboard.md): the module, and what includes its stub
$(BUILD)/cmds/clip $(BUILD)/cmds/paste: include/clip.inc
$(BUILD)/notepad.mod $(BUILD)/banks/notepad.mod: apps/clipstub.asm include/clip.inc
$(BUILD)/clipbd.mod: $(BUILD)/ksyms.inc include/clip.inc
$(BUILD)/vmload.mod $(BUILD)/vmbank.mod: $(BUILD)/ksyms.inc $(BUILD)/vnsyms.inc apps/vmcommon.inc
# (2026-12-27) the far calls' module
$(BUILD)/fcsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k_VMMap k_VMBlock k_VMLoadVLIR k_Panic md_go vm_desc wl_own mm_rel da_base da_sp da_sv_base m_bhold > $@
$(BUILD)/farcall.mod: $(BUILD)/fcsyms.inc apps/vmcommon.inc
# (2026-12-26) the sliding text's module: the VM stubs it calls
$(BUILD)/vtsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst k_VMNfIO k_VMAlloc k_VFlush k_VRead k_VWrite > $@
$(BUILD)/vmsw.mod: $(BUILD)/ksyms.inc $(BUILD)/vtsyms.inc
$(BUILD)/drivers.mod: $(BUILD)/ksyms.inc
# (2026-12-27) pages lent to File Tools and HyFS Write (drivers/hyborrow.asm): in the Drivers module
BWSYMS := bw_nxt sn_desc rrl_1 rwl_1 mm_ent mm_pg_test mm_pg_use mm_pg_free md_free ft_desc hw_desc mdl_pg app_h sc_h ft_busy sv_rd sv_rows sv_rest
$(BUILD)/bwsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(BWSYMS) > $@
$(BUILD)/hyborrow.bin: drivers/hyborrow.asm include/*.inc $(BUILD)/bwsyms.inc $(BUILD)/geosapi.inc
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/hyborrow.lst -o $@ $<
$(BUILD)/drivers.mod: $(BUILD)/hyborrow.bin
$(BUILD)/toolkit.mod $(BUILD)/textin.mod: $(BUILD)/tksyms.inc
$(BUILD)/filetools.mod: $(BUILD)/tksyms.inc

# the deskTop's generated tables
apps/desktop/dtmenus.inc: tools/mkmenus.py fonts/tiger8n.txt
	$(PYTHON) tools/mkmenus.py
apps/desktop/dtband.inc: art/menu_band.py
	$(PYTHON) art/menu_band.py $@
apps/desktop/dticons.inc: art/icons.py
	$(PYTHON) art/icons.py
apps/desktop/dtbutton.inc: art/button.py fonts/tiger8.txt
	( printf "; SPDX-FileCopyrightText: 2026 The TIGER contributors\n; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception\n; generated by art/button.py\n"; $(PYTHON) art/button.py "System Info" db_sysinfo; $(PYTHON) art/button.py "Set Clock" db_setclk ) > $@

$(BUILD)/display.mod $(BUILD)/input.mod $(BUILD)/joystick.mod $(BUILD)/mpiset.mod $(BUILD)/panels.mod $(BUILD)/sndset.mod: apps/panel.inc apps/uitabs.inc
# (2026-12-26) System Info: the Kernal's tables of what is loaded
SISYMS := appBase app_h dt_h sw_tab SW_ENT SW_DRV ui_desc io_desc fn_desc ft_desc tk_desc vm_desc sn_desc td_desc
$(BUILD)/sisyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(SISYMS) > $@
$(BUILD)/sysinfo.mod: $(BUILD)/sisyms.inc
# (0.726) the I/O Manager (the block layer's first part out of the Kernal)
IMSYMS := rrl_1 rwl_1 xc_desc xc_on xc_wl geos_to_phys dk_rw dk_wr dv_flags k_EnterTurbo gde_ok RBF_DD_DSK bv_rd bv_wr bv_ver bv_dcin bv_xcin bv_wdk bv_dci bv_wb bv_vwb bv_pb bv_fs
$(BUILD)/imsyms.inc: $(BUILD)/kernal.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal.lst $(IMSYMS) > $@
$(BUILD)/iomgr.mod: drivers/iomgr.asm include/*.inc $(BUILD)/imsyms.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw -o $(BUILD)/iomgr.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/iomgr.raw $@
# (2026-12-23) the 64K HyFS write check's disk (tools/check_hyfs64.sh): the
# system disk starting HyFS Test, drive C an IDE hard drive; no swap file
$(BUILD)/hyfs64.dsk: $(BUILD)/system.dsk $(BUILD)/hytest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "HyFS Test=$(BUILD)/hytest.mod" --autostart "HyFS Test" $@
# (2026-12-26) memory backed by HyFS temporary files, no swap
# (tools/check_hyfsmem.sh): HyFS Memory Test on a 64K machine, drive C an
# IDE HyFS volume
$(BUILD)/hymem.dsk: $(BUILD)/system.dsk $(BUILD)/hymtest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "HyFS Memory Test=$(BUILD)/hymtest.mod" --autostart "HyFS Memory Test" $@

# (2026-12-26) Big Linear Test (3000K: a big handle) on a 64K machine with drive C
$(BUILD)/hyfsbig.dsk: $(BUILD)/system.dsk $(BUILD)/lmbig.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "Big Linear Test=$(BUILD)/lmbig.mod" --autostart "Big Linear Test" $@

# (2026-12-26) Memory Speed: linear memory against plain RAM (tools/check_speed.py)
$(BUILD)/speed.dsk: $(BUILD)/system.dsk $(BUILD)/lmspeed.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "Memory Speed=$(BUILD)/lmspeed.mod" --autostart "Memory Speed" $@

# (2026-12-20) HyFS Test's hard drive (apps/hytest.asm; not a release file)
$(BUILD)/hyfstest.vhd: tools/mkhyfstest.py tools/hyfs.py tools/mkpart.py
	$(PYTHON) tools/mkhyfstest.py $@
# (2026-12-20) HyFS's first reader (docs/hyfs.md, "TIGER's RBF view")
RBSYMS := bv_fs md_go md_free rbf_read_lsn rbf_write_lsn
$(BUILD)/rbsyms.inc: $(BUILD)/kernal.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal.lst $(RBSYMS) > $@
$(BUILD)/hyfs.mod: drivers/hyfsview.asm include/*.inc $(BUILD)/rbsyms.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw -o $(BUILD)/hyfs.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/hyfs.raw $@
	@$(PYTHON) -c "import re,sys; d=open('$@','rb').read(); p=((d[2]<<8|d[3])+(d[11]<<8|d[12])+255)//256; k=int(re.search(r'DR_HYFS\s+equ\s+(\d+)',open('apps/drivers.asm').read()).group(1))//2; print('HyFS: %d of %d pages (DR_HYFS)' % (p,k)); sys.exit(p > k)"
# (2026-12-21) its writing, loaded for File Tools' calls on a HyFS drive
$(BUILD)/hyfswr.mod: drivers/hyfswrite.asm include/*.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw -o $(BUILD)/hyfswr.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/hyfswr.raw $@
# (2026-12-27) what stays in the pool when both are in a block of extended
# RAM of their own (MOOH, Color Computer 3)
$(BUILD)/hyfsgate.mod: drivers/hyfsgate.asm include/*.inc $(BUILD)/rbsyms.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw -o $(BUILD)/hyfsgate.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/hyfsgate.raw $@
	@test $$(wc -c < $@) -le 768 || { echo "HyFS Gate is over 3 pages: a Color Computer 3's deskTop would not fit"; exit 1; }
# (2026-12-29) the same calls on the memory pool behind the volume
$(BUILD)/hypool.mod: drivers/hypool.asm include/*.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/hypool.lst -o $(BUILD)/hypool.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/hypool.raw $@
# (2026-12-26) the same source's temporary files' calls (memory backed by
# HyFS, no swap): loaded by File Tools for its calls 17-20 only
$(BUILD)/hyfsmem.mod: drivers/hyfswrite.asm include/*.inc $(BUILD)/geosvars.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers -DHYMEM --format=raw -o $(BUILD)/hyfsmem.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/hyfsmem.raw $@
# (0.733) the Scheduler (the Color Computer 2's: cooperative tasks)
SCSYMS := sc_vec sc_lpv ml_idle mm_newtop mm_start mm_dispose dk_live fc_desc
$(BUILD)/scsyms.inc: $(BUILD)/kernal.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal.lst $(SCSYMS) > $@
$(BUILD)/sched.mod: drivers/sched.asm apps/vmcommon.inc include/*.inc $(BUILD)/scsyms.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers -I apps --format=raw -o $(BUILD)/sched.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/sched.raw $@
# the Color Computer 3's Scheduler (the same calls; the frame's IRQ ends a
# background task's turn: drivers/ctxsw.inc). Built beside sched.mod; tools/test_sched3.py
$(BUILD)/sched3.mod: drivers/sched3.asm drivers/ctxsw.inc include/*.inc $(BUILD)/scsyms.inc tools/mkmod.py
	$(LWASM) $(ASFLAGS) -I drivers --format=raw --list=$(BUILD)/sched3.lst -o $(BUILD)/sched3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/sched3.raw $@
# (0.725) the Task Manager: the Kernal's tables it reads
TMSYMS := gs_desc da_evdt kd_tab kd_end ftg_ix bv_fs md_free DRV_AREA cpu_s bv_rd rd_raw da_sv_base app_h dt_h da_h xc_on dv_tab sw_tab SW_ENT SW_DRV ui_desc io_desc fn_desc ft_desc tk_desc vm_desc sn_desc
$(BUILD)/tmsyms.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(TMSYMS) > $@
# its lists' heads' letters, from the system font (apps/halo.inc)
$(BUILD)/tmhalo.inc: tools/mkhalofont.py $(SYSFONT) | $(BUILD)
	$(PYTHON) tools/mkhalofont.py $(SYSFONT) $@ Name Level Size State Device Kind Volume Module
$(BUILD)/newhome.mod $(BUILD)/rename.mod: $(BUILD)/tmsyms.inc
$(BUILD)/users.mod $(BUILD)/banks/users.mod: $(BUILD)/tmsyms.inc
$(BUILD)/taskmgr.mod: apps/halo.inc $(BUILD)/tmhalo.inc $(BUILD)/tmsyms.inc
# (TigerWRITE 0.032) its drawing and editing code as "TW Code" too
$(BUILD)/twov_a.bin: $(BUILD)/tigerwrite.mod tools/twov.py
	$(PYTHON) tools/twov.py "$(LWASM) $(APPFLAGS)" apps/tigerwrite/tigerwrite.asm $(BUILD)
$(BUILD)/twov_b.bin $(BUILD)/twov_c.bin $(BUILD)/twov_d.bin $(BUILD)/twov_e.bin $(BUILD)/twov_f.bin $(BUILD)/twov_g.bin $(BUILD)/twov_h.bin $(BUILD)/twov_i.bin $(BUILD)/twov_j.bin $(BUILD)/twov_k.bin $(BUILD)/twov_l.bin $(BUILD)/twov_m.bin $(BUILD)/twov_n.bin $(BUILD)/twov_o.bin: $(BUILD)/twov_a.bin
$(BUILD)/twovl.bin: $(BUILD)/twov_a.bin tools/twovl.py tools/geosfonts.py
	$(PYTHON) tools/twovl.py "$(LWASM)" $(BUILD)
$(BUILD)/twcode.bin: $(BUILD)/tigerwrite.mod tools/twtail.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/tigerwrite.lst -o /dev/null apps/tigerwrite/tigerwrite.asm
	$(PYTHON) tools/twtail.py $(BUILD)/tigerwrite.mod $(BUILD)/tigerwrite.lst $@
$(BUILD)/joystick.mod: apps/portask.inc $(BUILD)/pa_btn.inc
$(BUILD)/pa_btn.inc: art/button.py fonts/tiger8.txt
	$(PYTHON) art/button.py "Settings" pa_set > $@
$(BUILD)/clockinfo.mod $(BUILD)/tigerinfo.mod: apps/desktop/dtbutton.inc apps/desktop/dtclock.inc
$(BUILD)/sayplay.mod: $(BUILD)/sayplay_btn.inc include/soundlib.inc
$(BUILD)/music.mod: $(BUILD)/music_btn.inc include/soundlib.inc
# (0.703, 0.704) files the modules include
$(BUILD)/fhtest.mod: include/tty.inc include/file.inc
$(BUILD)/drawtest.mod: include/draw.inc include/displib.inc
$(BUILD)/droptest.mod: include/uilib.inc $(BUILD)/geosapi.inc $(BUILD)/geosvars.inc
# (2026-12-30) "Computer": the icons it shows, out of the deskTop's
CPICONS := drive d35 hdd screen keyboard music printer clock
$(BUILD)/cpicons.inc: apps/desktop/dtdrive.inc apps/desktop/dtdevice.inc apps/desktop/dtdefault.inc apps/desktop/dticons.inc Makefile
	awk -v w=" $(CPICONS) " '/^[a-z]/ { on = index(w, " " substr($$1, 7) " ") } on' $(filter %.inc,$^) > $@
$(BUILD)/computer.mod: $(BUILD)/cpicons.inc $(BUILD)/tiger5.inc $(BUILD)/geosapi.inc $(BUILD)/aksyms.inc include/uilib.inc include/devtab.inc
$(BUILD)/startband.inc: art/menu_band.py
	$(PYTHON) art/menu_band.py --data 89 $@
$(BUILD)/startmenu.mod: $(BUILD)/startband.inc $(BUILD)/geosapi.inc $(BUILD)/aksyms.inc
$(BUILD)/piece_taskfar.raw: include/taskbar.inc $(BUILD)/geosapi.inc $(BUILD)/aksyms.inc
$(BUILD)/winmgr.mod: apps/tasknear.inc include/taskbar.inc
$(BUILD)/fulltest.mod: include/displib.inc $(BUILD)/geosvars.inc
$(BUILD)/wintest.mod $(BUILD)/fulltest.mod $(BUILD)/winmgr.mod: include/winlib.inc include/taskbar.inc include/draw.inc $(BUILD)/geosapi.inc $(BUILD)/aksyms.inc
$(BUILD)/draw64.mod: apps/drawlib.asm
$(BUILD)/drawlib.mod $(BUILD)/draw64.mod: apps/drawsin.inc include/draw.inc include/displib.inc $(BUILD)/aksyms.inc $(BUILD)/geosapi.inc
$(BUILD)/dispcalls.mod: apps/iodisp.asm drivers/rows.inc
$(BUILD)/iolib.mod: apps/iolreg.asm apps/ioldev.asm apps/iodisp.asm include/devtab.inc include/displib.inc
$(BUILD)/printer.mod: apps/iolprn.asm include/devtab.inc
$(BUILD)/maps.mod: apps/vmupper.asm apps/vmatask.asm $(BUILD)/ksyms.inc
$(BUILD)/soundlib.mod: $(BUILD)/aksyms.inc drivers/sndmux.inc drivers/dactone.inc $(BUILD)/snd_tab.inc
$(BUILD)/sndssc.mod $(BUILD)/sndo90.mod $(BUILD)/sndgmc.mod: drivers/snddrv.inc drivers/sndmux.inc apps/snd_ssc.asm apps/snd_soft.asm apps/snd_gmc.asm $(BUILD)/snd_tab.inc
$(BUILD)/speech.mod: $(BUILD)/speech_tab.inc $(BUILD)/aksyms.inc
$(BUILD)/speech_tab.inc: tools/mkspeech.py speech/rules.txt
	$(PYTHON) tools/mkspeech.py $@
$(BUILD)/snd_tab.inc: tools/mksndtab.py
	$(PYTHON) tools/mksndtab.py $@
$(BUILD)/music_btn.inc: art/button.py fonts/tiger8.txt
	( $(PYTHON) art/button.py "Play" mu_play; $(PYTHON) art/button.py "Slower" mu_slower; $(PYTHON) art/button.py "Faster" mu_faster; $(PYTHON) art/button.py "Open" mu_open ) > $@
$(BUILD)/sayplay_btn.inc: art/button.py fonts/tiger8.txt
	( $(PYTHON) art/button.py "Say" sp_say; $(PYTHON) art/button.py "Tune" sp_tune ) > $@
$(BUILD)/thset.mod: $(BUILD)/aksyms.inc
$(BUILD)/settings.mod $(BUILD)/panels.mod $(BUILD)/sysinfo.mod $(BUILD)/thset.mod: apps/setframe.inc apps/setpics.inc
$(BUILD)/diskutil.mod: apps/duicons.inc
# (0.559) Tora's frames, a sector each, after its module in the same file:
# read from there as the cat needs them (art/tora.py, tools/moddata.py)
$(BUILD)/toraframes.bin: art/tora.py | $(BUILD)
	$(PYTHON) art/tora.py $@
$(BUILD)/tora.da: $(BUILD)/tora.mod $(BUILD)/toraframes.bin tools/moddata.py
	$(PYTHON) tools/moddata.py $(BUILD)/tora.mod $(BUILD)/toraframes.bin $@

apps/seticons.inc apps/duicons.inc: art/icons.py
	$(PYTHON) art/icons.py

# (0.646) the desk's wallpapers (art/wallpapers.py)
$(WALLP): art/wallpapers.py art/photowall.py art/photos/parrot.jpg art/oneko/bitmaps-tora/mati2_tora.xbm
	$(PYTHON) art/wallpapers.py $(BUILD)/paper
	PYTHONPATH=art $(PYTHON) art/photowall.py art/photos/parrot.jpg $(BUILD)/paper parrot 40
# Solitaire's deck: the card art, generated (2026-12-19)
$(BUILD)/solitaire.mod $(BUILD)/banks/solitaire.mod: $(BUILD)/solcards.inc
$(BUILD)/solcards.inc: tools/solcards.py | $(BUILD)
	$(PYTHON) tools/solcards.py $@
# TigerSHELL (2026-12-22): the console shell; the Console (apps/conlib.asm)
# TigerSHELL (apps/shstart.asm) starts one of two, both in Commands: whole,
# or in banks for machines with extended memory
$(BUILD)/cmds/shell.64k: $(BUILD)/shell.mod
	@mkdir -p $(BUILD)/cmds
	cp $< $@
$(BUILD)/cmds/shell.banks: $(BUILD)/banks/shell.mod
	@mkdir -p $(BUILD)/cmds
	cp $< $@
$(BUILD)/banks/shell.mod: apps/shell.asm apps/conlib.asm apps/scrlib.asm include/scroll.inc apps/shio.inc include/shellcmd.inc $(BUILD)/tiger4.inc $(BUILD)/aksyms.inc tools/mkprog.py
	@mkdir -p $(BUILD)/banks
	LWASM=$(LWASM) $(PYTHON) tools/mkprog.py -Iinclude -I$(BUILD) -Iapps -DTARGET=2 -DBANKED=1 apps/shell.asm $@
$(BUILD)/shstart.mod: $(BUILD)/aksyms.inc
$(BUILD)/shell.mod: $(BUILD)/aksyms.inc apps/conlib.asm apps/scrlib.asm include/scroll.inc apps/shio.inc include/shellcmd.inc $(BUILD)/tiger4.inc
# its commands (2026-12-28; docs/tigershell.md): a small file each, in the
# folder Commands beside TigerSHELL (mkdsk --cmds)
# man's pages (2026-12-30): apps/manual.txt, its lines ended as TIGER's are
$(BUILD)/cmds/manual: apps/manual.txt
	@mkdir -p $(BUILD)/cmds
	tr '\n' '\r' < $< > $@
$(BUILD)/cmds/cmp $(BUILD)/cmds/diff: apps/cmds/twofile.inc
$(BUILD)/cmds/find $(BUILD)/cmds/du: apps/cmds/walk.inc
$(BUILD)/cmds/%: apps/cmds/%.asm include/*.inc $(BUILD)/geosapi.inc $(BUILD)/geosvars.inc
	@mkdir -p $(BUILD)/cmds
	$(LWASM) $(APPFLAGS) --format=raw -o $@ $<
	@test $$(wc -c < $@) -le 768 || { echo "$@: over 768 bytes (SH_MAX)"; rm -f $@; exit 1; }
# Chess (2026-12-22): its engine, its pieces and 3D board (generated)
$(BUILD)/chess.mod $(BUILD)/banks/chess.mod: apps/chesseng.asm $(BUILD)/chesspcs.inc
$(BUILD)/chesspcs.inc: tools/chesspcs.py | $(BUILD)
	$(PYTHON) tools/chesspcs.py $@
# the video driver (2026-12-19: on every disk as "Video", in place of apps/video.asm; the GIME's
# graphics modes as full-screen modes; 2026-12-20: those in "GIME Video", loaded by Video on a
# Color Computer 3 only); tools/test_video3.py
$(BUILD)/video.mod: drivers/video.asm $(BUILD)/ksyms.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/video.lst -o $(BUILD)/video.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/video.raw $@
# (2026-12-28) the video drivers' full parts (docs/driver-standard.md)
# (2026-12-30) the sound devices' full parts, one source (Settings > Sound)
$(BUILD)/sfssc.mod: SFDEV := 1
$(BUILD)/sfo90.mod: SFDEV := 2
$(BUILD)/sfgmc.mod: SFDEV := 3
$(BUILD)/sfcomp.mod: SFDEV := 4
$(BUILD)/sfssc.mod $(BUILD)/sfo90.mod $(BUILD)/sfgmc.mod $(BUILD)/sfcomp.mod: drivers/sndfull.asm $(BUILD)/geosjt.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) -DDEV=$(SFDEV) --format=raw -o $(@:.mod=.raw) $<
	$(PYTHON) tools/mkmod.py $(@:.mod=.raw) $@
$(BUILD)/vidvdg.mod $(BUILD)/vidgime.mod: drivers/vidfull.asm $(BUILD)/geosjt.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) $(if $(findstring gime,$@),-DGIME=1) --format=raw -o $(@:.mod=.raw) $<
	$(PYTHON) tools/mkmod.py $(@:.mod=.raw) $@
# (2026-12-22) the Kernal's symbols GIME Video uses (the desk; 2026-12-26:
# GIME Desk)
$(BUILD)/v3k.inc: $(BUILD)/kernal720.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst g_dirty dk_live mm_newtop mm_lock mm_dispose > $@
$(BUILD)/video3.mod: drivers/video3.asm $(BUILD)/v3k.inc include/gimedesk.inc drivers/video3cmp.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/video3.lst -o $(BUILD)/video3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/video3.raw $@
# (2026-12-26) DvSave and DvRestore, split from GIME Video: "GIME Save", which
# reaches GIME Video's routines and variables by their places in it
GVSYMS := g_full d_geom d_off db_bad v_dir v_fmt v_h v_io v_k v_k2 v_n v_on v_row v_unmap v_vbuf v_vh v_vin v_vm v_vout v_win v_xb v_y
$(BUILD)/gvsyms.inc: $(BUILD)/video3.mod tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/video3.lst $(GVSYMS) > $@
$(BUILD)/save3.mod: drivers/save3.asm $(BUILD)/gvsyms.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/save3.lst -o $(BUILD)/save3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/save3.raw $@
# (2026-12-26) the colour desks, split from GIME Video: "GIME Desk"
$(BUILD)/desk3.mod: drivers/desk3.asm drivers/video3cmp.inc $(BUILD)/v3k.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/desk3.lst -o $(BUILD)/desk3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/desk3.raw $@

# (2026-12-28) the GUI on the Color Computer 3's own screen: "GIME Screen", and
# the part of it that draws, at $0400
D3SYMS := dv_tab fx_b0 sf_inb g_plot m_draw m_restore sv_push sv_rest sv_lost sv_peek sv_drop1 sv_size sv_nbk spr_draw spr_restore spr_pos spr_data \
	bm_next bm_skip_a g_dirty mm_newtop mm_lock mm_dispose m_on m_hold m_drawn m_top m_rows ov_on ov_top ov_bot ov_c0 \
	ov_c1 ov_lm ov_rm g_x0 g_y0 g_col g_pat scrXMax scrYMax bm_ptr bm_left bm_reps bm_w bm_h bm_other
$(BUILD)/d3k.inc: $(BUILD)/kernal720.bin tools/ksyms.py Makefile
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal720.lst $(D3SYMS) sf_ix > $@
$(BUILD)/draw3.bin: drivers/draw3.asm drivers/video3cmp.inc include/draw3.inc $(BUILD)/d3k.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/draw3.lst -o $@ $<
# (2026-12-30) the same source for 640 x 225 x 4: "GIME Screen 640"
$(BUILD)/draw4.bin: drivers/draw4.asm drivers/draw3.asm include/draw3.inc $(BUILD)/d3k.inc $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc
	$(LWASM) $(APPFLAGS) -I drivers --format=raw --list=$(BUILD)/draw4.lst -o $@ $<
$(BUILD)/full3.mod: drivers/full3.asm $(BUILD)/draw3.bin include/gimedesk.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/full3.lst -o $(BUILD)/full3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/full3.raw $@
$(BUILD)/tiger640p.bin: fonts/tiger640p.txt tools/mkbsw.py
	$(PYTHON) tools/mkbsw.py $< $@
$(BUILD)/wide640.inc: $(BUILD)/draw4.bin $(BUILD)/tiger640p.bin tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/draw4.lst dsh_n d_x2 w6_p w6_z w6_t d_tr d_mix d_sol d_inv d_tab d_line d_l d_r d_y d_ic d_wd d_stab d_pw d_op2 sg_l sg_r d_src d_mz d_gc d_hf d_m d_ink d_ct sf_ix > $@
	$(PYTHON) -c "f = open('$(BUILD)/tiger640p.bin', 'rb').read(); print('W6_ROW          equ     %d\nW6_DATA         equ     %d' % (f[1] + 256 * f[2], f[6] + 256 * f[7]))" >> $@
$(BUILD)/wide640.bin: drivers/wide640.asm $(BUILD)/wide640.inc
	$(LWASM) $(APPFLAGS) --format=raw -o $@ $<
$(BUILD)/tiger320s.bin: fonts/tiger320s.txt tools/mkbsw.py
	$(PYTHON) tools/mkbsw.py $< $@
$(BUILD)/let640.mod: drivers/let640.asm $(BUILD)/wide640.bin $(BUILD)/tiger640p.bin tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw -o $(BUILD)/let640.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/let640.raw $@
$(BUILD)/full4.mod: drivers/full4.asm $(BUILD)/tiger320s.bin drivers/full3.asm $(BUILD)/draw4.bin include/gimedesk.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) -I drivers --format=raw --list=$(BUILD)/full4.lst -o $(BUILD)/full4.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/full4.raw $@

# GIME Test (the test disk only) finds the driver's Dv calls itself
$(BUILD)/v3syms.inc: $(BUILD)/kernal.bin $(BUILD)/video.mod $(BUILD)/vidvdg.mod $(BUILD)/vidgime.mod tools/ksyms.py
	$(PYTHON) tools/ksyms.py $(BUILD)/kernal.lst vid_desc > $@
	$(PYTHON) tools/ksyms.py $(BUILD)/video.lst v_settings v_exports | tail -n +2 >> $@
$(BUILD)/gimetest.mod: $(BUILD)/v3syms.inc
# (2026-12-29) the Color Computer 3's Boing Ball: its pictures are computed
$(BUILD)/boing3.inc: tools/mkboing3.py
	$(PYTHON) tools/mkboing3.py $@
$(BUILD)/boing3.mod: $(BUILD)/boing3.inc

$(BUILD)/%.mod: apps/%.asm $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw -o $(BUILD)/$*.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/$*.raw $@

# (2026-12-31) the UI Library without its drop-down lists: a stock 64K's
$(BUILD)/uismall.mod: apps/uilib.asm $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) -DNODROP --format=raw -o $(BUILD)/uismall.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/uismall.raw $@

# (2026-12-22) the Math Library, on TigerBASIC's arithmetic
$(BUILD)/mathlib.mod: apps/tbfloat.asm apps/tbmath.asm apps/tbmath_tab.inc
$(BUILD)/math6309.mod: apps/mathlib.asm apps/tbfloat.asm apps/tbf6309.asm apps/tbmath.asm apps/tbmath_tab.inc $(BUILD)/geosjt.inc include/*.inc tools/mkmod.py
	$(LWASM) $(subst --6809,--6309,$(APPFLAGS)) -DH6309=1 --format=raw -o $(BUILD)/math6309.raw apps/mathlib.asm
	$(PYTHON) tools/mkmod.py $(BUILD)/math6309.raw $@

# (0.741) a test that fails, or stops on an error, fails the target (it
# exited 0 whatever happened); test_registry reads the hard drive image,
# test_tbmath needs Python's mpmath
tests: $(SHCMDS) $(BUILD)/test35.dsk $(BUILD)/tiger.dsk $(BUILD)/tigeros.dsk $(BUILD)/applications.dsk $(BUILD)/kernal720.img $(BUILD)/kernal.img $(BUILD)/speech.mod $(BUILD)/test_fdc.bin $(BUILD)/sched.mod $(BUILD)/sched3.mod $(BUILD)/moohsd512.mod $(BUILD)/ide512.mod $(BUILD)/moohsd.mod $(BUILD)/idedrv.mod $(BUILD)/sound3.mod $(BUILD)/video.mod $(BUILD)/vidvdg.mod $(BUILD)/vidgime.mod $(BUILD)/video3.mod $(BUILD)/desk3.mod $(BUILD)/save3.mod $(BUILD)/vhddrv.mod $(BUILD)/psgdrv.mod $(BUILD)/tigerhd.vhd
	@$(PYTHON) tools/drawcheck.py || exit 1   # (2026-12-28: the Kernal draws through the jump table)
	@$(PYTHON) tools/hwcheck.py --strict || exit 1   # (2026-12-22: no new direct hardware use outside hw.asm and drivers/)
	@fail=0; for t in test_disk test_files test_fdc test_util test_math test_module test_memory test_sim6809 test_toolkit test_mooh test_plat test_speech test_synth test_snap test_bigbox test_kbd test_sndclose test_ambient test_registry test_devtab test_sched test_sched3 test_video3 test_vhd test_hddrv test_psg test_part test_mkpart test_tbfloat test_tbmath test_tbvar test_tbtok test_tbexpr test_linmem test_chess test_hyfs test_bankdrv test_hypool test_hycheck test_hyfsview test_tdraw test_sdk test_sleep test_tbrun test_mathlib test_mkfar test_dispcalls test_scroll test_clip test_draw3 test_draw4 test_drawlib test_winmgr test_fdlib test_ttyld test_ansi test_textto test_terminal test_syspiece test_stem test_cmds; do \
		printf "%s: " $$t; $(PYTHON) tools/$$t.py > $(BUILD)/$$t.log 2>&1 || fail=1; tail -1 $(BUILD)/$$t.log; done; \
		if [ $$fail = 1 ]; then echo "tests: FAILED (build/coco2/<test>.log)"; exit 1; fi

# (2026-12-22) the kit for writing programs (sdk/README.md): build/coco2/tiger-sdk.zip
.PHONY: sdk
sdk: $(BUILD)/geosjt.inc $(BUILD)/geosvars.inc
	$(PYTHON) tools/mksdk.py $(BUILD) $(BUILD)/tiger-sdk.zip

$(BUILD)/test_fdc.bin: tools/test_fdc.asm include/*.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/test_fdc.lst -o $@ $<

$(BUILD)/boottest.dsk: $(BUILD)/boottest.bin tools/mkdsk.py
	$(PYTHON) tools/mkdsk.py --boot $< $@

$(BUILD):
	mkdir -p $@

SIM := $(PYTHON) tools/simboot.py $(BUILD)/tiger.dsk

# boottest is not built here: it encodes the Phase 0 hypothesis of RAM
# vectors at $BFF2, which Phase 0 disproved (see include/hw.inc), so it no
# longer assembles. Build it explicitly if you want it for the record.
test: $(BUILD)/tiger.dsk $(BUILD)/test_fdc.bin $(BUILD)/test35.dsk
	$(PYTHON) tools/test_sim6809.py
	$(PYTHON) tools/test_util.py
	$(PYTHON) tools/test_memory.py
	$(PYTHON) tools/test_module.py
	$(PYTHON) tools/test_math.py
	$(PYTHON) tools/test_toolkit.py
	$(PYTHON) tools/test_mooh.py
	$(PYTHON) tools/test_fdc.py
	$(PYTHON) tools/test_disk.py
	$(PYTHON) tools/test_vcc.py
	$(PYTHON) tools/test_files.py
# Input is scheduled after 8.5 s. The Kernal starts at about 3.9 s (sim6809
# is cycle-exact) and the deskTop then loads from disk, so keys before
# 8.5 s are dropped; after a reset it takes about 5 s to be ready again.
	@echo "== Phase 2: boot and type"
	$(SIM) --seconds 14 --keys '8.5:Hello, CoCo! 123{ENTER}abc{LEFT}{LEFT}XY{RIGHT}z' \
	       --text-dump --png $(BUILD)/typing.png
	@echo "== Phase 2: reset button, SAM reset by the reset line"
	$(SIM) --seconds 16 --keys '8.5:before' --reset-at 10.0 --reset-at 11.0 --keys '15.0:after' \
	       --text-dump --png $(BUILD)/reset.png
	@echo '== Phase 2: reset button, SAM keeps all-RAM mode (lands on the $$A027 pad)'
# 9.0 s lands mid sector transfer, so the run ends with HALT legitimately
# asserted and prints a controller-halt warning that is not a fault; 9.5 s
# stops after the transfer settles.
	$(SIM) --seconds 9.5 --reset-at 4.5 --no-sam-reset

clean:
	rm -rf build

.PHONY: hwcheck
hwcheck:
	@$(PYTHON) tools/hwcheck.py --list

.PHONY: all test clean
$(BUILD)/display.mod $(BUILD)/sndset.mod $(BUILD)/panels.mod $(BUILD)/settings.mod $(BUILD)/rsdos.mod: $(BUILD)/aksyms.inc
$(BUILD)/panels.mod: apps/thmark.inc apps/paneldrv.inc include/thistle.inc include/driver.inc

# (2026-12-20) GIME Sound: the Color Computer 3's sound in the background (the
# Sound Library's Color Computer 3 driver loads it); tools/test_sound3.py
$(BUILD)/sound3.mod: drivers/sound3.asm include/*.inc tools/mkmod.py
	$(LWASM) $(APPFLAGS) --format=raw --list=$(BUILD)/sound3.lst -o $(BUILD)/sound3.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/sound3.raw $@

# (2026-12-26) SW Test: the sliding text module (apps/vmsw.asm; tools/check_sw.py)
$(BUILD)/swtest.dsk: $(BUILD)/system.dsk $(BUILD)/swtest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "SW Test=$(BUILD)/swtest.mod" --autostart "SW Test" $@
# (2026-12-27) Stream Test: the stream registers (apps/vmstream.asm; tools/check_stream.py)
$(BUILD)/sttest.dsk: $(BUILD)/system.dsk $(BUILD)/sttest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) --app "Stream Test=$(BUILD)/sttest.mod" --autostart "Stream Test" $@
# (2026-12-27) Free Test: swap slots given back (apps/lftest.asm; tools/check_vmfree.py)
$(BUILD)/lftest.mod: apps/linmem.asm
$(BUILD)/lftest.dsk: $(BUILD)/system.dsk $(BUILD)/lftest.mod
	cp $(BUILD)/system.dsk $@
	$(PYTHON) sdk/tools/tigerdisk.py put $@ $(BUILD)/lftest.mod "Free Test"
	$(PYTHON) sdk/tools/tigerdisk.py start $@ "Free Test"
# (2026-12-27) Far Test: far calls that nest and are called back (apps/fctest.asm; tools/check_far.py)
$(BUILD)/fctest.dsk: $(BUILD)/system.dsk $(BUILD)/fctest.mod
	cp $(BUILD)/system.dsk $@
	$(PYTHON) sdk/tools/tigerdisk.py put $@ $(BUILD)/fctest.mod "Far Test"
	$(PYTHON) sdk/tools/tigerdisk.py start $@ "Far Test"
# (2026-12-27) Leave Test: a program left with its tasks running (apps/tktest.asm; tools/check_tasks.py)
$(BUILD)/tktest2.raw: apps/tktest.asm include/*.inc $(BUILD)/geosapi.inc
	$(LWASM) $(ASFLAGS) -DFROMTASK --format=raw -o $@ $<
$(BUILD)/tktest2.mod: $(BUILD)/tktest2.raw
	$(PYTHON) tools/mkmod.py $< $@
$(BUILD)/tktest.dsk $(BUILD)/tktest2.dsk: $(BUILD)/%.dsk: $(BUILD)/system.dsk $(BUILD)/%.mod
	cp $(BUILD)/system.dsk $@
	$(PYTHON) sdk/tools/tigerdisk.py put $@ $(BUILD)/$*.mod "Leave Test"
	$(PYTHON) sdk/tools/tigerdisk.py start $@ "Leave Test"
# (2026-12-26) the install disk: TIGER's disk with Install TIGER on it,
# started by itself (apps/install.inc), and the hard drives' boot tracks.
# Drive C is the hard drive that answers. tools/check_install.py tries it in XRoar.
$(BUILD)/install.mod: apps/filecopy.asm apps/install.inc apps/instui.inc include/*.inc $(BUILD)/aksyms.inc $(BUILD)/geosapi.inc
	$(LWASM) $(ASFLAGS) -DINSTALL -I apps --format=raw --list=$(BUILD)/install.lst -o $(BUILD)/install.raw $<
	$(PYTHON) tools/mkmod.py $(BUILD)/install.raw $@
# (2026-12-30) two 720K disks: the first starts the machine and has all that TIGER
# needs, the second (install2.dsk) the games, demos and wallpapers. Install TIGER
# asks for it by its name, in any floppy drive; it can be left out.
$(BUILD)/install.dsk: $(BUILD)/tigeros.dsk $(BUILD)/install.mod $(BUILD)/boottracks.bin
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "INSTALL DISK 1" --drives 3,0x0F,0x93,0 \
		--swap 32 --notes 32 $(DSKCORE) --app "Partitions=$(BUILD)/parted.mod" --app "Install TIGER=$(BUILD)/install.mod" \
		--file "SYSTEM:Boot Tracks=$(BUILD)/boottracks.bin" --autostart "Install TIGER" $@
# (2026-12-27) Thistle, with TIGER on the hard drive its first choice, built
# from the copy of its source, one tar.gz (thistle/README.md), which goes in
# the releases beside the disk
THSRC := thistle/thistle-0.7-source.tar.gz
$(BUILD)/thistle.dsk: $(THSRC) tools/mkthistle.py
	mkdir -p $(BUILD)/thistle
	tar -xzf $(THSRC) -C $(BUILD)/thistle --strip-components=1
	cd $(BUILD)/thistle && $(PYTHON) tools/build.py $(LWASM)
	$(PYTHON) tools/mkthistle.py $(BUILD)/thistle/build/thistle.dsk $@
# (2026-12-27) ordinary handles on a HyFS drive (tools/check_hyfssmall.py): a
# disk that starts the machine, no swap file, drive C a hard drive
$(BUILD)/hysmall.dsk: $(BUILD)/system.dsk $(BUILD)/lftest.mod $(BUILD)/sttest.mod $(BUILD)/lmtest.mod
	LWASM=$(LWASM) TIGER_INC=$(BUILD) $(PYTHON) tools/mkdsk.py --tracks 80 --sides 2 --boot $(BUILD)/boot.bin \
		--kernal $(BUILD)/kernal720.bin --bootdrv "Floppy=$(BUILD)/floppy.drv" --name "TIGER OS" --drives 3,0x0F,0x33,0 \
		--notes 16 $(DSKFILES) $@
