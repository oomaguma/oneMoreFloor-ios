"""
The toolbox for the app icon options.

Every icon is painted on a small grid of "big pixels" and only blown up at the
very end, so a pixel is always a crisp square. Each one is built from separate
layers (background, fire, subject), because Apple's icon format wants the subject
apart from the background: that's how the dark and tinted looks get made.
"""
import numpy as np
from PIL import Image

def hx(h): h = h.lstrip('#'); return np.array([int(h[i:i+2], 16) for i in (0, 2, 4)], float)

# The Knight's own colors, copied from Tools/hero_art/knight.py, shadow to light.
STEEL = ['12161f', '262f3d', '43525f', '6c7d86', 'a0afb2', 'd6dcd8', 'ffffff']
CLOTH = ['1f0a10', '3c1018', '631a20', '8a2a28', 'b04a38', 'd8704c']
BRASS = ['3a2618', '6b4a26', '9c7438', 'cdae6c', 'f8e4a8']
WOOD  = ['20130f', '3c281c', '5e4430', '80603f']
# The title screen's fire, from Tools/backdrops/title_fire.py, cool to hot.
FIRE  = ['3c0c3c', '7c1438', 'c82430', 'f45020', 'ff8c24', 'ffc848', 'fff4b0']
INK   = '120c12'

# Ordered dithering: nudges neighbouring pixels up and down so a smooth shade
# breaks into the 32-bit era's checkered steps instead of a soft blur.
BAYER = (np.array([[0, 2], [3, 1]])/4-.375)

class Art:
    def __init__(s, n):
        s.n = n; s.Y, s.X = np.mgrid[0:n, 0:n].astype(float)
        s.dith = np.tile(BAYER, (n//2+1, n//2+1))[:n, :n]
    def layer(s): return np.zeros((s.n, s.n, 4))
    def ramp(s, lay, mask, v, cols, dither=.6):
        """Paint `mask` with a color ramp; v runs 0 (shadow) to 1 (light)."""
        c = np.array([hx(q) for q in cols]); k = len(c)-1
        i = np.clip(np.round(np.clip(v, 0, 1)*k+s.dith*dither), 0, k).astype(int)
        lay[mask, :3] = c[i][mask]; lay[mask, 3] = 255
    def flat(s, lay, mask, col): lay[mask, :3] = hx(col); lay[mask, 3] = 255
    def outline(s, lay, col=INK, times=1):
        for _ in range(times):
            m = lay[..., 3] > 0; o = grow(m) & ~m; s.flat(lay, o, col)
    def noise(s, sx, sy, seed, ox=0, oy=0):
        g = np.random.default_rng(seed).random((64, 64)); x, y = s.X/sx+ox, s.Y/sy+oy
        xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x-xi, y-yi
        u, v = u*u*(3-2*u), v*v*(3-2*v); a = lambda i, j: g[(yi+j) % 64, (xi+i) % 64]
        return (a(0, 0)*(1-u)+a(1, 0)*u)*(1-v)+(a(0, 1)*(1-u)+a(1, 1)*u)*v

def grow(m):
    q = m.copy(); q[1:] |= m[:-1]; q[:-1] |= m[1:]; q[:, 1:] |= m[:, :-1]; q[:, :-1] |= m[:, 1:]; return q
def move(m, dx, dy):
    q = np.zeros_like(m); n = m.shape[0]
    q[max(0, dy):n+min(0, dy), max(0, dx):n+min(0, dx)] = m[max(0, -dy):n-max(0, dy), max(0, -dx):n-max(0, dx)]; return q

def over(*layers):
    out = layers[0].copy()
    for l in layers[1:]:
        a = l[..., 3:]/255; out[..., :3] = out[..., :3]*(1-a)+l[..., :3]*a; out[..., 3] = np.maximum(out[..., 3], l[..., 3])
    return out
def big(lay, size=1024):
    """Blow the grid up to full size in whole squares, trimming evenly if it doesn't divide."""
    n = lay.shape[0]; c = -(-size//n); im = Image.fromarray(lay.astype('uint8'), 'RGBA').resize((n*c, n*c), 0)
    o = (n*c-size)//2; return im.crop((o, o, o+size, o+size))

def flames(a, base, height, seed, lean=0., wide=1.):
    """Tall torn tongues. `base` is the row they burn from (can vary by column),
    `height` how far they reach (can too). Returns heat, 0 to 1."""
    up = (base-a.Y)/np.maximum(height, 1e-3); x = up*lean
    t = .65*a.noise(6*wide, 15, seed, ox=x)+.35*a.noise(3*wide, 8, seed+1, ox=x)
    h = 1-np.clip(up, 0, 9)/(.25+1.5*np.clip(t-.12, 0, 1))
    return np.where(a.Y > base, 1, np.clip(h, 0, 1))
def burn(a, lay, heat, lo=.06):
    a.ramp(lay, heat > lo, (heat-lo)/(1-lo), FIRE, .9)
def sparks(a, lay, pts):
    for x, y, c in pts: lay[y, x] = [*hx(FIRE[c]), 255]
