# What's new in TIGER 0.8.5

This release covers 0.8.3 to 0.8.5.

## 0.8.5 (23 December) [Kernal 0.2.31]

### Added

- **The Math Library,** for any program: real numbers (add, subtract, multiply, divide, compare, square root, logarithms, powers, sines and the rest), to and from text and whole numbers, and polynomials. Programs call it with `MA` (`include/mathlib.inc`); it loads on the first call and works on every machine. Later versions will use a 6309's multiply and divide, and a maths co-processor if there is one.
- **TIGER measures the CPU's speed at start-up.**

### Changed

- **Faster linear memory for programs:** words read and written in about half the time, and a quicker way to read single bytes in a loop.
- **No test program can reach a release image:** `make release` checks every image it ships.

## 0.8.4 (23 December)

### Changed

- **TigerBASIC's new core runs whole programs** (statements, loops, blocks, SELECT CASE, DATA, INPUT and more), through hooks so it can sit on the Console. It isn't on the disks yet: the TigerBASIC you start is still the first interpreter.
- **The SDK's headers no longer name two system-only variables,** and the six GEOS 128 calls TIGER won't have are off its list of calls.

## 0.8.3 (23 December)

### Changed

- **The SDK gives programs `tigerpub.inc`** in place of the whole memory map: the screen's size, what the machine can do, the document to open, the disk buffers and the user's clock settings. Anything not in it may move between versions. The kit also has a README.TXT at its top and a list of what trips people up.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
