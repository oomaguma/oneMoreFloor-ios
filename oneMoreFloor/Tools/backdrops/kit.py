# kit.py: the shared pixel-art toolbox. Scenes paint in smooth colour first,
# then finish() snaps everything to one small palette with ordered dithering,
# which is what makes it read as pixel art instead of a shrunken painting.
import numpy as np
from PIL import Image
import os
W,H=int(os.environ.get("AW",480)),int(os.environ.get("AH",270))
Y,X=np.mgrid[0:H,0:W].astype(float)
def hexc(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
B4=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-0.47
BAYER=np.tile(B4,(H//4+1,W//4+1))[:H,:W]
def noise(ix,iy,seed=0):
    # a stable random number per integer cell: same brick, same shade, every run
    n=np.sin(ix*127.1+iy*311.7+seed*74.7)*43758.5453
    return n-np.floor(n)
def new(c): return np.ones((H,W,3))*hexc(c)
def paint(img,m,c,a=1.0):
    c=hexc(c) if isinstance(c,str) else np.asarray(c,float)
    a=(m*a)[...,None]; img[:]=img*(1-a)+c*a
def glow(img,cx,cy,r,c,s=1.0,sq=1.0,m=1.0):
    d=np.hypot(X-cx,(Y-cy)*sq)/r
    img+= (np.clip(1-d,0,1)**2*s*m)[...,None]*hexc(c)
def bricks(x,y,bw,bh,seed=0):
    # running-bond bricks: per-brick shade, plus mortar / top-lit / bottom-shade masks
    r=np.floor(y/bh); ox=x+(r%2)*bw/2; c=np.floor(ox/bw)
    fx=ox-c*bw; fy=y-r*bh
    return noise(c,r,seed),(fx<1)|(fy<1),(fy>=1)&(fy<2),(fy>=bh-1)
def sprite(img,x,y,rows,pal,flip=False):
    for j,r in enumerate(rows):
        for i,ch in enumerate(r[::-1] if flip else r):
            if ch in pal and 0<=y+j<H and 0<=x+i<W: img[y+j,x+i]=hexc(pal[ch])
def finish(img,pal,path,spread=14):
    P=np.array([hexc(p) for p in pal]); v=img+BAYER[...,None]*spread
    w=np.array([.9,1.2,.8]); d=(((v[:,:,None,:]-P)*w)**2).sum(-1)
    Image.fromarray(P[d.argmin(-1)].astype('uint8')).save(path)
def hall(vy,E,arch,zfar,steps=260,x0=240.,scale=66.):
    # march every pixel's ray down a corridor until it meets floor, wall or vault.
    # Returns kind (0 open end, 1 floor, 2 wall, 3 vault), depth and hit point.
    dx=(X-x0)/scale; dy=(Y-vy)/scale
    kind=np.zeros((H,W),int); Z=np.full((H,W),float(zfar))
    for z in np.geomspace(1,zfar,steps):
        u=dx*z; v=-dy*z; o=kind==0
        fl=o&(v<-E); wa=o&~fl&(np.abs(u)>1); va=o&~fl&~wa&(v>arch(u))
        for m,k in((fl,1),(wa,2),(va,3)): kind[m]=k; Z[m]=z
    return kind,Z,dx*Z,-dy*Z
SKULL=[".wwwww.","wwwwwww","wkkwkkw","wkkwkkw","wwwkwww",".wwwww.",".wkwkw."]
