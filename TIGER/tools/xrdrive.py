#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""xrdrive.py - drive real XRoar with the host mouse, for checking programs by hand
(the 0.6 stock-64K check). XRoar runs on a virtual X screen (Xvfb) with its right
joystick on the mouse (mjoy0); this moves and clicks that mouse through XTEST, so
TIGER sees an ordinary joystick. Needs Xvfb, ImageMagick, libX11/libXtst and the
XRoar build xrshot.sh describes (ROMs never in git).

  xrdrive.py DISK SCRIPT [-m coco2bus] [--ram 64] [-- extra xroar args]

SCRIPT: one command a line ('#' comments):
  wait S          sleep S seconds
  move X Y        the pointer to CoCo screen X 0-255, Y 0-191 (mapped to the window)
  click [X Y]     (move, then) press and release the button
  key TEXT        type TEXT (XRoar -type syntax isn't available after start: X keysyms,
                  space separated, e.g. "key Return" or "key a b c")
  chord K1 K2     keys held together (XRoar: CLEAR is Home)
  shot FILE.png   photograph the window
"""
import ctypes, os, subprocess, sys, time

DISP = ":79"
GEOM = (1024, 768)


def main():
    a = sys.argv[1:]
    extra = a[a.index("--") + 1:] if "--" in a else []
    a = a[:a.index("--")] if "--" in a else a
    disk, script = a[0], a[1]
    m = a[a.index("-m") + 1] if "-m" in a else "coco2bus"
    subprocess.run(["pkill", "-f", "Xvfb " + DISP], stderr=subprocess.DEVNULL)
    xv = subprocess.Popen(["Xvfb", DISP, "-screen", "0", "%dx%dx24" % GEOM],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1)
    env = dict(os.environ, DISPLAY=DISP, LD_LIBRARY_PATH="/opt/sdl2/lib")
    xr = subprocess.Popen([os.environ.get("XROAR", "/tmp/xroar-src/src/xroar"), "-ui", "sdl", "-ao", "null", "-m", m,
                           "-tv-input", "rgb", "-joy-right", "mjoy0",
                           "-load", disk, "-type", "DOS\r",
                           "-geometry", "%dx%d+0+0" % GEOM] + extra,
                          env=env, stdout=open("/tmp/xrdrive.log", "w"), stderr=subprocess.STDOUT)
    x11 = ctypes.CDLL("libX11.so.6"); xt = ctypes.CDLL("libXtst.so.6")
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    x11.XStringToKeysym.restype = ctypes.c_ulong
    d = ctypes.c_void_p(x11.XOpenDisplay(DISP.encode()))
    for f in (xt.XTestFakeMotionEvent, xt.XTestFakeButtonEvent, xt.XTestFakeKeyEvent, x11.XFlush):
        pass

    def flush():
        x11.XFlush(d)

    def move(x, y):
        # mjoy0 maps the window's width and height to 0..63; TIGER's joystick
        # driver scales 0..63 to the screen, so the window proportion is the screen's
        sx = int((x + 0.5) * GEOM[0] / 256); sy = int((y + 0.5) * GEOM[1] / 192)
        xt.XTestFakeMotionEvent(d, -1, sx, sy, 0); flush()

    try:
        for line in open(script):
            line = line.split("#")[0].strip()
            if not line:
                continue
            w = line.split()
            c, args = w[0], w[1:]
            if c == "wait":
                time.sleep(float(args[0]))
            elif c == "move":
                move(int(args[0]), int(args[1]))
            elif c == "click":
                if args:
                    move(int(args[0]), int(args[1])); time.sleep(0.4)
                xt.XTestFakeButtonEvent(d, 1, 1, 0); flush(); time.sleep(0.25)
                xt.XTestFakeButtonEvent(d, 1, 0, 0); flush()
            elif c == "key":
                for k in args:
                    kc = x11.XKeysymToKeycode(d, x11.XStringToKeysym(k.encode()))
                    xt.XTestFakeKeyEvent(d, kc, 1, 0); flush(); time.sleep(0.1)
                    xt.XTestFakeKeyEvent(d, kc, 0, 0); flush(); time.sleep(0.1)
            elif c == "chord":              # keys held together (CLEAR = Home)
                kcs = [x11.XKeysymToKeycode(d, x11.XStringToKeysym(k.encode())) for k in args]
                for kc in kcs:
                    xt.XTestFakeKeyEvent(d, kc, 1, 0); flush(); time.sleep(0.15)
                time.sleep(0.2)
                for kc in reversed(kcs):
                    xt.XTestFakeKeyEvent(d, kc, 0, 0); flush(); time.sleep(0.1)
            elif c == "shot":
                subprocess.run(["import", "-window", "root", args[0]], env=env)
                print("shot", args[0], flush=True)
    finally:
        xr.kill(); xv.kill()


if __name__ == "__main__":
    main()
