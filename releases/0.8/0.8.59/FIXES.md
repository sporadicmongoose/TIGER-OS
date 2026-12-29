# Fixes in TIGER 0.8.59

## 0.8.59 [Kernal 0.2.63] (29 December)

- **HyFS: moving a folder spoilt the second file in it.** "The folder above" was wrong there too.
- **TigerSHELL could crash when one command's output went to another** (`ls | wc`) and memory was short, as on a MOOH started from a HyFS drive. The pipe has the memory it needs there now.
- **HyFS: a folder made where a deleted file had been could become a plain file.** Drives written by earlier versions are handled as well.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
