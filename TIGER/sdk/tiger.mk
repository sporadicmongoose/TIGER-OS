# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
# tiger.mk - build rules for a TIGER program. A program's Makefile sets
# these, then includes this file:
#   PROG   the source's name without .asm (one word)
#   NAME   the name shown on the deskTop (16 characters at most)
# and, if wanted:
#   KIND   app (default), accessory or driver
#   MODEL  (a driver) your hardware in Python, for make test
#   ICON   a text drawing, 24 x 21 (see icons/program.txt)
#   AUTHOR, INFO, VERSION   for the file's Info box
#   DISK   a TIGER disk image to put the program on (make disk, make run)
#   RUN    the command that starts an emulator with OUTDISK
#
#   make        PROG.mod
#   make disk   a copy of DISK with the program on it: PROG.dsk
#   make test   (a driver) its test on the PC: tools/drvtest.py
#   make run    the same, then the emulator; an app starts by itself in
#               place of the deskTop (AUTO= for the deskTop as usual)
SDK     := $(patsubst %/,%,$(dir $(lastword $(MAKEFILE_LIST))))
LWASM   ?= lwasm
PYTHON  ?= python3
XROAR   ?= xroar
KIND    ?= app
VERSION ?= 1.0
ICON    ?= $(SDK)/icons/program.txt
AUTO    ?= $(if $(filter app,$(KIND)),1)
OUTDISK := $(PROG)$(suffix $(DISK))
RUN     ?= $(XROAR) -machine coco2bus -cart rsdos -load-fd0 $(OUTDISK) -type 'DOS\r'
FLAGS   := --6809 --pragma=forwardrefmax -I $(SDK)/include -I .
TDISK   := $(PYTHON) $(SDK)/tools/tigerdisk.py

all: $(PROG).mod

$(PROG).mod: $(PROG).asm $(DEPS) $(SDK)/include/*.inc $(wildcard $(SDK)/include/*.asm)
	$(LWASM) $(FLAGS) --format=raw --list=$(PROG).lst -o $(PROG).raw $<
	$(PYTHON) $(SDK)/tools/mkmod.py $(PROG).raw $@

test: $(PROG).mod
	@test -n "$(MODEL)" || { echo "make test is for a driver with a MODEL"; exit 1; }
	$(PYTHON) $(SDK)/tools/drvtest.py $(PROG).mod "$(MODEL)"

disk: $(PROG).mod
	@test -n "$(DISK)" || { echo "Set DISK to a TIGER disk image: make disk DISK=OS360.DSK"; exit 1; }
	cp "$(DISK)" "$(OUTDISK)"
	$(TDISK) put "$(OUTDISK)" $(PROG).mod "$(NAME)" --kind $(KIND) $(if $(filter driver,$(KIND)),,--icon "$(ICON)") \
		--version "$(VERSION)" --author "$(AUTHOR)" --info "$(INFO)"

run: disk
	$(if $(AUTO),$(TDISK) start "$(OUTDISK)" "$(NAME)")
	$(RUN)

clean:
	rm -f $(PROG).mod $(PROG).raw $(PROG).lst
	@test -z "$(DISK)" || rm -f "$(OUTDISK)"

.PHONY: all test disk run clean
