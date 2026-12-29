"""
The other six heroes. The Wizard and the Knight have files of their own.
Each hero exaggerates one thing you can read from the silhouette alone:

  Soldier     a notched greatsword as long as they are, and a torn red scarf
  Templar     a warhammer with a head bigger than their helm
  Swordsman   two thin blades and long red hair
  Lancer      an armored warhorse and a lance twice its old length
  Archer      a bow taller than the archer
  Priest      a tall mitre, a crook and a floating book
"""
from hero_kit import *
from knight import K as KPAL, HELM, PLUME, BODY, knight
from wizard import SLEEVE

BASE = dict(KPAL, **{'q':'33202c','Q':'73504a','K':'a87c66','k':'cda48a','h':'b9b2ac','H':'7b7278','w':'c8c0b4','R':'d8402c',
     'I':'5c5450','i':'9c9284','j':'d0c8b4','s':'14262a','t':'22444a','u':'386468','x':'60908a','N':'8a6a4a','g':'b4e874','G':'4c7a3a'})
def diag(n, shades, down=False):
    """A blade on the slant: n pixels long, one letter per pixel of thickness."""
    w = n+len(shades); rows = [['.']*w for _ in range(n+1)]
    for i in range(n):
        for k, c in enumerate(shades if i < n-2 else shades[1:2]):
            if i % 7 == 5 and k == len(shades)-1 and len(shades) > 2: continue      # a notch
            rows[i if down else n-1-i][i+k] = c
    return [''.join(r) for r in rows]

def bright(g): return recolor(g, '56', 'Fy')
LEAN = grid('''
.112.233.
.12...23.
.12...23.
.mM...Mn.
.mMn..Mnn
''')
SCARF = [grid('''
......ccdd..
..bcccddcdd.
.bbcbbccbdd.
ab.ab..bcc..
a...a.......
'''), grid('''
......ccdd..
.bbcccddcdd.
abbcbbccbdd.
.b.ab..bcc..
....a.......
''')]
# ================================================================ SOLDIER
SO_HELM = grid('''
...3445..
..234456.
.22344556
.78899990
.2hqq4qkk
.2HRK4RKk
.23QKkkK.
..2.QKQ..
''')
SO_BODY = grid('''
.2344..345.
12334454456
12323434345
.1232343434
..2323434..
..78998990.
.bbcccddcd.
.abbcccdcd.
..ab.bcc.c.
''')
QUIVER = grid('''
w.h.w
wwhhw
.wMh.
.MnMn
..MnM
''')
GREAT = diag(20, '334566')
SO_HILT = grid('''
90...
.98..
.Mn8.
.nM.7
M....
''')
def soldier_layers(t, w):
    n, m = tier_bits(t, w)
    L = [('quiver', QUIVER, 39, 41), ('legs', LEGS, 44, 53), ('body', SO_BODY, 44, 45)]
    if n >= 1: L.append(('body.spike', SPIKE, 43, 43))
    if n >= 4: L.append(('helm.wing', WING, 43, 34))
    L.append(('helm', SO_HELM, 45, 36))
    if n == 3: L.append(('helm.horn', HORN, 50, 32))
    L += [('scarf', SCARF[0], 41, 43), ('sword', bright(GREAT) if m >= 2 else GREAT, 57, 31), ('hilt', SO_HILT, 54, 48)]
    if m >= 3: L.append(('hilt.shard', SHARD, 57, 45))
    L.append(('hand', HAND, 56, 50)); return L
soldier = Hero('Soldier', BASE, soldier_layers, ('quiver', 'body', 'helm', 'scarf', 'sword', 'hilt', 'hand'), ('sword', 'hilt'))
soldier.tint = knight.tint
soldier_idle = breathe(soldier, lambda k: {'scarf': SCARF[k//3]})
SO_UP = ['.56.', '456.', '4566', '3456', '3456', '345.', '3456', '3456', '3456', '3456', '345.', '3456', '3456', '3456', '3456', '3456', '3456']
SO_DOWN = turn(SO_UP, 1)
def soldier_attack(t='common'):
    hot = TIERS.index(t) >= 2; up, dn = (bright(g) if hot else g for g in (SO_UP, SO_DOWN))
    P = lambda over=None, sw={}, **k: soldier.pose(t, over=over, sw=dict({'scarf': SCARF[1]}, **sw), **k)
    return [P(dx=-1, mv={'sword': (-3, 1), 'hilt': (-3, 1), 'hand': (-3, 1), 'helm': (0, 1)}),
            P(dx=-1, mv={'sword': (-6, -11), 'hilt': (-5, -13), 'hand': (-5, -12)}, sw={'sword': up}),
            P(dx=7, dy=-3, mv={'sword': (-3, -13), 'hilt': (-3, -14), 'hand': (-3, -13)}, sw={'sword': up}),
            P(lambda f: (arc(f, 70, 42, 25, 25, -100, 35, .7, hot), crack(f, 70, 99, 3), grit(f, 86, 52, 2, 12, 16, 5)), dx=11, mv={'sword': (3, 20), 'hilt': (1, 2), 'hand': (1, 2), 'helm': (1, 1)}, sw={'sword': dn}),
            P(lambda f: (arc(f, 70, 42, 25, 25, -30, 35, .15, hot), crack(f, 66, 99, 8), grit(f, 86, 46, 4, 14, 14, 6, 'FfTS')), dx=11, mv={'sword': (3, 20), 'hilt': (1, 2), 'hand': (1, 2), 'helm': (1, 1)}, sw={'sword': dn}),
            P(lambda f: grit(f, 84, 50, 3, 12, 9, 7, 'feTS'), dx=4)]

# ================================================================ KNIGHT TEMPLAR
KT_HELM = grid('''
.34445555.
2344495556
2344495556
2899999990
2vvv9vvvV.
2344495556
.23v495v5.
.12349455.
..233445..
''')
KT_BODY = grid('''
..2344.3455.
.1234455456.
.123Iijj4456
..1Iidijj45.
..1Iddddjj4.
..78899990..
..IiidijjI..
..Iiidijj...
.IIi.dijj...
.I.i..j.j...
''')
KT_SHIELD = grid('''
.344556
3bb9cdd
3b999dd
3bb9cdd
3bb9cc4
.3b9c4.
..384..
''')
HAMMER = grid('''
..334455566.
.23444555566
223499994556
223498894556
223499994556
.22333444555
..222333444.
'''+'\n'.join(['.....Mn.....', '.....nM.....']*9+['.....87.....']))
KT_LIT = [r.replace('88', 'yF') if i == 3 else r for i, r in enumerate(HAMMER)]
KT_ARM = ['344....', '2345445', '.234534', '...2343']
def templar_layers(t, w):
    n, m = tier_bits(t, w)
    L = [('cape', recolor(CAPE[0], 'abcd', '2Iij'), 38, 45), ('legs', LEGS, 44, 53), ('shield', KT_SHIELD, 38, 46), ('body', KT_BODY, 43, 45)]
    if n >= 2: L.append(('body.spike', SPIKE, 43, 43))
    if n >= 4: L.append(('helm.wing', WING, 42, 33))
    L.append(('helm', KT_HELM, 45, 35))
    if n >= 3: L.append(('helm.crown', CIRCLET, 46, 32))
    if m >= 3: L += [('hammer.shard', SHARD, x, 27) for x in (57, 61)]
    L += [('hammer', KT_LIT if m >= 1 else HAMMER, 55, 30), ('hand', KT_ARM, 54, 46)]; return L
templar = Hero('Knight Templar', BASE, templar_layers, ('cape', 'shield', 'body', 'helm', 'hammer', 'hand'), ('hammer',))
templar.tint = dict(knight.tint, common={'e':'4a4632','f':'8c8050','F':'d4c684','y':'fbf4d0'})
templar_idle = breathe(templar, lambda k: {'cape': recolor(CAPE[k//3], 'abcd', '2Iij')})
def templar_attack(t='common'):
    flat = turn(KT_LIT if TIERS.index(t) else HAMMER, 1)
    P = lambda over=None, sw={}, **k: templar.pose(t, over=over, sw=sw, **k)
    up = {'hammer': (-5, -9), 'hand': (-4, -9)}; hit = {'hammer': (-1, 14), 'hand': (1, 2), 'helm': (1, 1), 'body': (0, 1)}
    return [P(mv={'hammer': (-3, 0), 'hand': (-3, 0)}), P(lambda f: grit(f, 56, 24, 4, 9, 8, 2), mv=up, dx=-2), P(lambda f: grit(f, 60, 20, 3, 8, 7, 3), mv=up, dx=6, dy=-3),
            P(lambda f: (shaft(f, 84, 7, 4), crack(f, 74, 99, 4)), dx=8, mv=hit, sw={'hammer': flat}, hide=() ),
            P(lambda f: (shaft(f, 84, 4, 7), crack(f, 72, 99, 5), grit(f, 86, 40, 6, 16, 16, 8)), dx=8, mv=hit, sw={'hammer': flat}),
            P(lambda f: grit(f, 86, 38, 2, 16, 14, 9, 'Ffe'), dx=5, mv=hit, sw={'hammer': flat}), P(dx=2)]

# ================================================================ SWORDSMAN
SW_HEAD = grid('''
..bcdddD..
.bcddddDD.
bbc3456556
bccddqkdDk
bcdqRKkRk.
bbcQKkkKk.
.bcQKkkK..
.bb..KQ...
''')
SW_HAIR = [grid('''
........bcd
......bccdd
....bbccddc
..bbccdcc..
.bbccdcb...
bbcc.cb....
bc..bb.....
b..b.......
'''), grid('''
........bcd
......bccdd
....bbccddc
..bbccdcc..
bbbccdcb...
.bcc.cb....
bb..bb.....
...b.......
''')]
SW_BODY = grid('''
.345..34..
2stu9uux5.
.stuu9ux..
..stu9u...
..n8990...
..stuxux..
.sstuuxxu.
.st.tux.u.
''')
THIN_UP, THIN_DN = diag(18, '56'), diag(13, '65', True)
SW_GRIP = ['.90', '78.', 'n..']
def swordsman_layers(t, w):
    n, m = tier_bits(t, w); a, b = (bright(THIN_UP), bright(THIN_DN)) if m >= 2 else (THIN_UP, THIN_DN)
    L = [('hair', SW_HAIR[0], 37, 40), ('legs', LEAN, 46, 52), ('body', SW_BODY, 45, 44)]
    if n >= 1: L.append(('body.spike', SPIKE, 43, 42))
    if n >= 4: L.append(('head.wing', WING, 43, 34))
    L.append(('head', SW_HEAD, 45, 36))
    if n >= 3: L.append(('head.crown', CIRCLET, 47, 34))
    L += [('high', a, 57, 28), ('high.grip', SW_GRIP, 55, 44), ('low', b, 58, 48), ('low.grip', SW_GRIP[::-1], 55, 46)]
    if m >= 3: L.append(('low.shard', SHARD, 58, 42))
    L += [('hand', HAND, 54, 46)]; return L
swordsman = Hero('Swordsman', BASE, swordsman_layers, ('hair', 'body', 'head', 'high', 'low', 'hand'), ('high', 'low'))
swordsman_idle = breathe(swordsman, lambda k: {'hair': SW_HAIR[k//3]})
def swordsman_attack(t='common'):
    hot = TIERS.index(t) >= 2
    P = lambda over=None, **k: swordsman.pose(t, over=over, sw={'hair': SW_HAIR[1]}, **k)
    lash = lambda f, *a: arc(f, *a, hot)
    lean = {'head': (2, 1), 'body': (1, 0), 'hair': (-1, 0)}
    streak = lambda f: [f.px.__setitem__((x, y), rgb(f.pal['F' if hot else '4' if x < 40 else '5'])) for y, a, b in ((41, 30, 44), (47, 26, 42), (52, 33, 44)) for x in range(a, b)]
    return [P(dx=-2, mv={'high': (-3, 1), 'low': (-3, 0), 'hand': (-3, 0)}), P(dx=-3, mv={'high': (-4, 1), 'low': (-4, 0), 'hand': (-4, 0)}), P(streak, dx=10, mv=lean),
            P(lambda f: (streak(f), lash(f, 72, 40, 24, 19, -95, 55, .7), grit(f, 86, 44, 2, 9, 10, 3, 'yF6')), dx=14, mv=lean, hide=('high',)),
            P(lambda f: (arc(f, 72, 46, 25, 21, -95, 45, .7, hot, -1), lash(f, 72, 40, 24, 19, -40, 55, .2), grit(f, 88, 42, 2, 10, 10, 4, 'yF6')), dx=14, mv=lean, hide=('low',)),
            P(lambda f: (lash(f, 66, 44, 32, 9, -80, 70, .9), arc(f, 72, 46, 25, 21, -60, 20, .15, hot, -1), grit(f, 90, 44, 2, 9, 9, 5, 'FfT')), dx=14, mv=lean, hide=('high',)), P(dx=4)]

# ================================================================ LANCER
HORSE = grid('''
.........................34..3......
........................3455445.....
.......................MnN5566556...
......................MMnNN4vR5566..
.....................mMMnNN445.5566.
.....................mMMnNN.345.NNn.
..stuuuu2344445uuux.mMMnnNN......nn.
.sttuuuu2344455uuuuxMMnnNN..........
mMtstuuuu23445uuuuuuxnnNN...........
mMMsttuuuuuuuuuuu9uuxxNN............
mMMstttuuuuuuuu999uuuxN.............
.mMsstttuuuuuuuu9uuuux..............
.mMnsstttttuuuuuuuuuux..............
.mMn.sssttttttttuuuuu...............
''')
HOOVES = grid('''
.mMn..mMMnnnnnnnnNN.
.mMn..mMMn...nNNNnNN
.mMnn.mMn.....nNN.nNN
.mMnn..mMn....nNN.nNN
..mMn..mMn.....nN..nNN
..mMM...mMn....nNn..nN
..hHH...233....233..233
''')
GALLOP = grid('''
.mMn..mMMnnnnnnnnNN.
.mMnn.mMMn...nNNNnNN.
mMMn..mMn.....nNN.nNNN
mMnn..mMn......nNNnNNN.
MMn..mMn........nNN..nNN
hH..mMn..........nNn...33
...hHH............233....
''')
TAIL = grid('''
...cc
.bccd
bbcc.
bcc..
bbc..
.bcc.
.bbc.
..b..
''')
LA_LEG = grid('''
345..
2345.
.234.
.2345
''')
LANCE = grid('\n'.join(['.6.', '.56', '.56', '456', '456', '.8.'] + ['.nN', '.Nn', '.nN']*8 + ['7890', '.nN', '.Mn', '.Mn', '.8.']))
BANNER = [grid('''
.uuuuxx
.ttuuxu
..tuux.
.stuu..
..stu..
...s...
'''), grid('''
.uuuuxx
..tuuxu
.ttuux.
..stu..
.s.tu..
....s..
''')]
BANNER = [[r.ljust(7, '.') for r in g] for g in BANNER]                  # it streams forward, clear of the helmet
# Standing still, the lance is planted by the hooves. It is as long as the
# leveled one, but held higher up the shaft: carried at the hip, its tip
# reached up behind the health bar on the fight screen.
PLANTED = LANCE[:6] + LANCE[6:21] + LANCE[30:31] + LANCE[21:30] + LANCE[31:]
def lancer_layers(t, w):
    n, m = tier_bits(t, w); lance = bright(PLANTED[:5])+PLANTED[5:] if m >= 2 else PLANTED
    L = [('tail', TAIL, 30, 40), ('hooves', HOOVES, 34, 50), ('horse', HORSE, 34, 36)]
    if n >= 3: L.append(('horse.horn', HORN, 62, 31))
    L += [('body', BODY[:6], 42, 34), ('leg', LA_LEG, 47, 40), ('plume', recolor(PLUME[0], 'abcdD', 'sttux'), 38, 21)]
    if n >= 4: L.append(('helm.wing', WING, 42, 24))
    if n >= 1: L.append(('body.spike', SPIKE, 41, 32))
    L += [('helm', HELM, 44, 25), ('banner', BANNER[0], 58, 25), ('lance', lance, 55, 19)]
    if m >= 3: L += [('lance.shard', SHARD, x, 34) for x in (54, 58)]
    L.append(('hand', ['45', '34'], 55, 38)); return L
lancer = Hero('Lancer', BASE, lancer_layers, ('horse', 'body', 'leg', 'plume', 'helm', 'banner', 'lance', 'hand'), ('lance',))
lancer.tint = knight.tint
lancer_idle = breathe(lancer, lambda k: {'plume': recolor(PLUME[k//3], 'abcdD', 'sttux'), 'banner': BANNER[k//3]})
def lancer_attack(t='common'):
    m = TIERS.index(t); level = turn((bright(LANCE[:5])+LANCE[5:]) if m >= 2 else LANCE, 1)
    P = lambda over=None, gallop=True, **k: lancer.pose(t, over=over, sw=dict({'lance': level, 'lance.shard': ['.'], 'plume': recolor(PLUME[1], 'abcdD', 'sttux')}, **({'hooves': GALLOP} if gallop else {})), hide=('banner',), **k)
    couch = {'lance': (-5, 20), 'hand': (0, 1)}; run = dict(couch, helm=(1, 1), body=(1, 0), tail=(-1, -2))
    dust = lambda f, x: grit(f, x, 55, 1, 12, 18, x, 'TST4')
    return [P(gallop=False, dx=-3, mv=couch), P(lambda f: dust(f, 30), dx=-5, dy=-1, mv=run), P(lambda f: dust(f, 34), dx=4, dy=-1, mv=run),
            P(lambda f: (dust(f, 38), grit(f, 89, 41, 1, 13, 34, 6, 'yFf6'), arc(f, 78, 41, 14, 15, -70, 70, .5, m >= 2)), dx=10, mv=run),
            P(lambda f: (dust(f, 40), grit(f, 90, 42, 4, 14, 20, 7, 'FfTe')), dx=9, mv=run), P(gallop=False, dx=3, mv=couch)]

# ================================================================ ARCHER
AR_HOOD = grid('''
...stt....
..sttuu...
.sttuuux..
sstuuuuxx.
sstqqhhux.
ssqVKhVKk.
.sqQKkkK..
..s.QKQ...
''')
FEATHER = grid('''
w....
wh...
.wh..
.whw.
..wh.
...w.
''')
AR_BODY = grid('''
..MnN.nN..
.sMnNnNNx.
.stMn9NNx.
..tMnNn...
..789990..
..stuuux..
.sst.tuxu.
.ss...t.u.
''')
def bow(pull=0, tips='9'):
    """35 pixels of yew. pull draws the string back toward the archer."""
    rows = []
    for j in range(35):
        u = (j-17)/17; x = pull+round(6*(1-u*u)**.8); r = ['.']*(pull+9)
        s = round(pull*abs(u)); r[s] = 'h'                               # the string
        for k, c in enumerate('Nn' if 3 < j < 31 else tips*2): r[x+k] = c
        if 14 <= j <= 19: r[x:x+3] = '8M8' if j in (14, 19) else 'mMn'   # the wrapped grip
        rows.append(''.join(r))
    return rows
ARROW = ['w..............5.', 'hNnNnNnNnNnNnN456', 'w..............4.']
def archer_layers(t, w):
    n, m = tier_bits(t, w)
    L = [('cape', recolor(CAPE[0], 'abcd', 'sstu'), 39, 45), ('quiver', QUIVER, 40, 42), ('legs', LEAN, 46, 52), ('body', AR_BODY, 45, 45)]
    if n >= 1: L.append(('body.spike', SPIKE, 43, 43))
    if n >= 4: L.append(('hood.wing', WING, 42, 34))
    L += [('feather', FEATHER, 43, 31), ('hood', AR_HOOD, 45, 37)]
    if n >= 3: L.append(('hood.crown', CIRCLET, 47, 36))
    L.append(('scarf', SCARF[0][:4], 41, 44))
    L.append(('bow', bow(0, 'F' if m >= 2 else '9'), 57, 22))
    if m >= 3: L += [('bow.shard', SHARD, 64, 32), ('bow.shard', SHARD[::-1], 64, 43)]
    L.append(('hand', HAND, 62, 38)); return L
archer = Hero('Archer', dict(BASE, **{'h':'b8965a','H':'7a5c34','V':'6cb4d8','s':'141f18','t':'26382a','u':'425a3e','x':'6c8458'}), archer_layers, ('cape', 'quiver', 'body', 'feather', 'hood', 'scarf', 'bow', 'hand'), ('bow',))
archer_idle = breathe(archer, lambda k: {'cape': recolor(CAPE[k//3], 'abcd', 'sstu'), 'scarf': SCARF[k//3][:4]})
def archer_attack(t='common'):
    tip = 'F' if TIERS.index(t) >= 2 else '9'
    def P(pull=0, over=None, arrow=False, **k):
        def o(f):
            if arrow:
                f.part(ARROW, 59-pull+k.get('dx', 0), 38+k.get('dy', 0)); f.part(['Kk'], 58-pull+k.get('dx', 0), 39+k.get('dy', 0))
            if over: over(f)
        return archer.pose(t, over=o, sw={'bow': bow(pull, tip)}, mv={'bow': (-pull, 0)}, **k)
    glow = lambda f: grit(f, 73, 39, 1, 5, 10, 3, 'yF')
    # The game launches its own arrow 0.35 s in, so the string snaps between frames 3 and 4.
    return [P(2, arrow=True), P(5, arrow=True, dx=-1), P(8, arrow=True, dx=-1), P(9, glow, arrow=True, dx=-2), P(0, lambda f: grit(f, 74, 39, 1, 8, 12, 5, 'yF6'), dx=-3), P(0, dx=-3), P(0, dx=-2), P(0, dx=-1), P(0)]

# ================================================================ PRIEST
MITRE = grid('''
....45....
...3455...
..334955..
..3499955.
.23349455.
.23349455.
.78899990.
''')
PR_FACE = grid('''
HhhqqqkqQ
HhqVqKVKk
HhQKKkkKk
HhhQKkkK.
.Hh.QKQ..
.Hh......
..H......
''')
PR_ROBE = grid('''
...2344543..
..12tu44ux4.
..12tu34ux4.
..12tu34ux5.
..78tu99ux0.
..12tu34ux4.
..12tu34ux44
.112tu34ux45
.112tu34ux45
.1229u3499x5
112333343445
.17889789987
.1.12.1.23.3
''')
CROOK = grid('\n'.join(['..890..', '.8...9.', '.7...9.', '.....9.', '....98.', '...M7..'] + ['..nM...', '..nM...', '..Mn...']*7))
BOOK = [grid('''
.jji.jji
jiijjiij
jjiijjii
bb9bb9cc
'''), grid('''
.iij.jij
jjiijiij
jiijjjii
bb9bb9cc
''')]
def priest_layers(t, w):
    n, m = tier_bits(t, w)
    L = [('robe', PR_ROBE, 43, 44)]
    if n >= 2: L.append(('robe.shoulder', SHOULDER, 44, 43))
    if n >= 4: L.append(('mitre.wing', WING, 42, 33))
    L += [('face', PR_FACE, 45, 38), ('mitre', MITRE, 44, 31)]
    if n >= 3: L.append(('mitre.crown', CIRCLET, 46, 35))
    L.append(('staff', CROOK, 57, 30))
    if m >= 1: L.append(('staff.gem', SHARD, 59, 32))
    if m >= 3: L.append(('staff.prongs', PRONGS, 56, 27))
    L += [('book', BOOK[0], 34, 44), ('sleeve', SLEEVE, 53, 46), ('hand', HAND, 58, 49)]; return L
priest = Hero('Priest', dict(BASE, **{'1':'2c2a30','2':'565058','3':'8a8078','4':'b4aa98','5':'d8d0bc','6':'f0ead8','h':'a0502c','H':'5c2814','V':'6cb4d8',
     't':'20344c','u':'34587a','x':'5c84a0','I':'5c5450','i':'9c9284','j':'d8d0bc'}), priest_layers, ('mitre', 'face', 'sleeve', 'hand', 'staff'), ('staff', 'book'))
priest.tint = {'common': templar.tint['common']}
def priest_idle(t='common'):
    # The book hovers, so it rises while the priest settles.
    return [priest.pose(t, bob=b, mv={'book': (0, -b)}, sw={'book': BOOK[k//3]}, over=embers(t, k, 51)) for k, b in enumerate(BREATH)]
def priest_attack(t='common'):
    up = {'staff': (0, -6), 'hand': (0, -5), 'sleeve': (0, -3), 'book': (-1, -4)}; out = {'staff': (4, 0), 'hand': (4, 0), 'sleeve': (3, 0), 'book': (-1, -3), 'mitre': (1, 1), 'face': (1, 0)}
    P = lambda over=None, k=0, **a: priest.pose(t, over=over, sw={'book': BOOK[k % 2]}, **a)
    return [P(lambda f: grit(f, 38, 40, 2, 7, 8, 1)), P(lambda f: (grit(f, 60, 26, 2, 9, 14, 2), grit(f, 37, 38, 2, 8, 8, 3)), 1, mv=up, dy=0), P(lambda f: (grit(f, 62, 26, 1, 7, 10, 4), shaft(f, 87, 2, 3)), mv=up),
            P(lambda f: (shaft(f, 87, 8, 5), grit(f, 87, 46, 8, 15, 18, 5)), 1, mv=out), P(lambda f: (shaft(f, 87, 6, 6), grit(f, 87, 42, 7, 16, 18, 6)), mv=out),
            P(lambda f: (shaft(f, 87, 4, 7), grit(f, 87, 36, 4, 16, 16, 7, 'Ffe')), 1, mv=out), P(lambda f: grit(f, 87, 32, 2, 16, 12, 8, 'Ffe'), mv=out), P(lambda f: grit(f, 87, 26, 2, 14, 7, 9, 'fe'), 1), P()]

