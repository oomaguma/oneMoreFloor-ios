# The title hero, drawn on the same coarse grid as the battle sprites: the Knight's own
# helmet and palette, one dark outline, big square pixels. New: the pose, sword and cape.
import numpy as np
from PIL import Image
C=4; GW,GH=42,27      # one sprite pixel = 4 art pixels; grid size in sprite pixels
PAL=dict(W='ffffff',a='1f1a1a',b='b16363',c='943838',d='2e2e2e',e='7f909a',f='9badb7',g='c5d0d5',h='425c6b',i='6f828d',j='607581',k='0e2838',m='07161f',q='672020',r='8f3838',p='b7c6cc',s='c2d2db',v='805121',V='5a3418',w='a9c1c9',x='e8f1f4',y='c8963c',o='516977',n='431a0b',D='4a1518')
rgb=lambda ch:[int(PAL[ch][k:k+2],16) for k in(0,2,4)]
HEAD=['..aaaaaa..','..adefgfa.','aahiaaaaaa','ajiaefggfa','ajaekekeka','ahijmjmema','ahijmjmema','.aajjiefja','..aaaaaaa.']
BODY=['..bcrrcb....','.efaccbafg..','ohfapssaffe.','.hoapsfaaef.','...avyva....','..qrccrq....','..qrraqr....','..oh..jf....','..hj..if....','.nnn..nnn...']
SWORD=[(0,'.yy.'),(1,'.vV.'),(2,'.vV.'),(3,'yyyy')]+[(r,'.xo.' if r%4 else '.xw.') for r in range(4,12)]+[(12,'.w..')]
BX,BY=23,15           # where the body's top left sits
# One loop is 48 frames, about 4.3 seconds: four breaths, straight up and down, while the
# cape flaps. A light gust lifts the cape once a loop and a glint of light runs up the sword.
N=48
gust=lambda k:float(np.clip(0.6*np.sin(np.pi*np.clip(((k%N)-24)/18,0,1)),0,1))
spin=np.cumsum([0]+[1+1.1*gust(k) for k in range(N)]); spin=spin[:-1]/spin[-1]*8*2*np.pi     # the cape waves 8 times a loop, faster in the gust
down=lambda k:1 if (k%12)>=6 else 0      # breathing out: the body settles by one sprite pixel
# The drawing above says what each block is made of; this paints it. Each material has its own
# ramp from shadow to light. The moon is behind and above, so tops and left edges catch it.
hx=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],float)
def blend(t,cols):
    c=np.array([hx(q) for q in cols]); t=float(np.clip(t,0,1))*(len(c)-1); i=min(int(t),len(c)-2); return c[i]+(c[i+1]-c[i])*(t-i)
CLOTH=['#2a0820','#5a0c28','#941630','#d02c34','#f45c40','#ffa468']; METAL=['#141a3c','#2c4270','#5078a4','#88b0cc','#c8e4f0','#ffffff']
GOLD=['#7a3414','#c87420','#ffb838','#fff0a0']; LEATHER=['#20101c','#4a2420','#7c4428']; GLASS=['#040a1c','#0a2844','#1c5478']
KIND={**{c:(CLOTH,v) for c,v in dict(b=.80,c=.58,r=.45,q=.26,D=.12).items()},**{c:(METAL,v) for c,v in dict(h=.22,o=.30,j=.36,i=.44,e=.54,f=.66,w=.72,p=.76,s=.82,g=.86,x=.95,W=1).items()},
      **{c:(LEATHER,v) for c,v in dict(d=.2,n=.35,V=.5,v=.85).items()},'y':(GOLD,.6),**{c:(GLASS,v) for c,v in dict(l=.4,k=.75,m=.1).items()}}
def shade(g,ph):
    im=np.zeros((GH,GW,4),'uint8'); solid=g!='.'
    at=lambda y,x:0<=y<GH and 0<=x<GW and solid[y,x]
    for y in range(GH):
        for x in range(GW):
            c=g[y,x]
            if c=='.': continue
            if c=='a':     # the outline glows where moonlight wraps round it, and stays dark below
                up=not at(y-1,x) or not at(y,x-1); lo=not at(y+1,x); p=hx('#6a2c50') if up and not lo and y<BY+3 else hx('#1a0c28') if not up else hx('#321638')
            else:
                cols,v=KIND[c]; v+=.10*(.5-y/GH)
                if cols is CLOTH and x<BX and y>=BY-2: v+=.10*np.sin(ph+(x-BX)*.55+.6)-.05*((y-BY)/8)      # folds roll along the cape
                if g[y-1,x]=='a' and y>0: v+=.09
                if g[y,x-1]=='a': v+=.05
                if y<GH-1 and g[y+1,x]=='a': v-=.09
                p=blend(v,cols)
            im[y,x]=[*np.clip(p,0,255).astype(int),255]
    return im
def frame(k):
    g=np.full((GH,GW),'.'); part=np.zeros((GH,GW),bool); ph=spin[k]; G=gust(k); dn=down(k)       # the head follows the body a frame late, which reads as weight
    hd=down(k-1)
    def put(x,y,ch):
        if 0<=x<GW and 0<=y<GH and ch!='.': g[y,x]=ch; part[y,x]=1
    def lines(inner=True):   # one dark edge round the part just drawn, over whatever is behind it
        m=part.copy(); o=np.zeros_like(m); o[1:]|=m[:-1]; o[:-1]|=m[1:]; o[:,1:]|=m[:,:-1]; o[:,:-1]|=m[:,1:]; g[o&~m]='a'; part[:]=0
    # cape: columns of cloth stepping up and down as a wave runs along it
    L=18+int(round(2*G))
    for n in range(L):
        x=BX+3-n; u=n/(L-1); wv=np.sin(ph-n*.55); top=BY+dn+.2-u*(.6+2.6*G)+wv*(1.35+.75*G)*u**.7; hgt=4+2.8*u**.8
        t,b=int(round(top)),int(round(top+hgt))
        m=L-1-n; cut=set() if m>2 else {t+2} if m==2 else {t+2,t+3} if m==1 else {t,t+2,t+3,t+4}      # the end is torn into two tails
        fold=np.cos(ph-n*.55)       # which way this bit of cloth faces
        for y in range(t,b):
            v=(y-t)/max(1,b-t-1); ch='b' if y==t and fold>-.3 else 'c'
            if v>.42+.12*fold: ch='r' if fold>0 else 'q'
            if v>.8: ch='q' if fold>.2 else 'D'
            if y not in cut: put(x,y,ch)
    lines()
    for r,row in enumerate(BODY):
        if dn and r==8: continue                      # knees bend: one row of leg folds away
        for c,ch in enumerate(row): put(BX+c,BY+r+(dn if r<8 else 0),ch)
    lines()
    for r,row in SWORD:
        for c,ch in enumerate(row): put(BX+11+c,BY-3+r,ch)
    lines()
    gl=11-(k-2) if 2<=k<=10 else None                    # a glint climbs the blade, then sparks on the guard
    if gl is not None and gl>=4:
        for c in(1,2): put(BX+11+c,BY-3+gl,'W')
    if k in(10,11): [put(BX+13+a,BY+b,'W') for a,b in((0,0),(1,0),(-1,0),(0,-1),(0,1),(2,0),(-2,0))]
    if dn: put(BX+9,BY+2,'e')
    for x,y,ch in((9,1,'e'),(10,1,'f'),(11,0,'f'),(12,0,'g'),(13,0,'e'),(11,1,'e'),(12,1,'f'),(13,1,'j'),(10,0,'a'),(14,0,'a'),(14,1,'a'),(11,-1,'a'),(12,-1,'V'),(9,2,'a'),(10,2,'a')): put(BX+x,BY+y,ch)   # gauntlet round the grip
    part[:]=0
    # plume, same wave, thinner
    hx,hy=BX+1,BY-9+hd
    for n in range(8):
        x=hx+5-n; wv=np.sin(ph+1-n*.75); t=int(round(hy-2+.12*n*n*.6+wv*(.9+.6*G)*(n/7)**.8-G*n*.12)); th=2 if n<1 or n>5 else 3
        for y in range(t,t+th): put(x,y,'b' if y==t else 'c' if y<t+2 else 'q')
    lines()
    for r,row in enumerate(HEAD):
        for c,ch in enumerate(row): put(hx+c,hy+r,ch)
    return shade(g,ph)
fr=[frame(k) for k in range(N)]
# One sheet, 8 frames across and 6 down.
Image.fromarray(np.concatenate([np.concatenate(fr[r*8:r*8+8],1) for r in range(6)],0)).save('layers/title/knight.png')
