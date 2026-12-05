# vicemcp.py: GEOS 64 driven through vice-mcp (github.com/barryw/vice-mcp, built headless):
# JSON-RPC over HTTP; the pointer by poking GEOS's mouseXPos/mouseYPos, the button by
# the joystick's fire (port 1), keys by the matrix, pressed and released by hand (the
# tools' own timed release, key_press and type do not reach GEOS).  Leave 1.5 s after
# a key in geoWrite: it loses keys while it redraws.  DEL may act twice.
# Build: configure --enable-mcp-server --enable-headlessui --disable-pdf-docs
#  --disable-html-docs --without-pulse --without-alsa --disable-realdevice --without-flac
#  --without-vorbis --without-mpg123 --without-lame --without-gif --without-libcurl
#  --without-residfp   (needs libmicrohttpd-dev xa65 flex byacc dos2unix)
# X and DATA below say where the build and VICE's data directory are.
# Example: m=M("GEOS64.D64","APPS64.D64"); wait 25 s; m.click(293,72) drive B;
#  m.click(108,57) geoWrite; (38,7) file; (48,19) open; (103,87); (223,65) Open;
#  m.warp(False); m.click(110,97); m.type("ab"); m.key("RETURN"); m.shot("x.png")
import json, subprocess, time, urllib.request, os, base64
urllib.request.install_opener(urllib.request.build_opener(urllib.request.ProxyHandler({})))
X="/tmp/claude-0/vicemcp-src/build/src/x64sc"
DATA="/tmp/claude-0/vicemcp-src/vice-mcp-main/vice/data"
class M:
    def __init__(s, disk8, disk9=None, port=6511, warp=True):
        a=[X,"-default","-directory",DATA,"-mcpserver","-mcpserverport",str(port),"-sounddev","dummy"]
        if warp: a+=["-warp"]
        if disk9: a+=["-drive9type","1541","-9",os.path.abspath(disk9)]
        a+=["-autostart",os.path.abspath(disk8)]
        s.url="http://127.0.0.1:%d/mcp"%port; s.n=0
        s.p=subprocess.Popen(a,stdout=open("mcp.log","w"),stderr=subprocess.STDOUT,cwd=DATA+"/C64")
        for i in range(60):
            try: s.raw("tools/list",{}); break
            except Exception: time.sleep(0.5)
    def raw(s,method,params):
        s.n+=1
        r=urllib.request.Request(s.url,json.dumps({"jsonrpc":"2.0","id":s.n,"method":method,"params":params}).encode(),{"Content-Type":"application/json"})
        return json.loads(urllib.request.urlopen(r,timeout=20).read())
    def call(s,name,**args):
        r=s.raw("tools/call",{"name":name,"arguments":args})
        if "error" in r: raise RuntimeError("%s: %s"%(name,r["error"]))
        return r.get("result")
    def shot(s,name):
        s.call("vice.display.screenshot",path=os.path.abspath(name))
    def poke(s,addr,*v): s.call("vice.memory.write",address="$%04X"%addr,data=list(v))
    def point(s,x,y): s.poke(0x3a,x&255,x>>8,y)
    def quit(s): s.p.kill()
    def click(s,x,y,hold=0.15,after=0.5,port=1):
        s.point(x,y); time.sleep(0.1)
        s.call("vice.joystick.set",port=port,direction="center",fire=True); time.sleep(hold)
        s.call("vice.joystick.set",port=port,direction="center",fire=False); time.sleep(after)
    def key(s,k,hold=0.08,after=0.3,shift=False):
        # the tool's own timed release does not reach GEOS: press and release by hand
        # k: A-Z, 0-9, SPACE, RETURN, DEL, LEFT/RIGHT (CRSR, with shift=True for left), ...
        if shift: s.call("vice.keyboard.matrix",key="LSHIFT",pressed=True)
        s.call("vice.keyboard.matrix",key=k,pressed=True); time.sleep(hold)
        s.call("vice.keyboard.matrix",key=k,pressed=False)
        if shift: s.call("vice.keyboard.matrix",key="LSHIFT",pressed=False)
        time.sleep(after)
    def type(s,text,**kw):
        for c in text: s.key("SPACE" if c==" " else c.upper(),**kw)
    def warp(s,on): s.call("vice.machine.config.set",resources={"WarpMode":1 if on else 0})
def big(a,b):
    from PIL import Image
    Image.open(a).convert('RGB').resize((768,544),Image.NEAREST).save(b)
