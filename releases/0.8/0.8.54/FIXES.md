# Fixes in TIGER 0.8.54

This release covers 0.8.50 to 0.8.54.

## 0.8.54 [Kernal 0.2.58] (28 December)

- The 320 x 225 test build: Set Up's second page was skipped, text disappeared, and the TIGER menu hung. TIGER's watchdog had taken the screen driver for damage.

## 0.8.53 [Kernal 0.2.57] (28 December)

- Programs divided for far memory could be cut in the middle of a routine, after a call to a library.
- The User Manager's window stayed empty on a 64K machine started from HyFS.

## 0.8.52 [Kernal 0.2.57] (28 December)

- Set Up drew over itself on a Color Computer 3 started from an RBF hard drive. Any accessory in pieces could have, with no program under it.
- Set Up's round buttons were missing on a 64K machine.

## 0.8.51 [Kernal 0.2.56] (28 December)

- When the System folder had no free place, TIGER's registry file couldn't be made, and the 2K it had taken was lost at that start. The folder now grows first.
- HyFS: a block added to a folder is sealed at once.

## 0.8.50 [Kernal 0.2.56] (28 December)

No fixes.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
