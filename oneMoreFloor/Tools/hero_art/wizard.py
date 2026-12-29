"""The Wizard: a crooked hat, a face lost in shadow and a smoky fireball."""
from hero_kit import *

# ================================================================ WIZARD
W = dict(SMOKE, **{'1':'181632','2':'2a2856','3':'3d3a7a','4':'565a9e','5':'7a84bc','6':'a8b6d8',
     'a':'1e0f20','b':'3a1a2e','c':'5a283c','d':'7a3c48','h':'b9b2ac','H':'7b7278',
     'q':'33202c','Q':'73504a','K':'a87c66','k':'cda48a','g':'b4e874','G':'4c7a3a','m':'20140f','M':'3c281c','n':'5e4430'})
HAT = grid('''
..2332.........
.123343........
12..2344.......
1....2344......
.....12344.....
.....123345....
....1223345....
....78898990...
..112233444532.
112223334445332
.11122222333221
''')
FACE = grid('''
HhqqqqqqQ
hhqGgqGgq
hHQKkkKkQ
hhHQKkkQ.
.hH.QKQ..
.hH......
..H......
''')
ROBE = grid('''
...2344532..
..122344543.
..123234454.
..122334345.
..128978904.
..123234454.
..123234344.
.1122334345.
.1123234454.
.1223234345.
112323343541
.17889789987
.1.12.1.23.3
''')
SLEEVE = grid('''
2344..
123454
.12347
..1288
...17.
''')
STAFF = grid('''
.7..8..
78...8.
7.....9
78...98
.78.98.
..M8...
..n....
..M....
..Mn...
...n...
...M...
..nM...
..n....
..M....
..M....
..n....
..M....
..m....
''')
FLAME = [grid('''
..e.
.ef.
.fF.
eFyf
.fFe
'''), grid('''
.e..
.fe.
.Ff.
fyFe
.fFe
'''), grid('''
...e
.efe
.Ff.
eFyf
.fF.
''')]
def wizard_layers(t, w):
    n, m = TIERS.index(t), TIERS.index(w)
    L = [('cape', CAPE[0], 39, 44), ('robe', ROBE, 43, 44)]
    if n >= 2: L.append(('robe.shoulder', SHOULDER, 44, 43))         # Rare: armored shoulders
    L += [('face', FACE, 45, 40), ('hat', HAT, 41, 29)]
    if n >= 1: L.append(('hat.gem', ['F', 'e'], 50, 35))             # Uncommon: a gem in the band
    if n >= 3: L.append(('hat.circlet', CIRCLET, 46, 34))            # Epic: an iron circlet
    L.append(('staff', STAFF, 57, 39))
    if m >= 3: L.append(('staff.prongs', PRONGS, 56, 36))            # Epic: the claw grows
    L += [('flame', FLAME[0], 58, 37), ('sleeve', SLEEVE, 53, 46), ('hand', HAND, 59, 49)]
    return L
wizard = Hero('Wizard', W, wizard_layers, ('hat', 'face', 'cape', 'sleeve', 'hand', 'staff', 'flame'), ('staff', 'flame'))
wizard.tint = {'legendary': {'3':'3a2c58','4':'584878','5':'86729c','6':'c4b0c0'}}

def wizard_idle(t='common'):
    return [wizard.pose(t, bob=b, sw={'flame': FLAME[k % 3], 'cape': CAPE[k//3]},
                        over=embers(t, k, 51)) for k, b in enumerate(BREATH)]
def wizard_attack(t='common'):
    big = 1+.09*TIERS.index(t)
    up  = {'staff': (-1, -6), 'hand': (-1, -5), 'sleeve': (-1, -3), 'cape': (1, 0)}
    out = {'staff': (3, 1), 'hand': (3, 1), 'sleeve': (2, 0), 'hat': (2, 1), 'face': (1, 1), 'cape': (-2, 0)}
    P = lambda over, **k: wizard.pose(t, over=over, **k)
    return [P(lambda f: (fire(f, 59, 36, 4*big, 3), grit(f, 60, 36, 5, 9, 7, 1)), dx=-1, mv={'hat': (-1, 1)}, hide=('flame',)),
            P(lambda f: (fire(f, 58, 30, 7*big, 5), grit(f, 58, 30, 8, 13, 12, 2)), dx=-2, mv=up, hide=('flame',)),
            P(lambda f: (fire(f, 80, 45, 6*big, 8, trail=15), grit(f, 66, 45, 3, 10, 9, 3, 'FfeS')), dx=2, mv=out, hide=('flame',)),
            P(lambda f: (fire(f, 86, 48, 12*big, 9), grit(f, 86, 44, 12, 19, 22, 4)), dx=3, mv=out, hide=('flame',)),
            P(lambda f: (fire(f, 87, 48, 8*big, 14), grit(f, 87, 40, 9, 18, 20, 5, 'FfeST')), dx=2, mv=out, hide=('flame',)),
            P(lambda f: grit(f, 87, 40, 3, 15, 16, 6, 'feSTS'), dx=1, sw={'flame': FLAME[1]})]

