# What's new in TIGER 0.8.19

This release covers 0.8.18 to 0.8.19.

## 0.8.19 [Kernal 0.2.36] (27 December)

### Added

- **A disk driver template in the SDK,** with its test, so new drive types can be written against a documented interface.
- **Stream Test** (`tools/check_stream.py`), the first test of the stream calls.

### Changed

- **The memory manager is smaller.** Its stream calls (VGetByte, VPutByte, VRead, VWrite, VFlush) are now a module of their own, "VM Streams", loaded when a program first uses them. This is the first step towards a small memory core that always stays loaded. Programs don't change.

## 0.8.18 (26 December)

### Added

- **A 64K bootstrap area on every HyFS hard drive volume.** It's reserved when the volume is made, named in its header and hidden, like the free-space map. The memory manager will use it as the second 64K of memory from the moment HyFS loads, so a 64K Color Computer 2 doesn't need free memory to set up programs' memory files. `tools/hyfs.py boot` adds one to an older volume.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
