# CoCo GEOS

A GEOS-compatible graphical system for the Tandy Color Computer 2 and 3,
written natively in 6809 assembly. (Release name: TIGER; development
code name GS-09. During development the source uses the CoCo GEOS name.)

The design lives in the "CoCo GEOS Design Document". This tree follows
its roadmap; Phase 0 (setup) passed, and we are at **Phase 1: boot loader
and first Kernal**.

## Layout

| Path | Contents |
| --- | --- |
| `include/config.inc` | Build target (`TARGET=2` CoCo 2, `TARGET=3` CoCo 3), version |
| `include/hw.inc` | CoCo 2 hardware equates (PIAs, SAM, floppy, vectors) |
| `include/memmap.inc` | CoCo 2 memory map, from the design document's memory budget |
| `boot/boot.asm` | Boot loader on track 34: "GEOS BOOT", loads the Kernal |
| `boot/boottest.asm` | Phase 0 test boot track (kept as a hardware check) |
| `kernal/kernal.asm` | Kernal: jump table at $9800, start-up, IRQ, test screen |
| `kernal/hw.asm` | Hardware set-up, vectors, reset hook |
| `kernal/kbd.asm` | Keyboard driver (matrix scan, ring buffer) |
| `kernal/text.asm` | 8x8 text and the test console (stopgap until Phase 2) |
| `kernal/kvars.inc` | Kernal direct-page variables |
| `tools/mkfont.py` | Generates the boot/diagnostic font (an original 5x7 design) |
| `tools/mkdsk.py` | Builds a 35-track .DSK: boot track 34, Kernal from track 28 |
| `tools/sim6809.py` | A small 6809 emulator used for headless tests |
| `tools/simboot.py` | Runs a boot disk in that emulator and renders the screen |
| `tools/test_sim6809.py` | Self-test for the emulator |

## Building

You need LWTOOLS (`lwasm`) and Python 3 (plus Pillow for screen renders).

```sh
make                 # CoCo 2 build -> build/coco2/tiger.dsk (+ boottest.dsk)
make TARGET=3        # CoCo 3 build -> build/coco3/...
make test            # boot, type and reset in the simulator, save PNGs
python3 tools/test_sim6809.py
```

If you build LWTOOLS from source with a recent GCC and the link fails with
"multiple definition" errors, build with `make CC="gcc -fcommon"`.

## Phase 1 test: what to do

1. Attach `build/coco2/tiger.dsk` as drive 0 (64K CoCo 2, Disk Extended
   Color BASIC 1.1), type `DOS` and press ENTER.
2. **GEOS BOOT** appears centred on the green text screen, with a dot for
   each track read centred under it (one dot for now; the Kernal is small).
3. The screen switches to the white Kernal screen: title bar, `COLD START`,
   a `FRAMES` count climbing at 60 per second, and a blinking cursor.
4. Type. Letters, digits and punctuation echo (letters show as capitals
   until the real fonts arrive). LEFT erases, ENTER starts a new line,
   arrows move the cursor, CLEAR wipes the typing area. `LAST KEY` shows
   each key's code; the area scrolls when it fills.
5. Press the reset button. The screen should come back saying
   `WARM START AFTER RESET` with `RESETS` counting up, rather than
   returning to BASIC. If it says `WARM START AFTER RESET (PAD)`, the SAM
   kept its all-RAM mode through the reset (worth reporting either way;
   it answers an open question).

Things to report: anything other than the above, especially an error
message under GEOS BOOT (`DISK READ ERROR`, `KERNAL CHECKSUM BAD`), keys
that print the wrong character, or reset dropping you into BASIC.

Known: while a joystick fire button is held, the keys on its keyboard row
(@ A-G for the right joystick) cannot be read. That is how the CoCo's
hardware shares the lines.

## Phase 0 test: what to do

1. Attach `build/coco2/boottest.dsk` as drive 0 in MAME or XRoar, on a
   64K CoCo 2 with **Disk Extended Color BASIC 1.1**.
   For example (option names may differ by version):
   - XRoar: `xroar -m coco2bus -ram 64 -load-fd0 boottest.dsk`
   - MAME: `mame coco2b -flop1 boottest.dsk`
2. At the `OK` prompt type `DOS` and press ENTER.
3. The screen should show "COCO GEOS / PHASE 0 - BOOT TEST" with four
   OK lines and a frame counter climbing at about 60 per second.

Report what you see. Each line answers an item on the design document's
facts-to-verify checklist:

| Screen line | What it proves |
| --- | --- |
| BOOT TRACK, 18 SECTORS OK | DOS loaded the whole of track 34 (checksum) |
| LOADED AT $2600 OK | DOS loads the boot track at $2600 and starts it at $2602 after "OS" |
| ALL-RAM MODE, 64K OK | the SAM's all-RAM mode works across $8000-$FEFF |
| VECTORS AT $BFF2 (IRQ) OK | in all-RAM mode the CPU takes its vectors from $BFF2-$BFFF |
| FRAMES COUNTED (climbing) | the 60 Hz VSYNC interrupt is running |
| Artifact bar solid orange or blue | NTSC artifact colours appear (PAL machines show stripes) |

If DOS returns an error or the machine crashes instead, note exactly what
appears; that tells us the load address or signature assumption is wrong.
