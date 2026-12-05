# TIGER: picking up in a new session

Read this, then `phase2-start-here.md` (the working brief: state, conventions, progress, next steps).
`coco-geos-progress.md` is long reference notes — search it, don't load it whole.

**The design document is the specification.** `CoCo-GEOS-Design-Document.md` wins over the code and over
Commodore GEOS. TIGER is an API-compatible GEOS reimplementation on the 6809, not a port: binary
compatibility is for *data* only, never applications. No 6502 GEOS binary will ever run here.

## Where everything is
Everything is local, in `/home/stormdog/bin/claude/TIGER`. The cloud workspace the earlier sessions used is
gone and nothing needs extracting; the two `tiger-*-2026-10-29.tar.gz` archives are the historical drop and
are already unpacked into `cocogeos/` and `refs/`.

| Path | What |
| --- | --- |
| `cocogeos/` | the source tree: Makefile, boot/, kernal/, include/, fonts/, tools/, build/coco2/ |
| `CoCo-GEOS-Design-Document.md` | the specification |
| `phase2-start-here.md` | the working brief — read after this file |
| `coco-geos-progress.md` | long reference notes |
| `refs/` | geodocs (call specs), geos2/gp (jumptable, memory map), **nitros9** (os9.d: the real OS-9 module header), **mist64_geos**, fonts, geosdisks, gime, newjoy |
| `manuals and documentation/` | CoCo service manuals, GEOS manuals, the Programmer's Reference Guide (text layer), "The FACTS", the 6809 data sheet |
| `mockups/`, `*.png` | design canvas exports and XRoar screenshots |
| `lwtools-4.13/bin/` | **the assembler you must build with — see below** |

## Building: use lwasm 4.13, not the one on PATH
The system `lwasm` is 4.24 and produces a Kernal three bytes larger, which shifts every jump-table address.
Builds must point at the 4.13 binary:

```sh
cd cocogeos
make      LWASM=/home/stormdog/bin/claude/TIGER/lwtools-4.13/bin/lwasm
make test LWASM=/home/stormdog/bin/claude/TIGER/lwtools-4.13/bin/lwasm
```

With 4.13 the build is reproducible: the same sources give the same `tiger.dsk` every time. (The disk no longer
matches the one delivered on 2026-10-29 — the Kernal has grown a great deal since.) Source for the assembler is
`Lwtools 4.13.src.tar`; rebuild with `make CC="gcc -fcommon"`. Also needed: Python 3 with Pillow (numpy for
some checks). A full `make test` takes under a minute (2026-10-31: the assembler now runs with `--pragma=forwardrefmax`, which took a clean Kernal build from 4+ minutes to 0.3 s for 21 bytes; lwasm was spending the time re-simplifying a chain of unresolved forward-reference sizes in pass 1).

On the user's machine: XRoar (`cocogeos/tools/launch/run-tiger.sh`), MAME, VICE x64.

## Testing
Eight suites, all green, run in dependency order by `make test`:

```
test_sim6809  test_util  test_memory  test_module  test_math  test_fdc  test_disk  test_files
```

They have earned their keep: six bugs in code written on 30–31 October, every one of which assembled
cleanly. `simboot.py` renders the screen to PNG (`--png`), which is the quickest way to see what the deskTop
is actually doing. Schedule simulated input after **8.5 s** — the Kernal starts at ~3.9 s and the deskTop
then loads from disk; keys before that are silently dropped, and a test that types too early still passes
while asserting nothing. Allow ~5 s more after a reset.

## State on 2026-10-31
- Kernal `$9800-$BB95`: **1,098 bytes free** in the low part, **492 in the high part**. The high part is the
  binding constraint on anything new.
- 157/157 jump-table entries. Five of those (the REU calls) are a deliberate shared no-op stub — they have no
  CoCo meaning.
- Layers 1, 2, 4 and 5 of the design's Kernal are largely built. Layer 3 was the hole; the page allocator,
  handles and the module loader now exist. Still missing there: disk cache, background task scheduler,
  emulation partitions, RS-DOS import/export. Also missing: clock and beep drivers, the Multi-Pak slot
  routine, loadable driver modules, and a Preferences app — so boot steps 4, 5 and 6 do not happen.
- `kernal/gtest.asm` and `kernal/text.asm` are in the tree but **not in the build** — dead, safe to delete.
- Nothing has ever executed as an application. That is the next milestone.

## Where we stopped, and what comes next
The user's definition of feature-complete: **the OS can load and run an app of its own, a calculator being
the test.** GUI work waits until that happens. Steps, in order, with the reasoning in brief step 27:

1. The Kernal adding the module base to pointers in menu, icon and dialog tables — coding rule 8's other
   half, and Kernal work rather than app work. Touches `DoMenu`, `DoIcons`, `DoDlgBox`, all in the high part
   where there are 492 bytes left, so measure before starting; the deskTop's 4,416 high-part bytes may have
   to come out first.
2. A small PIC app proving load, run and return through `EnterDeskTop`. Prove the chain on something tiny
   before converting the deskTop, whose 197 position-dependent references are the same work multiplied.
3. The deskTop out of the Kernal as an ordinary app ("The deskTop is an ordinary app, not part of the
   Kernal"). Returns 5,396 bytes and lets `FREE_POOL_END` go back to `$9800` with the GEOS buffers moving
   into the Kernal, as the document's memory budget has it.

## Decisions that are settled — do not relitigate
- **The Programmer's Reference is the spec**, with 6502-specific details substituted and 6809 capabilities
  added, but never a documented signature changed. Written up in the design document under *"Following the
  GEOS Programmer's Reference"*. The pseudo-registers are part of the TIGER spec: because the API is defined
  in named memory rather than CPU registers, every signature is already CPU-neutral, which is what lets the
  interface cross to the 6809 intact.
- **Word order:** in-memory structures are 6809 order, high byte first; anything in a file or a document
  keeps GEOS's low byte first, so documents move between machines.
- **Apps are position-independent**, with offset-based tables and an OS-9 module header. geoAssembler is
  responsible for emitting that; the Kernal never does load-time fixups.
- **The file system is RBF with the GEOS layer on top** (settled 2026-10-28). VLIR sits on RBF files, so no
  container layer is needed.
- **GEOS has no virtual CPU.** Checked against the Programmer's Reference: "dispatching refers to executing a
  jsr", and r0–r15 are "memory locations". Apps are native 6502. geoBASIC is the only genuinely
  CPU-independent path.
- **The `$A027` reset landing pad stays**, always on. `kcheck.py` fails the build if it moves.
- **Dialog shadow is decided at 2 px** but `DB_SHADOW` stays 3 until the user says go.

## Traps this project has already sprung
- **Write decisions down.** Three were lost before: the `$A027` pad (predicted in the notes, deadline passed,
  became a hard crash), the brief itself, and the speed-pass write-up. If something is decided, record it.
- **6809 gotchas**, all of which have bitten: `LDD` clobbers A — twice, most recently a routine that set A to
  its return value and did `LDD` on the next line, so load a return value last; `TFR X,D` clobbers B the same
  way; `CLR`/`CLRA` clear the carry; `b,x` is a signed offset; and offsets into `PSHS`'d state are a repeat
  source of bugs — keep working state in a named variable rather than reaching for `,s`.
- **Short branches go out of range** as code shifts. `bsr`/`beq` to anything far away wants the long form.
- **Stale test timings.** Twice now, a change moved the simulator's timing and left tests passing while
  asserting nothing. Re-measure when start-up changes.
