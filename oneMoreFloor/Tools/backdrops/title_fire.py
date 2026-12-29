# Pixel fire that burns behind the title logo. A 32-frame loop, saved as one sheet.
import numpy as np
from PIL import Image
from title_logo import LOGO,hx
N=32; COLS=8; PX=2                       # frames, sheet columns, scene pixels per fire pixel
logo=LOGO; LW,LH=logo.size; PADX,UP,DN=17,36,6       # room for flames beside, above and below the logo
W,H=(LW+2*PADX+1)//2*2,(LH+UP+DN+1)//2*2; w,h=W//PX,H//PX
full=np.zeros((H,W),bool); full[UP:UP+LH,PADX:PADX+LW]=np.array(logo)[...,3]>0
src=full.reshape(h,PX,w,PX).mean((1,3))>.3
Y,X=np.mgrid[:h,:w].astype(float)
r=np.random.default_rng(3); G=[r.random((64,64)) for _ in range(4)]
def noise(x,y,g,py):                     # smooth noise that repeats every py cells going up
    xi,yi=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-xi,y-yi; u=u*u*(3-2*u); v=v*v*(3-2*v); a=lambda i,j:G[g][(yi+j)%py,(xi+i)%64]
    return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
# distance up from the nearest lettering below, with the edges softened so flames taper at the sides
D=np.full((h,w),99.)
for dx in range(-6,7):
    s=np.roll(src,dx,1); run=np.full(w,99.)
    for y in range(h-1,-1,-1): run=np.where(s[y],0,run+1); D[y]=np.minimum(D[y],run+(abs(dx)*1.25)**1.25)
B=np.tile(np.array([[0,2],[3,1]])/4-.375,(h//2+1,w//2+1))[:h,:w]
PAL=['#5a1034','#96203a','#d03c30','#f06c28','#ffa030','#ffd058']
fr=[]
for k in range(N):
    t=k/N; lean=D*.22                                 # the same wind that blows the cape pushes the flames left
    wob=(noise((X+lean)/9,Y/9+t*4,3,4)-.5)*5
    n=.62*noise((X+lean+wob)/5.2,Y/9+t*8,0,8)+.38*noise((X+lean-wob)/2.7,Y/5+t*16,1,16)
    v=1-D/(3+30*np.clip(n-.16,0,1)**1.35)              # tall tongues where the noise is high, gaps where it is low
    out=np.zeros((h,w,4),'uint8'); lv=np.clip(np.floor(v*len(PAL)*1.02+B*.7),-1,len(PAL)-1).astype(int)
    for i,c in enumerate(PAL): out[(lv==i)&(v>0)]=[*hx(c),255]
    big=out.repeat(PX,0).repeat(PX,1)
    m=full.copy()                                     # a dark halo round the letters keeps them easy to read
    for _ in range(2): q=m.copy(); q[1:]|=m[:-1]; q[:-1]|=m[1:]; q[:,1:]|=m[:,:-1]; q[:,:-1]|=m[:,1:]; m=q
    big[m]=[*hx('#1c0c20'),255]; fr.append(big)
sheet=np.concatenate([np.concatenate(fr[i:i+COLS],1) for i in range(0,N,COLS)],0); Image.fromarray(sheet).save('layers/title/fire.png')
