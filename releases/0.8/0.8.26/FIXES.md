# Fixes in TIGER 0.8.26

## 0.8.26 [Kernal 0.2.42] (27 December)

- **Install TIGER could erase other systems.** On a hard drive with a partition table but no TIGER or NitrOS-9 partition, it offered to install over the whole drive. TIGER now leaves such a drive alone: no program can read or write it, except Partitions, which can add a TIGER partition. Drives with a PC's GPT table are left alone too. **If you share a hard drive with other systems, use this release's install disk.**

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
