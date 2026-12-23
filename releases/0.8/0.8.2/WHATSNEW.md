# What's new in TIGER 0.8.2

This release covers 0.8.1 to 0.8.2.

## 0.8.2 (23 December) [Kernal 0.2.30]

### Added

- **TIGER knows a 6309 processor.** It's detected at start-up, and programs can test for it (`PC_CPU_6309` in `platCaps`).
- **Linear memory, first step, for programs:** a program can name any byte of up to 512K of virtual memory by one position and get an ordinary pointer to it (`apps/linmem.asm`, described in `docs/linear-memory.md`). It runs on every machine, using the virtual memory TIGER already has.

### Changed

- **The main loop is quicker when nothing is waiting on a timer.** It used to check every timer slot each time round, which took about a quarter of an idle machine's time.

## 0.8.1 (22 December)

### Changed

- **TIGER's version is numbered as the Kernal's: MAJOR.MINOR.REVISION.** 0.800 is 0.8.0; each change now adds 1 to the last number (0.8.1, 0.8.2, ...), so the numbers never run out. The middle number marks the milestones: 0.9.0 when HyFS is the default on hard drives, 0.95.0 with full Color Computer 3 support, and 1.0.0, TIGER 1.0. Each series' releases are in a folder of their own in the repository, such as `releases/0.8/0.8.1/`.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
