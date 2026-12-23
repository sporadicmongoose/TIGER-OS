# Default programs

Double-clicking a file on the deskTop (or File > open) runs it if it is a
program, and opens it in its own program if it is a GEOS document (its
class names the program). Any other file is opened by its default program,
chosen by the extension of its name (`README.TXT`: TXT; any case):

| Extension | Program |
|---|---|
| .TXT .ASC .DOC .MD | TigerWRITE |
| .SNG | Music |
| .DAF | DAF Player |
| .SCR .PIC | TigerPAINT |
| .Z3 .Z5 | Zork |

The program is looked for where the file is and then on the system drive,
along the search path (System, USER, Applications...). It gets the file's
name in `dataFileName`, as a program opened for a GEOS document does, and
opens that file in place of asking for one. With no default, or the program
not found, the deskTop says the file "is not a program or document".

The table is `ao_dtab` in `apps/fm/open.asm` (the File Manager).

## A program that takes a file

At start, if `dataFileName` is not empty: copy the name (16 bytes), clear
`dataFileName`, and open that file (in the current folder, or anywhere on
the search path with FindFile). Music does this since 0.8.8: it plays the
song and skips its file box.

## To come

- TigerWRITE: plain text (.TXT and the others above) read in as a document.
- TigerPAINT: a picture opened at start.
- A Defaults page in Settings, to choose the program for each extension.
