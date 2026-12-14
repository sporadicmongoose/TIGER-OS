#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""vccdev.py - drive the VCC (vcc-headless, its agent socket) from
tests (0.655, 2026-11-17: VCC-DEV with an agent target).

Build (no Qt): a vcc-kde-vulkan source; a CMakeLists with only the
core, vcc-headless and the plugins (fd502, mpi), the archive's broken
lowercase-header symlinks made relative (windows.h -> Windows.h, ...).
Set-up: ~/.config/VCC/roms/{coco3,disk11}.rom (XRoar's ROMs, linked, never
shipped); ~/.config/VCC/Vcc.ini [FD-502] Disk#0=IMAGE (Persist=1).

Usage: vccdev.py IMAGE OUT_PREFIX [SECONDS...]
  boots IMAGE in drive 0 with the stock FD-502, types DOS, and saves
  screenshots OUT_PREFIX<T>.png at each T seconds.
"""
import json
import os
import re
import socket
import subprocess
import sys
import time

VCC = os.environ.get("VCC", "/tmp/vcc2/hb/build/vcc-headless")
CART = os.environ.get("VCC_CART", os.path.join(os.path.dirname(VCC), "fd502.so"))
SOCK = "/tmp/vccdev.sock"
INI = os.path.expanduser("~/.config/VCC/Vcc.ini")


def cmd(**k):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(SOCK)
        s.sendall((json.dumps(k) + "\n").encode())
        b = b""
        while not b.endswith(b"\n"):
            c = s.recv(65536)
            if not c:
                break
            b += c
    return json.loads(b.decode())


def mount(image):
    s = open(INI).read() if os.path.exists(INI) else ""
    if "[FD-502]" not in s:
        s += "\n[FD-502]\nDiskRom=1\nPersist=1\nDisk#0=\n"
    s = re.sub(r"Disk#0=.*", "Disk#0=" + os.path.abspath(image), s)
    open(INI, "w").write(s)


def start():
    if os.path.exists(SOCK):
        os.remove(SOCK)
    p = subprocess.Popen([VCC, "--agent-socket", SOCK, "--cart", CART],
                         stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
    for _ in range(100):
        if os.path.exists(SOCK):
            break
        time.sleep(0.1)
    return p


def main():
    image, out = sys.argv[1], sys.argv[2]
    times = [float(t) for t in sys.argv[3:]] or [40]
    mount(image)
    start()
    time.sleep(2)
    cmd(cmd="type", text="DOS\n")
    t0 = time.time()
    for t in sorted(times):
        time.sleep(max(0, t - (time.time() - t0)))
        cmd(cmd="screenshot", path="%s%g.png" % (out, t))
        print(t, cmd(cmd="status").get("status_line"))
    cmd(cmd="quit")


if __name__ == "__main__":
    main()
