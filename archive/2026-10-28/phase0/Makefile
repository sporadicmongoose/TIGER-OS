# Phase 0 boot test (2026-10-28). Needs lwasm, Python 3 (and Pillow for "make picture").
LWASM ?= lwasm
PYTHON ?= python3
ASFLAGS := --6809 --pragma=undefextern -I include -I build -DTARGET=2

build/boottest.dsk: build/boottest.bin
	$(PYTHON) tools/mkdsk.py --boot $< $@
build/boottest.bin: boot/boottest.asm include/*.inc build/font8.inc
	$(LWASM) $(ASFLAGS) --format=raw -o $@ $<
build/font8.inc: tools/mkfont.py
	mkdir -p build
	$(PYTHON) $< $@
picture: build/boottest.dsk
	$(PYTHON) tools/simboot.py $< --vectors rom --png build/boottest.png
clean:
	rm -rf build
.PHONY: picture clean
