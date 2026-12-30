# The demos

| Demo | Runs on | Keys |
|---|---|---|
| 3D Pipes | every machine | R: start again, H: the line at the foot, V: red and blue the other way round, Q: the deskTop |
| Shaded 3D | every machine | O: the next shape, V, H, Q |
| Boing Ball | every machine | V, P: the phase, M: the sound, Q |
| Boing XL | a MOOH or a Color Computer 3 | as Boing Ball |
| Boing Ball 3 (`apps/boing3.asm`) | a Color Computer 3 | M, SPACE: hold, Q |

The first four are from November 2026 (TIGER 0.695). They draw on the 256 x 192 screen themselves, in artifact
colors; `tools/mkdemo.py` adds what a Color Computer 3 needs to show that screen today. New programs should draw
through the Display Manager, as Boing Ball 3 does.

- `boing-ball.asm`, `boing-xl.asm`: source recovered from the programs. It assembles to the same bytes, but for one
  line of text in Boing XL; labels are addresses. Assemble with `--pragma=noindex0tonone`.
- `pipes-3d.bin`, `shaded-3d.bin`: the programs as they were; their source is still to be recovered.
- `*.vlir`: the balls' pictures, with the disk's header. `tools/boingpic.py` unpacks and packs them. 64K Data: 2
  records of 8 pictures of 40 x 40 and a mask. NTSC and PAL: 13 records (the mask, 12 turns) of 88 x 80, each four
  times, moved by 0, 2, 4 and 6 dots.
