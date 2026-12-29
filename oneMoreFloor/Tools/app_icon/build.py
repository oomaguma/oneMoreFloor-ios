"""Draws the app icon and writes oneMoreFloor/AppIcon.icon, Apple's Icon Composer format.

The Knight on the cliff, under a huge moon. He comes from Tools/hero_art/knight.py,
so redrawing him there and running this again changes him here too.

    python3 build.py              rebuild the icon
    python3 build.py preview      also render every look into a preview folder

Needs Pillow and numpy. The preview uses Icon Composer's own renderer, inside Xcode.
"""
import json, os, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path += [HERE+'/../hero_art', HERE+'/../enemy_art']
from iconkit import *
ICON = HERE+'/../../oneMoreFloor/AppIcon.icon'

# ------------------------------------------------------------------ the picture
# The colors the title screen's Knight wears (Tools/backdrops/title_knight.py): richer cloth,
# and steel that has picked up the blue of the night. Using them here keeps the two alike.
NIGHT_CLOTH = ['2a0a18', '5c1420', '96202a', 'cc3a34', 'f07850']
def nightfall(im):
    """Repaint the battle Knight's cloth and steel in the title screen's light."""
    cloth = {tuple(hx(a)): hx(b) for a, b in zip(['1f0a10', '3c1018', '631a20', '8a2a28', 'b04a38'], NIGHT_CLOTH)}
    steel = {tuple(hx(c)) for c in STEEL[1:6]}
    out = im.copy()
    for y, x in zip(*np.where(im[..., 3] > 0)):
        c = tuple(im[y, x, :3])
        if c in cloth: out[y, x, :3] = cloth[c]
        elif c in steel: out[y, x, :3] = np.clip(im[y, x, :3]*1.02+[0, 8, 24], 0, 255)
    return out

def cliff():
    a = Art(44); X, Y = a.X, a.Y; ground = 37
    bg = a.layer(); a.ramp(bg, X > -1, 1-(Y+3*np.sin(X/8))/40, ['ffd890', 'ff9a50', 'e85848', 'a83068', '5c1e68', '2c1450', '120a30'], .5)
    moon = a.layer(); d = np.hypot(X-23.5, Y-18)
    a.ramp(moon, d < 16.5, 1-(d/16.5)**3*.5+a.noise(5, 5, 5)*.45-.3, ['f8b060', 'ffd488', 'fff0bc', 'fffbe4'], .25)
    s = a.layer(); top = ground+np.clip(X-37, 0, 99)*2.2; rock = Y >= top
    a.ramp(s, rock, .55-(Y-top)*.07+a.noise(5, 3, 8)*.4, ['0a0818', '15102a', '251b40', '3c2c5c'], .8)
    a.flat(s, rock & (Y < top+1), 'c8805c'); a.flat(s, rock & (Y >= top+1) & (Y < top+2), '5c3a5c')
    from knight import knight
    # The real Knight from the game, one sprite pixel to one icon pixel, with a longer cape.
    im = nightfall(np.array(knight.pose('common', hide=('cape',)).convert('RGBA')).astype(float))
    ys, xs = np.where(im[..., 3] > 0); dy, dx = ground-ys.max(), 11-xs.min()
    c = a.layer()
    for i in range(21):                                # one column of cloth at a time, shoulder to tip
        x = 19-i; u = i/20; top_ = 19.5-1.5*u-7.5*u**3+1.8*np.sin(i*.5+.6)*u; hh = 8+9*u**.8-8*max(0, u-.6)/.4
        tear = 0 if u < .7 else [0, 2, 4, 1, 3, 6, 2, 5][i % 8]*(u-.6)
        for y in range(int(round(top_)), int(round(top_+hh-tear))):
            if x < 0: continue
            q = (y-top_)/hh; fold = np.sin(i*.5+.3+q*2.6)       # folds run diagonally down the cloth
            v = .58-.38*q+.28*fold; c[y, x] = [*hx(NIGHT_CLOTH[int(np.clip(round(v*4), 0, 4))]), 255]
    a.outline(c)
    k = a.layer()
    for y, x in zip(ys, xs):
        if 0 <= y+dy < a.n and 0 <= x+dx < a.n: k[y+dy, x+dx] = im[y, x]
    s = over(s, c, k)
    # Specks of sky trapped between plume, cape and shoulder read as noise when small, so ink them in.
    gap = (s[..., 3] == 0) & (X > 11) & (X < 20) & (Y > 12) & (Y < 21); near = sum(move(s[..., 3] > 0, *q).astype(int) for q in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    a.flat(s, gap & (near >= 3), INK)
    return bg, moon, s

# ------------------------------------------------------------------ the icon file
# The layers stay flat (no glass, no shine), because the system's glass smears pixel edges.
# In the tinted and clear looks the painted sky steps aside for the system's own backdrop.
def group(name, extra={}):
    """One layer. Each look can use its own picture: "_dark" for Dark, "_mono" for tinted and clear."""
    lay = {'image-name-specializations': [{'value': f'{name}.png'}, {'appearance': 'dark', 'value': f'{name}_dark.png'},
           {'appearance': 'tinted', 'value': f'{name}_mono.png'}], 'name': name, 'glass': False, **extra}
    return {'layers': [lay], 'specular': False, 'shadow': {'kind': 'none', 'opacity': 0}, 'translucency': {'enabled': False, 'value': 0.5}}

def variants(layers, dst):
    """Dark: the scenery dims, the hero doesn't. Mono: the hero brightens, so he doesn't sink into gray."""
    scenery = {'background': .55, 'middle': .85, 'subject': 1}
    for (n, dim), layer in zip(scenery.items(), layers):
        im = np.array(big(layer)).astype(float); rgb, a = im[..., :3], im[..., 3:]
        save = lambda c, suffix: Image.fromarray(np.concatenate([np.clip(c, 0, 255), a], 2).astype('uint8'), 'RGBA').save(f'{dst}/{n}{suffix}.png')
        gray = rgb@np.array([[.36], [.50], [.14]]); lift = 255*np.clip(gray/215, 0, 1)**.72
        save(rgb, ''); save(rgb*np.array([dim**.5, dim, dim]), '_dark')     # red fades least, so gold turns to ember, not olive
        save(np.repeat(lift if n == 'subject' else gray, 3, 2), '_mono')

def build():
    shutil.rmtree(ICON, ignore_errors=True); os.makedirs(ICON+'/Assets'); variants(cliff(), ICON+'/Assets')
    moon = {'opacity-specializations': [{'value': 1}, {'appearance': 'tinted', 'value': .75}]}
    sky = {'hidden-specializations': [{'value': False}, {'appearance': 'tinted', 'value': True}]}
    json.dump({'fill': {'solid': 'srgb:0.06,0.04,0.10,1.0'},
               'groups': [group('subject'), group('middle', moon), group('background', sky)],
               'supported-platforms': {'squares': 'shared'}}, open(ICON+'/icon.json', 'w'), indent=2)

def preview():
    tool = '/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool'
    out = HERE+'/preview'; os.makedirs(out, exist_ok=True)          # throwaway, don't commit it
    for look in ('Default', 'Dark', 'TintedLight', 'TintedDark', 'ClearLight', 'ClearDark'):
        subprocess.run([tool, ICON, '--export-image', '--output-file', f'{out}/{look}.png', '--platform', 'iOS',
                        '--rendition', look, '--width', '1024', '--height', '1024', '--scale', '1'], check=True)

if __name__ == '__main__':
    build()
    if 'preview' in sys.argv: preview()
