"""
The fourth regular enemy for the four levels that only had three, plus a
second attack for everyone in levels.py.

  underwater  Spinepuff         black hole  Shard Sentinel
  foundry     Foundry Welder    lava        Ash Knight
Run: python3 more.py
"""
import levels as L
from levels import *

# ---------------------------------------------------------------- shared effects
DUST = grid('''
f...F...................F...f
.ff..ff...............ff..ff.
...ffffff.f.......f.ffffff...
''')
CLAWS = grid('''
.f...f...f.
..f...f...f
..ff..ff..f
...f...f..f
..ff..ff.ff
..f...f..f.
.f...f..f..
''')
CHOMP = grid('''
f..f..f
ff.ff.f
.f..f..
.......
.......
.f..f..
ff.ff.f
f..f..f
''')
def spikes(n, a, b, c):
    """A row of jagged spikes bursting out of the floor; n is how far along (1 to 3)."""
    hs = [(3, 5, 2), (6, 9, 5), (4, 6, 8)][n-1]
    def draw(f):
        for i, h in enumerate(hs):
            w = 4; x = 63 + i*6
            rows = [('.'*(1 if r < h*.5 else 0) + (a+b if r < h*.5 else a+b+b+c)) for r in range(h)]
            f.part([('.'+a)] + rows, x, FLOOR-h)
    return draw
def both(*fs):
    def go(f):
        for x in fs: x(f)
    return go
def second(s, frames): save(s.name, 'Attack02', frames)

# ================================================================ Spinepuff
PUFF = {'1':'7a4a1e','2':'b5752c','3':'e3ac45','4':'f7dc84','5':'fff3c4','y':'e23b2e','c':'9cd8e8','C':'e2fbff'}
SMALL = grid('''
...w..w..w..
..445444443.
.44434443433
444oo444oo33
344oy434yo33
33444444433o
.wwwwoooowb.
wbwwwwwwwbb.
..bbbbbbb...
''')
def ball(r, mouth='oooo'):
    """The puffed-up body: a sphere with spines all the way round."""
    R = int(r)+3; g = {}
    for y in range(-R, R+1):
        for x in range(-R, R+1):
            d = math.hypot(x, y)
            if d <= r: g[x, y] = ('w' if x < 3 else 'b') if y > r*.35 else '5' if x+y < -r*.95 else '4' if x+y < -r*.1 else '3' if x+y < r*.7 else '2'
    for k in range(12):
        a = k*math.pi/6 + .26
        for d in (r+.7, r+1.8): g[round(math.cos(a)*d), round(math.sin(a)*d)] = 'w'
    for ex in (-2, 4):
        inner = 1 if ex < 0 else -1
        for u, v, c in ((0, -2, 'o'), (inner, -1, 'o'), (0, -1, 'o'), (0, 0, 'o'), (inner, 0, 'y')): g[ex+u, v] = c
    for i, c in enumerate(mouth): g[i, 3] = c
    return [''.join(g.get((x, y), '.') for x in range(-R, R+1)) for y in range(-R, R+1)]
puffer = Enemy('Spinepuff', PUFF, [
    ('tail', grid('''
3..
43.
.432
.432
43.
3..
'''), 41, 44),
    ('ball', SMALL, 45, 42),
    ('fin', grid('''
.44
443
.32
'''), 47, 48)], ('tail', 'ball', 'fin'))
def make_puffer():
    s = puffer; fl = [0, 0, -1, -2, -2, -1]
    big = lambda r: {'sw': {'ball': ball(r)}, 'hide': ('fin',), 'mv': {'ball': (-3 if r > 6 else -2, -4 if r > 6 else -3), 'tail': (-1 if r > 6 else 1, 1)}}
    def darts(n):
        def draw(f):
            for x, y in ((66, 38), (68, 46), (66, 54)): f.part(['sww' if y == 46 else '.ww'], x+n, y + (0 if y == 46 else (n//4)*(1 if y > 46 else -1)))
        return draw
    bub = lambda x: (lambda f: [f.part(g, x+a, 46+b) for g, a, b in ((grid('''
.cc.
cCcc
cccc
.cc.
'''), 0, 0), (['Cc', 'cc'], -6, 3), (['c'], -9, 0))] and None)
    s.sheets([s.pose(), s.pose(1, -1), s.pose(0, -2, **big(5.5)), s.pose(-1, 0, **big(7.5)), s.pose(-1, 1, over=darts(1), **big(7.5)),
        s.pose(-1, 1, over=darts(9), **big(7.5)), s.pose(0, 0, **big(5.5))],
        idle=[s.pose(b, mv={'fin': (0, i % 2)}) for i, b in enumerate(fl)],
        death=[s.pose(), s.pose(-1, -2, shut=True, **big(5.5)), s.pose(4, 2, shut=True, sw={'ball': [r.replace('y', 'o') for r in SMALL[::-1]]}),
               s.pose(6, 0, shut=True, hide=('fin',), sw={'ball': SMALL[::-1]}, mv={'tail': (0, 1)})])
    second(s, [s.pose(), s.pose(0, -2), s.pose(-1, -3, mv={'tail': (1, 0)}), s.pose(0, 1, over=bub(66)), s.pose(0, 1, over=bub(77)), s.pose()])

# ================================================================ Shard Sentinel
SHARD = {'1':'54387a','2':'8c68c2','3':'c4a6ee','4':'efe2ff','p':'f2c057','P':'fff0b0','y':'f2c057'}
BLADE = grid('''
.4.
443
443
4432
4332
.332
.32
..2
''')
sentinel = Enemy('Shard Sentinel', SHARD, [
    ('armb', BLADE, 38, 44),
    ('torso', grid('''
.444..333.
4444433322
444pPp3322
.44PPp322.
..4ppp32..
...4332...
...432....
....2.....
'''), 45, 45),
    ('head', grid('''
...4...
..443..
.44333.
4oo3oo2
4yo3yo2
.43322.
..332..
'''), 47, 36),
    ('arm', BLADE, 58, 44)], ('armb', 'torso', 'head', 'arm'))
def make_sentinel():
    s = sentinel; fl = [0, -1, -1, -2, -1, 0]; point = turn(BLADE, 3)
    s.sheets([s.pose(), s.pose(-1, -2, mv={'arm': (-1, -7)}), s.pose(-2, -3, mv={'arm': (-3, -11)}),
        s.pose(0, 3, sw={'arm': mirror(point)}, mv={'arm': (6, 4)}, over=cut(58, 46, 21, 18, -90, 25, .42)),
        s.pose(0, 3, sw={'arm': mirror(point)}, mv={'arm': (6, 4)}, over=cut(58, 46, 21, 18, -15, 25, .3)), s.pose(0, 1, mv={'arm': (2, 1)})],
        idle=[s.pose(b, mv={'arm': (0, (0, 0, 1, 1, 0, 0)[i]), 'armb': (0, (0, 1, 1, 0, 0, 0)[i]), 'head': (0, (0, 0, 0, -1, -1, 0)[i])}) for i, b in enumerate(fl)],
        death=[s.pose(), s.pose(-1, -2, shut=True, mv={'arm': (3, -1), 'armb': (-3, -1), 'head': (0, -2)}),
               s.pose(3, 0, shut=True, mv={'arm': (5, 2), 'armb': (-4, 2), 'head': (-1, 4)}),
               Frame(s.pal).part(point, 34, 53).part(turn(s.parts[1][1]), 43, 47).part([r.replace('y', 'o') for r in s.parts[2][1]], 52, 50).part(point, 62, 53).image()])
    second(s, [s.pose(), s.pose(-3, -1, mv={'arm': (0, -4), 'armb': (0, -4)}), s.pose(2, 0, mv={'arm': (2, 4), 'armb': (0, 4)}),
        *[s.pose(2, 0, mv={'arm': (2, 4), 'armb': (0, 4)}, over=spikes(n, '4', '3', '2')) for n in (1, 2, 3)], s.pose()])

# ================================================================ Foundry Welder
WELD = {'1':'4a2418','2':'6f2e20','3':'a34a2b','4':'d07a45','8':'7a5a40','9':'b38f66','c':'6fd0e8','C':'e2fbff','y':'6fd0e8','Y':'f29b3c','Z':'ffe08a','O':'d9562a'}
TORCH = grid('''
.....c.
ddSSsCc
hHdd.c.
hH.....
''')
welder = Enemy('Foundry Welder', WELD, [
    ('tank', grid('''
.dd.
4433
3YY2
4332
4332
3322
'''), 41, 48),
    ('body', grid('''
.4398832.
439988832
3.98yy8.2
..98888..
..88.88..
.HHh.HHh.
'''), 46, 51),
    ('mask', grid('''
...hhhhhh..
..h99hhhhH.
.dSSSSSSdD.
.SssSSSSddD
.SSoooooood
.SSoCccCcod
.SSoooooood
..SdddddDD.
...dDDDDD..
'''), 44, 42),
    ('torch', TORCH, 57, 49),
    ('hand', ['99', '88'], 56, 51)], ('mask', 'torch', 'hand', 'tank'), loose=('torch',), skip=('hand', 'tank'))
def make_welder():
    s = welder
    jet = lambda n: (lambda f: puff(f, [(65+i*4, 50, 1.5+(i > 0)+(i > 2)) for i in range(n)], 'Ccc'))
    embers = lambda k: fx(grid('''
Z...Y..Z...
..O...Z..Y.
.Y..Z...O..
...Y..O...Z
''')[k:]+['.O..Y...Z..'], 66, 46+k*2, False)
    cold = [r.replace('c', '.').replace('C', '.') for r in TORCH]
    s.sheets([s.pose(), s.pose(0, -1), s.pose(-1, -2, sw={'torch': cold}), s.pose(0, 1, over=jet(2)), s.pose(0, 1, over=jet(5)), s.pose(0, 1, over=jet(4)), s.pose()],
        idle=[s.pose(b, sw={'torch': TORCH if i % 2 else [TORCH[0].replace('c', '.')]+TORCH[1:]}) for i, b in enumerate(BOB)])
    second(s, [s.pose(), s.pose(-1, -2, sw={'torch': turn(TORCH, 3)}, mv={'torch': (1, -8), 'hand': (0, -4)}),
        s.pose(-1, -3, sw={'torch': turn(TORCH, 3)}, mv={'torch': (-1, -11), 'hand': (-1, -7)}),
        s.pose(0, 3, mv={'torch': (1, 1), 'hand': (1, 1)}, over=both(cut(57, 47, 19, 18, -90, 25, .4))),
        s.pose(0, 3, mv={'torch': (1, 1), 'hand': (1, 1)}, over=embers(0)), s.pose(0, 1, over=embers(2))])

# ================================================================ Ash Knight
ASH = {'1':'2a2630','2':'4a4654','3':'76717f','4':'aaa5b2','O':'d9562a','Y':'f29b3c','Z':'ffe08a','y':'ffe08a'}
MACE = grid('''
..s..
.dSd.
sYZOs
.dOD.
..s..
''') + ['..h..', '..H..']*5 + ['..h..']
PLUME = [grid('''
...Z....
..ZY.Z..
.ZYOYYZ.
YOOYOOY.
'''), grid('''
.Z...Z..
.YZ.ZY..
ZOYZYOZ.
.YOOYOY.
''')]
knight = Enemy('Ash Knight', ASH, [
    ('body', grid('''
.4433322.
443O2O322
33.OYO.22
.3332322.
.33..22..
.44..33..
'''), 46, 51),
    ('plume', PLUME[0], 46, 37),
    ('helm', grid('''
..444333..
.44443332.
4444333322
443ooooooo
443oyZoyZo
4433oooo32
.433o3o322
..33o3o22.
'''), 45, 42),
    ('mace', MACE, 58, 41),
    ('hand', ['43', '32'], 57, 52)], ('plume', 'helm', 'mace', 'hand'), loose=('mace',), skip=('hand', 'plume'))
def make_knight():
    s = knight; flat, back = turn(MACE), turn(MACE, 3); W = lambda i: {'plume': PLUME[i % 2]}
    flame = lambda k: (lambda f: puff(f, [[(74, 53, 2.5), (79, 50, 1.5)], [(73, 52, 2.5), (79, 48, 2.5), (68, 55, 1.5)], [(78, 45, 1.5), (72, 48, 1.5)]][k], 'ZYO'))
    down = {'mace': (0, 11)}
    s.sheets([s.pose(), s.pose(-1, -1, sw=W(1), mv={'mace': (-1, -6), 'hand': (0, -6)}),
        s.pose(-1, -3, sw={'mace': back, **W(0)}, mv={'mace': (-15, -6)}, hide=('hand',), under=lambda f: f.arm((54, 50), (55, 36), '32')),
        s.pose(0, 2, sw={'mace': flat, **W(1)}, mv=down, over=cut(57, 48, 21, 20, -95, 22, .42)),
        s.pose(0, 2, sw={'mace': flat, **W(0)}, mv=down, over=both(cut(57, 48, 21, 20, -20, 22, .28), flame(0))),
        s.pose(0, 1, sw={'mace': flat, **W(1)}, mv=down, over=flame(2))],
        idle=[s.pose(b, sw=W(i)) for i, b in enumerate(BOB)])
    # He plants the mace and fire runs along the floor.
    fire = lambda n: (lambda f: [f.part(PLUME[(i+n) % 2], 64+i*7, FLOOR-3) for i in range(n)] and None)
    second(s, [s.pose(), s.pose(-1, -1, mv={'mace': (0, -5), 'hand': (0, -4)}), s.pose(0, 1, mv={'mace': (2, 0), 'hand': (2, 0)}, sw=W(1)),
        *[s.pose(0, 1, mv={'mace': (2, 0), 'hand': (2, 0)}, sw=W(n), over=fire(n)) for n in (1, 2, 3)], s.pose()])

# ================================================================ SECOND ATTACKS
def make_seconds():
    s = L.sporecap; sq = {'cap': (0, 2), 'stem': (0, 1)}         # leaps and lands cap first
    second(s, [s.pose(), s.pose(dx=-2, mv={'cap': (0, 3), 'stem': (0, 1)}), s.pose(dx=4, dy=-9), s.pose(dx=9, dy=-11), s.pose(dx=12, mv=sq, over=fx(DUST, 48, 54, False)), s.pose(dx=8, mv=sq), s.pose(dx=3)])

    s = L.treant                                                 # roots burst out of the floor
    second(s, [s.pose(), s.pose(-1, -1, mv={'arm': (0, -5)}), s.pose(1, 1, mv={'arm': (0, 5)}), *[s.pose(1, 1, mv={'arm': (0, 5)}, over=spikes(n, '5', '4', '2')) for n in (1, 2, 3)], s.pose()])

    s = L.wisp; yell = {'ghost': L.G1[:8] + ['.444oooo4433', '.444oooo3333', '..444oo33332'] + L.G1[11:]}   # rushes straight through, screaming
    tr = lambda n: (lambda f: f.part(['3.33.3333', '.2.33.333', '2.3.3333.'], 44-9+n, 45, False))
    second(s, [s.pose(), s.pose(0, -4), s.pose(-1, -5, sw=yell), s.pose(0, 6, sw=yell, under=tr(4)), s.pose(1, 14, sw=yell, under=tr(12)), s.pose(1, 13, sw=yell), s.pose(0, 5)])

    s = L.digger; flat = turn(L.SHOVEL)                          # flings a shovelful of grave dirt
    clod = lambda x, y: (lambda f: puff(f, [(x, y, 2.5), (x-5, y+3, 1.5), (x+4, y-3, 1.5)], '987'))
    low = {'shovel': (-3, 11)}
    second(s, [s.pose(), s.pose(dx=-1, sw={'shovel': flat}, mv=low), s.pose(1, 1, sw={'shovel': flat}, mv=low, over=clod(73, 50)),
        s.pose(0, 1, sw={'shovel': flat}, mv={'shovel': (0, 5), 'hand': (0, -5)}, over=clod(77, 44)), s.pose(0, 1, sw={'shovel': flat}, mv={'shovel': (0, 5), 'hand': (0, -5)}, over=clod(83, 48)), s.pose()])

    s = L.bomber                                                 # bowls the bomb along the floor
    boom = lambda r: (lambda f: puff(f, [(78, 51, r), (73, 54, r*.6), (83, 54, r*.6)], 'ZYO'))
    second(s, [s.pose(), s.pose(1, -2, mv={'bomb': (-3, 2)}), s.pose(0, 1, sw={'bomb': turn(L.BOMB)}, mv={'bomb': (5, 3), 'hand': (2, 1)}), s.pose(0, 1, sw={'bomb': turn(L.BOMB, 2)}, mv={'bomb': (13, 3), 'hand': (1, 0)}),
        s.pose(hide=('bomb',), over=boom(3.5)), s.pose(hide=('bomb',), over=boom(5.5)), s.pose(hide=('bomb',), over=lambda f: puff(f, [(76, 46, 2.5), (83, 44, 1.5)], 'BBF'))])

    s = L.riftling; sh = ['.5', '54', '43', '3.']                # shards lift off its back and rain down
    rain = lambda pts: (lambda f: [f.part(sh, x, y) for x, y in pts] and None)
    second(s, [s.pose(), s.pose(1, -1), s.pose(1, -2, over=rain([(46, 36), (52, 33), (58, 36)])), s.pose(0, 0, over=rain([(62, 32), (69, 29), (76, 32)])),
        s.pose(over=rain([(67, 44), (73, 40), (79, 45)])), s.pose(over=rain([(68, 53), (74, 53), (80, 53)])), s.pose()])

    s = L.voideye; T = lambda i, **k: {'tail': L.tendrils(i), **k}   # squeezes shut and rams
    second(s, [s.pose(), s.pose(0, -4, sw=T(1, ball=L.LID)), s.pose(1, -6, sw=T(2, ball=L.LID)), s.pose(1, 8, sw=T(3, ball=L.LID), mv={'tail': (-3, -1)}), s.pose(1, 14, sw=T(3), over=fx(CLAWS[1:5], 74, 46, False)), s.pose(1, 8, sw=T(4)), s.pose(0, 2, sw=T(5))])

    s = L.acolyte                                                # staff down, crystals up
    up = lambda n, d=0: {'staff': (d, n), 'hand': (d, n)}
    second(s, [s.pose(), s.pose(-1, -1, mv=up(-5)), s.pose(1, 1, mv=up(0, 1)), *[s.pose(1, 1, mv=up(0, 1), over=spikes(n, 'C', 'y', 'c')) for n in (1, 2, 3)], s.pose()])

    s = L.star; o = {'face': L.FACE}                             # throws his own ring
    rg = lambda n: {'ringb': (n, 0), 'ringf': (n, 0)}
    second(s, [s.pose(), s.pose(-1, -4, mv=rg(-2)), s.pose(-1, -5, sw=o, mv=rg(-3)), s.pose(0, 1, sw=o, mv=rg(12)), s.pose(0, 1, sw=o, mv=rg(22)), s.pose(0, 1, mv=rg(12)), s.pose(0, 0, mv=rg(4))])

    s = L.drone; W = lambda i: {'prop': L.PROP[i % 2], 'gear': L.gear(i*math.pi/2.5)}   # turns itself into a buzzsaw
    sp = grid('''
.8..9..
9..8...
..9..8.
.8...9.
''')
    second(s, [s.pose(), s.pose(-2, -4, sw=W(1)), s.pose(-3, -5, sw=W(2)), s.pose(4, 8, sw=W(3)), s.pose(4, 13, sw=W(4), over=fx(sp, 73, 41, False)), s.pose(4, 14, sw=W(5), over=fx(sp[::-1], 74, 43, False)), s.pose(1, 5, sw=W(6))])

    s = L.spider                                                 # springs up and stamps down
    legs = {'legs': L.SPL[1]}
    second(s, [s.pose(), s.pose(2, -1, sw=legs), s.pose(dx=4, dy=-10, sw=legs), s.pose(dx=9, dy=-12, sw=legs), s.pose(2, 13, over=fx(DUST, 50, 54, False)), s.pose(1, 11), s.pose(0, 4, sw=legs)])

    s = L.golem                                                  # the grill opens and the furnace roars
    blast = lambda n: (lambda f: puff(f, [(62+i*5, 49, [2.5, 2.5, 3.5, 4.5, 4.5][i]) for i in range(n)], '987'))
    arms = {'fist2': (-1, -7), 'fist1': (-2, -3)}
    second(s, [s.pose(), s.pose(-1, -1, mv={'fist1': (3, 0), 'fist2': (-3, 0)}), s.pose(-1, -2, mv={'fist1': (3, -1), 'fist2': (-3, -1)}), s.pose(0, 1, mv=arms, over=blast(2)), s.pose(0, 1, mv=arms, over=blast(5)), s.pose(0, 1, mv=arms, over=blast(4)), s.pose()])

    s = L.imp; W = lambda i: {'wingl': L.WING[i], 'wingr': mirror(L.WING[i])}   # dives in claws first
    second(s, [s.pose(), s.pose(-3, -3, sw=W(1)), s.pose(-5, -4, sw=W(0)), s.pose(1, 9, sw=W(1)), s.pose(0, 13, over=fx(CLAWS, 73, 44, False)), s.pose(0, 12, sw=W(1), over=fx(CLAWS[3:], 74, 48, False)), s.pose(-1, 4)])

    s = L.crawler                                                # tucks in and slides
    sk = lambda f: f.part(['O.YO.YY', '.O.O.YO'], 32, 55, False)
    second(s, [s.pose(), s.pose(mv={'neck': (-4, 1)}), s.pose(dx=-3, mv={'neck': (-8, 2)}), s.pose(dx=6, mv={'neck': (-8, 2)}, over=sk), s.pose(dx=16, mv={'neck': (-8, 2)}, over=fx(CLAWS[1:5], 80, 49, False)), s.pose(dx=14, mv={'neck': (-4, 1)}), s.pose(dx=6)])

    s = L.hound; M = lambda i: {'mane': L.MANE[i % 2]}           # pounces and bites
    leap = {'fore': (3, -2), 'fore2': (3, -2), 'hind': (-2, 0), 'hind2': (-2, 0)}
    second(s, [s.pose(), s.pose(1, -3, sw=M(1)), s.pose(dx=4, dy=-6, mv=leap), s.pose(dx=9, dy=-7, sw=M(1), mv=leap), s.pose(dx=12, over=fx(CHOMP, 80, 41, False)), s.pose(1, 11, sw=M(1), over=fx(CHOMP, 80, 42, False)), s.pose(dx=4)])

def make_lord_second():
    """The Pit Lord stabs his sword down and a wall of fire rolls out."""
    s = L.lord; point = turn(L.SWORD[0], 2)
    def P(bob, dx, g, x, y, hx, hy, extra=None):
        def over(f):
            f.arm((55+dx, 49), (hx+dx, hy), '32'); f.part(g, x+dx, y); f.part(['43', '32'], hx+dx, hy)
            if extra: extra(f)
        return s.pose(bob, dx, hide=('sword',), over=over)
    wall = lambda n: (lambda f: [f.part([r.replace('.', '.') for r in PLUME[(i+n) % 2]] + ['OYYOYYO.', 'YOOYOOY.'], 65+i*7, FLOOR-5) for i in range(n)] and None)
    rest = P(0, 0, L.SWORD[0], 60, 37, 61, 49)
    second(s, [rest, P(-1, -1, L.SWORD[1], 59, 28, 60, 41), P(1, 1, point, 59, 42, 60, 43), *[P(1, 1, point, 59, 42, 60, 43, wall(n)) for n in (1, 2, 3)], rest])

if __name__ == '__main__':
    for make in (make_puffer, make_sentinel, make_welder, make_knight, make_seconds, make_lord_second): make()
