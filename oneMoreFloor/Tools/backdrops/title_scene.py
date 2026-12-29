# The title screen's scenery: a cliff, and twelve layers that race past it.
# Every scrolling layer tiles sideways after 600 pixels.
import os; os.environ['AW'],os.environ['AH']='600','360'
from kit import *
OUT='layers/title'; os.makedirs(OUT,exist_ok=True)
TAU=2*np.pi
def vn(x,n,seed):      # smooth periodic 1-D noise, n bumps across the tile
    u=x/W*n; k=np.floor(u); f=u-k; f=f*f*(3-2*f); a=noise(k%n,k*0+3,seed); b=noise((k+1)%n,k*0+3,seed); return a+(b-a)*f
def ridge(x,n,seed,oct=5): # pointed periodic ridge line, 0..1
    s=0;amp=1;t=0
    for o in range(oct):
        m=n*2**o; u=x/W*m; k=np.floor(u); f=u-k; a=noise(k%m,k*0+7,seed+o); b=noise((k+1)%m,k*0+7,seed+o); s=s+amp*(a+(b-a)*f); t+=amp; amp*=.47
    return s/t
def save(n,rgb,a=None):
    a=np.full((H,W),255) if a is None else np.where(a,255,0); Image.fromarray(np.dstack([rgb.clip(0,255),a]).astype('uint8')).save(f'{OUT}/{n}.png')
def ramp(t,cols,dith=1.):  # t 0..1 -> stepped colours with ordered dithering
    c=np.array([hexc(q) for q in cols]); n=len(c)-1; k=np.clip(np.floor(t*n+BAYER*dith+.5),0,n).astype(int); return c[k]
# 1 sky: night overhead melting to a burning horizon
sky=ramp((Y/250)**1.15,['#0c0a24','#15103a','#241650','#3a1d66','#5a2676','#84307c','#b0407a','#d85c6c','#f28460','#ffb468','#ffd98a'],.9); 
d=np.hypot(X-300,(Y-150)); 
save('01_sky',sky)
# 2 stars
r=np.random.default_rng(5); s=np.zeros((H,W,3)); a=np.zeros((H,W),bool)
for i in range(150):
    x,y=r.integers(0,W),int(r.random()**1.5*150); c='#ffffff' if i%5==0 else '#c8a8e8' if i%2 else '#8a70c0'; s[y,x]=hexc(c); a[y,x]=1
    if i%19==0:
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1)): s[(y+dy)%H,(x+dx)%W]=hexc('#8a70c0'); a[(y+dy)%H,(x+dx)%W]=1
save('02_stars',s,a)
# 3 the moon, fixed behind the hero
m=np.hypot(X-300,Y-150); img=new('#fff4d8'); 
for dx,dy,q in((-22,-16,11),(20,12,13),(8,-30,7),(-28,18,8),(32,-14,6),(-4,6,4),(4,34,7)): paint(img,np.hypot(X-300-dx,Y-150-dy)<q,'#ffdcb0')
paint(img,(m<54)&(np.hypot(X-288,Y-142)>56),'#ffc898')
h=(m<76)&((1-(m-54)/22)*.55>BAYER+.5)|(m<54); paint(img,m>=54,'#ffb48c'); save('03_moon',img,h)
# clouds: heaps of round puffs, each lit from the moon side
def clouds(name,base,seed,n,rmin,rmax,cols,rise,fill=True,flat=.62,gap=0):
    r=np.random.default_rng(seed); img=np.zeros((H,W,3)); a=np.zeros((H,W),bool); P=[]
    for i in range(n):
        x=r.random()*W; 
        if gap and vn(np.float64(x),6,seed+50)<gap: continue
        hgt=vn(np.float64(x),7,seed)*rise; q=rmin+(rmax-rmin)*r.random()**1.6; P.append((base-hgt+r.random()*rise*.75+q*.3,x,q))
    P.sort(); 
    for y,x,q in P:
        dx=(X-x+W/2)%W-W/2; dy=(Y-y)/flat; e=np.hypot(dx,dy)/q; m=e<1
        l=.5+.5*(-.35*dx/q-.9*dy/q)*np.clip(1.1-.2*e,0,1); l=l*.75+.25*np.clip(1-(Y-(base-rise))/(rise*2.2),0,1); col=ramp(l,cols,.55); img[m]=col[m]; a|=m
    if fill: low=(Y>base+rise*.45)&~a; img[low]=hexc(cols[0]); a|=low
    save(name,img,a)
# 4 thin high cloud streaks
st=np.zeros((H,W)); r=np.random.default_rng(8)
for i in range(15):
    x,y,l=r.random()*W,112+r.random()*62,25+r.random()*60; dx=(X-x+W/2)%W-W/2; st=np.maximum(st,np.clip(1-np.abs(dx)/l,0,1)*(1.3-np.abs(Y-y-2*np.sin(dx/14))/2.2))
save('04_streaks',ramp((Y-105)/75,['#4a2a7c','#7c3488','#b84c80','#e8747c'],.6),st>.35+BAYER*.7)
# mountains: jagged ridges with a lit face and a shaded face
def mount(name,base,hgt,n,seed,dark,mid,lit,snow=None,haze=None,sl=.55):
    h=lambda x:base-hgt*ridge(x,n,seed); top=h(X); dep=Y-top; a=dep>0
    wob=(vn(X+Y*.9,46,seed+9)-.5)*13+(vn(X-Y*.6,90,seed+4)-.5)*6; g=h(X+wob+dep*.16+4)-h(X+wob+dep*.16-4)
    img=new(mid); paint(img,g<-.8,lit); paint(img,g>1.6,dark)
    if snow: sn=(dep<5+hgt*.16*vn(X,60,seed+2)+hgt*.1*(1-(Y-(base-hgt))/hgt))&(Y<base-hgt*.42); paint(img,sn,snow[0]); paint(img,sn&(g>0),snow[1])
    if haze: t=np.clip((Y-(base-hgt*.45))/(hgt*.62),0,1); k=t>BAYER+.5; paint(img,k,haze)
    save(name,img,a)
mount('05_far_peaks',232,118,7,21,'#8c3a80','#a8487e','#d8707c',('#ffc49c','#c86080'),'#e88468')
mount('06_peaks',250,122,6,34,'#4c2468','#6a2e74','#a84a7c',('#ffb090','#8c4080'),'#b4507a')
clouds('07_far_clouds',222,3,150,8,22,['#8c3c80','#b4507e','#e07878','#ffa880','#ffd8a0'],24)
# 8 a ridge of ruined towers
top=262-46*ridge(X,8,51); a=Y>top; img=new('#2e1a54')
for x,w,hh,k in((42,14,92,1),(66,9,66,0),(92,20,54,1),(188,11,88,1),(206,18,62,0),(330,16,104,1),(352,10,74,1),(378,24,56,0),(486,12,84,1),(508,8,60,1),(566,18,72,0)):
    dx=(X-x+W/2)%W-W/2; b=270-hh; t=(np.abs(dx)<w/2)&(Y>b+(0 if k else 4*noise(np.floor(X/3),X*0,x))); t|=(np.abs(dx)<w/2+2)&(Y>b+7)&(Y<b+10)
    if k: t|=(np.abs(dx)<(Y-(b-w*1.5))*.36)&(Y>b-w*1.5)&(Y<=b)
    a|=t; paint(img,t&(dx<-w/2+2.5),'#6c3478'); 
    for wy in(18,34,50): paint(img,(np.abs(dx-1)<1.2)&(np.abs(Y-b-wy)<2.2)&t,'#ffc468')
paint(img,(np.clip((Y-228)/34,0,1)>BAYER+.5),'#5c2c70'); save('08_towers',img,a)
clouds('09_mid_clouds',256,11,130,12,30,['#4a2468','#74347a','#b04c80','#ec7c7c','#ffbc8c'],30)
# 10 hills, 11 pines, 13 nearer pines
def pines(name,base,roll,n,seed,hmin,hmax,col,edge):
    r=np.random.default_rng(seed); g=base-roll*vn(X,4,seed); a=Y>g; img=new(col)
    for i in range(n):
        x=r.random()*W; hh=hmin+(hmax-hmin)*r.random(); gy=base-roll*vn(np.float64(x),4,seed)+3; dx=(X-x+W/2)%W-W/2; dy=Y-(gy-hh); t=(dy>0)&(dy<hh)&(np.abs(dx)<(dy*.27)*(.55+.45*((dy%(hh/6))/(hh/6)))+.6); a|=t; paint(img,t&(dx<-dy*.10-.4)&(dy<hh*.75),edge)
    save(name,img,a)
top=286-44*ridge(X,5,71,4); img=new('#22143f'); dep=Y-top; paint(img,(dep<2.2),'#7a3a78'); paint(img,(vn(X+Y*1.3,40,3)>.62)&(dep<22),'#30194e'); save('10_hills',img,dep>0)
pines('11_pines',300,20,120,81,16,34,'#180f32','#4c2660')
clouds('12_low_clouds',306,23,110,14,34,['#2a184a','#4a2664','#7c3874','#b85480','#ee8c84'],26)
pines('13_near_pines',346,18,70,95,38,70,'#0d0920','#321a4a')
# 14 wisps and leaves tearing past in front of everything
a=np.zeros((H,W)); r=np.random.default_rng(14)
for i in range(13):
    x,y,l=r.random()*W,150+r.random()*200,40+r.random()*70; dx=(X-x+W/2)%W-W/2; a=np.maximum(a,np.clip(1-np.abs(dx)/l,0,1)*(1.2-np.abs(Y-y-3*np.sin(dx/24))/3.5))
img=new('#ffc8a8'); w_=a>.62+BAYER*.75
for i in range(26):
    x,y=r.integers(0,W-4),r.integers(110,350); w_[y:y+1,x:x+3]=1; w_[y+1,x+1:x+4]=1; img[y:y+2,x:x+4]=hexc('#ff8c5c')
save('14_wind',img,w_)
# --- the cliff: fixed. A long dark prow of rock, lit along its edge
tipx=356; topy=lambda x:206-3*vn(x,11,5)-2*vn(x,37,6)-np.clip((250-x)/250,0,1)**1.3*26
edge=tipx+5*np.sin(Y/9)*0+7*(vn(Y*1.7,40,8)-.5)-np.clip(Y-214,0,200)**1.02*.42-np.where((Y>232)&(Y<250),0,0)
a=(Y>topy(X))&(X<edge); strat=vn(X*.35+Y*2.6,70,12); fr=vn(X*1.6-Y*.7,60,31); img=new('#120c24')
paint(img,(strat>.6),'#1a1230'); paint(img,(fr>.74),'#0a0716'); dp=Y-topy(X); de=edge-X
paint(img,(de<16+6*fr)&(fr>.4),'#2c1a44'); paint(img,(de<6+5*strat),'#4e2a60'); paint(img,(de<2.2),'#c8607c'); paint(img,(dp<7+4*fr),'#2c1a44'); paint(img,dp<3,'#6c3470'); paint(img,dp<1.4,'#ffb08c')
paint(img,(np.clip((Y-262)/80,0,1)>BAYER+.5)&(de>3),'#0a0716')
gr=(Y<=topy(X))&(Y>topy(X)-4*noise(np.floor(X),X*0,3)*(noise(np.floor(X),X*0,9)>.55))&(X<tipx-3); a|=gr; paint(img,gr,'#6c3470'); save('15_cliff',img,a)
