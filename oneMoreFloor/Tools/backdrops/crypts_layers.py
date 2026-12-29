# The Crypts, look B, cut into layers that tile sideways every 480 px so they can
# scroll forever. Nearer layers scroll faster; that difference is the depth.
from kit import *
import os
OUT='layers/crypts'; os.makedirs(OUT,exist_ok=True)
PAL=['#08060e','#110c1b','#1b142a','#2a2140','#3d3158','#574872','#7a6896','#a598ba','#0d1830','#142a3c','#214258','#34607a','#4f86a6','#7fb4c4','#b5cfc9','#e6f3e4','#4a2620','#96502a','#ffcf78']
P=np.array([hexc(p) for p in PAL])
def save(name,img,cover=None,spread=7):
    v=img+BAYER[...,None]*spread; d=(((v[:,:,None,:]-P)*np.array([.9,1.2,.8]))**2).sum(-1)
    rgb=P[d.argmin(-1)]; a=np.full((H,W),255.) if cover is None else np.where(cover>BAYER+.48,255,0)
    Image.fromarray(np.dstack([rgb,a]).astype('uint8')).save(f'{OUT}/{name}.png')
wave=lambda k,p:np.sin(2*np.pi*k*X/W+p)             # whole waves per tile, so edges always meet
wrap=lambda c:(X-c+W/2)%W-W/2                       # sideways distance that wraps round the tile
# 1 sky and moon: never scrolls, it's infinitely far away
MX,MY=240,134
sky=new('#0d1830'); t=np.clip(1-np.hypot(X-MX,Y-MY)/175,0,1)[...,None]; sky[:]=hexc('#0d1830')*(1-t)+hexc('#4f86a6')*t
glow(sky,MX,MY,58,'#7fb4c4',.7); paint(sky,np.hypot(X-MX,Y-MY)<23,'#dfeee0')
for dx,dy,q in((-8,-6,5),(7,6,4),(3,-11,2.5),(-7,9,2.5)): paint(sky,np.hypot(X-MX-dx,Y-MY-dy)<q,'#b5cfc9')
r=np.random.default_rng(4)
for x,y in zip(r.integers(0,W,60),r.integers(0,120,60)):
    if np.hypot(x-MX,y-MY)>62: sky[y,x]=hexc('#7fb4c4')
save('sky',sky)
# 2 clouds: drift by themselves, always
c=np.zeros((H,W))
for x,y,l,h in((60,104,52,4),(150,128,40,3),(255,96,58,4),(300,140,34,2.5),(395,122,60,4),(455,146,36,3),(210,150,40,2.5)):
    c=np.maximum(c,np.clip(1.5-np.abs(wrap(x))/l-np.abs(Y-y+1.5*wave(9,x))/h,0,1))
save('clouds',new('#4f86a6')*(1-.0)+0,c*.8)
# 3 far ridge with a ruined chapel
def spire(img,m,x,h,w,base):
    a=np.abs(wrap(x)); m|=(a<w/2)&(Y>base-h); m|=(a<(Y-(base-h-w*1.3))*.42)&(Y>base-h-w*1.3)&(Y<=base-h)
m=Y>159+4*wave(2,1)+2*wave(5,2)
for x,h,w in((198,24,9),(211,36,6),(283,20,11),(70,30,7),(83,17,14),(380,26,8),(440,18,12)): spire(None,m,x,h,w,163)
img=new('#34607a'); 
for x in(211,83,380): paint(img,(np.abs(wrap(x))<1)&(np.abs(Y-153)<2),'#ffcf78')
save('far',img,m*1.)
# 4 middle hill crowded with graves
def stone(m,x,y,w,h,cross):
    a=np.abs(wrap(x))
    if cross: m|=(a<1.6)&(Y>y-h)&(Y<y+6); m|=(np.abs(Y-(y-h*.68))<1.6)&(a<w)
    else: m|=(a<w)&(Y>y-h+np.clip(a-w+3,0,9))&(Y<y+6)
m=Y>170+3*wave(3,0)+1.5*wave(7,2)
for i in range(26): stone(m,i*W/26+(i*7%9),172+i%3,3+i%2,9+i*5%6,i%3==0)
g=np.clip((Y-168)/26,0,1)[...,None]; save('mid',hexc('#214258')*(1-g)+hexc('#34607a')*g,m*1.)
# 5 near hill: bigger stones, bare trees, iron railings
m=Y>182+2*wave(4,5)+wave(9,1)
for i in range(16): stone(m,i*W/16+(i*11%13),185,5+i%2,15+i*7%8,i%4==1)
def branch(x,y,a,l,w,k,seed):
    for t in np.arange(0,l,.5): m[(np.abs(wrap(x+np.cos(a)*t))<=w/2)&(np.abs(Y-(y-np.sin(a)*t))<=w/2)]=True
    if k:
        for j,o in((1,.55),(2,-.5)): branch(x+np.cos(a)*l,y-np.sin(a)*l,a+o+(float(noise(np.float64(seed),np.float64(k*7+j)))-.5)*.5,l*.72,max(w*.65,1),k-1,seed)
for x,s,sd in((196,19,2),(296,16,5),(50,20,4),(415,18,7)): branch(x,187,np.pi/2+(sd%2-.5)*.25,s,4,5,sd)
m|=(Y>176)&(Y<190)&(np.abs((X%8)-4)<.9)&(np.abs(wrap(120))<34); m|=(np.abs(Y-179)<.8)&(np.abs(wrap(120))<34)
save('near',new('#142a3c'),m*1.)
# 6 graveyard mist: drifts too, the other way from the clouds
c=.62*np.clip(1-np.abs(Y-180-3*wave(3,0))/9,0,1)*(.65+.35*wave(5,1)); save('mist',new('#7fb4c4'),c)
# 7 the colonnade: one window every 120 px, and holes where the glass is
FL=194; hw=46; q0=(X-240+60)%120-60; A=np.abs(q0)
def win(g): q=A/(hw+g); return (q<1)&(Y>86-(58+g)*np.sqrt(np.clip(1-q**1.45,0,1)))&(Y<180+g*.5)
row=np.floor(Y/9); ox=X+(row%2)*10; col=np.floor(ox/20)%24
n=noise(col,row,4); mo=((ox%20)<1)|((Y%9)<1); top=((Y%9)>=1)&((Y%9)<2)
img=hexc('#33294a')*(.75+.35*n[...,None]); img=np.where(top[...,None],img*1.2,img); img=np.where(mo[...,None],hexc('#150f22'),img)
paint(img,win(9),'#150f22'); paint(img,win(7),'#54466f'); paint(img,win(2),'#8fb4bd')
frame=(np.abs(A-30)<1.1)&(Y>64)|(np.abs(np.hypot(q0,Y-56)-13)<1.3)|(np.abs(Y-70)<1.3)
paint(img,win(0)&frame,'#110c1b')
paint(img,(Y>=180)&(Y<186),'#6b5a88'); paint(img,(Y>=180)&(Y<181),'#a5b9c4'); paint(img,(Y>=186)&(Y<FL),'#2a2140')
d=(X-240)%120-60; pil=(np.abs(d)<7)&(Y<FL); img[pil]=(hexc('#5f4f7c')*(1-.6*np.abs(d+2)/9)[...,None])[pil]
for y0,h_,w_ in((82,5,10),(FL-8,8,11)): b=(np.abs(d)<w_)&(Y>=y0)&(Y<y0+h_); paint(img,b,'#4a3c64'); paint(img,b&(Y<y0+1),'#8d7aa8')
lan=np.clip(1-np.hypot(d,Y-150)/26,0,1)**2; img+=(lan*.55)[...,None]*hexc('#a85a20')
paint(img,(np.abs(d)<4)&(np.abs(Y-150)<6),'#110c1b'); paint(img,(np.abs(d)<2.6)&(np.abs(Y-150)<4),'#ffcf78'); paint(img,(np.abs(d)<1)&(np.abs(Y-151)<2),'#e6f3e4'); paint(img,(np.abs(d)<1)&(Y>138)&(Y<144),'#110c1b')
save('wall',img,((Y<FL)&~(win(0)&~frame))*1.)
# 8 floor, drawn "unrolled": x counts window bays, y is already in perspective.
# The game stretches each row by its nearness, so near stones slide past faster.
FW=1440; fx,fy=np.meshgrid(np.arange(FW)/360.,np.arange(76.)); s=1+fy/40; lr=np.log(fy+14)*5.5; rw=np.floor(lr)
u=fx*4+rw*.5; cell=np.floor(u)%16; n=noise(cell,rw,9)
lit=np.clip((.30-np.abs((fx%1)-.5))*14,0,1)*(1-np.clip(fy/52,0,1))*(np.abs((fx%1)-.5)>.02)
col=hexc('#2c2340')*(.75+.42*n[...,None]); col=np.where(((lr%1)>.13)[...,None]&((lr%1)<.3)[...,None],col*1.18,col)
col=col*(1-.55*lit[...,None])+hexc('#5f93a8')*.55*lit[...,None]
j=((lr%1)<.13)|((u%1)*30*s<1.2); col=np.where(j[...,None],hexc('#120d1d'),col); col*=(1-.5*np.clip((fy-14)/62,0,1))[...,None]
d=((((col+0)[:,:,None,:]-P)*np.array([.9,1.2,.8]))**2).sum(-1); Image.fromarray(P[d.argmin(-1)].astype('uint8')).save(f'{OUT}/floor.png')
# 9 a thin veil of mist in front of everything
c=.34*np.clip(1-np.abs(Y-226-5*wave(2,1))/16,0,1)*(.5+.5*wave(3,2)); save('veil',new('#4f86a6'),c)
