# Boss rooms for the six levels besides The Crypts. Each is the far end of its own
# level: same stone and trim, the level's landmark up close, and something gone wrong.
import sys,re,os
from level import *
import level
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'levels.py')).read()
q=X-240; a=np.abs(q); EDGE=(X<75)|(X>=406); R=lambda x,y,sy=1.:np.hypot(q-x,(Y-y)*sy)
def pal(name): m=re.search(r"L=Level\('%s',(\[.*?\])\)"%name,src,re.S); return eval(m.group(1))
class Room(Level):
    def __init__(s,z,extra=[]): s.z=z; super().__init__(z+'_boss',pal(z)+extra)
    def tint(s,**c):   # the level's own scenery, recoloured for the new light
        for n,(old_keep,col) in c.items():
            i=np.array(Image.open(f'layers/{s.z}/{n}.png')); rgb=i[...,:3].astype(float); keep=np.zeros((H,W),bool)
            for k in old_keep: keep|=np.abs(rgb-hexc(k)).sum(-1)<6
            if col: i[...,:3]=np.where(keep[...,None],i[...,:3],hexc(col)).astype('uint8')
            Image.fromarray(i).save(f'{s.dir}/{n}.png')
    def pillars(s,i,hole,c,hi,rim,w=11,top=70):
        for sx in(-1,1):
            d=X-(240+sx*91); e=np.abs(d); m=(e<w)&(Y<FL); hole&=~m; i[m]=(hexc(c)*(1-.6*np.abs(d+sx*3)/(w+3))[...,None])[m]; paint(i,m&(d*-sx>w-2.5),rim)
            for y0,h_,w_ in((top,7,w+4),(FL-11,11,w+5)): b=(e<w_)&(Y>=y0)&(Y<y0+h_); hole&=~b; paint(i,b,c,.85); paint(i,b&(Y<y0+1),hi)
        return hole
    def finish(s,i,hole):
        s.save('wall',i,(Y<FL)&~hole); b=np.array(Image.open(f'{s.dir}/wall.png')); h=np.array(Image.open(f'layers/{s.z}/wall.png')); b[EDGE]=h[EDGE]; Image.fromarray(b).save(f'{s.dir}/wall.png')
    def ground(s,emblem,dark,hot,light,k=.5):
        n=np.array(Image.open(f'layers/{s.z}/floor.png')).astype(float); f=n.copy()
        fx,fy=np.meshgrid((np.arange(1440)+.5)/360-2.5,np.arange(76.)+.5); px=fx*120*(1+fy/40); bay=np.floor(fx+2.5)
        g=(bay==2)*np.clip(1-np.abs(px)/(60+fy),0,1)**.6*np.clip(1-fy/60,0,1); f=f*(1-k*g[...,None])+hexc(light)*k*g[...,None]
        r=np.hypot(px/74,(fy-28)/21); t=np.arctan2((fy-28)/21,px/74); A_,B_=emblem(r,t,px/74,(fy-28)/21); f[A_]=hexc(dark); f[B_]=hexc(hot)
        Image.fromarray(s.snap(f).astype('uint8')).save(f'{s.dir}/floor.png')
def arch2(hw,top,rise,p,bot=180): return lambda g:(a<hw+g)&(Y>top-(rise+g)*np.sqrt(np.clip(1-(a/(hw+g))**p,0,1)))&(Y<bot+g*.5)
def sill(i,c,hi,dk,y=180): m=(Y>=y)&(Y<FL)&(a<80); paint(i,m,dk); paint(i,m&(Y<y+6),c); paint(i,m&(Y<y+1),hi)
def steps(i,hole,cs,hi):
    for k,(w_,y) in enumerate(((66,188),(56,181),(47,174))): m=(a<w_)&(Y>=y)&(Y<FL); hole&=~m; paint(i,m,cs[k]); paint(i,m&(Y<y+1),hi)
    return hole
flame=lambda x,y,h,w:(np.abs(q-x+1.6*np.sin(Y/3+x))<w*np.clip((Y-(y-h))/h*1.3,0,1))&(Y>y-h)&(Y<y)
def entrance():   # the outer gate has been smashed in, night has come, and the forest is burning
    L=Room('entrance',['#0a0814','#ff9a3a'])
    def sky(i): paint(i,R(0,128)<34,'#b04a48'); paint(i,R(0,128)<31,'#dc7848'); paint(i,R(11,122)<29,'#2a1a30')
    L.sky('#0d0b12','#4a2440','#7a3448',170,60,'#878a98',sky); L.tint(clouds=([],'#33283e'),far=([],'#2a1a30'),mid=([],'#24232f'),veil=([],'#4a2440'),mist=([],'#b04a48'))
    n=np.array(Image.open('layers/entrance/near.png')); i=n[...,:3].astype(float); cv=n[...,3]>0; i[:]=hexc('#0d0b12')
    for x in range(0,480,34):
        for dx,h in((0,24+x%13),(9,15+x%7)): f=(np.abs(wrap(x+dx)+1.8*np.sin(Y/3+x))<4.5*np.clip((Y-(190-h))/h*1.5,0,1))&(Y>190-h); cv|=f; paint(i,f,'#dc7848'); paint(i,f&(np.abs(wrap(x+dx)+1.8*np.sin(Y/3+x))<1.8)&(Y>190-h*.6),'#ffe2a0')
    L.save('near',i,cv)
    w=arch2(68,92,66,2); i=brickwall('#3c3d4d','#17151f'); paint(i,w(13),'#17151f'); v=w(11)&~w(2); paint(i,v,'#666879'); paint(i,v&((np.floor(np.arctan2(Y-92,q)*9)%2)==0)&(Y<92),'#4a4b5c'); paint(i,w(2),'#dc7848'); hole=w(0)
    # the portcullis: heavy bars, torn open and bent outwards in the middle
    bend=np.clip((Y-60)/70,0,1)**2*13; g=np.zeros((H,W),bool)
    for x in(-60,-46,-32,-18,18,32,46,60): e=138 if abs(x)>40 else 104 if abs(x)>25 else 82; g|=(np.abs(q-x-np.sign(x)*bend*(abs(x)<50))<1.8)&(Y<e+(x*7%11))
    for y in(44,62,80,98,116): g|=(np.abs(Y-y)<1.5)&(a>(0 if y<70 else 12+(y-62)*.75))
    for x in(-60,-46,46,60): g|=(np.abs(q-x)<np.clip((150-Y)*.35,0,2.6))&(Y>=136)&(Y<150)
    g&=hole; hole&=~g; paint(i,g,'#17151f'); paint(i,g&(np.sin(q*2+Y)>.8),'#353544')
    sill(i,'#666879','#dc7848','#24232f')
    # broken doors leaning either side, and rubble
    for sx in(-1,1):
        d=q*sx; m=(d>44+(180-Y)*.16)&(d<66+(180-Y)*.03)&(Y>112+(66-d)*1.1)&(Y<184); hole&=~m; paint(i,m,'#33283e'); paint(i,m&(np.abs((d-(180-Y)*.1)%6)<1),'#17151f'); paint(i,m&((np.abs(Y-134)<2)|(np.abs(Y-164)<2)),'#6b5040')
        for x,y,r_ in((40,184,7),(53,187,6),(30,189,4),(62,186,7)): m=(np.abs(d-x)+np.abs(Y-y)*1.3<r_); hole&=~m; paint(i,m,'#4a4b5c'); paint(i,m&(Y<y-2),'#878a98')
    hole=L.pillars(i,hole,'#5a5c6e','#878a98','#dc7848')
    for sx in(-1,1):
        for x,y in((sx*91,132),): f=flame(x,y,20,6); paint(i,f,'#e8822e'); paint(i,flame(x,y,11,3),'#ffe08a'); m=(np.abs(q-x)<8-np.clip(Y-y,0,9)*.6)&(Y>=y)&(Y<y+8); paint(i,m,'#24232f'); paint(i,m&(Y<y+1),'#878a98')
    L.finish(i,hole)
    L.ground(lambda r,t,x,y:((np.abs(r-1)<.05)|(r<.92)&(np.abs(np.sin(t*4))*r<.05)|(np.abs(r-.45)<.04),((np.abs(np.sin(t*2))*r<.10*(1-r))&(r<.92))|(np.abs(r-1)<.018)),'#666879','#dc7848','#dc7848')
def orc():        # the chieftain's pit: a gate of giant ribs, with the volcano erupting behind it
    L=Room('orc')
    def sky(i):
        v=Y>96+a*.72+2*noise(np.floor(X/3),X*0,2); paint(i,v,'#2a1210'); glow(i,240,92,70,'#d9782a',1.1)
        for ang in np.linspace(-1.15,1.15,9): 
            for s in np.arange(0,60,.7): x=np.sin(ang)*s*1.0; y=94-np.cos(ang)*s*1.25+s*s*.022; paint(i,R(x,y)<2.4-s*.025,'#ffb84a' if s<34 else '#d9782a')
        paint(i,(np.abs(q-5*np.sin(Y/9))<4+(Y-96)*.07)&(Y>94),'#d9782a'); paint(i,(np.abs(q-5*np.sin(Y/9))<2+(Y-96)*.04)&(Y>92),'#ffe49a'); paint(i,(np.abs(q+22-4*np.sin(Y/7))<1.8)&(Y>124),'#d9782a'); paint(i,(np.abs(q-27-4*np.sin(Y/8))<1.8)&(Y>130),'#d9782a')
    L.sky('#1c100a','#6e2e1c','#a04a20',170,extra=sky); L.tint(clouds=([],'#1c100a'),far=(['#ffb84a'],'#381410'),mid=(['#d9782a'],'#1c100a'),near=(['#d9782a','#ffe49a'],None),mist=([],'#a04a20'),veil=([],'#6e2e1c'))
    lx=(X%15)-7.5; idx=np.floor(X/15)%32; i=hexc('#633e22')*(1-.65*np.abs(lx+2)/9)[...,None]*(.8+.35*noise(idx,idx*0,3))[...,None]; paint(i,np.abs(lx)>6.7,'#0e0806')
    hole=(a<68)&(Y>24)&(Y<178); paint(i,(a<72)&(Y>18)&(Y<FL),'#0e0806')
    # ribs: curved bones closing over the gate like a cage
    for k,(x0,top,c) in enumerate(((70,20,1.),(56,30,.92),(42,44,.86))):
        cv=x0-np.clip((74-Y)/54,0,1)**2*x0*.8; m=(np.abs(a-cv)<3.6-np.clip((60-Y)/40,0,1)*1.6)&(Y>top)&(Y<(184 if k==0 else 108-k*22)); hole&=~m; paint(i,m,'#9a8a6a'); paint(i,m&(a-cv<-.6),'#d8c8a0')
    for x,y,h in((-68,170,34),(68,170,34)):    # upward tusks at the threshold
        d=(q-x)*-np.sign(x); m=(np.abs(d-np.clip((178-Y)/40,0,1)**2*20)<5.5*np.clip((Y-(178-44))/44,0,1))&(Y>134)&(Y<184); hole&=~m; paint(i,m,'#d8c8a0'); paint(i,m&(d-np.clip((178-Y)/40,0,1)**2*20>1.5),'#9a8a6a')
    sk=(R(0,34)<17)|((a<11)&(Y>40)&(Y<58)); hole&=~sk; paint(i,sk,'#d8c8a0'); paint(i,sk&(q>6),'#9a8a6a'); ey=(np.hypot(a-6.5,(Y-36)*1.2)<4.4)|((a<1.8)&(Y>42)&(Y<47))|((a<10)&(Y>51)&(Y<58)&((a%4)<1.2)); paint(i,ey,'#0e0806'); paint(i,np.hypot(a-6.5,(Y-36)*1.2)<1.8,'#ffb84a')
    hn=(np.hypot(a-25,Y-24)<17)&(np.hypot(a-28,Y-15)>15)&(a>12); hole&=~hn; paint(i,hn,'#d8c8a0'); paint(i,hn&(Y>32),'#9a8a6a')
    sill(i,'#87592f','#ffb84a','#452a18',178)
    for sx in(-1,1):                           # war drums on their stands, with red hides
        d=q*sx-46; m=(np.hypot(d,(Y-172)*1.0)<13); hole&=~m; paint(i,m,'#452a18'); paint(i,np.hypot(d,Y-172)<11,'#8c2420'); paint(i,np.hypot(d,Y-172)<8.5,'#c03a2c'); paint(i,(np.hypot(d,Y-172)<8.5)&((np.abs(d)<1.2)|(np.abs(Y-172)<1.2)),'#381410'); l=(np.abs(np.abs(d)-9)<1.6)&(Y>180)&(Y<FL); paint(i,l,'#1c100a')
    hole=L.pillars(i,hole,'#87592f','#b07c44','#d9782a',12,62)
    for sx in(-1,1):
        x=sx*91; f=flame(x,120,26,7); paint(i,f,'#d9782a'); paint(i,flame(x,120,14,3.6),'#ffe49a'); m=(np.abs(q-x)<9-np.clip(Y-120,0,9)*.6)&(Y>=120)&(Y<128); paint(i,m,'#0e0806'); paint(i,m&(Y<121),'#b07c44')
        for y in(142,158): m=(np.hypot(q-x,Y-y)<6); paint(i,m,'#d8c8a0'); paint(i,(np.hypot(np.abs(q-x)-2.3,Y-y)<1.5)|(np.abs(q-x)<3)&(Y>y+3)&(Y<y+5.5)&((np.abs(q-x)%2)<1),'#381410')
    L.finish(i,hole)
    def em(r,t,x,y): s=(np.hypot(x,(y+.12))<.52)|((np.abs(x)<.3)&(y>0)&(y<.68)); e=(np.hypot(np.abs(x)-.22,y+.12)<.14)|((np.abs(x)<.28)&(y>.45)&(y<.68)&(np.abs(x*9%1)<.3)); h=(np.hypot(np.abs(x)-.72,y+.38)<.42)&(np.hypot(np.abs(x)-.80,y+.62)>.42)&(np.abs(x)>.4); return ((np.abs(r-1)<.05)|(s&~e)|h,np.abs(r-1)<.02)
    L.ground(em,'#8c2420','#c03a2c','#d9782a',.45)
def sunken():     # inside the drowned temple: lights gone, something huge circling outside
    L=Room('sunken',['#020a10','#ffb84a'])
    def sky(i):
        d=np.abs(q-(Y-30)*.12); i+=(np.clip(1-d/(9+Y*.1),0,1)*np.clip(1-Y/190,0,1)*.5)[...,None]*hexc('#2e8088')
    L.sky('#031018','#124658','#1c6070',175,extra=sky); L.tint(clouds=([],'#1c6070'),far=(['#ffd08a'],'#0c3040'),mid=([],'#07202c'),near=([],'#031018'),mist=([],'#1c6070'),veil=([],'#124658'))
    # the shark: one long shadow with a pale eye, across the whole window. It swims in
    # front of the ruins, and low enough that the phone's health bars don't cover it
    n=np.array(Image.open(f'{L.dir}/mid.png')); i=n[...,:3].astype(float); cv=n[...,3]>0
    x=q+4; y=Y-141+x*.10; body=np.abs(y)<16*np.clip(1-((x+6)/62)**2,0,1)**.75; fin=(np.abs(x-2-(y+22)*-.55)<np.clip((y+34)*.42,0,13))&(y>-34)&(y<-8); tail=(np.abs(y)<np.abs(x-50)*1.25)&(x>46)&(x<64)&(np.abs(y)>(x-58)*1.6); pec=(np.abs(x+14-(y-12)*.7)<np.clip((32-y)*.32,0,8))&(y>8)&(y<30)
    s_=body|fin|tail|pec; cv|=s_; paint(i,s_,'#1c3a3c'); paint(i,s_&~np.roll(s_,1,0),'#55a8a4'); paint(i,body&(y>6),'#45746a'); m=body&(x<-34)&(y>3)&(y<8+np.abs(x%5-2.5)*.9); paint(i,m,'#d8f6e4'); paint(i,np.hypot(x+42,y+4)<3,'#031018'); paint(i,np.hypot(x+42,y+4)<2,'#f08a5a')
    for j in range(4): paint(i,(np.abs(x+22-j*5+y*.2)<.8)&(np.abs(y)<7),'#031018')
    L.save('mid',i,cv)
    w=arch2(68,88,58,3); i=brickwall('#35605a','#07202c',30,13); paint(i,w(13),'#07202c'); v=w(11)&~w(2); paint(i,v,'#6c9c8c'); paint(i,v&(np.floor(X/6)%2==0)&(Y<86),'#45746a'); paint(i,w(2),'#55a8a4'); hole=w(0)
    # carved wave frieze and a golden eye on the keystone
    fz=(a<80)&(Y>4)&(Y<18); paint(i,fz,'#2c5450'); paint(i,fz&(np.abs(Y-11-4*np.sin(q/4))<1.3),'#a0c4ac'); 
    k=(np.hypot(q,(Y-28)*1.5)<15); hole&=~k; paint(i,k,'#45746a'); paint(i,np.hypot(q,(Y-28)*1.7)<12,'#ffd08a'); paint(i,np.hypot(q,Y-28)<6,'#1c3a3c'); paint(i,np.hypot(q,Y-28)<2.6,'#f08a5a')
    # fallen column, and the great anchor driven through the floor with its chain going up
    sill(i,'#6c9c8c','#d8f6e4','#1c3a3c')
    ax=44; an=(np.abs(q-ax-(Y-150)*-.14)<2.8)&(Y>112)&(Y<186); an|=(np.abs(np.hypot(q-ax-6,Y-110)-5)<1.7); an|=(np.abs(Y-124-(q-ax)*.14)<2.2)&(np.abs(q-ax-4)<13); an|=(np.abs(np.hypot(q-ax+3,(Y-160))-22)<2.9)&(Y>166); 
    ch=(np.abs(q-ax-8-(104-Y)*.10)<2)&(Y<106)&((Y%6)<4.4)&(Y>34); hole&=~(an|ch); paint(i,ch,'#0c3040'); paint(i,an,'#1c3a3c'); paint(i,an&(((q-ax)+(Y-150)*.14)<-1),'#6c9c8c'); paint(i,an&(noise(X,Y,4)>.88),'#f08a5a')
    for x,w_,h in((-52,17,22),(-26,13,12)):
        m=(np.abs(q-x)<w_)&(Y>180-h+3*noise(np.floor(X/2),X*0,3)); m&=Y<186; hole&=~m; paint(i,m,'#45746a'); paint(i,m&((np.abs(q-x)%5)<1),'#2c5450'); paint(i,m&(Y<182-h+3*noise(np.floor(X/2),X*0,3)),'#a0c4ac')
    hole=L.pillars(i,hole,'#6c9c8c','#d8f6e4','#55a8a4',12,66)
    al=(noise(np.floor(X/2),np.floor(Y/2),7)>.58)&(np.abs(a-91)<16)&(Y>140+20*noise(np.floor(X/3),X*0,2)); paint(i,al&~hole,'#12402c'); paint(i,al&~hole&(noise(X,Y,2)>.8),'#3c9458')
    for sx in(-1,1): e=np.hypot(q-sx*91,Y-120); i+=(np.clip(1-e/26,0,1)**2*.5)[...,None]*hexc('#ffb84a'); paint(i,e<4.5,'#ffd08a'); paint(i,e<2,'#d8f6e4')
    L.finish(i,hole)
    L.ground(lambda r,t,x,y:((np.abs(r-1)<.05)|(np.abs(r-.84+.05*np.sin(t*16))<.035)|((np.abs(x)<.035)|(np.abs(np.abs(x)-.26)<.035)&(y<.02))&(y>-.55)&(y<.6)|(np.abs(y-.02)<.05)&(np.abs(x)<.28),np.abs(r-1)<.018),'#2e8088','#92d4c4','#2e8088')
def abyss():      # the gate has cracked, and the black sun is close enough to pull it apart
    L=Room('abyss')
    def sky(i):
        d=R(0,112); t=np.arctan2(Y-112,q); i+=(np.clip(1-d/130,0,1)*(np.sin(t*4+d/6)*.5+.5)*.9)[...,None]*hexc('#8444b8')
        e=np.hypot(q+ (Y-112)*.35,(Y-112-q*.35)*3.6); paint(i,(e<98)&(e>66),'#8444b8'); paint(i,(e<92)&(e>72),'#d8a0ff'); paint(i,d<48,'#b060f0'); paint(i,d<45,'#f6e4ff'); paint(i,d<42.5,'#04020a'); fr=(Y-112-q*.35)>0; paint(i,(e<92)&(e>72)&fr,'#f6e4ff'); paint(i,(e<98)&(e>92)&fr,'#b060f0')
    L.sky('#0c0618','#3e2064','#5c3088',170,120,'#d8a0ff',sky); L.tint(clouds=([],'#8444b8'),far=(['#8444b8'],'#180c2a'),mid=(['#b060f0'],'#0c0618'),near=(['#e060c0'],'#04020a'),mist=([],'#b060f0'),veil=([],'#8444b8'))
    r=np.hypot(q,(Y-108)*.92); th=np.arctan2(Y-108,q); jag=5*noise(np.floor(th*7),q*0,3); i=brickwall('#352c4e','#0c0618',24,12); hole=(r<70)&(Y<180)
    paint(i,(r<86)&(Y<184),'#0c0618'); ring=(r<83)&(r>=70); paint(i,ring,'#4c4068'); paint(i,ring&(r>81),'#8f7ab0'); paint(i,ring&(np.abs(r-76.5)<2.2)&(np.sin(th*26)>.2)&(np.sin(th*9+1)>-.6),'#d8a0ff'); paint(i,ring&(r<72),'#d8a0ff')
    # the broken quarter: chunks drift inward, light pours through the gap
    gap=(th>-1.25)&(th<-.35)&(r>=70)&(r<92+jag); hole|=gap&(Y>6); 
    for x,y,s_ in((34,40,9),(50,56,8),(62,38,7),(40,66,5),(24,54,4),(69,66,6),(55,24,5)): m=(np.abs(q-x)*.9+np.abs(Y-y+(q-x)*.4)<s_); hole&=~m; paint(i,m,'#4c4068'); paint(i,m&(Y-y+(q-x)*.4<-s_*.3),'#d8a0ff')
    ck=np.zeros((H,W),bool)
    for x0,y0,dx in((66,30,1),(80,60,1.3),(-60,34,-1.2)): 
        x,y=x0,y0
        for k in range(26): x+=dx*(.6+.9*noise(np.float64(k),np.float64(x0))); y+=(noise(np.float64(k),np.float64(y0),2)-.6)*3.4; ck|=(np.abs(q-x)<1.1)&(np.abs(Y-y)<1.8)
    ck&=~hole; paint(i,ck,'#b060f0')
    sill(i,'#352c4e','#d8a0ff','#221c34')
    for x,h,w_,ln in((-58,46,8,.12),(-46,30,6,-.05),(-68,28,5,.2),(56,38,7,-.14),(66,50,8,-.06),(44,22,5,.08)):
        d=q-x-(180-Y)*ln*np.sign(-x)*-1; m=(np.abs(d)<np.minimum((Y-(184-h))*.32,w_))&(Y>184-h)&(Y<187); hole&=~m; paint(i,m,'#5c3088'); paint(i,m&(d<0),'#b060f0'); paint(i,m&(np.abs(d+1)<.9),'#f6e4ff')
    hole=L.pillars(i,hole,'#4c4068','#8f7ab0','#b060f0',10,90); L.finish(i,hole)
    L.ground(lambda r,t,x,y:((np.abs(r-1)<.05)|(np.abs(((t+r*2.2)*5/np.pi)%2-1)<.10+.12*(1-r))&(r<.94)&(r>.26)|(r<.2),(np.abs(r-1)<.018)|(np.abs(r-.23)<.03)),'#8444b8','#d8a0ff','#8444b8')
def citadel():    # behind the great clock, with its furnace running red hot
    L=Room('citadel',['#5a2414','#a04018','#ffe8b0'])
    def sky(i): i[:]=i; 
    L.sky('#0e121c','#5a2414','#a04018',165,40,'#c86a28',sky); L.tint(clouds=([],'#26303f'),far=([],'#26303f'),mid=(['#c86a28'],'#181f2c'),near=([],'#0e121c'),mist=([],'#c86a28'),veil=([],'#384557'))
    px,py=X%40,Y%30; i=new('#26303f'); i*=(.8+.35*noise(np.floor(X/40)%12,np.floor(Y/30),6))[...,None]; paint(i,(px<1)|(py<1),'#0e121c'); paint(i,(py>=1)&(py<2),'#384557'); paint(i,(np.abs(np.abs(px-20)-16)<1)&(np.abs(np.abs(py-15)-11)<1),'#7688a0')
    c=(0,104); r=R(*c); t=np.arctan2(Y-c[1],q); paint(i,r<80,'#0e121c'); paint(i,r<78,'#526175'); paint(i,(r<78)&(r>76.5),'#a6b8cc'); paint(i,(np.abs(r-74)<1.2)&(np.sin(t*24)>.6),'#e0ecf8'); paint(i,r<71,'#c86a28'); hole=r<69
    # clock face seen from behind: hour marks, spokes, and hands stuck one tick before midnight
    f=(np.abs(r-52)<1.6)|((r>54)&(r<67)&(np.abs(np.sin(t*6))*r<2.6))|((r<52)&(r>12)&(np.abs(np.sin(t*3+.5))*r<1.6)); 
    ha=lambda ang,l,w_:(np.abs(q*np.cos(ang)+(Y-c[1])*np.sin(ang))<w_*np.clip(1.15-(q*np.sin(ang)-(Y-c[1])*np.cos(ang))/l,0,1))&((q*np.sin(ang)-(Y-c[1])*np.cos(ang))>-10)&((q*np.sin(ang)-(Y-c[1])*np.cos(ang))<l)
    hd=ha(-.12,60,5)|ha(-.42,38,6.5)|(r<8); f&=hole; hole&=~(f|hd); paint(i,f,'#181f2c'); paint(i,hd,'#0e121c'); paint(i,(r<8)&(r>5.5),'#c86a28'); paint(i,r<3,'#ffc060')
    # gear trains climbing both sides of the room
    def gear(x,y,R_,n,col,hi,ph=0):
        global q; e=np.hypot(q-x,Y-y); u=np.arctan2(Y-y,q-x)+ph; m=e<R_+2.6*(np.sin(u*n)>0); m&=~((e>R_*.42)&(e<R_*.74)&(np.abs(np.sin(u*2.5))>.32)); return m,e
    for x,y,R_,n,ph in((-66,166,19,14,0),(-38,180,11,9,.3),(62,170,16,12,.2),(40,184,9,8,0),(-73,132,10,8,.1),(74,138,12,9,.4)):
        m,e=gear(x,y,R_,n,0,0,ph); m&=Y<FL; hole&=~m; paint(i,m,'#384557'); paint(i,m&(np.abs(e-R_+1)<1),'#7688a0'); paint(i,e<R_*.2,'#ffc060')
    sill(i,'#526175','#ffc060','#181f2c',184)
    for x in(-20,-7,7,20): m=(np.abs(q-x)<4.4)&(Y>186)&(Y<FL); paint(i,m,'#c86a28'); paint(i,m&(Y>189),'#ffe8b0')
    hole&=Y<184; hole=L.pillars(i,hole,'#526175','#a6b8cc','#c86a28',11,60); m=(np.abs(a-91)<11)&((Y%18)<2)&(Y<FL); paint(i,m,'#26303f'); m=(np.abs(np.abs(a-91)-7.5)<1.1)&(np.abs(Y%18-6)<1.1)&(Y<FL-11); paint(i,m,'#a6b8cc')
    for sx in(-1,1): m=(np.abs(q-sx*91)<4.5)&(np.abs(Y-122)<13); i+=(np.clip(1-R(sx*91,122)/30,0,1)**2*.6)[...,None]*hexc('#c86a28'); paint(i,m,'#0e121c'); paint(i,(np.abs(q-sx*91)<3)&(np.abs(Y-122)<11),'#c86a28'); paint(i,(np.abs(q-sx*91)<1.5)&(np.abs(Y-123)<9),'#ffe8b0')
    L.finish(i,hole)
    L.ground(lambda r,t,x,y:((r<.86+.13*(np.sin(t*14)>0))&(r>.74)|(np.abs(r-.3)<.05)|(r<.75)&(r>.3)&(np.abs(np.sin(t*3))*r<.045),(np.abs(r-.78)<.018)|(r<.1)),'#7688a0','#ffc060','#c86a28')
def hellgate():   # the gate itself. The eclipse was never a sun: it has been an eye all along
    L=Room('hellgate',['#fff6d0'])
    def sky(i):
        d=R(0,112); t=np.arctan2(Y-112,q); i+=(np.clip(1-d/150,0,1)*(np.sin(t*11+d/16)*.35+.4))[...,None]*hexc('#c83410')
        lid=lambda s:np.abs(Y-112)<s*np.clip(1-(q/78)**2,0,1)**.8; paint(i,lid(50),'#080304'); paint(i,lid(43),'#f06a1c'); paint(i,lid(43)&(np.sin(t*26+d*.2)>.55)&(d>34),'#c83410'); paint(i,lid(43)&(d<35),'#c83410'); paint(i,lid(43)&(d<33),'#ffb040'); paint(i,lid(43)&(d<33)&(np.sin(t*30)>.3)&(d>15),'#f06a1c'); paint(i,lid(43)&(d<18),'#ffe89a')
        paint(i,lid(43)&(np.abs(q)<7*np.clip(1-((Y-112)/33)**2,0,1)),'#080304'); paint(i,R(-13,98)<4,'#fff6d0')
    L.sky('#14080a','#8c1c0c','#c83410',175,extra=sky); L.tint(clouds=([],'#2c0806'),far=(['#ffb040'],'#2c0806'),mid=(['#ffb040','#f06a1c'],'#14080a'),near=(['#ffb040'],'#080304'),mist=([],'#f06a1c'),veil=([],'#c83410'))
    cr=noise(np.floor((X+6*np.sin(Y/11))/12)%40,np.floor((Y+5*np.sin(X/480*12*np.pi))/14),4); i=hexc('#381a1c')*(.65+.6*cr[...,None]); e=((X+6*np.sin(Y/11))%12<1)|((Y+5*np.sin(X/480*12*np.pi))%14<1); paint(i,e,'#080304'); paint(i,e&(noise(np.floor(X/12),np.floor(Y/14),8)>.6),'#f06a1c')
    w=arch2(70,96,84,1.3); paint(i,w(12),'#080304'); paint(i,w(10),'#52282a'); paint(i,w(10)&~w(8),'#a07868'); paint(i,w(1.5),'#f06a1c'); hole=w(0)
    tp=96-84*np.sqrt(np.clip(1-(a/70)**1.3,0,1))
    up=hole&(Y<tp+22*(1-np.abs(((q+7)%14)-7)/7*1.0)*(1-.35*(np.floor((q+7)/14)%2))+1); up|=hole&(a>70-17*(1-np.abs(((Y+200)%18)-9)/9))&(Y>84); paint(i,up,'#d8c0a0'); paint(i,up&(((q+7)%14)>7)&(a<56)|up&(((Y+200)%18)>9)&(a>=56),'#a07868'); hole&=~up
    lo=(Y>181-19*(1-np.abs(((q)%16)-8)/8))&(Y<184)&(a<70); hole&=~lo; paint(i,lo,'#d8c0a0'); paint(i,lo&((q%16)>8),'#a07868')
    sill(i,'#52282a','#ffb040','#241012',182)
    hole=L.pillars(i,hole,'#52282a','#a07868','#f06a1c',11,84)
    for sx in(-1,1):
        d=q-sx*91; sk=(np.hypot(d,(Y-118)*.95)<12)|((np.abs(d)<7.5)&(Y>124)&(Y<138)); paint(i,sk,'#a07868'); paint(i,sk&(d<-3),'#d8c0a0'); D_=np.abs(d); paint(i,(np.hypot(D_-4.8,Y-119)<3.4)|((D_<1.4)&(Y>124)&(Y<128))|((D_%3<1)&(Y>132)&(Y<138)&(D_<7)),'#080304'); paint(i,np.hypot(D_-4.8,Y-119)<1.9,'#ffb040'); hn=(np.hypot(D_-15,Y-104)<11)&(np.hypot(D_-18,Y-99)>10); paint(i,hn&~hole,'#d8c0a0'); f=flame(sx*91,107,24,7); paint(i,f,'#f06a1c'); paint(i,flame(sx*91,107,13,3.5),'#ffe89a')
    L.finish(i,hole)
    L.ground(lambda r,t,x,y:((np.abs(r-1)<.055)|(np.abs(r-.82)<.03)|(r<.82)&(np.minimum.reduce([np.abs(x*np.cos(p)+y*np.sin(p)-.26) for p in np.arange(5)*2*np.pi/5+np.pi/2])<.035),(np.abs(r-1)<.02)),'#f06a1c','#ffe89a','#f06a1c')
globals()[sys.argv[1]]()
