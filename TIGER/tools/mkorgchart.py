#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""mkorgchart.py - TIGER's component chart, after the one in the OS-9 manual:
docs/system-organization.svg. Change the tables below when a part is added.
  tools/mkorgchart.py [OUT.svg]"""
import sys

W, H = 1560, 1290
o = []
SANS, SERIF = "Helvetica, Arial, sans-serif", "Georgia, 'Times New Roman', serif"


def text(x, y, s, size=15, bold=False, fam=SANS, anchor="middle", it=False):
    o.append('<text x="%g" y="%g" font-family="%s" font-size="%g" text-anchor="%s"%s%s>%s</text>' % (
        x, y, fam.replace('"', "'"), size, anchor, ' font-weight="bold"' if bold else "",
        ' font-style="italic"' if it else "", s.replace("&", "&amp;")))


def box(x, y, w, h, lines, head=False, dash=False, size=15):
    """x: the middle, y: the top; the first line bold if head"""
    o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="#fff" stroke="#000" stroke-width="%s"%s/>' % (
        x - w / 2, y, w, h, 2.4 if head else 1.6, ' stroke-dasharray="6 5"' if dash else ""))
    n = len(lines)
    lh = size * 1.25
    for i, s in enumerate(lines):
        text(x, y + h / 2 + (i - (n - 1) / 2) * lh + size * .35, s, size, head and i == 0)


def line(*p, dash=False):
    o.append('<polyline points="%s" fill="none" stroke="#000" stroke-width="1.8"%s/>' % (
        " ".join("%g,%g" % q for q in p), ' stroke-dasharray="6 5"' if dash else ""))


def fan(x, y0, ym, y1, xs, dash=()):
    """from (x, y0) down to a bar at ym and on to each of xs at y1"""
    line((x, y0), (x, ym))
    line((min(xs + [x]), ym), (max(xs + [x]), ym))
    for q in xs:
        line((q, ym), (q, y1), dash=q in dash)


def row(cx, y, items, w, gap, h=44, size=14, dash=()):
    n = len(items)
    x0 = cx - (n * w + (n - 1) * gap) / 2 + w / 2
    xs = [x0 + i * (w + gap) for i in range(n)]
    for i, it in enumerate(items):
        box(xs[i], y, w, h, it if isinstance(it, list) else [it], size=size, dash=i in dash)
    return xs


text(W / 2, 52, "System Organization", 40, True, SERIF)
line((60, 72), (W - 60, 72))
text(60, 104, "TIGER 0.8.84. Most boxes are files in the System folder, loaded when they are needed.", 17,
     fam=SERIF, anchor="start")

# programs and libraries
xs = row(W / 2, 130, ["deskTop", "Settings", "Programs", "Accessories", ["TigerSHELL", "and commands"]], 200, 30, 50, 16)
line((xs[0], 180), (xs[0], 196), (xs[-1], 196), (xs[-1], 180))
for x in xs[1:-1]:
    line((x, 180), (x, 196))
line((W / 2, 196), (W / 2, 222))
o.append('<rect x="60" y="222" width="%d" height="112" fill="#fff" stroke="#000" stroke-width="2.4"/>' % (W - 120))
text(W / 2, 244, "Libraries for programs", 16, True)
L = [[["Window Manager", "and task bar"], "UI Library", "Toolkit", "File Selector", "Text Box", ["Handles", "(POSIX files)"], "Terminal",
      "Clip Library", "Print Library", "Math Library"]]
row(W / 2, 258, L[0], 126, 10, 58, 14)
line((W / 2, 334), (W / 2, 362))

# the Kernal
box(W / 2, 362, 420, 104, ["TIGER KERNAL", "Part 1: always in memory. Part 2: in turns", "menus, dialog boxes, text and drawing,",
                           "keyboard, mouse, joystick, clock, files"], True, size=15)
box(200, 386, 220, 56, ["Start-up, Set Up", "(from Thistle or a launch disk)"], size=14)
box(W - 200, 386, 220, 56, ["Scheduler; Scheduler 3", "on a Color Computer 3"], size=14)
line((310, 414), (W / 2 - 210, 414))
line((W / 2 + 210, 414), (W - 310, 414))

# the managers
G = {"d": 245, "m": 628, "i": 1022, "s": 1390}
fan(W / 2, 466, 492, 516, list(G.values()))
box(G["d"], 516, 250, 60, ["DISPLAY MANAGER", "the screen and all drawing"], True, size=15)
box(G["m"], 516, 250, 60, ["VM MANAGER", "memory, near and far"], True, size=15)
box(G["i"], 516, 250, 60, ["I/O MANAGER", "drives and files"], True, size=15)
box(G["s"], 516, 250, 60, ["SOUND LIBRARY", "music, speech, volume"], True, size=15)

# display
x = row(G["d"], 616, ["Display Calls", "Draw Library", "Font Library"], 112, 10, 50, 14)
fan(G["d"], 576, 596, 616, x)
fan(G["d"], 666, 690, 714, [G["d"] - 122, G["d"], G["d"] + 122], dash=(G["d"] + 122,))
row(G["d"], 714, [["Video", "(VDG)"], ["GIME Video", "and screens"], ["A graphics", "card"]], 112, 10, 60, 14, dash=(2,))
for k, q in enumerate((G["d"] - 122, G["d"])):
    line((q, 774), (q, 800))
row(G["d"] - 61, 800, ["Display.VDG", "Display.GIME"], 112, 10, 40, 14)

# memory
x = row(G["m"], 616, ["VM Core", "Far Calls", ["VM Streams,", "VM Load"]], 104, 10, 50, 14)
fan(G["m"], 576, 596, 616, x)
fan(G["m"], 666, 690, 714, [G["m"] - 114, G["m"], G["m"] + 114])
row(G["m"], 714, [["VM Bank", "MOOH, GIME"], ["Memory Pool", "on HyFS"], ["Swap file", "on RBF"]], 104, 10, 60, 14)

# files and drives
x = row(G["i"], 616, [["HyFS,", "HyFS Write"], ["RBF", "(in the Kernal)"], ["RS-DOS Disk", "(copies files)"]], 116, 10, 50, 14)
fan(G["i"], 576, 596, 616, x)
line((G["i"], 666), (G["i"], 690))
line((x[0], 666), (x[0], 678), (x[1], 678))
box(G["i"], 690, 220, 40, ["Disk Cache"], size=14)
D = [("Floppy", ["FD0", "FD1"]), ("IDE", ["HD0"]), ("SDC", ["SD0"]), ("MOOH SD", ["SD0"]), ("DriveWire,|Becker", ["DW0"]), ("Virtual HD", ["HD0"]), ("RAM disk", ["RAM"])]
DW = 84
x0 = G["i"] - (len(D) * DW + (len(D) - 1) * 8) / 2 + DW / 2 + 0
xs = [x0 + i * (DW + 8) for i in range(len(D))]
# the row of drives goes lower, where it has the room
fan(G["i"], 730, 866, 890, xs)
for q, (n, dv) in zip(xs, D):
    box(q, 890, DW, 54, n.split("|"), size=14)
    line((q, 944), (q, 966))
    if len(dv) == 1:
        box(q, 966, 50, 32, dv, size=14)
    else:
        box(q - 21, 966, 40, 32, dv[:1], size=14)
        box(q + 21, 966, 40, 32, dv[1:], size=14)
text(G["i"], 1024, "Drives as Computer shows them", 15, it=True, fam=SERIF)

# sound
x = [G["s"] - 96, G["s"], G["s"] + 96]
fan(G["s"], 576, 596, 616, x)
row(G["s"], 616, [["Sound", "SSC"], ["Sound", "O90"], ["Sound", "GMC"]], 88, 8, 50, 14)
for q in x:
    line((q, 666), (q, 690))
row(G["s"], 690, ["Sound.SSC", "Sound.O90", "Sound.GMC"], 88, 8, 40, 14)
box(G["s"] - 48, 754, 184, 44, ["Speech"], size=14)
box(G["s"] + 96, 754, 88, 44, ["Sound.", "Computer"], size=13)
text(G["s"], 822, "Speech/Sound Cartridge, Orchestra-90,", 14, it=True, fam=SERIF)
text(G["s"], 840, "Games Master, the computer's own beep", 14, it=True, fam=SERIF)

# how to read it
y = 1068
line((60, y), (W - 60, y))
N = ["<b>Drivers come in two halves.</b> The small one works the hardware and stays near; the other, named with a dot",
     "(Display.GIME, Sound.O90), has the settings and is read in when Settings asks for it.",
     "<b>Near and far:</b> on a MOOH and a Color Computer 3 most of these parts lie in extended memory. On a 64K machine",
     "they take turns, from the hard drive.",
     "<b>Dashed: begun.</b> The way for a graphics card to take over drawing calls is there (TigerGL); a card's driver is not."]
for i, s in enumerate(N):
    s = s.replace("<b>", '<tspan font-weight="bold">').replace("</b>", "</tspan>")
    o.append('<text x="60" y="%d" font-family="%s" font-size="17">%s</text>' % (y + 32 + i * 25, SERIF, s))
text(W / 2, y + 192, "TIGER COMPONENT ORGANIZATION", 22, True)

out = sys.argv[1] if len(sys.argv) > 1 else "docs/system-organization.svg"
open(out, "w").write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">\n<rect width="100%%" '
                     'height="100%%" fill="#fff"/>\n%s\n</svg>\n' % (W, H, W, H, "\n".join(o)))
