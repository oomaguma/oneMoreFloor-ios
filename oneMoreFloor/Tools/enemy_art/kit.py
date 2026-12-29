"""
The drawing kit behind the new One More Floor enemies.

Every creature is typed out by hand below as little letter grids, one letter
per pixel. The script then does what the original sprite pack does:

  * wraps every body part in a 1px near-black outline (#1f1a1a),
  * lays the frames side by side in a strip of 100x100 cells,
  * faces everyone right (the game flips enemies to face the hero),
  * keeps the feet on row 56, where the original enemies stand,
  * uses the pack's own two-step red flash for the Hurt frames.

Used by underwater.py and levels.py; needs Pillow.
"""
import math, os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FLOOR = 56                       # last pixel row of the feet in every original sheet
OUT = (0x1f, 0x1a, 0x1a)         # the outline colour shared by the whole pack

def rgb(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

# ---------------------------------------------------------------- palettes
# Metal, wood, cream and swoosh colours are lifted straight from the original
# sheets. Only the skin ramps are new, and each has the pack's 4 to 5 steps.
COMMON = dict(o='1f1a1a', s='e8f1f4', S='9badb7', d='607581', D='425c6b',
              h='744837', H='4c3029', w='f4edea', b='d2cecc', B='b1a9a6',
              f='f4edea', F='b7a59b')

# ---------------------------------------------------------------- helpers
def grid(text): return [r for r in text.strip('\n').split('\n')]

def turn(g, times=1):
    """Rotate a grid clockwise in clean 90 degree steps, so pixels stay square."""
    w = max(map(len, g)); g = [r.ljust(w, '.') for r in g]
    for _ in range(times % 4): g = [''.join(c) for c in zip(*g[::-1])]
    return g

def mirror(g):
    w = max(map(len, g)); return [r.ljust(w, '.')[::-1] for r in g]

class Frame:
    """One 100x100 cell that parts get stamped onto, back to front."""
    def __init__(self, pal): self.pal, self.px = pal, {}
    def part(self, g, x, y, outline=True):
        cells = {(x+i, y+j): rgb(self.pal[c]) for j, r in enumerate(g) for i, c in enumerate(r) if c not in '. '}
        if outline:
            # Outline each part on its own, so a head reads as in front of a body.
            for (i, j) in cells:
                for n in ((i+1,j),(i-1,j),(i,j+1),(i,j-1)):
                    if n not in cells and n[1] <= FLOOR: self.px[n] = OUT
        self.px.update({k: v for k, v in cells.items()})
        return self
    def arm(self, a, b, shades):
        """A 2px thick limb from a to b, stamped as one silhouette so no
        outlines show between its joints."""
        (ax, ay), (bx, by) = a, b
        n = max(abs(bx-ax), abs(by-ay), 1)
        path = [(round(ax+(bx-ax)*i/n), round(ay+(by-ay)*i/n)) for i in range(n+1)]
        x0, y0 = min(p[0] for p in path), min(p[1] for p in path)
        cells = {(i-x0+u, j-y0+v): shades[v] for i, j in path for u in (0, 1) for v in (0, 1)}
        return self.part([''.join(cells.get((i, j), '.') for i in range(40)) for j in range(40)], x0, y0)
    def swoosh(self, cx, cy, rx, ry, a0, a1, thick):
        """A tapered crescent, cream with a brownish tail, like the pack's swings."""
        for y in range(100):
            for x in range(100):
                dx, dy = (x-cx)/rx, (y-cy)/ry
                r, a = math.hypot(dx, dy), math.degrees(math.atan2(dy, dx))
                if a0 <= a <= a1:
                    t = (a-a0)/(a1-a0)
                    if 1 - thick*t < r <= .985: self.px[(x, y)] = rgb('b7a59b' if t < .3 else 'f4edea')
        return self
    def image(self):
        im = Image.new('RGBA', (100, 100))
        for (x, y), c in self.px.items():
            if 0 <= x < 100 and 0 <= y < 100: im.putpixel((x, y), c + (255,))
        return im

def flash(im, step):
    """The pack's hurt flash, recovered by comparing its Idle and Hurt sheets."""
    src = im.copy(); W = 100
    for y in range(W):
        for x in range(W):
            r, g, b, a = src.getpixel((x, y))
            if not a: continue
            edge = any(not (0 <= x+i < W and 0 <= y+j < W) or src.getpixel((x+i, y+j))[3] == 0
                       for i, j in ((1,0),(-1,0),(0,1),(0,-1)))
            if (r, g, b) == OUT and edge:
                im.putpixel((x, y), (0xed,13,13,255) if step == 1 else (0x4e,5,5,255)); continue
            if step == 1: c = (r+(255-r)//60, g*g//255, b*b//255)
            else:
                q = 255-r; c = (int(255-q*(.58+.00107*q)), int(g-.2*(g-g*g/255)), int(b-.2*(b-b*b/255)))
            im.putpixel((x, y), c + (255,))
    return im

def shift(im, dx):
    o = Image.new('RGBA', im.size); o.paste(im, (dx, 0)); return o

def hurt(im): return [shift(im, -2), flash(shift(im, -2), 1), flash(shift(im, -2), 2), shift(im, -2)]

def save(name, anim, frames):
    strip = Image.new('RGBA', (100*len(frames), 100))
    for i, f in enumerate(frames): strip.paste(f, (i*100, 0))
    # Straight into the app, one atlas per sheet, named the way the original pack's are.
    n = name.replace(' ', ''); d = f"{HERE}/../../oneMoreFloor/Sprites/Enemies/{n}/{n}{anim.replace('Attack0', 'Attack')}.atlas"
    os.makedirs(d, exist_ok=True); strip.save(f'{d}/{name}-{anim}.png')

BOB = [0, 0, -1, -1, 0, 0]       # the pack's idle: everything above the hips lifts 1px

