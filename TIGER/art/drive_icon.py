#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""The deskTop's drive icon, 24x21, drawn in the style of Apple II GEOS's
(2026-11-01: the drives should resemble the Apple II ones): a
drive face with a clipped corner, the hub and the door slot. The selected
form is the shape filled black with the details white. Writes the two
bitmaps as BitmapUp literal data to apps/desktop/dtdrive.inc."""
def _canvas():
    return [["."] * 24 for _ in range(21)]

def _outline(c):
    """the disk's outline (0.534: TIGER's look): 23 x 20, its top right
    corner clipped, the other corners rounded; the shadow is added after"""
    for x in range(2, 19):
        c[0][x] = "#"
    c[1][1] = "#"
    for k in range(1, 4):
        c[k][18 + k] = "#"
    for y in range(2, 18):
        c[y][0] = "#"
    for y in range(4, 18):
        c[y][22] = "#"
    c[18][1] = c[18][21] = "#"
    for x in range(2, 21):
        c[19][x] = "#"

def shadow(rows):
    """TIGER's shadow: the shape moved 2 right and 2 down, dithered (0.610;
    2026-11-13; the
    shapes are a dot smaller to leave it room)"""
    c = [list(r) for r in rows]
    W, H = 24, 21
    ext = [[False] * W for _ in range(H)]
    todo = [(x, y) for x in range(W) for y in (0, H - 1)] + [(x, y) for y in range(H) for x in (0, W - 1)]
    while todo:
        x, y = todo.pop()
        if 0 <= x < W and 0 <= y < H and not ext[y][x] and rows[y][x] == ".":
            ext[y][x] = True
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    for y in range(2, H):
        for x in range(2, W):
            if ext[y][x] and (x + y) % 2 == 0 and (not ext[y - 1][x - 1] or not ext[y - 2][x - 2]):
                c[y][x] = "#"
    return ["".join(r) for r in c]

def _circle(c, cx, cy, r):
    import math
    for a in range(0, 360, 4):
        x = round(cx + r * math.cos(math.radians(a)))
        y = round(cy + r * math.sin(math.radians(a)))
        c[y][x] = "#"

def _disk525():
    """a 5 1/4" floppy at 1 px (2026-11-02: the drive icons in the
    detailed 1-px style too): label with two lines of writing, the hub
    hole and its ring, the index hole, the head slot below, and the
    write-protect notch in the right edge"""
    c = _canvas()
    _outline(c)
    for x in range(3, 15):                       # the label
        c[2][x] = c[6][x] = "#"
    for y in range(2, 7):
        c[y][3] = c[y][14] = "#"
    for x in (5, 6, 7, 9, 10, 11, 12):
        c[4][x] = "#"
    _circle(c, 11, 11, 3)                        # the hub
    _circle(c, 11, 11, 1)
    c[11][17] = c[12][17] = "#"                  # the index hole
    for y in range(16, 19):                      # the head slot
        c[y][10] = c[y][12] = "#"
    c[16][11] = "#"
    for x in range(20, 23):                      # the write-protect notch
        c[7][x] = c[9][x] = "#"
    c[8][20] = "#"
    c[8][21] = c[8][22] = "."
    return ["".join(r) for r in c]

ART = _disk525()
assert len(ART) == 21 and all(len(r) == 24 for r in ART)

def selected(rows):
    """the current drive: the shape filled black, its outline black, the
    details inside white (0.534: by the outline's shape, not row by row)"""
    o = _canvas()
    _outline(o)
    W, H = 24, 21
    ext = [[False] * W for _ in range(H)]
    todo = [(x, y) for x in range(W) for y in (0, H - 1)] + [(x, y) for y in range(H) for x in (0, W - 1)]
    while todo:
        x, y = todo.pop()
        if 0 <= x < W and 0 <= y < H and not ext[y][x] and o[y][x] == ".":
            ext[y][x] = True
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    res = []
    for y in range(H):
        r = ""
        for x in range(W):
            if ext[y][x]:
                r += rows[y][x]
            elif o[y][x] == "#":
                r += "#"
            else:
                r += "." if rows[y][x] == "#" else "#"
        res.append(r)
    return res

def emit(name, rows, comment):
    data = []
    for r in rows:
        v = int(r.replace('#', '1').replace('.', '0'), 2)
        data += [(v >> 16) & 255, (v >> 8) & 255, v & 255]
    out = [name, "; " + comment, "                fcb     $80+%d" % len(data)]
    for i, r in enumerate(rows):
        out.append("                fcb     $%02X,$%02X,$%02X  ; %s" % (*data[i * 3:i * 3 + 3], r))
    return "\n".join(out) + "\n"

# a 3 1/2" drive (DRV_DS80; 2026-11-01: a 3 1/2" floppy for those,
# the 5 1/4" one above for the rest): the same outline and clipped corner,
# the metal shutter with its window at the top, the label below
def _disk35():
    c = _canvas()
    _outline(c)
    for x in range(4, 16):                       # the metal shutter
        c[1][x] = c[7][x] = "#"
    for y in range(1, 8):
        c[y][4] = c[y][15] = "#"
    for y in range(2, 7):                        # its window
        for x in (10, 11, 12):
            c[y][x] = "#"
    for x in range(3, 20):                       # the label
        c[10][x] = "#"
    for y in range(10, 19):
        c[y][3] = c[y][19] = "#"
    for x in range(6, 17):                       # writing on it
        c[13][x] = "#"
    for x in range(6, 14):
        c[15][x] = "#"
    c[17][1] = c[17][2] = c[16][1] = c[16][2] = "#"   # the write-protect slider
    return ["".join(r) for r in c]

ART35 = _disk35()

# a hard drive (0.546; 2026-11-09):
# a flat drive case seen from above and in front, the top's edge, the
# front panel's slot and vents, and its busy light
def _hdd():
    c = _canvas()
    T, B = 4, 17                                 # a drive case, front on:
    for x in range(2, 20):                       #   rounded corners
        c[T][x] = c[B][x] = "#"
    c[T + 1][1] = c[T + 1][20] = c[B - 1][1] = c[B - 1][20] = "#"
    for y in range(T + 2, B - 1):
        c[y][0] = c[y][21] = "#"
    for x in range(2, 20):                       # the top plate's edge
        c[T + 4][x] = "#"
    for x in (4, 6, 8, 10, 12, 14, 16):          # its screws and ribs
        c[T + 2][x] = "#"
    for x in range(3, 12):                       # the front: a slot
        c[T + 7][x] = "#"
    for x in range(3, 9):                        # the vents
        c[T + 9][x] = c[T + 11][x] = "#"
    for x in (15, 16, 17):                       # the busy light
        c[T + 9][x] = c[T + 10][x] = "#"
    return ["".join(r) for r in c]

ARTHD = _hdd()

# the floppy disks again, redrawn (TIGER 0.610; 2026-11-13): each its own shape
# (the 5 1/4" square, the 3 1/2" with its clipped corner)
def _box(c, x0, y0, x1, y1, fill=None):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if y in (y0, y1) or x in (x0, x1):
                c[y][x] = "#"
            elif fill is not None:
                c[y][x] = fill

def _disk525n():
    """a 5 1/4" floppy: square, the label at its top left, the hub hole and
    its ring, the index hole, the head slot below, the write-protect notch
    in its right edge"""
    c = _canvas()
    _box(c, 0, 0, 20, 18)
    for x, y in ((0, 0), (20, 0), (0, 18), (20, 18)):
        c[y][x] = "."
    _box(c, 2, 2, 13, 6)                         # the label, written on
    for x in (4, 5, 6, 8, 9, 10, 11):
        c[4][x] = "#"
    _circle(c, 10, 10, 3)                        # the hub
    c[10][10] = "#"
    c[9][16] = c[10][16] = "#"                   # the index hole
    _box(c, 9, 14, 11, 17)                       # the head slot
    c[17][10] = "#"
    for x in (18, 19, 20):                       # the write-protect notch
        c[7][x] = c[9][x] = "#"
    c[8][18] = "#"
    c[8][19] = c[8][20] = "."
    return ["".join(r) for r in c]

def _outline35(c):
    """the 3 1/2" disk's outline: its top right corner clipped"""
    for x in range(2, 18):
        c[0][x] = "#"
    c[1][1] = "#"
    for k in range(1, 5):
        c[k][17 + k] = "#"
    for y in range(2, 17):
        c[y][0] = "#"
    for y in range(5, 17):
        c[y][21] = "#"
    c[17][1] = c[17][20] = "#"
    for x in range(2, 20):
        c[18][x] = "#"

def _disk35n():
    """a 3 1/2" floppy: its top right corner clipped, the metal shutter at
    the top with the disk showing through its window, the label below"""
    c = _canvas()
    _outline35(c)
    _box(c, 5, 0, 15, 8)                         # the shutter
    for y in range(2, 7):                        # its window
        for x in (10, 11, 12):
            c[y][x] = "#"
    _box(c, 3, 10, 18, 18)                       # the label
    for x in range(6, 16):                       # writing on it
        c[13][x] = "#"
    for x in range(6, 12):
        c[15][x] = "#"
    return ["".join(r) for r in c]

ART = _disk525n()
ART35 = _disk35n()

def selected_any(rows):
    """the current drive for any shape: inside filled black, the details
    white, the edge kept black"""
    W, H = 24, 21
    ext = [[False] * W for _ in range(H)]
    todo = [(x, y) for x in range(W) for y in (0, H - 1)] + [(x, y) for y in range(H) for x in (0, W - 1)]
    while todo:
        x, y = todo.pop()
        if 0 <= x < W and 0 <= y < H and not ext[y][x] and rows[y][x] == ".":
            ext[y][x] = True
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    res = []
    for y in range(H):
        r = ""
        for x in range(W):
            edge = any(not (0 <= x + dx < W and 0 <= y + dy < H) or ext[y + dy][x + dx]
                       for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if ext[y][x]:
                r += "."
            elif edge:
                r += "#"
            else:
                r += "." if rows[y][x] == "#" else "#"
        res.append(r)
    return res

# (2026-12-22) the Look Book's drives, as its deskTop shows them: no shadow
import os as _os, sys as _sys                             # noqa: E402
_sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import lookbook_icons as _lb                              # noqa: E402
ART, ART35, ARTHD = _lb.drives()
selhd, sel, sel35 = ARTHD, ART, ART35       # (the Look Book marks the chosen
                                            #   drive by its name's pill alone)
open("apps/desktop/dtdrive.inc", "w").write(
    "; SPDX-FileCopyrightText: 2026 The TIGER contributors\n; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception\n; generated by art/drive_icon.py: 24x21 drive icons (3 bytes x 21 rows)\n"
    + emit("dt_ic_drive", ART, "a 5 1/4\" drive")
    + emit("dt_ic_drive_sel", sel, "the current drive: filled, details white")
    + emit("dt_ic_d35", ART35, "a 3 1/2\" drive (80 tracks)")
    + emit("dt_ic_d35_sel", sel35, "the current 3 1/2\" drive")
    + emit("dt_ic_hdd", ARTHD, "a hard drive (IDE)")
    + emit("dt_ic_hdd_sel", selhd, "the current hard drive"))
print("\n".join(a + "   " + b + "   " + c + "   " + d + "   " + e + "   " + f for a, b, c, d, e, f in zip(ART, sel, ART35, sel35, ARTHD, selhd)))
