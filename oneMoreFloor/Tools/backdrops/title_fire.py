# Pixel fire that burns behind the title logo. A 32-frame loop, saved as one sheet.
import numpy as np
from PIL import Image
from title_logo import LOGO,hx
N=32; COLS=8; PX=1                       # frames, sheet columns, scene pixels per fire pixel
logo=LOGO; LW,LH=logo.size; PADX,UP,DN=17,36,22      # room for flames beside, above and below the logo
W,H=(LW+2*PADX+1)//2*2,(LH+UP+DN+1)//2*2; w,h=W//PX,H//PX
full=np.zeros((H,W),bool); full[UP:UP+LH,PADX:PADX+LW]=np.array(logo)[...,3]>0
src=full.reshape(h,PX,w,PX).mean((1,3))>.3
Y,X=np.mgrid[:h,:w].astype(float)
r=np.random.default_rng(3); G=[r.random((64,64)) for _ in range(4)]
def noise(x,y,g,py):                     # smooth noise that repeats every py cells going up
    xi,yi=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-xi,y-yi; u=u*u*(3-2*u); v=v*v*(3-2*v); a=lambda i,j:G[g][(yi+j)%py,(xi+i)%64]
    return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
# the bed of the fire: a shallow bowl hanging below the lettering, so the flames wrap round
# underneath it and curve away instead of stopping at a flat line
cx=PADX+LW/2-.5; bowl=UP+LH-13+27*np.sqrt(np.clip(1-((X-cx)/(LW/2+11))**2,0,1))
src|=(Y>UP+LH-14)&(Y<bowl+6)
# distance up from the nearest lettering or bed below, with the edges softened so flames taper at the sides
# and start narrow at the bottom, curling out round the letters instead of ending in a flat line
D=np.full((h,w),99.)
for dx in range(-12,13):
    s=np.roll(src,dx,1); run=np.full(w,99.)
    for y in range(h-1,-1,-1): run=np.where(s[y],0,run+1); D[y]=np.minimum(D[y],run+(abs(dx)*.62)**1.25*2+4*np.maximum(0,abs(dx)-1-run*.7))
PAL=np.array([hx(q) for q in('#3c0c3c','#7c1438','#c82430','#f45020','#ff8c24','#ffc848','#fff4b0')])
fr=[]
for k in range(N):
    t=k/N; lean=D*.22                                 # the same wind that blows the cape pushes the flames left
    wob=(noise((X+lean)/18,Y/18+t*4,3,4)-.5)*10
    n=.62*noise((X+lean+wob)/10.4,Y/18+t*8,0,8)+.38*noise((X+lean-wob)/5.4,Y/10+t*16,1,16)
    v=1-D/(6+60*np.clip(n-.16,0,1)**1.35)              # tall tongues where the noise is high, gaps where it is low
    v=v*np.clip((bowl-Y)/21+(noise(X/7,Y/9+t*8,3,8)-.5)*.75+(noise(X/3.2,Y/5+t*16,1,16)-.5)*.3+.05,0,1)**.8   # cooler and ragged toward the underside
    v=v*np.clip(np.minimum(X,W-1-X)/9,0,1)                # and gone before the sides of the picture
    v=np.clip(v+(noise((X+lean)/4,Y/5+t*24,2,24)-.5)*.16,0,1)*(v>0); p=v**.85*(len(PAL)-1); i=np.minimum(p.astype(int),len(PAL)-2); u=(p-i)[...,None]
    big=np.concatenate([PAL[i]*(1-u)+PAL[i+1]*u,(np.clip(v*4.2,0,1)*255)[...,None]],2).astype('uint8')
    m=full.copy()                                     # a dark halo round the letters keeps them easy to read
    for _ in range(2): q=m.copy(); q[1:]|=m[:-1]; q[:-1]|=m[1:]; q[:,1:]|=m[:,:-1]; q[:,:-1]|=m[:,1:]; m=q
    big[m]=[*hx('#160820'),255]; fr.append(big)
sheet=np.concatenate([np.concatenate(fr[i:i+COLS],1) for i in range(0,N,COLS)],0); Image.fromarray(sheet).save('layers/title/fire.png')
