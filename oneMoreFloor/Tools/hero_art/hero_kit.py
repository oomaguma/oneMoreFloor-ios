"""
The toolbox behind the eight heroes: gear colors, the poser and the effects.

Each hero is a stack of parts typed out one letter per pixel (see knight.py,
wizard.py and party.py). A pose nudges or swaps parts, so an attack is a short
list of poses. A gear tier is a palette swap plus a few extra parts, which is
why a new tier never means redrawing every animation.

Frame, the outline and the red hurt flash come from Tools/enemy_art/kit.py, so
heroes and enemies are built the same way: 100x100 cells, facing right, feet on
row 56.
"""
import math, os, random, sys
sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../enemy_art'))
from PIL import Image
from kit import Frame, grid, rgb, turn, flash, shift, FLOOR

# ---------------------------------------------------------------- gear tiers
# The order matches ItemRarity in Equipment.swift. Each tier recolors the trim
# (7 8 9 0) and the magic (e f F y), from shadow to highlight.
TIERS = ['common', 'uncommon', 'rare', 'epic', 'legendary']
TRIM = dict(
    common   ={'7':'3a2618','8':'6b4a26','9':'9c7438','0':'cdae6c'},   # tarnished brass
    uncommon ={'7':'1c3028','8':'35604a','9':'5c9070','0':'a0c4a0'},   # verdigris
    rare     ={'7':'16283f','8':'2c5278','9':'5488b0','0':'a8d0e0'},   # cold steel
    epic     ={'7':'261438','8':'4e2a6c','9':'8250a0','0':'c49ad4'},   # amethyst
    legendary={'7':'4a2a10','8':'8c5c1c','9':'cc9638','0':'f4dc94'})   # old gold
MAGIC = dict(
    common   ={'e':'5a1a14','f':'a83a1a','F':'e07a2c','y':'f8cf7a'},
    uncommon ={'e':'1c3a20','f':'3c7838','F':'80b050','y':'d8e8a0'},
    rare     ={'e':'14305c','f':'2a68a8','F':'64aad8','y':'d8f0f4'},
    epic     ={'e':'34104c','f':'6e2c94','F':'b060c8','y':'ecc8ec'},
    legendary={'e':'6a2010','f':'c8581c','F':'f0a83c','y':'fff0c0'})
SMOKE = {'S':'2b2528','T':'3d3536','o':'1f1a1a'}

def wear(name, g):
    """Knock a scattering of pixels one shade darker. Seeded by the part's name,
    so the scuffs stay put from frame to frame instead of shimmering."""
    rnd = random.Random(name); down = {'3':'2','4':'3','5':'4','6':'5','c':'b','d':'c','b':'a','9':'8'}
    return [''.join(down[c] if c in down and rnd.random() < .13 else c for c in r) for r in g]

# ---------------------------------------------------------------- the poser
class Hero:
    """layers(armor tier, weapon tier) lists (name, grid, x, y) back to front.
    bob: the parts that breathe. weapon: the parts that wear the weapon's tier.

    build.py draws armor and weapon as separate layers, so the game can mix any
    two tiers. It does that with the two switches below; the drawing code only
    ever talks about one tier."""
    armor_tier = None          # set: dress everyone in this armor, whatever the pose asks for
    body_only  = False         # True: leave out weapons, spells and swings

    def __init__(s, name, pal, layers, bob, weapon): s.name, s.pal, s.layers, s.bob, s.weapon = name, pal, layers, bob, weapon
    def pose(s, tier='common', bob=0, dx=0, dy=0, mv={}, sw={}, hide=(), under=None, over=None):
        weapon, armor = tier, Hero.armor_tier or tier
        colors = lambda t: {**s.pal, **TRIM[t], **MAGIC[t], **getattr(s, 'tint', {}).get(t, {})}
        armor_pal, weapon_pal = colors(armor), colors(weapon)
        f = Frame(weapon_pal)
        if under and not Hero.body_only: under(f)
        for n, g, x, y in s.layers(armor, weapon):
            key = n.split('.')[0]                 # "staff.gem" moves with "staff"
            if key in hide or (Hero.body_only and key in s.weapon): continue
            f.pal = weapon_pal if key in s.weapon else armor_pal
            mx, my = mv.get(key, (0, 0))
            # A swapped-in part gets the same scuffs as the one it replaces.
            f.part(wear(n, g) if n not in sw else sw[n], x+dx+mx, y+dy+my+(bob if key in s.bob else 0))
        f.pal = weapon_pal                        # spells and swings match the weapon
        if over and not Hero.body_only: over(f)
        return f.image()

BREATH = [0, 0, 1, 1, 1, 0]                       # settle one pixel, rise again

def tier_bits(t, w): return TIERS.index(t), TIERS.index(w)
def breathe(hero, swaps=lambda k: {}, cx=51):
    """Every idle is the same quiet breath: settle a pixel, rise again."""
    def idle(t='common'):
        return [hero.pose(t, bob=b, sw=swaps(k), over=embers(t, k, cx)) for k, b in enumerate(BREATH)]
    return idle
# ---------------------------------------------------------------- effects
def fire(f, cx, cy, r, seed, trail=0):
    """Ragged fire: torn tongues reaching up (or back, with a trail), smoke at the rim."""
    rnd = random.Random(seed); n = 22; tongue = [rnd.uniform(.5, 1.2) for _ in range(n)]
    for y in range(int(cy-r*1.7), int(cy+r*1.2)+1):
        for x in range(int(cx-r*1.2-trail), min(100, int(cx+r*1.2)+1)):
            dx, dy = x-cx, y-cy
            if trail and dx < 0: dx *= r/(r+trail)
            if not trail and dy < 0: dy *= .72
            a = (math.atan2(dy, dx)/(2*math.pi) % 1)*n; i = int(a)
            d = math.hypot(dx, dy)/(r*(tongue[i % n]*(1-a+i)+tongue[(i+1) % n]*(a-i)))
            d += ((x*7+y*13+seed*5) % 5-2)*.045                     # breaks up the clean bands
            if d > 1.12 or y > FLOOR+1: continue
            f.px[(x, y)] = rgb(f.pal['y' if d < .26 else 'F' if d < .5 else 'f' if d < .76 else 'e' if d < .96 else 'S'])

def grit(f, cx, cy, r0, r1, n, seed, letters='yFf'):
    """Flying sparks and debris: short, uneven, never a neat ring."""
    rnd = random.Random(seed)
    for _ in range(n):
        a, d = rnd.uniform(0, 2*math.pi), rnd.uniform(r0, r1); c = rnd.choice(letters)
        for q in range(rnd.choice((1, 1, 2, 3))):
            x, y = round(cx+(d+q)*math.cos(a)), round(cy+(d+q)*math.sin(a))
            if y <= FLOOR+1: f.px[(x, y)] = rgb(f.pal[c])

def embers(t, k, cx):
    """Epic and up: a few embers lift off the hero. This replaces the halo and the orbiting stars."""
    n = {'epic': 3, 'legendary': 6}.get(t, 0)
    def draw(f):
        for i in range(n):
            up = (k*2+i*5) % 12
            f.px[(cx-10+(i*9) % 23+(up//4) % 2, 50-i*3 % 10-up*2)] = rgb(f.pal['F' if up < 5 else 'f' if up < 9 else 'e'])
    return draw

def arc(f, cx, cy, rx, ry, a0, a1, thick, hot=False, flip=1):
    """A thin steel slash; it takes the gear's color from Rare up."""
    for y in range(100):
        for x in range(100):
            dx, dy = (x-cx)/rx, (y-cy)/ry*flip; r, a = math.hypot(dx, dy), math.degrees(math.atan2(dy, dx)); q = (a-a0)/(a1-a0)
            if 0 <= q <= 1 and y <= FLOOR+1 and 1-thick*q*(1.15-q) < r <= 1:
                f.px[(x, y)] = rgb(f.pal[('y' if r > .94 else 'F' if r > .86 else 'f') if hot else ('6' if r > .94 else '5' if r > .87 else '4')])
def crack(f, x0, x1, seed):
    """The ground splits and throws up stones."""
    rnd = random.Random(seed); y = FLOOR
    for x in range(x0, min(100, x1)):
        y = max(FLOOR-1, min(FLOOR+2, y+rnd.choice((-1, 0, 0, 1)))); f.px[(x, y)] = rgb(f.pal['F' if rnd.random() < .5 else 'f']); f.px[(x, y+1)] = rgb(f.pal['S'])
    for _ in range(16):
        x, h = rnd.randrange(x0, min(99, x1)), rnd.randrange(2, 15)
        for a, b in ((0, 0), (1, 0), (0, 1)): f.px[(x+a, FLOOR-h+b)] = rgb(f.pal[rnd.choice('TT43')])
def shaft(f, cx, w, seed, top=8):
    """A shaft of cold light: uneven edges, dust in it, never a clean tube."""
    rnd = random.Random(seed); e = [rnd.randint(-1, 1) for _ in range(40)]
    for y in range(top, FLOOR+2):
        for x in range(cx-w-1, cx+w+2):
            q = abs(x-cx)/w; fade = (y-top)/12
            if x > 99 or abs(x-cx) > w+e[y//2 % 40]*.8 or rnd.random() > fade+.15: continue
            q += .1*((y*3+x+seed) % 3-1)
            c = 'y' if q < .25 else 'F' if q < .55 else 'f' if q < .8 or (x+y) % 2 else None
            if c: f.px[(x, y)] = rgb(f.pal[c])

# ---------------------------------------------------------------- parts several heroes share
SPIKE = grid('''
.0...
.99..
78990
''')
WING = grid('''
0....
99.0.
78990
.7889
''')
HORN = grid('''
...0
..99
.89.
788.
77..
''')
SHARD = grid('''
.y.
.F.
fFe
fFe
''')
LEGS = grid('''
..234.345...
..123.234...
..234.345...
.1223.2344..
''')
CIRCLET = grid('''
...0...
.9.9.9.
8989898
''')
SHOULDER = grid('''
.899..990.
78889.8998
7........8
''')
PRONGS = grid('''
0.......0
9.......9
89.....98
.8.....8.
''')
HAND = grid('''
Kk
QK
''')
CAPE = [grid('''
....abc
...abbc
...abcb
..aabcd
..abbcb
..aabbc
.aabbcb
.aabcbb
.a.abcb
a..a.bb
.....a.
'''), grid('''
....abc
...abbc
...abcb
..aabcd
..abbcb
.aaabbc
.aabbcb
aa.bcbb
a..abcb
...a.bb
....a..
''')]

def recolor(g, a, b): return [r.translate(str.maketrans(a, b)) for r in g]

