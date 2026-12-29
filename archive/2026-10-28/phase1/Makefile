# Phase 1, the first Kernal (2026-10-28). Needs lwasm, Python 3 (and Pillow for "make picture").
LWASM ?= lwasm
PYTHON ?= python3
ASFLAGS := --6809 --pragma=undefextern -I include -I kernal -I build -DTARGET=2

build/kernal.dsk: build/boot.bin build/kernal.bin
	$(PYTHON) tools/mkdsk.py --boot build/boot.bin --kernal build/kernal.bin $@
build/boot.bin: boot/boot.asm include/*.inc build/font8.inc
	$(LWASM) $(ASFLAGS) --format=raw -o $@ $<
build/kernal.bin: kernal/*.asm kernal/*.inc include/*.inc build/font8.inc
	$(LWASM) $(ASFLAGS) --format=raw -o $@ kernal/kernal.asm
build/font8.inc: tools/mkfont.py
	mkdir -p build
	$(PYTHON) $< $@
picture: build/kernal.dsk
	$(PYTHON) tools/simboot.py $< --seconds 6 --keys '1.0:Hello' --png build/kernal.png
clean:
	rm -rf build
.PHONY: picture clean
