# The title hero: the same Knight as in battle. His helmet, armor and sword are read
# straight from Tools/hero_art/knight.py, so redrawing him there changes him here too. New
# for the title: the pose (sword planted, no shield), the streaming cape and plume,
# and the moonlight.
import os, sys
import numpy as np
from PIL import Image
TOOLS=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path[:0]=[f'{TOOLS}/enemy_art', f'{TOOLS}/hero_art']     # ahead of this folder, which has a kit.py of its own
import hero_kit
from knight import HELM, BODY, SWORD, LEGS, K
C=4; GW,GH=42,34      # one sprite pixel = 4 art pixels; grid size in sprite pixels
GAME={**K, **hero_kit.TRIM['common'], **hero_kit.MAGIC['common']}     # the colors he wears in battle, brass trim and all
BX,BY=23,18           # where the body's top left sits
# His sword, turned point down and a little shorter, so it can stand on the rock.
GRIP=['..9..']+['..n..']*4; BLADE=['78998']+['.'+r[::-1]+'.' for r in reversed(SWORD[:15])][6:]
# One loop is 48 frames, about 4.3 seconds: four breaths, straight up and down, while the
# cape flaps. A light gust lifts the cape once a loop and a glint of light runs up the sword.
N=48
gust=lambda k:float(np.clip(0.6*np.sin(np.pi*np.clip(((k%N)-24)/18,0,1)),0,1))
spin=np.cumsum([0]+[1+1.1*gust(k) for k in range(N)]); spin=spin[:-1]/spin[-1]*8*2*np.pi     # the cape waves 8 times a loop, faster in the gust
down=lambda k:1 if (k%12)>=6 else 0      # breathing out: the body settles by one sprite pixel
# The parts above say what each block is made of; this lights it. Every color starts from the one
# he wears in battle and is pushed toward the night around him: moonlight from above and behind
# on the lit edges, deep blue in the shadows, and richer cloth so he holds up against the sky.
hx=lambda h:np.array([int(h[i:i+2],16) for i in(0,2,4)],float)
MOON,EMBER,NIGHT=hx('dcecff'),hx('ff7a48'),hx('200a30')
CLOTH={'a':hx('2a0a18'),'b':hx('5c1420'),'c':hx('96202a'),'d':hx('cc3a34'),'D':hx('f07850')}
def shade(g,ph):
    im=np.zeros((GH,GW,4),'uint8'); solid=g!='.'
    at=lambda y,x:0<=y<GH and 0<=x<GW and solid[y,x]
    for y in range(GH):
        for x in range(GW):
            c=g[y,x]
            if c=='.': continue
            if c=='o':     # the outline glows where moonlight wraps round it, and stays dark below
                up=not at(y-1,x) or not at(y,x-1); lo=not at(y+1,x)
                p=hx('5a3a5c') if up and not lo and y<BY+3 else hx('150f20') if not up else hx('2a1a34')
            else:
                p=CLOTH[c].copy() if c in CLOTH else hx(GAME[c]); lit=.10*(.5-y/GH)
                if c in 'bcdD' and x<BX and y>=BY-2: lit+=.10*np.sin(ph+(x-BX)*.55+.6)      # folds roll along the cape
                if y>0 and g[y-1,x]=='o': lit+=.16
                if x>0 and g[y,x-1]=='o': lit+=.08
                if y<GH-1 and g[y+1,x]=='o': lit-=.12
                metal=c in '123456'
                p=p*(1.10 if metal else 1.06)
                if metal: p=p*.86+np.array([0,8,26])*.9                                      # steel picks up the blue of the night
                p=p+((EMBER if c in CLOTH else MOON)-p)*lit*(2.2 if c in CLOTH else 1) if lit>0 else p+(NIGHT-p)*-lit*1.6
            im[y,x]=[*np.clip(p,0,255).astype(int),255]
    return im
def frame(k):
    g=np.full((GH,GW),'.'); part=np.zeros((GH,GW),bool); ph=spin[k]; G=gust(k); dn=down(k)       # the head follows the body a frame late, which reads as weight
    hd=down(k-1)
    def put(x,y,ch):
        if 0<=x<GW and 0<=y<GH and ch!='.': g[y,x]=ch; part[y,x]=1
    def lines(inner=True):   # one dark edge round the part just drawn, over whatever is behind it
        m=part.copy(); o=np.zeros_like(m); o[1:]|=m[:-1]; o[:-1]|=m[1:]; o[:,1:]|=m[:,:-1]; o[:,:-1]|=m[:,1:]; g[o&~m]='o'; part[:]=0
    # cape: columns of cloth stepping up and down as a wave runs along it
    L=21+int(round(2*G))
    for n in range(L):
        x=BX+3-n; u=n/(L-1); wv=np.sin(ph-n*.55); top=BY+dn+.2-u*(.6+2.6*G)+wv*(1.35+.75*G)*u**.7; hgt=4+2.8*u**.8
        t,b=int(round(top)),int(round(top+hgt))
        m=L-1-n; cut=set() if m>2 else {t+2} if m==2 else {t+2,t+3} if m==1 else {t,t+2,t+3,t+4}      # the end is torn into two tails
        fold=np.cos(ph-n*.55)       # which way this bit of cloth faces
        for y in range(t,b):
            v=(y-t)/max(1,b-t-1); ch='D' if y==t and fold>.3 else 'd' if y==t or fold>.5 else 'c'
            if v>.42+.12*fold: ch='c' if fold>0 else 'b'
            if v>.8: ch='b' if fold>.2 else 'a'
            if y not in cut: put(x,y,ch)
    lines()
    def stamp(rows,x,y):
        for r,row in enumerate(rows):
            for c,ch in enumerate(row): put(x+c,y+r,ch)
        lines()
    stamp(LEGS[1:] if dn else LEGS,BX+1,BY+8+dn)          # knees bend: one row of leg folds away
    stamp(BODY,BX,BY+dn)
    # plume, same wave, thinner
    px,py=BX+2,BY-9+hd
    for n in range(9):
        x=px+5-n; wv=np.sin(ph+1-n*.75); t=int(round(py-3+.12*n*n*.6+wv*(.9+.6*G)*(n/8)**1.4-G*n*.12)); th=2 if n<1 or n==8 else 4 if n in(4,6) else 3
        for y in range(t,t+th): put(x,y,'d' if y==t else 'c' if y<t+2 else 'b')
    lines()
    stamp(HELM,px,py)
    # The arm reaches out from under the helm and the gauntlet closes round the grip.
    sx,sy=BX+12,BY-2                                       # the sword stands on the rock too, so it stays put
    stamp(GRIP,sx,sy)
    stamp(['.3455..','2344566','.123456'],BX+8,BY-1+dn)
    stamp(BLADE,sx,sy+5)
    end=len(BLADE)-1; gl=end-(k-2) if 2<=k<=10 else None                    # a glint climbs the blade, then sparks on the guard
    if gl is not None and gl>=1: put(sx+1,sy+5+gl,'6'); put(sx+2,sy+5+gl,'6')
    if k in(10,11): [put(sx+2+a,sy+5+b,'6') for a,b in((0,0),(1,0),(-1,0),(0,-1),(0,1),(2,0),(-2,0))]
    part[:]=0
    return shade(g,ph)
fr=[frame(k) for k in range(N)]
# One sheet, 8 frames across and 6 down.
Image.fromarray(np.concatenate([np.concatenate(fr[r*8:r*8+8],1) for r in range(6)],0)).save('layers/title/knight.png')
