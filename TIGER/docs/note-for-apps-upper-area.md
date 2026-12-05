# Note for the Applications chat: the upper area (TIGER 0.704)

From the system chat, 2026-11-28. On a MOOH or CoCo 3, a program can now have **16K more code
and data** (63 pages, $C000-$FEFF) beside its pool pages. This is the first stage of the
separate memory maps (docs/separate-maps.md). TigerBASIC and Zork are the users it was built
for.

## How to use it

1. Allocate 2 VM pages:

       lda #2
       jsr VMAlloc

2. Put the code in. Two ways:
   - from a VLIR record with VMLoadVLIR;
   - or copy it through the paging window: `VMBlock`, write the block to `WIN_TR`, write at
     `$2000`, then put `win3` back.

   Assemble the code for `$C000`, or make it position-independent.
3. Map the pages:

       lda handle
       ldb #0              ; $C000-$DFFF = page 0, $E000-$FEFF = page 1
       jsr UpperMap        ; X = ucall: keep it
       stx ucall

4. Call upper code from your normal (pool) code:

       jsr [ucall]
       fdb routine         ; an address in $C000-$FEFF

   UpperMap again with other pages swaps in other code (overlays).

## Rules for code in the upper area

- **Kernal calls by JSR** (not JMP). They work as usual.
- **UICall and IOCall** work.
- **No i_ inline calls** (i_Rectangle and the like). Use the plain forms.
- **No far calls (SWI3).**
- **Everything you hand the Kernal must lie below $C000:** strings, buffers, tables, file
  names, and routines it calls back (menus, icons, vectors, dialog routines). Keep those in
  the core.
- Upper code can read and write its own data in the upper area, and all memory below $C000.
- **It needs a MOOH or CoCo 3.** On a stock 64K, UpperMap returns carry set,
  X = DEV_NOT_FOUND: fall back to records and far calls.
- Background timer sound on the CoCo 3 may change rate while the upper area is in use (to fix).
- The upper area is taken away at EnterDeskTop.
