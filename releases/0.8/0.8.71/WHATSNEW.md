# What's new in TIGER 0.8.71

This release covers 0.8.67 to 0.8.71.

## 0.8.71 (30 December)

### Added

- **The demos,** on the Applications disk and the hard drive images: 3D Pipes, Shaded 3D and Boing Ball for every machine, Boing XL for a MOOH or a Color Computer 3, Boing Ball 3 for a Color Computer 3. Q leads back to the deskTop.

## 0.8.70 (29 December)

### Added

- **Boing Ball 3:** the bouncing ball on a Color Computer 3, 320 x 225 in 16 colors, drawn only through the Display Manager's calls. The palette turns the ball. M: the sound, SPACE: hold, Q: the deskTop.

### Changed

- **Pictures in the Color Computer 3's full-screen modes are drawn several times as fast.** A plain copy at a whole byte (DM_BLIT, mode 0, no clip box) goes to the driver in one call, not byte by byte. Programs don't change.

## 0.8.69 (29 December)

### Added

- **A memory pool on the hard drive.** The ready-made HyFS drive TIGERHY.VHD now has 640K behind its file system for programs' memory. It is set aside when the drive is made, no file can reach it, and it takes nothing from the drive's free space. Until now each program made a hidden file for this. Drives without a pool, and drives set up by the installer, go on as before.
- Asking for memory on the drive needs about 1.3K of a stock 64K's memory while it is done, not 4.4K.

### Changed

- Notepad's file on a newly installed drive has 32 pages, not 64: the install disk was full.

## 0.8.68 (29 December)

### Added

- **Room for the Kernal behind a HyFS volume.** The ready-made drive TIGERHY.VHD keeps 128K behind its file system, in 16 banks of 8K, with the drivers and modules that start TIGER. TIGER starts from there, and falls back to the files in its System folder when the banks are missing, damaged or of another version. Files can't reach that room, and formatting the volume leaves it alone. Drives made earlier start as before.

## 0.8.67 [Kernal 0.2.67] (29 December)

### Added

- **The CTRL key.** On a Color Computer 3, the CTRL key works for every shortcut: CTRL+C copies, CTRL+V pastes. The CLEAR key does the same, as before.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
