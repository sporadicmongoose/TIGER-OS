; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; soundlib.inc - calling TIGER's Sound Library, the sound manager
; (apps/soundlib.asm; 0.599, a manager since 0.605). A program never names
; a sound device: it opens sound, asks what the device can do, and plays
; notes by voice and piano key; the device's driver makes them.
;
; The rule (2026-12-28): THE COMPUTER'S OWN SOUND IS NOT A MUSIC DEVICE, on
; any machine, a Color Computer 3 too. It makes a tone (SN_TONE) and a beep
; (SN_BEEP), as OS-9 has it. Voices, songs and speech need a sound device,
; chosen in Settings > Sound: the Speech/Sound Cartridge (3 voices, noise,
; speech), the Games Master Cartridge (3 voices, noise), the Orchestra-90 (3
; voices, noise, TIGER's own voice; the processor makes its sound, so the
; machine waits). So a program opens sound and looks at SN_OPEN's flags, or
; asks SN_CAPS:
;
;       SOUND SN_OPEN
;       bitb  #SNF_MUSIC
;       beq   nomusic           ; "This needs a sound device."
;
; A call the device can't do returns carry set, X = NO_SOUND_DEV (the
; computer's own sound) or DEV_NOT_FOUND (a sound device without it);
; ErrorBox has the words for both. A song with more voices than the device
; has loses its highest ones. An as-needed library, as the Font Library:
; loaded the first time it is called, let go at EnterDeskTop.
;
;   SOUND SN_OPEN       (the macro: JSR IOCall / FCB n)
;
;   SN_OPEN   a sound device found and opened: A = its voices, B = what it
;             can do (SNF_ bits). With no sound device: the computer's own
;             sound, A = 0, B = SNF_TONE.
;   SN_CAPS   (2026-12-28) X = SC_SIZE bytes of the program's: filled with
;             what the device in use is and can do (SC_ below). Opens it, if
;             it isn't.
;   SN_TONE   (2026-12-28) on every device, the computer's own too: A = the
;             pitch (a piano key, 1-88), B = the volume (0-63), X = 60ths (up
;             to 255). It returns when the tone has ended. On the
;             computer's own sound the pointer and the tasks rest
;             meanwhile; the clock keeps time. A sound device plays it on voice 0, at
;             its own volume.
;   SN_BEEP   (2026-12-28) a short beep, on every machine: it returns at
;             once and the program goes on (the frame's interrupt makes it).
;             Bell (the Toolkit's) is the same beep.
;   SN_CLOSE  all quiet, the CoCo's sound back as it was
;   SN_SAY    r0 = text (ASCII, 0 at the end): spoken (SNF_SPEECH devices). On TIGER's own voice a key or a button
;             pressed (not one held at the start) stops it.
;   SN_NOTE   A = voice (0 up), B = piano key (1 = A0, 40 = middle C, 88 =
;             C8; 0 = off). On a device that makes its sound in software the
;             note is heard during SN_RUN or SN_PLAY only.
;   SN_QUIET  every voice off
;   SN_STAT   A = status: bit 0 set while it speaks, bit 1 while a
;             background song plays (SN_BGPLAY); 0 with no sound device
;   SN_RUN    D = 60ths of a second: the notes set sound that long. Carry
;             set: a key or a button pressed (not one already held at the
;             start) ended it early.
;   SN_SONG   X = a DeskMate song in memory (.SNG, docs/deskmate-sng.md), D =
;             its length: carry set if it is not one. Else A = its tempo
;             (quarter notes a minute), B = its voices, X = its title, Y = its
;             composer (each 0 at the end, in the song).
;   SN_PLAY   X = a DeskMate song, D = its length, Y = the tempo as 64ths of
;             the song's own (64 as written, 32 half as fast, 128 twice):
;             played, repeats, endings and tempo changes as written, until it
;             ends or a key or a button is pressed (carry set; the press is
;             used up). Carry set and X = DEV_NOT_FOUND if not a song.
;   SN_BGPLAY (2026-12-20) as SN_PLAY, but it returns at once: the song
;             plays in the background while the program runs, until it
;             ends or SN_QUIET (SN_STAT bit 1 meanwhile). Keep the song in
;             memory until then. Devices with SNF_BGSONG only (none
;             yet); else carry set.
;             SN_PLAY or SN_CLOSE stop it too.
;   SN_PREP   (0.619) speech made ready ahead: on a device that speaks in
;             TIGER's own voice, the Speech Library read and its tables
;             made now (a program that speaks calls it when it opens; the
;             first SN_SAY then waits for nothing). Carry set: not read.
;   SN_VOICE  (0.679) a voice's sound, on a device with SNF_SYNTH (the
;             Orchestra-90; else carry set): A = voice (0-2; 3 the noise, its pitch the
;             piano key SN_NOTE gives voice 3), B = the setting, X = its
;             value (the low byte, but VS_ENV):
;               VS_WAVE   VW_PULSE, VW_SAW or VW_TRI (voices 0-2)
;               VS_WIDTH  the pulse's width, 1-255 of 256 (128: a square)
;               VS_SWEEP  the width's change each 60th, signed (0: none),
;                         turning back at 16 and 240: pulse width modulation
;               VS_ENV    X = $ADSR: attack, decay, sustain, release, a
;                         nibble each (rates 0 at once .. 15 slowest, about
;                         4 seconds; sustain 0-15 a level)
;               VS_VOL    0-15
;             A voice set so plays its next note that way; SN_OPEN sets
;             every voice back: a square (a pulse 128 wide), volume 15, at
;             once on and off ($00F0), the sound of before. Once SN_VOICE
;             is called (or a note given voice 3) the device's synth plays
;             (4566 samples a second on a CoCo 2 against the squares'
;             8860; twice that on a CoCo 3).
;   SN_VOLUME (2026-12-30) the master volume, over everything TIGER plays, and
;             mute. A = 0-63: the volume set (0 silent; a mute stays); or
;               SNV_MUTE   muted, the volume kept
;               SNV_SOUND  sounding again
;               SNV_FLIP   the one or the other
;               SNV_ASK    nothing changed
;             -> A = the volume (0-63), B = 1 muted, 0 not. No sound device is
;             opened for it. Notes sounding on a chip follow at once; on the
;             Orchestra-90 the next SN_RUN or SN_PLAY does. Songs and tones
;             keep their time while silent; a beep or speech is left out (they
;             know only on and off; so does speech at every volume above 0).
;             SN_REG writes the chip as it is told. It is the user's: a
;             program that wants to be quiet plays quietly. It holds until
;             power-off; Settings > Sound keeps it.
;   SN_REG    the Speech/Sound Cartridge only: A = an AY-3-8913 register
;             (0-13), B = its value (else carry set, X = DEV_NOT_FOUND)
;----------------------------------------------------------------------
SN_OPEN         equ     $C0
SN_CLOSE        equ     $C3
SN_SAY          equ     $C6
SN_NOTE         equ     $C9
SN_QUIET        equ     $CC
SN_STAT         equ     $CF
SN_RUN          equ     $D2
SN_SONG         equ     $D5
SN_PLAY         equ     $D8
SN_REG          equ     $DB
SN_VOICE        equ     $E1             ; (0.679) a voice's wave, width,
                                        ;   sweep, envelope, volume
SN_AMBIENT      equ     $E4             ; (0.701) X = up to 8 counts of 60ths
                                        ;   (0 after the last; X = 0: off): the
                                        ;   single-bit sound clicks as each runs
                                        ;   out, in the 60 Hz interrupt, under
                                        ;   everything; stopped at EnterDeskTop
SN_BGPLAY       equ     $E7             ; (2026-12-20) a song in the background
SN_TONE         equ     $EA             ; (2026-12-28) a tone, on any device
SN_BEEP         equ     $ED             ; (2026-12-28) a beep, no waiting
SN_CAPS         equ     $F0             ; (2026-12-28) what the device can do
SN_VOLUME       equ     $F3             ; (2026-12-30) the master volume, mute
SN_PREP         equ     $DE             ; (0.619) speech made ready ahead (TIGER's
                                        ;   own voice read from disk now, not at
                                        ;   the first SN_SAY); nothing for a
                                        ;   device with its own voice

SNF_SPEECH      equ     %00000001       ; it speaks (SN_SAY)
SNF_NOISE       equ     %00000010       ; it has a noise generator
SNF_BACKGND     equ     %00000100       ; it plays while the program runs
SNF_SOFT        equ     %00001000       ; sound made in software: heard only
                                        ;   in SN_RUN and SN_PLAY
SNF_BGSONG      equ     %00100000       ; (2026-12-20) SN_BGPLAY: songs in the
                                        ;   background
SNF_MUSIC       equ     %01000000       ; (2026-12-28) voices and songs: SN_NOTE,
                                        ;   SN_RUN, SN_PLAY
SNF_TONE        equ     %10000000       ; (2026-12-28) SN_TONE (every device)
SNF_SYNTH       equ     %00010000       ; (0.679) SN_VOICE works; voice 3 is
                                        ;   a pitched noise

SC_DEV          equ     0               ; SN_CAPS: the device's number (Settings >
                                        ;   Sound's: 1 the Speech/Sound Cartridge,
                                        ;   2 the Orchestra-90, 3 the Games Master
                                        ;   Cartridge, 4 the computer's own)
SC_KIND         equ     1               ; SC_BUILTIN, SC_CHIP or SC_BOARD
SC_VOICES       equ     2               ; its voices (0: none, a tone only)
SC_FLAGS        equ     3               ; what it can do (SNF_)
SC_LOW          equ     4               ; its lowest piano key (lower ones sound
SC_HIGH         equ     5               ;   an octave or two up), its highest
SC_NAME         equ     6               ; its name, 0 at the end (up to 17)
SC_VOL          equ     23              ; (2026-12-30) the steps SN_VOLUME has on
                                        ;   it, silence not counted: 16, or
                                        ;   11 on the Speech/Sound Cartridge
SC_SIZE         equ     24
SNV_MUTE        equ     $80             ; SN_VOLUME: muted, the volume kept
SNV_SOUND       equ     $81             ;   sounding again
SNV_FLIP        equ     $82             ;   the one or the other
SNV_ASK         equ     $FF             ;   only asked
SC_BUILTIN      equ     0               ; the computer's own sound
SC_CHIP         equ     1               ; a sound chip: it plays by itself
SC_BOARD        equ     2               ; a DAC: the processor makes the sound

VS_WAVE         equ     0               ; SN_VOICE's settings
VS_WIDTH        equ     1
VS_SWEEP        equ     2
VS_ENV          equ     3
VS_VOL          equ     4
VW_PULSE        equ     0               ; VS_WAVE's waves
VW_SAW          equ     1
VW_TRI          equ     2

SN_KEY_C4       equ     40              ; middle C
SN_TEMPO1       equ     64              ; SN_PLAY: the song's own tempo

SOUND           macro
                jsr     IOCall
                fcb     \1
                endm
