"""
New enemies for the six levels that aren't underwater.

  forest     Sporecap, Elder Treant (boss)
  graveyard  Grave Wisp, Gravedigger
  orc camp   Goblin Bomber
  black hole Riftling, Void Eye, Void Acolyte, Star Eater (boss)
  foundry    Clockwork Spider, Cog Drone, Furnace Golem (boss)
  lava       Imp, Magma Crawler, Cinder Hound, Pit Lord (boss)

Each creature is a stack of named parts, typed out one letter per pixel. A
"pose" nudges, swaps or hides parts, so an attack is a short list of poses.
Run: python3 levels.py
"""
import math
from kit import *

# ---------------------------------------------------------------- the poser
class Enemy:
    """parts: (name, grid, x, y) from back to front, for the resting pose.
    bob: the parts that lift during idle. eyes: the letters that shut when hurt.
    loose: parts that get dropped, not toppled, when it dies.
    skip: parts left out of the body on the ground. flip: dies on its back."""
    def __init__(s, name, pal, parts, bob, eyes='y', loose=(), skip=(), flip=False, bobs=BOB):
        s.name, s.pal, s.parts, s.bob, s.eyes, s.loose, s.skip, s.flip, s.bobs = name, dict(COMMON, **pal), parts, bob, eyes, loose, skip, flip, bobs
    def pose(s, bob=0, dx=0, dy=0, mv={}, sw={}, hide=(), shut=False, under=None, over=None, only=None):
        f = Frame(s.pal)
        if under: under(f)
        for n, g, x, y in s.parts:
            if n in hide or (only and n not in only): continue
            g = sw.get(n, g)
            if shut:
                for e in s.eyes: g = [r.replace(e, 'o') for r in g]
            mx, my = mv.get(n, (0, 0))
            f.part(g, x+dx+mx, y+dy+my+(bob if n in s.bob else 0))
        if over: over(f)
        return f.image()
    def sheets(s, attack, idle=None, death=None):
        save(s.name, 'Idle', idle or [s.pose(b) for b in s.bobs])
        save(s.name, 'Attack01', attack)
        save(s.name, 'Hurt', hurt(s.pose(shut=True)))
        save(s.name, 'Death', death or s.topple())
    def topple(s, drop=(62, 0)):
        """The pack's death: recoil, tip over backwards, lie still, weapon beside."""
        body = [n for n, *_ in s.parts if n not in s.loose and n not in s.skip]
        img = s.pose(shut=True, only=body); img = img.crop(img.getbbox()).transpose(Image.FLIP_TOP_BOTTOM if s.flip else Image.ROTATE_90)
        out = []
        for lift in (3, 0):
            im = Image.new('RGBA', (100, 100)); im.paste(img, (max(24, 52-img.width//2-4), FLOOR+1-img.height-lift))
            for n, g, x, y in s.parts:
                if n in s.loose:
                    w = turn(g); w = Frame(s.pal).part(w, drop[0]+(3 if not lift else 0), FLOOR+1-len(w)).image(); im.alpha_composite(w)
            out.append(im)
        return [s.pose(), s.pose(1, -2, mv={n: (3, -1) for n in s.loose}, shut=True)] + out

def disc(cx, cy, r, shade):
    """A filled circle as {pixel: letter}; shade(dx, dy) picks the letter."""
    r = int(r)+.5; R = int(r)+1
    rows = [''.join(shade(x, y) if math.hypot(x, y) <= r else '.' for x in range(-R, R+1)) for y in range(-R, R+1)]
    return rows, cx-R, cy-R

def puff(f, spots, letters):
    for x, y, r in spots:
        g, a, b = disc(x, y, r, lambda i, j: letters[0] if i+j < -r*.3 else letters[1] if i+j < r*.8 else letters[2])
        f.part(g, a, b)
def fx(g, x, y, outline=True): return lambda f: f.part(g, x, y, outline)
def cut(*a): return lambda f: f.swoosh(*a)

# ================================================================ FOREST
sporecap = Enemy('Sporecap', {'1':'8a7560','2':'b7a59b','3':'d5cac5','4':'f4edea','6':'5c1a1e','7':'8e2b2b','8':'b9463a','9':'e07a55','y':'f2cf5b','e':'5e8a3a','E':'a3be71'}, [
    ('feet', grid('''
22..22
11..11
'''), 48, 55),
    ('stem', grid('''
.344443.
344o44o3
34oo4oo3
344y44y2
.3oooo2.
.233322.
'''), 47, 49),
    ('cap', grid('''
.....9999.....
...999ww988...
..99w9ww98887.
.99888888ww887
988ww8888ww877
988ww888888776
67778877777766
.666666666666.
'''), 44, 41)], ('cap', 'stem'))
def make_sporecap():
    s = sporecap
    sq = {'cap': (0, 2), 'stem': (0, 1)}
    s.sheets([s.pose(), s.pose(dx=-2, mv=sq), s.pose(dx=-3, mv={'cap': (0, 3), 'stem': (0, 1)}),
        s.pose(dx=4, dy=-4, over=lambda f: puff(f, [(66, 44, 2.5), (69, 50, 2), (63, 50, 1.6)], 'EEe')),
        s.pose(dx=4, dy=-1, over=lambda f: puff(f, [(69, 42, 3), (74, 49, 2.6), (67, 51, 2)], 'EEe')),
        s.pose(dx=2, mv=sq, over=lambda f: puff(f, [(73, 40, 1.5), (77, 47, 1.5)], 'EEe'))])

BARK = {'1':'2e1d17','2':'4c3029','3':'6f4a38','4':'98704f','5':'c39a6c','6':'6b2f12','7':'a34f1c','8':'d5852f','9':'f2c057','y':'f2cf5b'}
LEAF = grid('''
...999..
.9.98898
99889887
98887876
.878767.
..7.6..6
''')
LEAF2 = grid('''
....999.9..
..99988998.
.9988.88887
99888788776
988778877.6
.87.7767.6.
..6..6.....
''')
treant = Enemy('Elder Treant', BARK, [
    ('back', grid('''
...3
..33
.33.
432.
33..
33..
232.
2.2.
'''), 40, 44),
    ('shade', grid('''
...7777777.....
.77788777777...
7788777777777..
777777777777777
777767777776777
.77677767767776
..7667766.7766.
...66..66..66..
'''), 42, 35),
    ('trunk', grid('''
4.......3...3
44.....44..33
.44.4..43.33.
..44443333.3.
...4443333...
...4443332...
'''), 43, 40),
    ('body', grid('''
..4444333322..
.445444333322.
.444ooo33ooo2.
.34oyyo3oyyo2.
.344ooo33ooo2.
..34443333322.
..3oooooooo32.
.33o5o5oo5o322
.3443oooo33222
34443333332222
344.333.222.22
33..33..22...2
'''), 43, 45),
    ('leaf1', LEAF, 37, 37), ('leaf2', LEAF[::1], 52, 36), ('leaf3', LEAF2, 43, 31),
    ('arm', grid('''
......5.5.
.....45.5.
....4444..
44444433..
33333.33..
.......3..
'''), 56, 44)], ('shade', 'leaf1', 'leaf2', 'leaf3', 'arm', 'back'), skip=('arm',))
def make_treant():
    s = treant; up = turn(s.parts[-1][1], 3)
    slam = grid('''
4433......
344433.5..
..34444455
...2333344
.....322..
.....2.2..
''')
    s.sheets([s.pose(), s.pose(-1, -2, mv={'arm': (-1, -6)}), s.pose(-1, -4, mv={'arm': (-3, -8)}, sw={'arm': up}),
        s.pose(dx=3, sw={'arm': slam}, mv={'arm': (1, 5)}, over=cut(56, 46, 23, 21, -90, 30, .42)),
        s.pose(dx=3, sw={'arm': slam}, mv={'arm': (1, 5)}, over=cut(56, 46, 23, 21, -10, 30, .3)),
        s.pose(dx=2, sw={'arm': slam}, mv={'arm': (0, 4)}), s.pose()])

# ================================================================ GRAVEYARD
WISP = {'1':'33565a','2':'5b8c84','3':'8fc0ab','4':'c8e6d2','5':'f4fbf0','y':'8ff0c0','z':'f2cf5b','Z':'fff0b0'}
G1 = grid('''
....55555...
..555544444.
.55554444444
.55oo4444oo4
55444oo4oo43
54444oy4yo43
544444444443
.44o4oo4o433
.444oooo3333
..4444333332
..3443333322
...33.333.22
...2...33..2
........2...
''')
G2 = G1[:11] + ['..333.33.22.', '..2..33..2..', '.....2......']
wisp = Enemy('Grave Wisp', WISP, [
    ('ghost', G1, 44, 39),
    ('lamp', grid('''
..H..
.HhH.
hzZzh
hZZzh
hzzzh
.HHH.
'''), 58, 47),
    ('hand', ['44', '33'], 57, 46)], ('ghost', 'lamp', 'hand'), loose=('lamp',))
def make_wisp():
    s = wisp; fl = [1, 0, -1, -2, -1, 0]
    flame = grid('''
...55555...
.5544444455
544443333345
.44333344455
...444455..
''')
    fade = grid('''
...4.44..3..
..444..433..
.4..oo44oo3.
..44oo.4oo..
.3..444433..
...3..33.2..
''')
    lamp = s.parts[1][1]
    s.sheets([s.pose(), s.pose(-1, -2), s.pose(-1, -4, mv={'lamp': (-1, -4), 'hand': (-1, -4)}),
        s.pose(1, 4, mv={'lamp': (2, -1), 'hand': (2, -1)}, over=fx(flame, 70, 45)),
        s.pose(1, 4, mv={'lamp': (2, -1), 'hand': (2, -1)}, over=fx(mirror(flame), 74, 46)), s.pose(0, 1)],
        idle=[s.pose(b, sw={'ghost': G2 if i % 2 else G1}) for i, b in enumerate(fl)],
        death=[s.pose(), s.pose(-1, -2, shut=True, mv={'lamp': (2, 3)}),
               Frame(s.pal).part(fade, 44, 40).part(lamp, 60, 51).image(), Frame(s.pal).part(turn(lamp), 59, 52).image()])

SHOVEL = grid('''
.SSs.
SSSss
DSSss
DSSSs
DdSSs
.DdS.
''') + ['..h..', '..H..']*5
digger = Enemy('Gravedigger', {'1':'3b4a35','2':'5c6f4e','3':'8ba06e','4':'b9c994','6':'312927','7':'553a34','8':'805a48','9':'a87c60','y':'e23b2e'}, [
    ('body', grid('''
.887776.
38877o62
28777o63
.867y766
.66..66.
.22..22.
'''), 47, 51),
    ('head', grid('''
....99887....
...9988777...
...9888777...
.998888877766.
...4oo44oo3..
...4oy44oy3..
...34443332..
...2oowowo2..
....222222...
'''), 44, 42),
    ('shovel', SHOVEL, 58, 40),
    ('hand', ['3', '2'], 58, 53)], ('head', 'shovel', 'hand'), loose=('shovel',), skip=('hand',))
def make_digger():
    s = digger; flat, back = turn(SHOVEL), turn(SHOVEL, 3)
    s.sheets([s.pose(), s.pose(-1, -1, mv={'shovel': (-1, -5), 'hand': (0, -5)}),
        s.pose(-1, -3, sw={'shovel': back}, mv={'shovel': (-13, -4)}, hide=('hand',), under=lambda f: f.arm((54, 50), (56, 38), '87')),
        s.pose(dx=2, sw={'shovel': flat}, mv={'shovel': (0, 11)}, over=cut(57, 49, 20, 19, -95, 20, .4)),
        s.pose(dx=2, sw={'shovel': flat}, mv={'shovel': (0, 11)}, over=cut(57, 49, 20, 19, -20, 20, .28)),
        s.pose(dx=1, sw={'shovel': flat}, mv={'shovel': (-2, 11)})])

# ================================================================ ORC CAMP
FIRE = {'O':'d9562a','Y':'f29b3c','Z':'ffe08a'}
BOMB = grid('''
.....Z
....Y.
...h..
.888..
89d887
888877
887776
.7766.
''')
bomber = Enemy('Goblin Bomber', dict(FIRE, **{'1':'243305','2':'425916','3':'5d772d','4':'7d984b','5':'a3be71','8':'56606e','7':'39404c','6':'262b34','r':'e23b2e'}), [
    ('body', grid('''
.3hhhh3.
33HyHH43
22HhhH.3
.23..32.
.33..33.
'''), 47, 52),
    ('head', grid('''
....hhhhh....
...h98hhhH...
4..hoooooo..4
54.osrosro.54
.54oooooo544.
..344444443..
...3owowo3...
....33332....
'''), 44, 43),
    ('bomb', BOMB, 58, 46),
    ('hand', ['44', '33'], 57, 53)], ('head', 'bomb', 'hand'), eyes='r', loose=('bomb',), skip=('hand',))
bomber.pal.update({'9':'b38575', 'y':'d9a441'})   # goggle rim and belt buckle
def make_bomber():
    s = bomber
    boom = lambda r: (lambda f: (puff(f, [(72, 50, r), (68, 54, r*.6), (77, 54, r*.6), (75, 45, r*.5)], 'ZYO')))
    toss = {'bomb': (-6, -13), 'hand': (-2, -10)}
    s.sheets([s.pose(), s.pose(-1, -2, mv={'bomb': (-2, -8), 'hand': (-1, -6)}), s.pose(-1, -3, mv=toss),
        s.pose(dx=2, mv={'bomb': (7, -6), 'hand': (2, -3)}), s.pose(dx=1, hide=('bomb',), mv={'hand': (1, -1)}, over=boom(4.5)),
        s.pose(hide=('bomb',), over=boom(6)), s.pose(hide=('bomb',), over=lambda f: puff(f, [(70, 47, 2), (77, 44, 1.6), (74, 52, 1.2)], 'BBF'))])

# ================================================================ BLACK HOLE
RIFT = {'1':'14383f','2':'23696e','3':'3aa39c','4':'82dfca','5':'e2fff4','y':'f2cf5b'}
RL = [grid('''
.22.22...22.22
.3...3...3...3
.4...4...4...4
'''), grid('''
.22.22...22.22
..3.3.....3.3.
..4.4.....4.4.
''')]
riftling = Enemy('Riftling', RIFT, [
    ('legs', RL[0], 42, 54),
    ('body', grid('''
....5...5.......
.5..54..54..5...
.54.543.543.54..
.543443344334433
..33443333333333
.233333333333332
2222233332222222
.1122222222111..
'''), 41, 46),
    ('head', grid('''
.4433...
443333..
4oyo3oy4
33oo33oo
23333333
.2owowow
..222222
'''), 54, 47)], ('body', 'head'), flip=True)
def make_riftling():
    s = riftling
    s.sheets([s.pose(), s.pose(1, -3, sw={'legs': RL[1]}), s.pose(1, -5, sw={'legs': RL[1]}),
        s.pose(dx=6, dy=-6, sw={'legs': RL[1]}, over=cut(66, 44, 12, 12, -70, 50, .5)),
        s.pose(dx=9, over=cut(66, 46, 14, 12, -5, 60, .35)), s.pose(dx=5, sw={'legs': RL[1]}), s.pose(dx=2)],
        idle=[s.pose(b, sw={'legs': RL[1 if b else 0]}) for b in BOB])

EYE_ = {'1':'1a2a4a','2':'2f4f85','3':'5287b8','4':'9cc9de','t':'f2c057','T':'d5852f','y':'f2c057'}
def tendrils(t):
    # Three strands swaying together, with clear gaps, like the jellyfish.
    rows = [[' ']*14 for _ in range(7)]
    for x in (2, 6, 10):
        for j in range(7 if x == 6 else 5):
            k = x + round(math.sin(t*math.pi/3 - j*.7))
            for u in range(2 if j < 2 else 1): rows[j][k+u] = '4' if j < 2 else '3' if j < 5 else '2'
    return [''.join(r) for r in rows]
EYEBALL = grid('''
....44443....
..444333333..
.443wwwww332.
.43wwwwwww32.
43wwwwtTTww22
43wwwtoooTw22
33wwwtowoTw22
33bwwtoooTb21
.3bbwwTTTb21.
.22bbbbbb221.
..222222111..
....21111....
''')
LID = [''.join('3' if c in 'wbtTo' else c for c in r) for r in EYEBALL]
LID[7] = '3ooooooooooo2'
voideye = Enemy('Void Eye', EYE_, [('tail', tendrils(0), 44, 49), ('ball', EYEBALL, 44, 38)], ('tail', 'ball'))
def make_voideye():
    s = voideye; fl = [0, -1, -2, -2, -1, 0]; T = lambda i, **k: {'tail': tendrils(i), **k}
    beam = lambda n: (lambda f: f.part(['.'+'t'*n, 'w'*(n+1), '.'+'T'*n], 58, 43))
    dead = lambda sh: s.pose(shut=False, sw={'ball': LID, 'tail': tendrils(sh)})
    half = grid('''
...443333....
.44333333332.
4333333333322
43oooooooo322
3322222222221
.33.22.21.12.
''')
    s.sheets([s.pose(), s.pose(0, -1, sw=T(1, ball=LID)), s.pose(0, -3, sw=T(2, ball=LID)), s.pose(0, -1, sw=T(3), over=beam(9)),
        s.pose(0, -1, sw=T(4), over=beam(20)), s.pose(0, 0, sw=T(5), over=lambda f: f.part(['tt.t..t.t'], 62, 44, False))],
        idle=[s.pose(b, sw=T(i)) for i, b in enumerate(fl)],
        death=[s.pose(), s.pose(2, -1, sw=T(1, ball=LID)), s.pose(7, 0, hide=('tail',), sw={'ball': LID}), Frame(s.pal).part(half, 44, 51).image()])
    save(s.name, 'Hurt', hurt(dead(0)))

STAFF = grid('''
t...t
tc.ct
tcCct
.tct.
''') + ['..h..', '..H..']*6
acolyte = Enemy('Void Acolyte', {'1':'54466a','2':'83739a','3':'b9abc9','4':'e6def0','t':'f2c057','T':'d5852f','c':'3aa39c','C':'d9fff4','y':'82dfca'}, [
    ('robe', grid('''
..433332..
.43tttt32.
443t33t322
433333T322
4333332222
.33333222.
'''), 46, 51),
    ('hood', grid('''
.....444...
...4443333.
..444333333
.4443tttttt
.443tooooot
4433toyooyt
4333toyooyt
.332tooooot
..332ttttt.
'''), 45, 42),
    ('staff', STAFF, 58, 40),
    ('hand', ['4', '3'], 57, 52)], ('hood', 'staff', 'hand'), loose=('staff',), skip=('hand',))
def make_acolyte():
    s = acolyte
    orb = lambda x, r: (lambda f: puff(f, [(x, 44, r)], 'Ccc'))
    up = lambda n: {'staff': (0, n), 'hand': (0, n)}
    s.sheets([s.pose(), s.pose(-1, -1, mv=up(-3)), s.pose(-1, -2, mv=up(-5), over=orb(59, 3.4)),
        s.pose(dx=2, mv={'staff': (2, 1), 'hand': (2, 0)}, over=orb(71, 3.4)), s.pose(dx=2, mv={'staff': (2, 1), 'hand': (2, 0)}, over=orb(80, 2.6)),
        s.pose(dx=1)])

STAR = {'1':'15122b','2':'2a2450','3':'4a4284','4':'8f86d0','t':'f2c057','T':'d5852f','k':'fff0b0','r':'8e2b5a','p':'c94f8a','y':'82dfca','c':'82dfca'}
def star_body():
    def sh(x, y):
        k = (x+y)/1.414
        return '4' if k < -7.6 else '3' if k < -5.2 else '2' if k < 1 else '1'
    g, _, _ = disc(0, 0, 9.4, sh); return g
def ring(front):
    """The accretion ring: a flat ellipse, drawn as a back half and a front half."""
    rows = []
    for y in range(-4, 5):
        r = ''
        for x in range(-16, 17):
            e = math.hypot(x/16, y/4.2)
            r += ('k' if x+y < -8 else 't' if e > .88 else 'T') if .72 < e <= 1.02 and (y >= 0) == front else '.'
        rows.append(r)
    return rows
FACE = grid('''
..yy.....yy...
.oyyo.y.oyyo..
..oo..o..oo...
..............
wowowowowowow.
oorrrrrrrrroo.
.oppppppppo...
.wowowowowow..
''')
SHUTJAW = FACE[:4] + ['ooooooooooooo.', 'wowowowowowow.', '.owowowowowo..', '..ooooooooo...']
CLAWH = grid('''
.43.3.
433332
433222
.3322.
w.w.w.
''')
star = Enemy('Star Eater', STAR, [
    ('ringb', ring(False), 35, 38), ('ball', star_body(), 41, 32), ('face', SHUTJAW, 45, 36),
    ('ringf', ring(True), 35, 42), ('hand1', CLAWH, 34, 49), ('hand2', CLAWH, 59, 49)], ('ringb', 'ball', 'face', 'ringf'))
def make_star():
    s = star; fl = [0, 0, -1, -2, -2, -1]; o = {'face': FACE}
    hs = lambda a, b: {'hand1': a, 'hand2': b}
    suck = lambda k: (lambda f: f.part([['f..ff...F', '.ff..F...', 'ff.f..F..', '..ff.F..F', 'f..ff..F.'][(j+k) % 5] for j in range(5)], 66, 40, False))
    heap = grid('''
.....4443.3.....
..t44333332.tt..
ttT3322oo2221Ttt
.TT322ooo22211T.
''')
    s.sheets([s.pose(), s.pose(-1, -3, mv=hs((-2, -5), (-1, -6))), s.pose(-2, -4, sw=o, mv=hs((-2, -9), (-1, -10)), over=suck(0)),
        s.pose(-2, -3, sw=o, mv=hs((-2, -9), (-1, -10)), over=suck(2)),
        s.pose(1, 6, sw=o, mv=hs((0, 0), (5, 1)), over=cut(62, 45, 20, 17, -80, 40, .45)), s.pose(1, 7, mv=hs((0, 0), (5, 1)), over=cut(62, 45, 20, 17, 0, 40, .3)),
        s.pose(0, 3)], idle=[s.pose(b, mv=hs((0, -b//2), (0, b//2))) for b in fl],
        death=[s.pose(), s.pose(1, -2, sw=o, shut=True, mv=hs((-3, -4), (3, -4))),
               s.pose(dy=5, shut=True, hide=('ringb', 'ringf', 'hand1', 'hand2')), Frame(s.pal).part(heap, 42, 53).image()])

# ================================================================ FOUNDRY
BRASS = {'1':'4a2418','2':'7d4522','3':'b57a35','4':'dfb15f','5':'f8e2a4','6':'8f2a12','7':'d9562a','8':'f29b3c','9':'ffe08a','c':'6fd0e8','C':'e2fbff','y':'6fd0e8'}
def gear(t):
    """The drone's rim: six teeth that turn a sixth of a step per frame."""
    rows = []
    for y in range(-7, 8):
        r = ''
        for x in range(-7, 8):
            d, a = math.hypot(x, y), math.atan2(y, x)
            on = d <= 5.4 or (d <= 7.1 and math.cos(6*a + t) > .25)
            r += ('5' if x+y < -6 else '4' if x+y < -1 else '3' if x+y < 5 else '2') if on else '.'
        rows.append(r)
    return rows
LENS = grid('''
.ooooo.
oDcccDo
occCCco
occCCco
ocyccDo
oDccDDo
.ooooo.
''')
PROP = [grid('''
sSSsd.dSSss
.....d.....
.....D.....
'''), grid('''
...sSdSs...
.....d.....
.....D.....
''')]
drone = Enemy('Cog Drone', BRASS, [('prop', PROP[0], 45, 36), ('gear', gear(0), 43, 38), ('lens', LENS, 47, 42)], ('prop', 'gear', 'lens'))
def make_drone():
    s = drone; fl = [0, -1, -2, -2, -1, 0]; W = lambda i: {'prop': PROP[i % 2], 'gear': gear(i*math.pi/3)}
    ray = lambda a: (lambda f: f.part(['c'*a, 'C'*a, 'c'*a], 55, 44))
    off = {'lens': [r.replace('c', 'D').replace('C', 'd').replace('y', 'D') for r in LENS]}
    s.sheets([s.pose(), s.pose(-1, -2, sw=W(1)), s.pose(-1, -3, sw=W(3), over=lambda f: f.part(grid('''
.C.
CCC
.C.
'''), 52, 43, False)), s.pose(0, 1, sw=W(1), over=ray(12)), s.pose(0, 1, sw=W(2), over=ray(24)), s.pose(0, 0, sw=W(3))],
        idle=[s.pose(b, sw=W(i)) for i, b in enumerate(fl)],
        death=[s.pose(), s.pose(2, -1, sw=off, hide=('prop',)), s.pose(dy=5, sw={**off, **W(1)}, hide=('prop',), over=fx(PROP[0][:1], 56, 47)),
               s.pose(dy=5, sw={**off, **W(1)}, hide=('prop',), over=fx(PROP[0][:1], 60, 56))])

SPL = [grid('''
..SS.........SS..
.Sd.S.......S.dS.
S.d..S.....S..d.S
d.D..d.....d..D.d
D.D..D.....D..D.D
'''), grid('''
..SS.........SS..
.S.dS.......Sd.S.
.S.d.S.....S.d.S.
.d.D.d.....d.D.d.
.D.D..D...D..D.D.
''')]
DRILL = grid('''
S......
dSS....
DdsSS..
dDdSsSs
DddSS..
dDS....
D......
''')
spider = Enemy('Clockwork Spider', BRASS, [
    ('legs', SPL[0], 41, 52),
    ('body', grid('''
...445443...
..45544433..
.4554444333.
445544444332
34ooooooo332
34orororo322
233333333221
.2222222211.
'''), 43, 45),
    ('drill', DRILL, 55, 47)], ('body', 'drill'), eyes='r')
spider.pal['r'] = 'e23b2e'
def make_spider():
    s = spider; d2 = [r.replace('d', 'q').replace('S', 'd').replace('q', 'S') for r in DRILL]
    spark = grid('''
9....8.
..8.9..
.9.....
...8..9
''')
    s.sheets([s.pose(), s.pose(1, -3, mv={'drill': (-2, 0)}, sw={'legs': SPL[1]}), s.pose(1, -4, mv={'drill': (-3, 0)}, sw={'drill': d2}),
        s.pose(0, 5, mv={'drill': (2, 0)}, over=fx(spark, 70, 48, False)), s.pose(0, 6, mv={'drill': (3, 0)}, sw={'drill': d2, 'legs': SPL[1]}, over=fx(spark[::-1], 72, 48, False)),
        s.pose(0, 6, mv={'drill': (3, 0)}, over=fx(spark, 72, 47, False)), s.pose(0, 2, sw={'legs': SPL[1]})],
        idle=[s.pose(b, sw={'legs': SPL[1 if b else 0], 'drill': d2 if i % 2 else DRILL}) for i, b in enumerate(BOB)],
        death=[s.pose(), s.pose(-2, -2, shut=True),
               Frame(s.pal).part(SPL[1][::-1], 41, 42).part([r.replace('r', 'o') for r in s.parts[1][1]][::-1], 43, 46).part(DRILL, 58, 47).image(),
               Frame(s.pal).part(SPL[0][::-1], 41, 45).part([r.replace('r', 'o') for r in s.parts[1][1]][::-1], 43, 49).part(DRILL, 61, 50).image()])

GOLEM = dict(BRASS, **{'2':'7a3b22','3':'a85a32','4':'d08c54','5':'f0c08c'})
GRILL = ['o8o98o89o8o', 'o7o89o98o7o', 'o6o78o87o6o']
FIST = grid('''
.4432.
.4432.
.dSSd.
453332
444332
444322
434322
.3o2o.
''')
golem = Enemy('Furnace Golem', GOLEM, [
    ('pipe', grid('''
dSSd
DdSD
.dd.
.Dd.
'''), 45, 34),
    ('fist1', FIST, 38, 45),
    ('legs', grid('''
.dSd...dSd.
.332...322.
4433..33222
'''), 45, 54),
    ('body', grid('''
...44444433...
.444555444333.
44455544443332
4455444444333 2
4oooooooooooo2
4'''+GRILL[0]+'''.2
4'''+GRILL[1]+'''.2
3'''+GRILL[2]+'''.2
3oooooooooooo2
.333333332222.
..dSSdSSdSSd..
'''.replace('333 2', '3332').replace('o.2', 'o32').replace('444333 2','4443332')), 44, 43),
    ('head', grid('''
.44443.
4555433
4ooooo3
4o9o9o3
3444332
'''), 49, 37),
    ('fist2', FIST, 58, 45)], ('pipe', 'fist1', 'body', 'head', 'fist2'), eyes='9')
def make_golem():
    s = golem
    cold = lambda g: [r.replace('9', '6').replace('8', '6').replace('7', 'o') for r in g]
    smoke = lambda i: (lambda f: puff(f, [[(47, 31, 1.6)], [(46, 29, 2)], [(45, 27, 2.2)], [(44, 25, 1.8)], [(43, 23, 1.2)], []][i], 'bBB'))
    shock = lambda n: (lambda f: (f.part(FLAMES[n], 66, 57-len(FLAMES[n]))))
    FLAMES = [grid('''
.9...9...
98..98..9
898.888.8
78888787 8
777777777
'''.replace('7 8', '78')), grid('''
...9.....9.
..98.9..98.
9.88.89.888
88788878787
''')]
    hi = {'fist2': (-2, -13), 'fist1': (0, -1)}; lo = {'fist2': (5, 4)}
    s.sheets([s.pose(), s.pose(-1, -1, mv={'fist2': (0, -7)}), s.pose(-1, -3, mv=hi, over=smoke(1)),
        s.pose(0, 3, mv=lo, over=cut(58, 45, 20, 20, -90, 35, .42)), s.pose(1, 3, mv=lo, over=shock(0)), s.pose(1, 3, mv=lo, over=shock(1)), s.pose(0, 1)],
        idle=[s.pose(b, over=smoke(i)) for i, b in enumerate(BOB)],
        death=[s.pose(), s.pose(1, -2, shut=True, mv={'fist1': (-2, 2), 'fist2': (2, 2)}, sw={'body': cold(s.parts[3][1])}),
               s.pose(dy=0, hide=('pipe', 'legs'), shut=True, mv={'body': (0, 3), 'head': (3, 0), 'fist1': (-3, 4), 'fist2': (5, 4)}, sw={'body': cold(s.parts[3][1])}),
               s.pose(dy=0, hide=('pipe', 'legs'), shut=True, mv={'body': (0, 3), 'head': (21, 15), 'fist1': (-3, 4), 'fist2': (4, 4)}, sw={'body': cold(s.parts[3][1])})])

# ================================================================ LAVA
IMP = dict(FIRE, **{'1':'5a1420','2':'9a2430','3':'d8433f','4':'f5806a','6':'2f2033','7':'55355a','8':'7d5580','y':'ffe08a'})
WING = [grid('''
7......
877....
7877...
77877..
677777.
.67.677
..6..6.
'''), grid('''
.......
......7
...7777
7788877
.777766
..67.6.
''')]
imp = Enemy('Imp', IMP, [
    ('wingl', WING[0], 38, 42), ('wingr', mirror(WING[0]), 55, 42),
    ('tail', grid('''
3....
33...
.3...
.33.3
..333
'''), 42, 50),
    ('body', grid('''
.4333.
433332
3.332.
.32.2.
.3..2.
.2..1.
'''), 47, 49),
    ('head', grid('''
w........w
wb......bB
.b444333B.
.44433333.
4.oo33oo.3
44yo33yo33
.433333332
.3owowoo2.
..222222..
'''), 45, 39)], ('wingl', 'wingr', 'tail', 'body', 'head'), skip=('wingr',))
def make_imp():
    s = imp; fl = [0, -1, -2, -2, -1, 0]; W = lambda i: {'wingl': WING[i], 'wingr': mirror(WING[i])}
    ball = lambda x, r: (lambda f: (f.part(['Y.OY', 'OYY.', '.O.Y'], int(x-r-4), 45, False) if x > 64 else None, puff(f, [(x, 46, r)], 'ZYO')))
    s.sheets([s.pose(), s.pose(-1, -2, sw=W(1), over=ball(58, 1.6)), s.pose(-2, -3, over=ball(58, 2.8)),
        s.pose(0, 2, sw=W(1), over=ball(68, 3)), s.pose(0, 2, over=ball(78, 3)), s.pose(0, 1, sw=W(1))],
        idle=[s.pose(b, sw=W([0, 0, 1, 1, 0, 0][i])) for i, b in enumerate(fl)])

MAG = dict(FIRE, **{'1':'2a2226','2':'41363c','3':'5f525a','4':'8a7c84','r':'8f2a12','y':'ffe08a'})
def shell(glow):
    g = grid('''
......44443.....
....4433YO332...
...443ZYO33222..
..4433Y33OY2222.
.4433YO333ZYO221
.433ZY3333OY2221
3333O33ZY33O2211
33YZO33YO332YO11
''')
    return [r.replace('Z', 'Y').replace('Y', 'O') for r in g] if not glow else g
crawler = Enemy('Magma Crawler', MAG, [
    ('foot', grid('''
.......................
OYYYYYYYYYYYYYYYYYYYO..
.rOOYYOOOYYOOOYYOOOOYO.
'''), 38, 54),
    ('neck', grid('''
.Y...Y.
.O...O.
.YYYYO.
YZoYZoO
YYoYYoO
OYYYYOO
OYoooOr
.OYYOOr
'''), 54, 47),
    ('shell', shell(True), 39, 47)], ('shell', 'neck'))
def make_crawler():
    s = crawler
    spit = lambda x, r: (lambda f: puff(f, [(x, 47, r)], 'ZYO'))
    pool = grid('''
.OY..YO......YO.OY...
OYYZYYYYOO.OOYYZYYYO.
.rOOYYOOOOOrOOOYYOOOr
''')
    s.sheets([s.pose(), s.pose(0, -1, mv={'neck': (-2, 1)}), s.pose(0, -2, mv={'neck': (-4, 1)}),
        s.pose(0, 2, mv={'neck': (1, -1)}, over=spit(68, 3)), s.pose(0, 2, mv={'neck': (1, 0)}, over=spit(77, 3)),
        s.pose(0, 1, over=fx(pool[1:], 66, 55))],
        idle=[s.pose(b, sw={'shell': shell(i in (1, 2, 3, 4))}) for i, b in enumerate(BOB)],
        death=[s.pose(), s.pose(1, -2, shut=True), s.pose(0, -1, hide=('neck',), sw={'shell': shell(False)}),
               Frame(s.pal).part(pool, 42, 54).part([r.replace('O', 'r').replace('Y', 'r').replace('Z', 'r') for r in shell(True)][:7], 39, 49).image()])

HOUND = dict(FIRE, **{'1':'2a2028','2':'43353f','3':'65525f','4':'93808b','y':'ffe08a'})
HIND = grid('''
433.
3332
.332
..32
.32.
.3..
.44.
''')
FORE = grid('''
332
332
.32
.32
.3.
.3.
.44
''')
def far(g): return [r.replace('2', '1').replace('3', '2').replace('4', '3') for r in g]
MANE = [grid('''
..Z...Z..Z...
.ZY.Z.YZ.YZ..
ZYO.YZOYZYOZ.
YOOYOYOOYOOYZ
.OO.OOO.OOOOY
'''), grid('''
Z...Z....Z.Z.
YZ.ZY.Z.ZY.Y.
OY.YO.YZYOZYZ
YOYOYYOYOOYOY
.OOOO.OOO.OOO
''')]
hound = Enemy('Cinder Hound', HOUND, [
    ('tail', grid('''
Z....
YZ...
OYZ..
.OY..
..33.
...33
'''), 34, 41),
    ('hind2', far(HIND), 43, 50), ('fore2', far(FORE), 53, 50),
    ('mane', MANE[0], 42, 40),
    ('body', grid('''
.443333333333333
4433333333333333
4333333333333332
3333333223333332
.33222..22333322
.........222222.
'''), 39, 45),
    ('hind', HIND, 39, 50), ('fore', FORE, 50, 50),
    ('head', grid('''
.4...4....
.43.43....
.433333...
433oy3344.
4333333344o
.33333333333
.223owowow.
..22ooo....
...22222...
'''), 54, 39)], ('tail', 'mane', 'body', 'head'), flip=True, skip=('mane',))
def make_hound():
    s = hound; M = lambda i: {'mane': MANE[i % 2]}
    breath = lambda n: (lambda f: puff(f, [(70+i*4, 46+(i % 2), 1.6+i*.55) for i in range(n)], 'ZYO'))
    s.sheets([s.pose(), s.pose(1, -3, sw=M(1), mv={'head': (-1, 1)}), s.pose(0, -4, sw=M(2), mv={'head': (-1, -3)}),
        s.pose(0, 1, sw=M(1), over=breath(2)), s.pose(0, 1, sw=M(2), over=breath(4)), s.pose(0, 1, sw=M(1), over=lambda f: puff(f, [(80, 46, 1.6), (75, 50, 1.2)], 'ZYO')), s.pose()],
        idle=[s.pose(b, sw={'mane': MANE[i % 2]}) for i, b in enumerate(BOB)])

LORD = dict(FIRE, **{'1':'4a1020','2':'7d1c2e','3':'b03038','4':'dd5a4c','6':'2a1c2e','7':'4b2e4a','8':'6f4a6c','g':'f2c057','G':'b57a35','y':'ffe08a'})
SWORD = [grid('''
..Z..
..ZY.
.YZO.
.ZZY.
OZZY.
.YZZO
.ZZZY
OYZZ.
.YZZY
.ZZZO
OYZY.
gGgGg
..h..
..H..
..G..
'''), grid('''
..Z..
.YZ..
.OZY.
.YZZ.
.YZZO
OZZY.
YZZZ.
.ZZYO
YZZY.
OZZZ.
.YZYO
gGgGg
..h..
..H..
..G..
''')]
BWING = grid('''
7.........
87........
787.......
7787......
77787.7...
677787787.
.67777787.
.6.777777.
...6.7777.
.....6.67.
''')
lord = Enemy('Pit Lord', LORD, [
    ('wingl', BWING, 34, 38), ('wingr', mirror(BWING), 55, 38),
    ('body', grid('''
.gGg333333gGg.
gGGG444333GGGg
3GG34433333G32
33o333o333o322
33o444o333o322
32.oooooo2.322
22.hhgygHH.22.
..hhHHHHHHH...
..332...322...
..222...222...
.4433..33222..
'''), 43, 46),
    ('head', grid('''
w...........w
wb.........bB
wbb.......bBB
.wbb44433bBB.
..bb444333B..
...4433333...
..4ooo3ooo3..
..44yo33yo3..
..344333332..
..2wowowow2..
...2ooooo2...
....22222....
'''), 43, 35),
    ('sword', SWORD[0], 61, 38)], ('wingl', 'wingr', 'head', 'sword'), loose=('sword',), skip=('wingl', 'wingr'))
def make_lord():
    s = lord; flat, back = turn(SWORD[0]), turn(SWORD[0], 3)
    reach = lambda x, y, dx=0: (lambda f: f.arm((55+dx, 49), (x, y), '32'))
    def P(bob, dx, g, x, y, hx, hy, extra=None):
        def over(f):
            f.arm((55+dx, 49), (hx+dx, hy), '32'); f.part(g, x+dx, y); f.part(['43', '32'], hx+dx, hy)
            if extra: extra(f)
        return s.pose(bob, dx, hide=('sword',), over=over)
    rest = lambda b, i=0: P(b, 0, SWORD[i % 2], 60, 37+b, 61, 49+b)
    def blaze(f): puff(f, [(76, 52, 2.6), (81, 49, 2), (72, 55, 2)], 'ZYO')
    save(s.name, 'Idle', [rest(b, i) for i, b in enumerate(BOB)])
    save(s.name, 'Attack01', [rest(0), P(-1, -1, SWORD[1], 59, 28, 60, 41), P(-1, -3, back, 45, 29, 56, 31),
        P(0, 3, flat, 59, 49, 59, 51, cut(57, 46, 22, 23, -95, 25, .42)), P(0, 3, flat, 59, 49, 59, 51, lambda f: (f.swoosh(57, 46, 22, 23, -15, 25, .3), blaze(f))),
        P(0, 3, flat, 59, 49, 59, 51, blaze), rest(0)])
    save(s.name, 'Hurt', hurt(s.pose(shut=True, mv={'sword': (0, 1)}, over=lambda f: f.part(['43', '32'], 60, 50))))
    fall = s.topple((66, 0))
    save(s.name, 'Death', [rest(0)] + fall[1:])

if __name__ == '__main__':
    for make in (make_sporecap, make_treant, make_wisp, make_digger, make_bomber, make_riftling, make_voideye, make_acolyte,
                 make_star, make_drone, make_spider, make_golem, make_imp, make_crawler, make_hound, make_lord): make()
