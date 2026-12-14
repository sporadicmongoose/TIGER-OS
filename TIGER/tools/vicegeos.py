# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# vicegeos.py (0.594): GEOS 64 driven in VICE for looking at geoWrite: x64sc on its
# own Xvfb display, the remote monitor for memory and screenshots (the pointer:
# mouseXPos $3A, mouseYPos $3C poked; a click: mouseData $8505 and pressFlag $39
# bit 5), xdotool for real key presses. See docs/TODO.md, "VICE".
# V(boot.d64, apps.d64); v.click(x,y); xkey(v,"a"); v.shot("f.png"); v.do("warp off")
import socket, subprocess, time, sys, os, re
class V:
    def __init__(s, disk8, disk9=None, port=6510, warp=True):
        s.disp=":%d"%(port-6400)
        s.xv=subprocess.Popen(["Xvfb",s.disp,"-screen","0","1024x768x24"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        time.sleep(1.0)
        os.environ["DISPLAY"]=s.disp
        a=["x64sc","-default","-sounddev","dummy","-remotemonitor","-remotemonitoraddress","ip4://127.0.0.1:%d"%port,
           "-autostart",disk8]
        if warp: a.insert(2,"-warp")
        if disk9: a+=["-drive9type","1541","-9",disk9]
        s.p=subprocess.Popen(a,stdout=open("vice.log","w"),stderr=subprocess.STDOUT)
        for i in range(60):
            try:
                s.s=socket.create_connection(("127.0.0.1",port),timeout=2); break
            except OSError: time.sleep(0.5)
        s.s.settimeout(3); time.sleep(0.3)
        s.run()                      # it stops on connect? make it run
    def _read(s):
        b=b""
        try:
            while True:
                d=s.s.recv(65536)
                if not d: break
                b+=d
                if re.search(rb"\(C:\$[0-9a-f]{4}\) $",b): break
        except socket.timeout: pass
        return b.decode("latin1")
    def cmd(s,*cs):
        out=""
        for c in cs:
            s.s.sendall((c+"\n").encode()); out+=s._read()
        return out
    def run(s):
        s.s.sendall(b"x\n"); time.sleep(0.05)
        try: s.s.recv(65536)
        except socket.timeout: pass
    def do(s,*cs):
        o=s.cmd(*cs); s.run(); return o
    def shot(s,name):
        p=os.path.abspath(name)
        if os.path.exists(p): os.remove(p)
        s.do('screenshot "%s" 2'%p)
    def poke(s,addr,*vals): return "> %04x %s"%(addr," ".join("%02x"%v for v in vals))
    def point(s,x,y): s.do(s.poke(0x3a,x&255,x>>8,y))
    def press(s): s.do(s.poke(0x8505,0x00), "> 39 %02x"%0x20)
    def release(s): s.do(s.poke(0x8505,0x80), "> 39 %02x"%0x20)
    def click(s,x,y,hold=0.15,after=0.5):
        s.point(x,y); time.sleep(0.1); s.press(); time.sleep(hold); s.release(); time.sleep(after)
    def quit(s):
        try: s.cmd("quit")
        except Exception: pass
        time.sleep(0.5); s.p.kill(); s.xv.kill()
def xkey(v,name,hold=0.08,after=0.2):
    """a real key press in the emulator's window (xdotool, XTEST)"""
    if not hasattr(v,"win"):
        ws=subprocess.check_output(["xdotool","search","--class","x64sc"]).split()
        v.win=ws[-1].decode()
        for w in ws:
            subprocess.call(["xdotool","windowfocus",w.decode()],stderr=subprocess.DEVNULL)
        subprocess.call(["xdotool","mousemove","300","300"])
        time.sleep(0.3)
    subprocess.call(["xdotool","keydown",name]); time.sleep(hold)
    subprocess.call(["xdotool","keyup",name]); time.sleep(after)
def big(a,b):
    from PIL import Image
    Image.open(a).convert('RGB').resize((768,544),Image.NEAREST).save(b)
