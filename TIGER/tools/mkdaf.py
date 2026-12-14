#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkdaf.py - Daggorath Audio Format (.DAF) generator & demo song builder.

Format (DAF1):
  0..3     "DAF1"
  4..27    title (24 bytes, NUL-terminated)
  28..51   composer (24 bytes, NUL-terminated)
  52       num_channels (4)
  53       initial_tempo (BPM, default 125)
  54       initial_speed (ticks/row at 60Hz, e.g. 6)
  55       num_patterns (1..16)
  56       song_length (1..64)
  57       loop_pos (0..63 or 0xFF = no loop)
  58       num_instruments (1..15)
  59       rows_per_pattern (32)
  60..123  order_list[64]
  124..    instruments[num_instruments] * 8 bytes:
             wave_id (0=Sine,1=Tri,2=Saw,3=Sqr,4=P25,5=P12,6=Org,7=Noise)
             attack  (vol step/tick, 1..63)
             decay   (vol step/tick, 1..63)
             sustain (vol level, 0..63)
             release (vol step/tick, 1..63)
             vib_depth (0..15)
             vib_speed (0..15)
             flags   (bit0=drum pitch sweep down)
  ...      patterns[num_patterns] * (rows_per_pattern * 4 * 3 bytes):
             note (0=empty, 1..72=C-1..B-6, 0xFE=note off)
             (inst<<4) | fx_type
             fx_param
"""
import os
import struct
import sys

NOTE_NAMES = ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"]

WAVE_SINE = 0
WAVE_TRI = 1
WAVE_SAW = 2
WAVE_SQR = 3
WAVE_P25 = 4
WAVE_P12 = 5
WAVE_ORG = 6
WAVE_NOISE = 7

FX_NONE = 0
FX_ARP = 0      # 0xy when param != 0
FX_SLIDE_UP = 1
FX_SLIDE_DN = 2
FX_VIB = 4
FX_VOL = 0xC
FX_BREAK = 0xD
FX_SPEED = 0xF


def note(name):
    """Convert 'C-4', 'F#3', '===' (off), or '---' (empty) to DAF note byte."""
    if not name or name == "---":
        return 0
    if name == "===":
        return 0xFE
    n = name[:2].upper()
    octv = int(name[2])
    idx = NOTE_NAMES.index(n)
    val = (octv - 1) * 12 + idx + 1
    if not (1 <= val <= 72):
        raise ValueError(f"Note out of range (C-1..B-6): {name}")
    return val


def pack_daf(title, composer, speed, tempo, order, loop_pos, instruments, patterns, rows=32):
    out = bytearray()
    out += b"DAF1"
    out += title.encode("ascii", "replace")[:23].ljust(24, b"\x00")
    out += composer.encode("ascii", "replace")[:23].ljust(24, b"\x00")
    out += struct.pack(
        "BBBBBBBB",
        4,
        tempo & 0xFF,
        speed & 0xFF,
        len(patterns),
        len(order),
        loop_pos & 0xFF,
        len(instruments),
        rows,
    )
    ord_buf = (list(order) + [0] * 64)[:64]
    out += bytes(ord_buf)
    for inst in instruments:
        out += struct.pack("BBBBBBBB", *inst)
    for pat in patterns:
        for r in range(rows):
            row = pat[r] if r < len(pat) else [None, None, None, None]
            for ch in range(4):
                cell = row[ch] if ch < len(row) and row[ch] is not None else (0, 0, 0, 0)
                n_val = note(cell[0]) if isinstance(cell[0], str) else cell[0]
                inst_id = cell[1] & 0x0F
                fx = cell[2] & 0x0F
                param = cell[3] & 0xFF
                out += struct.pack("BBB", n_val, (inst_id << 4) | fx, param)
    return bytes(out)


def empty_pat(rows=32):
    return [[None, None, None, None] for _ in range(rows)]


def build_daggorath():
    """'Descent into Daggorath' - eerie dungeon theme with heartbeat bass & synth drums."""
    instruments = [
        # (wave, atk, dec, sus, rel, vib_d, vib_s, flags)
        (WAVE_ORG,   32, 3, 38, 4, 2, 4, 0),   # 1: Hollow Dungeon Organ
        (WAVE_TRI,   63, 4, 44, 6, 0, 0, 0),   # 2: Deep Triangle Bass
        (WAVE_P25,   40, 6, 26, 8, 0, 0, 0),   # 3: Torchlight Arp
        (WAVE_NOISE, 63, 18, 0, 12, 0, 0, 1),  # 4: Kick / Thud (drum sweep)
        (WAVE_NOISE, 63, 14, 0, 10, 0, 0, 0),  # 5: Snare / Hat
        (WAVE_SAW,   24, 5, 36, 5, 3, 5, 0),   # 6: Brass Lead
    ]

    # Pattern 0: Heartbeat Intro & Eerie Organ
    p0 = empty_pat()
    bass0 = [
        (0, "D-2"), (4, "D-2"), (8, "D-2"), (12, "D-2"),
        (16, "C-2"), (20, "C-2"), (24, "A#1"), (28, "A-1"),
    ]
    for r, n in bass0:
        p0[r][1] = (n, 2, 0, 0)
        p0[r + 2][1] = ("===", 0, 0, 0)
    # Heartbeat kick on 0,2, 8,10, 16,18, 24,26
    for r in (0, 2, 8, 10, 16, 18, 24, 26):
        p0[r][3] = ("C-3", 4, 0, 0)
    for r in (4, 12, 20, 28):
        p0[r][3] = ("G-5", 5, 0, 0)
    # Organ melody
    mel0 = [
        (0, "D-4"), (6, "F-4"), (8, "A-4"), (14, "G-4"),
        (16, "E-4"), (22, "C-4"), (24, "D-4"), (30, "==="),
    ]
    for r, n in mel0:
        p0[r][0] = (n, 1 if n != "===" else 0, 0, 0)
    # Torchlight arpeggio
    for r in range(0, 32, 4):
        chd = "D-3" if r < 16 else ("C-3" if r < 24 else "A#2")
        arp = 0x37 if r < 16 else (0x47 if r < 24 else 0x47)
        p0[r][2] = (chd, 3, FX_ARP, arp)

    # Pattern 1: Rising Tension
    p1 = empty_pat()
    for r in range(0, 32, 2):
        bn = "D-2" if r < 8 else ("F-2" if r < 16 else ("G-2" if r < 24 else "A-2"))
        p1[r][1] = (bn, 2, 0, 0)
    for r in range(0, 32, 4):
        p1[r][3] = ("C-3", 4, 0, 0)
        p1[r + 2][3] = ("A-5", 5, 0, 0)
    mel1 = [
        (0, "A-4"), (4, "A#4"), (8, "C-5"), (12, "A-4"),
        (16, "G-4"), (20, "F-4"), (24, "E-4"), (28, "C#4"),
    ]
    for r, n in mel1:
        p1[r][0] = (n, 6, 0, 0)
    for r in range(0, 32, 4):
        arp_n = "D-3" if r < 16 else "A-2"
        p1[r][2] = (arp_n, 3, FX_ARP, 0x37)

    # Pattern 2: Climax / Boss Encounter
    p2 = empty_pat()
    mel2 = [
        (0, "D-5"), (3, "C-5"), (6, "A#4"), (8, "A-4"),
        (12, "G-4"), (16, "F-4"), (20, "G-4"), (24, "A-4"), (28, "E-4"),
    ]
    for r, n in mel2:
        p2[r][0] = (n, 6, 0, 0)
    for r in range(0, 32, 2):
        bn = "D-2" if (r // 2) % 2 == 0 else "D-3"
        if r >= 16:
            bn = "A#1" if (r // 2) % 2 == 0 else "A#2"
        if r >= 24:
            bn = "A-1" if (r // 2) % 2 == 0 else "A-2"
        p2[r][1] = (bn, 2, 0, 0)
    for r in range(0, 32, 2):
        if r % 4 == 0:
            p2[r][3] = ("C-3", 4, 0, 0)
        else:
            p2[r][3] = ("G-5", 5, 0, 0)
    for r in range(0, 32, 4):
        p2[r][2] = ("D-3" if r < 16 else "A-2", 3, FX_ARP, 0x37)

    return pack_daf(
        "Descent into Daggorath",
        "TIGER / DAF Engine",
        speed=7,
        tempo=120,
        order=[0, 0, 1, 2],
        loop_pos=0,
        instruments=instruments,
        patterns=[p0, p1, p2],
    )


def build_invention():
    """Polyphonic 3-voice + bass Bach-style Invention."""
    instruments = [
        (WAVE_P12, 63, 5, 28, 8, 0, 0, 0),   # 1: Harpsichord
        (WAVE_ORG, 48, 3, 40, 6, 1, 4, 0),   # 2: Chamber Organ
        (WAVE_TRI, 63, 4, 42, 6, 0, 0, 0),   # 3: Cello Bass
    ]
    p0 = empty_pat()
    v0 = [
        (0, "C-4"), (2, "D-4"), (4, "E-4"), (6, "F-4"),
        (8, "D-4"), (10, "E-4"), (12, "C-4"), (16, "G-4"),
        (18, "C-5"), (20, "B-4"), (22, "C-5"), (24, "A-4"),
        (26, "G-4"), (28, "F-4"), (30, "E-4"),
    ]
    v1 = [
        (8, "C-3"), (10, "D-3"), (12, "E-3"), (14, "F-3"),
        (16, "D-3"), (18, "E-3"), (20, "C-3"), (24, "G-3"),
        (26, "F-3"), (28, "E-3"), (30, "D-3"),
    ]
    v2 = [
        (0, "C-2"), (8, "G-2"), (16, "C-2"), (24, "G-2"),
    ]
    for r, n in v0:
        p0[r][0] = (n, 1, 0, 0)
    for r, n in v1:
        p0[r][1] = (n, 2, 0, 0)
    for r, n in v2:
        p0[r][2] = (n, 3, 0, 0)

    p1 = empty_pat()
    v0b = [
        (0, "D-4"), (2, "E-4"), (4, "F-4"), (6, "G-4"),
        (8, "E-4"), (10, "F-4"), (12, "D-4"), (16, "G-4"),
        (20, "F-4"), (24, "E-4"), (28, "D-4"),
    ]
    v1b = [
        (0, "G-3"), (4, "A-3"), (8, "B-3"), (12, "G-3"),
        (16, "C-4"), (20, "A-3"), (24, "G-3"), (28, "G-3"),
    ]
    v2b = [
        (0, "G-2"), (8, "G-1"), (16, "C-2"), (24, "G-1"),
    ]
    for r, n in v0b:
        p1[r][0] = (n, 1, 0, 0)
    for r, n in v1b:
        p1[r][1] = (n, 2, 0, 0)
    for r, n in v2b:
        p1[r][2] = (n, 3, 0, 0)

    return pack_daf(
        "Two-Part Invention",
        "J.S. Bach (arr. DAF)",
        speed=6,
        tempo=125,
        order=[0, 1],
        loop_pos=0,
        instruments=instruments,
        patterns=[p0, p1],
    )


def build_starfight():
    """Fast arcade chiptune with arpeggios and punchy synth drums."""
    instruments = [
        (WAVE_SAW,   63, 4, 34, 8, 2, 6, 0),   # 1: Synth Lead
        (WAVE_SQR,   63, 6, 30, 8, 0, 0, 0),   # 2: Bassline
        (WAVE_P25,   63, 8, 24, 6, 0, 0, 0),   # 3: Arp Chord
        (WAVE_NOISE, 63, 20, 0, 12, 0, 0, 1),  # 4: Kick
        (WAVE_NOISE, 63, 14, 0, 10, 0, 0, 0),  # 5: Snare
    ]
    p0 = empty_pat()
    lead = [
        (0, "E-4"), (2, "G-4"), (4, "A-4"), (6, "B-4"),
        (8, "E-5"), (12, "D-5"), (14, "B-4"),
        (16, "C-5"), (18, "B-4"), (20, "A-4"), (22, "G-4"),
        (24, "A-4"), (28, "B-4"),
    ]
    for r, n in lead:
        p0[r][0] = (n, 1, 0, 0)
    for r in range(0, 32, 2):
        bn = "E-2" if r < 16 else ("C-2" if r < 24 else "D-2")
        if (r // 2) % 2 == 1:
            bn = bn[0:2] + str(int(bn[2]) + 1)
        p0[r][1] = (bn, 2, 0, 0)
    for r in range(0, 32, 8):
        cn = "E-3" if r < 16 else ("C-3" if r < 24 else "D-3")
        arp = 0x37 if r < 16 else 0x47
        p0[r][2] = (cn, 3, FX_ARP, arp)
    for r in range(0, 32, 2):
        if r % 4 == 0:
            p0[r][3] = ("C-3", 4, 0, 0)
        elif r % 4 == 2:
            p0[r][3] = ("G-5", 5, 0, 0)

    return pack_daf(
        "Starfighter Overdrive",
        "TIGER Chiptune",
        speed=5,
        tempo=140,
        order=[0],
        loop_pos=0,
        instruments=instruments,
        patterns=[p0],
    )


def main():
    if len(sys.argv) < 2:
        print("Usage: mkdaf.py OUT_DIR")
        sys.exit(1)
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    songs = {
        "DAGGORAT.DAF": build_daggorath(),
        "INVENTIO.DAF": build_invention(),
        "STARFGHT.DAF": build_starfight(),
    }
    for name, data in songs.items():
        path = os.path.join(out_dir, name)
        with open(path, "wb") as f:
            f.write(data)
        print(f"wrote {path} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
