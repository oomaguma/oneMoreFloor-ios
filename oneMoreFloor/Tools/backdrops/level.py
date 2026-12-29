# level.py: everything the seven levels share. Each level is nine layers:
# sky, clouds, far, mid, near, mist, wall, floor, veil. All tile every 480 px,
# and the wall repeats a "bay" (one opening + one pillar) every 120 px.
from kit import *
FL=194; MX,MY=240,134
wave=lambda k,p=0:np.sin(2*np.pi*k*X/W+p)
wrap=lambda c:(X-c+W/2)%W-W/2
q0=(X-240+60)%120-60; A=np.abs(q0); dp=(X-240)%120-60; D=np.abs(dp)     # distance to opening / pillar centre
rng=np.random.default_rng
class Level:
    def __init__(s,name,pal):
        s.dir=f'layers/{name}'; os.makedirs(s.dir,exist_ok=True); s.P=np.array([hexc(p) for p in pal])
    def snap(s,v): return s.P[(((v[:,:,None,:]-s.P)*np.array([.9,1.2,.8]))**2).sum(-1).argmin(-1)]
    def save(s,name,img,cover=None,spread=7):
        a=np.full((H,W),255.) if cover is None else np.where(cover*1.>BAYER+.48,255,0)
        Image.fromarray(np.dstack([s.snap(img+BAYER[...,None]*spread),a]).astype('uint8')).save(f'{s.dir}/{name}.png')
    def sky(s,edge,mid,halo,r=175,stars=0,starc='#ffffff',extra=None):
        i=new(edge); t=np.clip(1-np.hypot(X-MX,Y-MY)/r,0,1)[...,None]; i[:]=hexc(edge)*(1-t)+hexc(mid)*t
        g=rng(4)
        for x,y in zip(g.integers(0,W,stars),g.integers(0,170,stars)): i[y,x]=hexc(starc)
        glow(i,MX,MY,58,halo,.7)
        if extra: extra(i)
        s.save('sky',i)
    def clouds(s,c,k=.8,seed=1,lo=90,hi=155,n=9):
        m=np.zeros((H,W)); g=rng(seed)
        for j in range(n): x,y,l,h=j*W/n+g.integers(0,30),g.integers(lo,hi),g.integers(34,62),g.uniform(2.5,4.5); m=np.maximum(m,np.clip(1.5-np.abs(wrap(x))/l-np.abs(Y-y+1.5*wave(9,x))/h,0,1))
        s.save('clouds',new(c),m*k)
    def mist(s,c,y=180,k=.62): s.save('mist',new(c),k*np.clip(1-np.abs(Y-y-3*wave(3))/9,0,1)*(.65+.35*wave(5,1)))
    def veil(s,c,k=.34): s.save('veil',new(c),k*np.clip(1-np.abs(Y-226-5*wave(2,1))/16,0,1)*(.5+.5*wave(3,2)))
    def floor(s,stone,joint,light,k=.55,slab=4,lava=None,width=.30):
        fx,fy=np.meshgrid(np.arange(1440)/360.,np.arange(76.)); sc=1+fy/40; lr=np.log(fy+14)*5.5; rw=np.floor(lr)
        u=fx*slab+rw*.5; n=noise(np.floor(u)%(4*slab),rw,9); d=np.abs((fx%1)-.5)
        lit=np.clip((width-d)*14,0,1)*(1-np.clip(fy/52,0,1)); c=hexc(stone)*(.75+.42*n[...,None])
        c=np.where((((lr%1)>.13)&((lr%1)<.3))[...,None],c*1.18,c); c=c*(1-k*lit[...,None])+hexc(light)*k*lit[...,None]
        j=((lr%1)<.13)|((u%1)*120/slab*sc<1.2); c=np.where(j[...,None],hexc(joint),c)
        if lava: hot=j&(noise(np.floor(u*2)%(8*slab),rw,2)>.68); c=np.where(hot[...,None],hexc(lava),c)
        c*=np.where(j&bool(lava),1-.25*fy/76,1-.5*np.clip((fy-14)/62,0,1))[...,None]
        Image.fromarray(s.snap(c).astype('uint8')).save(f'{s.dir}/floor.png')
    def wall(s,img,hole): s.save('wall',img,(Y<FL)&~hole)
def brickwall(c,mortar,bw=20,bh=9,seed=4):
    r=np.floor(Y/bh); ox=X+(r%2)*bw/2; n=noise(np.floor(ox/bw)%(W//bw),r,seed); i=hexc(c)*(.75+.35*n[...,None])
    i=np.where(((Y%bh>=1)&(Y%bh<2))[...,None],i*1.2,i); return np.where((((ox%bw)<1)|((Y%bh)<1))[...,None],hexc(mortar),i)
def pillar(i,c,hi,w=7,top=82,cap='',base=''):
    m=(D<w)&(Y<FL); i[m]=(hexc(c)*(1-.6*np.abs(dp+2)/(w+2))[...,None])[m]
    for y0,h_,w_ in((top,5,w+3),(FL-8,8,w+4)): b=(D<w_)&(Y>=y0)&(Y<y0+h_); paint(i,b,cap or c,.8); paint(i,b&(Y<y0+1),hi)
def lamp(i,c,hot,y=150,dark='#110c1b',r=26):
    i+=(np.clip(1-np.hypot(dp,Y-y)/r,0,1)**2*.55)[...,None]*hexc(c)
def torch(i,c='#d9702a',y=142):
    lamp(i,c,0,y,r=32); paint(i,(D<1.6)&(Y>=y+2)&(Y<y+13),'#2a1810'); paint(i,(D<3.4)&(Y>=y+1)&(Y<y+4),'#6b5040')
    f=(D<3.2*np.clip((Y-(y-8))/7,0,1))&(Y<y+1)&(Y>y-8); paint(i,f,'#e8822e'); paint(i,(D<1.7*np.clip((Y-(y-4))/4,0,1))&(Y<y+1)&(Y>y-4),'#ffe08a')
def arch(hw,top,rise,p,bot=180):
    return lambda g:(A/(hw+g)<1)&(Y>top-(rise+g)*np.sqrt(np.clip(1-(A/(hw+g))**p,0,1)))&(Y<bot+g*.5)
def peaks(items,seed=0,j=2.5):
    m=np.zeros((H,W),bool)
    for x,h,sl,b in items: m|=Y>b-h+np.abs(wrap(x))*sl+j*noise(np.floor(X/3),X*0,x+seed)
    return m
def tower(m,x,h,w,b,roof=1.4,sl=.36):
    a=np.abs(wrap(x)); m|=(a<w/2)&(Y>b-h)
    if roof: m|=(a<(Y-(b-h-w*roof))*sl)&(Y>b-h-w*roof)&(Y<=b-h)
def dots(i,pts,c,w=1,h=2):
    for x,y in pts: paint(i,(np.abs(wrap(x))<w)&(np.abs(Y-y)<h),c)
