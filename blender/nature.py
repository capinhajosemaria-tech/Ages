"""Trees, bushes, grass and rocks of the temperate land, with a plain version of each tree for far away.
Run: python blender/nature.py  ->  game/assets/models/nature/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'nature')


def leaves(k, c, r, n, size, low, high, flat=.8, heart=1):
    """A cushion of leaves round c over a dark heart; paler towards the sun."""
    c = np.asarray(c, float)
    k.stone(c, r * .9, np.array(low) * .8 + np.array(high) * .12, heart, flat, 'leaf')
    g = math.pi * (3 - 5 ** .5)
    for i in range(n):
        y = 1 - 1.72 * (i + .5) / n; q = math.sqrt(max(0, 1 - y * y)); a = i * g + k.r(-.25, .25)
        d = unit(V(math.cos(a) * q, y, math.sin(a) * q) + k.rng.normal(size=3) * .12); p = c + d * V(1, flat, 1) * r * k.r(.86, 1.06)
        x = unit(np.cross(d, k.rng.normal(size=3))); z = np.cross(d, x); up = d * .55; s = size * k.r(.7, 1.3)
        t = np.array(low) * (1 - (y + 1) / 2) + np.array(high) * (y + 1) / 2; t = t * k.r(.88, 1.12)
        # Two leaves folded along the middle, standing a little off the cushion.
        k.add('leaf', [p - x * s, p + z * s * .5 + up * s * .5, p + x * s + up * s, p - z * s * .5 + up * s * .5], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], [t * .88, t, t * 1.08, t], nrm=[unit(d + up * .3)] * 4)


def oak(k, h, low, high, near):
    top = V(k.r(-.3, .3), h * .5, k.r(-.3, .3))
    pts = [V(0, -.3, 0), V(top[0] * .3, h * .2, top[2] * .1), V(*top)]
    k.pole(pts, h * .055, h * .03, 8 if near else 5, 'bark', ends=False)
    if near:
        for i in range(5): a = TAU * i / 5 + .3; k.pole([V(math.cos(a) * h * .1, -.12, math.sin(a) * h * .1), V(0, h * .1, 0)], h * .022, h * .03, 5, 'bark', ends=False)
    m = 5; blobs = [(top + V(0, h * .26, 0), h * .25)]
    for i in range(m):
        a = TAU * i / m + k.r(-.25, .25); d = h * k.r(.19, .25); y = h * k.r(.0, .17)
        q = top + V(math.cos(a) * d, y, math.sin(a) * d); blobs.append((q, h * k.r(.17, .22)))
        k.pole([top - V(0, h * .14, 0), q], h * .022, h * .012, 5, 'bark', ends=False)
    for c, r in blobs:
        e = (c[1] - h * .45) / (h * .4); lo = np.array(low) * (.9 + .15 * e); hi = np.array(high) * (.9 + .15 * e)
        if near: leaves(k, c, r, 215, h * .04, lo, hi)
        else:
            leaves(k, c, r, 34, h * .088, lo, hi, heart=0)


def pine(k, h, low, high, near, bare=.2, n=None):
    """bare: the share of the trunk without boughs."""
    k.pole([V(0, -.3, 0), V(0, h * .9, 0)], h * .036, h * .008, 7 if near else 5, 'bark', ends=False)
    if near and bare > .3:  # roots, and stumps of boughs long gone
        for i in range(5): a = TAU * i / 5 + .3; k.pole([V(math.cos(a) * h * .075, -.12, math.sin(a) * h * .075), V(0, h * .09, 0)], h * .012, h * .026, 5, 'bark', ends=False)
        for i in range(6): a = i * 2.4; y = h * (.16 + .05 * i); d = V(math.cos(a), .25, math.sin(a)); k.pole([V(0, y, 0), V(0, y, 0) + d * h * k.r(.05, .09)], h * .009, h * .004, 4, 'bark', ends=False)
    n = n or (9 if near else 7)
    for i in range(n):
        t = i / (n - 1); y = h * (bare + (.9 - bare) * t); r = h * (.24 * (1 - t) ** .85 + .035); dr = h * (.12 if near else .17) * (1 - .4 * t)
        e = np.array(low) * (1 - t) + np.array(high) * t
        s = 9 if near else 12; j = np.arange(s); a = TAU * j / s + i * .4; rr = r * (.8 if near else 1.)
        v = [V(0, y + dr * .95, 0)] + [V(math.cos(x) * rr * k.r(.88, 1.1), y - dr * .3, math.sin(x) * rr * k.r(.88, 1.1)) for x in a]
        if not near:  # points, like the tips of boughs
            for q in range(1, s + 1): v[q] = v[q] * (V(1.16, 1, 1.16) if q % 2 else V(.8, 1, .8)) - V(0, dr * .25 if q % 2 else 0, 0)
        k.add('leaf', v, np.zeros((s + 1, 2)), [(0, 1 + b, 1 + (b + 1) % s) for b in j], [e * 1.05] + [e * (.7 if near else .82)] * s)
        if near:
            m = 13 - i // 2
            for b in range(m):
                x = TAU * b / m + i * .7 + k.r(-.14, .14); o = V(math.cos(x), 0, math.sin(x)); w = V(-o[2], 0, o[0]); L = r * k.r(.92, 1.22); q = e * k.r(.8, 1.2)
                p0 = V(0, y + dr * .62, 0) + o * r * .18; p1 = p0 + o * L * .5 - V(0, dr * .42, 0); p2 = o * L + V(0, y - dr * k.r(.42, .75), 0)
                g = L * .2 + h * .012
                # Boughs droop, with a ridge down the middle and needles hanging at the sides.
                k.add('leaf', [p0, p1 + V(0, h * .006, 0), p2, p1 + w * g - V(0, h * .022, 0), p1 - w * g - V(0, h * .022, 0), p1 + (p2 - p1) * .55 + w * g * .75 - V(0, h * .03, 0), p1 + (p2 - p1) * .55 - w * g * .75 - V(0, h * .03, 0)],
                      np.zeros((7, 2)), [(0, 1, 3), (0, 4, 1), (1, 2, 5), (1, 5, 3), (1, 6, 2), (1, 4, 6)], np.array([.8, 1., 1.28, .78, .78, .95, .95])[:, None] * q)
                # Sprays of needles that break its outline.
                for e_, d_ in ((-1, .62), (1, .62), (-1, .9), (1, .9)):
                    m0 = p0 + (p1 - p0) * min(1, d_ * 1.4) if d_ < .7 else p1 + (p2 - p1) * .5; tip = m0 + o * L * .2 + w * e_ * L * (.36 if d_ < .7 else .24) - V(0, dr * .2, 0); u = o * L * .07
                    k.add('leaf', [m0 - u, m0 + u, tip], np.zeros((3, 2)), [(0, 1, 2)], np.array([.85, .95, 1.35])[:, None] * q)


def birch(k, h, low, high, near):
    pts = [V(0, -.3, 0), V(.12, h * .35, .05), V(.0, h * .68, .1), V(.1, h * .92, 0)]
    k.pole(pts, h * .026, h * .008, 7, 'plain', (.88, .86, .80), False)
    if near:
        for i in range(12): y = h * k.r(.03, .5); a = k.r(0, TAU); q = V(.1 * y / h * 2, y, .03) + V(math.cos(a), 0, math.sin(a)) * h * .021; k.stone(q, h * .008, DARK, 0, .5)
    for i in range(8):
        t = i / 7; a = i * 2.4; y = h * (.42 + .5 * t); d = h * .15 * (1 - .65 * t); c = V(math.cos(a) * d, y, math.sin(a) * d); r = h * (.13 - .03 * t)
        if near: k.pole([V(.05, y - h * .08, .05), c], h * .008, h * .005, 4, 'plain', (.7, .66, .58), False); leaves(k, c, r, 85, h * .031, low, high, 1.0)
        else: leaves(k, c, r, 14, h * .06, low, high, 1., 0)


def main():
    os.makedirs(OUT, exist_ok=True); made = {}
    def make(name, fn, seed=1, rays=32, reach=1.6):
        if len(sys.argv) > 1 and name not in sys.argv[1:]: return
        k = Kit(seed); fn(k); k.write(os.path.join(OUT, name + '.glb'), rays, reach)
    G = ((.19, .34, .12), (.41, .56, .20)), ((.24, .37, .12), (.49, .59, .22)); N = ((.10, .20, .095), (.27, .39, .17)), ((.13, .23, .09), (.34, .43, .17))
    for i in range(2):
        for near in (True, False):
            e = '' if near else '_far'
            make('oak_%d%s' % (i, e), lambda k: oak(k, 6.6 + i * .8, *G[i], near), 5 + i)
            make('pine_%d%s' % (i, e), lambda k: pine(k, 8.2 - i * 1.4, *N[i], near), 9 + i)
    # The tall pine with a bare trunk, and the trees that have already turned (reference: design/estilo).
    for near in (True, False):
        e = '' if near else '_far'
        make('pine_2' + e, lambda k: pine(k, 10.2, (.13, .21, .09), (.35, .42, .17), near, .42, 8 if near else 6), 13)
        make('oak_gold' + e, lambda k: oak(k, 6.4, (.40, .18, .06), (.82, .52, .16), near), 21)
        make('oak_rust' + e, lambda k: oak(k, 7.0, (.27, .10, .05), (.66, .31, .12), near), 22)
        make('birch_gold' + e, lambda k: birch(k, 7.8, (.50, .26, .07), (.90, .63, .21), near), 23)
    for near in (True, False): make('birch' + ('' if near else '_far'), lambda k: birch(k, 7.4, (.36, .47, .16), (.62, .69, .28), near), 3)
    def bush(k, berries=None, low=(.17, .31, .10), high=(.42, .57, .20)):
        for c, r in (((0, .32, 0), .55), ((.45, .25, .2), .4), ((-.35, .24, .28), .42), ((.05, .22, -.42), .4)): leaves(k, c, r, 46, .13, low, high)
        if berries is not None:
            for i in range(22): a, y = k.r(0, TAU), k.r(.25, .8); q = .62 * math.sqrt(1 - (y - .2) ** 2); k.stone((math.cos(a) * q, y, math.sin(a) * q), .055, berries, 0, 1)
    make('bush', bush); make('bush_berries', lambda k: bush(k, (.75, .12, .12)), 2)
    make('bush_gold', lambda k: bush(k, None, (.42, .22, .07), (.82, .55, .19)), 4); make('bush_rust', lambda k: bush(k, None, (.30, .12, .05), (.66, .34, .13)), 5)
    def litter(k):
        # Fallen leaves, flat on the ground; the game turns each patch along the slope.
        for i in range(26):
            a, d = k.r(0, TAU), 1.0 * math.sqrt(k.r(0, 1)); c = V(math.cos(a) * d, .035 + k.r(0, .03), math.sin(a) * d); e = k.r(0, TAU); o = V(math.cos(e), k.r(-.25, .25), math.sin(e)) * k.r(.05, .095); w = V(-math.sin(e), k.r(-.25, .25), math.cos(e)) * k.r(.035, .06)
            t = np.array([(.92, .52, .12), (.80, .32, .08), (.62, .24, .08), (.95, .68, .22)][k.rng.integers(4)]) * k.r(.8, 1.1)
            k.add('leaf', [c - o, c + w, c + o * 1.2, c - w], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], [t * .85, t, t * 1.1, t], nrm=[V(0, 1, 0)] * 4)
    make('leaves_fallen', litter, 6, 1)
    def fern(k):
        for i in range(9):
            a = TAU * i / 9 + k.r(-.2, .2); o = V(math.cos(a), 0, math.sin(a)); w = V(-o[2], 0, o[0]); L = k.r(.55, .8); t = np.array((.27, .45, .15)) * k.r(.8, 1.2)
            q = [o * L * d + V(0, y, 0) for d, y in ((0, 0), (.35, .36), (.7, .42), (1.05, .2))]; g = (.02, .12, .1, .0)
            v = [p + w * e * s - V(0, .04 * abs(s) * (e > .05), 0) for p, e in zip(q, g) for s in (-1, 0, 1)]; f = []
            for j in range(3):
                for s in (0, 1): b = j * 3 + s; f += [(b, b + 1, b + 3), (b + 1, b + 4, b + 3)]
            k.add('leaf', v, np.zeros((12, 2)), f, np.repeat([.6, .9, 1.1, 1.25], 3)[:, None] * t)
    make('fern', fern)
    def grass(k, n, h, spread):
        for i in range(n):
            a = TAU * i / n + k.r(-.4, .4); o = V(math.cos(a), 0, math.sin(a)); w = V(-o[2], 0, o[0]) * k.r(.028, .042); y = h * k.r(.55, 1.15); b = o * k.r(.02, spread * .6); s = spread * k.r(.5, 1.3)
            m = b + o * s * .35 + V(0, y * .62, 0)
            # UV.y: 0 at the root, 1 at the tip; the game colours it from the ground under it.
            k.add('grass', [b - w, b + w, m + w * .8, m - w * .8, b + o * s + V(0, y, 0)], [(0, 0), (0, 0), (0, .62), (0, .62), (0, 1)], [(0, 1, 2), (0, 2, 3), (3, 2, 4)], WHITE)
    make('grass', lambda k: grass(k, 11, .42, .3), 4, 1); make('grass_tall', lambda k: grass(k, 14, .78, .34), 6, 1)
    def grass_dry(k):
        # Beach grass: pale and stiff.
        for i in range(24):
            a, d = k.r(0, TAU), k.r(0, .22); o = V(math.cos(a), 0, math.sin(a)); b = o * d; y = k.r(.45, .85); s = k.r(.15, .45); w = V(-o[2], 0, o[0]) * .017
            k.add('leaf', [b - w, b + w, b + o * s * .4 + V(0, y * .65, 0) + w * .8, b + o * s * .4 + V(0, y * .65, 0) - w * .8, b + o * s + V(0, y, 0)], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array([.6, .6, 1, 1, 1.2])[:, None] * np.array((.66, .60, .34)) * k.r(.85, 1.15))
    def flower(k, c):
        for i in range(5):
            a, d = k.r(0, TAU), k.r(.05, .35); b = V(math.cos(a) * d, 0, math.sin(a) * d); y = k.r(.32, .55); t = b + V(k.r(-.05, .05), y, k.r(-.05, .05))
            k.pole([b, t], .012, seg=3, mat='leaf', tint=(.35, .5, .18), ends=False)
            for j in range(5): e = TAU * j / 5; o = V(math.cos(e), .25, math.sin(e)) * .085; w = V(-math.sin(e), 0, math.cos(e)) * .045; k.add('leaf', [t, t + o * .6 + w, t + o * 1.1, t + o * .6 - w], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], np.array(c) * k.r(.9, 1.1))
            k.stone(t + V(0, .015, 0), .028, (.95, .75, .2), 0, 1, 'leaf')
    for n, c in (('white', (.96, .95, .9)), ('yellow', (.98, .80, .2)), ('violet', (.62, .45, .85))): make('flower_' + n, lambda k: flower(k, c), 3, 8)
    def reeds(k):
        for i in range(15):
            a, d = k.r(0, TAU), k.r(0, .4); b = V(math.cos(a) * d, -.25, math.sin(a) * d); e = V(k.r(-.25, .25), k.r(1.1, 1.75), k.r(-.25, .25)); w = V(.028, 0, .01)
            k.add('leaf', [b - w, b + w, b + e * .6 + w, b + e * .6 - w, b + e], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array([.6, .6, 1, 1, 1.2])[:, None] * np.array((.45, .53, .23)))
            if i % 3 == 0: k.pole([b + e * .85, b + e * .85 + V(0, .26, 0)], .04, seg=5, mat='leaf', tint=(.40, .25, .14), ends=False)
    make('reeds', reeds)
    def rocks(k, big, n):
        k.stone((0, big * .28, 0), big, (.60, .59, .56), 1, .78, 'rock', .15); k.stone((big * .55, big * .2, big * .3), big * .66, (.57, .56, .54), 1, .8, 'rock', .15)
        for i in range(n): a = k.r(0, TAU); d = big * k.r(.75, 1.3); r = big * k.r(.18, .5); k.stone((math.cos(a) * d, r * .3, math.sin(a) * d), r, (.58, .57, .54), 1, .75, 'rock')
        for i in range(5): a = k.r(0, TAU); d = big * k.r(1.0, 1.6); k.stone((math.cos(a) * d, .02, math.sin(a) * d), .09, (.6, .58, .54), 0, .7, 'rock')
    make('rock_0', lambda k: rocks(k, 1.0, 5), 8); make('rock_1', lambda k: rocks(k, .55, 4), 12); make('rock_2', lambda k: rocks(k, 1.6, 7), 15, 32, 2.5)
    # Big smooth boulders, flat facets with moss on their backs.
    def boulder(k, r, n):
        k.stone((0, r * .42, 0), r, (.63, .62, .59), 2, .72, 'rock', .045)
        for i in range(n): a = k.r(0, TAU); d = r * k.r(.95, 1.25); q = r * k.r(.12, .3); k.stone((math.cos(a) * d, q * .4, math.sin(a) * d), q, (.60, .59, .55), 1, .8, 'rock', .07)
        for i in range(4): a = k.r(0, TAU); k.tuft((math.cos(a) * r * 1.02, 0, math.sin(a) * r * 1.02), .42)
    make('boulder_0', lambda k: boulder(k, 1.5, 5), 31, 32, 2.5); make('boulder_1', lambda k: boulder(k, 2.3, 7), 37, 32, 3.)
    def driftwood(k):
        k.pole([V(-1.3, .1, 0), V(-.4, .16, .1), V(.5, .12, 0), V(1.4, .3, -.2)], .13, .05, 8, 'plain', (.70, .66, .58)); k.pole([V(.3, .12, .02), V(.8, .4, .35), V(1.0, .62, .4)], .05, .02, 5, 'plain', (.68, .64, .56)); k.pole([V(-.6, .14, .06), V(-.8, .3, -.4)], .04, .02, 5, 'plain', (.66, .62, .55))
    make('driftwood', driftwood, 7)
    def shells(k):
        for i in range(9):
            c = V(k.r(-.8, .8), .02, k.r(-.8, .8)); t = np.array([(.95, .90, .82), (.92, .74, .64), (.80, .76, .72)][i % 3]); e = k.r(0, TAU); r = k.r(.05, .09)
            v = [c + V(0, .05, 0)] + [c + V(math.cos(e + (j / 5 - .5) * 2.6) * r, 0, math.sin(e + (j / 5 - .5) * 2.6) * r) for j in range(6)] + [c - V(math.cos(e), 0, math.sin(e)) * r * .5]
            k.add('plain', v, np.zeros((8, 2)), [(0, 1 + j, 2 + j) for j in range(5)] + [(0, 6, 7), (0, 7, 1)], [t] + [t * (.8 if j % 2 else 1.05) for j in range(6)] + [t * .7], c - V(0, .1, 0))
    make('shells', shells, 8, 8)
    make('grass_dry', lambda k: grass_dry(k), 9, 8)
    make('pebbles', lambda k: [k.stone((k.r(-.8, .8), .02, k.r(-.8, .8)), k.r(.05, .16), np.array((.62, .59, .53)) * k.r(.8, 1.15), 0, .6, 'plain') for i in range(13)], 2)
    def fallen(k):
        k.pole([V(-1.7, .2, 0), V(-.3, .24, .08), V(1.6, .2, -.05)], .24, .17, 9, 'bark'); k.pole([V(.5, .3, 0), V(.8, .85, .3)], .06, .03, 5, 'bark')
        for i in range(9): x = k.r(-1.4, 1.3); k.stone((x, .4, k.r(-.08, .12)), k.r(.09, .17), np.array((.35, .48, .16)) * k.r(.85, 1.15), 0, .4, 'leaf')
        for a in (-1.2, .9): k.tuft((a, 0, .3), .4)
    make('fallen_log', fallen, 4)

if __name__ == '__main__': main()
