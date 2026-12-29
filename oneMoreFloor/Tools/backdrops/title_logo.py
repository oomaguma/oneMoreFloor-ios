# The title logo, hand-built from shapes, one logo pixel = one scene pixel.
import numpy as np
from PIL import Image,ImageDraw
SS=8
hx=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],float)
# --- glyphs: each returns (width, [(polygon, ink?)...]) on a box 10 high, y down
def stem(x,w,y0=0,y1=10,f=.9,t=1.1):       # upright with flared feet
    return [(x-f,y0),(x+w+f,y0),(x+w,y0+t),(x+w,y1-t),(x+w+f,y1),(x-f,y1),(x,y1-t),(x,y0+t)]
def arm(x0,x1,y,h,up,dn):                  # crossbar ending in a wedge
    return [(x0,y),(x1-1.2,y),(x1,y-up),(x1+.15,y+h+dn),(x1-1.2,y+h),(x0,y+h)]
def curve(cx,cy,rx,ry,a0,a1,p=2,n=40):
    t=np.linspace(np.radians(a0),np.radians(a1),n); s=lambda v:np.sign(v)*np.abs(v)**(2/p); return [(cx+rx*s(np.cos(a)),cy+ry*s(np.sin(a))) for a in t]
def fantasy(c,big):
    w=2.1
    if c=='O': return 9.2,[(curve(4.6,5,4.6,5.35,0,360,1.75),1),(curve(4.6,5,2.05,3.7,0,360,1.35),0)]
    if c=='N': return 9.6,[(stem(1,1.7),1),(stem(7,1.7,-.2,10.6,.8),1),([(.2,0),(2.9,0),(8.7,8.2),(8.7,11.2),(7.6,10.2),(1.4,1.6)],1)]
    if c=='E': return 7.6,[(stem(1,w),1),(arm(2,7,0,1.55,0,1.3),1),(arm(2,6,4.2,1.4,.8,.8),1),(arm(2,7.4,8.45,1.55,1.5,0),1)]
    if c=='F': return 7.6,[(stem(1,w,0,10.8),1),(arm(2,8,0,1.65,.3,1.7),1),(arm(2,6.2,4.3,1.45,.8,.9),1)]
    if c=='L': return 7.4,[(stem(1,w),1),(arm(2,7.7,8.35,1.65,2.1,.2),1)]
    if c=='M': return 11.8,[(stem(1,1.7),1),(stem(9.1,1.9),1),([(.3,0),(3,0),(6.4,6),(5.9,9),(1.8,2)],1),([(11.6,0),(8.9,0),(5.5,6),(5.9,9),(10,2)],1)]
    if c=='R':
        leg=[(3.4,5.2),(5.6,4.9),(8.4,9),(10.8,10.2),(9.6,11.4),(7,10.9)] if big else [(3.4,5.2),(5.6,4.9),(7.6,8.8),(9.2,9.4),(8.8,10.2),(6.6,10.1)]
        return (9 if big else 8.6),[(stem(1,w),1),([(2,0),(4.8,0)]+curve(4.8,2.95,3.4,2.95,-90,90,2.2)+[(2,5.9)],1),([(3.1,1.5),(4.4,1.5)]+curve(4.4,2.95,1.35,1.45,-90,90)+[(3.1,4.4)],0),(leg,1)]
def word(font,text,h,gap,big,space=5,step=0):
    u=h/10; x=6.; parts=[]
    for i,c in enumerate(text):
        if c==' ': x+=space; continue
        w,ps=font(c,big); parts.append((x,i*step,ps)); x+=round(w*u)+gap
    W=int(x-gap+10); H=int(h+16+step*len(text)); m=np.zeros((H,W),bool)
    for x,dy,ps in parts:
        im=Image.new('L',(W*SS,H*SS)); d=ImageDraw.Draw(im)
        for p,ink in ps: d.polygon([((x+a*u)*SS,(6+dy+b*u)*SS) for a,b in p],fill=255 if ink else 0)
        m|=np.array(im).reshape(H,SS,W,SS).mean((1,3))>127
    return m
def shift(m,dx,dy):
    o=np.zeros_like(m); H,W=m.shape; o[max(0,dy):H+min(0,dy),max(0,dx):W+min(0,dx)]=m[max(0,-dy):H-max(0,dy),max(0,-dx):W-max(0,dx)]; return o
def inner(m,n):                            # how deep inside the letter each pixel is, up to n
    d=np.zeros(m.shape); e=m.copy()
    for _ in range(n): d+=e; e=e&shift(e,1,0)&shift(e,-1,0)&shift(e,0,1)&shift(e,0,-1)
    return d
def dress(m,cols,hi,lo,edge,deep,ext=3,bev=2):   # polished face, bevelled edges, solid sides, dark outline
    H,W=m.shape; Y,X=np.mgrid[:H,:W]; ys=np.where(m.any(1))[0]; t=np.clip((Y-ys.min())/(ys.max()-ys.min()),0,1)
    c=np.array([hx(q) for q in cols]); p=t*(len(c)-1); k=np.minimum(p.astype(int),len(c)-2); f=(p-k)[...,None]; face=c[k]*(1-f)+c[k+1]*f
    mix=lambda q,a:face*(1-a[...,None])+hx(q)*a[...,None]
    d=inner(m,bev+1); top=m&~(shift(m,0,1)&shift(m,1,0)); bot=m&~(shift(m,0,-1)&shift(m,-1,0)); rim=np.clip((bev+1-d)/bev,0,1)*m
    nx=shift(m,2,2).astype(float)-shift(m,-2,-2); face=mix(hi,np.clip(-nx,0,1)*rim*.75); face=mix(lo,np.clip(nx,0,1)*rim*.7)
    sheen=np.clip(1-abs((X*.8+Y)%64-20)/7,0,1)*.38; face=mix('#ffffff',sheen*m)                              # a slanting glint
    face=mix(hi,(top&~bot)*.9); face=mix(lo,(bot&~top)*.75)
    out=np.zeros((H,W,4)); drop=np.zeros_like(m); side=np.zeros((H,W,3))
    for i in range(ext,0,-1): s=shift(m,0,i); drop|=s; side[s]=hx(deep)*(1.45-.75*i/ext)
    full=m|drop; o=np.zeros_like(m)
    for dx in(-1,0,1):
        for dy in(-1,0,1): o|=shift(full,dx,dy)
    o|=shift(o,0,1); out[o]=[*hx(edge),255]; out[drop]=np.concatenate([side,np.full((H,W,1),255)],2)[drop]; out[m]=np.concatenate([face,np.full((H,W,1),255)],2)[m]
    return out.clip(0,255).astype('uint8')
def stack(a,b,over,W=164):
    H=a.shape[0]+b.shape[0]-over; o=Image.new('RGBA',(W,H)); 
    for im,y in((b,a.shape[0]-over),(a,0)):
        i=Image.fromarray(im); bb=i.getbbox(); i=i.crop((bb[0],0,bb[2],i.height)); o.alpha_composite(i,((W-i.width)//2,y))
    return o.crop(o.getbbox())
GOLD=(['#fffce0','#ffec90','#ffcc40','#f89c20','#c85414','#e87820','#ffb440'],'#ffffff','#7c2408','#160820','#9c3414')
IV=(['#ffffff','#f4f8ff','#c4d4f0','#8494c4','#b0b8e0','#e8e0f8'],'#ffffff','#38386c','#160820','#54407c')
LOGO=stack(dress(word(fantasy,'ONE MORE',19,2,0,6),*IV,ext=2),dress(word(fantasy,'FLOOR',33,1,1),*GOLD,ext=4),7)
if __name__=='__main__': LOGO.save('layers/title/logo.png')
