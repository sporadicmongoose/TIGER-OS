# The Kernal in two parts

Since 0.8.58 (2026-12-28). Source: `kernal/k2.asm` (the frame, its stubs and loader), `apps/kpart2.asm` ("Kernal Part 2",
which gives the pieces their place at start-up), `tools/k2split.py` (takes them off the image, and checks them).

Part 1 is always in the 64K. Part 2 is kept outside it, in pieces of 2K that take turns in one place, **the frame**, high in the
Kernal. A program notices nothing: the jump table and every call stay as they are.

| Piece | Source | What is in it |
|---|---|---|
| 0 | `kernal/dlgbox.asm` | DoDlgBox, RstrFrmDialogue, ErrorBox, ErrorText; the start's boxes (no deskTop, no memory); InpApply (the keyboard's and pointer's settings). In the frame when TIGER starts |
| 1 | `kernal/dirs.asm` | Get1stDirEntry, GetNxtDirEntry, DirSeek; the allocation map (CalcBlksFree, SetNextFree, FreeBlock, BlkAlloc ...); GetDirHead, PutDirHead; reading record files (OpenRecordFile to ReadRecord) |
| 2 | `kernal/progs.asm` | GetFile, LdFile, LdApplic, StartAppl, LdDeskAcc, RstrAppl, EnterDeskTop; the processes' calls (InitProcesses to UnfreezeProcess, not their clock); GraphicsString, CRC, DSdiv, ChkDkGEOS, SetGEOSDisk, FollowChain |

## Where the pieces are kept
| Started from | Place |
|---|---|
| MOOH, Color Computer 3 with at least 8 blocks left | one 8K block of extended RAM |
| a HyFS hard drive otherwise | its bootstrap area, sectors 1 to 24, written at start-up only if others are there |
| an RBF hard drive otherwise | nowhere else: they are read out of the file "Kernal Part 2" itself |
| a floppy, a stock 64K (recovery) | the 64K, 2K for each but the one in the frame: one beside the floppy driver (below $FEEE), one in the pool. The pieces change places; `k2_slt` says where each is |

"Kernal Part 2" compares the pieces' sum with the one in the Kernal (`k2_id`). Pieces of another version are not used: then the
dialog boxes work, and a call in another piece returns carry set, X = FILE_NOT_FOUND.

## How a call goes
`k_DirSeek` and the others are stubs of two bytes in part 1. If the piece is in the frame, the call goes on in it (about 100
cycles more than before). If not, it is brought in, and the piece that was there is put back when the call returns. So a piece that
called something always finds itself again, and calls between pieces can nest. All registers and flags pass through.

## Rules for a piece (the build stops if one is broken)
- **No variables of its own.** They are in `k2.asm`. A piece is read again; what it wrote into itself is lost.
- **Nothing outside names a label in it.** A vector or an icon's routine gets a stub's address (`db_key`, `db_sys`).
- **Nothing an interrupt runs, or reading a sector needs.**
- At most 2,046 bytes, a table of LBRAs first, in the order of its stubs.

A routine used by part 1 all the time (a character, a rectangle) doesn't belong in a piece.

The frame is left out of the watchdog's map (`tools/mkwdmap.py`).

Checked by `tools/test_files.py` and, on the machines, `tools/check_kparts.py`.

## A new piece
Put it after the last one in `kernal/kernal.asm` (`org K2_FRAME`), its stubs in a group of their own in `k2.asm` (a range in
`k2_go`, a word more in `k2_slt`), its mark `fcb 'K,n` at the end. `kpart2.asm` counts the pieces by their size; one 8K block holds
four. A system started from a floppy pays 2K of its pool for each piece from the fourth on.
