# The campfire: a 32-frame loop in the title fire's colours, drawn at the heroes' pixel size.
# Saved as one sheet, 8 frames across and 4 down, 34 x 46 each.
import numpy as np
from PIL import Image
N,COLS,w,h=32,8,34,46      # frames, columns, fire pixels
hx=lambda c:[int(c[i:i+2],16) for i in(1,3,5)]
Y,X=np.mgrid[:h,:w].astype(float); r=np.random.default_rng(3); G=[r.random((64,64)) for _ in range(4)]
def noise(x,y,g,py):                     # smooth noise that repeats every py cells going up, so the loop closes
    xi,yi=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-xi,y-yi; u=u*u*(3-2*u); v=v*v*(3-2*v); a=lambda i,j:G[g][(yi+j)%py,(xi+i)%64]
    return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
B=np.tile(np.array([[0,2],[3,1]])/4-.375,(h//2+1,w//2+1))[:h,:w]
PAL=['#5a1034','#96203a','#d03c30','#f06c28','#ffa030','#ffd058','#fff4b8']
BASE=38; cx=w/2-.5; fr=[]
sparks=[(r.random()*14-7,r.random(),r.integers(1,3),r.random()*6) for _ in range(9)]
for k in range(N):
    t=k/N; out=np.zeros((h,w,4),'uint8'); up=(BASE-Y)/34                 # 0 at the logs, 1 at the tips
    sway=(noise(X*0+3,Y/11+t*4,3,4)-.5)*9*np.clip(up,0,1)
    n=.6*noise((X+sway)/5,Y/8+t*8,0,8)+.4*noise((X-sway)/2.8,Y/5+t*16,1,16)
    half=13*np.clip(1-up,0,1)**.62*np.clip((up+.05)*9,0,1)             # a teardrop
    v=1-np.abs(X-cx-sway)/np.maximum(half,.1); v=v*1.05-(1-n)*(.5+.95*np.clip(up,0,1))+.40*(1-np.clip(up,0,1))
    lv=np.clip(np.floor(v*len(PAL)+B*.8),-1,len(PAL)-1).astype(int)
    for i,c in enumerate(PAL): out[(lv==i)&(half>.2)]=[*hx(c),255]
    for sx,ph,sp,sw in sparks:                                           # embers riding the heat
        q=(ph+t*sp)%1; x=int(cx+sx*(1+q)+2*np.sin(q*7+sw)); y=int(BASE-8-q*32)
        if 0<=x<w and 0<=y<h and not out[y,x,3]: out[y,x]=[*hx('#ffd058' if q<.5 else '#f06c28' if q<.8 else '#96203a'),255]
    # two crossed logs in front, glowing where they meet
    for d in(-1,1):
        for i in range(-12,13):
            xx=17+i; y=int(np.floor(BASE+1-d*i*.26+.5))
            for j,c in enumerate(('#e09058','#8c5040','#4a2830','#1a1018')):
                if y+j<h: out[y+j,xx]=[*hx('#ffb040' if abs(i)<2 and j<2 else '#d8a068' if abs(i)>10 and j<3 else c),255]
    fr.append(out)
sheet=np.concatenate([np.concatenate(fr[i:i+COLS],1) for i in range(0,N,COLS)],0)
Image.fromarray(sheet).save('layers/camp/fire.png',optimize=True)
