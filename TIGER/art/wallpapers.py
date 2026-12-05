#!/usr/bin/env python3
"""wallpapers.py OUTDIR - TIGER's four desk wallpapers (the user, 2026-11-15:
"generate maybe 4 sample pmode 4 color wallpapers: 2 color and 2 b/w").
TIGER's own art, drawn here; nothing copied. Each is a raw PMODE 4 screen:
256 x 192, 32 bytes a row, 6144 bytes, bit 7 the leftmost pixel. The colour
ones use artifact colour as the Kernal's phase 0 has it (pattern 34, $AA:
red; pattern 10, $55: blue): a pixel pair 10 red, 01 blue, 00 black, 11
white. Also writes PNG previews (the colours as a composite CoCo shows them).
"""
import math, os, random, sys
from PIL import Image

W, H = 256, 192
out = sys.argv[1] if __name__ == "__main__" else "."
BLACK, WHITE, RED, BLUE = 0, 3, 2, 1     # a pair's two bits
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

def save(name, bits, colour):
    data = bytearray()
    for y in range(H):
        for xb in range(32):
            v = 0
            for i in range(8):
                v = v << 1 | bits[y][xb * 8 + i]
            data.append(v)
    data += thumb(bits, colour)
    open(os.path.join(out, name + ".scr"), "wb").write(data)
    img = Image.new("RGB", (W * 2, H * 2))
    pal = {0: (0, 0, 0), 3: (255, 255, 230), 2: (230, 110, 40), 1: (60, 120, 255)}
    for y in range(H):
        for x in range(0, W, 2):
            if colour:
                c = pal[bits[y][x] << 1 | bits[y][x + 1]]
                for dx in range(4):
                    img.putpixel((x * 2 + dx, y * 2), c)
                    img.putpixel((x * 2 + dx, y * 2 + 1), c)
            else:
                for k in (0, 1):
                    c = (255, 255, 230) if bits[y][x + k] else (0, 0, 0)
                    for dx in (0, 1):
                        img.putpixel(((x + k) * 2 + dx, y * 2), c)
                        img.putpixel(((x + k) * 2 + dx, y * 2 + 1), c)
    img.save(os.path.join(out, name + ".png"))

def thumb(bits, colour):
    """(0.653; the user, 2026-11-15: a sample in the Display panel) a 64 x 48
    picture, a quarter the size, after the screen (byte 6144 on): in
    BitmapUp's form, runs of 11 rows (88 bytes, $80+88 then the bytes; the
    Kernal's runs are under 92), each byte inverted (BitmapUp's 1 is black).
    Colour: each pixel pair the commonest of its 4 x 4 pairs; black and white:
    each pixel its 4 x 4 pixels' share of white, dithered."""
    t = []
    for y in range(48):
        row = []
        for cx in range(32):
            if colour:
                cnt = {}
                for dy in range(4):
                    for dx in range(4):
                        x = (cx * 4 + dx) * 2
                        c = bits[y * 4 + dy][x] << 1 | bits[y * 4 + dy][x + 1]
                        cnt[c] = cnt.get(c, 0) + 1
                c = max(sorted(cnt), key=lambda k: cnt[k])
                row += [c >> 1 & 1, c & 1]
            else:
                for k in (0, 1):
                    x0 = (cx * 2 + k) * 4
                    v = sum(bits[y * 4 + dy][x0 + dx] for dy in range(4) for dx in range(4))
                    row.append(1 if v > BAYER[y & 3][(cx * 2 + k) & 3] + 0.5 else 0)
        t.append(row)
    raw = bytearray()
    for y in range(48):
        for xb in range(8):
            v = 0
            for i in range(8):
                v = v << 1 | t[y][xb * 8 + i]
            raw.append(v ^ 0xFF)
    pk = bytearray()
    for r0 in range(0, 48, 11):
        chunk = raw[r0 * 8:min(48, r0 + 11) * 8]
        pk.append(0x80 + len(chunk))
        pk += chunk
    assert len(pk) == 389
    return pk

def pairs(cells):
    """cells[y][cx] (128 pairs a row) -> bits"""
    b = []
    for y in range(H):
        row = []
        for cx in range(128):
            c = cells[y][cx]
            row += [c >> 1 & 1, c & 1]
        b.append(row)
    return b

# 1. Ripples (black and white): rings from two centres, dithered, light
def ripples():
    b = []
    for y in range(H):
        row = []
        for x in range(W):
            d1 = math.hypot(x - 70, y - 60)
            d2 = math.hypot(x - 200, y - 150)
            v = (math.sin(d1 / 7) + math.sin(d2 / 9)) / 4 + 0.75   # 0.25..1.25
            row.append(1 if v * 16 > BAYER[y & 3][x & 3] + 2 else 0)
        b.append(row)
    return b

# 2. Horizon (black and white): a grid running to a horizon, a quiet sky
def horizon():
    b = [[1] * W for _ in range(H)]
    hy = 92
    for y in range(H):
        for x in range(W):
            if y < hy:                              # sky: light dots
                if (x * 7 + y * 13) % 97 == 0 or (y % 4 == 0 and x % 8 == 4 and y < 40):
                    b[y][x] = 0
            else:
                d = y - hy + 1
                z = 600.0 / d                       # depth
                gx = (x - 128) * z / 600.0
                on = abs(gx - round(gx / 0.8) * 0.8) < 0.03 * z / 6 + 0.01
                on = on or abs(z - round(z / 6) * 6) < 0.25 * (z / 30 + 0.2)
                b[y][x] = 0 if on else 1
    for x in range(W):
        b[hy][x] = 0
    return b

# 3. Dusk (colour): blue sky to red at the horizon, a white sun, black hills
def dusk():
    cells = [[WHITE] * 128 for _ in range(H)]
    for y in range(H):
        for cx in range(128):
            x = cx * 2
            t = y / 120.0                           # 0 top .. 1 horizon
            hill = 140 + 18 * math.sin(x / 23.0) + 10 * math.sin(x / 9.0 + 1)
            far = 128 + 12 * math.sin(x / 31.0 + 2)
            if y > hill:
                c = BLACK
            elif y > far:
                c = BLUE if (cx + y) % 2 else BLACK
            elif math.hypot(x - 180, y - 105) < 18:
                c = WHITE
            else:
                th = BAYER[y & 3][cx & 3] / 16.0
                c = RED if t > 0.35 + th * 0.6 else BLUE
                if t < 0.25 and th > 0.85 and (cx * 13 + y * 7) % 11 == 0:
                    c = WHITE                       # a star
            cells[y][cx] = c
    return pairs(cells)

# 4. Stripes (colour): a tiger's stripes, red and black on white
def stripes():
    random.seed(7)
    cells = [[WHITE] * 128 for _ in range(H)]
    waves = [(random.uniform(0, 6.28), random.uniform(18, 30), random.uniform(6, 12)) for _ in range(12)]
    for y in range(H):
        for cx in range(128):
            x = cx * 2
            base = RED
            for i, (ph, per, amp) in enumerate(waves):
                cx0 = i * 23 + 6 + amp * math.sin(y / per + ph)
                wdt = 5 + 3 * math.sin(y / 17.0 + i)
                taper = 1 - abs((y - 96) / 110.0) ** 2
                if abs(x - cx0) < wdt * max(0.2, taper):
                    base = BLACK
            if base == RED and (cx + y // 2) % 9 == 0 and y % 3 == 0:
                base = WHITE                        # a little shine
            cells[y][cx] = base
    return pairs(cells)

# 5. Tora (colour; the user, 2026-11-15: "should have added a color picture
# of TORA"): TIGER's cat (oneko's striped tora cat, public domain: art/
# oneko), sitting, four times its size: orange inside, its lines black, on a
# blue night with stars and a white floor
def tora():
    import re
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "oneko")
    def xbm(path):
        t = open(path).read()
        b = [int(x, 16) for x in re.findall(r"0x([0-9a-fA-F]{2})", t)]
        return [[(b[y * 4 + x // 8] >> (x % 8)) & 1 for x in range(32)] for y in range(32)]
    line = xbm(os.path.join(here, "bitmaps-tora", "mati2_tora.xbm"))
    mask = xbm(os.path.join(here, "bitmasks", "mati2_mask.xbm"))
    random.seed(3)
    cells = [[BLUE] * 128 for _ in range(H)]
    for y in range(H):
        for cx in range(128):
            if y >= 170:
                cells[y][cx] = WHITE if y == 170 or (cx + y) % 6 else BLUE
            elif random.random() < 0.006 and y < 120:
                cells[y][cx] = WHITE
    oy, ox = 170 - 128, 64 - 32                 # 32 x 32 at 4 rows, 2 pairs each
    for y in range(32):
        for x in range(32):
            if not mask[y][x] and not line[y][x]:
                continue
            c = BLACK if line[y][x] else RED
            for dy in range(4):
                for dx in range(2):
                    cells[oy + y * 4 + dy][ox + x * 2 + dx] = c
    return pairs(cells)

# 6. Lake (colour; the user, 2026-11-15: "replace it with a nature
# background"): a mountain lake - blue sky and white clouds, snow-capped
# peaks, dark pines on an orange autumn shore, the water mirroring them with
# white ripples. Drawn smooth at four times the size, a pair's colour taken
# at its centre.
def lake():
    from PIL import ImageDraw
    S = 4
    CW, CH = 128 * S, H * S
    B, R, Wt, K = (0, 0, 255), (255, 0, 0), (255, 255, 255), (0, 0, 0)
    im = Image.new("RGB", (CW, CH), B)
    d = ImageDraw.Draw(im)
    # clouds
    for cx, cy, sc in ((90, 70, 1.0), (330, 40, 0.8), (450, 110, 0.7)):
        for dx, dy, r in ((0, 0, 28), (30, -12, 24), (58, 0, 26), (28, 10, 22)):
            r = r * sc
            d.ellipse((cx + dx * sc - r, cy + dy * sc - r, cx + dx * sc + r, cy + dy * sc + r), fill=Wt)
    # the mountains (black here; made blue-grey below), snow on the summits
    peaks = [(-20, 420), (60, 250), (140, 350), (230, 180), (320, 330), (400, 225), (530, 400)]
    d.polygon(peaks + [(530, 440), (-20, 440)], fill=K)
    for x, y in ((60, 250), (230, 180), (400, 225)):
        d.polygon([(x, y), (x - 34, y + 48), (x - 14, y + 40), (x + 2, y + 54), (x + 18, y + 38),
                   (x + 34, y + 48)], fill=Wt)
    # the shore: an orange autumn meadow
    d.rectangle((0, 410, CW, 470), fill=R)
    # pines on it
    import random as _r
    _r.seed(11)
    x = 8
    while x < CW:
        h = _r.randint(70, 120)
        w = h * 0.32
        base = 462 + _r.randint(-4, 4)
        for k in range(3):                      # three tiers
            t = base - h + k * h * 0.3
            d.polygon([(x, t), (x - w * (0.6 + k * 0.2), t + h * 0.42), (x + w * (0.6 + k * 0.2), t + h * 0.42)], fill=(1, 1, 1))
        d.rectangle((x - 3, base - 8, x + 3, base + 4), fill=(1, 1, 1))
        x += _r.randint(34, 64)
    # the lake: the scene mirrored, with ripples
    top = im.crop((0, 0, CW, 470))
    mir = top.transpose(Image.FLIP_TOP_BOTTOM).crop((0, 0, CW, CH - 470))
    im.paste(mir, (0, 470))
    for y in range(478, CH, 9):
        for x0 in range(_r.randint(0, 40), CW, _r.randint(50, 100)):
            d.line((x0, y, x0 + _r.randint(16, 44), y), fill=Wt, width=2)
    d.line((0, 470, CW, 470), fill=Wt, width=3)
    cells = [[BLUE] * 128 for _ in range(H)]
    rev = {B: BLUE, R: RED, Wt: WHITE, K: BLACK}
    for y in range(H):
        for cx in range(128):
            px = im.getpixel((cx * S + S // 2, y * S + S // 2))
            c = rev.get(px)
            if px == (1, 1, 1):
                c = BLACK
            if c is None:
                c = rev[min(rev, key=lambda q: sum((a - b) ** 2 for a, b in zip(q, px)))]
            if px == (1, 1, 1):                 # the pines: solid black
                c = BLACK
            elif c == BLACK:                    # the mountains: blue-grey
                c = BLUE if (cx + y) % 2 == 0 else BLACK
            if y >= 118:                        # the water: lighter
                if c == BLACK and (cx * 3 + y) % 4:
                    c = BLUE
                if c == RED and (cx + y) % 2:
                    c = BLUE
            cells[y][cx] = c
    return pairs(cells)

if __name__ == "__main__":
    os.makedirs(out, exist_ok=True)
    save("wallpaper1-ripples", ripples(), False)
    save("wallpaper2-horizon", horizon(), False)
    save("wallpaper3-dusk", dusk(), True)
    save("wallpaper4-stripes", stripes(), True)
    save("wallpaper5-tora", tora(), True)
    save("wallpaper6-lake", lake(), True)
    print("written to", out)
