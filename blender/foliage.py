"""Paints the sprays of leaves that the trees and bushes are made of: one picture with four of them, in greys
that the models colour. Run: python blender/foliage.py  ->  game/assets/textures/ground/foliage.png
Top row: broad lobed leaves, small birch leaves. Bottom row: a bough of fir, small round leaves of a bush."""
import math, os
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'textures', 'ground', 'foliage.png')
CELL, FINE = 512, 4  # drawn four times as fine and shrunk
S = CELL * FINE
rng = np.random.default_rng(4)
def r(a, b): return float(rng.uniform(a, b))

# Half of each leaf from stalk (0, 0) to tip (0, 1), as [out, along].
LOBED = [(0, 0), (.10, .04), (.30, -.04), (.24, .10), (.52, .16), (.40, .28), (.58, .46), (.36, .46), (.34, .56), (.40, .74), (.20, .70), (.14, .84), (0, 1.02)]
BIRCH = [(0, 0), (.20, .08), (.34, .24), (.30, .34), (.33, .42), (.24, .56), (.20, .70), (.08, .86), (0, 1)]
ROUND = [(0, 0), (.16, .08), (.30, .28), (.33, .50), (.26, .74), (.12, .92), (0, 1)]


class Cell:
    def __init__(s): s.im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.im)

    def poly(s, pts, g, edge=0):
        q = [(x * S, y * S) for x, y in pts]; c = tuple([int(255 * min(1, max(0, g)))] * 3) + (255,); s.d.polygon(q, fill=c)
        if edge: k = int(255 * edge); s.d.line(q + [q[0]], fill=(k, k, k, 255), width=int(S * .0035), joint='curve')

    def line(s, pts, g, w):
        k = int(255 * g); s.d.line([(x * S, y * S) for x, y in pts], fill=(k, k, k, 255), width=max(1, int(w * S)), joint='curve')

    def leaf(s, shape, at, a, L, g):
        """One leaf: its two halves catch the light differently, with a pale rib and a dark edge."""
        d = (math.cos(a), math.sin(a)); w = (-d[1], d[0]); at = np.array(at); lean = r(-.12, .12)
        def p(x, y): b = lean * y * y; return tuple(at + L * (np.array(d) * y + np.array(w) * (x * k + b)))
        k = r(.85, 1.1); one = [p(x, y) for x, y in shape]; two = [p(-x, y) for x, y in shape]
        s.poly(one + two[::-1], g * .5, g * .42)
        lit = 1. if w[1] < 0 else .8
        s.poly([p(x * .95, y) for x, y in shape], g * lit); s.poly([p(-x * .95, y) for x, y in shape], g * (1.8 - lit))
        s.line([p(0, y) for y in (0, .3, .6, .92)], min(1, g * 1.18), L * .022)
        for y in (.18, .36, .54):
            for e in (-1, 1): s.line([p(0, y), p(e * .26 * (1.1 - y), y + .17)], min(1, g * 1.1), L * .012)


def spray(shape, rings, twig, turn=.75):
    """Leaves on a few twigs, pointing more or less outwards, with gaps between them at the rim."""
    c = Cell()
    for n in range(7): a = math.tau * n / 7 + r(-.25, .25); c.line([(.5, .5), (.5 + math.cos(a) * .34, .5 + math.sin(a) * .34)], .3, twig)
    for n, from_, L, g in rings:
        for i in rng.permutation(n):
            a = math.tau * i / n + r(-.3, .3); q = from_ * r(.65, 1.25); l = L * r(.78, 1.15); b = a + r(-turn, turn); at = np.array((.5 + math.cos(a) * q, .5 + math.sin(a) * q))
            tip = at + 1.02 * l * np.array((math.cos(b), math.sin(b))); over = np.abs(tip - .5).max() - .47
            if over > 0: at -= over * np.array((math.cos(a), math.sin(a))) * 1.3
            c.leaf(shape, at, b, l, g * r(.8, 1.12))
    return c


def bough():
    """A bough of fir seen from above: it grows from the top of the picture to the bottom."""
    c = Cell()
    def twig(p, a, L, g, n):
        """Needles in broad blades, longest in the middle."""
        d = np.array((math.cos(a), math.sin(a))); w = np.array((-d[1], d[0])); p = np.array(p)
        c.line([tuple(p), tuple(p + d * L * .9)], .34, .006)
        for i in range(n):
            t = (i + .5) / n
            for e in (-1, 1):
                o = p + d * L * t; l = L * (.13 * (1 - t) + .085) * r(.85, 1.15) + .012; q = e * r(.55, .8); v = d * math.cos(q) + w * math.sin(q); u = np.array((-v[1], v[0])) * .0062
                c.poly([tuple(o - u), tuple(o + v * l * .5 - u * 1.25), tuple(o + v * l), tuple(o + v * l * .5 + u * 1.25), tuple(o + u)], g * r(.78, 1.12) * (.82 + .3 * t))
        tip = p + d * L; u = w * .011; c.poly([tuple(tip - d * .04 - u), tuple(tip + d * .03), tuple(tip - d * .04 + u)], g * 1.15)
    c.line([(.5, .0), (.5, .9)], .3, .016)
    m = 8
    for i in range(m):
        t = i / (m - 1); y = .03 + .74 * t; L = .47 * (1 - t) ** .75 * (.62 + .38 * min(1, t * 4)) + .11
        for e in (-1, 1): a = math.pi / 2 - e * (.86 - .34 * t + r(-.08, .08)); L2 = min(L * r(.88, 1.08), .47 / max(.2, abs(math.cos(a)))); twig((.5, y + r(-.015, .015)), a, L2, .66 + .2 * t, 21)
    twig((.5, .66), math.pi / 2, .28, .95, 21)
    return c


def box(q, k):
    for ax in (0, 1):
        z = np.cumsum(np.pad(q, [(k + 1, k) if i == ax else (0, 0) for i in (0, 1)]), ax); n = q.shape[ax]
        q = (np.take(z, range(2 * k + 1, 2 * k + 1 + n), ax) - np.take(z, range(n), ax)) / (2 * k + 1)
    return q


def finish(c):
    """Shrinks a cell and lets its colour run out under the clear part, so that no edge turns dark."""
    a = np.asarray(c.im.getchannel('A').resize((CELL, CELL), Image.LANCZOS), np.uint8)
    im = np.asarray(c.im, np.float32); al = im[..., 3:4] / 255; pm = im[..., 0] * al[..., 0]
    f = lambda q: q.reshape(CELL, FINE, CELL, FINE).mean((1, 3))
    g, w = f(pm), f(al[..., 0]); rgb = np.where(w > .02, g / np.maximum(w, .02), 0); known = w > .4
    for k in (2, 5, 12, 40):
        b = lambda q: box(q, k)
        s, n = b(rgb * known), b(known.astype(np.float32)); fill = ~known & (n > .01); rgb = np.where(fill, s / np.maximum(n, .01), rgb); known = known | fill
    rgb = np.where(known, rgb, rgb[known].mean()).clip(0, 255).astype(np.uint8)
    return np.dstack([rgb, rgb, rgb, a])


if __name__ == '__main__':
    lobed = spray(LOBED, [(9, .25, .25, .70), (7, .15, .25, .80), (4, .04, .24, .92)], .009)
    birch = spray(BIRCH, [(13, .30, .17, .70), (10, .19, .17, .80), (7, .08, .17, .92)], .006)
    bush = spray(ROUND, [(14, .30, .17, .68), (11, .19, .17, .80), (7, .08, .17, .92)], .006)
    Image.fromarray(np.vstack([np.hstack([finish(lobed), finish(birch)]), np.hstack([finish(bough()), finish(bush)])])).save(OUT)
