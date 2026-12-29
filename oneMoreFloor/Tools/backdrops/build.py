#!/usr/bin/env python3
"""Paints every backdrop and puts it in the app's asset catalog.

    python3 -m venv /tmp/art && /tmp/art/bin/pip install pillow numpy
    /tmp/art/bin/python Tools/backdrops/build.py

Each level is nine see-through pictures stacked back to front (see
ParallaxBackdrop.swift for how they move), plus nine more for its boss room.
The art is code, so a color or a shape is a one-line change:

  kit.py            the toolbox: paint, glow, bricks, dithering
  level.py          what every level shares: sky, mist, wall, floor, pillars
  crypts_layers.py  The Crypts (the first one drawn)
  levels.py         the other six levels
  crypts_boss.py    The Crypts' boss room
  bosses.py         the other six boss rooms

Rules the art has to keep, or the scrolling shows a seam:
  * every picture tiles sideways after 480 pixels; the wall has a window every 120
  * the floor is the bottom 76 rows, painted unrolled (1440 wide, 360 per window)
  * a boss room's left and right ends are copied from the level's own wall
"""
import json, os, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image

HERE    = os.path.dirname(os.path.abspath(__file__))
CATALOG = os.path.join(HERE, '../../oneMoreFloor/Assets.xcassets')
LAYERS  = 'sky clouds far mid near mist wall floor veil'.split()
OTHERS  = 'entrance orc sunken abyss citadel hellgate'.split()
INFO    = {'author': 'xcode', 'version': 1}

work = tempfile.mkdtemp()
def paint(script, *args):
    subprocess.run([sys.executable, os.path.join(HERE, script), *args], cwd=work, check=True)

# Boss rooms borrow from their level's finished pictures, so levels go first.
paint('crypts_layers.py'); paint('crypts_boss.py')
for zone in OTHERS:
    paint('levels.py', zone); paint('bosses.py', zone)

# One image set per picture.
folder = os.path.join(CATALOG, 'Backdrops')
os.makedirs(folder, exist_ok=True)
json.dump({'info': INFO}, open(f'{folder}/Contents.json', 'w'), indent=2)
for place in [z + end for z in ['crypts'] + OTHERS for end in ('', '_boss')]:
    for layer in LAYERS:
        name = f'{place}_{layer}'; dest = f'{folder}/{name}.imageset'
        os.makedirs(dest, exist_ok=True)
        shutil.copy(f'{work}/layers/{place}/{layer}.png', f'{dest}/{name}.png')
        json.dump({'images': [{'filename': f'{name}.png', 'idiom': 'universal'}], 'info': INFO},
                  open(f'{dest}/Contents.json', 'w'), indent=2)

# Character select shows the entrance as one flat, dimmed picture.
still = Image.new('RGBA', (480, 270))
for layer in LAYERS[:7]:
    still.alpha_composite(Image.open(f'{work}/layers/entrance/{layer}.png').convert('RGBA'))
flat  = np.array(still.convert('RGB'))
floor = np.array(Image.open(f'{work}/layers/entrance/floor.png').convert('RGB'))
rows  = np.arange(76)[:, None]
bays  = (np.arange(480)[None] + .5 - 240) / ((1 + rows / 40) * 120) + 2.5
flat[194:] = floor[rows, (bays * 360).astype(int) % 1440]
Image.fromarray(flat).save(f'{CATALOG}/bg_entrance.imageset/bg_entrance.png')

shutil.rmtree(work)
print('Backdrops painted.')
