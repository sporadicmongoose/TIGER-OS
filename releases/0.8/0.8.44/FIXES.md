# Fixes in TIGER 0.8.44

## 0.8.44 [Kernal 0.2.51] (28 December)

- **Duplicating a file that lies in several pieces** made a copy that shared sectors with the original. Deleting one damaged the other. All earlier versions have this fault.
- **HyFS: moving a folder's first file,** or putting it in the Trash, could damage the folder.
- **A folder can no longer be moved into itself,** which lost everything in it.
- Renaming a file to a name already in use made two files of that name.
- Duplicating a file works on a 64K Color Computer 2 with a HyFS drive.
- HyFS remembers more folders at a time.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
