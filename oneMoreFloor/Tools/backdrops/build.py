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

The title screen (see TitleBackdrop in TitleScreenView.swift) has its own four:

  title_scene.py    the still landscape and the twelve cloud bands racing over it
  title_knight.py   the Knight, a 48-frame loop, built from ../hero_art/knight.py
  title_logo.py     the gold ONE MORE FLOOR lettering
  title_fire.py     the flames behind it, shaped to the lettering

The hero camp (see HeroCampScene.swift) uses the title's far scenery and adds two:

  camp_scene.py     the clearing, tents and trees, and the firelight
  camp_fire.py      the campfire, a 32-frame loop

The rest stop after a boss (see RestCampScene.swift) shares that fire:

  rest_scene.py     each level's boss room by firelight, and the log to sit on

Rules the art has to keep, or the scrolling shows a seam:
  * every picture tiles sideways after 480 pixels; the wall has a window every 120
  * the floor is the bottom 76 rows, painted unrolled (1440 wide, 360 per window)
  * a boss room's left and right ends are copied from the level's own wall
"""
import json, os, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image

HERE    = os.path.dirname(os.path.abspath(__file__))
CATALOG = os.path.abspath(os.path.join(HERE, '../../oneMoreFloor/Assets.xcassets'))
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

# The title screen. The logo comes before the fire, which is drawn to fit it.
for script in 'title_scene.py title_knight.py title_logo.py title_fire.py'.split(): paint(script)
folder = os.path.join(CATALOG, 'Title')
os.makedirs(folder, exist_ok=True)
json.dump({'info': INFO}, open(f'{folder}/Contents.json', 'w'), indent=2)
for file in sorted(os.listdir(f'{work}/layers/title')):
    picture = Image.open(f'{work}/layers/title/{file}')
    if file == 'logo.png':                       # keeps its own place in the catalog
        picture.save(f'{CATALOG}/title_logo.imageset/title_logo.png', optimize=True)
        continue
    layer = file[:-4].lstrip('0123456789_')      # 05_far_peaks.png -> far_peaks
    if layer.startswith('band') or layer in ('stars', 'far_clouds', 'mid_clouds', 'low_clouds', 'wind'):
        # Moving layers hold their picture twice, so the loop has no visible join.
        picture = Image.fromarray(np.concatenate([np.array(picture)] * 2, 1))
    name = f'title_{layer}'; dest = f'{folder}/{name}.imageset'
    os.makedirs(dest, exist_ok=True)
    picture.save(f'{dest}/{name}.png', optimize=True)
    json.dump({'images': [{'filename': f'{name}.png', 'idiom': 'universal'}], 'info': INFO},
              open(f'{dest}/Contents.json', 'w'), indent=2)

# The camps. The hero camp borrows the title's sky and mountains.
for script in 'camp_scene.py camp_fire.py'.split(): paint(script)
paint('rest_scene.py', CATALOG)     # the rest stops, painted from the finished boss rooms
folder = os.path.join(CATALOG, 'Camp')
os.makedirs(folder, exist_ok=True)
json.dump({'info': INFO}, open(f'{folder}/Contents.json', 'w'), indent=2)
for file in sorted(os.listdir(f'{work}/layers/camp')):
    name = f'camp_{file[:-4]}'; dest = f'{folder}/{name}.imageset'
    os.makedirs(dest, exist_ok=True)
    Image.open(f'{work}/layers/camp/{file}').save(f'{dest}/{name}.png', optimize=True)
    json.dump({'images': [{'filename': f'{name}.png', 'idiom': 'universal'}], 'info': INFO},
              open(f'{dest}/Contents.json', 'w'), indent=2)

shutil.rmtree(work)
print('Backdrops painted.')
