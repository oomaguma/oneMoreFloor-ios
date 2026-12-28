"""
Builds one looping lineup per level: the enemies I'd keep plus the new ones,
standing on that level's new background, all at one scale and facing left as
they do in a fight. Everyone idles, attacks, gets hit, then dies.
Run: python3 lineups.py <folder holding the level background layers>
"""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
G = os.path.join(HERE, '..', '..', 'oneMoreFloor', '')   # the app's own source folder
FONT = lambda s: ImageFont.truetype(glob.glob(G+'Theme/Fonts/*.ttf')[0], s)
K, CW, H, D = 3, 58, 104, 120
# '*' marks a new enemy, '!' marks the level's boss
LEVELS = [('entrance', 'Sunset forest', ['Slime', 'Werewolf', 'Werebear', '*Sporecap', '*!Elder Treant']),
 ('crypts', 'Moonlit graveyard', ['Skeleton', 'SkeletonArcher', 'ArmoredSkeleton', '*Grave Wisp', '*Gravedigger', '!GreatswordSkeleton']),
 ('orc', 'Orc war camp', ['Orc', 'OrcRider', 'ArmoredOrc', '*Goblin Bomber', '!EliteOrc']),
 ('sunken', 'Drowned temple', ['*Reef Crab', '*Tidefolk', '*Gloom Jelly', '*Spinepuff', '*!Anchor Shark']),
 ('abyss', 'Black hole', ['*Riftling', '*Void Eye', '*Void Acolyte', '*Shard Sentinel', '*!Star Eater']),
 ('citadel', 'Foundry city', ['ArmoredAxeman', '*Clockwork Spider', '*Cog Drone', '*Foundry Welder', '*!Furnace Golem']),
 ('hellgate', 'Eclipse over lava', ['*Imp', '*Magma Crawler', '*Cinder Hound', '*Ash Knight', '*!Pit Lord'])]

def frames(path):
    im = Image.open(path).convert('RGBA')
    return [im.crop((i*100, 0, i*100+100, 100)).transpose(Image.FLIP_LEFT_RIGHT) for i in range(im.width//100)]
def load(tag):
    n = tag.strip('*!'); out = {}
    for a, old in (('Idle', 'Idle'), ('Attack01', 'Attack1'), ('Attack02', 'Attack2'), ('Hurt', 'Hurt'), ('Death', 'Death')):
        hit = glob.glob(f'{HERE}/sheets/{n}-{a}.png') if '*' in tag else glob.glob(f'{G}Sprites/Enemies/{n}/{n}{old}.atlas/*.png')
        if hit: out[a] = frames(hit[0])
    return out
def timeline(s):
    pad = lambda f, n: (f + s['Idle']*3)[:n]
    seq = s['Idle'] + pad(s['Attack01'], 12) + pad(s.get('Attack02', s['Attack01']), 14)
    return seq + s['Hurt'] + s['Idle'][:4] + s['Death'] + [s['Death'][-1]]*5
def backdrop(root, z):
    """The other thread's draft layers, flattened and dimmed the way the fight does."""
    bg = Image.new('RGBA', (480, 270))
    for n in ('sky', 'clouds', 'far', 'mid', 'near', 'mist', 'wall'): bg.alpha_composite(Image.open(f'{root}/{z}/{n}.png').convert('RGBA'))
    fl = Image.open(f'{root}/{z}/floor.png').convert('RGBA')
    for y in range(76):
        k = (1+y/40)*120
        for x in range(480): bg.putpixel((x, 194+y), fl.getpixel((int((((x+.5-240)/k+.5) % 4)*360) % 1440, y)))
    return Image.blend(bg, Image.new('RGBA', bg.size, (0, 0, 0, 255)), .4)
def spaced(n): return ''.join(' '+c if c.isupper() and i and n[i-1] != ' ' else c for i, c in enumerate(n))

def build(root, z, title, roster):
    W = CW*len(roster); x0 = 240-W//2; bg = backdrop(root, z).crop((x0, 128, x0+W, 128+H)); cast = [timeline(load(r)) for r in roster]; out = []
    for t in range(max(map(len, cast))):
        c = bg.copy()
        for i, s in enumerate(cast):
            f = s[min(t, len(s)-1)]; x = i*CW + CW//2 - 48; y = 215-128-57
            sx = max(0, -x); c.alpha_composite(f.crop((sx, 0, min(100, W-x), min(100, H-y))), (x+sx, y))
        c = c.resize((W*K, H*K), 0).convert('RGB'); d = ImageDraw.Draw(c); ink = dict(stroke_width=2, stroke_fill=(16, 14, 18), anchor='mm')
        d.text((10, 16), title, font=FONT(30), fill=(244, 237, 234), stroke_width=2, stroke_fill=(16, 14, 18), anchor='lm')
        for i, r in enumerate(roster):
            cx = (i*CW+CW//2)*K
            d.text((cx, 95*K-6), spaced(r.strip('*!')), font=FONT(20), fill=(242, 207, 91) if '*' in r else (190, 186, 190), **ink)
            note = ' '.join(w for w, m in (('NEW', '*'), ('BOSS', '!')) if m in r)
            if note: d.text((cx, 95*K+12), note, font=FONT(16), fill=(242, 207, 91) if '*' in r else (190, 186, 190), **ink)
        out.append(c)
    # One shared palette sampled across the loop keeps the colours steady.
    pick = [out[i] for i in (0, len(out)//4, len(out)//2, next(i for i in range(32, 36)) + 1, len(out)-1)]
    pal = Image.new('RGB', (W*K, H*K*5)); [pal.paste(p, (0, i*H*K)) for i, p in enumerate(pick)]
    pal = pal.quantize(255, dither=0); q = [f.quantize(palette=pal, dither=0) for f in out]
    os.makedirs(HERE+'/lineups', exist_ok=True)
    q[0].save(f'{HERE}/lineups/{LEVELS.index((z, title, roster))+1}-{title.lower().replace(" ", "-")}.gif', save_all=True, append_images=q[1:], duration=D, loop=0)
    return out

if __name__ == '__main__':
    for z, title, roster in LEVELS:
        o = build(sys.argv[1], z, title, roster)
        if len(sys.argv) > 2: [o[t].save(f'{sys.argv[2]}/L_{z}_{t}.png') for t in (0, 9, 33)]
