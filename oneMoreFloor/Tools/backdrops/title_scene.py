# The title screen's scenery. The land stands still: cliff, mountains, ruined city, forest.
# The sky does the moving, the way the first Sonic games did it: bands of cloud stacked
# from the top of the screen to the horizon, big and fast overhead, small and slow far away.
# Every moving layer tiles sideways after 600 pixels.
#
# The look is 32-bit era pixel art: the pixels are as big as ever, but every surface
# has smooth ramps, real light (warm from the moon, cool in the shade) and soft edges.
import os; os.environ['AW'],os.environ['AH']='600','360'
from kit import *
OUT='layers/title'; os.makedirs(OUT,exist_ok=True)
TAU=2*np.pi; clip=lambda v:np.clip(v,0,1)
def vn(x,n,seed):      # smooth periodic 1-D noise, n bumps across the tile
    u=x/W*n; k=np.floor(u); f=u-k; f=f*f*(3-2*f); a=noise(k%n,k*0+3,seed); b=noise((k+1)%n,k*0+3,seed); return a+(b-a)*f
def n2(x,y,n,cell,seed): # smooth 2-D noise, periodic sideways
    u=x/W*n; v=y/cell; i,j=np.floor(u),np.floor(v); f,g=u-i,v-j; f=f*f*(3-2*f); g=g*g*(3-2*g); q=lambda a,b:noise((i+a)%n,j+b,seed)
    return (q(0,0)*(1-f)+q(1,0)*f)*(1-g)+(q(0,1)*(1-f)+q(1,1)*f)*g
def ridge(x,n,seed,oct=5): # pointed periodic ridge line, 0..1
    s=0;amp=1;t=0
    for o in range(oct):
        m=n*2**o; u=x/W*m; k=np.floor(u); f=u-k; a=noise(k%m,k*0+7,seed+o); b=noise((k+1)%m,k*0+7,seed+o); s=s+amp*(a+(b-a)*f); t+=amp; amp*=.47
    return s/t
AT={'05_far_peaks':28,'06_peaks':48,'08_towers':112,'10_hills':224,'11_pines':300,'13_near_pines':580}
def save(n,rgb,a=None):    # a: how solid each pixel is, 0..1
    a=np.ones((H,W)) if a is None else np.asarray(a,float); Image.fromarray(np.dstack([rgb.clip(0,255),a.clip(0,1)*255])  .round().astype('uint8').__getitem__((slice(None),(np.arange(W)+AT.get(n,0))%W))).save(f'{OUT}/{n}.png')
def ramp(t,cols):          # 0..1 -> a smooth blend through the colours
    c=np.array([hexc(q) for q in cols]); t=clip(np.asarray(t,float))*(len(c)-1); k=np.minimum(t.astype(int),len(c)-2); f=(t-k)[...,None]; return c[k]*(1-f)+c[k+1]*f
def mix(img,c,k): k=np.clip(k,0,1)[...,None]; img[:]=img*(1-k)+(hexc(c) if isinstance(c,str) else c)*k
# 1 sky: deep blue night, through violet and rose, to a golden horizon
sky=ramp((Y/250)**1.1,['#050a26','#0a1338','#141f52','#2a2a6e','#4b3286','#7a3a92','#ad4590','#da5c80','#f67f6c','#ffab68','#ffd486','#ffeab0'])
band=n2(X,Y*3,3,60,4)*n2(X+Y*.6,Y,7,38,9); mix(sky,'#5a6cc8',clip(band*1.5-.35)*clip(1-Y/150)*.55); mix(sky,'#c060b8',clip(n2(X-Y,Y,5,30,14)*1.5-.75)*clip(1-abs(Y-95)/70)*.5)
save('01_sky',sky)
# 2 stars, each with its own colour and brightness
r=np.random.default_rng(5); s=np.zeros((H,W,3)); a=np.zeros((H,W))
for i in range(230):
    x,y=r.integers(0,W),int(r.random()**1.5*150); c=('#ffffff','#bcd4ff','#ffe0c0','#d8c0ff')[i%4]; f=(1-y/170)*(.35+.65*r.random()); s[y,x]=hexc(c); a[y,x]=f
    if i%16==0:
        for q,dx,dy in((.55,1,0),(.55,-1,0),(.55,0,1),(.55,0,-1),(.22,2,0),(.22,-2,0),(.22,0,2),(.22,0,-2)): s[(y+dy)%H,(x+dx)%W]=hexc(c); a[(y+dy)%H,(x+dx)%W]=q; a[y,x]=1
save('02_stars',s,a)
# 3 the moon: a real ball with craters, and a wide soft glow
m=np.hypot(X-300,Y-150); z=np.sqrt(clip(1-(m/54)**2)); lit=clip(.62*z+.38+(-(X-300)*.35-(Y-150)*.45)/54*.45)
img=ramp(lit,['#c87a68','#eaa67c','#ffd29a','#ffecc4','#fffaf0'])
sea=clip(n2(X*1.0,Y,34,16,3)*1.7-.75); mix(img,'#e8b48c',sea*z*.6)
for dx,dy,q in((-22,-16,11),(20,12,13),(8,-30,7),(-28,18,8),(32,-14,6),(-4,6,4),(4,34,7),(-10,-38,4),(-38,-4,5),(16,-10,3)):
    e=np.hypot(X-300-dx,(Y-150-dy)*1.08)/q; o=((X-300-dx)*.6+(Y-150-dy)*.8)/q; mix(img,'#d89c80',clip(1.12-e)*3*(e<1)*.55*clip(.75-o*.5)); mix(img,'#fffdf4',clip(1-abs(e-1.02)*5)*clip(o)*.8)
g=clip(1-(m-52)/150)**2.6*.8+clip(1-(m-52)/34)**2*.35; edge=clip(54.5-m); img=img*edge[...,None]+ramp(clip((m-52)/120),['#fff0c8','#ffc890','#f884a0','#9c50c0','#6040b0'])*(1-edge[...,None]); save('03_moon',img,np.maximum(edge,g*(m>=53)))
# clouds: heaps of round puffs, each lit like a ball from above, with light bleeding through the tops
def clouds(name,base,seed,n,rmin,rmax,cols,rise,rim,flat=.62):
    r=np.random.default_rng(seed); img=np.zeros((H,W,3)); a=np.zeros((H,W)); P=[]
    for i in range(n):
        x=r.random()*W; hgt=vn(np.float64(x),7,seed)*rise; q=rmin+(rmax-rmin)*r.random()**1.6; P.append((base-hgt+r.random()*rise*.75+q*.3,x,q))
    P.sort(); tx=n2(X,Y,90,5,seed)*.6+n2(X,Y,180,2.6,seed+1)*.4
    for y,x,q in P:
        dx=(X-x+W/2)%W-W/2; dy=(Y-y)/flat; e=np.hypot(dx,dy)/q*(1+.16*(tx-.5)); m=clip((1-e)*q*.9); nz=np.sqrt(clip(1-e*e))
        l=clip(.30+.30*nz-.52*dy/q-.20*dx/q+.16*(tx-.5)); l=l*.72+.30*clip(1-(Y-(base-rise))/(rise*2.4)); c=ramp(l,cols); mix(c,rim,clip((e-.72)*3.2)*clip(-dy/q*1.3-.1)*.75); img=img*(1-m[...,None])+c*m[...,None]; a=np.maximum(a,m)
    low=(Y>base+rise*.45)*(1-a); img=img*(1-low[...,None])+hexc(cols[0])*low[...,None]; a=np.maximum(a,low); mix(img,cols[0],clip((Y-base-rise*.3)/(rise*1.4))*.8); save(name,img,a)
# 4 the twelve cloud bands, 00 at the top to 11 on the horizon
BANDS=12
def lerp(a,b,t): return a+(b-a)*t
NIGHT=['#141a4a','#242a6a','#444892','#7470b8','#b4a4dc']; ROSE=['#5a2c80','#8a3e94','#c05c9c','#ee8ca0','#ffc8b4']; GOLD_=['#c85c88','#e87c84','#ff9e80','#ffc48c','#fff0c4']
def tint(t): # night colours overhead, rose in the middle, gold by the horizon
    a,b,f=(NIGHT,ROSE,t*2) if t<.5 else (ROSE,GOLD_,t*2-1); return ['#%02x%02x%02x'%tuple(int(v) for v in hexc(p)*(1-f)+hexc(q)*f) for p,q in zip(a,b)]
def band(k):
    t=k/(BANDS-1); base=lerp(20,204,t**.80); big=lerp(15,3.4,t**.8); r=np.random.default_rng(200+k); img=np.zeros((H,W,3)); a=np.zeros((H,W)); cols=tint(t)
    n=round(lerp(4,11,t)); tx=n2(X,Y,round(lerp(80,200,t)),lerp(5,2,t),k)*.6+n2(X,Y,200,2.4,k+40)*.4
    for c in range(n):
        cx=(c+.15+.7*r.random())*W/n; half=W/n*lerp(.30,.40,r.random())*lerp(.95,.9,t); P=[]
        for q in range(int(half/big*2.6)+4):
            u=r.random()*2-1; hump=(1-u*u)**.7; P.append((base-hump*big*.95*r.random()-big*.12,cx+u*half,big*(.42+.80*hump*r.random()**.8)))
        P.sort()
        for y,x,q in P:
            dx=(X-x+W/2)%W-W/2; dy=(Y-y)/.72; e=np.hypot(dx,dy)/q*(1+.20*(tx-.5)); m=clip((1-e)*q*.8); nz=np.sqrt(clip(1-e*e))
            l=clip(.34+.26*nz-.44*dy/q-.12*dx/q+.18*(tx-.5)); l=l*.7+.3*clip((base-Y)/(big*1.7)); cc=ramp(l,cols); mix(cc,cols[-1],clip((e-.70)*3)*clip(-dy/q*1.3-.1)*.55); img=img*(1-m[...,None])+cc*m[...,None]; a=np.maximum(a,m)
        # a long flat wisp under each cloud ties the band together
        dx=(X-cx-half*.2+W/2)%W-W/2; m=clip(1-np.abs(dx)/(half*1.35))**.7*clip(1.2-np.abs(Y-base-.6*np.sin(dx/17))/lerp(2.2,1.0,t))*.7*(1-a); img=np.where((a==0)[...,None],hexc(cols[3]),img); a=np.maximum(a,m*.8)
    a*=clip((base+big*.32-Y)/(big*.32)+.15)  # flat undersides
    save('04_band%02d'%k,img,a*lerp(.92,.88,t))
for k in range(BANDS): band(k)
# mountains: rock faces turned to or from the light, snow, and air that thickens toward the horizon
def mount(name,base,hgt,n,seed,rock,snow,haze,hz):
    h=lambda x:base-hgt*ridge(x,n,seed); top=h(X); dep=Y-top; a=clip(dep+.5)
    wob=(vn(X+Y*.9,46,seed+9)-.5)*13+(vn(X-Y*.6,90,seed+4)-.5)*6; g=h(X+wob+dep*.16+5)-h(X+wob+dep*.16-5)
    fine=n2(X+dep*.45,Y,120,5,seed)-.5; crag=n2(X-dep*.5,Y*.8,56,9,seed+2)-.5
    l=clip(.5-g*.085+fine*.26+crag*.34); img=ramp(l,rock)
    sn=clip((hgt*(.10+.24*vn(X,60,seed+2))+hgt*.13*crag-dep)*.35+1)*clip((base-hgt*.40-Y)*.2); mix(img,ramp(clip(l*1.15+.05),snow),sn*(l>.12))
    mix(img,'#fff0d0',clip(1.6-dep)*clip(.75-g*.2)*.7); mix(img,haze,clip((Y-(base-hgt*.62))/(hgt*.72))**1.15*hz); save(name,img,a)
mount('05_far_peaks',232,118,7,21,['#54509c','#7a5cae','#b06cac','#e88c98','#ffba9c'],['#8c84cc','#c49cd0','#ffc8bc','#fff0da'],'#ffa884',.92)
mount('06_peaks',250,122,6,34,['#25285e','#3c3478','#6a4088','#b05a86','#f08c7c'],['#5a5ca8','#9474b8','#f0a4a4','#ffe4c4'],'#d86c88',.86)
clouds('07_far_clouds',222,3,150,8,22,['#a85494','#cc6890','#ee8c88','#ffb48c','#ffd8a4','#fff2d0'],24,'#fff8e0')
# 8 a ridge of ruined towers, round and mossy, with firelight in the windows
top=262-46*ridge(X,8,51); a=clip(Y-top+.5); tx=n2(X,Y,150,4,8); img=ramp(clip(.55-(Y-top)/60+(tx-.5)*.5),['#1c1c48','#2c2a62','#4a3a7c','#7a4c8c']); fire=np.zeros((H,W))
for x,w,hh,k in((42,14,92,1),(66,9,66,0),(92,20,54,1),(188,11,88,1),(206,18,62,0),(330,16,104,1),(352,10,74,1),(378,24,56,0),(486,12,84,1),(508,8,60,1),(566,18,72,0)):
    dx=(X-x+W/2)%W-W/2; b=270-hh; t=(np.abs(dx)<w/2)&(Y>b+(0 if k else 4*noise(np.floor(X/3),X*0,x))); band=(np.abs(dx)<w/2+2)&(Y>b+7)&(Y<b+10); t|=band; roof=np.zeros_like(t)
    if k: roof=(np.abs(dx)<(Y-(b-w*1.5))*.36)&(Y>b-w*1.5)&(Y<=b)
    q=dx/(w/2+.5); br=noise(np.floor((dx+(np.floor(Y/3)%2)*2)/4),np.floor(Y/3),x)
    c=ramp(clip(.62-.55*q-.35*q*q+(br-.5)*.28),['#16183e','#262a5c','#463c80','#80508e','#d87c88']); mix(c,'#ffc49c',band*clip(-q)*.8); mix(c,'#0e1030',(Y>b+10)*(Y<b+13)*.45)
    rc=ramp(clip(.55-1.1*dx/np.maximum(1,(Y-(b-w*1.5))*.36)*.5+(noise(np.floor(X/2),np.floor(Y/3),5)-.5)*.2),['#1c1440','#3c2060','#74307a','#c85c7c'])
    img[t]=c[t]; img[roof]=rc[roof]; a=np.maximum(a,(t|roof)*1.)
    for wy in(18,34,50):
        d=np.hypot((dx-1)*1.0,(Y-b-wy)*.7); wn=(np.abs(dx-1)<1.6)&(np.abs(Y-b-wy)<2.6)&t; fire=np.maximum(fire,clip(1-d/8)**2*t*.75); img[wn]=ramp(clip(.5+(Y-b-wy)/6),['#fff4c0','#ffc860','#ff8c38'])[wn]; fire[wn]=0
img+=fire[...,None]*hexc('#ff9040')*.9; mix(img,'#8c4c90',clip((Y-222)/50)*.75); save('08_towers',img,a)
clouds('09_mid_clouds',256,11,130,12,30,['#5c3a88','#8a4894','#c06090','#ee8888','#ffb894','#ffe4bc'],30,'#fff0d4')
# 10 rolling hills with moonlit grass
top=286-44*ridge(X,5,71,4); dep=Y-top; tx=n2(X+Y,Y,150,3,5); img=ramp(clip(.72-dep/34+(tx-.5)*.5),['#101c3c','#17304e','#28505e','#5a6c74','#c08488']); mix(img,'#ffb49c',clip(2-dep)*.7); save('10_hills',img,clip(dep+.5))
# 11 and 13 pine forests: layered branches, lit from one side
def pines(name,base,roll,n,seed,hmin,hmax,cols,rim,floor):
    r=np.random.default_rng(seed); g=base-roll*vn(X,4,seed); a=clip(Y-g+.5); img=ramp(clip(.4-(Y-g)/40),[floor,cols[1]]); T=[]
    for i in range(n): x=r.random()*W; T.append((base-roll*vn(np.float64(x),4,seed)+3+r.random()*4,x,hmin+(hmax-hmin)*r.random()))
    T.sort(); tx=n2(X,Y,260,2.2,seed)
    for gy,x,hh in T:
        dx=(X-x+W/2)%W-W/2; dy=Y-(gy-hh); u=(dy%(hh/6))/(hh/6); w=np.maximum(.01,dy*.27*(.55+.45*u)+.6); t=(dy>0)&(dy<hh)&(np.abs(dx)<w)
        l=clip(.46-.42*dx/w-.34*u+.26*(tx-.5)+.12*(1-dy/hh)); c=ramp(l,cols); mix(c,rim,clip(-dx/w*2.6-1.5)*(u>.35)*.8); mix(c,floor,clip(dy/hh*1.3-.45)*.8); img[t]=c[t]; a[t]=1
    save(name,img,a)
pines('11_pines',300,20,130,81,16,34,['#0c1a38','#12304a','#1e5058','#4c7c74'],'#f0a090','#0e1a3a')
clouds('12_low_clouds',306,23,110,14,34,['#2c2c64','#4e3e80','#80508e','#bc6890','#f09890','#ffd0ac'],26,'#ffe4c8')
pines('13_near_pines',346,18,74,95,38,70,['#060e22','#0a1e34','#123c48','#2c6660'],'#c88088','#060c20')
# 14 a few leaves carried past on the breeze
a=np.zeros((H,W)); r=np.random.default_rng(14); img=new('#ffe4d0')
LEAF=['.ab','abc','bc.']
for i in range(22):
    x,y=r.integers(0,W-5),r.integers(110,350); p=(('#ffd070','#ff9040','#c84830'),('#ffb080','#f06048','#a02c40'))[i%2]
    for j,row in enumerate(LEAF[:2+i%2]):
        for q,ch in enumerate(row):
            if ch!='.': img[y+j,x+q]=hexc(p['abc'.index(ch)]); a[y+j,x+q]=1
save('14_wind',img,a)
# 15 the cliff: fixed. A long prow of layered rock with grass on top
tipx=356; topy=lambda x:206-3*vn(x,11,5)-2*vn(x,37,6)-np.clip((250-x)/250,0,1)**1.3*26
edge=tipx+7*(vn(Y*1.7,40,8)-.5)-np.clip(Y-214,0,200)**1.02*.42; dp=Y-topy(X); de=edge-X; a=clip(dp+.5)*clip(de+.5)
fine=n2(X,Y,200,2.8,31); wx=X+(n2(X,Y,24,26,5)-.5)*16+Y*.28; wy=Y+(n2(X,Y,20,20,6)-.5)*12-X*.10
def blocks(bw,bh,sd):      # one size of block: its shade, how far across and down it we are, and its cracks
    row=np.floor(wy/bh); c=(wx+noise(row,row*0,sd)*bw)/bw; k=np.floor(c); u,v=c-k,wy/bh-row; return noise(k,row,sd+1),u,v,clip(1-np.minimum(u*bw,v*bh)/1.3)
t1,u1,v1,c1=blocks(46,25,41); t2,u2,v2,c2=blocks(15,8.5,47); far=clip(1-de/80)
l=.20+.20*(t1-.4)+.13*(t2-.5)+.16*(fine-.5)+.13*(.5-v1)+.07*(.5-v2)+.07*(u1-.5); l=clip(l-c1*.17-c2*.06+clip(1-abs(v1*25-2.4)/1.4)*.09); l=clip(l*(.65+.85*far)+.30*far**3)
img=ramp(l,['#070a1e','#111634','#1f224c','#38306a','#6a4484','#b8688c','#f8a890'])
mix(img,'#ffc8a0',clip(2.4-de)*.75); mix(img,'#04061a',clip((Y-236)/110)*.85*(de>2.5)); mix(img,'#0a0e28',clip(1-abs(dp-9)/6)*.55)
turf=clip((5.5+5*vn(X,90,3)-dp)*.6); mix(img,ramp(clip(.85-dp/9+(fine-.5)*.5),['#0e2a34','#1c4c48','#4a7c5c','#a8a878']),turf); mix(img,'#ffe0b0',clip(1.5-dp)*.75)
bl=5*noise(np.floor(X),X*0,3)*(noise(np.floor(X),X*0,9)>.35); gr=(dp<=0)&(dp>-bl)&(X<tipx-3); c=ramp(clip(-dp/5),['#3c6c54','#98a070','#ffdca0']); img[gr]=c[gr]; a[gr]=1; save('15_cliff',img,a)
