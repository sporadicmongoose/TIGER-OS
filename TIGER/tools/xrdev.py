#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
"""xrdev.py - drive TIGER in XRoar 1.12.1 with milliluk's xroar-dev patches
(github.com/milliluk/xroar-dev; 2026-11-08). Headless and cycle-exact, so a run is repeatable, and the pointer is
put exactly where it is wanted (TIGER's joystick driver is zone-based, so a
real joystick can only steer it).

  xrdev.py DISK SCRIPT [--mooh] [--ssc|--o90|--gmc|--psg|--cocomax] [--left] [--dw] [--keep] [--machine coco2bus] [-- extra xroar args]
  (screenshots without artifact colour: -ccr none; XRCCR=simple etc. for the composite look)
  (--dw: the disk is also DriveWire drive 0 (tools/dwserve.py) on the Becker
  port, for a DriveWire Kernal; Disk BASIC boots it from the floppy, or with
  --hdb, HDB-DOS from the server (HDBROM names its ROM, default hdbbck2:
  HDB-DOS 1.4 BECKER COCO 2, from 2026-11-09); DWLOG: the log)
  (the disk is copied first, so every run starts the same; --keep writes to it)
  (MOOHSD: the MOOH's SD card image, tools/mksdimg.py, with --mooh)
  (IDEHD: a hard drive image, .vhd (tools/mkhdd.py), on XRoar's IDE cartridge
  in a Multi-Pak with the floppy controller; 0.545)

SCRIPT, one step a line, times in emulated seconds from power-on:
  at T shot FILE.png      a screenshot of the next frame
  at T point X Y          the pointer to (X, Y): mouseXPos/mouseYPos poked
                          (between two instructions, IRQs held or not: an
                          open menu may close, very rarely; 0.1 s off cures it)
  at T poke ADDR B...     bytes into RAM (a setting, as its panel's OK)
  at T ram FILE           the RAM written to FILE (64K; a CoCo 3: all of it)
  at T click              the fire button down, 0.1 s, up
  at T dclick             two clicks 0.2 s apart (a double-click)
  at T mdown / mup        the fire button held down / let go (a drag)
  at T jmove X Y          the joystick held at X Y (0..65535; 32767 the centre)
  at T key NAME           a key down, 0.1 s, up (enter, clear, up, a, 7 ...)
  at T kdown NAME, kup NAME  a key held and let go (SHIFT+CLEAR+BREAK: three)
  at T ftype TEXT         the same, 0.07 s apart (fast typing; | is ENTER)
  at T type TEXT          typed key by key, 0.2 s apart (letters, digits,
                          space . , / -)
  end T                   quit at T
The run boots with DOS typed at BASIC's prompt, as TIGER's disks are started.
XRTYPE: what is typed at BASIC's prompt (default DOS|; | is ENTER); DISKROM:
another Disk BASIC ROM (disk10: 1.0). XRDEV names the binary (default /tmp/xrdev/bin/xroar-dev). ROMs: XRoar's
usual rompath; they are never kept in git."""
import os
import subprocess
import sys
import tempfile

# (2026-12-31) XRLATE=T:S: whatever the script has after T seconds comes S later (the checks written before an
# account's folders were made at its first start, 26 s on a stock 64K)
LATE = [float(v) for v in os.environ["XRLATE"].split(":")] if os.environ.get("XRLATE") else None
MOUSE = 0xD4            # mouseXPos (word), then mouseYPos: build/coco2/geosvars.inc
PHASE = 13152 + 500     # the frame interrupt in the frame, and some way into it


def main():
    a = sys.argv[1:]
    extra = a[a.index("--") + 1:] if "--" in a else []
    a = a[:a.index("--")] if "--" in a else a
    disk, script = a[0], a[1]
    machine = a[a.index("--machine") + 1] if "--machine" in a else "coco2bus"
    tmp = tempfile.mkdtemp(prefix="xrdev")
    if "--keep" not in a:               # (XRoar writes the disk back: a copy,
        import shutil                   #   so every run starts the same)
        shutil.copy(disk, os.path.join(tmp, "disk" + os.path.splitext(disk)[1]))
        disk = os.path.join(tmp, "disk" + os.path.splitext(disk)[1])
    traps, steps, end = [], [], 600.0
    # --left: the mouse on the left joystick port (the Joystick panel's
    # choice: inpCfg+13 = 1, set once TIGER is up; the Speech/Sound
    # Cartridge's sound is then not switched off by the mouse's reads)
    # (0.606) a CoCo 3 (512K): TIGER's 64K are blocks $38-$3F, physical
    # $70000 up, where XRoar's -trap-load addresses point
    ramoff = 0x70000 if machine.startswith("coco3") else 0
    if ramoff and "-ram" in sys.argv and sys.argv[sys.argv.index("-ram") + 1] == "128":
        ramoff = 0x10000                # (2026-12-27) 128K: the top 64K of it
    left = "--left" in a
    if left:
        f = os.path.join(tmp, "left.bin")
        open(f, "wb").write(bytes([1]))
        traps += ["-trap", "seconds=80", "-trap-load", "%s,format=raw,addr=0x%X" % (f, 0x85EB + ramoff)]
    for n, line in enumerate(open(script)):
        w = line.split("#")[0].split()
        if not w:
            continue
        if w[0] == "end":
            end = float(w[1]) + (LATE[1] if LATE else 0)
            continue
        t, cmd, args = float(w[1]), w[2], w[3:]
        if LATE and t > LATE[0]:
            t += LATE[1]
        if cmd == "shot":
            traps += ["-trap", "seconds=%g" % t, "-trap-screenshot", args[0]]
        elif cmd == "ram":              # (2026-12-19) the RAM to a file
            traps += ["-trap", "seconds=%g" % t, "-trap-ram", args[0]]
        elif cmd == "point":
            f = os.path.join(tmp, "p%d.bin" % n)
            x, y = int(args[0], 0), int(args[1], 0)
            open(f, "wb").write(bytes([x >> 8, x & 255, y]))
            # (2026-12-30) put there while the frame interrupt runs (k_irq is
            # entered every 14934 cycles, first at PHASE): the main loop looks at
            # the pointer with interrupts off, and a poke between two of its
            # reads closed an open menu
            # (a Color Computer 3's frame is another; it is fast enough)
            if not ramoff:
                t = (-(-(t * 894886.25 - PHASE) // 14934) * 14934 + PHASE) / 894886.25
            traps += ["-trap", "seconds=%.7f" % t, "-trap-load", "%s,format=raw,addr=0x%X" % (f, MOUSE + ramoff)]
        elif cmd == "poke":             # (0.643) bytes into RAM, as a panel's
            f = os.path.join(tmp, "k%d.bin" % n)   #   OK would set them
            open(f, "wb").write(bytes(int(v, 0) for v in args[1:]))
            traps += ["-trap", "seconds=%g" % t, "-trap-load", "%s,format=raw,addr=0x%X" % (f, int(args[0], 0) + ramoff)]
        elif cmd == "click":
            steps += [(t, "down"), (t + 0.1, "up")]
        elif cmd == "mdown":            # the button held (a drag: mup lets go)
            steps += [(t, "down")]
        elif cmd == "mup":
            steps += [(t, "up")]
        elif cmd == "dclick":
            steps += [(t, "down"), (t + 0.1, "up"), (t + 0.2, "down"), (t + 0.3, "up")]
        elif cmd == "jmove":            # the joystick itself held at X Y (raw
            steps += [(t, "move %s %s" % (args[0], args[1]))]   # 0..65535, centre 32767)
        elif cmd == "key":
            steps += [(t, "key %s down" % args[0]), (t + 0.1, "key %s up" % args[0])]
        elif cmd == "ckey":             # a key with CLEAR held (TIGER's
            steps += [(t, "key clear down"), (t + 0.05, "key %s down" % args[0]),   # shortcuts)
                      (t + 0.15, "key %s up" % args[0]), (t + 0.2, "key clear up")]
        elif cmd == "kdown":            # (0.729) a key held down, let go
            steps += [(t, "key %s down" % args[0])]   # by kup: combinations
        elif cmd == "kup":
            steps += [(t, "key %s up" % args[0])]
        elif cmd == "skey":             # a key with SHIFT held
            steps += [(t, "key shift down"), (t + 0.01, "key %s down" % args[0]),
                      (t + 0.1, "key %s up" % args[0]), (t + 0.11, "key shift up")]
        elif cmd in ("type", "ftype"):  # (TIGER reads the keyboard itself, not
            gap = 0.2 if cmd == "type" else 0.07  # through BASIC: key by key;
            for i, ch in enumerate(" ".join(args)):  # ftype: fast, ~14 a second;
                nm = {" ": "space", ".": "period", ",": "comma", "/": "slash", "-": "minus",
                      "|": "enter"}.get(ch, ch.lower())    # "|" is ENTER)
                tt = t + i * gap
                hold = 0.1 if cmd == "type" else 0.035
                if ch.isupper():
                    steps += [(tt, "key shift down"), (tt + 0.01, "key %s down" % nm),
                              (tt + hold, "key %s up" % nm), (tt + hold + 0.01, "key shift up")]
                else:
                    steps += [(tt, "key %s down" % nm), (tt + hold, "key %s up" % nm)]
        else:
            sys.exit("%s:%d: %s?" % (script, n + 1, cmd))
    lines, now = [], 0.0
    for t, s in sorted(steps, key=lambda v: v[0]):
        if t > now:
            ms = round((t - now) * 1000)
            while ms > 60000:           # (2026-12-27) a wait of some minutes
                lines += ["wait 60000", "up"]   # never ends in XRoar: in minutes,
                                                # a step between them (the
                                                # button, up already)
                ms -= 60000
            lines.append("wait %d" % ms)
            now = t
        lines.append(s)
    isc = os.path.join(tmp, "input.txt")
    open(isc, "w").write("\n".join(lines) + "\n")
    cmd = [os.environ.get("XRDEV", "/tmp/xrdev/bin/xroar-dev"), "-headless", "-m", machine, "-ccr", os.environ.get("XRCCR", "none")] + (["-ram", "512"] if ramoff else []) + [
           "-type", os.environ.get("XRTYPE", "DOS|").replace("|", "\r"),
           "-joy-left" if left else "-joy-right", "script", "-input-script", isc, "-timeout", "%g" % end]
    srv = None
    if "--dw" in a:                     # (0.537) the disk on a DriveWire server
        dwlog = os.environ.get("DWLOG", os.path.join(tmp, "dw.log"))   # (tools/
        srv = subprocess.Popen([sys.executable, os.path.join(os.path.dirname(  # dwserve.py),
            os.path.abspath(__file__)), "dwserve.py"), "--log", dwlog, disk]
            + os.environ.get("DWMORE", "").split())   # (DWMORE: drives 1-3 too)  # HDB-DOS
        import time                     #   on the Becker port, as a FujiNet
        time.sleep(0.5)                 #   serves it (the bit banger there)
        if "--hdb" in a:                # HDB-DOS for DriveWire boots it
            cmd += ["-cart", "becker", "-cart-rom", os.environ.get("HDBROM", "hdbbck2"), "-cart-becker"]
        else:                           # (else Disk BASIC boots the same image
            cmd += ["-cart", "becker", "-cart-rom", "disk11", "-cart-becker", "-load", disk]  # from the floppy)
        print("dwserve log:", dwlog)
    else:
        cmd += ["-load", disk]
    ssc = ["-mpi-load-cart", "1=ssc"] if "--ssc" in a else []   # (0.599) Tandy's
    if "--o90" in a:                    # (0.606) or an Orchestra-90, or a Games
        ssc = ["-mpi-load-cart", "1=orch90"]    # Master Cartridge, in slot 1
    if "--gmc" in a:
        ssc = ["-mpi-load-cart", "1=gmc"]
    if "--psg" in a:                    # (0.746) the CoCoPSG's RAM, in slot 2
        ssc = ["-mpi-load-cart", "1=cocopsg"]   # (tools/xroar-patches/0002)
    if "--cocomax" in a:                # (2026-12-19) Colorware's CoCo Max
        ssc = ["-mpi-load-cart", "1=cocomax"]   # Hi-Res Input Module, slot 1
    if "--mooh" in a:                   # Speech/Sound Cartridge in slot 1
        cmd += ["-cart", "mpi", "-mpi-load-cart", "0=mooh", "-mpi-load-cart", "2=ide",
                "-mpi-load-cart", "3=rsdos", "-mpi-slot", "3"] + ssc
    elif ssc:
        cmd += ["-cart", "mpi"] + ssc + ["-mpi-load-cart", "3=rsdos", "-mpi-slot", "3"]
    elif os.environ.get("IDEHD") and "--ide1" in a:     # (0.738) IDE in slot 1,
        cmd += ["-cart", "mpi", "-mpi-load-cart", "1=ide",  # speech in 2, Disk
                "-mpi-load-cart", "2=ssc",               # BASIC in 3: a usual
                "-mpi-load-cart", "3=rsdos", "-mpi-slot", "3"]  # layout
    elif os.environ.get("IDEHD") and "--dw" not in a:   # (0.545) a hard drive:
        cmd += ["-cart", "mpi", "-mpi-load-cart", "2=ide",  # the IDE cartridge in
                "-mpi-load-cart", "3=rsdos", "-mpi-slot", "3"]  # slot 2, booting
    if os.environ.get("IDEHD"):         # from the floppy (IDEHD: its image, a
        hd = os.environ["IDEHD"]        # .vhd; copied, as the disk is,
        if "--keep" not in a:           #   unless --keep)
            hd = os.path.join(tmp, "hd.vhd")
            shutil.copy(os.environ["IDEHD"], hd)
        cmd += ["-load-hd0", hd]
    if os.environ.get("SDCHD"):         # (0.616) the CoCo SDC: the disk in its
        hd = os.environ["SDCHD"]        # drive 0 (booted as a floppy), SDCHD
        if "--keep" not in a:           # (a .dsk hard drive image) in its drive 1
            hd = os.path.join(tmp, "sdc.dsk")
            shutil.copy(os.environ["SDCHD"], hd)
        cmd += ["-cart", "cocosdc", "-cart-rom", os.environ.get("SDCROM", "disk11"), "-load-fd1", hd]
    if os.environ.get("MOOHSD"):        # (0.666) the MOOH's SD card: MOOHSD an
        hd = os.environ["MOOHSD"]       # image (tools/mksdimg.py); with --mooh
        if "--keep" not in a:
            hd = os.path.join(tmp, "sd.img")
            shutil.copy(os.environ["MOOHSD"], hd)
        cmd += ["-load-sd", hd]
    if os.environ.get("FD1"):           # (2026-12-30) a floppy in drive 1, used
        cmd += ["-load-fd1", os.environ["FD1"]]     # as it is: give it a copy
    if os.environ.get("XRCART"):        # (0.668) a cartridge by XRoar's name
        cmd[1:1] = ["-cart", os.environ["XRCART"]] + (["-cart-rom", os.environ["XRCARTROM"]] if os.environ.get("XRCARTROM") else [])  # (dragondos, ddos10)
    if os.environ.get("DISKROM"):       # (0.668) another Disk BASIC ROM
        dc = ["-cart", "dosx", "-cart-type", "rsdos", "-cart-rom", os.environ["DISKROM"]]
        if "3=rsdos" in cmd:            # (disk10: Disk BASIC 1.0, with
            cmd[cmd.index("3=rsdos")] = "3=dosx"    # XRTYPE='RUN"TIGER"|')
            cmd[1:1] = dc
        else:
            cmd += dc
    rc = subprocess.run(cmd + traps + extra).returncode
    if srv:
        srv.kill()
    sys.exit(rc)


if __name__ == "__main__":
    main()
