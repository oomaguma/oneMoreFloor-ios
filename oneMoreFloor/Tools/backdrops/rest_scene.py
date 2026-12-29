# The rest stop after a boss (see RestCampScene.swift): a camp in the boss's room.
# One picture per level. The room behind is the level's own boss room, seen dark,
# and the floor in front is lit by the fire. One pixel here is one hero pixel.
#
#   python rest_scene.py <Assets.xcassets>      (run after the backdrops are in place)
#
# The fire is at (FX, FY). RestCampScene.swift has the same numbers.
import os, sys, numpy as np
from PIL import Image
OUT='layers/camp'; os.makedirs(OUT, exist_ok=True)
CAT=sys.argv[1]; W,H=480,300; FX,FY,LIP=250,222,190     # the fire, and where wall meets floor
Y,X=np.mgrid[:H,:W].astype(float)
hx=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],float)
def cell(i,j,s): n=np.sin(i*127.1+j*311.7+s*74.7)*43758.5453; return n-np.floor(n)
def vn(x,y,k,s):
    u,v=x/k,y/k; i,j=np.floor(u),np.floor(v); u,v=u-i,v-j; u,v=u*u*(3-2*u),v*v*(3-2*v)
    return (cell(i,j,s)*(1-u)+cell(i+1,j,s)*u)*(1-v)+(cell(i,j+1,s)*(1-u)+cell(i+1,j+1,s)*u)*v
def over(d,a,y0):
    h=min(a.shape[0],H-y0); k=a[:h,:,3:]/255; d[y0:y0+h]=d[y0:y0+h]*(1-k)+a[:h,:,:3]*k
def ring(m):
    o=np.zeros_like(m); o[1:]|=m[:-1]; o[:-1]|=m[1:]; o[:,1:]|=m[:,:-1]; o[:,:-1]|=m[:,1:]; return o&~m
def stroke(x1,y1,x2,y2,w):
    dx,dy=x2-x1,y2-y1; t=np.clip(((X-x1)*dx+(Y-y1)*dy)/(dx*dx+dy*dy),0,1); return np.hypot(X-x1-t*dx,Y-y1-t*dy)<w
def log(x1,x2,y,r,k):                                  # a seat: a bark roll lying along the ground
    p=np.zeros((H,W,4)); m=stroke(x1,y,x2,y+.01,r); v=(Y-y+r)/(2*r)
    cols=np.array([hx(c) for c in('#e8a060','#a86444','#6c3c34','#3c2028','#241420')]); q=np.clip(v*4,0,3.99); i=q.astype(int); f=(q-i)[...,None]
    c=cols[i]*(1-f)+cols[np.minimum(i+1,4)]*f; c=c*(.82+.36*vn(X,Y*5,6,8))[...,None]*k
    p[m]=np.concatenate([c,np.full((H,W,1),255.)],2)[m]; p[ring(m)]=[*hx('#140c14'),255]
    ex=x2 if abs(x2-FX)<abs(x1-FX) else x1; e=np.hypot((X-ex)/(r*.6),(Y-y)/r); p[e<1]=[*hx('#e0ac6c'),255]; p[(e<.62)&(e>.36)]=[*hx('#a86c44'),255]
    return p
def scene(zone,room='_boss'):
    img=np.zeros((H,W,3))
    for n in('sky','clouds','far','mid','near','mist','wall'):
        a=np.array(Image.open(f'{CAT}/Backdrops/{zone}{room}_{n}.imageset/{zone}{room}_{n}.png').convert('RGBA')).astype(float)
        over(img,np.roll(a,FX-240,1),LIP-194 if LIP>=194 else 0)
    if LIP<194: img[:]=np.roll(img,LIP-194,0)
    fl=np.array(Image.open(f'{CAT}/Backdrops/{zone}{room}_floor.imageset/{zone}{room}_floor.png').convert('RGB')).astype(float).mean((0,1))
    d=np.hypot((X-FX)/1.25,(Y-FY+4)*1.0); glow=np.clip(1-d/150,0,1)
    # the room is dark, and the fire warms whatever is close to it
    lum=img@np.array([.3,.59,.11]); cool=img*.46+lum[...,None]*np.array([.02,.03,.08])
    img=cool*(1+glow[...,None]*np.array([1.5,.75,.3]))+glow[...,None]**2*np.array([46,17,3])
    # the floor: big worn slabs, in the level's own colour until the light takes over
    g=Y>=LIP; z=(Y-LIP+7)/7; u=(X-FX)/np.sqrt(np.maximum(z,.1))/15; v=np.sqrt(np.maximum(Y-LIP,0))*1.05
    row=np.floor(v); u=u+(row%2)*.5; fu,fv=u-np.floor(u),v-row; slab=cell(np.floor(u),row,3)
    joint=(fu<.05)|(fv<.10); li=np.clip(1.08-np.hypot((X-FX)/1.5,(Y-FY-2)*1.5)/118,0,1)**1.25
    base=np.clip(fl/max(fl.max(),1)*62,14,70)*(.66+.34*slab)[...,None]*(.86+.28*vn(X,Y*2,5,5))[...,None]
    warm=np.array([hx(c) for c in('#0c0a1a','#2c1a34','#6c3440','#b86040','#f0a050','#ffd088')]); q=np.clip(li*(.82+.22*slab)*4.6,0,4.99); i=q.astype(int); f=(q-i)[...,None]
    w=warm[i]*(1-f)+warm[i+1]*f; k=np.clip(li*2.1,0,1)[...,None]; c=base*(1-k)+w*k
    c=np.where(joint[...,None],c*.62,c); c=c*np.clip(1.18-(Y-LIP)/170,.4,1)[...,None]; img[g]=c[g]
    # soft shadows, thrown away from the fire: hero on the left, friend's seat on the right
    for s in(-1,1):
        sh=np.clip(1-np.hypot((X-FX-s*46)/30,(Y-FY-9)/5.5),0,1)*1.3; img*=1-np.clip(sh,0,.62)[...,None]*g[...,None]
    # stones round the fire
    for n in range(12):
        a=n/12*2*np.pi+.2; x,y=FX+15*np.cos(a),FY+1+5.5*np.sin(a); m=np.hypot((X-x)/3.4,(Y-y)/2.5)<1; img[ring(m)]=hx('#140c14'); img[m]=hx('#75606a'); img[m&((X-x)*np.cos(a)+(Y-y)*np.sin(a)<-.3)]=hx('#ffb068')
    # a little tent at the left, with the light catching its near edge
    tx,ty,th=FX-96,LIP+16,54
    for side in(0,1):
        t=(Y-(ty-th))/th; ok=(t>0)&(t<1)
        if side==0: m=ok&(X<=tx+t*0)&(X>tx-46-8*t)&(X>tx-46+(1-t)*2); m&=(Y>ty-th+(tx-X)*.10)
        else: m=ok&(np.abs(X-tx-0)<t*31)
        s=(X-tx)/(31*np.maximum(t,.02)); fold=.5+.5*np.sin((s*5 if side else X*.42)+t*2)
        k=(.40+.24*fold+.3*(s*.5+.5) if side else .20+.12*fold)*(.75+.4*t)
        c=np.array([hx('#2a1026'),hx('#8c2c38'),hx('#f08850')]); q=np.clip(k*2,0,1.99); i=q.astype(int); f=(q-i)[...,None]; col=c[i]*(1-f)+c[i+1]*f
        st=(np.abs(s)>.8) if side else ((X.astype(int)//9)%3==0); col=np.where(st[...,None],col*.45+hx('#f0c890')*(k[...,None])*.62,col)
        img[ring(m)]=hx('#140c14'); img[m]=col[m]
        if side:
            dr=(t>.3)&(t<1)&(np.abs(X-tx)<(t-.3)*17); e=np.clip(1-np.hypot((X-tx)/12,(Y-ty+8)/24),0,1)[...,None]; img[dr]=(hx('#160a18')*(1-e)+hx('#c8643a')*e)[dr]
    m=stroke(tx,ty-th-5,tx,ty-th+2,.9); img[m]=hx('#b07c4c')
    # edges of the picture fall away into the dark
    img*=np.clip(1.22-np.abs(X-FX)/330,.35,1)[...,None]
    return img
for zone in('entrance','crypts','orc','sunken','abyss','citadel','hellgate'):
    Image.fromarray(scene(zone).clip(0,255).astype('uint8')).save(f'{OUT}/rest_{zone}.png')
# A new player's first camp comes on floor 5, before any boss. It gets the ordinary
# hall, so the boss room stays a surprise.
Image.fromarray(scene('entrance','').clip(0,255).astype('uint8')).save(f'{OUT}/rest_hall.png')
# The log seat on the left. The game mirrors it for the right.
seat=log(FX-60,FX-30,FY+9,4.4,1.)[FY+2:FY+16,FX-66:FX-24]
Image.fromarray(seat.clip(0,255).astype('uint8')).save(f'{OUT}/rest_log.png')
