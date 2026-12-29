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

$(BUILD)/test_fdc.bin: tools/test_fdc.asm include/*.inc | $(BUILD)
	$(LWASM) $(ASFLAGS) --format=raw --list=$(BUILD)/test_fdc.lst -o $@ $<

$(BUILD)/boottest.dsk: $(BUILD)/boottest.bin tools/mkdsk.py
	$(PYTHON) tools/mkdsk.py --boot $< $@

$(BUILD):
	mkdir -p $@

SIM := $(PYTHON) tools/simboot.py $(BUILD)/geos.dsk

# boottest is not built here: it encodes the Phase 0 hypothesis of RAM
# vectors at $BFF2, which Phase 0 disproved (see include/hw.inc), so it no
# longer assembles. Build it explicitly if you want it for the record.
test: $(BUILD)/geos.dsk $(BUILD)/test_fdc.bin
	$(PYTHON) tools/test_sim6809.py
	$(PYTHON) tools/test_util.py
	$(PYTHON) tools/test_memory.py
	$(PYTHON) tools/test_module.py
	$(PYTHON) tools/test_math.py
	$(PYTHON) tools/test_fdc.py
	$(PYTHON) tools/test_disk.py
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

.PHONY: all test clean
