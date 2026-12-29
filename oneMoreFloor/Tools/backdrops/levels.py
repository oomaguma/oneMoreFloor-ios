# The six levels besides The Crypts. Same skeleton, different world outside.
import sys
from level import *
def entrance():   # sunset over pine forest, seen from the gatehouse
    L=Level('entrance',['#0d0b12','#17151f','#24232f','#353544','#4a4b5c','#666879','#878a98','#2a1a30','#4a2440','#7a3448','#b04a48','#dc7848','#f4b060','#ffe2a0','#1c1c30','#262c40','#33283e','#543048','#2a1810','#6b5040','#e8822e','#2c4030','#476044'])
    def sun(i): paint(i,np.hypot(X-MX,Y-MY-10)<21,'#ffe2a0')
    L.sky('#2a1a30','#dc6848','#d08040',190,extra=sun); L.clouds('#7a3448',.85,3,88,140)
    m=peaks([(20,44,.8,170),(110,34,.7,170),(178,46,.8,170),(300,40,.8,170),(372,56,.9,170),(450,34,.7,170)]); L.save('far',new('#7a3448'),m)
    m=peaks([(60,20,.35,176),(215,14,.3,176),(330,22,.35,176)])|(Y>172); 
    for k in range(40): x=k*12+(k*7%5); h=9+k*5%8; m|=(np.abs(wrap(x))<(Y-(172-h))*.34)&(Y>172-h)&(Y<176)
    L.save('mid',new('#4a2440'),m)
    m=Y>184+2*wave(4)
    for k in range(17):
        x=k*W/17+(k*11%9); h=26+k*7%19
        for t in range(4): y0=188-h+t*h*.22; m|=(np.abs(wrap(x))<(Y-y0)*.42)&(Y>y0)&(Y<y0+h*.34)
        m|=(np.abs(wrap(x))<1.2)&(Y>188-h*.3)
    L.save('near',new('#1c1c30'),m); L.mist('#dc7848',180,.45)
    w=arch(45,92,45,2); i=brickwall('#3c3d4d','#17151f'); paint(i,w(10),'#17151f'); paint(i,w(8),'#666879'); paint(i,w(8)&((np.floor(np.arctan2(Y-92,q0)*7)%2)==0)&(Y<92),'#4a4b5c'); paint(i,w(1.5),'#dc7848')
    port=(Y<58+(np.abs(A%14-7)<2)*6-(np.abs(A%14-7)>=2)*6)&w(0)&((np.abs(A%14-7)<1.6)|(Y%12<2))   # raised portcullis
    paint(i,port,'#17151f'); paint(i,(Y>=180)&(Y<186),'#666879'); paint(i,(Y>=180)&(Y<181),'#f4b060'); paint(i,(Y>=186)&(Y<FL),'#24232f')
    pillar(i,'#5a5c6e','#878a98',8,86); torch(i)
    ivy=(noise(np.floor(X/2)%240,np.floor(Y/2),3)>.45)&(np.abs(D-9-3*np.sin(Y/6))<4)&(Y<70+24*noise(np.floor(X/4)%120,X*0,6)); paint(i,ivy,'#2c4030'); paint(i,ivy&(noise(X,Y,1)>.7),'#476044')
    L.wall(i,w(0)&~port); L.floor('#34343f','#0d0b12','#dc7848',.42); L.veil('#7a3448',.25)
def orc():        # war camp under a smoking volcano, through a log palisade
    L=Level('orc',['#0e0806','#1c100a','#2e1b10','#452a18','#633e22','#87592f','#b07c44','#2a1210','#48201a','#6e2e1c','#a04a20','#d9782a','#ffb84a','#ffe49a','#381410','#8c2420','#c03a2c','#d8c8a0','#9a8a6a'])
    def fire(i): 
        v=Y>MY-26+np.abs(X-MX)*.62+2*noise(np.floor(X/3),X*0,2); v&=np.abs(X-MX)>-1; v&=Y>MY-14; paint(i,v,'#48201a'); glow(i,MX,MY-18,34,'#d9782a',1.); paint(i,(np.abs(X-MX-3*np.sin(Y/6))<1.6+(Y-MY+14)*.05)&(Y>MY-15)&(Y<MY+40),'#ffb84a'); paint(i,(np.abs(X-MX)<11)&(np.abs(Y-MY+14)<1.6),'#ffe49a')
    L.sky('#2a1210','#a04a20','#c05a20',180,extra=fire); L.clouds('#48201a',1.,6,84,130,11)
    m=peaks([(30,30,.7,172),(120,24,.6,172),(330,28,.6,172),(420,36,.8,172)])
    for x,h in((70,40),(180,34),(296,38),(390,30)): tower(m,x,h,11,174,0); m|=(np.abs(wrap(x))<9)&(np.abs(Y-(174-h))<3); m|=(np.abs(wrap(x+5))<5)&(np.abs(Y-(174-h-9))<3)|(np.abs(wrap(x))<.8)&(Y>174-h-13)&(Y<174)
    i=new('#6e2e1c'); dots(i,[(70,142),(180,148),(296,146),(390,152)],'#ffb84a'); L.save('far',i,m)
    m=Y>176+2*wave(3); i=new('#381410')
    for k in range(11): x=k*W/11+(k*13%17); h=15+k*5%8; m|=(np.abs(wrap(x))<(Y-(178-h))*.75)&(Y>178-h)&(Y<182); m|=(np.abs(np.abs(wrap(x))-(178-h-Y)*.6)<.8)&(Y>178-h-6)&(Y<=178-h)
    for k in range(11): x=k*W/11+(k*13%17); paint(i,(np.abs(wrap(x))<(Y-170)*.35)&(Y>169),'#d9782a')
    L.save('mid',i,m)
    m=Y>186+wave(5); i=new('#1c100a')
    for k in range(24): x=k*20+(k*7%9); h=12+k*11%14; m|=(np.abs(wrap(x)-(188-Y)*.25*(1 if k%2 else -1))<np.clip((Y-(188-h))*.3,0,1.8))&(Y>188-h)
    for x in(52,206,274,430):
        m|=(np.abs(wrap(x))<7)&(Y>180)&(Y<190); f=(np.abs(wrap(x)+2*np.sin(Y/3))<np.clip((Y-160)*.35,0,6))&(Y>160)&(Y<182); m|=f; paint(i,f,'#d9782a'); paint(i,f&(np.abs(wrap(x))<2)&(Y>170),'#ffe49a')
    L.save('near',i,m); L.mist('#6e2e1c',178,.55)
    # palisade: sharpened logs, thicker at the posts, open to the sky between
    lx=(X%15)-7.5; idx=np.floor(X/15)%32; bark=hexc('#633e22')*(1-.65*np.abs(lx+2)/9)[...,None]*(.8+.35*noise(idx,idx*0,3))[...,None]; bark*=np.where((noise(np.floor(X/2)%240,np.floor(Y/9),5)>.86)[...,None],.6,1.)
    i=bark.copy(); paint(i,np.abs(lx)>6.7,'#0e0806'); hl=arch(44,78,30,2.6)
    j=noise(idx,idx*0,8)*9; lowtop=FL-19-j*.7+np.abs(lx)*1.1; hole=(A<45)&(Y>58)&(Y<lowtop)
    paint(i,(A<45)&(np.abs(Y-lowtop)<1.6),'#b07c44'); 
    for y in(46,): b=(np.abs(Y-y-7)<8); i[b]=(hexc('#87592f')*(1-.5*np.abs(Y-y-4)/12)[...,None])[b]; paint(i,b&(noise(np.floor(X/6)%80,np.floor(Y/2),1)>.8),'#452a18'); paint(i,(np.abs(Y-y+1)<.8),'#b07c44'); paint(i,(np.abs(Y-y-15)<.9),'#0e0806')
    rope=(np.abs(D-6)<12)&(np.abs(((Y-54)+dp)%6)<2)&(Y>44)&(Y<64)&(D<13); paint(i,rope,'#b07c44')
    post=(D<14)&(Y<FL); paint(i,post&(D>12.8),'#0e0806')
    ban=(D<10)&(Y>70)&(Y<118-np.abs(((dp+10)%10)-5)*1.6); paint(i,ban,'#8c2420'); paint(i,ban&(dp<-6),'#c03a2c'); paint(i,(D<11)&(np.abs(Y-70)<1.6),'#b07c44')
    sk=(np.hypot(dp,(Y-88))<6.5)|((D<4)&(Y>90)&(Y<99)); paint(i,sk,'#d8c8a0'); paint(i,(np.hypot(D-2.6,Y-89)<1.7)|((D%2<1)&(Y>95)&(Y<99)&(D<4)),'#381410'); paint(i,(np.hypot(D-9,Y-80)<5)&(np.hypot(D-11,Y-78)>4.6),'#d8c8a0')
    fb=(np.abs(Y-168)<4)&(A>=45); torch(i,'#d9702a',146); L.wall(i,hole); L.floor('#4a2e1c','#0e0806','#d9782a',.35,3); L.veil('#6e2e1c',.3)
def sunken():     # drowned city under light shafts, through a broken colonnade
    L=Level('sunken',['#031018','#07202c','#0c3040','#124658','#1c6070','#2e8088','#55a8a4','#92d4c4','#d8f6e4','#1c3a3c','#2c5450','#45746a','#6c9c8c','#a0c4ac','#12402c','#1f6640','#3c9458','#f08a5a','#ffd08a'])
    def rays(i):
        for x,a in((-70,.28),(-24,.5),(22,.55),(66,.32)): d=np.abs(X-MX-x-(Y-30)*x*.006); i+=(np.clip(1-d/(7+Y*.07),0,1)*np.clip(1-Y/215,0,1)*a)[...,None]*hexc('#55a8a4')
    L.sky('#07202c','#2e8088','#2e8088',185,extra=rays)
    # a shoal of fish instead of clouds
    m=np.zeros((H,W),bool); g=rng(5)
    for cx,cy in((70,118),(235,104),(262,146),(400,128)):
        for k in range(13): x,y=cx+g.normal(0,16),cy+g.normal(0,6); a=wrap(x); m|=(np.abs(a)/3.2+np.abs(Y-y)/1.5<1)|((a<-2)&(a>-5)&(np.abs(Y-y)<(-a-2)*.7))
    L.save('clouds',new('#92d4c4'),m)
    m=Y>172+3*wave(2)
    for x,h,w in((40,34,16),(96,52,10),(168,30,20),(196,40,9),(292,46,10),(318,28,22),(380,46,10),(440,32,18)):
        a=np.abs(wrap(x)); m|=(a<w/2)&(Y>174-h)
        if w>14: m|=np.hypot(a,(Y-(174-h))*1.1)<w/2+1; m|=(a<.9)&(Y>174-h-w*.8)&(Y<174)
        else: tower(m,x,h,w,174,.9,.5)
    # the drowned temple: steps, columns and a cracked dome, dead centre
    a=np.abs(wrap(240)); T=(a<30)&(np.abs(Y-137)<3)|(a<27)&(Y>137)&(Y<172)&((a%9)<4.6)|(np.hypot(a,(Y-134)*1.05)<23)&(Y<136)&~((np.abs(wrap(247)-(Y-118)*.4)<1.2)&(Y<126))|(a<1.2)&(Y>101)&(Y<116)|(a<26+(Y-164)*.9)&(Y>164)
    m|=T; i=new('#1c6070'); paint(i,T,'#124658'); paint(i,(a<27)&(Y>140)&(Y<164)&((a%9)>=4.6),'#2e8088'); paint(i,(a<4)&(Y>146)&(Y<165),'#ffd08a'); m|=(a<27)&(Y>137)&(Y<165)
    dots(i,[(96,136),(96,146),(196,146),(292,142),(292,152),(380,142)],'#ffd08a'); L.save('far',i,m)
    m=Y>179+3*wave(3,1)
    for k in range(9):
        x=k*W/9+(k*17%19); h=22+k*13%22; a=np.abs(wrap(x)); m|=(a<3.6)&(Y>182-h+3*noise(np.floor(X),X*0,k)); m|=(a<5.5)&(Y>178)
        if k%3==0: m|=(a<6)&(np.abs(Y-(182-h))<2); m|=(np.abs(wrap(x+13))<15)&(np.abs(Y-(182-h-3))<2.4)
    L.save('mid',new('#124658'),m)
    m=Y>187+2*wave(4,2); i=new('#0c3040')
    for k in range(34):
        x=k*W/34+(k*5%7); h=18+k*17%34; s=(np.abs(wrap(x)+3.2*np.sin(Y/7+k))<1.5+.9*np.sin(Y/2.4+k))&(Y>190-h); m|=s
        if k%3==0: paint(i,s,'#12402c')
    L.save('near',i,m); L.mist('#2e8088',182,.5)
    w=arch(47,84,40,3); i=brickwall('#35605a','#07202c',30,13); paint(i,w(9),'#07202c'); paint(i,w(7),'#6c9c8c'); paint(i,w(7)&(np.floor(X/5)%2==0)&(Y<80),'#45746a'); paint(i,w(1.5),'#92d4c4')
    paint(i,(Y>=180)&(Y<186),'#6c9c8c'); paint(i,(Y>=180)&(Y<181),'#d8f6e4'); paint(i,(Y>=186)&(Y<FL),'#1c3a3c')
    pillar(i,'#6c9c8c','#d8f6e4',9,80); paint(i,(D<9)&(Y>86)&(Y<FL-8)&((dp%4)<1),'#45746a')
    al=(Y>FL-34-26*noise(np.floor(X/3)%160,X*0,4))&(noise(np.floor(X/2)%240,np.floor(Y/2),7)>.62)&(D<13); paint(i,al,'#1f6640'); paint(i,al&(noise(X,Y,2)>.75),'#3c9458')
    vine=np.zeros((H,W),bool)
    for o,h in((-34,30),(-22,17),(29,38),(38,22)): vine|=(np.abs(q0-o-2*np.sin(Y/6+o))<1.2+.9*np.sin(Y/2))&(Y<62+h)&(Y>40)
    paint(i,vine,'#12402c'); paint(i,vine&(noise(X,Y,9)>.7),'#1f6640')
    cor=(np.hypot(D-10,Y-(FL-10))<5)&(noise(X%480,Y,3)>.4); paint(i,cor,'#f08a5a')
    lamp(i,'#2e8088',0,150,r=30); paint(i,np.hypot(dp,Y-150)<4,'#92d4c4'); paint(i,np.hypot(dp+1,Y-151)<2,'#d8f6e4')
    L.wall(i,w(0)&~vine); L.floor('#24504e','#07202c','#55a8a4',.5,3); L.veil('#1c6070',.3)
def abyss():      # a black sun and drifting islands, through shattered ring gates
    L=Level('abyss',['#04020a','#0c0618','#180c2a','#281444','#3e2064','#5c3088','#8444b8','#b060f0','#d8a0ff','#f6e4ff','#141020','#221c34','#352c4e','#4c4068','#6a5c8a','#30104a','#e060c0'])
    def hole(i):
        d=np.hypot(X-MX,(Y-MY)); th=np.arctan2(Y-MY,X-MX); sw=np.sin(th*3+d/7)*.5+.5; i+=(np.clip(1-d/110,0,1)*sw*.6)[...,None]*hexc('#8444b8')
        e=np.hypot(X-MX,(Y-MY)*3.4); paint(i,(e<52)&(e>37)&((Y<MY)|(d>23)),'#d8a0ff'); paint(i,(d<27),'#b060f0'); paint(i,d<24,'#f6e4ff'); paint(i,d<22,'#04020a'); paint(i,(e<50)&(e>40)&(Y>=MY),'#f6e4ff')
    L.sky('#0c0618','#3e2064','#5c3088',190,120,'#b060f0',hole); L.clouds('#5c3088',.6,8,84,170,8)
    def isle(m,i,x,y,w,c,cr):
        a=np.abs(wrap(x)); top=y-2*np.cos(a/w*2)+noise(np.floor(X/2)%240,X*0,x); b=(Y>top)&(Y<y+(w-a)*.95+3*noise(np.floor(X/3)%160,X*0,x+1))&(a<w); m|=b; paint(i,b&(Y<top+1.6),c)
        for o,h in((-.45,.5),(.1,.8),(.5,.4)): q=(np.abs(wrap(x+o*w))<(Y-(y-h*w))*.2)&(Y>y-h*w)&(Y<y+2)&(np.abs(wrap(x+o*w))<w*.13); m|=q; paint(i,q,cr)
    for nm,base,c,cr,its in(('far','#281444','#5c3088','#8444b8',((40,112,15),(120,140,20),(196,104,12),(290,112,14),(350,142,22),(440,120,16))),('mid','#180c2a','#4c4068','#b060f0',((80,160,24),(186,162,17),(300,158,20),(400,168,26))),('near','#0c0618','#352c4e','#e060c0',((20,184,30),(140,182,20),(212,190,24),(330,186,30),(440,182,24)))):
        m=np.zeros((H,W),bool); i=new(base); [isle(m,i,*t,c,cr) for t in its]; L.save(nm,i,m)
    L.mist('#8444b8',186,.5)
    r=np.hypot(q0,(Y-122)*.86); jag=3*noise(np.floor(np.arctan2(Y-122,q0)*9),q0*0,3); hole_=(r<51+jag*.6)&(Y<184); i=brickwall('#352c4e','#0c0618',24,12)
    paint(i,(r<61)&(Y<186),'#0c0618'); ring=(r<59)&(Y<186); paint(i,ring,'#4c4068'); paint(i,ring&(r>57.4),'#6a5c8a'); th=np.arctan2(Y-122,q0)
    rune=(np.abs(r-55.5)<1.7)&(np.sin(th*22)>.25)&(np.sin(th*7+1)>-.6); paint(i,rune,'#b060f0'); paint(i,(r<53)&(Y<186),'#d8a0ff',.7)
    paint(i,(Y>=184)&(Y<FL),'#221c34'); paint(i,(Y>=184)&(Y<185),'#8444b8')
    pillar(i,'#4c4068','#8f7ab0',6,66); lamp(i,'#8444b8',0,132,r=40)
    for o,h,wd in((0,34,5),(-7,20,3.5),(7,24,3.5)): a=np.abs(dp-o); q=(a<np.minimum((Y-(FL-8-h))*.3,wd))&(Y>FL-8-h)&(Y<FL-4); paint(i,q,'#8444b8'); paint(i,q&(dp-o<0),'#d8a0ff'); paint(i,q&(np.abs(dp-o)<.8),'#f6e4ff')
    L.wall(i,hole_); L.floor('#281f3e','#04020a','#8444b8',.45,3,'#5c3088'); L.veil('#5c3088',.35)
def citadel():    # foundry city in the snow, through riveted iron windows
    L=Level('citadel',['#06080e','#0e121c','#181f2c','#26303f','#384557','#526175','#7688a0','#a6b8cc','#e0ecf8','#101c38','#1a3260','#2850a0','#4a86e8','#90c0ff','#3a2a1c','#c86a28','#ffc060'])
    def moon(i): 
        g=np.hypot(X-MX,Y-MY); t=np.arctan2(Y-MY,X-MX); gear=g<30+3.5*(np.sin(t*14)>0); paint(i,gear,'#384557'); paint(i,g<26,'#90c0ff'); paint(i,g<24,'#e0ecf8'); paint(i,(g<26)&((np.abs(np.sin(t*3))*g<1.6)|(g<6)),'#384557')   # the great clock
    L.sky('#0e121c','#1a3a70','#4a86e8',180,60,'#a6b8cc',moon); L.clouds('#384557',.9,2,84,140,10)
    m=Y>172; i=new('#1a3260'); p=[]
    for k in range(20):
        x=k*24+(k*7%11); h=22+k*19%34; w=8+k*5%8; tower(m,x,h,w,174,.8 if k%3 else 0,.6); p+=[(x+o,174-h+6+8*j) for j in range(h//9) for o in(-2,2) if (k+j)%2]
    m&=~((np.abs(X-MX)<24)&(Y<158)); dots(i,p,'#90c0ff',.8,1.3); L.save('far',i,m)
    m=Y>180; i=new('#101c38')
    for k in range(10):
        x=k*48+(k*13%15)+18; h=26+k*7%16; a=np.abs(wrap(x)); m|=(a<3.5+(Y-(182-h))*.05)&(Y>182-h); m|=(a<5.5)&(np.abs(Y-(182-h))<2); m|=(np.abs(wrap(x+22))<12)&(Y>166+np.abs(wrap(x+22))%8*.8); paint(i,(np.abs(wrap(x+22))<3)&(np.abs(Y-176)<3),'#c86a28')
    L.save('mid',i,m)
    m=(Y>187)|(np.abs(Y-172)<1.6); a=X%24
    m|=(np.abs(a-12)<1)&(Y>172)|((np.abs((X%24)-(Y-172)*1.6)<1)|(np.abs((X%24)-24+(Y-172)*1.6)<1))&(Y>172)
    for x in(60,180,300,420): g=np.hypot(wrap(x),Y-180); t=np.arctan2(Y-180,wrap(x)); m|=(g<13+2.4*(np.sin(t*10)>0))&~((g<8)&(g>4))
    L.save('near',new('#0e121c'),m); L.mist('#526175',182,.5)
    ch=(A<48)&(Y>34+np.clip(A-28,0,99)*1.0)&(Y<180); f=lambda g:(A<48+g)&(Y>34-g+np.clip(A-28,0,99))&(Y<180+g*.4)
    px,py=X%40,Y%30; i=new('#26303f'); i*=(.8+.35*noise(np.floor(X/40)%12,np.floor(Y/30),6))[...,None]; paint(i,(px<1)|(py<1),'#0e121c'); paint(i,((py>=1)&(py<2)),'#384557'); paint(i,(np.abs(np.abs(px-20)-16)<1)&(np.abs(np.abs(py-15)-11)<1),'#7688a0')
    paint(i,f(10),'#0e121c'); paint(i,f(8),'#526175'); paint(i,f(8)&~f(6.5),'#7688a0'); paint(i,f(1.5),'#90c0ff'); riv=f(8)&~f(1.5)&(X%8<2)&(Y%8<2); paint(i,riv,'#a6b8cc')
    bars=(np.abs(A-32)<1.4)|(np.abs(Y-78)<1.6)|(np.abs(Y-128)<1.2)&(A>31)|(np.abs(np.abs(q0)*.9-(78-Y))<1.1)&(Y<78); paint(i,f(0)&bars,'#181f2c')
    paint(i,(Y>=180)&(Y<186),'#526175'); paint(i,(Y>=180)&(Y<181),'#e0ecf8'); paint(i,(Y>=186)&(Y<FL),'#181f2c')
    pillar(i,'#526175','#a6b8cc',8,70); paint(i,(D<8)&(np.abs((Y%18)-9)<1),'#26303f'); paint(i,(np.abs(D-5.5)<1)&(np.abs((Y%18)-4)<1),'#a6b8cc')
    lamp(i,'#2850a0',0,146,r=34); paint(i,(D<4)&(np.abs(Y-146)<8),'#0e121c'); paint(i,(D<2.6)&(np.abs(Y-146)<6),'#4a86e8'); paint(i,(D<1.2)&(np.abs(Y-147)<4),'#e0ecf8')
    L.wall(i,f(0)&~bars); L.floor('#2c3646','#06080e','#4a86e8',.4,3); L.veil('#526175',.3)
def hellgate():   # lava falls and a black eclipse, between ribs of obsidian
    L=Level('hellgate',['#080304','#14080a','#241012','#381a1c','#52282a','#744040','#2c0806','#560e08','#8c1c0c','#c83410','#f06a1c','#ffb040','#ffe89a','#a07868','#d8c0a0'])
    def sun(i):
        d=np.hypot(X-MX,Y-MY); t=np.arctan2(Y-MY,X-MX); paint(i,d<30+5*np.sin(t*9)*np.sin(t*4+1),'#f06a1c'); paint(i,d<27,'#ffb040'); paint(i,d<25,'#ffe89a'); paint(i,d<22.5,'#14080a')
    L.sky('#2c0806','#c83410','#e05818',185,extra=sun); L.clouds('#560e08',1.,9,84,150,11)
    m=peaks([(30,56,1.5,174),(74,40,1.2,174),(130,62,1.6,174),(185,38,1.3,174),(300,42,1.3,174),(345,60,1.5,174),(400,44,1.2,174),(455,52,1.4,174)]); i=new('#8c1c0c')
    for x in(130,345,30): f=(np.abs(wrap(x)+1.5*np.sin(Y/5))<1.5+(Y-120)*.03)&(Y>122); paint(i,f,'#ffb040')
    L.save('far',i,m)
    m=Y>180+2*wave(3); i=new('#560e08')
    for k in range(13): x=k*W/13+(k*11%13); h=20+k*17%26; m|=(np.abs(wrap(x)+(184-Y)*.12*(1 if k%2 else -1))<(Y-(184-h))*.16)&(Y>184-h)
    lk=(Y>181+2*wave(3)); paint(i,lk,'#f06a1c'); paint(i,lk&(np.sin(X/5+Y)>.3),'#ffb040'); L.save('mid',i,m)
    m=Y>188+wave(5); i=new('#14080a')
    for k in range(15): x=k*32+(k*7%11); h=16+k*13%18; m|=(np.abs(wrap(x))<(Y-(190-h))*.24)&(Y>190-h)
    for k in(1,4,7,9,13): x=k*32+16; m|=(np.abs(wrap(x))<1.1)&(Y>164); m|=(np.abs(wrap(x))<5)&(np.abs(Y-168)<1); s=(np.hypot(wrap(x),Y-162)<3.4); m|=s; paint(i,s,'#744040'); paint(i,(np.hypot(np.abs(wrap(x))-1.4,Y-162)<.9),'#ffb040')
    L.save('near',i,m); L.mist('#c83410',184,.45)
    # pointed gateway whose edge is all fangs
    w=arch(48,96,76,1.15); th=np.arctan2(Y-110,q0); hole=w(-1)&~(w(-1)&~w(-9)&(np.abs(((Y+200)%16)-8)<(A-(38))*.8)&(Y<170)&(Y>60))
    cr=noise(np.floor((X+6*np.sin(Y/11))/12)%40,np.floor((Y+5*np.sin(X/480*2*np.pi*6))/14),4); i=hexc('#381a1c')*(.65+.6*cr[...,None]); e=((X+6*np.sin(Y/11))%12<1)|((Y+5*np.sin(X/480*2*np.pi*6))%14<1); paint(i,e,'#080304'); hot=e&(noise(np.floor(X/12)%40,np.floor(Y/14),8)>.72); paint(i,hot,'#c83410')
    paint(i,w(9),'#080304'); paint(i,w(7),'#52282a'); paint(i,w(7)&~w(5.6),'#744040'); paint(i,w(1),'#f06a1c'); paint(i,w(-1)&~hole,'#241012')
    paint(i,(Y>=180)&(Y<186),'#52282a'); paint(i,(Y>=180)&(Y<181),'#ffb040'); paint(i,(Y>=186)&(Y<FL),'#241012')
    pillar(i,'#52282a','#a07868',8,92); lamp(i,'#c83410',0,140,r=36)
    sk=(np.hypot(dp,(Y-126)*.95)<9)|((D<5.5)&(Y>130)&(Y<141)); paint(i,sk,'#a07868'); paint(i,sk&(dp<-3),'#d8c0a0'); paint(i,(np.hypot(D-3.6,Y-127)<2.5)|((D<1)&(Y>131)&(Y<134))|((D%2.6<1)&(Y>136)&(Y<141)&(D<5)),'#080304'); paint(i,np.hypot(D-3.6,Y-127)<1.3,'#ffb040')
    hn=(np.hypot(D-13,Y-114)<9)&(np.hypot(D-15.5,Y-110)>8.2); paint(i,hn,'#a07868')
    L.wall(i,hole); L.floor('#34181a','#080304','#c83410',.4,3,'#c83410'); L.veil('#8c1c0c',.35)
globals()[sys.argv[1]]()
