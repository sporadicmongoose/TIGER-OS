# What's new in TIGER 0.8.17

This release covers 0.8.14 to 0.8.17.

## 0.8.17 [Kernal 0.2.35] (26 December)

### Added

- **Big memory on HyFS, up to 16MB.** Programs' linear memory takes 24-bit addresses and blocks of up to 16MB, in 512-byte pages, kept in the program's HyFS temporary file (a record per block) with no swap file. Pages never written read as zeros. The file is deleted when the last block is freed or the program ends. Checked: 3MB on a Color Computer 2 with a MOOH and a HyFS hard drive, every word back (`tools/check_hyfsbig.sh --mooh`).
- **Memory Speed** test (`tools/check_speed.py`) and **SW Test** for the sliding text (`tools/check_sw.py`).

### Changed

- **The VM Manager fits its own memory block again on a MOOH or Color Computer 3.** The sliding text (used by TigerWRITE) is now its own module, "VM Text", loaded when first used. The system calls are unchanged.

## 0.8.16 (26 December)

### Added

- **Memory backed by HyFS files, with no swap.** On a HyFS drive a program's memory is a hidden temporary file, one per program, each block of memory a record of it. The file system reserves room without writing it, lists the sectors, and deletes the file at once when the memory is freed; whatever a crash leaves behind is deleted the first time memory is asked for after the next start-up. Checked on a 64K Color Computer 2 with HyFS Memory Test (`tools/check_hyfsmem.sh`). The memory manager moves onto it next.

### Changed

- **No swap file on HyFS.** HyFS hard drive images no longer get `/.swap`, and the HyFS reader no longer looks for one. Swap files stay on other drives.

## 0.8.15 (26 December)

### Added

- **TIGER starts from a HyFS hard drive.** The HyFS reader is now loaded before TIGER looks for the system drive, so a hard drive in HyFS can hold System, Applications and USER and become the system drive, its swap file used for memory. `tools/mkhdd.py --hyfs` makes such an image (launched from a floppy for now). Work in progress: the deskTop does not yet finish starting from it.

## 0.8.14 (26 December)

### Added

- **Memory paged to HyFS works on a stock 64K.** Programs' linear memory uses small 2K pages on a stock 64K, where an 8K page found no room, and those pages go out to a HyFS hard drive's swap file and come back: 40K on a 64K Color Computer 2, checked byte by byte (`tools/check_hyfsswap.sh`).
- **The System Info > Memory page** is drawn (a design to build against): free for programs first, then what the system uses.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
