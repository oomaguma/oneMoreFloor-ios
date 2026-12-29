"""
Everything the heroes do besides their idle and their first attack: the other
attacks, getting hurt, blocking, healing and dying.

Whatever the animation, the blow lands on its fourth frame. The game shows the
damage 0.3 seconds in, and attacks play at a tenth of a second per frame.
"""
from party import *
from knight import knight_idle, knight_attack, knight_block, edge, SWORD, FLAT
from wizard import wizard, wizard_idle, wizard_attack, FLAME
from knight import K as KPAL
flip = lambda g: [r.ljust(max(map(len, g)), '.')[::-1] for r in g]
hot = lambda t: TIERS.index(t) >= 2                       # Rare and up: blades and slashes glow

# ================================================================ getting hurt
def hurt(hero, frames=4, **k):
    """Knocked back two pixels with the pack's red flash, then a breath."""
    def go(t='common'):
        a = hero.pose(t, dx=-2, **k)
        return [a, flash(a.copy(), 1), flash(a.copy(), 2), a] + [hero.pose(t, dx=-1, **k)]*(frames-4)
    return go

# ================================================================ dying
def clip(im):
    """Cuts off whatever sank below the floor."""
    o = Image.new('RGBA', im.size); o.paste(im.crop((0, 0, 100, FLOOR+1))); return o
def laid(im, x, turns=Image.ROTATE_90):
    """The picture turned on its side, resting on the floor, its middle at x."""
    o = Image.new('RGBA', (100, 100)); b = im.getbbox()
    if b:
        p = im.crop(b).transpose(turns); o.paste(p, (max(0, min(100-p.width, x-p.width//2)), FLOOR+1-p.height))
    return o
def death(hero, feet=(), body_x=46, weapon_x=74, sink=5, loose=('hand', 'sleeve'), drop={}, beside=None):
    """Hit, buckle, fall, lie still, with the weapon on the ground beside them.
    loose:  parts left out of the body once it lies down (an arm would stick straight up).
    drop:   pose settings that lay a slanted weapon flat.
    beside: (part, x, turned) for one more thing that lands next to the hero."""
    parts = {n.split('.')[0] for n, *_ in hero.layers('common', 'common')}
    held, body = set(hero.weapon), parts-set(hero.weapon)
    def go(t='common'):
        down = lambda n, dx: {p: (dx, n) for p in parts if p not in feet}
        gear = tuple(held | ({beside[0]} if beside else set()))
        def ground(x):
            im = laid(hero.pose(t, **dict(drop, hide=tuple(body | {beside[0] if beside else ''})+drop.get('hide', ()))), x, Image.ROTATE_270)
            if beside:
                p, at, turned = beside; one = hero.pose(t, hide=tuple(parts-{p})); im.alpha_composite(laid(one, at, Image.ROTATE_270) if turned else laid(one.rotate(90), at, Image.ROTATE_270))
            return im
        buckle = clip(hero.pose(t, dx=-2, mv=down(sink-2, -1)))
        slump = clip(hero.pose(t, dx=-3, mv=down(sink+2, -2), hide=gear)); slump.alpha_composite(ground(weapon_x-2))
        lying = laid(hero.pose(t, hide=gear+loose), body_x); lying.alpha_composite(ground(weapon_x))
        return [flash(hero.pose(t, dx=-2), 1), buckle, slump, lying]
    return go
def lancer_death(t='common'):
    """The horse goes down first and throws its rider over its head."""
    horse, rider = ('tail', 'hooves', 'horse'), ('body', 'leg', 'plume', 'helm', 'hand')
    fold = lambda n: {p: (0, n) for p in horse+rider+('lance', 'banner')}
    fallen = clip(lancer.pose(t, hide=rider+('lance', 'banner', 'hooves'), mv=fold(7)))
    thrown = lancer.pose(t, hide=horse+('lance', 'banner'))
    a = clip(lancer.pose(t, dx=-1, mv=dict(fold(4), hooves=(0, 5)), hide=('banner',)))
    b = clip(lancer.pose(t, hide=('lance', 'banner', 'hooves'), mv=dict(fold(7), helm=(6, 9), plume=(6, 9), body=(4, 7), hand=(4, 7))))
    c = fallen.copy(); c.alpha_composite(laid(thrown, 80, Image.ROTATE_270))
    lance = laid(lancer.pose(t, hide=horse+rider+('banner',)), 60, Image.ROTATE_270)
    b.alpha_composite(lance); lance.alpha_composite(c)
    return [flash(lancer.pose(t, dx=-2), 1), a, b, lance]

# ================================================================ SOLDIER
def soldier_sweep(t='common'):
    """A wide, flat cut, wound up from behind."""
    flat = turn(bright(SO_UP) if hot(t) else SO_UP, 1); back = flip(flat)
    P = lambda over=None, sw={}, **k: soldier.pose(t, over=over, sw=dict({'scarf': SCARF[1]}, **sw), **k)
    wind = {'sword': (-29, 17), 'hilt': (-8, 0), 'hand': (-8, 0), 'helm': (-1, 1)}; cut = {'sword': (3, 16), 'hilt': (1, -2), 'hand': (1, -2), 'helm': (1, 1)}
    return [P(dx=-1, mv=wind, sw={'sword': back}), P(dx=-2, mv=wind, sw={'sword': back}), P(dx=6, mv=wind, sw={'sword': back}),
            P(lambda f: (arc(f, 68, 47, 31, 8, -110, 80, .9, hot(t)), grit(f, 88, 46, 2, 11, 14, 11)), dx=11, mv=cut, sw={'sword': flat}),
            P(lambda f: (arc(f, 68, 47, 31, 8, -30, 80, .25, hot(t)), grit(f, 89, 45, 4, 12, 10, 12, 'FfTS')), dx=11, mv=cut, sw={'sword': flat}), P(dx=4)]
def soldier_double(t='common'):
    """A rising cut, then a leap and the big slam."""
    s = soldier_attack(t); up, flat = [bright(g) if hot(t) else g for g in (SO_UP, SO_DOWN)]
    P = lambda over=None, sw={}, **k: soldier.pose(t, over=over, sw=dict({'scarf': SCARF[1]}, **sw), **k)
    low = {'sword': (-1, 20), 'hilt': (-3, 2), 'hand': (-3, 2), 'helm': (0, 1)}; high = {'sword': (-3, -13), 'hilt': (-3, -14), 'hand': (-3, -13)}
    return [P(dx=-2, mv=low, sw={'sword': flat}), P(dx=-3, mv=low, sw={'sword': flat}), P(dx=8, mv=low, sw={'sword': flat}),
            P(lambda f: (arc(f, 70, 40, 24, 22, -85, 55, .7, hot(t), -1), grit(f, 86, 42, 2, 12, 14, 13)), dx=10, dy=-1, mv=high, sw={'sword': up}),
            P(lambda f: arc(f, 70, 40, 24, 22, 0, 55, .2, hot(t), -1), dx=10, dy=-5, mv=high, sw={'sword': up}), P(dx=11, dy=-6, mv=high, sw={'sword': up}), s[3], s[4], s[5]]

# ================================================================ KNIGHT
def knight_thrust(t='common'):
    """Shield first, a chop over the top, then a thrust from behind it."""
    a = knight_attack(t); P = lambda over=None, sw={}, **k: knight.pose(t, over=over, sw=dict(edge(t), **sw), **k)
    raised = {'sword': (-3, -8), 'shield': (-3, 1)}; level = {'sword': (9, 11), 'shield': (-4, 1)}; blade = [bright([r])[0] for r in FLAT] if hot(t) else FLAT
    jab = lambda f: [f.px.__setitem__((x, y), rgb(f.pal['F' if hot(t) else '5'])) for y, x0, x1 in ((42, 74, 90), (47, 72, 92)) for x in range(x0, x1)]
    return [P(mv=raised), P(dx=-2, mv=raised), P(dx=6, mv=raised), a[4], a[5], P(dx=4, mv={'sword': (-6, 12), 'shield': (0, 0)}, sw={'sword': blade}),
            P(lambda f: (jab(f), grit(f, 92, 45, 1, 9, 14, 21)), dx=13, mv=level, sw={'sword': blade}), P(lambda f: grit(f, 91, 45, 3, 11, 9, 22, 'FfT'), dx=12, mv=level, sw={'sword': blade}), P(dx=6), P(dx=2)]
def knight_slam(t='common'):
    """Leaps and drives the shield's point into the ground."""
    P = lambda over=None, sw={}, **k: knight.pose(t, over=over, sw=dict(edge(t), **dict({'plume': PLUME[1], 'cape': CAPE[1]}, **sw)), **k)
    lift = {'shield': (0, -9), 'cape': (-1, 1)}; plant = {'shield': (5, 0), 'helm': (1, 2), 'plume': (1, 2), 'body': (1, 1), 'sword': (-13, 2)}
    return [P(mv={'shield': (-2, 1), 'helm': (0, 1), 'plume': (0, 1)}), P(dx=2, dy=-5, mv=lift), P(dx=8, dy=-8, mv=lift),
            P(lambda f: (crack(f, 66, 99, 31), grit(f, 82, 50, 3, 17, 30, 32, 'yFfTT')), dx=13, mv=plant), P(lambda f: (crack(f, 62, 99, 33), grit(f, 82, 44, 6, 18, 20, 34, 'FfTS')), dx=13, mv=plant),
            P(lambda f: grit(f, 82, 40, 6, 16, 10, 35, 'fTS'), dx=13, mv=plant), P(dx=12, mv=plant), P(dx=10), P(dx=7), P(dx=4), P(dx=2)]

# ================================================================ KNIGHT TEMPLAR
def templar_swing(t='common'):
    """The hammer comes round from behind like a bell clapper."""
    g = KT_LIT if t != 'common' else HAMMER; flat = turn(g, 1); back = flip(flat)
    P = lambda over=None, sw={}, **k: templar.pose(t, over=over, sw=sw, **k)
    wind = {'hammer': (-31, 11), 'hand': (-9, 0)}; cut = {'hammer': (0, 10), 'hand': (1, 0), 'helm': (1, 1)}
    return [P(mv=wind, sw={'hammer': back}), P(dx=-1, mv=wind, sw={'hammer': back}), P(dx=5, mv=wind, sw={'hammer': back}),
            P(lambda f: (arc(f, 66, 48, 32, 10, -120, 70, .9, hot(t)), grit(f, 88, 46, 2, 13, 24, 41, 'yFf6')), dx=9, mv=cut, sw={'hammer': flat}),
            P(lambda f: (arc(f, 66, 48, 32, 10, -20, 70, .3, hot(t)), grit(f, 88, 45, 5, 14, 14, 42, 'FfT')), dx=9, mv=cut, sw={'hammer': flat}), P(dx=8, mv=cut, sw={'hammer': flat}), P(dx=4), P(dx=2)]
def templar_judgment(t='common'):
    """The hammer goes up, and the light comes down three times."""
    P = lambda over=None, **k: templar.pose(t, over=over, **k); up = {'hammer': (-3, -9), 'hand': (-2, -8)}
    beam = lambda x, w, n: lambda f: (shaft(f, x, w, n), grit(f, x, 46, 4, 13, 12, n), grit(f, 62, 24, 6, 10, 6, n+9))
    return [P(mv={'hammer': (-1, 1), 'hand': (-1, 1)}), P(mv=up), P(lambda f: (grit(f, 62, 24, 5, 11, 12, 51), shaft(f, 84, 1, 52)), mv=up),
            P(beam(84, 6, 53), mv=up), P(beam(84, 3, 54), mv=up), P(beam(92, 6, 55), mv=up), P(beam(92, 3, 56), mv=up), P(beam(78, 5, 57), mv=up), P(beam(78, 2, 58), mv=up), P(mv=up), P()]
def ward(cx, r, hole):
    """A hard, curved wall of light."""
    def draw(f):
        rnd = random.Random(4)
        for y in range(44-r-2, FLOOR+2):
            for x in range(cx+6, 100):
                q = math.hypot((x-cx)/1.15, y-44)/r; a = abs(math.degrees(math.atan2(y-44, x-cx)))
                if a > 62 or rnd.random() < hole: continue
                c = 'y' if .96 < q <= 1 else 'F' if .90 < q <= .96 else 'f' if .84 < q <= .90 and (x+y) % 2 else 'e' if .66 < q <= .84 and (x+y) % 4 == 0 else None
                if c: f.px[(x, y)] = rgb(f.pal[c])
        grit(f, cx+r, 44, 1, 7, 8, r)
    return draw
def templar_block(t='common'):
    """The small shield comes up, and the light does the rest."""
    mv = {'shield': (25, -2), 'hammer': (-5, 0), 'hand': (-5, 0), 'helm': (0, 1)}
    return [templar.pose(t, mv=mv, over=o) for o in (ward(50, 19, 0), ward(50, 23, 0), ward(50, 24, .25), ward(50, 25, .6))]

# ================================================================ SWORDSMAN
def cuts(t, plan):
    """One frame per entry: None, or (which blade is out, how the slash curves, how fresh it is)."""
    out = []
    for i, step in enumerate(plan):
        dx, cut = step
        if cut is None: out.append(swordsman.pose(t, dx=dx, sw={'hair': SW_HAIR[i % 2]})); continue
        blade, (cx, cy, rx, ry, a0, a1, way), thick = cut
        def over(f, cut=cut, i=i):
            arc(f, cx, cy, rx, ry, a0 if thick > .4 else (a0+a1)/2, a1, thick, hot(t), way); grit(f, 88, 43, 2, 10, 9 if thick > .4 else 5, 60+i, 'yF6')
        out.append(swordsman.pose(t, dx=dx, over=over, sw={'hair': SW_HAIR[1]}, mv={'head': (2, 1), 'body': (1, 0), 'hair': (-1, 0)}, hide=(blade,)))
    return out
DOWN, UP, WIDE = (72, 40, 24, 19, -95, 55, 1), (72, 46, 25, 21, -95, 45, -1), (66, 44, 32, 9, -80, 70, 1)
def swordsman_storm(t='common'):
    """Six cuts, high and low by turns, with no gap to answer in."""
    return cuts(t, [(-2, None), (-3, None), (9, None)] + [(12+i % 3, (('high', 'low')[i//2 % 2], (DOWN, UP, WIDE)[i//2 % 3], .75 if i % 2 == 0 else .2)) for i in range(10)] + [(7, None), (3, None)])
def swordsman_leap(t='common'):
    """Over the top with both blades, then two cuts on the way out."""
    P = lambda over=None, **k: swordsman.pose(t, over=over, sw={'hair': SW_HAIR[1]}, **k); lift = {'high': (-3, -5), 'hair': (0, 2)}
    land = lambda f: (arc(f, 70, 40, 27, 23, -100, 45, .6, hot(t)), arc(f, 68, 42, 21, 17, -90, 45, .6, hot(t)), crack(f, 76, 99, 71), grit(f, 88, 48, 2, 13, 18, 72, 'yF6T'))
    return [P(mv={'head': (1, 2), 'body': (0, 1), 'hair': (0, 1)}), P(dx=3, dy=-7, mv=lift), P(dx=9, dy=-9, mv=lift), P(land, dx=14, hide=('high',)),
            P(lambda f: (arc(f, 70, 40, 27, 23, -10, 45, .2, hot(t)), grit(f, 88, 44, 4, 13, 10, 73, 'FfT')), dx=14)] + cuts(t, [(14, ('low', UP, .75)), (14, ('low', UP, .2)), (14, ('high', WIDE, .8)), (13, ('high', WIDE, .2)), (9, None), (5, None), (2, None)])

# ================================================================ LANCER
def lancer_double(t='common'):
    """In, half a step back, and in again."""
    a = lancer_attack(t); return [a[0], a[1], a[2], a[3], a[4], a[2], a[3], a[4], a[5]]
def lancer_trample(t='common'):
    """The horse jumps and lands on the enemy."""
    P = lambda over=None, gallop=True, **k: lancer.pose(t, over=over, sw=dict({'plume': recolor(PLUME[1], 'abcdD', 'sttux'), 'banner': BANNER[1]}, **({'hooves': GALLOP} if gallop else {})), **k)
    lean = {'helm': (1, 1), 'plume': (1, 1), 'tail': (-1, -2)}
    return [P(gallop=False, dx=-4, mv={'helm': (-1, 0)}), P(dx=-1, dy=-3, mv=lean), P(dx=9, dy=-4, mv=lean),
            P(lambda f: (crack(f, 66, 99, 81), grit(f, 84, 50, 3, 18, 34, 82, 'yFfTTT')), gallop=False, dx=17, mv=lean), P(lambda f: (crack(f, 62, 99, 83), grit(f, 84, 44, 6, 18, 20, 84, 'FfTS')), gallop=False, dx=17, mv=lean),
            P(lambda f: grit(f, 84, 40, 6, 16, 9, 85, 'fTS'), gallop=False, dx=14), P(dx=7), P(gallop=False, dx=2)]

# ================================================================ ARCHER
def archer_triple(t='common'):
    """Three arrows on one string. The game launches its own arrow as the string snaps."""
    tip = 'F' if hot(t) else '9'
    def P(pull=0, over=None, arrows=False, **k):
        def o(f):
            if arrows:
                for d in (-1, 1, 0):               # the outer two fan out toward the tip
                    x, y = 59-pull+k.get('dx', 0), 39+k.get('dy', 0)
                    for i in range(17): f.px[(x+i, y+round(d*(1+i*.3)))] = rgb(f.pal['w' if i < 2 else '6' if i > 14 else 'n' if i % 2 else 'N'])
                f.part(['Kk'], x-1, y)
            if over: over(f)
        return archer.pose(t, over=o, sw={'bow': bow(pull, tip)}, mv={'bow': (-pull, 0), 'hood': (0, 1 if pull > 5 else 0)}, **k)
    return [P(3, arrows=True), P(6, arrows=True, dx=-1), P(9, arrows=True, dx=-2), P(9, lambda f: grit(f, 73, 39, 1, 7, 16, 91, 'yF'), arrows=True, dx=-2),
            P(0, lambda f: grit(f, 75, 39, 1, 11, 20, 92, 'yF6'), dx=-4), P(0, lambda f: grit(f, 80, 39, 4, 13, 10, 93, 'Ff'), dx=-4)] + [P(0, dx=-3), P(0, dx=-3), P(0, dx=-2), P(0, dx=-1), P(0), P(0)]

# ================================================================ WIZARD
def bolt(f, x0, y0, x1, y1, seed, w=1):
    """Forked lightning: a crooked line with a bright core and a few branches."""
    rnd = random.Random(seed); n = 7; pts = [(x0+(x1-x0)*i/n+(rnd.uniform(-4, 4) if 0 < i < n else 0), y0+(y1-y0)*i/n) for i in range(n+1)]
    forks = [(p, (p[0]+rnd.uniform(-9, 9), p[1]+rnd.uniform(4, 9))) for p in pts[2:6:2]]
    for (a, b), r in [(s, w) for s in zip(pts, pts[1:])] + [(s, 0) for s in forks]:
        n2 = int(max(abs(b[0]-a[0]), abs(b[1]-a[1]), 1))
        for i in range(n2+1):
            x, y = round(a[0]+(b[0]-a[0])*i/n2), round(a[1]+(b[1]-a[1])*i/n2)
            for d in range(-r-1, r+2):
                if y <= FLOOR+1 and (f.px.get((x+d, y)) != rgb(f.pal['y'])): f.px[(x+d, y)] = rgb(f.pal['y' if abs(d) < max(r, 1) else 'F' if abs(d) == r else 'f'])
def wizard_storm(t='common'):
    """Calls lightning down through the staff."""
    up = {'staff': (-1, -7), 'hand': (-1, -6), 'sleeve': (-1, -4), 'flame': (-1, -7), 'cape': (1, 0)}
    P = lambda over=None, **k: wizard.pose(t, over=over, **k)
    return [P(lambda f: grit(f, 60, 36, 4, 8, 8, 101), sw={'flame': FLAME[1]}), P(lambda f: grit(f, 59, 31, 4, 10, 14, 102), mv=up), P(lambda f: (bolt(f, 60, 30, 84, 8, 103, 0), grit(f, 59, 31, 4, 9, 8, 104)), mv=up),
            P(lambda f: (bolt(f, 82, 3, 87, FLOOR, 105, 1), crack(f, 78, 97, 106), grit(f, 87, 50, 3, 15, 22, 107)), mv=up), P(lambda f: (bolt(f, 91, 3, 87, FLOOR, 108, 0), grit(f, 87, 46, 5, 16, 16, 109, 'Ffe')), mv=up), P(lambda f: grit(f, 87, 42, 4, 14, 9, 110, 'feS'))]

# ================================================================ PRIEST
def priest_heal(t='common'):
    """Light rises around the priest instead of falling on the enemy."""
    up = {'staff': (0, -4), 'hand': (0, -4), 'sleeve': (0, -3), 'book': (0, -5)}
    glow = lambda w, n: dict(under=lambda f: shaft(f, 50, w, n, 16), over=lambda f: grit(f, 50, 42-n % 7*2, 9, 19, 12, n))
    return [priest.pose(t, mv={'book': (0, -2)}, **glow(3, 121)), priest.pose(t, mv=up, sw={'book': BOOK[1]}, **glow(9, 122)), priest.pose(t, mv=up, **glow(13, 123)),
            priest.pose(t, mv=up, sw={'book': BOOK[1]}, **glow(12, 124)), priest.pose(t, mv=up, **glow(7, 125)), priest.pose(t, mv={'book': (0, -2)}, over=lambda f: grit(f, 50, 26, 6, 18, 9, 126, 'Ff'))]

# ================================================================ every sheet the game asks for, by name
SHEETS = {
    'Soldier-Idle': soldier_idle, 'Soldier-Attack01': soldier_attack, 'Soldier-Attack02': soldier_sweep, 'Soldier-Attack03': soldier_double, 'Soldier-Hurt': hurt(soldier), 'Soldier-Death': death(soldier, ('legs',), drop=dict(sw={'sword': SO_UP}, mv={'sword': (-3, 1)})),
    'Knight-Idle': knight_idle, 'Knight-Attack01': knight_attack, 'Knight-Attack02': knight_thrust, 'Knight-Attack03': knight_slam, 'Knight-Hurt': hurt(knight), 'Knight-Death': death(knight, ('legs',), weapon_x=86, beside=('shield', 68, True)), 'Knight-Block': knight_block,
    'Knight Templar-Idle': templar_idle, 'Knight Templar-Attack01': templar_attack, 'Knight Templar-Attack02': templar_swing, 'Knight Templar-Attack03': templar_judgment, 'Knight Templar-Hurt': hurt(templar), 'Knight Templar-Death': death(templar, ('legs',)), 'Knight Templar-Block': templar_block,
    'Swordsman-Idle': swordsman_idle, 'Swordsman-Attack01': swordsman_attack, 'Swordsman-Attack02': swordsman_storm, 'Swordsman-Attack3': swordsman_leap, 'Swordsman-Hurt': hurt(swordsman, 5), 'Swordsman-Death': death(swordsman, ('legs',), drop=dict(sw={'high': ['.6']+['56']*16}, mv={'high': (-1, -1)}, hide=('low',))),
    'Lancer-Idle': lancer_idle, 'Lancer-Attack01': lancer_attack, 'Lancer-Attack02': lancer_double, 'Lancer-Attack03': lancer_trample, 'Lancer-Hurt': hurt(lancer), 'Lancer-Death': lancer_death,
    'Archer-Idle': archer_idle, 'Archer-Attack01': archer_attack, 'Archer-Attack02': archer_triple, 'Archer-Hurt': hurt(archer), 'Archer-Death': death(archer, ('legs',)),
    'Wizard-Idle': wizard_idle, 'Wizard-Attack01': wizard_storm, 'Wizard-Attack02': wizard_attack, 'Wizard-Hurt': hurt(wizard), 'Wizard-DEATH': death(wizard),
    'Priest-Idle': priest_idle, 'Priest-Attack': priest_attack, 'Priest-Hurt': hurt(priest), 'Priest-Death': death(priest, sink=6, body_x=50, weapon_x=80, beside=('book', 28, False)), 'Priest-Heal': priest_heal}
