# What's new in TIGER 0.8.13

## 0.8.13 (26 December) [Kernal 0.2.34]

### Added

- **VMFlush** writes a file-backed memory handle's changed pages to the file, so it is safe before the handle is let go. VMBack, which ties a handle to a file's sectors, is for the system only.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
