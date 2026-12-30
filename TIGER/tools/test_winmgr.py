#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""test_winmgr.py - the Window Manager (apps/winmgr.asm, include/winlib.inc)
with the real Draw Library and Kernal image in sim6809, 256 x 192: windows
opened, moved, sized by call and by the edges, maximized, minimized, dragged by the title, clicked and closed at
random. After each step the main loop's work is done and the screen compared
dot by dot: every inside with a pattern of its own (drawn here when WE_DRAW
asks, only in the clip box lent), and all of it with a screen drawn anew.
  test_winmgr.py [STEPS] [SEED]
SHOW=1: the
two pictures where they differ."""
import os
import random
import re
import subprocess
import sys
import tempfile
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_src = open(os.path.join(HERE, "test_snap.py")).read()
_src = _src[:_src.index("rnd = random.Random(682)")]          # its helpers only
T = types.ModuleType("snaphelp")
T.__file__ = os.path.join(HERE, "test_snap.py")
exec(compile(_src, T.__file__, "exec"), T.__dict__)
MM = T.MM
ROOT = os.path.join(HERE, "..")
TMP = tempfile.mkdtemp()


def asm(name):
    raw = os.path.join(TMP, name + ".raw")
    subprocess.run(["lwasm", "--6809", "--pragma=forwardrefmax", "-I", "include", "-I", "build/coco2",
                    "-I", "apps", "-DTARGET=2", "--format=raw", "--list=" + raw[:-3] + "lst", "-o", raw,
                    "apps/%s.asm" % name], cwd=ROOT, check=True)
    sym = {}
    for line in open(raw[:-3] + "lst", errors="replace"):
        m = re.match(r"^([0-9A-F]{4}) [0-9A-F]*\s+\([^)]*\):\d+\s+(\w+)\s", line)
        if m and m.group(2) not in sym:
            sym[m.group(2)] = int(m.group(1), 16)
    return open(raw, "rb").read(), sym


API = {}
for f in ("geosapi.inc", "geosvars.inc", "aksyms.inc"):
    for line in open(os.path.join(ROOT, "build/coco2", f)):
        m = re.match(r"(\w+)\s+equ\s+\$([0-9A-F]+)", line)
        if m:
            API.setdefault(m.group(1), int(m.group(2), 16))
for line in open(os.path.join(ROOT, "include/winlib.inc")):
    m = re.match(r"(\w+)\s+equ\s+(\$[0-9A-Fa-f]+|\d+)\b", line)
    if m:
        v = m.group(2)
        API.setdefault(m.group(1), int(v[1:], 16) if v[0] == "$" else int(v))
DLIB, WLIB, EV, REC, TKIX, W, H = 0x4000, 0x2000, 0x7E00, 0x7000, 0x91FE, 256, 192
bus = T.Bus()
m = bus.m
dcode, DS = asm("drawlib")
wcode, WS = asm("winmgr")
m[DLIB:DLIB + len(dcode)] = dcode
m[WLIB:WLIB + len(wcode)] = wcode
m[WLIB + len(wcode):DLIB] = b"\xff" * (DLIB - WLIB - len(wcode))      # memory as it may be found
assert WLIB + len(wcode) + 8 * 53 + 12 * 8 < DLIB and DLIB + len(dcode) + (dcode[11] << 8 | dcode[12]) < REC, "no room"


def w16(a, v):
    m[a], m[a + 1] = v >> 8 & 255, v & 255


def r16(a):
    v = m[a] << 8 | m[a + 1]
    return v - 65536 if v & 0x8000 else v


w16(MM["scrWidth"], W)
m[MM["scrHeight"]] = H
T.call(bus, "sv_init")
sf = open(os.path.join(ROOT, "build/coco2/tiger8.bin"), "rb").read()
m[MM["SYSFONT"]:MM["SYSFONT"] + len(sf)] = sf
T.call(bus, "k_UseSystemFont")
w16(API["appBase"], 0)
for v in ("appMain", "otherPressVec", "keyVector"):
    w16(API[v], 0)
OWN = 0x7E10                            # the program's own appMain
w16(API["appMain"], OWN)
STATE = {"main": 0, "events": [], "refuse": False, "home": 0, "outside": 0, "full": 0, "backs": 0}


def pat(h, x, y):
    return ((x * h + y * 3) >> 2 ^ (y >> h % 3)) & 1


def event(cpu):
    kind, h, rec = cpu.a, m[cpu.x + API["WE_WIN"]], cpu.x
    STATE["events"].append((kind, h, r16(rec + API["WE_X"]), r16(rec + API["WE_Y"])))
    cpu.cc &= ~1
    if kind == API["WE_CLOSE"] and STATE["refuse"]:
        cpu.cc |= 1
    if kind == API["WE_FULL"]:
        if m[rec + API["WE_B"]] and STATE.get("nofull"):
            cpu.cc |= 1
        elif m[rec + API["WE_B"]]:
            STATE["full"] = 1
        elif STATE["full"]:
            bad.append("told of the window with the GUI not back")
    if kind == API["WE_DRAW"]:
        gc = r16(rec + API["WE_DC"]) & 0xFFFF
        ox, oy, l, r, t, b = (r16(gc + 6 + 2 * i) for i in range(6))
        if (l, t, r, b) != (r16(rec + API["WE_L"]) + ox, m[rec + API["WE_T"]] + oy,
                            r16(rec + API["WE_R"]) + ox, m[rec + API["WE_BOT"]] + oy) or l < 0 or r >= W or b >= H:
            STATE["outside"] += 1
        for y in range(max(t, 0), min(b, H - 1) + 1):
            for x in range(max(l, 0), min(r, W - 1) + 1):
                a = 0x400 + y * 32 + (x >> 3)
                if pat(h, x - ox, y - oy):
                    m[a] &= ~(0x80 >> (x & 7))
                else:
                    m[a] |= 0x80 >> (x & 7)


def dm(cpu, n):
    """DM_BLIT, DM_READ by displib.inc"""
    bpr, h, x0, y0 = bus.m[MM["r1"] + 1], bus.m[MM["r1"]], r16(MM["r3"]), bus.m[MM["r2"] + 1]
    if n == 99 and cpu.b not in (0, 128) or n == 96 and cpu.b & 127 > 2 or r16(MM["r5"]):
        raise SystemExit("DM: B or r5")
    if cpu.b & 128 and y0 > 127:
        y0 -= 256
    for y in range(h):
        for x in range(bpr * 8):
            at, bit, k = cpu.x + y * bpr + (x >> 3), 0x80 >> (x & 7), y * bpr + (x >> 3)
            xx, yy = x0 + x, y0 + y
            on = 0 <= xx < W and 0 <= yy < H
            sa, sb = 0x400 + yy * 32 + (xx >> 3), 0x80 >> (xx & 7)
            if n == 99:
                black = on and not bus.m[sa] & sb
                bus.m[at] = bus.m[at] & ~bit | (bit if black else 0)
            elif on:
                v = bus.m[at] & bit
                if cpu.b & 127 == 1 and not v or cpu.b & 127 == 2 and not bus.m[cpu.u + k] & bit:
                    continue
                bus.m[sa] = bus.m[sa] & ~sb | (0 if v else sb)


def run(pc, a=0, b=0, x=0, y=0, u=0):
    cpu = T.CPU(bus)
    cpu.dp, cpu.a, cpu.b, cpu.x, cpu.y, cpu.u, cpu.s = 0, a, b, x, y, u, 0x03FE
    w16(0x3FE, 0xDEAD)
    cpu.pc = pc
    low = 0x3FE
    for _ in range(40000000):
        low = min(low, cpu.s)
        if cpu.pc == 0xDEAD:
            STATE["stack"] = max(STATE.get("stack", 0), 0x3FE - low)
            return cpu
        if cpu.pc == OWN:
            STATE["main"] += 1
            cpu.pc, cpu.s = r16(cpu.s) & 0xFFFF, cpu.s + 2
            continue
        if cpu.pc == API["ReDoMenu"]:           # the program's menu bar: all $FF here
            STATE["menus"] = STATE.get("menus", 0) + 1
            m[0x400:0x400 + 13 * 32] = b"\xff" * (13 * 32)
            cpu.pc, cpu.s = r16(cpu.s) & 0xFFFF, cpu.s + 2
            continue
        if cpu.pc == API["md_free"]:            # without an MMU: the Draw Library, the video driver
            cpu.pc, cpu.s = r16(cpu.s) & 0xFFFF, cpu.s + 2
            continue
        if cpu.pc == API["SysPiece"]:           # the task bar's far part: there, or not
            assert cpu.a == 3 and cpu.b < 3, "SysPiece %d %d" % (cpu.a, cpu.b)
            STATE["bar", cpu.b] = STATE.get(("bar", cpu.b), 0) + 1
            cpu.cc = cpu.cc & ~1 | (BAR == 0)
            cpu.pc, cpu.s = r16(cpu.s) & 0xFFFF, cpu.s + 2
            continue
        if cpu.pc in (API["IOCall"], EV, API["EnterDeskTop"]):
            r = r16(cpu.s) & 0xFFFF
            if cpu.pc == EV:
                event(cpu)
                cpu.s, cpu.pc = cpu.s + 2, r
            elif cpu.pc == API["EnterDeskTop"]:
                STATE["home"] += 1
                cpu.s, cpu.pc = cpu.s + 2, r
            else:
                n = m[r]
                w16(cpu.s, r + 1)
                if 64 <= n < 96:
                    m[TKIX] = n - 64 if n < 80 else n - 80
                    cpu.pc = DLIB + DS["dl_main"] if n < 80 else WLIB + WS["wm_main"]
                elif n == 111:                  # DM_GUI
                    STATE["full"] = 0
                    STATE["backs"] += 1         # (all is drawn again then, the menu bar too)
                    cpu.s, cpu.pc = cpu.s + 2, r + 1
                    cpu.cc &= ~1
                elif n in (96, 99):
                    dm(cpu, n)
                    cpu.s, cpu.pc = cpu.s + 2, r + 1
                    cpu.cc &= ~1
                else:
                    if cpu.b == 2:              # the text's colours: light letters turned round
                        k = cpu.x & 255 if cpu.x & 0x8000 == 0 else cpu.a ^ 15
                        m[0xB8] = m[0xB8] & 0xDF | (0 if k == 7 or k > 8 else 0x20)
                    assert n == 126, "IOCall %d" % n            # DM_COLOR: a checkerboard (text: as it is)
                    for yy in range(m[MM["r2"] + 1], m[MM["r2"]] + 1 if cpu.b == 0 else 0):
                        for xx in range(r16(MM["r3"]), r16(MM["r4"]) + 1):
                            q = 0x400 + yy * 32 + (xx >> 3)
                            m[q] = m[q] & ~(0x80 >> (xx & 7)) | ((xx + yy & 1) * (0x80 >> (xx & 7)))
                    cpu.s, cpu.pc = cpu.s + 2, r + 1
                    cpu.cc &= ~1
            continue
        cpu.step()
    raise SystemExit("did not return")


def wm(name, a=0, b=0, x=0, y=0, u=0x1234):
    m[TKIX] = API[name] // 3
    c = run(WLIB + WS["wm_main"], a, b, x, y, u)
    if (c.b, c.y, c.u) != (b, y, u):
        bad.append("%s: registers" % name)
    return c


def loop():
    n, h = STATE["main"], STATE["home"]
    run(r16(API["appMain"]) & 0xFFFF)
    if (STATE["main"] == n) == (STATE["home"] == h):
        bad.append("the program's own appMain was not called")


def button(x, y, up=False):
    w16(API["mouseXPos"], x)
    m[API["mouseYPos"]] = y
    m[API["mouseData"]] = 0x80 if up else 0
    run(r16(API["otherPressVec"]) & 0xFFFF)


def info(h):
    c = wm("WM_GET", a=h, x=REC + 0x100)
    assert not c.cc & 1
    r = REC + 0x100
    return dict(x=r16(r + API["WS_X"]), y=m[r + API["WS_Y"]], w=r16(r + API["WS_W"]),
                h=m[r + API["WS_H"]], st=m[r + API["WS_STATE"]])


def order():
    out, h = [], 0
    while True:
        h = wm("WM_NEXT", a=h).a
        if not h:
            return out
        out.append(h)


bad = []
steps = int(sys.argv[1]) if len(sys.argv) > 1 else 60
rnd = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 29)
wins, count, owner, ranges = {}, {}, {}, {}
BAR = random.Random(str(sys.argv)).choice((0, 13))               # a task bar's rows at the foot (barRows): never drawn on
m[0x400:0x400 + 6144] = b"\xff" * 6144


MENU = random.Random("menu" + str(sys.argv)).choice((0, 0x40))         # the program has a menu bar, or none
m[API["mouseOn"]] |= MENU


def top_rows():
    """after the first pass: a program's menu bar as it was, or the desk up to the edge"""
    top, desk = bytes(m[0x400:0x400 + 13 * 32]), bytes(m[0x400 + 13 * 32:0x400 + 15 * 32])
    if MENU and any(b != 0xFF for b in top):
        bad.append("drawn over the program's menu bar")
    if not MENU >> 6 <= STATE.get("menus", 0) <= (MENU >> 6) * (1 + STATE["backs"]):
        bad.append("the menu bar was drawn again %d times" % STATE.get("menus", 0))
    if not MENU and (b"\xff" * 4 in top or set(top) != {0x55, 0xAA}):
        bad.append("the rows of the menu bar are not the desk's: %s" % set(top))


def do_open():
    x, y = rnd.randrange(-20, 200), rnd.randrange(25, 170)
    w, h = rnd.randrange(30, 180), rnd.randrange(12, 110)
    fl = rnd.choice((0, API["WF_SIZE"], API["WF_SIZE"], API["WF_PANEL"], API["WF_PANEL"] | API["WF_STAY"],
                     API["WF_MODAL"] if rnd.random() < 0.3 else API["WF_SIZE"]))
    own = rnd.choice([0, 0, 0] + list(wins))
    m[REC:REC + 32] = bytes(32)
    m[REC + API["WN_SIZE"]], m[REC + API["WN_FLAGS"]] = API["WN_LEN2"], fl
    rng = rnd.choice(((0, 0, 0, 0), (0, 0, 0, 0), (60, 20, 150, 70), (256, 192, 0, 0), (100, 30, 100, 30)))
    w16(REC + API["WN_MINW"], rng[0])
    w16(REC + API["WN_MAXW"], rng[2])
    m[REC + API["WN_MINH"]], m[REC + API["WN_MAXH"]] = rng[1], rng[3]
    w16(REC + API["WN_X"], x)
    m[REC + API["WN_OWNER"]] = own
    m[REC + API["WN_Y"]], m[REC + API["WN_H"]] = y, h
    w16(REC + API["WN_W"], w)
    w16(REC + API["WN_TITLE"], REC + 0x40)
    w16(REC + API["WN_EVENT"], EV)
    w16(REC + API["WN_EVENTS"], 0x7FFF)
    m[REC + 0x40:REC + 0x48] = b"Window" + bytes((65 + len(count) % 26, 0))
    c = wm("WM_OPEN", x=REC)
    if len(wins) == 8:
        if not c.cc & 1 or c.x != API["WIN_FULL"]:
            bad.append("a ninth window opened")
        return "full"
    if c.cc & 1:
        bad.append("WM_OPEN: error %02X" % c.x)
        return "?"
    wins[c.a], owner[c.a] = fl, own
    room = H - BAR - 13 - 13          # menu bar and task bar, a title and the lowest line
    ranges[c.a] = (max(48, min(rng[0], W - 2)), max(12, min(rng[1], room)), rng[2] or 9999, rng[3] or 9999)
    return "open %d at %d,%d %dx%d flags %02X owner %d" % (c.a, x, y, w, h, fl, own)


def gone(h):
    """closed: and those that belong to it"""
    if h in wins:
        del wins[h]
        for k in list(wins):
            if owner[k] == h:
                gone(k)


def check(what):
    if STATE["outside"]:
        bad.append("%s: a clip box is wrong" % what)
        STATE["outside"] = 0
    z = order()
    if sorted(z) != sorted(wins):
        bad.append("%s: the order is %s" % (what, z))
        return
    scr = bytes(m[0x400:0x400 + 6144])
    boxes = []
    grips = [h for h in z if wins[h] & (API["WF_SIZE"] | API["WF_PANEL"]) == API["WF_SIZE"]
             and not info(h)["st"] & API["WSS_MAX"]]
    for h in z:
        i = info(h)
        if i["st"] & API["WSS_MIN"]:
            continue
        top = 1 if wins[h] & API["WF_PANEL"] else 12
        boxes.append((h, i["x"], i["y"], i["x"] + i["w"] - 1, i["y"] + i["h"] - 1, top))
    wrong = 0
    for y in range(13, H - BAR):
        for x in range(W):
            for h, l, t, r, b, top in boxes:
                if l - 1 <= x <= r + 1 and t - top <= y <= b + 1:
                    if l <= x <= r and t <= y <= b and not (h in grips and x > r - 8 and y > b - 8):
                        wrong += (scr[y * 32 + (x >> 3)] >> (7 - (x & 7)) & 1) == pat(h, x - l, y - t)
                    break
    if wrong:
        bad.append("%s: %d dots of the insides are wrong" % (what, wrong))
    m[0x400:0x400 + 6144] = b"\x5a" * 6144                     # all of it again
    run(WLIB + WS["s_mark"], x=WLIB + WS["wm_area"])
    for k in range(4):
        loop()
    new = bytes(m[0x400:0x400 + 6144])
    d = [k for k in range(13 * 32, 6144 - 32 * BAR) if scr[k] != new[k]]
    if d:
        bad.append("%s: %d bytes are not as drawn anew, the first at %d,%d" % (what, len(d), d[0] % 32 * 8, d[0] // 32))
        if os.environ.get("SHOW"):
            for y in range(max(0, d[0] // 32 - 11), min(H, d[0] // 32 + 5)):
                f = lambda p: "".join(" #"[not p[y * 32 + (x >> 3)] >> (7 - (x & 7)) & 1]
                                      for x in range(max(0, d[0] % 32 * 8 - 24), min(W, d[0] % 32 * 8 + 40)))
                print("%3d |%s|  |%s|" % (y, f(scr), f(new)))
    if BAR and any(b != 0x5A for b in new[-32 * BAR:]):
        bad.append("%s: drawn over the task bar" % what)
    if any(b != 0x5A for b in new[:12 * 32]):
        bad.append("%s: drawn over the menu bar" % what)


def size(h, i):
    """by an edge or a corner: the window has the size worked out here"""
    wm("WM_SET", a=h, b=API["WSET_STATE"], x=API["WSV_FRONT"])
    wm("WM_SET", a=h, b=API["WSET_STATE"], x=API["WSV_NORMAL"])
    i = info(h)
    if i["x"] < 5 or i["x"] + i["w"] > W - 5 or i["y"] + i["h"] > H - 5:     # (all of it on the screen)
        for f, v in (("X", 30), ("Y", 40), ("W", rnd.randrange(50, 200)), ("H", rnd.randrange(14, 140))):
            wm("WM_SET", a=h, b=API["WSET_" + f], x=v)
    loop()
    i = info(h)
    l, t, r, b = i["x"], i["y"], i["x"] + i["w"] - 1, i["y"] + i["h"] - 1
    e = rnd.choice(("grip", "right", "left", "below", "left corner", "right corner"))
    x, y = {"grip": (r - rnd.randrange(8), b - rnd.randrange(8)), "right": (r + rnd.randrange(1, 5), t),
            "left": (l - rnd.randrange(1, 5), t), "below": ((l + r) // 2, b + rnd.randrange(1, 5)),
            "left corner": (l - 1, b + 1), "right corner": (r + 1, b + 1)}[e]
    can = wins[h] & (API["WF_SIZE"] | API["WF_PANEL"]) == API["WF_SIZE"]
    if not can or not (0 <= x < W and 13 <= y < H - BAR) or i["w"] < 24 or i["h"] < 12:
        return "size %d by the %s: not possible" % (h, e)
    n = len(STATE["events"])
    button(x, y)
    for _ in range(3):
        nx, ny = rnd.randrange(W), rnd.randrange(H)
        w16(API["mouseXPos"], nx)
        m[API["mouseYPos"]] = ny
        loop()
    button(nx, ny, up=True)
    lo = ranges[h]
    if "right" in e or e == "grip":
        r = max(l + lo[0] - 1, min(r + nx - x, l + lo[2] - 1))
    if "left" in e:
        l = min(r - lo[0] + 1, max(l + nx - x, r - lo[2] + 1))
    if e not in ("right", "left"):
        b = max(t + lo[1] - 1, min(b + ny - y, t + lo[3] - 1))
    j = info(h)
    if (j["x"], j["y"], j["w"], j["h"]) != (l, t, r - l + 1, b - t + 1):
        bad.append("sized by the %s: %s, not %s" % (e, j, (l, t, r - l + 1, b - t + 1)))
    k = [v[0] for v in STATE["events"][n:]]
    if API["WE_PRESS"] in k or API["WE_RELEASE"] in k or k.count(API["WE_RESIZE"]) != ((j["w"], j["h"]) != (i["w"], i["h"])):
        bad.append("sized by the %s: events %s" % (e, k))
    return "size %d by the %s from %d,%d to %d,%d" % (h, e, x, y, nx, ny)


def full(h):
    """the whole screen and back, by the key or by WM_FULL; sometimes refused"""
    no = rnd.random() < 0.3
    STATE["nofull"] = no
    key = rnd.random() < 0.5 and h == order()[0] and not info(h)["st"] & API["WSS_MIN"]
    old = info(h)

    def flip(b):
        n = len(STATE["events"])
        if key:
            m[API["keyData"]] = API["KEY_FULL"]
            run(r16(API["keyVector"]) & 0xFFFF)
            c = None
        else:
            c = wm("WM_FULL", a=h, b=rnd.choice((b, 2)))
        return c, [v[:2] for v in STATE["events"][n:] if v[0] in (API["WE_FULL"], API["WE_KEY"])]
    before = m[API["mouseOn"]]
    c, ev = flip(1)
    if ev != [(API["WE_FULL"], h)] or c and bool(c.cc & 1) != no:
        bad.append("WM_FULL: events %s, key %s, refused %s" % (ev, key, no))
    if bool(STATE["full"]) == no:
        bad.append("the whole screen is on: %s, refused: %s" % (STATE["full"], no))
    if no:
        return "the whole screen refused by %d" % h
    n = len(STATE["events"])
    loop()
    if [v for v in STATE["events"][n:] if v[0] == API["WE_DRAW"]] or m[API["mouseOn"]] & 0x60:
        bad.append("a window drawn, or the menus on, over the whole screen")
    if not wm("WM_BEGIN", a=h).cc & 1:
        bad.append("WM_BEGIN over the whole screen")
    if len(order()) > 1 and not wm("WM_FULL", a=order()[1], b=1).cc & 1:
        bad.append("two with the whole screen")
    if rnd.random() < 0.2:
        wm("WM_CLOSE", a=h)
        gone(h)
        ev = [(API["WE_FULL"], h)]
    else:
        c, ev = flip(0)
        j = info(h)
        if any(j[k] != old[k] for k in "xywh"):
            bad.append("back in another place")
    if ev != [(API["WE_FULL"], h)] or STATE["full"] or m[API["mouseOn"]] != before:
        bad.append("back from the whole screen: events %s, still on: %s, mouseOn %02X" % (ev, STATE["full"], m[API["mouseOn"]]))
    return "%d had the whole screen%s" % (h, " by the key" if key else "")


def one():
    k = rnd.random()
    if not wins or k < 0.25:
        return do_open()
    z = order()
    h = rnd.choice(z)
    i = info(h)
    if k < 0.40:
        w16(REC, 0)
        what, v = rnd.choice((("WSET_X", rnd.randrange(-60, 230)), ("WSET_Y", rnd.randrange(26, 185)),
                              ("WSET_W", rnd.randrange(20, 240)), ("WSET_H", rnd.randrange(10, 150))))
        c = wm("WM_SET", a=h, b=API[what], x=v & 0xFFFF)
        if c.cc & 1:
            bad.append("%s: error" % what)
        return "%s of %d: %d" % (what, h, v)
    if k < 0.50:
        what = rnd.choice(("WSV_FRONT", "WSV_MAX", "WSV_NORMAL", "WSV_MIN", "WSV_MIN"))
        if wm("WM_SET", a=h, b=API["WSET_STATE"], x=API[what]).cc & 1:
            bad.append(what + ": error")
        st = info(h)["st"]
        if bool(st & API["WSS_MIN"]) != (what == "WSV_MIN") or what == "WSV_MAX" and not st & API["WSS_MAX"]:
            bad.append("%s: state %02X" % (what, st))
        j = info(h)
        if what == "WSV_MAX" and not i["st"] & (API["WSS_MAX"] | API["WSS_MIN"]):
            if j["w"] != min(W - 2, ranges[h][2]) or j["h"] != min(H - BAR - 26, ranges[h][3]) or \
                    j["x"] < 1 or j["x"] + j["w"] > W - 1 or j["y"] < 25 or j["y"] + j["h"] > H - BAR - 1:
                bad.append("maximized: %s, range %s" % (j, ranges[h]))
        return "%s of %d" % (what, h)
    if k < 0.53:
        return full(h)
    if k < 0.60:
        if rnd.random() < 0.5:
            wm("WM_CLOSE", a=h)
            gone(h)
            return "close %d" % h
        w16(MM["r3"], 3)
        w16(MM["r4"], 40)
        m[MM["r2"] + 1], m[MM["r2"]] = 2, 9
        wm("WM_DIRTY", a=h, b=1)
        return "dirty %d" % h
    if k < 0.75:
        can = [v for v in z if wins[v] & (API["WF_SIZE"] | API["WF_PANEL"]) == API["WF_SIZE"]]
        return size(rnd.choice(can or z), i)
    x, y = rnd.randrange(0, W), rnd.randrange(14, H)       # the button, then the pointer moved
    STATE["refuse"] = rnd.random() < 0.5
    w16(API["k_ticks"] if "k_ticks" in API else 0x40, rnd.randrange(0, 65535))
    button(x, y)
    loop()
    for _ in range(rnd.randrange(1, 4)):
        nx, ny = rnd.randrange(0, W), rnd.randrange(0, H)
        w16(API["mouseXPos"], nx)
        m[API["mouseYPos"]] = ny
        loop()
    if rnd.random() < 0.3:              # the release got lost
        m[API["mouseData"]] = 0x80
        loop()
    else:
        button(nx, ny, up=True)
    for h in list(wins):
        if wm("WM_GET", a=h, x=REC + 0x100).cc & 1:
            del wins[h]
    for h in wins:
        if owner[h] and owner[h] not in wins:
            bad.append("%d stays open without its owner" % h)
    return "button at %d,%d, let go at %d,%d" % (x, y, nx, ny)


most = 0
for n in range(steps):
    what = "%d %s" % (n, one())
    loop()
    if not count:
        top_rows()
    if wins:
        check(what)
    most = max(most, len(wins))
    count[n] = what
    if bad:
        break
print("%d steps, up to %d windows at once, %d events, %d bytes of stack" %
      (n + 1, most, len(STATE["events"]), STATE["stack"]))
if not MENU >> 6 <= STATE.get("menus", 0) <= (MENU >> 6) * (1 + STATE["backs"]):
    bad.append("the menu bar was drawn again later")
if bad:
    print("\n".join(list(count.values())[-6:]))
    print("\n".join("BAD " + b for b in bad[:10]))
    sys.exit(1)
print("all right: bar %d, menu %d, %d sized by the edges, %d minimized" % (BAR, MENU > 0,
    sum(" size " in c and "not poss" not in c for c in count.values()), sum("WSV_MIN" in c for c in count.values())))
