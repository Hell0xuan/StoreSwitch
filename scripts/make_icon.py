#!/usr/bin/env python3
# Orbit icon: black bg, white orbit ring, grey glass sphere. Pure stdlib PNG.
import math, struct, zlib, os
S=1024; cx=cy=S/2
rows=[]
for y in range(S):
    row=bytearray([0])
    for x in range(S):
        dx=(x-cx)/S; dy=(y-cy)/S
        # bg #0a0a0a with faint top glow
        glow=max(0.0,1-math.hypot(dx,dy+0.35)*1.6)*28
        r=g=b=int(10+glow)
        # orbit ellipse ring, rotated -24deg
        a=math.radians(24); u=dx*math.cos(a)-dy*math.sin(a); v=dx*math.sin(a)+dy*math.cos(a)
        e=math.hypot(u/0.42, v/0.16)
        if abs(e-1)<0.018:
            r=g=b=245
        elif abs(e-1)<0.035:
            r=g=b=max(r,120)
        # sphere
        d=math.hypot(dx,dy)
        if d<0.19:
            t=max(0.0,1-d/0.19)
            hi=max(0.0,1-math.hypot(dx+0.07,dy+0.08)/0.13)
            val=int(38+120*t+95*hi)
            r=g=b=min(255,val)
        # satellite dot on ring
        if math.hypot(x-0.80*S,y-0.30*S)<26:
            r=g=b=255
        row+=bytes((r,g,b))
    rows.append(bytes(row))
raw=b"".join(rows)
def chunk(t,data):
    c=struct.pack(">I",len(data))+t+data
    return c+struct.pack(">I",zlib.crc32(t+data)&0xffffffff)
png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",S,S,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw,6))+chunk(b"IEND",b"")
out=os.path.join(os.path.dirname(__file__),"..","StoreSwitch","Assets.xcassets","AppIcon.appiconset","icon-1024.png")
open(os.path.normpath(out),"wb").write(png)
print("wrote",os.path.normpath(out),len(png))
