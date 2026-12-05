# Note for the Applications chat: the Sound Library's synth (TIGER 0.679)

From the system chat, 2026-11-21. The user asked for "3 voice sound and 1 noise where the coco
has more granular control of each voice such as sawtooth, triangle, rectangle pulse width
modulation, (white) noise" instead of the DAF wavetable engine, heard a mock-up ("that sounds
great!") and asked for it as the default. It is in the Sound Library (system side) now; the
apps are yours to use it in.

## The call

`SOUND SN_VOICE` (IOCall $E1; `include/soundlib.inc`): A = voice, B = the setting, X = its
value (only the low byte, except VS_ENV).

| B | Setting | X |
|---|---|---|
| `VS_WAVE` 0 | the wave (voices 0-2) | `VW_PULSE` 0, `VW_SAW` 1, `VW_TRI` 2 |
| `VS_WIDTH` 1 | the pulse's width | 1-255 of 256; 128 is a square |
| `VS_SWEEP` 2 | the width's change each 60th | signed; 0 none. Turns back at 16 and 240 (pulse width modulation) |
| `VS_ENV` 3 | the envelope | `$ADSR`, a nibble each: attack, decay, release rates (0 at once, 15 slowest, ~4 s); sustain a level 0-15 |
| `VS_VOL` 4 | the volume | 0-15 |

- **Voice 3 is a pitched noise:** `SN_NOTE` with A = 3 and a piano key (low keys rumble,
  high keys hiss); it takes `VS_ENV` and `VS_VOL` too.
- **Check first:** `SN_OPEN` returns B with `SNF_SYNTH` (%00010000) set when the device has
  it: the CoCo's own DAC and the Orchestra-90. Elsewhere (the Speech/Sound Cartridge, the
  Games Master Cartridge, a CoCo 3's own background driver for now) SN_VOICE answers carry set,
  X = DEV_NOT_FOUND, and voice 3 is ignored.
- **SN_OPEN puts every voice back** to the old square: pulse 128, volume 15, envelope `$00F0`
  (on and off at once). Set the voices after SN_OPEN.
- **Settings stay** until the next SN_OPEN; a voice's next note uses them. A note off (key 0)
  now starts the voice's release (with release 0, silence at once, as before).
- **Nothing changes for a program that never calls SN_VOICE:** it gets the old 101-cycle
  square loop (8860 samples a second). Once SN_VOICE is called (or a note given voice 3) the
  synth plays: 4785 samples a second on a CoCo 2's DAC, 4566 on the Orchestra-90 (voice 0
  left, 1 right, 2 and the noise both), twice that on a CoCo 3. Interrupts are still off while
  it plays (SN_RUN, SN_PLAY), as before.

## Example: a pulse lead with PWM, a triangle bass, a noise hat

```
        SOUND   SN_OPEN
        ldx     #VW_TRI
        lda     #0              ; voice 0: triangle bass
        ldb     #VS_WAVE
        SOUND   SN_VOICE
        ldx     #3
        lda     #1              ; voice 1: pulse (the default wave), swept
        ldb     #VS_SWEEP
        SOUND   SN_VOICE
        ldx     #$009B          ; attack 0, decay 0, sustain 9, release 11
        lda     #1
        ldb     #VS_ENV
        SOUND   SN_VOICE
        ldx     #$00F6          ; voice 3, the noise: a short tail
        lda     #3
        ldb     #VS_ENV
        SOUND   SN_VOICE
        lda     #1              ; then notes as before
        ldb     #SN_KEY_C4
        SOUND   SN_NOTE
        lda     #3
        ldb     #80             ; a hat
        SOUND   SN_NOTE
        ldd     #8              ; 8 60ths
        SOUND   SN_RUN
```

## Ideas for the apps (yours to decide)

- Music: an instrument per voice (wave, width, sweep, envelope); DeskMate's .SNG has none, so
  a TIGER song format or a settings block may follow (in the system to-do).
- Say & Play's Tune: a sweep on the lead to show it off.
- Games: the noise for hits and explosions.
