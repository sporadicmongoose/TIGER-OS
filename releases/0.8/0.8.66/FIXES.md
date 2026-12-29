# Fixes in TIGER 0.8.66

This release covers 0.8.64 to 0.8.66.

## 0.8.66 (29 December)

- **File Copy and Disk Copy damaged everything after the first 7K or so** on a MOOH and a Color Computer 3, on every kind of drive. Seen as far back as 0.8.45; earlier versions were not looked at. A stock 64K should not have it (by the code; not tried).
- Asking for the folder a program is in (`FD_GETCWD`) wrote a drive's name to an address that was never set, and could stop the program on a MOOH and a Color Computer 3. Commander did the same when it showed a drive's name, and on those machines read the name from the wrong memory.

## 0.8.65 [Kernal 0.2.66] (29 December)

- On a MOOH and a Color Computer 3 a program with windows did not start from the apps menu.
- Double clicks made while a program was busy came out as one click, or as two single ones.
- On a stock 64K started from a hard drive, a floppy's window had no title and no frame; after Verify Disk no window had.

## 0.8.64 (29 December)

- **File Copy could damage a HyFS drive:** a file that had to be put down in more than two pieces was lost, and the drive's map no longer agreed. It takes a drive that has been used for a while, with its free space in pieces.
- A folder could not be made under a name that the top folder has.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
