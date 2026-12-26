# Fixes in TIGER 0.8.17

This release covers 0.8.14 to 0.8.17.

## 0.8.17 [Kernal 0.2.35] (26 December)

No fixes.

## 0.8.16 (26 December)

- HyFS Write could read past its map buffer when looking for a free cluster on a large volume.

## 0.8.15 (26 December)

No fixes.

## 0.8.14 (26 December)

- **A HyFS hard drive's swap file is found again.** Reading the swap file's place when the volume was mounted spoiled the disk's identification, so its swap file was never matched.
- **Solitaire's winning cards** leave the screen cleanly at its edges.
- **Commander** offers every disk device (up to eight), with their own names.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
