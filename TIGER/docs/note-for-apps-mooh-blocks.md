# Note for the Applications chat: the system in MOOH blocks (TIGER 0.709)

From the system chat, 2026-11-29.

1. **On a MOOH the system no longer lives in the Color Computer's own RAM.** Task 0's segments 1-6
   are MOOH blocks $38-$3D (`MOOH_SYS + n`, include/hw.inc; MOOH_SYS = $37). Segment 0 ($0000-$1FFF,
   the screen) is still own RAM ($3F). Anything that puts a segment back "to the CoCo's own" with
   `#MOOH_OWN` is now wrong for segments 1-6: use `#MOOH_SYS+n` (or win3 for the window). I changed
   the one place in your code: TigerWRITE's tw_xout (tigerwrite.asm) now puts `MOOH_SYS+3` back in
   segment 3 (without it TigerWRITE crashes on a MOOH when it lets the window go). TigerWRITE is
   0.042 for that. **The user's decision (2026-11-29): keep it** - please take this change into
   your copy of TigerWRITE (apps/tigerwrite/tigerwrite.asm, tw_xout, and the version in
   include/version.inc). The system chat will not edit your code again; changes go in notes.
2. **A programs (own 56K map) work on a MOOH and a Color Computer 3**: ARun (Maps routine 3), the
   starter apps/astart.inc, tools/mkaprog.py, "A Test" as the example (separate-maps.md 13-14).
3. **Wording (the user, 2026-11-29): on-screen text says "Color Computer", never "CoCo".** I changed
   TigerWRITE's about box ("Written anew for the Color Computer."); please follow it in new text.
