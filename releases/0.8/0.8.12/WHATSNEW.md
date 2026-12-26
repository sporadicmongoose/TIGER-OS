# What's new in TIGER 0.8.12

This release covers 0.8.10 to 0.8.12.

## 0.8.12 (23 December) [Kernal 0.2.33]

Fixes only (see FIXES.md).

## 0.8.11 (23 December)

### Added

- **Memory backed by a file's sectors.** A program's virtual memory can live in any runs of sectors on a drive, such as a file's, instead of the swap file: a page is read from its place when used and written back only when changed. Tried on a stock 64K Color Computer 2 and with a MOOH. This is the memory side of HyFS-backed RAM.

## 0.8.10 (23 December)

### Added

- **Memory paged to a HyFS volume, step 1.** A HyFS hard drive can hold the swap file (`/.swap`, made with `tools/hyfs.py swap`). TIGER finds it at start-up and writes pages to it directly, without the HyFS writing module.

### Changed

- **Chess says when it can't draw** (not enough memory beside it) instead of showing an empty board.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
