# Tandy DeskMate songs (.SNG)

First read from the user's BACH.SNG (2026-11-12), then checked against the 22 songs of the
user's Personal DeskMate 2 (Tandy 1000HX), used for analysis only (not shipped; several are
still-copyrighted popular songs). The Tandy 1000's SN76496 and the Speech/Sound Cartridge's
AY-3-8913 are near cousins (three square tones and noise), so a song's voices map one to one.

## Layout

| Offset | What |
|---|---|
| $00 | $0C, "SNG", then zeros (a few files carry other bytes here) |
| $16 | word, low byte first: the bytes from $16 to the end |
| $18 | the title, 0; the composer or arranger, 0 |
| | a byte more if needed, to an even offset (any value) |
| then | 16-bit words, low byte first |

## Words

- `$7FFE` opens a section, `$7FFF` closes it. The sections: up to three voices (one may be
  empty), then the score's section (bars, tempo, repeats).
- **A note** (high byte bit 7 set): high byte = length, low byte = pitch.
  - Length, bits 0-4: 2 a whole, 6 a half, 10 a quarter, 14 an 8th, 18 a 16th, 22 a 32nd,
    26 a 64th (4 to a halving); 2 less is dotted (4 a dotted half, 8 a dotted quarter, 12 a
    dotted 8th ...). Odd values (settled 2026-11-12 from the bars' lengths, below): 4n+1 a
    triplet's note, two thirds of 4n+2's (13 a triplet quarter, 17 a triplet 8th, 21 a triplet
    16th; 23, seen once, fits 2/96); 4n+3 double-dotted (7 a double-dotted quarter, 11 an 8th).
    In 96ths of a whole: 2=96, 4=72, 5=64, 6=48, 7=42, 8=36, 9=32, 10=24, 11=21, 12=18, 13=16,
    14=12, 16=9, 17=8, 18=6, 20=4.5, 21=4, 22=3, 23=2; 0 and 1: 144. Every voice of 19 of the
    22 songs then adds up to the score's length exactly, bar line by bar line.
  - Length, bits 5-7: the score's own (beaming: E, C, A, 8 seen in the top nibble).
  - Pitch, bits 0-5: 0 a rest; else a key, 1 = A1 (an octave below the piano's numbering:
    28 is middle C). The notes are spelled with their sharps and flats (the key signature is
    applied already). Bits 6-7: the accidental the score shows (bit 7, bit 6 a natural).
- In a voice: `$72xx` (dynamics?), `$73xx` (clef?), `$74xx`: the score's own; skipped.
- In the score's section:
  - `$11nn` the tempo, nn quarter notes a minute; a song may change it later (the
    Entertainer, the Christmas medley). None: Music plays at 120.
  - `$6nnn` the time signature, numerator x 64 + denominator ($C4 3/4, $84 2/4, $104 4/4).
  - `$70nn` the key signature (0 C; 1-7 flats; 9-15: 1-7 sharps).
  - `$71nn` bar line nn; `$2nnn` the music between two bar lines: its length, nnn in 96ths
    of a whole note (24 to a quarter; a pick-up bar is shorter). Their sum is every voice's
    length, so these words place everything else in the section in time.
  - `$3002` a repeat's start, `$50FF` its end, `$4001` / `$4002` the first and second endings,
    each at the time the bar lengths before it add up to. Read as a player reads a score
    (0.605, apps/soundlib.asm sp_plan): at a repeat's end, back to its start (or to the
    previous repeat's end, or the beginning, if none); with a second ending, the first ending
    ends where the second begins (the repeat's end word may come a bar later); the second time
    through, the first ending is skipped. A tempo word changes the tempo from its time on.
  - `$10nn` (seen once), meaning unknown.

## What TIGER plays (0.605)

The Sound Library (the sound manager) plays a song: the voices from the start, every note
with bit 7 set, the key from bits 0-5 plus 12, the repeats, endings and tempo changes as
written; Music's Slower / Faster scale every tempo. Checked in XRoar against a reference made
from the same rules: the Minuet in G (repeats, first endings) and the Entertainer (second
endings, five tempo changes) keep time with it to within a 20th of a second to the end.

Checked: every voice of a song adds up to the same length (the even lengths); the voices'
clashes are those of the music (about Bach's); the Sonatina, played an octave up, sounds right
to the user.
