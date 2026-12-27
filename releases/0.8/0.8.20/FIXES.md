# Fixes in TIGER 0.8.20

## 0.8.20 [Kernal 0.2.37] (27 December)

- **Memory paged to a swap file was never given back** until the program ended, for the 2K pages linear memory uses. A program could run out of memory by reading its own data again.
- **"Please insert the TIGER system disk" after leaving a program with background tasks, on a Color Computer 3.** The tasks and the Scheduler now end with the program, so the deskTop has room to load. On every machine, tasks left behind no longer go on running in memory that has been given back.
- **The deskTop says "Not enough memory"** when that is the reason it cannot load, instead of asking for the disk.
- **"Please insert the TIGER system disk" with a Color Computer 3's four-colour desk on.** The desk left the deskTop too little room to load.
- **A crash in the Color Computer 3's 320 x 225 screen of 16 colours (mode $24).**

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
