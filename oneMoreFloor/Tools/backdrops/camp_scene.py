# The hero camp (character select): a clearing in the pines at the foot of the
# title screen's mountains.
#
# Everything far away (sky, peaks, towers) is the title screen's own finished art,
# so the camp is plainly the same world on the same night. Run title_scene.py first.
# Everything near is painted here: the treeline, tents, ground and camp clutter.
#
# The fire always sits at (FX, FY). Heroes stand at fixed spots around it, which lets
# us paint each one's long shadow into the ground. HEROES must match CampLayout.spots
# in HeroCampScene.swift, or the shadows come loose from their heroes.
import glob, os
os.environ['AW'], os.environ['AH'] = '800', '720'
from kit import *
OUT = 'layers/camp'; os.makedirs(OUT, exist_ok=True)
FX, FY, HZ = 400, 400, 262              # the fire, and where the ground meets the trees

# Where each hero's feet are, measured from the fire.
HEROES = dict(lancer=(-84,-62), wizard=(-30,-84), priest=(30,-84), archer=(84,-60),
              knightTemplar=(-104,14), swordsman=(104,14), knight=(-66,84), soldier=(66,84))

def vn(x, y, s, seed):                  # soft 2-D noise, one bump every s pixels
    u, v = x/s, y/s; i, j = np.floor(u), np.floor(v); u, v = u-i, v-j
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    n = lambda a, b: noise(i+a, j+b, seed)
    return (n(0,0)*(1-u)+n(1,0)*u)*(1-v)+(n(0,1)*(1-u)+n(1,1)*u)*v

def ramp(t, cols, _=0):                 # 0..1 -> a smooth blend through the colours, like the title's
    c = np.array([hexc(q) for q in cols]); t = np.clip(np.asarray(t, float), 0, 1)*(len(c)-1)
    k = np.minimum(t.astype(int), len(c)-2); f = (t-k)[..., None]; return c[k]*(1-f)+c[k+1]*f

def inside(pts):                        # mask of a convex-or-not polygon (even-odd rule)
    m = np.zeros((H, W), bool); px, py = X+.5, Y+.5
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]+pts[:1]):
        if y1 == y2: continue
        m ^= ((y1 > py) != (y2 > py)) & (px < (x2-x1)*(py-y1)/(y2-y1)+x1)
    return m

def edge(m):                            # the one-pixel ring just outside a mask
    o = np.zeros_like(m); o[1:] |= m[:-1]; o[:-1] |= m[1:]; o[:,1:] |= m[:,:-1]; o[:,:-1] |= m[:,1:]
    return o & ~m

def line(x1, y1, x2, y2, w=1.):         # mask of a straight stroke
    dx, dy = x2-x1, y2-y1; L = dx*dx+dy*dy
    t = np.clip(((X-x1)*dx+(Y-y1)*dy)/L, 0, 1)
    return np.hypot(X-x1-t*dx, Y-y1-t*dy) < w

# ---------------------------------------------------------------- far away
def distance():
    img = np.zeros((H, W, 3)); TOP = 26             # title art row 0 lands on this row
    img[:] = hexc('#050a26')
    def layer(name, shift=0, dy=0, k=1.):
        a = np.array(Image.open(glob.glob(f'layers/title/[0-9][0-9]_{name}.png')[0]).convert('RGBA')).astype(float)
        a = np.roll(a, shift, 1); a = np.concatenate([a, a], 1)[:, :W]
        y0 = TOP+dy; rows = min(360, H-y0); dst = img[y0:y0+rows]
        k = a[:rows, :, 3:]/255*k; dst[:] = dst*(1-k)+a[:rows, :, :3]*k
    layer('sky'); layer('stars', 40)
    # A smaller moon than the title's, off to the right, clear of the heading.
    dx, dy = X-494, Y-172; d = np.hypot(dx, dy); ball = np.clip(22.5-d, 0, 1)
    lit = np.clip(.62*np.sqrt(np.clip(1-(d/22)**2, 0, 1))+.38-(dx*.35+dy*.45)/22*.45, 0, 1)
    moon = ramp(lit, ['#c87a68','#eaa67c','#ffd29a','#ffecc4','#fffaf0'])
    for cx, cy, q in ((-9,-8,5), (9,7,6), (3,-15,3), (-12,10,4)): paint(moon, np.clip(1.1-np.hypot(dx-cx, dy-cy)/q, 0, 1), '#d89c80', .8)
    paint(img, np.clip(1-(d-20)/70, 0, 1)**2.4*.6, '#f884a0'); img[:] = img*(1-ball[..., None])+moon*ball[..., None]
    for b in range(4, 12): layer('band%02d' % b, 90+b*37, 0, .75)
    layer('far_peaks', 60, 8); layer('peaks', 222, 8); layer('towers', 118, -4)
    # Night has come further on than in the title: cool it all so the fire is the brightest thing.
    img[:] = img*np.array([.66, .66, .84])
    return img

# ---------------------------------------------------------------- trees
def pines(img, r, xs, base, hmin, hmax, cols, rim, warm=0.):
    # layered branches, shaded from one side. The lit side faces the fire.
    tx = vn(X, Y, 2.6, 21)
    for x in xs:
        hh = hmin+(hmax-hmin)*r.random(); gy = base(x)+r.random()*4
        # work on just the tree's own patch of canvas, which is far quicker than all of it
        x0, x1 = max(0, int(x-hh*.3-3)), min(W, int(x+hh*.3+4)); y0, y1 = max(0, int(gy-hh-1)), min(H, int(gy+2))
        if x0 >= x1: continue
        box = (slice(y0, y1), slice(x0, x1)); part = img[box]; dx = X[box]-x; dy = Y[box]-(gy-hh)
        u = (dy % (hh/7))/(hh/7); w = np.maximum(.01, dy*.27*(.5+.5*u)+.7); t = (dy > 0) & (dy < hh) & (np.abs(dx) < w)
        side = 1 if x < FX else -1; q = dx*side/w
        c = ramp(.42+.36*q-.30*u+.30*(tx[box]-.5)+.12*(1-dy/hh), cols)
        paint(c, np.clip(q*2.6-1.5, 0, 1)*(u > .3)*(.25+.75*np.clip(dy/hh, 0, 1)), rim, .35+warm)
        paint(c, np.clip(dy/hh*4-3, 0, 1), GROUND[0], .9)      # the foot sinks into the dark
        part[t] = c[t]

# ---------------------------------------------------------------- firelight
def light(L):
    # 1 at the flames, 0 in the dark. The ring is seen at an angle, so it is wider than tall.
    d = np.hypot((X-FX)/1.12, (Y-FY-4)*1.05)
    return np.clip(1.06-d/(178*L), 0, 1)**1.15

GROUND = ['#070a1e','#0e1430','#1a1c42','#30244e','#532e54','#824654','#b4664a','#e2944c','#ffc878']
def ground(img, L):
    lip = HZ+5*vn(X, X*0, 38, 5)+2*vn(X, X*0, 9, 6); m = Y > lip
    v = light(L)
    n = vn(X, Y*2.1, 26, 1)*.6+vn(X, Y*2.2, 9, 2)*.4            # patches of worn and grassy ground
    worn = np.clip(1.5-np.hypot((X-FX)/1.2, Y-FY)/92+(n-.5)*.9, 0, 1)
    t = v*.86+(n-.5)*.10*(.4+v)+.05
    # long shadows, thrown straight away from the fire
    for hx, hy in HEROES.values():
        L2 = np.hypot(hx, hy); ux, uy = hx/L2, hy/L2; dx, dy = X-FX-hx, Y-FY-hy+1
        a = dx*ux+dy*uy; b = -dx*uy+dy*ux; w = 8+np.clip(a, 0, 90)*.10
        s = np.clip((w-np.abs(b))/3, 0, 1)*np.clip((a+5)/4, 0, 1)*np.clip((78-a)/60, 0, 1); t = t*(1-.60*s)
        t = t*(1-.6*np.clip((1.15-np.hypot(dx/14, dy/5))*3, 0, 1))
    g = ramp(np.clip(t, 0, 1), GROUND, .8)
    # grass is greener than bare earth, and only shows where the light reaches
    grass = np.clip((.62-worn)*4, 0, 1)[..., None]; g = g*(1-grass)+g*np.array([.72, 1.06, .92])*grass
    g = g*(1+(vn(X, Y*1.8, 2.6, 17)-.5)[..., None]*.22)        # fine grain
    img[m] = g[m]
    # tufts: three-pixel blades, brighter near the fire
    r = np.random.default_rng(4)
    for i in range(1500):
        x, y = r.integers(3, W-4), int(HZ+8+(H-HZ-10)*r.random())
        if worn[y, x] > .45: continue
        k = float(np.clip(v[y, x]+.12, 0, 1)); c = hexc(GROUND[min(8, int(k*7)+1)])*np.array([.82, 1., .85])
        img[y-2:y+1, x] = c; img[y-1:y+1, x+1] = c*.8; img[y-1, x-1] = c
    # pebbles with a lit side
    for i in range(170):
        x, y = r.integers(3, W-4), int(HZ+20+(H-HZ-24)*r.random()); k = v[y, x]
        img[y, x:x+3] = hexc(GROUND[min(8, int(k*7)+2)]); img[y+1, x:x+3] = hexc(GROUND[max(0, int(k*7)-1)])

# ---------------------------------------------------------------- tents
def tent(img, cx, by, w, h, side, cloth, stripe, L, flag):
    """A ridge tent. `side` is which way its long wall runs: -1 left, 1 right, 0 none in view."""
    k = float(np.clip(1.25-np.hypot((cx-FX)/1.1, (by-FY))/210, .35, 1))*(.9+.1*L)
    A = (cx, by-h); BL = (cx-w/2, by); BR = (cx+w/2, by); dep = w*.62
    old = np.zeros((H, W), bool)
    if side:
        E = BL if side < 0 else BR
        wall = inside([A, (cx+side*dep, by-h-5), (E[0]+side*dep*.92, by-9), E]); old |= wall
        u = (X-cx)*side/dep; f = (Y-(by-h))/h                   # along the ridge, down the wall
        folds = .5+.5*np.sin(u*17+f*2.)
        t = np.clip((.40-.18*u+.10*folds-.10*f)*k, 0, 1)
        paint(img, wall, 0); img[wall] = ramp(t, cloth, .7)[wall]
        st = wall & (((u-f*.42) % .44) < .15); img[st] = ramp(np.clip(t+.03, 0, 1), stripe, .7)[st]
    front = inside([A, BL, BR]); old |= front
    q = (Y-(by-h))/h; s = (X-cx)/(w/2*np.clip(q, .02, 1))       # down the front, and across it
    t = np.clip((.60+.30*q-.12*np.abs(s)+.06*np.sin(s*7+q*3))*k, 0, 1)
    img[front] = ramp(t, cloth, .7)[front]
    band = front & (np.abs(s) > .80); img[band] = ramp(np.clip(t-.08, 0, 1), stripe, .7)[band]
    # the doorway: flaps tied back, a lantern's glow inside
    door = inside([(cx, by-h*.74), (cx-w*.19, by), (cx+w*.19, by)])
    gl = np.clip(1-np.hypot((X-cx)/(w*.2), (Y-by+h*.18)/(h*.42)), 0, 1)
    img[door] = ramp(gl*.8, ['#120a18','#2c1424','#5c2828','#a04c2c','#e08c3c'], .8)[door]
    paint(img, edge(door) & front, '#2a1420')
    for d in (-1, 1):                                           # the rolled edge of each flap
        fl = inside([(cx, by-h*.74), (cx+d*w*.19, by), (cx+d*w*.29, by), (cx+d*w*.17, by-h*.36)])
        img[fl] = ramp(np.clip(t+.14, 0, 1), cloth, .5)[fl]; paint(img, edge(fl) & front, '#2a1420', .8)
    for y in (by, by-1): old[int(y)] &= True
    # poles poke through the top, ropes run to pegs
    pole = line(cx, by-h-7, cx, by-h+2, 1.1); paint(img, pole, '#a87848'); old |= pole
    paint(img, edge(old), '#1a1018')
    paint(img, line(*A, *BL, .8) | line(*A, *BR, .8), cloth[-2] if k > .6 else cloth[-3])
    for d in (-1, 1):
        if d == side: continue
        paint(img, line(cx+d*2, by-h+3, cx+d*(w*.5+13), by+3, .55), '#8a6a58', .8)
        paint(img, line(cx+d*(w*.5+13), by+1, cx+d*(w*.5+14), by+5, 1.), '#c08c54')
    if flag:                                                    # a small pennant on the pole
        fp = inside([(cx+1, by-h-17), (cx+13, by-h-13), (cx+1, by-h-9)]); paint(img, line(cx, by-h-18, cx, by-h, .8), '#8a5c3c')
        paint(img, fp, flag); paint(img, edge(fp), '#1a1018', .9)

RED   = ['#1c0c1c','#3a1428','#641c30','#982c38','#cc4c40','#f08858','#ffc890']
BLUE  = ['#0e0e28','#18204a','#24386c','#345a90','#5488b0','#94b8c0','#f0dcb0']
CREAM = ['#1a1220','#3c2838','#6c4a50','#a07860','#cca47c','#ecd0a0','#fff0c8']
GOLD  = ['#1c1018','#44261c','#7c4820','#b87828','#e0a83c','#ffd468','#fff0b0']
GREEN = ['#0c1420','#142c30','#1e4a40','#347050','#64985c','#a8c478','#f0e8a0']

# ---------------------------------------------------------------- clutter
def log(img, x1, y1, x2, y2, w):        # a seat by the fire: a bark roll with a cut end
    m = line(x1, y1, x2, y2, w); paint(img, edge(m), '#1a1018')
    up = line(x1, y1-w*.45, x2, y2-w*.45, w*.5); paint(img, m, '#4a2830'); paint(img, m & up, '#8c5040')
    paint(img, m & (vn(X*1., Y*4, 6, 8) > .66), '#341c28'); paint(img, m & line(x1, y1-w*.7, x2, y2-w*.7, .8), '#d88c54')
    ex, ey = (x1, y1) if abs(x1-FX) < abs(x2-FX) else (x2, y2)
    e = np.hypot((X-ex)/(w*.62), (Y-ey)/w) < 1; paint(img, e, '#d8a068'); paint(img, e & (np.hypot((X-ex)/(w*.62), (Y-ey)/w) < .5), '#a86c44')

def stamp(img, x, y, rows, pal, s=2):   # hand-placed pixel art at the heroes' pixel size
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in pal: img[y+j*s:y+j*s+s, x+i*s:x+i*s+s] = hexc(pal[ch])
P = dict(k='#1a1018', a='#4a2830', b='#7c4438', c='#b06c44', d='#e0a060', g='#5c6878', G='#94a4b0', w='#dce8ec', y='#ffd468', Y='#fff4c0', r='#982c38', R='#d05044', o='#f08838')
BARREL = ['..kkkkk..','.kcdddck.','kbcdddcbk','kGGGGGGgk','kbbcdcbak','kabcdcbak','kGGGGGGgk','kabcdcbak','.kabcbak.','..kkkkk..']
CRATE  = ['kkkkkkkkkk','kddddddddk','kcbbbbbbck','kcabbbback','kcbabbabck','kcbbaabbck','kcbabbabck','kcccccccck','kaaaaaaaak','kkkkkkkkkk']
RACK   = ['..w....w...G.','..w....w..GGG','..w....w...b.','..w....w...b.','..w...www..b.','.yyy...b...b.','kbkkkkkbkkkbk','kcccccccccccb','kk.b...b...kk','ka.b...b...ak','kakkkkkkkkkak','kbccccccccccb','ka.........ak','kk.........kk']
LANTERN= ['.kkk.','.k.k.','kgGgk','kyYyk','kyYok','kyyok','kgGgk','.kkk.']
POT    = ['.k.......k.','.k.......k.','kkkkkkkkkkk','kgGGgggggk.','kgGgggggak.','.kgggggak..','..kkkkkk...']

def scene(L):
    img = FAR.copy(); r = np.random.default_rng(12)
    # two rows of woods, then the clearing in front of them
    pines(img, r, np.sort(r.random(150)*W), lambda x: HZ+2, 30, 62, ['#101a3c','#1a2c4c','#2c4c60','#5c6c78'], '#a86c80')
    # the trees part a little behind the camp so the mountains show through
    xs = [x for x in np.arange(-10, W+20, 9)+r.random(93)*8]
    pines(img, r, xs, lambda x: HZ+8, 30, 58, ['#0a1430','#10243e','#1c4450','#3c6460'], '#d08068', .2)
    big = [x for x in np.concatenate([np.arange(-20, 250, 17), np.arange(560, W+30, 17)])]
    pines(img, r, big, lambda x: HZ+14, 70, 128, ['#070e24','#0c1c34','#163a48','#2c5458'], '#a06468')
    ground(img, L)
    #   where        size    wall  cloth  stripes
    tent(img, 398, HZ+20,  54, 44, 0, GREEN, CREAM, L, None)
    tent(img, 322, HZ+36,  66, 58, -1, RED,  CREAM, L, '#e8b040')
    tent(img, 480, HZ+36,  66, 58,  1, BLUE, CREAM, L, '#d05044')
    tent(img, 232, HZ+96,  78, 66, -1, GOLD, CREAM, L, None)
    tent(img, 572, HZ+92,  78, 66,  1, RED,  GOLD, L, None)
    # clutter kept outside the ring of heroes, so nobody stands in a barrel
    stamp(img, 262, HZ+80, CRATE, P); stamp(img, 268, HZ+65, LANTERN, P)
    stamp(img, 520, HZ+66, BARREL, P); stamp(img, 534, HZ+74, BARREL, P)
    stamp(img, 268, FY+46, RACK, P)
    # log seats between the heroes
    log(img, FX-60, FY+34, FX-40, FY+50, 5); log(img, FX+60, FY+34, FX+40, FY+50, 5)
    # a ring of stones round the fire, near half drawn by the fire sheet's own logs
    for i in range(16):
        a = i/16*2*np.pi; x, y = FX+27*np.cos(a), FY+2+11*np.sin(a); m = np.hypot((X-x)/5.4, (Y-y)/4) < 1
        paint(img, edge(m), '#1a1018'); paint(img, m, '#6c5460'); paint(img, m & (np.hypot((X-x)/5.4, (Y-y)/4) < .95) & ((X-x)*np.cos(a)+(Y-y)*np.sin(a) < 0), '#f0a060')
    paint(img, np.hypot((X-FX)/22, (Y-FY-2)/8) < 1, '#3c1820'); paint(img, np.hypot((X-FX)/17, (Y-FY-2)/5.5) < 1, '#c84c28')
    # tall dark pines frame the near corners
    pines(img, r, [150, 176, 118, 90, 60, 30, 0, 652, 626, 684, 712, 742, 772, 800], lambda x: HZ+166+9*np.sin(x*1.7), 150, 210, ['#040818','#081226','#0e2432','#1c3c42'], '#7c4c54')
    return img

FAR = distance()
Image.fromarray(scene(.97).clip(0, 255).round().astype('uint8')).save(f'{OUT}/ground.png')

# A pool of warm light the game adds over the ground, brighter and dimmer at random.
# That's the flicker. The fire is at its middle.
gy, gx = np.mgrid[:280, :380]; d = np.hypot((gx-189.5)/1.2, gy-139.5)/139.5
glow_ = np.zeros((280, 380, 4), 'uint8'); glow_[..., :3] = hexc('#ff9444'); glow_[..., 3] = np.clip(1-d, 0, 1)**1.8*120
Image.fromarray(glow_).save(f'{OUT}/glow.png')

# Two markers for the chosen hero. The ring is white, and the game tints it in the
# hero's role color.
ring = np.zeros((11, 27, 4), 'uint8')
for y in range(11):
    for x in range(27):
        e = ((x-13)/13)**2+((y-5)/5)**2
        if e <= 1.05: ring[y, x] = [255, 255, 255, 255 if e > .66 else 72]
Image.fromarray(ring).save(f'{OUT}/ring.png')
ARROW = ['kkkkkkkkk','kwwwwwwwk','kyyyyyyyk','.kyyyyyk.','..kyyyk..','...kyk...','....k....']
arrow = np.zeros((7, 9, 4), 'uint8')
for y, row in enumerate(ARROW):
    for x, ch in enumerate(row):
        if ch != '.': arrow[y, x] = [*hexc(dict(k='#1a1018', w='#fff0b0', y='#ffcc47')[ch]), 255]
Image.fromarray(arrow).save(f'{OUT}/arrow.png')
