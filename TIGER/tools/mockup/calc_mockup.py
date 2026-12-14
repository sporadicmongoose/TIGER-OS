# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
import sys
sys.argv = ["mock2.py", "/dev/null", "../tk/g8.png"]
src = open("mock2.py").read()
src = src[:src.index("panels = []")]
exec(src)
from PIL import Image, ImageDraw

s, _ = base()
# the Calculator: a titled window like the deskTop's, keys as buttons
l, t = 68, 30
r, b = l + 117, t + 113
inside = s.rbox(l, t, r, b)
for y in range(t, t + 11):
    for x in range(l, r + 1):
        if inside(x, y):
            s.put(x, y)
s.text((l + r - s.tw("Calculator")) // 2, t + 2, "Calculator", v=0)
cx0, cy0 = r - 11, t + 1
s.rbox(cx0, cy0, cx0 + 8, cy0 + 8, rad=1, shadow=0)
for k in range(5):
    s.put(cx0 + 2 + k, cy0 + 2 + k); s.put(cx0 + 6 - k, cy0 + 2 + k)
# the display: an inset box, the number right-aligned, the mode at the left
s.rbox(l + 5, t + 15, r - 5, t + 29, rad=1, shadow=0)
for x in range(l + 6, r - 5):
    s.put(x, t + 16)
num = "1234.5"
s.text(r - 8 - s.tw(num, bold=True), t + 19, num, bold=True)
s.text(l + 8, t + 19, "DEC")
keys = [["CLR", "CE", "+/-", "%", chr(130)],
        ["7", "8", "9", "1/x", chr(129)],
        ["4", "5", "6", "x" + chr(131), "-"],
        ["1", "2", "3", chr(132), "+"],
        ["0", None, ".", "PRG", "="]]
kw, kh, gx, gy = 20, 13, 22, 16
for row, ks in enumerate(keys):
    for col, k in enumerate(ks):
        if k is None:
            continue
        x0 = l + 5 + col * gx
        y0 = t + 34 + row * gy
        w = kw + (gx if k == "0" else 0)
        s.rbox(x0, y0, x0 + w - 1, y0 + kh - 1, rad=2, shadow=1)
        if k == "=":
            s.rbox(x0 + 1, y0 + 1, x0 + w - 2, y0 + kh - 2, rad=1, shadow=0)
        s.text(x0 + (w - s.tw(k)) // 2, y0 + 3, k)
cost_b = cost(l, t, r, b)
S = 3
im = s.image().resize((256 * S, 192 * S), Image.NEAREST)
sheet = Image.new("RGB", (256 * S + 40, 192 * S + 50), (40, 40, 40))
sheet.paste(im, (20, 36))
ImageDraw.Draw(sheet).text((20, 12), "Calculator %d x %d: %d bytes of 3,072 (fits the save-under area)" % (r - l + 1, b - t + 1, cost_b), fill=(230, 230, 230))
sheet.save("calc.png")
print(cost_b)
