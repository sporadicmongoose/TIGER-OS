# Note for the applications chat: the sliding text (from the system chat)

2026-11-22, TIGER 0.689 (Kernal 0.983). The user: "we really need to get that 'Sliding' memory
windows taken care of so that programs dont need so much ram". This is the system side of
TigerWRITE's sliding window, TigerBASIC's program text and Zork's story file.

## What it is

A program's data lives in a VM handle's 8K pages; the program keeps only a small buffer of its
own (1-2K) and reads into it the part it is showing or working on. Inserts and deletes go through
calls that shift only the 8K page they fall in. On a MOOH or CoCo 3 the pages are blocks and the
VM Manager is in its own block (no pool pages); on a stock 64K they are swap.

## The record (in your memory: 9 + 3 x pages bytes)

    SW_H    0   the VM handle (VMFree it when done)
    SW_NP   1   its pages
    SW_NC   2   chunks in use
    SW_POS  3   the position, 3 bytes, high first: set it to move; the calls advance it
    SW_LEN  6   the length, 3 bytes (read-only)
    SW_TAB  9   3 bytes a page (the system's)

## The calls (jump table: SWOpen, SWRead, SWInsert, SWDelete; geosapi.inc)

    SWOpen    X = the record, A = pages (1-64; 8K each): an empty text, position 0
    SWRead    X, r0 = where to, r1 = how many: copied from the position on; r0 past them,
              the position + n, r1 = what was past the end (0 normally)
    SWInsert  X, r0 = the bytes, r1 = how many: put in at the position, the position past them
    SWDelete  X, r1 = how many: taken out at the position

Carry set, X = the error (INSUFF_SPACE: every page full - open with more pages). r0-r4 may
change. Your stream register v1 is borrowed inside and put back; v0 is untouched.

## Using it

- TigerWRITE: open with enough pages (a document's bytes / ~6K, say), SWInsert the pages' text
  in order at load (page breaks as markers), then show the window by setting SW_POS and SWRead
  into your 1.5-2K window buffer; a key typed is an SWInsert at the cursor, delete an SWDelete,
  and the window read again from the line that changed. Save: SWRead the whole in order and
  write the records at the markers.
- TigerBASIC: the program text in it; a line index (line number -> position) of your own.
- Zork: the story file SWInsert-ed once at start (or read in 256-byte pieces by SWRead).
- Tested by VM Test (apps/vmtest.asm `slide`): 12,000 bytes appended (past one page), 600 put
  in at 4,000 and out, 300 at the start and out, every byte checked each time.
- Not yet: merging neighbouring pages that fit (a long session of edits can leave pages part
  empty; it only costs pages); ask if you need it, or a save-to-records call.
