# Program categories

"Programs" (apps > All programs...) groups programs by what they are, not by the folder they lie in. A program says it itself, with a label in its information block (the GEOS header).

## The label

Three bytes at $9D of the information block (`O_GHCAT`): the letters "CT", then the number. An application or desk accessory only.

| No. | `include/progcat.inc` | Name |
|---|---|---|
| 0 | `PCAT_NONE` | no label |
| 1 | `PCAT_UTIL` | Utilities |
| 2 | `PCAT_GAMES` | Games |
| 3 | `PCAT_OFFICE` | Office |
| 4 | `PCAT_GRAPH` | Graphics |
| 5 | `PCAT_SOUND` | Sound and Music |
| 6 | `PCAT_SYSTEM` | System |
| 7 | `PCAT_PROG` | Programming |
| 8 | `PCAT_DEMOS` | Demos |

9 to 15 are kept for more. A program with a number this version doesn't know is shown as if it had no label.

`tools/mkdsk.py` writes the label for the programs in its table `CATEGORY`. A new program: add it there.

## Without a label

- In a folder of Applications that has a category's name ("Games"): in that category.
- In any other folder of Applications: under the folder's name.
- In Applications itself: under "Other", at the end.

A heading with nothing under it isn't shown. System's own accessories (System Info, Task Manager) are in the TIGER menu and not in this list.

## Memory

The list takes pages of the pool while the window is open, 2 at first and 2 more each time it is full (22 bytes an entry, 160 at most). If there is no room for all, the window says so and shows what it has.
