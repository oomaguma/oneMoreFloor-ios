# The Crypts' boss room: the far end of the same hall. Same stone, same trim, same
# graveyard outside, but the windows give way to one great broken one, the moon
# has turned red, and the wall is stacked with the dead.
from level import *
PAL=['#08060e','#110c1b','#1b142a','#2a2140','#3d3158','#574872','#7a6896','#a598ba','#0d1830','#142a3c','#214258','#34607a','#4f86a6','#7fb4c4','#b5cfc9','#e6f3e4','#ffcf78','#1e0a16','#3c1020','#6a1c28','#a83434','#e0705a','#ffc0a0']
L=Level('crypts_boss',PAL)
def moon(i):
    paint(i,np.hypot(X-MX,Y-124)<38,'#e0705a'); paint(i,np.hypot(X-MX+3,Y-121)<33,'#ffc0a0',.35)
    for dx,dy,q in((-15,-9,7),(13,8,8),(6,-19,4),(-18,13,5),(21,-9,4)): paint(i,np.hypot(X-MX-dx,Y-124-dy)<q,'#a83434',.7)
L.sky('#0d1830','#6a1c28','#a83434',170,40,'#7fb4c4',moon)
hw=68; w=lambda g:(A2<hw+g)&(Y>104-(80+g)*np.sqrt(np.clip(1-(A2/(hw+g))**1.6,0,1)))&(Y<180+g*.5); A2=np.abs(X-240); q=X-240
i=brickwall('#33294a','#150f22',20,9)
# bone shelves: rows of skulls built into the wall on both sides
SK=['.www.','wwwww','wkwkw','wwwww','.wkw.']
sh=(A2>108)&(((Y>52)&(Y<92))|((Y>104)&(Y<144))|((Y>156)&(Y<186))); sh&=(A2<166)&(A2>110); paint(i,sh,'#110c1b')
for y0,y1 in((52,92),(104,144),(156,186)):
    for ry,y in enumerate(range(y0+3,y1-5,7)):
        for x in range(3,476,7):
            xx=x+(ry%2)*3
            if xx<475 and sh[y,xx] and sh[y+4,xx+4] and noise(np.float64(x),np.float64(y),2)>.1:
                c='#7a6896' if noise(np.float64(x),np.float64(y),5)>.4 else '#574872'
                sprite(i,xx,y,SK,{'w':c,'k':'#110c1b'})
    e=(A2>106)&(A2<170)&((np.abs(Y-y1-1)<2)|(np.abs(Y-y0+1)<1.5)); paint(i,e,'#6b5a88'); paint(i,e&((Y<y1)&(Y>=y1-1)|(np.abs(Y-y0+2)<.6)),'#a598ba')
# the great window: heavy moulding, a rose at the top, bars snapped off half way
paint(i,w(12),'#150f22'); paint(i,w(10),'#54466f'); paint(i,w(10)&~w(8),'#7a6896'); paint(i,w(2.5),'#e0705a')
ro=np.hypot(q,Y-62); th=np.arctan2(Y-62,q); snap=lambda x:88+18*noise(np.float64(x),np.float64(1),3)
fr=(np.abs(ro-22)<1.8)|(np.abs(ro-9)<1.4)|((ro>9)&(ro<22)&(np.abs(np.sin(th*4))*ro<1.6))|((np.abs(Y-90)<1.8)&(A2>12))
for x in(-50,-32,-15,15,32,50): e_=snap(x); fr|=(np.abs(q-x)<1.5)&(Y>30)&(Y<e_+20)&(Y>62) | (np.abs(q-x)<1.5)&(Y>166-10*noise(np.float64(x),np.float64(2),4))&(Y<181)
fr&=w(0); paint(i,fr,'#110c1b')
hole=w(0)&~fr
# altar steps and the open tomb the boss climbed out of
for k,(hw_,y) in enumerate(((66,188),(56,181),(47,174))): s=(A2<hw_)&(Y>=y)&(Y<FL); hole&=~s; paint(i,s,('#2a2140','#3d3158','#574872')[k]); paint(i,s&(Y<y+1),'#e0705a',.75)
t=(A2<28)&(Y>=161)&(Y<175); hole&=~t; paint(i,t,'#3d3158'); paint(i,t&(Y<163),'#a598ba'); paint(i,t&(np.abs(A2%14-7)<4)&(Y>165)&(Y<172),'#2a2140')
lid=(np.abs((Y-152)-(q-38)*-.9)<3)&(q>23)&(q<46); hole&=~lid; paint(i,lid,'#574872'); paint(i,lid&((Y-152)-(q-38)*-.9<-1.5),'#e0705a')
gl=np.clip(1-np.hypot(q/2.2,Y-160)/22,0,1)**2; 
paint(i,(Y>=186)&(Y<FL)&(A2>=66),'#2a2140'); 
# two heavy pillars with chains, matching the hall's but thicker and lit red inside
for sx in(-1,1):
    d=X-(240+sx*91); a=np.abs(d); m=(a<11)&(Y<FL); hole&=~(a<11); i[m]=(hexc('#5f4f7c')*(1-.6*np.abs(d+sx*3)/14)[...,None])[m]; paint(i,m&(d*-sx>8.5),'#a83434')
    for y0,h_,w_ in((70,7,15),(FL-11,11,16)): b=(a<w_)&(Y>=y0)&(Y<y0+h_); paint(i,b,'#4a3c64'); paint(i,b&(Y<y0+1),'#8d7aa8')
    i+=(np.clip(1-np.hypot(d,Y-146)/30,0,1)**2*.6)[...,None]*hexc('#a83434'); paint(i,(a<5)&(np.abs(Y-146)<7),'#110c1b'); paint(i,(a<3.4)&(np.abs(Y-146)<5),'#e0705a'); paint(i,(a<1.4)&(np.abs(Y-147)<3),'#ffc0a0')
    ch=(np.abs(q-sx*59)<1.6)&(Y>40)&(Y<104)&((Y%5)<3.4); ch|=(np.abs(q-sx*41)<1.6)&(Y<76)&(Y>28)&((Y%5)<3.4); hole&=~ch; paint(i,ch,'#1b142a')
# candles crowd the steps, still the hall's warm colour
for x,y,h in((-63,188,8),(-59,188,12),(-53,181,7),(-49,181,10),(-42,174,8),(42,174,10),(52,181,11),(60,188,9),(64,188,6)):
    c=(q>=x-1)&(q<x+2)&(Y>=y-h)&(Y<y); hole&=~c; paint(i,c,'#b5cfc9'); f=(np.abs(q-x)<1)&(Y>=y-h-4)&(Y<y-h); hole&=~f; paint(i,f,'#ffcf78')
L.save('wall',i,(Y<FL)&~hole)
# both ends of the room are the ordinary hall, so the join is invisible: the last
# normal pillar stands exactly where the boss room's own stonework begins
b=np.array(Image.open('layers/crypts_boss/wall.png')); h=np.array(Image.open('layers/crypts/wall.png')); edge=(X<72)|(X>=409)
b[edge]=h[edge]; Image.fromarray(b).save('layers/crypts_boss/wall.png')
# floor: the same slabs, the window's light now red, and a summoning ring cut in the stone
L.floor('#2c2340','#120d1d','#a83434',.5)
f=np.array(Image.open('layers/crypts_boss/floor.png')).astype(float); fx,fy=np.meshgrid((np.arange(1440)+.5)/360-2.5,np.arange(76.)+.5)   # bays from centre (texture spans 4)
sc=1+fy/40; px=(fx-.0)*120*sc   # screen px from the middle at rest
n_=np.array(Image.open('layers/crypts/floor.png')).astype(float); L2=Level('crypts_boss',PAL); L2.floor('#2c2340','#120d1d','#a83434',0.); dark=np.array(Image.open('layers/crypts_boss/floor.png')).astype(float)
bay=np.floor(fx+2.5); f=np.where((bay==0)[...,None],n_,np.where((bay==2)[...,None],f,dark))   # blue light in the hall, red only under the great window
f2=f.copy(); r=np.hypot(px/74,(fy-28)/21); an=np.arctan2((fy-28)/21,px/74)
ring=(np.abs(r-1)<.055)|(np.abs(r-.8)<.035)|((r>.8)&(r<1)&(np.sin(an*14)>.55)&(np.sin(an*5)>-.3))|((r<.8)&(np.abs(np.cos(an*1.5+np.pi/4))*r<.03))
f2[ring]=hexc('#a83434'); f2[(np.abs(r-1)<.02)]=hexc('#e0705a')
Image.fromarray(L.snap(f2).astype('uint8')).save('layers/crypts_boss/floor.png')
# the graveyard is the very same drawing, only its colours follow the red moon
for n,c in(('clouds','#6a1c28'),('far','#3c1020'),('mid','#1e0a16'),('near','#110c1b'),('mist','#a83434'),('veil','#6a1c28')):
    a=np.array(Image.open(f'layers/crypts/{n}.png')); lit=(a[...,0]>200); a[...,:3]=np.where(lit[...,None],a[...,:3],hexc(c)).astype('uint8'); Image.fromarray(a).save(f'layers/crypts_boss/{n}.png')
