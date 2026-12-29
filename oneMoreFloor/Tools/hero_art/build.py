#!/usr/bin/env python3
"""Draws every hero sheet and puts it in the app.

    python3 -m venv /tmp/art && /tmp/art/bin/pip install pillow
    /tmp/art/bin/python Tools/hero_art/build.py

One PNG per animation, with frames across and ten rows down, 100 pixels each:

    rows 0 to 4   the hero in Common, Uncommon, Rare, Epic and Legendary armor
    rows 5 to 9   the weapon in the same five tiers, spells and swings included

The game lays one weapon row over one armor row (see HeroLook in Swift), so
any weapon goes with any armor and nothing has to be drawn 25 times.

A weapon row holds only the pixels the weapon changes. A hand in front of the
hilt is left out of it, which is why it can always go on top.
"""
import glob, os, sys
from multiprocessing import Pool
from moves import SHEETS, Hero, TIERS, Image
SPRITES = __file__.rsplit('/', 1)[0] + '/../../oneMoreFloor/Sprites/Characters'

def body(anim, armor):
    Hero.armor_tier, Hero.body_only = armor, True
    try: return anim('common')
    finally: Hero.armor_tier, Hero.body_only = None, False
def whole(anim, armor, weapon):
    Hero.armor_tier = armor
    try: return anim(weapon)
    finally: Hero.armor_tier = None

def sheet(anim):
    """The ten-row sheet for one animation."""
    bodies = [body(anim, a) for a in TIERS]; n = len(bodies[0])
    out = Image.new('RGBA', (100*n, 1000))
    for r, frames in enumerate(bodies):
        for i, f in enumerate(frames): out.paste(f, (i*100, r*100))
    for r, w in enumerate(TIERS):
        # A pixel belongs to the weapon if adding it changes any of the five armors.
        # (Checking one isn't enough: two parts can share a color by accident.)
        full = [whole(anim, a, w) for a in TIERS]
        for i in range(n):
            cell = Image.new('RGBA', (100, 100)); px = cell.load(); top = full[0][i].load()
            pairs = [(full[a][i].load(), bodies[a][i].load()) for a in range(5)]
            x0, y0, x1, y1 = full[0][i].getbbox()
            for y in range(y0, y1):
                for x in range(x0, x1):
                    if top[x, y][3] and any(f[x, y] != b[x, y] for f, b in pairs): px[x, y] = top[x, y]
            out.paste(cell, (i*100, (5+r)*100))
    return out

def draw(name):
    path, = glob.glob(f'{SPRITES}/*/*.atlas/{name}.png')          # exactly one, or stop here
    sheet(SHEETS[name]).save(path, optimize=True)
    # Xcode only looks at the .atlas folder's own date. Without this, it keeps
    # the old picture in the app until the next clean build.
    os.utime(os.path.dirname(path)); return name

if __name__ == '__main__':
    with Pool(6) as pool:
        for name in pool.imap_unordered(draw, sys.argv[1:] or list(SHEETS)): print(name)
