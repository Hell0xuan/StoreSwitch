#!/usr/bin/env python3
# Halo icon: light background, graphite glass ring, satellite dot. Pure stdlib PNG.
import math, struct, zlib, os
S=1024; cx=cy=S/2; rows=[]
for y in range(S):
    row=bytearray([0])
    for x in range(S):
        dx=(x-cx)/S; dy=(y-cy)/S
        bg=int(252-14*(y/S)); r=g=b=bg
        d=math.hypot(dx,dy); ang=math.atan2(dy,dx)
        u=abs(d-0.285)/0.052
        if u<1:
            light=0.5+0.5*math.cos(ang+2.35)
            base=150-125*(light**1.2)
            tube=math.sqrt(max(0.0,1-u*u))
            val=int(base*(1.15-0.35*tube))
            spec=max(0.0,1-abs(u-0.45)/0.25)*(max(0.0,math.cos(ang+2.35))**8)
            val=max(0,val-int(60*spec))
            r=g=b=min(r,val)
        sx,sy=cx+0.285*S*math.cos(-0.7),cy+0.285*S*math.sin(-0.7)
        sd=math.hypot(x-sx,y-sy)
        if sd<30: r=g=b=248
        if sd<17: r=g=b=20
        row+=bytes((r,g,b))
    rows.append(bytes(row))
raw=b"".join(rows)
def chunk(t,data):
    return struct.pack(">I",len(data))+t+data+struct.pack(">I",zlib.crc32(t+data)&0xffffffff)
png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",S,S,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw,6))+chunk(b"IEND",b"")
out=os.path.normpath(os.path.join(os.path.dirname(__file__),"..","StoreSwitch","Assets.xcassets","AppIcon.appiconset","icon-1024.png"))
open(out,"wb").write(png); print("wrote",out,len(png))
