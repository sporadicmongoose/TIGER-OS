# CoCo GEOS - build
#   make            CoCo 2 build (default)
#   make TARGET=3   CoCo 3 build

TARGET  ?= 2
LWASM   ?= lwasm
PYTHON  ?= python3
BUILD   := build/coco$(TARGET)
ASFLAGS := --6809 --pragma=undefextern -I include -I $(BUILD) -DTARGET=$(TARGET)

all: $(BUILD)/geos.dsk

# Phase 0 boot test (obsolete): make build/coco2/boottest.dsk

$(BUILD)/font8.inc: tools/mkfont.py | $(BUILD)
	$(PYTHON) $< $@

$(BUILD)/boottest.bin: boot/boottest.asm include/*.inc $(BUILD)/font8.inc
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/boottest.lst -o $@ $<

$(BUILD)/boot.bin: boot/boot.asm include/*.inc $(BUILD)/font8.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/boot.lst -o $@ $<

$(BUILD)/tiger8.inc: tools/mktfont.py fonts/tiger8.txt | $(BUILD)
	$(PYTHON) tools/mktfont.py fonts/tiger8.txt $(BUILD)/tiger8.bin $@ tiger8_rec

$(BUILD)/geosjt.inc: tools/mkjt.py tools/geos_jumptable.txt kernal/*.asm | $(BUILD)
	$(PYTHON) tools/mkjt.py tools/geos_jumptable.txt kernal/*.asm $@

$(BUILD)/kernal.bin: kernal/*.asm kernal/*.inc include/*.inc $(BUILD)/font8.inc $(BUILD)/geosjt.inc $(BUILD)/tiger8.inc
	$(LWASM) $(ASFLAGS) -I kernal --format=raw --list=$(BUILD)/kernal.lst -o $@ kernal/kernal.asm
	@$(PYTHON) tools/kcheck.py $(BUILD)/kernal.lst || (rm -f $@; exit 1)

$(BUILD)/geos.dsk: $(BUILD)/boot.bin $(BUILD)/kernal.bin tools/mkdsk.py
	$(PYTHON) tools/mkdsk.py --boot $(BUILD)/boot.bin --kernal $(BUILD)/kernal.bin $@

$(BUILD)/boottest.dsk: $(BUILD)/boottest.bin tools/mkdsk.py
	$(PYTHON) tools/mkdsk.py --boot $< $@

$(BUILD):
	mkdir -p $@

SIM := $(PYTHON) tools/simboot.py $(BUILD)/geos.dsk

test: $(BUILD)/geos.dsk $(BUILD)/boottest.dsk
	$(PYTHON) tools/test_sim6809.py
	$(PYTHON) tools/simboot.py $(BUILD)/boottest.dsk --vectors rom --png $(BUILD)/boottest.png
	@echo "== Phase 1: boot and type"
	$(SIM) --seconds 6 --keys '1.0:Hello, CoCo! 123{ENTER}abc{LEFT}{LEFT}XY{RIGHT}z' \
	       --text-dump --png $(BUILD)/typing.png
	@echo "== Phase 1: reset button, SAM reset by the reset line"
	$(SIM) --seconds 5 --keys '1.0:before' --reset-at 2.5 --reset-at 3.5 --keys '4.0:after' \
	       --text-dump --png $(BUILD)/reset.png
	@echo "== Phase 1: reset button, SAM keeps all-RAM mode"
	$(SIM) --seconds 4 --reset-at 2.5 --no-sam-reset

clean:
	rm -rf build

.PHONY: all test clean
