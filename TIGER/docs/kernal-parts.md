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

## The stem: `kernal/stem.txt`
Since 2026-12-30. The Kernal as a mushroom: the stem is what has to be in the 64K, everything else belongs to the cap. The list says
which is which, with a reason for each name:
- **[stem]**: what an interrupt runs, or what brings the cap in. Everything it calls comes with it.
- **[often]**: too often used to be waited for (the main loop, the pointer, menus, basic drawing and text).
- **[waiting]**: for each file, the bytes still in the 64K that are neither. They only get fewer.

**The build stops** if a file has more than 24 bytes over its number, or if the first two grow past [at-most]. Then the new code
goes into a piece; or, with a good reason, the list is changed. When code has moved out, lower the file's number: the build says
which ones can be. `tools/kpart.py waiting` shows what still waits, routine by routine. Checked by `tools/test_stem.py`.

## Rules for a piece (the build stops if one is broken)
- **No variables of its own.** They are in `k2.asm`. A piece is read again; what it wrote into itself is lost.
- **Nothing outside names a label in it.** A vector or an icon's routine gets a stub's address (`db_key`, `db_sys`).
- **Nothing an interrupt runs, or reading a sector needs.**
- At most 2,046 bytes, a table of LBRAs first, in the order of its stubs.

A routine used by part 1 all the time (a character, a rectangle) doesn't belong in a piece.

The frame is left out of the watchdog's map (`tools/mkwdmap.py`).

Checked by `tools/test_files.py` and, on the machines, `tools/check_kparts.py`.

## The system's own pieces: SysPiece
Since 2026-12-30. System code that belongs to no program and has to be there on every machine, a stock 64K too, can be a piece
beside the Kernal's: the task bar's far part, the start menu. It needs no VM Manager and outlives EnterDeskTop.

**The call:** `JSR SysPiece` (the jump table, `$9B03`), A = the piece, B = the routine in its table. D, X, Y and U reach the
routine, and what it leaves in them and in the flags reaches the caller. **Carry set and X = FILE_NOT_FOUND: there is no such
piece** (a stock 64K started from a floppy has only the Kernal's, or the file "System Pieces" is missing). A routine that uses the
carry itself for something else can't be told from that.

**Adding one:**
- `apps/NAME.asm`, `org 0`, position-independent: first a table of LBRAs, routine 0 first, then the code; 2,046 bytes at most.
- NAME into `SYSPIECES` in the Makefile. The first there is piece 3, then 4, 5. **Three at most** (one file of 8K).
- The build fills it up to 2K, puts the mark at its end (`tools/syspiece.py`) and stops if a rule is broken. All of them become
  "System Pieces" in the System folder, built from `apps/kpart2.asm` too.

**The rules** are those of the Kernal's pieces: no variables of its own (they are the caller's, in memory that stays), no
address in it kept by anybody, nothing an interrupt runs, no JSR with an offset or by a pointer. Pieces may call the Kernal,
each other through SysPiece, and wait; what they call brings them back.

**Where they are:** behind the Kernal's: the fourth in the same 8K block, the others in the block before; or sectors 25 to 48 of
the bootstrap area; or in their file on an RBF hard drive. A call costs about 120 cycles if the piece is in the frame, else 2K
copied or 8 sectors read.

Checked by `tools/test_syspiece.py`.

## The pages above the Kernal: `mm_high`
Since 2026-12-30. On a stock 64K with a hard drive no piece lies between the driver behind the Kernal and `$FE00`: 7 pages. "Kernal
Part 2" gives them to `mm_high` (`kernal/files.asm`): as `mm_newtop`, but only there;
carry set: no room, the caller asks the pool. It is for what stays: the device table, the theme and Far Calls are there now, just 7
pages. Other machines have no such pages. What the Kernal gives up in high memory comes to this by itself.

## A new piece of the Kernal's
Put it after the last one in `kernal/kernal.asm` (`org K2_FRAME`), its stubs in a group of their own in `k2.asm` (a range in
`k2_go`, a word more in `k2_slt`), its mark `fcb 'K,n` at the end. A system started from a floppy pays 2K of its pool for each
piece from the fourth on. **"Kernal Part 2" holds three pieces and has to fit in 8K** (a bank of the Kernal's): a fourth needs
a second file as "System Pieces" is, and those pieces' numbers go up (`KP_FIRST` in `kpart2.asm`, `k2i_go`, the Makefile).
