<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# TIGER error codes and messages

TIGER keeps GEOS's error codes and adds its own above them. A call that fails
returns with the carry set and the code in X (in the low byte; the high byte
is 0), as in GEOS. The names are in `include/geosconst.inc`.

## Showing an error (0.745)

Two TIGER calls (tools/tiger_jumptable.txt) turn a code into words:

- **ErrorBox**: X = the code (as the call returned it), Y = what it concerns
  (a 0-ended text: a file's, a drive's or a program's name) or 0. A box with
  the message first, then that text, then the number with its name, and OK:

      The drive does not answer,
      or there is no disk in it.
      FD1:
      Error 13 (DEV_NOT_FOUND)

- **ErrorText**: X = the code, U = 80 bytes: the message as one line, as
  OS-9's `help 216`, for a shell or a program that shows errors its own way.
  Carry set if the messages could not be read (U then holds "Error 13").

The messages are in the "Error Messages" module (`apps/errors.asm`, System),
read from the system disk only while a box is up. When it cannot be loaded
(memory too full, or a recovery disk without it), the Kernal still shows a
box with the number alone, "Error 13", and ErrorText gives that number. So a
user always sees the text first when TIGER can show it, and the number when
it cannot; the number can then be looked up here.

## The ranges

| Codes | Whose |
|---|---|
| 1-14, $20-$2E, $73 | GEOS's, unchanged |
| 15-19 | TIGER's, in GEOS's first range (since 0.5) |
| $40-$7F | TIGER's own (0.745 on) |
| $80-$FE | a program's own: ErrorBox says "The program reported an error." |
| $FF | not available in this TIGER (a call not there yet) |

**A program with no room (2026-12-29).** When a program doesn't fit even without the deskTop, the Kernal shows the box itself,
NO_MEMORY with the program's name, then goes back to the deskTop. Until then it went back without a word. LdApplic doesn't return
then, so a program that calls it needs no box of its own for this.

**NO_MEMORY and INSUFF_SPACE (2026-12-29).** A module, a program or a desk accessory that finds no room in memory gives NO_MEMORY.
INSUFF_SPACE is for a full disk. Until then both gave INSUFF_SPACE, and a user with megabytes free was told to free some space. The
VM Manager's calls still give INSUFF_SPACE for either.

New TIGER codes are added in $40-$7F, grouped by subject ($40 memory and
modules, $50 users, $60 tasks, $6C maths, $70 sound). A code is never renumbered or reused.

## The codes

| Dec | Hex | Name | Message |
|---|---|---|---|
| 1 | $01 | NO_BLOCKS | The disk is full. Delete files to make room. |
| 2 | $02 | INV_TRACK | A track or sector number is wrong. The disk may be damaged. |
| 3 | $03 | INSUFF_SPACE | There is not enough room for this. Free some space, then try again. |
| 4 | $04 | FULL_DIRECTORY | The folder is full. Put the file in another folder. |
| 5 | $05 | FILE_NOT_FOUND | The file was not found. |
| 6 | $06 | BAD_BAM | The disk's free-space map is wrong. Check it with Disk Utilities. |
| 7 | $07 | UNOPENED_VLIR | The file is not open. (The program's mistake.) |
| 8 | $08 | INV_RECORD | That record does not exist. |
| 9 | $09 | OUT_OF_RECORDS | The file has no room for more records. |
| 10 | $0A | STRUCT_MISMAT | The file is not of the expected kind. |
| 11 | $0B | BFR_OVERFLOW | The data is too big for its buffer. |
| 12 | $0C | CANCEL_ERR | Cancelled. |
| 13 | $0D | DEV_NOT_FOUND | The drive does not answer, or there is no disk in it. |
| 14 | $0E | INCOMPATIBLE | This is not a TIGER disk. Format it, or use RS-DOS Disk. |
| 15 | $0F | NAME_EXISTS | That name is already in use. Choose another name. |
| 16 | $10 | DIR_NOT_EMPTY | The folder is not empty. Delete what is in it first. |
| 17 | $11 | INV_PARAM | A value given was not valid. (The program's mistake.) |
| 18 | $12 | IN_ITSELF | A folder cannot be moved into itself or a folder inside it. |
| 19 | $13 | IS_FOLDER | A folder cannot be duplicated. Its files can, one by one. |
| 32 | $20 | HDR_NOT_THERE | A sector was not found. Is the disk formatted? |
| 33 | $21 | NO_SYNC | The disk could not be read. Is it formatted for this drive? |
| 34 | $22 | DBLK_NOT_THERE | A part of the file is missing. The disk may be damaged. |
| 35 | $23 | DAT_CHKSUM_ERR | The data on the disk is damaged. Try again, or copy what you can. |
| 37 | $25 | WR_VER_ERR | What was written did not read back. The disk may be damaged. |
| 38 | $26 | WR_PR_ON | The disk is write-protected. |
| 39 | $27 | HDR_CHKSUM_ERR | A sector's header is damaged. The disk may be damaged. |
| 41 | $29 | DSK_ID_MISMAT | This is not the disk that was in the drive. Put that one back. |
| 46 | $2E | BYTE_DEC_ERR | The disk could not be read. The disk may be damaged. |
| 64 | $40 | NO_MEMORY | There is not enough memory. Close a program, then try again. |
| 65 | $41 | MOD_NOT_FOUND | A part of TIGER is missing from the system disk. |
| 66 | $42 | MOD_BAD | A part of TIGER on the disk is damaged. Copy it from a release. |
| 67 | $43 | NO_DRIVER | The drive's driver could not be loaded. |
| 68 | $44 | DEV_TIMEOUT | The device did not answer in time. |
| 69 | $45 | DISK_CHANGED | The disk was changed. Put back the disk that was there. |
| 80 | $50 | ACCESS_DENIED | You are not allowed to do that. |
| 81 | $51 | BAD_PASSWORD | The password is not right. |
| 96 | $60 | TOO_MANY_TASKS | Too many tasks are running. |
| 97 | $61 | NO_SUCH_TASK | That task is not running. |
| 108 | $6C | MATH_OVF | The answer is too big. |
| 109 | $6D | MATH_DIV0 | A number was divided by zero. |
| 110 | $6E | MATH_TEXT | That is not a number. |
| 112 | $70 | NO_SOUND_DEV | This needs a sound device. Choose yours in Settings > Sound. |
| 115 | $73 | DOS_MISMATCH | The drive's disk format is not one TIGER knows. |
| 255 | $FF | NOT_AVAILABLE | This is not available in this version of TIGER. |

Any other code below $80 shows "Something went wrong." with its number.

### Codes with no message in ErrorBox yet (2026-12-30)

The window manager's codes and those of files by handles. ErrorBox shows "Something went wrong." with the number for these, so a program says what happened itself.

| Dec | Hex | Name | Meaning |
|---|---|---|---|
| 104 | $68 | WIN_BAD | There is no such window. (The program's mistake.) |
| 105 | $69 | WIN_FULL | No more windows can be open. |
| 106 | $6A | WIN_COVERED | The window is covered. |
| 116 | $74 | ESPIPE | A terminal or a pipe has no place to go to. |
| 117 | $75 | ENOTDIR | A part of the name is not a folder. |
| 118 | $76 | EMFILE | Too many files are open. |
| 119 | $77 | EPIPE | Nobody reads this pipe any more. |
| 120 | $78 | EAGAIN | Nothing now. Try again. |
| 121 | $79 | EBADF | There is no such handle. |
| 122 | $7A | ENOTTY | This is not a terminal. |
| 123 | $7B | EBUSY | The port is in use. |
| 124 | $7C | EINTR | A signal ended the wait. |

## Using them in a program

    jsr  OpenRecordFile
    bcc  ok
    leay name,pcr        ; what it concerns, or ldy #0
    jsr  ErrorBox        ; X is still the code

Return TIGER's codes from your own routines where one fits; use $80-$FE for
errors only your program has, and say what they mean in its own help.
