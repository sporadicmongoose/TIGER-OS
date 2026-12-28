# Fixes in TIGER 0.8.40

## 0.8.40 [Kernal 0.2.48] (27 December)

- **Deleting or replacing a file could damage another one.** When a disk's free space was in pieces, a TIGER file could be split right after its first sector. Deleting such a file then also marked a sector of another file as free, and opening it could show the wrong icon or details. If you have deleted or updated files on a nearly full disk, copy what matters to a new one.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
