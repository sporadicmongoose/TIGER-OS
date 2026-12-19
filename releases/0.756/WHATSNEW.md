# What's new in TIGER 0.756 (19 December)

- **Partitions can be changed.** The Partitions tool has a row of buttons: New, Delete, Name, Type, Undo, Apply and Close (keys N, D, R, T, U, A). New, on free space, asks for a name, then a size in K, with all the free space offered. Type steps through TIGER, NitrOS-9, RS-DOS and Swap.
- Nothing is written until you choose Apply. Undo takes back the last four changes. Apply writes the table, gives each new TIGER or NitrOS-9 partition an empty volume and each new swap partition its header, then asks you to restart to use them.
- A partition that a drive is using cannot be deleted or retyped. It can still be renamed.
- In dialog boxes, the arrow keys now reach a program’s own icons too, and ENTER runs the one with the focus. Disk Utilities can be used from the keyboard: disk > utilities, the arrows, ENTER.
- Fixed: reading the partition table could leave it in the disk cache in place of the volume’s first sector.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
