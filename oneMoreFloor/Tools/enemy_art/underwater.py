"""
The drowned temple: Reef Crab, Tidefolk, Gloom Jelly, Anchor Shark.
Run: python3 underwater.py
"""
import math
from kit import *

FISH  = dict(COMMON, **{'1':'2a6460','2':'3f9484','3':'6cc4a0','4':'b4ecba',
              'c':'9c3b2c','C':'d9714a','y':'f2cf5b'})
CRAB  = dict(COMMON, **{'1':'5b1e1a','2':'8c2f20','3':'b84a2b','4':'d9774a','5':'f0b182','y':'f2cf5b'})
JELLY = dict(COMMON, **{'1':'43295a','2':'6d437f','3':'9a63a4','4':'c78fc4','5':'efd0e4','y':'f2cf5b','z':'f7e58a'})
SHARK = dict(COMMON, **{'1':'2b3947','2':'425566','3':'5f7688','4':'8ba3b2','r':'c01818'})

# ================================================================ Tidefolk
# The orc's body plan: big head, tiny body, one weapon.
FISH_HEAD = grid('''
....cCC....
...cCcCCc..
..233344443
.2333444444
c223oy344oy
Cc22oo333oo
cC122333333
.c12oooooo3
...11bbbbb.
''')
FISH_BODY = grid('''
.23bbb3.
32o3bbo3
21o2BBo2
.322.223
.33...33
''')
TRIDENT = grid('''
s.s.s
s.s.s
S.s.S
dSSSd
..H..
''') + ['..h..', '..H..']*5

def fish(bob=0, dx=0, tri=None, shut=False, hand=None):
    head = [r.replace('y','o') for r in FISH_HEAD] if shut else FISH_HEAD
    f = Frame(FISH)
    f.part(FISH_BODY, 47+dx, 52)
    f.part(head, 45+dx, 43+bob)
    g, x, y = tri or (TRIDENT, 57, 41+bob)
    f.part(g, x+dx, y)
    if hand: f.arm((54+dx, 51), (hand[0]+dx, hand[1]), '32')               # arm raised for a swing
    else: f.part(['3','2'], (57 if tri else 58)+dx, 53+bob if not tri else 53)   # the gripping hand
    return f

def make_fish():
    n = 'Tidefolk'; lance = turn(TRIDENT)
    save(n, 'Idle', [fish(b).image() for b in BOB])
    save(n, 'Attack01', [
        fish(0).image(),
        fish(0, -2, (lance, 48, 52)).image(),
        fish(-1, -4, (lance, 45, 52)).image(),
        fish(0, 3, (lance, 57, 51)).part(['FFFffffffff','..FFFFffffffff'], 62, 50, False).part(['..FFffffffff','FFFFffffff'], 63, 54, False).image(),
        fish(0, 3, (lance, 57, 51)).part(['....FF.fff'], 64, 50, False).part(['...F.fff'], 65, 55, False).image(),
        fish(0, 1, (lance, 54, 51)).image()])
    # Second attack: the trident comes over the top and down.
    save(n, 'Attack02', [
        fish().image(), fish(-1, -1, (TRIDENT, 56, 35), hand=(58, 45)).image(), fish(-1, -3, (turn(TRIDENT, 3), 46, 35), hand=(57, 37)).image(),
        fish(0, 2, (lance, 57, 52)).swoosh(56, 50, 20, 18, -95, 20, .4).image(),
        fish(0, 2, (lance, 57, 52)).swoosh(56, 50, 20, 18, -20, 20, .28).image(),
        fish(0, 1, (lance, 54, 52)).image()])
    save(n, 'Hurt', hurt(fish(0, 0, None, True).image()))
    shut = [r.replace('y','o') for r in FISH_HEAD]
    save(n, 'Death', [
        fish().image(),
        fish(1, -2, (TRIDENT, 60, 41), True).image(),
        Frame(FISH).part(turn(FISH_BODY,3), 52, 47).part(turn(shut,3), 43, 43).part(lance, 55, 52).image(),
        Frame(FISH).part(turn(FISH_BODY,3), 52, 49).part(turn(shut,3), 43, 46).part(lance, 60, 52).image()])

# ================================================================ Reef Crab
# The slime's slot: low, wide and slightly silly.
# Spiked shell, scowling eyes sunk under a heavy brow, and a mouth of fangs.
CRAB_BODY = grid('''
..5..5..5..5..
.445444544443.
34444444444332
33oo333333oo32
23yyoo33ooyy22
22oyo2222oyo21
122wowowow2211
.112o2o2o2111.
''')
LEGS = [grid('''
3..3....3..3
2.2......2.2
2.2......2.2
'''), grid('''
3..3....3..3
2..2....2..2
.2.2....2.2.
''')]
# The big claw: two hooked prongs with a clear gap, so it reads as a pincer.
CLAW = grid('''
..4.....5..
.44.....54.
445.....454
44.......44
344.5...344
3444...4443
.344444443.
..2333332..
''')
PINCH = grid('''
...44.55...
..444.4544.
.4444.44444
34445.54444
34444.44443
.344444443.
..2333332..
''')
SMALL = grid('''
4.4
344
233
''')
def crab(bob=0, dx=0, claw=(CLAW, 0, 0), leg=0, shut=False):
    f = Frame(CRAB); y = 46+bob
    body = [r.replace('y','o') for r in CRAB_BODY] if shut else CRAB_BODY
    f.part(LEGS[leg], 44+dx, 54+min(0, bob+1))
    f.part(SMALL, 39+dx, 48+bob)
    f.part(body, 43+dx, y)
    g, cx, cy = claw
    # A stubby arm walks from the shell to wherever the claw is.
    f.arm((55+dx, 49+bob), (59+dx+cx, 48+bob+cy), '32')
    f.part(g, 56+dx+cx, 43+bob+cy)
    return f

def make_crab():
    n = 'Reef Crab'
    save(n, 'Idle', [crab(b, leg=l).image() for b, l in zip(BOB, [0,0,1,1,0,0])])
    save(n, 'Attack01', [
        crab().image(),
        crab(0, -1, (CLAW, -2, -6)).image(),
        crab(-1, -3, (CLAW, -4, -8), 1).image(),
        crab(0, 3, (PINCH, 3, 5), 1).swoosh(60, 46, 18, 16, -80, 35, .42).image(),
        crab(0, 3, (PINCH, 3, 5)).swoosh(60, 46, 18, 16, -5, 35, .3).image(),
        crab(0, 1, (CLAW, 1, 2)).image()])
    # Second attack: a scuttling lunge that ends in two quick snaps.
    save(n, 'Attack02', [
        crab(0, -2, leg=1).image(), crab(1, -4, (CLAW, -2, 2)).image(),
        crab(0, 4, (CLAW, 3, 1), 1).image(), crab(0, 7, (PINCH, 4, 2)).part(SNAP, 77, 41, False).image(),
        crab(0, 6, (CLAW, 3, 1), 1).image(), crab(0, 7, (PINCH, 4, 2)).part(SNAP, 77, 41, False).image(),
        crab(0, 2, leg=1).image()])
    save(n, 'Hurt', hurt(crab(shut=True).image()))
    belly = [r.replace('y','2').replace('o','2').replace('w','b').replace('5','4') for r in CRAB_BODY][::-1]
    save(n, 'Death', [
        crab().image(),
        crab(-2, -1, (CLAW, 1, -2), 1, True).image(),
        Frame(CRAB).part(LEGS[1][::-1], 44, 41).part(belly, 43, 44).part(PINCH[::-1], 58, 45).part(SMALL[::-1], 39, 45).image(),
        Frame(CRAB).part(LEGS[0][::-1], 44, 46).part(belly, 43, 49).part(PINCH[::-1], 59, 50).part(SMALL[::-1], 38, 54).image()])

SNAP = grid('''
f....
.f..f
...f.
.....
fff.f
.....
...f.
.f..f
f....
''')

# ================================================================ Gloom Jelly
# The one that floats. It never touches the floor until it dies.
BELL = grid('''
....45554....
..455544443..
.45544444433.
.45444444333.
4444oy44oy332
3444oo44oo322
3333333333221
.2.22.22.22..
''')
SQUASH = grid('''
...4555544...
.455554444433.
4554444444333.
4444oy44oy3322
3444oo44oo3322
3333333333221.
.2.22.22.22...
''')
def jelly(t=0, bob=0, dx=0, bell=BELL, length=6, shut=False, lean=0):
    f = Frame(JELLY); y = 40+bob
    if shut: bell = [r.replace('y','o') for r in bell]
    # Tentacles are a slow travelling sine wave. They sway together, with clear
    # gaps between them, because crossing strands turn to mud at this size.
    for k, x in enumerate((1, 5, 9)):
        n = length + (k == 1)
        rows = []
        for j in range(n):
            off = 6 + round(math.sin(t*math.pi/3 - j*.7)) + round(lean*j/n)
            shade = '4' if j < 2 else '3' if j < n-1 else '2'
            rows.append('.'*off + shade*(2 if j < 3 else 1))
        f.part(rows, 44+dx+x-6, y+len(bell)-1)
    f.part(bell, 44+dx, y)
    return f

SPLAT = grid('''
f...F...................F...f
.ff..ff...............ff..ff.
...ffffff.f.......f.ffffff...
''')
BOLT = [grid('''
.zz.......zz.
zzwzz..zzzwwz
...zzzzwzz.zz
.....zzz.....
'''), grid('''
zz...zz......
.zwzzwzzz..zz
..zzz...zzwz.
''')]
def make_jelly():
    n = 'Gloom Jelly'
    save(n, 'Idle', [jelly(i, b, bell=SQUASH if i in (0, 5) else BELL).image() for i, b in enumerate([1, 0, -1, -2, -1, 0])])
    save(n, 'Attack01', [
        jelly(0).image(),
        jelly(1, 2, -2, SQUASH, 4).image(),
        jelly(2, 3, -3, SQUASH, 3).image(),
        jelly(3, -1, 3, lean=5).part(BOLT[0], 60, 47).part(BOLT[1], 59, 52).image(),
        jelly(4, -1, 3, lean=5).part(BOLT[1], 61, 46).part(BOLT[0], 59, 51).image(),
        jelly(5, 0, 1, lean=2).image()])
    save(n, 'Hurt', hurt(jelly(0, shut=True).image()))
    # Second attack: it rises, then drops its whole bell on the hero.
    save(n, 'Attack02', [
        jelly(0).image(), jelly(1, -3, 0, BELL, 7).image(), jelly(2, -8, 4, BELL, 7).image(), jelly(3, -9, 9, SQUASH, 5).image(),
        jelly(3, 5, 12, SQUASH, 3).part(SPLAT, 50, 54, False).image(), jelly(4, 3, 10, SQUASH, 4).part(SPLAT[:1], 50, 55, False).image(),
        jelly(5, 0, 4).image()])
    puddle = grid('''
....4554.....
.445544443...
344oo44oo3322.
23333333322221
''')
    save(n, 'Death', [
        jelly(0).image(),
        jelly(1, 3, 0, SQUASH, 4, True).image(),
        jelly(2, 8, 0, SQUASH, 2, True).image(),
        Frame(JELLY).part(['3.33..2.33','.2..22..2.'], 49, 55).part(puddle, 43, 52).image()])

# ================================================================ Anchor Shark
# Elite Orc size: the zone's heavy, and a candidate for its boss.
SHARK_HEAD = grid('''
....23........
...233........
..2233........
..22333444....
.2233344444...
.22333ro344444
1o2o33oo333332
1o2o222222oo..
112oowowowow..
.111bbbwbwb...
''')
SHARK_BODY = grid('''
..2333333322..
.223bwwwwb322.
.22obwwwwbo22.
.22obbwwbbo22.
.12oHhhyhHo21.
..o222222222o.
...222..222...
...33....33...
''')
CHOMP = grid('''
f..f..f
ff.ff.f
.f..f..
.......
.......
.......
.f..f..
ff.ff.f
f..f..f
''')
ANCHOR = grid('''
....sss....
..ssSSSss..
.sSSdSdSSs.
sSd.dSd.dSs
SSd..S..dSS
.d...S...d.
.....d.....
.....h.....
.....H.....
.....h.....
...dSSSd...
.....S.....
....S.S....
.....S.....
''')
SHARK['y'] = 'd9a441'
def shark(bob=0, dx=0, anc=None, shut=False, hand=(61, 49), behind=False):
    f = Frame(SHARK)
    head = [r.replace('r','o') for r in SHARK_HEAD] if shut else SHARK_HEAD
    g, x, y = anc or (ANCHOR, 57, 41+bob)
    if behind: f.part(turn(ANCHOR, 3), 32+dx, 45)     # dragged along while he bites
    f.part(SHARK_BODY, 43+dx, 49)
    # The arm runs from the shoulder to the hand, wherever the anchor has gone.
    bx, by = hand[0]+dx, hand[1] + (0 if anc else bob)
    shoulder = (54+dx, 50)
    if behind:
        f.part(head, 43+dx, 40+bob)
        return f.part(['33','32','2.'], 55+dx, 51)
    raised = by < 42
    if raised: f.arm(shoulder, (bx, by), '32')
    f.part(head, 43+dx, 40+bob)
    f.part(g, x+dx, y)
    if not raised: f.arm(shoulder, (bx, by), '32')
    else: f.part(['33','22'], bx, by)
    f.part(['3','3','2'], 42+dx, 51)
    return f

def make_shark():
    n = 'Anchor Shark'; back, front = turn(ANCHOR, 3), turn(ANCHOR, 1)
    save(n, 'Idle', [shark(b).image() for b in BOB])
    save(n, 'Attack01', [
        shark(0).image(),
        shark(-1, -1, (ANCHOR, 56, 33), hand=(60, 42)).image(),
        shark(-1, -3, (back, 43, 29), hand=(53, 34)).image(),
        shark(0, 3, (front, 57, 46), hand=(60, 51)).swoosh(55, 48, 24, 24, -95, 25, .4).image(),
        shark(0, 3, (front, 57, 46), hand=(60, 51)).swoosh(55, 48, 24, 24, -15, 25, .28).image(),
        shark(0, 3, (front, 57, 46), hand=(60, 51)).image(),
        shark(0, 1).image()])
    # Second attack: he forgets the anchor and just bites.
    open_jaw = SHARK_HEAD[:7] + ['1o2o2rrrrrr...', '112orrrrrr....', '.111bwowowow..', '..11bbbbbbb...']
    def bite(bob, dx, jaw=False):
        global SHARK_HEAD
        keep = SHARK_HEAD
        if jaw: SHARK_HEAD = open_jaw
        try: return shark(bob, dx, behind=True)
        finally: SHARK_HEAD = keep
    save(n, 'Attack02', [
        shark().image(), bite(0, -3, True).image(), bite(-1, -5, True).image(), bite(0, 7, True).image(),
        bite(1, 9).part(CHOMP, 68, 42, False).image(), bite(1, 9).part(CHOMP, 69, 42, False).image(), shark(0, 4).image()])
    save(n, 'Hurt', hurt(shark(0, 0, None, True).image()))
    shut = [r.replace('r','o') for r in SHARK_HEAD]
    save(n, 'Death', [
        shark(0).image(),
        shark(1, -2, (ANCHOR, 61, 42), True, (59, 52)).image(),
        Frame(SHARK).part(turn(SHARK_BODY,3), 52, 43).part(turn(shut,3), 42, 42).part(front, 62, 46).image(),
        Frame(SHARK).part(turn(SHARK_BODY,3), 52, 43).part(turn(shut,3), 42, 43).part(front, 64, 46).image()])

if __name__ == '__main__':
    make_fish(); make_crab(); make_jelly(); make_shark()
