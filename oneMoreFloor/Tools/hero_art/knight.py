"""The Knight: a kite shield nearly as tall as the hero. It charges, then cuts."""
from hero_kit import *

# ================================================================ KNIGHT
K = dict(SMOKE, **{'1':'12161f','2':'262f3d','3':'43525f','4':'6c7d86','5':'a0afb2','6':'d6dcd8',
     'a':'1f0a10','b':'3c1018','c':'631a20','d':'8a2a28','D':'b04a38','v':'07090e','V':'4c7484','m':'20140f','M':'3c281c','n':'5e4430'})
HELM = grid('''
..34455..
.2344556.
.23445556
.78899990
.1vvvVvvV
.22344345
.12v3v4v3
..1223343
''')
PLUME = [grid('''
......cdd.
...bccccdD
.abbbcc.cd
ab.ab.b...
a..a......
'''), grid('''
......cdd.
..bbccccdD
abbabcc.cd
a.ab..b...
..a.......
''')]
KCAPE = CAPE
BODY = grid('''
..2344556...
.123445566..
.112344556..
..1bbccd44..
..1bbccd3...
..2778998...
..bbbccdc...
..abb.ccb...
''')
SHIELD = grid('''
.34455556.
3788899995
37bcccdd95
37bcc9cd95
37bc999d85
37bcc9cc85
37bb11cd85
27bbc1cd84
27bbbc1c84
27bbbcc184
.27bbcc84.
.27abbc84.
..27bb84..
..27ab84..
...2784...
....24....
''')
SWORD = grid('\n'.join(['.5.'] + ['.56', '.45', '.46', '.45', '.4.', '.45', '.56']*2 + ['788', '.n.', '.M.']))
FLAT = grid('''
...8..............
nMn95565565556555.
...8.444344434445 5
...7..............
'''.replace(' ', ''))
def knight_layers(t, w):
    n = TIERS.index(t)
    L = [('cape', KCAPE[0], 39, 45), ('legs', LEGS, 44, 53), ('body', BODY, 43, 45)]
    if n >= 1: L.append(('body.spike', SPIKE, 42, 43))               # Uncommon: a spiked pauldron
    L += [('plume', PLUME[0], 39, 32), ('helm', HELM, 45, 36)]
    if n == 3: L.append(('helm.horn', HORN, 50, 32))                 # Epic: a horn
    if n == 4: L.append(('helm.wing', WING, 43, 35))                 # Legendary: a winged helm
    L.append(('sword', SWORD, 55, 32))
    if n >= 3: L += [('shield.shard', SHARD, x, y) for x, y in ((60, 38), (64, 39))]   # Epic: crystal shards
    lit = [r.replace('9', 'F') if 2 <= i <= 5 and n >= 2 else r for i, r in enumerate(SHIELD)]
    L.append(('shield', [r[:-2]+SHIELD[i][-2:] for i, r in enumerate(lit)], 57, 41))   # Rare: the emblem glows
    return L
knight = Hero('Knight', K, knight_layers, ('cape', 'body', 'plume', 'helm', 'sword', 'shield'), ('sword',))
knight.tint = {'epic': {'2':'221f36','3':'3c3854','4':'625c7c','5':'9890ac'},
               'legendary': {'2':'3c2c1e','3':'6a5034','4':'9c7c50','5':'ccb07c','6':'f0e2b8'}}
def edge(t):
    return {'sword': [r.replace('5', 'F').replace('6', 'y') if i < 15 else r for i, r in enumerate(SWORD)]} if TIERS.index(t) >= 2 else {}
def knight_idle(t='common'):
    return [knight.pose(t, bob=b, sw=dict(edge(t), plume=PLUME[k//3], cape=KCAPE[k//3]),
                        over=embers(t, k, 51)) for k, b in enumerate(BREATH)]
def knight_attack(t='common'):
    hot = TIERS.index(t) >= 2
    P = lambda over=None, **k: knight.pose(t, over=over, sw=dict(edge(t), **k.pop('sw', {})), **k)
    back = {'shield': (-3, 1), 'helm': (0, 1), 'plume': (0, 1), 'body': (0, 1), 'cape': (1, 1), 'sword': (-3, 1)}
    fwd  = {'shield': (0, -1), 'cape': (-3, 0), 'plume': (-2, 1), 'helm': (1, 1), 'sword': (-13, 0)}
    def dust(f, x): grit(f, x, 55, 2, 9, 14, x, 'TST4')
    def slash(f, thin):
        for y in range(18, 58):
            for x in range(60, 100):
                r, a = math.hypot((x-68)/25, (y-42)/19), math.degrees(math.atan2((y-42)/19, (x-68)/25))
                q = (a+95)/155
                if 0 <= q <= 1 and 1-thin*q*(1.15-q) < r <= 1:
                    f.px[(x, y)] = rgb(f.pal[('y' if r > .94 else 'F' if r > .86 else 'f') if hot else ('6' if r > .94 else '5' if r > .87 else '4')])
    return [P(mv=back), P(lambda f: dust(f, 40), dx=-3, mv=back), P(lambda f: dust(f, 42), dx=8, mv=fwd),
            P(lambda f: (grit(f, 82, 46, 2, 14, 30, 7, 'yFf6'), dust(f, 50)), dx=14, mv=fwd),
            P(lambda f: (slash(f, .75), grit(f, 88, 46, 3, 11, 12, 8)), dx=13, mv={'sword': (5, 16), 'shield': (-3, 1)}, sw={'sword': FLAT}),
            P(lambda f: (slash(f, .16), grit(f, 88, 50, 3, 10, 8, 9, 'FfeT')), dx=8, mv={'shield': (-2, 0)}), P(dx=2)]
def knight_block(t='common'):
    """Shield Wall: a hard curved ward flares off the shield and gutters out."""
    def ward(r, hole):
        def d(f):
            rnd = random.Random(4)
            for y in range(44-r-2, FLOOR+2):
                for x in range(60, 100):
                    q = math.hypot((x-52)/1.15, y-44)/r; a = abs(math.degrees(math.atan2(y-44, x-52)))
                    if a > 62 or rnd.random() < hole: continue
                    c = 'y' if .96 < q <= 1 else 'F' if .90 < q <= .96 else 'f' if .84 < q <= .90 and (x+y) % 2 else 'e' if .66 < q <= .84 and (x+y) % 4 == 0 else None
                    if c: f.px[(x, y)] = rgb(f.pal[c])
            grit(f, 52+r, 44, 1, 7, 8, r)
        return d
    mv = {'shield': (2, -1), 'helm': (0, 1), 'plume': (0, 1), 'body': (0, 1), 'sword': (-1, 2)}
    return [knight.pose(t, mv=mv, over=o, sw=edge(t)) for o in (ward(19, 0), ward(23, 0), ward(24, .25), ward(25, .6))]
