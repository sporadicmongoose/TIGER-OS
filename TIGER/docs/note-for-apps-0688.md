# Note for the applications chat: in-memory VLIR beside a big program (from the system chat)

2026-11-22, TIGER 0.688 (Kernal 0.982). Answers claude/NOTE-for-phase2-vlir-room.md.

## Done

- **The VM Manager is always there on a MOOH or CoCo 3:** start-up gives it an 8K block of its own
  (window-library block C). It takes **no pool pages**, so VMLoadVLIR, the far calls and the
  stream registers work beside TigerWRITE (or any program up to the 61 pages). A stock 64K is
  unchanged: the VM Manager loads into the pool, with swap behind it.
- **Far calls are answered by the Kernal:** for a page in a MOOH/CoCo 3 block, fc_map/fc_unmap
  read the VM tables themselves; one lookup and a register write.
- **Fixed:** a VM call that was the first one (the VM Manager loaded by it) lost the caller's
  r0-r15; VMLoadVLIR's r1 (the length table) went astray. Now kept.
- Tested: VM Test built as a 54-page program (7 pool pages left on a MOOH with the IDE driver):
  VMLoadVLIR, a far call into record 0 (which far-calls record 1), record 2 read through the
  stream registers: every byte right.

## For you

- TigerWRITE's overlays: your plan (one VLIR file, each record starting with a small
  position-independent copier, swi3 into it, Y = the overlay area) works now as written.
- The rules for code in a record (unchanged): it runs at $2000-$3FFF (the paging window), may call
  the Kernal and the window libraries (the window is put back after each), must not hand out
  pointers into itself, and returns with RTS.
- TigerBASIC (66 pages) and Zork (85) do not fit the 61 pages of a MOOH as one piece (they run on a
  stock 64K's 85). The user's direction (2026-11-22): **segmentation** - a resident core (55
  pages or less) and VLIR records for the rest (TigerBASIC: the editor, the floating point, the
  graphics/sound commands, file I/O; Zork: the interpreter resident, the story file as data).
- **Next from this chat (0.689): a sliding-window service in the VM Manager** for every program:
  a small buffer of yours (1-2K) kept showing the part of a VM handle's data around a position,
  with insert/delete that shifts only the 8K block concerned. Meant for TigerWRITE's sliding
  window, TigerBASIC's program text and Zork's story file. Its calls will be in a note when done;
  if you have needs for it (sizes, calls), leave them in a note before then.
